import 'dart:async';
import 'dart:io' show Platform;

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/haptics.dart';
import '../../core/pausable_ticker.dart';
import '../../core/adhan_sounds.dart';
import '../../core/fajr_pre_alarm.dart';
import '../../core/motion.dart';
import '../../core/muezzin_catalog.dart';
import '../../core/prayer_calc.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../more/vault2/vault2_picker.dart';

part 'notifications_hub_load.dart';
part 'notifications_hub_sounds.dart';
part 'notifications_hub_widgets.dart';
part 'notifications_hub_status.dart';
part 'notifications_hub_prayers.dart';
part 'notifications_hub_prayer_sheet.dart';
part 'notifications_hub_reminders.dart';
part 'notifications_hub_quiet.dart';

final List<_PrayerSpec> _prayers = [
  _PrayerSpec('fajr', Icons.wb_twilight_rounded, Color(0xFF5B4A8A)),
  _PrayerSpec('dhuhr', Icons.wb_sunny_rounded, Color(0xFFD59A2A)),
  _PrayerSpec('asr', Icons.wb_sunny_outlined, Color(0xFFF36B21)),
  _PrayerSpec('maghrib', Icons.nights_stay_outlined, Color(0xFFB83A18)),
  _PrayerSpec('isha', Icons.dark_mode_rounded, Color(0xFF78836A)),
];
const List<int> _beforeOptions = [0, 5, 10, 15, 30];
const List<int> _afterOptions = [0, 5, 10, 15, 20, 25, 30];
const List<int> _afterPrayerOptions = [5, 10, 15, 30];

/// مركز الإشعارات الموحد: كل تنبيهات رفيق في مكان واحد.
/// يقرأ ويكتب نفس مفاتيح SharedPreferences اللي بتقراها
/// الجدولة، فمفيش نسخ متكررة.
///
/// تنظيم هادئ بلا زحمة: هيرو صغير بالأذان القادم، وثلاثة
/// تبويبات فقط (الصلوات/الأذكار/المزيد) بلا تبويب أصوات وبلا
/// «قوة تنبيه» وبلا مفتاح رئيسي. كل صلاة بطاقتها المستقلة
/// بالحجم نفسه (الفجر ليس أكبر من غيره) تعرض مؤذنها وتنبيهَي
/// قبل/بعد في شرائح، وقلم بجوار مفتاح تفعيلها يفتح تخصيصها
/// المنظم في أقسام (المؤذن + قبل + بعد، وكل اختيار في كارت
/// منبثق). كل ذكر بطاقته المستقلة بنفس الأسلوب وحبة وقته
/// بجوار مفتاحه، بلا تكرار الوقت في الوصف. «المزيد» أقسام
/// مجمّعة بنفس اللغة البصرية (تنبيهات أخرى ومنها رمضان،
/// الهدوء والصوت، الصوت الخاص، الحالة والتشخيص أسفله).
/// منطق الجدولة والمفاتيح كما هي تمامًا؛ هذا تنظيم بصري فقط.
class NotificationsHubScreen extends StatefulWidget {
  const NotificationsHubScreen({super.key, this.initialTab = 0});

  /// 0 الصلوات، 1 الأذكار، 2 المزيد — المدخل السياقي يفتح تبويبه.
  final int initialTab;

  @override
  State<NotificationsHubScreen> createState() => _NotificationsHubScreenState();
}

class _PrayerSpec {
  final String key;
  final IconData icon;
  final Color color;
  const _PrayerSpec(this.key, this.icon, this.color);
}

