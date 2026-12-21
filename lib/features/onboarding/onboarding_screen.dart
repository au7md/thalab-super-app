// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/locale_controller.dart';
import '../../core/location_places.dart';
import '../../core/motion.dart';
import '../../core/prayer_calc.dart';
import '../../l10n/app_localizations.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../rafiq/prayer_times_ui.dart';
import 'onboarding_state.dart';

/// شاشات البداية «مفاتيح بيت الثعلب» المعتمدة (v4): خمس خطوات —
/// افتتاحية الأبواب، جولة الأقسام الأربعة، الاسم واللغة والمظهر،
/// الأذونات، ملخص المفاتيح والدخول. كل خطوة مفتاح يُضاف لحلقة
/// المفاتيح أعلى الشاشة.
///
/// الأذونات إجبارية: لا زر دفعة واحدة؛ زر «التالي» في صفحة
/// الأذونات يفعّل الناقص بطلبات النظام بالترتيب الآمن (إشعارات،
/// موقع بطريقته المختارة، استثناء بطارية أخيرًا) ولا يتقدم حتى
/// تكتمل فعلًا. التشغيل التلقائي خيار فردي بزره الخاص.
/// الموقع اختيار ظاهر: تحديد يدوي بمدينة من القائمة الأوفلاين أو
/// تحديد فعلي GPS، ويُحفظ في مفاتيح المواقيت نفسها
/// (`saved_lat/lng/name/mode`) فتنعكس المواقيت والقبلة فورًا.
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
  int _door = 0;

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

  Future<void> _go(int p) async {
    final target = OnboardingState.clampPage(p);
    if (ThalabMotion.reduced(context)) {
      _pc.jumpToPage(target);
      return;
    }
    await _pc.animateToPage(
      target,
      duration: const Duration(milliseconds: 420),
      curve: ThalabMotion.enter,
    );
  }

  Future<void> _next() async {
    // الأذونات إجبارية: «التالي» في صفحتها يفعّل الناقص بطلبات
    // النظام بالترتيب الآمن، ولا يتقدم حتى تكتمل فعلًا.
    if (_page == 3 && !_allPermsDone) {
      await _enableAll();
      await _refreshPerms();
      if (!mounted) return;
      if (!_allPermsDone) {
        _toast(AppLocalizations.of(context).onboardingPermsRequired);
        return;
      }
    }
    if (_page < _pages - 1) {
      FocusScope.of(context).unfocus();
      await _go(_page + 1);
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await OnboardingState.markComplete(
      prefs,
      saveProfile: true,
      name: _name.text,
    );
    _exit();
  }

  /// التخطي لا يتجاوز الأذونات الإجبارية: يقفز إليها مباشرة
  /// ولا يُكمل البداية. الاسم يُحفظ فقط إن لمسه المستخدم وكتبه
  /// فعلًا، فلا يُمسح اسم موجود ولا تضيع كتابته بالتخطي.
  Future<void> _skip() async {
    final name = _name.text.trim();
    if (_nameTouched && name.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(OnboardingState.userNameKey, name);
    }
    if (!mounted) return;
    if (_page < 3) await _go(3);
  }

  void _exit() {
    if (!mounted) return;
    Navigator.pushReplacement(context, fadeScaleRoute(widget.homeBuilder));
  }

  // ---------------- الأذونات ----------------
  Future<void> _askNotif() async {
    await RafiqNotificationsService.instance.requestPermissionsFromUi();
    await _refreshPerms();
  }

  Future<void> _askBattery() async {
    await RafiqNotificationsService.instance.nativeAction(
      'openBatterySettings',
    );
  }

  Future<void> _askAutoStart() async {
    final l10n = AppLocalizations.of(context);
    final svc = RafiqNotificationsService.instance;
    final ok = await svc.nativeAction('openAutoStart');
    if (!ok) {
      _toast(l10n.onboardingAutoStartFallback);
      await svc.nativeAction('openAppSettings');
    }
    if (mounted) setState(() => _autoStartDone = true);
  }

  /// اعتماد موقع في مفاتيح المواقيت نفسها ومزامنة الإشعارات في
  /// الخلفية، فتنعكس المواقيت والقبلة والأذان فورًا بلا كسر.
  Future<void> _applyLocation({
    required double lat,
    required double lng,
    required String label,
    required String mode,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('saved_lat', lat);
    await prefs.setDouble('saved_lng', lng);
    await prefs.setString('saved_loc_name', label);
    await prefs.setString('saved_loc_mode', mode);
    RafiqNotificationsService.instance.requestSyncInBackground(
      lat: lat,
      lng: lng,
      params: prayerParamsFor(lat, lng),
    );
    if (!mounted) return;
    setState(() {
      _locationApplied = true;
      _appliedMethod = mode == savedLocModeGps
          ? _LocationMethod.gps
          : _LocationMethod.manual;
      _appliedLocationLabel = label;
    });
  }

  Future<bool> _applyManualCity() async {
    await _applyLocation(
      lat: _city.lat,
      lng: _city.lng,
      label: _city.labelAr,
      mode: savedLocModeOffline,
    );
    return true;
  }

  /// تحديد فعلي GPS: إذن النظام ثم موضع حقيقي يُحفظ كالمواقيت.
  /// الرفض آمن ويُشرح، ولا يُجبر المستخدم على الطريقة.
  ///
  /// أول تحديد بعد تثبيت/منح إذن يكون باردًا وقد يتجاوز ١٠ ثوانٍ
  /// بدقة عالية — كانت المهلة القصيرة وحدها تُفشله في البداية ثم
  /// ينجح داخل التطبيق بعد أن سخن GPS من المحاولة نفسها. الآن:
  /// مهلة أطول، وعند انتهائها آخر موضع معروف للنظام، ثم محاولة
  /// بدقة متوسطة أسرع، مع حالة انشغال ظاهرة على الزر.
  Future<bool> _applyGps() async {
    if (_gpsBusy) return false;
    final l10n = AppLocalizations.of(context);
    setState(() => _gpsBusy = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _toast(l10n.locGpsServiceOff);
        return false;
      }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.deniedForever) {
        _toast(l10n.onboardingLocationDeniedForever);
        await _refreshPerms();
        return false;
      }
      if (p == LocationPermission.denied) {
        _toast(l10n.locGpsDenied);
        await _refreshPerms();
        return false;
      }
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 25),
          ),
        );
      } catch (_) {
        // مهلة/تعذر الدقة العالية: آخر موضع معروف أولًا، فإن غاب
        // محاولة بدقة متوسطة تلتقط أسرع في الأماكن المغلقة.
        pos = await Geolocator.getLastKnownPosition();
        pos ??= await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 15),
          ),
        );
      }
      var best = offlineCityPresets.first;
      var bestDist = double.infinity;
      for (final c in offlineCityPresets) {
        final dLat = c.lat - pos.latitude;
        final dLng = c.lng - pos.longitude;
        final dist = dLat * dLat + dLng * dLng;
        if (dist < bestDist) {
          bestDist = dist;
          best = c;
        }
      }
      await _applyLocation(
        lat: pos.latitude,
        lng: pos.longitude,
        label:
            '${best.labelAr} (${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)})',
        mode: savedLocModeGps,
      );
      await _refreshPerms();
      return true;
    } catch (e) {
      debugPrint('onboarding gps: $e');
      _toast(l10n.locGpsFailed);
      return false;
    } finally {
      if (mounted) setState(() => _gpsBusy = false);
    }
  }

  Future<void> _applyChosenLocation() async {
    if (_locMethod == _LocationMethod.manual) {
      await _applyManualCity();
    } else {
      await _applyGps();
    }
  }

  /// تفعيل أذونات الدفعة بطلبات نظام حقيقية بالترتيب الآمن:
  /// إشعارات، ثم موقع بطريقته المختارة (ولو وُجد اعتماد قديم
  /// بطريقة أخرى)، ثم استثناء البطارية أخيرًا لأنه يفتح إعدادات
  /// النظام فيخرج المستخدم من الشاشة. التشغيل التلقائي خارج
  /// الدفعة: يبقى خيارًا فرديًا بزره فقط. رفض أيٍّ منها لا يوقف
  /// الباقي ولا يمنع المتابعة.
  Future<void> _enableAll() async {
    if (_enablingAll) return;
    setState(() => _enablingAll = true);
    try {
      if (!_notifOk) await _askNotif();
      if (!_locationAppliedForChosen) await _applyChosenLocation();
      if (!_batteryOk) await _askBattery();
      await _refreshPerms();
    } finally {
      if (mounted) setState(() => _enablingAll = false);
    }
  }

  // ---------------- البناء ----------------
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = thalabMuted(context);

    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page > 0) _go(_page - 1);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: Colors.transparent,
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: theme.brightness == Brightness.dark
                  ? const [Color(0xFF171412), Color(0xFF12100E)]
                  : const [Color(0xFFFFF7ED), Color(0xFFFFE9D3)],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                _topBar(muted),
                Expanded(
                  child: PageView(
                    controller: _pc,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: [
                      _welcomePage(muted),
                      _doorsPage(muted),
                      _aboutPage(muted),
                      _permissionsPage(muted),
                      _readyPage(muted),
                    ],
                  ),
                ),
                _bottomBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// أعلى الشاشة: حلقة المفاتيح تمتلئ مع التقدم (أربعة مفاتيح
  /// لأربع خطوات إعداد)، وزر التخطي كبسولة — غائب في الأخيرة
  /// مع بقاء الارتفاع حتى لا يقفز التخطيط.
  Widget _topBar(Color muted) {
    final l10n = AppLocalizations.of(context);
    final keys = _page.clamp(0, 4);
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Semantics(
              liveRegion: true,
              label: l10n.onboardingStepProgress(_page + 1, _pages),
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 0; i < 4; i++)
                      AnimatedContainer(
                        duration: ThalabMotion.effective(
                          context,
                          ThalabMotion.navItem,
                        ),
                        margin: const EdgeInsetsDirectional.only(end: 6),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < keys
                              ? ThalabTheme.foxOrange
                              : Colors.transparent,
                          border: Border.all(
                            color: i < keys
                                ? ThalabTheme.foxOrange
                                : muted.withValues(alpha: 0.45),
                            width: 1.6,
                          ),
                        ),
                        child: Icon(
                          Icons.key_rounded,
                          size: 17,
                          color: i < keys
                              ? ThalabTheme.onAccent
                              : muted.withValues(alpha: 0.55),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            if (_page < 3)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: Theme.of(context).cardColor
                      .withValues(alpha: 0.7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: _skip,
                child: Text(
                  l10n.commonSkip,
                  style: TextStyle(
                    color: muted,
                    fontWeight: ThalabType.semibold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// شريط سفلي ثابت: رجوع 56×56 وزر أساسي بارتفاع 56 بمنطقة أمان.
  Widget _bottomBar() {
    final l10n = AppLocalizations.of(context);
    final isLast = _page == _pages - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: _page > 0
                ? OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () => _go(OnboardingState.previousPage(_page)),
                    child: Semantics(
                      label: l10n.commonBack,
                      child: const Icon(Icons.arrow_forward_rounded),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ThalabTheme.foxOrange,
                foregroundColor: ThalabTheme.onAccent,
                minimumSize: const Size(48, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: _next,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      isLast ? l10n.onboardingStartNow : l10n.commonNext,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: ThalabType.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_back_rounded, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(String t) => Semantics(
    header: true,
    child: Text(
      t,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 26,
        fontWeight: ThalabType.heavy,
        height: 1.4,
      ),
    ),
  );

  Widget _keyLabel(String t) => Text(
    t,
    textAlign: TextAlign.center,
    style: TextStyle(
      color: ThalabTheme.foxOrange,
      fontWeight: ThalabType.bold,
      fontSize: 13,
    ),
  );

  Widget _sub(String t, Color muted) => Text(
    t,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: 14.5,
      color: muted,
      height: 1.7,
      fontWeight: FontWeight.w500,
    ),
  );

  Widget _scrollPage(Widget child) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
    child: child,
  );

  // 0) الافتتاحية: باب البيت يُفتح والثعلب الشفاف ووعود صادقة.
  Widget _welcomePage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final reduced = ThalabMotion.reduced(context);
    return _scrollPage(
      Column(
        children: [
          const SizedBox(height: 8),
          // باب مقوس يُفتح بهدوء ليظهر الثعلب الشفاف خلفه؛ مع
          // تقليل الحركة يظهر مفتوحًا مباشرة بلا انتظار.
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduced ? 1 : 0, end: 1),
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 900),
            curve: ThalabMotion.enter,
            builder: (context, t, _) => SizedBox(
              width: 190,
              height: 240,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: 190,
                    height: 240,
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(95),
                      ),
                      border: Border.all(
                        color: ThalabTheme.foxOrange.withValues(alpha: 0.45),
                        width: 2,
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - t)),
                      child: const Padding(
                        padding: EdgeInsets.only(bottom: 18),
                        child: FoxMascot(
                          size: 150,
                          mood: FoxMood.happy,
                          showBadge: false,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FadeSlideIn(
            delay: const Duration(milliseconds: 150),
            child: _title(l10n.onboardingWelcomeTitle),
          ),
          const SizedBox(height: 10),
          FadeSlideIn(
            delay: const Duration(milliseconds: 300),
            child: _sub(l10n.onboardingWelcomeSubtitle, muted),
          ),
          const SizedBox(height: 20),
          FadeSlideIn(
            delay: const Duration(milliseconds: 450),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _promiseChip(
                  Icons.person_off_rounded,
                  l10n.onboardingPromiseNoAccount,
                ),
                _promiseChip(
                  Icons.cloud_off_rounded,
                  l10n.onboardingPromiseOffline,
                ),
                _promiseChip(
                  Icons.phone_android_rounded,
                  l10n.onboardingPromiseDataOnDevice,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _promiseChip(IconData icon, String label) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: ThalabTheme.foxOrange),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              fontWeight: ThalabType.semibold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // 1) جولة الأبواب الأربعة بمحتواها النهائي فقط.
  Widget _doorsPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final doors = [
      (
        '🕌',
        l10n.onboardingFeatureRafiqTitle,
        l10n.onboardingFeatureRafiqDesc,
        l10n.onboardingDoorRafiqDetail,
        const Color(0xFF6D4C9F),
      ),
      (
        '📸',
        l10n.onboardingFeatureGalleryTitle,
        l10n.onboardingFeatureGalleryDesc,
        l10n.onboardingDoorGalleryDetail,
        const Color(0xFF1F8A9E),
      ),
      (
        '🎧',
        l10n.onboardingFeatureAudioTitle,
        l10n.onboardingFeatureAudioDesc,
        l10n.onboardingDoorAudioDetail,
        const Color(0xFFE86A17),
      ),
      (
        '🧰',
        l10n.onboardingFeatureMoreTitle,
        l10n.onboardingFeatureMoreDesc,
        l10n.onboardingDoorMoreDetail,
        const Color(0xFF6FA544),
      ),
    ];
    final theme = Theme.of(context);
    return _scrollPage(
      Column(
        children: [
          _keyLabel(l10n.onboardingKeyDoors),
          const SizedBox(height: 8),
          _title(l10n.onboardingFeaturesTitle),
          const SizedBox(height: 6),
          _sub(l10n.onboardingDoorsSubtitle, muted),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.92,
            children: [
              for (var i = 0; i < doors.length; i++)
                _doorCard(i, doors[i], muted),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            child: Container(
              key: ValueKey(_door),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.dividerColor.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                doors[_door].$4,
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, height: 1.65, fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _doorCard(
    int i,
    (String, String, String, String, Color) door,
    Color muted,
  ) {
    final selected = _door == i;
    return PressableScale(
      onTap: () => setState(() => _door = i),
      semanticLabel: door.$2,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        padding: const EdgeInsets.fromLTRB(12, 22, 12, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [door.$5, door.$5.withValues(alpha: 0.82)],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(72)),
          border: Border.all(
            color: selected ? Colors.white : Colors.transparent,
            width: 2.4,
          ),
        ),
        // تمرير داخلي: مع تكبير النص يتمدد المحتوى بدل فيض الباب.
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Text(door.$1, style: const TextStyle(fontSize: 34)),
              ),
              const SizedBox(height: 10),
              Text(
                door.$2,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: ThalabType.heavy,
                  fontSize: 19,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                door.$3,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 2) الاسم واللغة والمظهر — كل اختيار ينعكس فعليًا فورًا.
  Widget _aboutPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: _keyLabel(l10n.onboardingKeyName)),
          const SizedBox(height: 8),
          Center(child: _title(l10n.onboardingAboutTitle)),
          const SizedBox(height: 8),
          _sub(l10n.onboardingAboutSubtitle, muted),
          const SizedBox(height: 22),
          Text(
            l10n.onboardingNameQuestion,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: l10n.onboardingNameQuestion,
            child: TextField(
              controller: _name,
              onChanged: (_) => setState(() => _nameTouched = true),
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                hintText: l10n.onboardingNameHint,
                filled: true,
                fillColor: theme.cardColor,
                prefixIcon: Icon(
                  Icons.person_rounded,
                  color: ThalabTheme.foxOrange,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: ThalabRadius.lgAll,
                  borderSide: BorderSide(
                    color: ThalabTheme.foxOrange,
                    width: 1.6,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.onboardingLanguageQuestion,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<Locale>(
            valueListenable: LocaleController.instance.locale,
            builder: (_, current, __) => Row(
              children: [
                Expanded(
                  child: _choiceCard(
                    l10n.settingsLanguageArabic,
                    current.languageCode != 'en',
                    () => LocaleController.instance.setLocale(
                      LocaleController.arabic,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _choiceCard(
                    l10n.settingsLanguageEnglish,
                    current.languageCode == 'en',
                    () => LocaleController.instance.setLocale(
                      LocaleController.english,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.onboardingAppearance,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (_, mode, __) => Row(
              children: [
                Expanded(
                  child: _themeCard(
                    l10n.themeLight,
                    false,
                    mode == ThemeMode.light,
                    () => ThemeController.instance.setTheme(ThemeMode.light),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _themeCard(
                    l10n.themeDark,
                    true,
                    mode == ThemeMode.dark,
                    () => ThemeController.instance.setTheme(ThemeMode.dark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.onboardingChoicesNote,
            style: TextStyle(color: muted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _choiceCard(String label, bool selected, VoidCallback onTap) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        constraints: const BoxConstraints(minHeight: 52),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withValues(alpha: 0.16)
              : theme.cardColor,
          borderRadius: ThalabRadius.lgAll,
          border: Border.all(
            color: selected
                ? ThalabTheme.foxOrange
                : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: ThalabType.bold,
            color: selected ? ThalabTheme.foxOrange : null,
          ),
        ),
      ),
    );
  }

  Widget _themeCard(
    String label,
    bool dark,
    bool selected,
    VoidCallback onTap,
  ) {
    final bg = dark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground;
    final card = dark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;
    final line = dark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: ThalabRadius.xlAll,
          border: Border.all(
            color: selected ? ThalabTheme.foxOrange : line,
            width: selected ? 2.2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 36,
                    height: 6,
                    decoration: BoxDecoration(
                      color: line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: ThalabType.bold,
                fontSize: 13,
                color: dark
                    ? ThalabTheme.darkTextPrimary
                    : ThalabTheme.darkSlate,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 3) الأذونات الإجبارية بلا دفعة واحدة، وموقع يدوي/فعلي ظاهر.
  Widget _permissionsPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: _keyLabel(l10n.onboardingKeyPerms)),
          const SizedBox(height: 8),
          _title(l10n.onboardingPermissionsTitle),
          const SizedBox(height: 8),
          _sub(l10n.onboardingPermissionsSubtitle, muted),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
              borderRadius: ThalabRadius.xlAll,
              border: Border.all(
                color: ThalabTheme.foxOrange.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _allPermsDone
                      ? Icons.check_circle_rounded
                      : Icons.key_rounded,
                  color: ThalabTheme.foxOrange,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _allPermsDone
                        ? l10n.onboardingEnableAllDone
                        : l10n.onboardingPermsRequired,
                    style: const TextStyle(
                      fontWeight: ThalabType.semibold,
                      height: 1.5,
                    ),
                  ),
                ),
                if (_enablingAll)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _permRow(
            emoji: '🔔',
            title: l10n.onboardingPermNotificationsTitle,
            why: l10n.onboardingPermNotificationsWhy,
            granted: _notifOk,
            button: l10n.commonEnable,
            onTap: _askNotif,
          ),
          _permRow(
            emoji: '🔋',
            title: l10n.onboardingPermBatteryTitle,
            why: l10n.onboardingPermBatteryWhy,
            granted: _batteryOk,
            button: l10n.onboardingPermBatteryButton,
            onTap: _askBattery,
          ),
          if (_needsAutoStart)
            _permRow(
              emoji: '🚀',
              title: l10n.onboardingPermAutoStartTitle,
              why: l10n.onboardingPermAutoStartWhy,
              granted: _autoStartDone,
              button: l10n.onboardingPermAutoStartButton,
              onTap: _askAutoStart,
            ),
          _locationCard(muted),
          const SizedBox(height: 8),
          Text(
            l10n.onboardingMicNote,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 12, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _permRow({
    required String emoji,
    required String title,
    required String why,
    required bool granted,
    required String button,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final muted = thalabMuted(context);
    final l10n = AppLocalizations.of(context);
    const green = Color(0xFF5F6B52);
    return AnimatedContainer(
      duration: ThalabMotion.effective(context, ThalabMotion.navIndicator),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: ThalabRadius.xlAll,
        border: Border.all(
          color: granted
              ? green.withValues(alpha: 0.6)
              : theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Text(emoji, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  why,
                  style: TextStyle(color: muted, fontSize: 12, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: ThalabMotion.effective(
              context,
              ThalabMotion.navIndicator,
            ),
            child: granted
                ? Semantics(
                    key: const ValueKey('ok'),
                    label: l10n.onboardingPermActionLabel(
                      l10n.onboardingPermGranted,
                      title,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: green,
                      size: 28,
                    ),
                  )
                : Semantics(
                    key: const ValueKey('btn'),
                    label: l10n.onboardingPermActionLabel(button, title),
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: onTap,
                      child: Text(
                        button,
                        style: const TextStyle(fontWeight: ThalabType.semibold),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// بطاقة الموقع: اختيار ظاهر يدوي/فعلي، بحث مدينة عند اليدوي،
  /// وزر اعتماد واحد يعكس الاختيار فعليًا في المواقيت.
  Widget _locationCard(Color muted) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const green = Color(0xFF5F6B52);
    final query = _citySearch.text.trim();
    final cities = query.isEmpty
        ? offlineCityPresets.take(6).toList()
        : offlineCityPresets
              .where(
                (c) =>
                    c.name.contains(query) ||
                    c.country.contains(query) ||
                    c.nameEn.toLowerCase().contains(query.toLowerCase()),
              )
              .take(8)
              .toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: ThalabRadius.xlAll,
        border: Border.all(
          color: _locationAppliedForChosen
              ? green.withValues(alpha: 0.6)
              : theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ExcludeSemantics(
                child: Text('📍', style: TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.onboardingPermLocationTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.onboardingPermLocationWhy,
                      style: TextStyle(
                        color: muted,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              if (_locationAppliedForChosen)
                const Icon(Icons.check_circle_rounded, color: green, size: 28),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _locationMethodCard(
                  icon: Icons.location_city_rounded,
                  title: l10n.onboardingLocationManual,
                  sub: l10n.onboardingLocationManualSub,
                  selected: _locMethod == _LocationMethod.manual,
                  onTap: () =>
                      setState(() => _locMethod = _LocationMethod.manual),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _locationMethodCard(
                  icon: Icons.my_location_rounded,
                  title: l10n.onboardingLocationGps,
                  sub: l10n.onboardingLocationGpsSub,
                  selected: _locMethod == _LocationMethod.gps,
                  onTap: () => setState(() => _locMethod = _LocationMethod.gps),
                ),
              ),
            ],
          ),
          if (_locMethod == _LocationMethod.manual) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _citySearch,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: l10n.onboardingCitySearchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final w = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final city in cities)
                      SizedBox(width: w, child: _cityTile(city)),
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
            onPressed: _gpsBusy ? null : _applyChosenLocation,
            child: _gpsBusy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : Text(
                    _locationAppliedForChosen
                        ? l10n.onboardingLocationApplied(_appliedLocationLabel)
                        : l10n.onboardingLocationApply,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: ThalabType.bold),
                  ),
          ),
        ],
      ),
    );
  }

  /// بلاطة مدينة ثابتة المقاس في شبكة عمودين: أيقونة واسم
  /// وبلد وعلامة اختيار، بدل شرائح متفاوتة العرض عشوائية.
  Widget _cityTile(OfflineCityPreset city) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = thalabMuted(context);
    final selected = city.name == _city.name && city.country == _city.country;
    return PressableScale(
      onTap: () => setState(() => _city = city),
      semanticLabel: city.labelFor(l10n),
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withValues(alpha: 0.14)
              : ThalabPalette.background(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? ThalabTheme.foxOrange
                : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.location_on_rounded,
              size: 20,
              color: selected ? ThalabTheme.foxOrange : muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    city.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: ThalabType.bold,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    city.country,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(
                Icons.check_circle_rounded,
                size: 19,
                color: ThalabTheme.foxOrange,
              ),
          ],
        ),
      ),
    );
  }

  Widget _locationMethodCard({
    required IconData icon,
    required String title,
    required String sub,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final muted = thalabMuted(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: title,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withValues(alpha: 0.14)
              : ThalabPalette.background(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? ThalabTheme.foxOrange
                : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: selected ? ThalabTheme.foxOrange : muted,
              size: 22,
            ),
            const SizedBox(height: 7),
            Text(title, style: const TextStyle(fontWeight: ThalabType.bold)),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(color: muted, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  // 4) ملخص المفاتيح ومعاينة التحية والدخول.
  Widget _readyPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = _name.text.trim().isEmpty
        ? l10n.onboardingReadyDefaultName
        : _name.text.trim();
    final perms = <bool>[
      _notifOk,
      _batteryOk,
      _locationApplied,
      if (_needsAutoStart) _autoStartDone,
    ];
    final done = perms.where((e) => e).length;
    final isEnglish =
        LocaleController.instance.locale.value.languageCode == 'en';
    final mode = ThemeController.instance.mode.value;
    final appearance = switch (mode) {
      ThemeMode.light => l10n.themeLight,
      ThemeMode.dark => l10n.themeDark,
      ThemeMode.system => l10n.themeSystem,
    };
    return _scrollPage(
      Column(
        children: [
          const FoxMascot(size: 128, mood: FoxMood.happy),
          const SizedBox(height: 16),
          _keyLabel(l10n.onboardingKeyReady),
          const SizedBox(height: 8),
          _title(l10n.onboardingReadyTitle(name)),
          const SizedBox(height: 8),
          _sub(l10n.onboardingReadySummary, muted),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              children: [
                _summaryRow(
                  Icons.key_rounded,
                  l10n.onboardingSummaryName,
                  _name.text.trim().isEmpty
                      ? l10n.onboardingSummaryNotSet
                      : _name.text.trim(),
                  muted,
                ),
                _summaryRow(
                  Icons.key_rounded,
                  l10n.onboardingSummaryLanguageAppearance,
                  '${isEnglish ? l10n.settingsLanguageEnglish : l10n.settingsLanguageArabic} · $appearance',
                  muted,
                ),
                _summaryRow(
                  Icons.key_rounded,
                  l10n.onboardingSummaryPerms,
                  l10n.onboardingPermsCount(done, perms.length),
                  muted,
                ),
                _summaryRow(
                  Icons.key_rounded,
                  l10n.onboardingSummaryLocation,
                  _locationApplied
                      ? '${_appliedMethod == _LocationMethod.gps ? l10n.onboardingLocationGps : l10n.onboardingLocationManual} · $_appliedLocationLabel'
                      : l10n.onboardingSummaryNotSet,
                  muted,
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2E211A), Color(0xFF4A2E1B)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.onboardingGreetingPreview(name),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: ThalabType.heavy,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.onboardingGreetingSub,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const FoxMascot(
                  size: 56,
                  mood: FoxMood.happy,
                  showBadge: false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    IconData icon,
    String label,
    String value,
    Color muted, {
    bool last = false,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(
                  color: theme.dividerColor.withValues(alpha: 0.45),
                ),
              ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: ThalabTheme.foxOrange),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: ThalabType.semibold),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
