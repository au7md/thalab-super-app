// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/location_places.dart';
import '../../core/motion.dart';
import '../../core/prayer_calc.dart';
import '../../l10n/app_localizations.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../rafiq/prayer_times_ui.dart';
import 'onboarding_state.dart';
part 'onboarding_flow.dart';
part 'onboarding_chrome.dart';
part 'onboarding_pages.dart';
part 'onboarding_about.dart';
part 'onboarding_permissions.dart';
part 'onboarding_location.dart';
part 'onboarding_ready.dart';

/// شاشات البداية «جولة الثعلب» المعتمدة من أحمد (v12): خمس
/// خطوات — ترحيب، الأقسام الأربعة، الاسم وتبويب الخطوط،
/// الأذونات بمفاتيح تنوّر وبصمة الثعلب، والوصول. الثعلب حاضر
/// بشكل مختلف في كل خطوة ويفاعل المستخدم في فقاعة كلام.
///
/// اللغة والوضع من جهاز المستخدم أول فتح (بلا اختيار في
/// الجولة)، والاسم اختياري ضمنيًا بلا ألقاب. الأذونات إجبارية:
/// كل مفتاح يطلب إذنه الحقيقي، وتبويب «فعّلهم كلهم مرة واحدة»
/// فوق زر الدخول يفعّل الناقص بطلبات النظام بالترتيب الآمن
/// (إشعارات، موقع بطريقته المختارة، استثناء بطارية أخيرًا)
/// ولا انتقال حتى تكتمل فعلًا. الميكروفون اختياري يُطلب وقت
/// التسجيل فقط. الموقع اختيار ظاهر يدوي/فعلي ويُحفظ في مفاتيح
/// المواقيت نفسها (`saved_lat/lng/name/mode`).
class OnboardingScreen extends StatefulWidget {
  final WidgetBuilder homeBuilder;
  const OnboardingScreen({super.key, required this.homeBuilder});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum _LocationMethod { manual, gps }

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  static const int _pages = OnboardingState.pageCount;
  final PageController _pc = PageController();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _citySearch = TextEditingController();
  int _page = 0;

  /// فقاعة الثعلب في شاشة الأذونات: تتكلم بعد كل مفتاح.
  String? _permBubble;

  /// عدّاد قفزة الثعلب عند تفعيل مفتاح.
  int _foxJump = 0;

  /// الميكروفون اختياري: لمسه إقرار فقط، والطلب الحقيقي وقت
  /// أول تسجيل كما كان دائمًا.
  bool _micAck = false;

  /// لمس المستخدم الاسم فعلًا: التخطي بعدها يحفظه، والتخطي قبلها
  /// لا يمسح اسمًا موجودًا (بيانات مستعادة مثلًا).
  bool _nameTouched = false;

  // حالة الأذونات
  bool _notifOk = false;
  bool _batteryOk = false;
  bool _locationOk = false;
  bool _autoStartDone = false;
  bool _enablingAll = false;
  String _device = '';

  // الموقع: الطريقة المختارة والمدينة والاعتماد الفعلي.
  _LocationMethod _locMethod = _LocationMethod.manual;
  OfflineCityPreset _city = offlineCityPresets.first;
  bool _locationApplied = false;

  /// طريقة الاعتماد القائم فعلًا: تبديل البطاقة إلى GPS بعد اعتماد
  /// يدوي (أو موقع مستعاد) لا يعني أن GPS اعتُمد — كانت الدفعة
  /// تتخطى الموقع لمجرد وجود اعتماد قديم فلا يُطلب GPS أبدًا.
  _LocationMethod? _appliedMethod;
  bool _gpsBusy = false;
  String _appliedLocationLabel = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadProfile();
    _refreshPerms();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pc.dispose();
    _name.dispose();
    _citySearch.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshPerms();
  }

  /// تعبئة الاسم والموقع الحاليين (بيانات مستعادة) حتى لا يمسحهما
  /// الإنهاء بحقول فارغة، وحتى يظهر الاعتماد القائم كما هو.
  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    setState(() {
      if (!_nameTouched) {
        _name.text = (prefs.getString(OnboardingState.userNameKey) ?? '')
            .trim();
      }
      if (lat != null && lng != null) {
        _locationApplied = true;
        _appliedLocationLabel = prefs.getString('saved_loc_name') ?? '';
        _locMethod =
            parseSavedLocMode(
                  prefs.getString('saved_loc_mode'),
                  hasSavedCoords: true,
                ) ==
                LocationSource.gps
            ? _LocationMethod.gps
            : _LocationMethod.manual;
        _appliedMethod = _locMethod;
      }
    });
  }

  Future<void> _refreshPerms() async {
    try {
      final d = await RafiqNotificationsService.instance.diagnostics();
      final lp = await Geolocator.checkPermission();
      if (!mounted) return;
      setState(() {
        _notifOk = d['notificationsEnabled'] == true;
        _batteryOk = d['batteryIgnored'] == true;
        _device = ((d['device'] ?? '') as String).toLowerCase();
        _locationOk =
            lp == LocationPermission.always ||
            lp == LocationPermission.whileInUse;
      });
    } catch (e) {
      debugPrint('onboarding perms: $e');
    }
  }

  bool get _needsAutoStart {
    const brands = [
      'oppo',
      'realme',
      'oneplus',
      'xiaomi',
      'redmi',
      'poco',
      'vivo',
      'huawei',
      'honor',
      'samsung',
    ];
    return brands.any((b) => _device.contains(b));
  }

  /// الاعتماد القائم يطابق الطريقة المختارة حاليًا.
  bool get _locationAppliedForChosen =>
      _locationApplied && _appliedMethod == _locMethod;

  /// أذونات الدفعة مفعّلة فعلًا: إشعارات وموقع بطريقته المختارة
  /// واستثناء بطارية. التشغيل التلقائي خارج الدفعة فلا يحجب
  /// اكتمالها ولا يدخل فيها.
  bool get _allPermsDone =>
      _notifOk &&
      _batteryOk &&
      _locationAppliedForChosen &&
      (_locMethod == _LocationMethod.manual || _locationOk);

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final muted = thalabMuted(context);

    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page > 0) _go(_page - 1);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(muted),
              Expanded(
                child: PageView(
                  controller: _pc,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    _welcomePage(muted),
                    _sectionsPage(muted),
                    _nameFontPage(muted),
                    _permissionsPage(muted),
                    _arrivalPage(muted),
                  ],
                ),
              ),
              _bottomBar(),
            ],
          ),
        ),
      ),
    );
  }
}