class _NotificationsHubScreenState extends State<NotificationsHubScreen>
    with PausableTicker<NotificationsHubScreen>, WidgetsBindingObserver {
  bool _followRinger = true;

  /// قناة صوت الأذان: false قناة الإشعارات كالمعتاد، true قناة
  /// الوسائط (STREAM_MUSIC) فزرار الصوت يوطّي الأذان. و[volumeKeyStop]
  /// تابع لها: أي ضغطة زرار صوت أثناء الأذان توقّفه. يقرأهما
  /// النظام الأصلي من التفضيلات لحظة التشغيل، فلا إعادة جدولة.
  bool _mediaChannel = false;

  bool _volumeKeyStop = false;

  final Map<String, bool> _adhan = {};

  final Map<String, String> _muezzin = {};

  final Map<String, int> _before = {};

  final Map<String, int> _after = {};

  int _tab = 0;

  bool _fajrSpecial = false;

  FajrPreAlarmSettings _fajrPre = const FajrPreAlarmSettings();

  /// خيارات منبّه قبل الفجر الإضافية مفتوحة في الورقة؟
  bool _fajrPreAdvancedOpen = false;

  /// أذكار بعد الصلاة لكل فرض: تفعيله ودقائقه داخل تخصيص
  /// صلاته، لا سطرًا عامًا في تبويب الأذكار.
  final Map<String, bool> _prayerAdhkar = {};

  final Map<String, int> _prayerAdhkarMins = {};

  bool _dailyDhikr = false;

  int _dhikrH = 9, _dhikrM = 0;

  bool _ramadanNotif = true;

  bool _tasbihGoalNotif = true;

  bool _quietHours = false;

  int _quietH = 23, _quietM = 0;

  bool _azkarMorning = true;

  bool _azkarEvening = true;

  bool _azkarSleep = true;

  bool _azkarWaking = true;

  bool _wird = true;

  bool _hijriEvents = true;

  /// تنبيه سورة الكهف الأسبوعي (الجمعة صباحًا) ووقته.
  bool _fridayKahf = true;

  int _kahfH = RafiqNotificationsService.fridayKahfDefaultHour;
  int _kahfM = RafiqNotificationsService.fridayKahfDefaultMinute;

  int _wkH = 5,
      _wkM = 30,
      _mH = 6,
      _mM = 0,
      _eH = 16,
      _eM = 30,
      _sH = 22,
      _sM = 30,
      _wH = 20,
      _wM = 0;

  String? _previewing;

  int _volumePct = 100;

  /// الأصوات المتاحة على الجهاز: الافتراضي دايمًا، زائد
  /// المستوردة الموجودة ملفاتها.
  Set<String> _available = {AdhanSounds.defaultId, ...AdhanSounds.bundledIds};

  bool _migrationNoticeShown = false;

  /// أصوات الأذان المستوردة من المستخدم وحجم كل الأصوات على الجهاز.
  List<UserAdhanSound> _userSounds = const [];

  int _soundsStorageBytes = 0;

  bool _importingUserSound = false;

  PrayerTimes? _pt;

  PrayerTimes? _ptTomorrow;

  Timer? _ticker;

  /// تشخيص النظام (أذونات/بطارية/مجدول) — null لحد أول قراءة.
  /// يُقرأ عند فتح تبويب «المزيد» فقط (أو تحديث يدوي)، لا عند
  /// فتح المركز: قراءته ثقيلة (أصوات مستخدم قسرية + تشخيص
  /// أصلي + عدّ معلّقة) وكانت تنافس أول إطار للشاشة.
  Map<String, dynamic>? _diag;

  bool _diagStale = true;

  /// شارة إذن الهيرو وحدها: فحص خفيف واحد بدل التشخيص الكامل.
  /// وهي أيضًا حقيقة مفاتيح الإشعارات: مفتاح مفعَّل في التفضيلات
  /// وإذن أندرويد مقفول يظهر مقفولًا، لأن لا شيء سيصل فعلًا.
  bool _permOk = false;

  /// هل قُرئ إذن النظام مرة على الأقل؟ قبلها تعرض المفاتيح
  /// تفضيلها كما هو بدل وميض إطفاء ثم إضاءة عند أول فحص.
  bool _permChecked = false;

  String? _locName;

  bool _locIsDefault = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 2);
    // أصوات مستوردة معروفة من تحميل سابق تظهر فورًا بلا وميض،
    // ثم _refreshAvailable يتحقق من القرص ويحدّث.
    _userSounds = UserAdhanSounds.cached;
    _available = {
      AdhanSounds.defaultId,
      ...AdhanSounds.bundledIds,
      ..._userSounds.map((u) => u.id),
    };
    WidgetsBinding.instance.addObserver(this);
    _load();
    _refreshPermBadge();
    if (_tab == 2) _refreshDiagnostics();
    startTicker();
    bindTickerLifecycle();
  }

  @override
  void startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      setState(() {});
    });
  }

  @override
  void stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  @override
  void dispose() {
    unbindTickerLifecycle();
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    if (_previewing != null) {
      RafiqNotificationsService.instance.nativeAction('stop');
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // الرجوع من إعدادات النظام (منح إذن/استثناء بطارية) لازم ينعكس
    // فورًا في بطاقة الحالة، وإلا تفضل تعرض «مقفول» بعد ما اتفتح.
    if (state == AppLifecycleState.resumed) {
      _load();
      _refreshPermBadge();
      // التشخيص الكامل عند الرجوع فقط إن كان تبويبه ظاهرًا؛
      // غير ذلك يُعلَّم قديمًا ويُقرأ عند فتح «المزيد».
      if (_tab == 2) {
        _refreshDiagnostics();
      } else {
        _diagStale = true;
      }
    }
  }

  Widget _hero(AppLocalizations l10n) {
    final permOk = _permOk;
    final nextKey = _nextPrayerKey();
    final times = _timesMap();
    final nextTime = nextKey == null ? null : times?[nextKey];
    final nextLabel = nextKey == null
        ? _nextAdhanLine(l10n)
        : '${_prayerName(l10n, nextKey)}'
              '${nextTime == null ? '' : ' • '
                        '${_timeLabel(l10n, nextTime.hour, nextTime.minute)}'}';
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF131E3A), Color(0xFF3B2A6E)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.nightlight_round,
                color: Color(0xFFF2C66D),
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.notifHeroNext,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // سطر واحد للصلاة ووقتها، وتحته العدّ التنازلي
                  // وحده: كان سطر «الأذان الجاي» يكرر الاسم
                  // والوقت نفسهما مقصوصًا تحت العنوان.
                  Text(
                    nextLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      height: 1.35,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _nextAdhanRelative(l10n),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          permOk
                              ? Icons.check_circle_rounded
                              : Icons.warning_amber_rounded,
                          size: 14,
                          color: const Color(0xFFF2C66D),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            permOk
                                ? l10n.notifPermOkOffline
                                : l10n.notifPermCheckOffline,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              height: 1.4,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabs(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final labels = [
      l10n.notifTabPrayers,
      l10n.notifTabAdhkar,
      l10n.notifTabQuiet,
    ];
    final icons = [
      Icons.mosque_rounded,
      Icons.self_improvement_rounded,
      Icons.format_list_bulleted_rounded,
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: _tab == i,
                label: labels[i],
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Haptics.selectionClick();
                    setState(() => _tab = i);
                    if (i == 2 && (_diag == null || _diagStale)) {
                      _refreshDiagnostics();
                    }
                  },
                  child: AnimatedContainer(
                    duration: ThalabMotion.reduced(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _tab == i
                          ? ThalabPalette.accent(context)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    // بلا حدّ عرض يقصّ التسمية: الأيقونة تختفي
                    // عند الضيق/الخط الكبير وتبقى الكلمة كاملة.
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final showIcon =
                            constraints.maxWidth >= 104 &&
                            MediaQuery.textScalerOf(context).scale(1) <= 1.15;
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (showIcon) ...[
                              Icon(
                                icons[i],
                                size: 18,
                                color: _tab == i
                                    ? ThalabPalette.onAccent(context)
                                    : thalabMuted(context),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                labels[i],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  height: 1.3,
                                  color: _tab == i
                                      ? ThalabPalette.onAccent(context)
                                      : thalabMuted(context),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              l10n.notifHubTitle,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            Text(
              l10n.notifHubSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: thalabMuted(context),
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      // تدرّج «سماوي» المعتمد خلف الشاشة من خلفية التطبيق
      // نفسها؛ لا حاوية شفافة زائدة هنا.
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _hero(l10n),
          const SizedBox(height: 14),
          _tabs(l10n),
          const SizedBox(height: 6),
          if (_tab == 0)
            _prayersTab(l10n)
          else if (_tab == 1)
            _adhkarTab(l10n)
          else
            _quietTab(l10n),
        ],
      ),
    );
  }
}
