import 'dart:async';

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/transitions.dart';

import 'package:flutter/services.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_hub_screen.dart';
import 'quran_screen.dart';
import '../../core/prayer_calc.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

const int ramadanMonth = 9;

/// طول الشهر الافتراضي عند تعذّر قراءته من التقويم (لا يُفترض 30 دائمًا:
/// رمضان 29 أو 30 يومًا حسب تقويم أم القرى الحسابي، وقد تختلف الرؤية).
const int ramadanDaysFallback = 30;

/// أيام متبقية على أول رمضان القادم.
/// صفر في أول رمضان نفسه فقط؛ وداخل رمضان بعد يومه الأول (أو بعده)
/// تُحسب حتى رمضان العام التالي، فعلى المستدعي فحص الشهر بنفسه
/// إن أراد معاملة «رمضان الآن» معاملة خاصة.
///
/// [today] هو التاريخ الهجري المعروض (بعد إزاحة المستخدم [hijriOffset])،
/// و[now] الوقت المحلي الفعلي (قابل للحقن للاختبار). الإزاحة الموجبة تعني
/// أن المستخدم متقدّم يومًا، فيبدأ رمضان عنده قبل التاريخ الحسابي بيوم؛
/// لذلك يُزاح «اليوم» للأمام بدل إزاحة الهدف للخلف — النتيجة واحدة.
int ramadanDaysUntil(HijriCalendar today, int hijriOffset, {DateTime? now}) {
  final adjusted = (now ?? DateTime.now()).add(Duration(days: hijriOffset));
  var targetYear = today.hYear;
  if (ramadanMonth < today.hMonth ||
      (ramadanMonth == today.hMonth && 1 < today.hDay)) {
    targetYear++;
  }
  final g = HijriCalendar().hijriToGregorian(targetYear, ramadanMonth, 1);
  final target = DateTime(g.year, g.month, g.day);
  final todayClean = DateTime(adjusted.year, adjusted.month, adjusted.day);
  return (target.difference(todayClean).inHours / 24).round();
}

/// السنة الهجرية لرمضان الحالي أو القادم (لأغراض الإمساكية والأهداف).
int ramadanTargetYear(HijriCalendar today) =>
    today.hMonth > ramadanMonth ? today.hYear + 1 : today.hYear;

/// طول رمضان التقديري (29 أو 30) من بيانات تقويم أم القرى في حزمة hijri.
int ramadanMonthLength(int hijriYear) {
  final len = HijriCalendar().getDaysInMonth(hijriYear, ramadanMonth);
  return (len == 29 || len == 30) ? len : ramadanDaysFallback;
}

/// التاريخ الميلادي المحلي الذي يظهر فيه 1 رمضان للمستخدم: التاريخ
/// الحسابي من أم القرى مطروحًا منه إزاحته الهجرية.
DateTime ramadanStartGregorian(int hijriYear, int hijriOffset) {
  final g = HijriCalendar().hijriToGregorian(hijriYear, ramadanMonth, 1);
  return DateTime(g.year, g.month, g.day - hijriOffset);
}

enum RamadanEventKind { imsak, iftar }

/// الحدث القادم: قبل الفجر إمساك اليوم، وبين الفجر والمغرب إفطار اليوم،
/// وبعد المغرب إمساك الغد ([tomorrowFajrTime] محسوب لتاريخ الغد فعليًا).
({RamadanEventKind kind, DateTime target}) ramadanNextEvent({
  required DateTime now,
  required DateTime fajr,
  required DateTime maghrib,
  required DateTime tomorrowFajrTime,
}) {
  if (now.isBefore(fajr)) {
    return (kind: RamadanEventKind.imsak, target: fajr);
  }
  if (now.isBefore(maghrib)) {
    return (kind: RamadanEventKind.iftar, target: maghrib);
  }
  return (kind: RamadanEventKind.imsak, target: tomorrowFajrTime);
}

/// تنسيق العدّاد HH:MM؛ المدة السالبة (تجاوز الهدف قبل إعادة البناء)
/// تظهر 00:00 لا قيمة ملفوفة من باقي القسمة.
String formatRamadanCountdown(Duration d) {
  final totalMinutes = d.isNegative ? 0 : d.inMinutes;
  final h = (totalMinutes ~/ 60).toString().padLeft(2, '0');
  final m = (totalMinutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// صف واحد في إمساكية الشهر.
typedef RamadanDayRow = ({
  int day,
  DateTime date,
  DateTime imsak,
  DateTime iftar,
});

/// بوابة الانتظار: قبل رمضان (وأيضًا بعده حتى رمضان التالي) لا يظهر
/// إلا العدّ التنازلي؛ ومن أول يوم رمضان بالضبط يفتح الوضع الكامل.
bool ramadanIsWaiting(HijriCalendar today) => today.hMonth != ramadanMonth;

/// لحظة فتح الوضع الكامل: منتصف ليل أول رمضان بتوقيت المستخدم
/// (بعد إزاحة رؤية الهلال)، وهي هدف العدّ التنازلي في شاشة الانتظار.
DateTime ramadanGateTarget(HijriCalendar today, int hijriOffset) =>
    ramadanStartGregorian(ramadanTargetYear(today), hijriOffset);

/// أجزاء العدّ التنازلي الحي (يوم/ساعة/دقيقة/ثانية)؛ السالب صفر.
({int days, int hours, int minutes, int seconds}) ramadanCountdownParts(
  Duration d,
) {
  final s = d.isNegative ? 0 : d.inSeconds;
  return (
    days: s ~/ 86400,
    hours: (s % 86400) ~/ 3600,
    minutes: (s % 3600) ~/ 60,
    seconds: s % 60,
  );
}

/// محطة يوم الصائم الحالية (0 سحور … 6 وتر) من مواقيت اليوم نفسه.
int ramadanCurrentStation({
  required DateTime now,
  required DateTime fajr,
  required DateTime sunrise,
  required DateTime asr,
  required DateTime maghrib,
  required DateTime isha,
}) {
  if (now.isBefore(fajr)) return 0;
  if (now.isBefore(sunrise)) return 1;
  if (now.isBefore(asr)) return 2;
  if (now.isBefore(maghrib)) return 3;
  if (now.isBefore(isha)) return 4;
  if (now.isBefore(isha.add(const Duration(hours: 1)))) return 5;
  return 6;
}

/// وضع رمضان بمحاكاة أحمد المعتمدة:
///
/// - قبل الشهر: شاشة انتظار واحدة فقط (قوس محراب ليلي وهلال ذهبي
///   وعدّ تنازلي حي وتنبيها قبلها بأسبوع وليلة الرؤية) — لا تبويبات
///   ولا تكامل ظاهر.
/// - من أول يوم رمضان بالضبط (حسب إزاحة رؤية الهلال) تختفي شاشة
///   الانتظار تلقائيًا ويفتح الوضع الكامل بأربعة تبويبات كبسولة:
///   الهلال / يوم الصائم / الختمة / العشر الأواخر.
/// - بلا رمز لمعة نهائيًا، وبلا سجل صيام ولا إحصاءات.
///
/// مصدر البيانات: بداية رمضان وطوله تقدير من تقويم أم القرى الحسابي
/// (حزمة hijri) مع إزاحة المستخدم الهجرية، وقد يختلفان عن الرؤية
/// المحلية. الإمساك = الفجر والإفطار = المغرب من حساب المواقيت نفسه
/// ([prayerParamsFor]) للموقع المحفوظ، بلا دقائق احتياطية مضافة.
class RamadanModeScreen extends StatefulWidget {
  const RamadanModeScreen({super.key, this.nowOverride});

  /// حقن وقت للاختبار فقط (إثبات بوابة أول يوم رمضان)؛
  /// في التطبيق دائمًا null فيُستخدم وقت الجهاز.
  final DateTime? nowOverride;

  @override
  State<RamadanModeScreen> createState() => _RamadanModeScreenState();
}

class _RamadanModeScreenState extends State<RamadanModeScreen> {
  int _hijriOffset = 0;
  double _lat = 30.0444;
  double _lng = 31.2357;
  bool _usingDefaultLocation = true;
  CalculationParameters? _params;
  List<RamadanDayRow> _timetable = const [];
  Timer? _ticker;

  /// نبضة العدّاد معزولة: كل ثانية تُبنى خلايا العدّ (وبطل
  /// التبويب ومحطاته) فقط، لا الشاشة كلها.
  // late حتى تبدأ من _now() نفسه (حقن الاختبار nowOverride).
  late final ValueNotifier<DateTime> _tick = ValueNotifier<DateTime>(_now());
  bool _loaded = false;
  bool _showTimetable = false;
  String _loadedDayKey = '';
  int _tab = 0;

  // ختمة رمضان: أجزاء منجزة وخطة جزء/جزأين يوميًا (بلا سجل صيام).
  Set<int> _juzDone = {};
  int _planPerDay = 1;

  // تنبيهات المحاكاة (تُجدوَل فعليًا في خدمة إشعارات رفيق).
  bool _alertWeek = true;
  bool _alertSighting = true;
  bool _alertSuhoor = true;
  bool _alertIftar = true;
  bool _alertTaraweeh = true;
  bool _wirdReminder = true;
  int _wirdHour = 20;
  int _wirdMin = 0;
  bool _sadaqaReminder = true;

  int _selectedNight = 21;

  DateTime _now() => widget.nowOverride ?? DateTime.now();

  /// برنامج كل ليلة من العشر الأواخر على حدة (مفتاح الحفظ
  /// ramadan_program_<سنة>_<ليلة> كما كان لليوم الحالي).
  Map<int, Set<String>> _programByNight = {};
  int _programYear = 0;

  Set<String> get _programDone => _programByNight[_selectedNight] ?? const {};

  @override
  void initState() {
    super.initState();
    _load();
    // عدّ تنازلي حي كل ثانية؛ وعند عبور منتصف الليل تُعاد القراءة
    // كاملة — وهنا بالضبط تختفي بوابة الانتظار مع دخول ١ رمضان.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      // مغطاة بشاشة أخرى: لا عدّ تنازلي يُبنى بلا مشاهد؛ أول
      // نبضة بعد الرجوع تعيد القراءة إن عبر منتصف الليل.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      if (_dayKey(_hijriNow(_hijriOffset)) != _loadedDayKey) {
        _load();
      } else {
        _tick.value = _now();
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _tick.dispose();
    super.dispose();
  }

  HijriCalendar _hijriNow(int offset) =>
      HijriCalendar.fromDate(_now().add(Duration(days: offset)));

  String _dayKey(HijriCalendar h) => 'ramadan_${h.hYear}_${h.hMonth}_${h.hDay}';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final offset = prefs.getInt('hijri_day_offset') ?? 0;
    final savedLat =
        prefs.getDouble('saved_lat') ?? prefs.getDouble('prayer_lat');
    final savedLng =
        prefs.getDouble('saved_lng') ?? prefs.getDouble('prayer_lng');
    final lat = savedLat ?? 30.0444;
    final lng = savedLng ?? 31.2357;
    final params = prayerParamsFor(lat, lng);

    final h = _hijriNow(offset);
    final targetYear = ramadanTargetYear(h);
    final monthLength = ramadanMonthLength(targetYear);
    final start = ramadanStartGregorian(targetYear, offset);
    final coords = Coordinates(lat, lng);
    final timetable = <RamadanDayRow>[
      for (var d = 1; d <= monthLength; d++)
        () {
          final date = DateTime(start.year, start.month, start.day + d - 1);
          final pt = PrayerTimes(coords, DateComponents.from(date), params);
          return (day: d, date: date, imsak: pt.fajr, iftar: pt.maghrib);
        }(),
    ];

    final juzDone =
        (prefs.getStringList('ramadan_juz_done_$targetYear') ??
                const <String>[])
            .map(int.tryParse)
            .whereType<int>()
            .where((j) => j >= 1 && j <= 30)
            .toSet();
    final plan = (prefs.getInt('ramadan_khatma_plan') ?? 1).clamp(1, 2);
    final programByNight = <int, Set<String>>{
      for (var night = 21; night <= 30; night++)
        night:
            (prefs.getStringList('ramadan_program_${targetYear}_$night') ??
                    const <String>[])
                .toSet(),
    };
    if (!mounted) return;
    setState(() {
      _hijriOffset = offset;
      _lat = lat;
      _lng = lng;
      _usingDefaultLocation = savedLat == null || savedLng == null;
      _params = params;
      _timetable = timetable;
      _loadedDayKey = _dayKey(h);
      _juzDone = juzDone;
      _planPerDay = plan;
      _alertWeek = prefs.getBool('ramadan_alert_week') ?? true;
      _alertSighting = prefs.getBool('ramadan_alert_sighting') ?? true;
      _alertSuhoor = prefs.getBool('ramadan_alert_suhoor') ?? true;
      _alertIftar = prefs.getBool('ramadan_alert_iftar') ?? true;
      _alertTaraweeh = prefs.getBool('ramadan_alert_taraweeh') ?? true;
      _wirdReminder = prefs.getBool('notif_quran_wird') ?? true;
      _wirdHour = (prefs.getInt('notif_wird_hour') ?? 20).clamp(0, 23);
      _wirdMin = (prefs.getInt('notif_wird_min') ?? 0).clamp(0, 59);
      _sadaqaReminder = prefs.getBool('ramadan_sadaqa_reminder') ?? true;
      _programByNight = programByNight;
      _programYear = targetYear;
      if (h.hMonth == ramadanMonth && h.hDay >= 21) {
        _selectedNight = h.hDay;
      }
      _loaded = true;
    });
  }

  String _fmt(DateTime t) =>
      MaterialLocalizations.of(context)
          .formatTimeOfDay(TimeOfDay.fromDateTime(t));

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  String _fmtFullDate(DateTime d) =>
      MaterialLocalizations.of(context).formatFullDate(d);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg =>
      _isDark ? ThalabPalette.nightCard : const Color(0xFFFFFDF7);
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : const Color(0xFFF0DCB8);

  BoxDecoration get _cardDecoration => BoxDecoration(
    color: _cardBg,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: _borderColor),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF965F19).withValues(alpha: 0.08),
        blurRadius: 20,
        offset: const Offset(0, 8),
      ),
    ],
  );

  String _methodLabel(AppLocalizations l10n) =>
      switch (activeMethodKey(_lat, _lng)) {
        'egyptian' => l10n.methodEgyptian,
        'ummalqura' => l10n.methodUmmAlQura,
        'muslimworldleague' => l10n.methodMuslimWorldLeague,
        'karachi' => l10n.methodKarachi,
        'dubai' => l10n.methodDubai,
        'kuwait' => l10n.methodKuwait,
        'qatar' => l10n.methodQatar,
        'turkey' => l10n.methodTurkey,
        'northamerica' => l10n.methodNorthAmerica,
        _ => activeMethodLabel(l10n, _lat, _lng),
      };

  Future<void> _saveAlert(
    String key,
    bool value,
    void Function(bool) apply,
  ) async {
    setState(() => apply(value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    // الجدولة الفعلية في خدمة الإشعارات، لا مجرد حفظ المفتاح.
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_loaded) {
      return Scaffold(
        backgroundColor: const Color(0xFF141A33),
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFFF5C86B)),
        ),
      );
    }
    final h = _hijriNow(_hijriOffset);
    // البوابة: قبل رمضان شاشة الانتظار وحدها؛ أول يوم يفتح الكامل.
    if (ramadanIsWaiting(h)) return _waitingGate(l10n, h);
    return _fullMode(l10n, h);
  }

  // ---------------------------------------------------------------------
  // شاشة الانتظار (قبل رمضان فقط) — كما في المحاكاة الحقيقية بالضبط
  // ---------------------------------------------------------------------
  Widget _waitingGate(AppLocalizations l10n, HijriCalendar h) {
    final target = ramadanGateTarget(h, _hijriOffset);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.68),
            radius: 1.25,
            colors: [
              Color(0xFF5A3468),
              Color(0xFF2B2450),
              Color(0xFF141A33),
              Color(0xFF0D1226),
            ],
            stops: [0, 0.38, 0.72, 1],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              for (final (top, start) in const [
                (86.0, 44.0),
                (138.0, 52.0),
                (228.0, 28.0),
                (268.0, 34.0),
                (60.0, 110.0),
                (320.0, 60.0),
              ])
                PositionedDirectional(
                  top: top,
                  start: start,
                  child: Container(
                    width: 3,
                    height: 3,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE9B8).withValues(alpha: 0.75),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 2),
                    child: Row(
                      children: [
                        _gateBackButton(),
                        Expanded(
                          child: Text(
                            l10n.ramadanGateTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFFDF3DF),
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 40),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 26),
                      children: [
                        const SizedBox(height: 14),
                        Center(child: _arch(l10n, reduceMotion)),
                        const SizedBox(height: 22),
                        Text(
                          l10n.ramadanWaitingTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFFDF3DF),
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.ramadanWaitingDua,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFE8D9BD),
                            fontSize: 13.5,
                            height: 1.8,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ValueListenableBuilder<DateTime>(
                          valueListenable: _tick,
                          builder: (context, tickNow, _) {
                            final parts = ramadanCountdownParts(
                              target.difference(tickNow),
                            );
                            return Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _countCell(parts.days, l10n.ramadanCountDay),
                                  const SizedBox(width: 8),
                                  _countCell(
                                    parts.hours,
                                    l10n.ramadanCountHour,
                                    pad: true,
                                  ),
                                  const SizedBox(width: 8),
                                  _countCell(
                                    parts.minutes,
                                    l10n.ramadanCountMinute,
                                    pad: true,
                                  ),
                                  const SizedBox(width: 8),
                                  _countCell(
                                    parts.seconds,
                                    l10n.ramadanCountSecond,
                                    pad: true,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Text(
                              l10n.ramadanStartDate(
                                ramadanTargetYear(h),
                                _fmtFullDate(target),
                              ),
                              style: const TextStyle(
                                color: Color(0xFFFFE9B8),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.11),
                            ),
                          ),
                          child: Column(
                            children: [
                              _gateAlertRow(
                                l10n.ramadanAlertWeek,
                                l10n.ramadanAlertWeekSub,
                                _alertWeek,
                                (v) => _saveAlert(
                                  'ramadan_alert_week',
                                  v,
                                  (x) => _alertWeek = x,
                                ),
                                divider: true,
                              ),
                              _gateAlertRow(
                                l10n.ramadanAlertSighting,
                                l10n.ramadanAlertSightingSub,
                                _alertSighting,
                                (v) => _saveAlert(
                                  'ramadan_alert_sighting',
                                  v,
                                  (x) => _alertSighting = x,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.ramadanGateNote,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFB9A888),
                            fontSize: 11.5,
                            height: 1.7,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gateBackButton() {
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.maybePop(context),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.06),
            border: Border.all(color: Colors.white.withValues(alpha: 0.17)),
          ),
          child: Icon(
            thalabBackChevron(context),
            color: Color(0xFFFFE9B8),
            size: 22,
          ),
        ),
      ),
    );
  }

  /// قوس المحراب الليلي بالهلال الذهبي (238×272 في المحاكاة).
  Widget _arch(AppLocalizations l10n, bool reduceMotion) {
    final moon = Icon(
      Icons.nightlight_round,
      size: 92,
      color: const Color(0xFFF5C86B),
      shadows: [
        Shadow(
          color: const Color(0xFFF5C86B).withValues(alpha: 0.6),
          blurRadius: 34,
        ),
      ],
    );
    return Container(
      width: 238,
      height: 272,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.06),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFC9A24B).withValues(alpha: 0.53),
          width: 1.5,
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(130),
          topRight: Radius.circular(130),
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 50,
            offset: const Offset(0, 24),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (reduceMotion)
            moon
          else
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(seconds: 5),
              curve: Curves.easeInOut,
              builder: (_, t, child) => Transform.translate(
                offset: Offset(0, -6 * (t < 0.5 ? t * 2 : (1 - t) * 2)),
                child: child,
              ),
              child: moon,
            ),
          const SizedBox(height: 12),
          Text(
            l10n.ramadanWelcome,
            style: const TextStyle(
              color: Color(0xFFFFE9B8),
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _countCell(int value, String label, {bool pad = false}) {
    return Container(
      width: 68,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.19)),
      ),
      child: Column(
        children: [
          Text(
            pad ? value.toString().padLeft(2, '0') : '$value',
            style: const TextStyle(
              color: Color(0xFFFDF3DF),
              fontSize: 25,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFE8D9BD), fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  Widget _gateAlertRow(
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged, {
    bool divider = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: divider
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: 0.11)),
              ),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFFFDF3DF),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(
                    color: Color(0xFFCDBD9D),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF2E9E62),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFF4A4266),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // الوضع الكامل (من أول يوم رمضان) — أربعة تبويبات كبسولة
  // ---------------------------------------------------------------------
  Widget _fullMode(AppLocalizations l10n, HijriCalendar h) {
    final dayNo = h.hDay;
    final monthLength = ramadanMonthLength(h.hYear);
    final params = _params;
    final pt = params == null
        ? null
        : PrayerTimes(
            Coordinates(_lat, _lng),
            DateComponents.from(_now()),
            params,
          );
    final tabs = [
      l10n.ramadanTabCrescent,
      l10n.ramadanTabDay,
      l10n.ramadanTabKhatma,
      l10n.ramadanTabLastTen,
    ];
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  _roundBackButton(),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          l10n.ramadanGateTitle,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          l10n.ramadanHeroSub,
                          style: TextStyle(
                            fontSize: 12,
                            color: thalabMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _isDark
                    ? ThalabPalette.nightCard
                    : const Color(0xFFF3E4C8),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: _tab == i,
                        label: tabs[i],
                        child: InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => setState(() => _tab = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _tab == i ? _cardBg : Colors.transparent,
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: _tab == i
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF965F19)
                                            .withValues(alpha: 0.15),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              tabs[i],
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _tab == i
                                    ? const Color(0xFFC96A12)
                                    : thalabMuted(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
                children: switch (_tab) {
                  0 => _crescentTab(l10n, dayNo, monthLength, pt),
                  1 => _dayTab(l10n, dayNo, pt),
                  2 => _khatmaTab(l10n),
                  _ => _lastTenTab(l10n, dayNo, monthLength),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundBackButton() {
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.maybePop(context),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _cardBg,
            border: Border.all(color: _borderColor),
          ),
          child: Icon(
            thalabBackChevron(context),
            color: Color(0xFF8A5A1D),
            size: 22,
          ),
        ),
      ),
    );
  }

  Widget _hero({
    required IconData icon,
    required String title,
    required String sub,
    Widget? child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D2440), Color(0xFF3B2A5E), Color(0xFF5A3468)],
          stops: [0, 0.6, 1],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF231946).withValues(alpha: 0.28),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 44,
            color: const Color(0xFFF5C86B),
            shadows: [
              Shadow(
                color: const Color(0xFFF5C86B).withValues(alpha: 0.55),
                blurRadius: 22,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFFDF3DF),
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFE8D9BD), fontSize: 12.5),
          ),
          if (child != null) ...[const SizedBox(height: 14), child],
        ],
      ),
    );
  }

  Widget _heroCountCells(List<(int, String, bool)> cells) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _countCell(cells[i].$1, cells[i].$2, pad: cells[i].$3),
          ],
        ],
      ),
    );
  }

  // تبويب الهلال
  List<Widget> _crescentTab(
    AppLocalizations l10n,
    int dayNo,
    int monthLength,
    PrayerTimes? pt,
  ) {
    return [
      // البطل وحده يعاد بناؤه كل ثانية (العنوان والخلايا معًا
      // حتى لا يثبت «حتى الإفطار» بعد المغرب).
      ValueListenableBuilder<DateTime>(
        valueListenable: _tick,
        builder: (context, now, _) {
          final next = pt == null
              ? null
              : ramadanNextEvent(
                  now: now,
                  fajr: pt.fajr,
                  maghrib: pt.maghrib,
                  tomorrowFajrTime: tomorrowFajr(pt, now),
                );
          final parts = ramadanCountdownParts(
            next?.target.difference(now) ?? Duration.zero,
          );
          return _hero(
            icon: Icons.nightlight_round,
            title: next?.kind == RamadanEventKind.imsak
                ? l10n.ramadanUntilImsak
                : l10n.ramadanUntilIftar,
            sub: l10n.ramadanDayHeroSub(
              dayNo,
              pt == null ? '' : _fmt(pt.maghrib),
            ),
            child: _heroCountCells([
              (parts.hours + parts.days * 24, l10n.ramadanCountHour, true),
              (parts.minutes, l10n.ramadanCountMinute, true),
              (parts.seconds, l10n.ramadanCountSecond, true),
            ]),
          );
        },
      ),
      const SizedBox(height: 12),
      if (pt != null)
        Row(
          children: [
            Expanded(
              child: _miniTime(
                Icons.wb_twilight_rounded,
                l10n.ramadanIftarMaghrib,
                _fmt(pt.maghrib),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _miniTime(
                Icons.nightlight_round,
                l10n.ramadanSuhurEnds,
                _fmt(pt.fajr),
              ),
            ),
          ],
        ),
      const SizedBox(height: 10),
      _entry(
        Icons.schedule_rounded,
        const Color(0xFFFDEEDA),
        l10n.ramadanTabDay,
        l10n.ramadanEntryDaySub,
        () => setState(() => _tab = 1),
      ),
      _entry(
        Icons.menu_book_rounded,
        const Color(0xFFE3F2E7),
        l10n.ramadanEntryKhatma,
        l10n.ramadanKhatmaProgress(_juzDone.length, 30),
        () => setState(() => _tab = 2),
      ),
      _entry(
        Icons.nightlight_round,
        const Color(0xFFE9E4F6),
        l10n.ramadanTabLastTen,
        l10n.ramadanEntryTenSub,
        () => setState(() => _tab = 3),
      ),
      const SizedBox(height: 12),
      _alertsCard(l10n),
      const SizedBox(height: 12),
      _timetableCard(l10n, dayNo, monthLength),
      const SizedBox(height: 12),
      _sourceCard(l10n, monthLength),
      const SizedBox(height: 10),
      Text(
        l10n.ramadanTimesNote,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
      ),
    ];
  }

  Widget _miniTime(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration.copyWith(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFFC96A12), size: 24),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _entry(
    IconData icon,
    Color iconBg,
    String title,
    String sub,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDecoration.copyWith(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _isDark ? iconBg.withValues(alpha: 0.25) : iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: ThalabPalette.readable(context, ThalabPalette.gold),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      sub,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(thalabForwardChevron(context), size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _alertRow(
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged, {
    bool divider = true,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: divider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: _borderColor)),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  sub,
                  style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF2E9E62),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _alertsCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ramadanAlertsTitle,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          _alertRow(
            l10n.ramadanAlertWeekFull,
            l10n.ramadanAlertWeekSub,
            _alertWeek,
            (v) => _saveAlert('ramadan_alert_week', v, (x) => _alertWeek = x),
          ),
          _alertRow(
            l10n.ramadanAlertSightingFull,
            l10n.ramadanAlertSightingFullSub,
            _alertSighting,
            (v) => _saveAlert(
              'ramadan_alert_sighting',
              v,
              (x) => _alertSighting = x,
            ),
          ),
          _alertRow(
            l10n.ramadanAlertSuhoor,
            l10n.ramadanAlertSuhoorSub,
            _alertSuhoor,
            (v) =>
                _saveAlert('ramadan_alert_suhoor', v, (x) => _alertSuhoor = x),
          ),
          _alertRow(
            l10n.ramadanAlertIftar,
            l10n.ramadanAlertIftarSub,
            _alertIftar,
            (v) => _saveAlert('ramadan_alert_iftar', v, (x) => _alertIftar = x),
          ),
          _alertRow(
            l10n.ramadanAlertTaraweeh,
            l10n.ramadanAlertTaraweehSub,
            _alertTaraweeh,
            (v) => _saveAlert(
              'ramadan_alert_taraweeh',
              v,
              (x) => _alertTaraweeh = x,
            ),
            divider: false,
          ),
        ],
      ),
    );
  }

  // تبويب يوم الصائم
  List<Widget> _dayTab(AppLocalizations l10n, int dayNo, PrayerTimes? pt) {
    if (pt == null) return const [];
    final stations = <(IconData, String, String, String, VoidCallback)>[
      (
        Icons.nightlight_round,
        l10n.ramadanStationSuhur,
        l10n.ramadanStationSuhurSub,
        _fmt(pt.fajr),
        () => _openAdhkar('istiqaz'),
      ),
      (
        Icons.wb_sunny_rounded,
        l10n.ramadanStationFajr,
        l10n.ramadanStationFajrSub,
        _fmt(pt.fajr),
        () => _openAdhkar('sabah'),
      ),
      (
        Icons.menu_book_rounded,
        l10n.ramadanStationDuha,
        l10n.ramadanStationDuhaSub,
        _fmt(pt.sunrise),
        _openMushaf,
      ),
      (
        Icons.wb_twilight_rounded,
        l10n.ramadanStationAsr,
        l10n.ramadanStationAsrSub,
        _fmt(pt.asr),
        () => _openAdhkar('masaa'),
      ),
      (
        Icons.restaurant_rounded,
        l10n.ramadanStationIftar,
        l10n.ramadanStationIftarSub,
        _fmt(pt.maghrib),
        () => _openAdhkar('masaa'),
      ),
      (
        Icons.mosque_rounded,
        l10n.ramadanStationTaraweeh,
        l10n.ramadanStationTaraweehSub,
        _fmt(pt.isha),
        _openMushaf,
      ),
      (
        Icons.star_rounded,
        l10n.ramadanStationWitr,
        l10n.ramadanStationWitrSub,
        _fmt(pt.isha),
        () => _openAdhkar('nawm'),
      ),
    ];
    return [
      ValueListenableBuilder<DateTime>(
        valueListenable: _tick,
        builder: (context, now, _) {
          final next = ramadanNextEvent(
            now: now,
            fajr: pt.fajr,
            maghrib: pt.maghrib,
            tomorrowFajrTime: tomorrowFajr(pt, now),
          );
          final parts = ramadanCountdownParts(next.target.difference(now));
          return _hero(
            icon: Icons.wb_twilight_rounded,
            title: next.kind == RamadanEventKind.imsak
                ? l10n.ramadanUntilImsak
                : l10n.ramadanUntilIftar,
            sub: l10n.ramadanDayHeroSub(dayNo, _fmt(pt.maghrib)),
            child: _heroCountCells([
              (parts.hours + parts.days * 24, l10n.ramadanCountHour, true),
              (parts.minutes, l10n.ramadanCountMinute, true),
              (parts.seconds, l10n.ramadanCountSecond, true),
            ]),
          );
        },
      ),
      const SizedBox(height: 16),
      // تمييز المحطة الحالية يتبع النبضة وحده، بلا إعادة الشاشة.
      ValueListenableBuilder<DateTime>(
        valueListenable: _tick,
        builder: (context, now, _) {
          final current = ramadanCurrentStation(
            now: now,
            fajr: pt.fajr,
            sunrise: pt.sunrise,
            asr: pt.asr,
            maghrib: pt.maghrib,
            isha: pt.isha,
          );
          return Padding(
            padding: const EdgeInsetsDirectional.only(start: 34),
            child: Column(
              children: [
                for (var i = 0; i < stations.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        PositionedDirectional(
                          start: -34,
                          top: 0,
                          bottom: i == stations.length - 1 ? 24 : -10,
                          child: Container(
                            width: 3,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFFF5C86B),
                                  Color(0xFFE86A17),
                                  Color(0xFF3B2A5E),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          start: -39,
                          top: 22,
                          child: Container(
                            width: 13,
                            height: 13,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == current
                                  ? ThalabPalette.readable(
                                      context,
                                      ThalabPalette.accent(context),
                                    )
                                  : _cardBg,
                              border: Border.all(
                                color: const Color(0xFFE8A33D),
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: stations[i].$5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: _cardDecoration.copyWith(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: i == current
                                    ? ThalabPalette.readable(
                                        context,
                                        ThalabPalette.accent(context),
                                      )
                                    : _borderColor,
                              ),
                              boxShadow: i == current
                                  ? [
                                      BoxShadow(
                                        color: ThalabPalette.readable(
                                          context,
                                          ThalabPalette.accent(context),
                                        ).withValues(alpha: 0.16),
                                        blurRadius: 20,
                                        offset: const Offset(0, 8),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  stations[i].$1,
                                  color: const Color(0xFFC96A12),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              stations[i].$2,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          if (i == current) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 9,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: ThalabPalette.accent(
                                                  context,
                                                ).withValues(alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                l10n.ramadanNowBadge,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: ThalabPalette.readable(
                                                    context,
                                                    ThalabPalette.accent(
                                                      context,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        stations[i].$3,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: thalabMuted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  stations[i].$4,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFC96A12),
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      Text(
        l10n.ramadanDayNote,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
      ),
    ];
  }

  void _openAdhkar(String key) => Navigator.push(
    context,
    ThalabPageRoute<void>(
      builder: (_) => AdhkarHubScreen(initialCategoryKey: key),
    ),
  );

  Future<void> _openMushaf() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final page = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
    await Navigator.push(
      context,
      ThalabPageRoute<void>(builder: (_) => QuranScreen(initialPage: page)),
    );
  }

  // تبويب الختمة
  List<Widget> _khatmaTab(AppLocalizations l10n) {
    final done = _juzDone.length;
    final remaining = 30 - done;
    final percent = (done * 100 / 30).round();
    final daysToFinish = remaining == 0 ? 0 : (remaining / _planPerDay).ceil();
    final currentJuz = () {
      for (var j = 1; j <= 30; j++) {
        if (!_juzDone.contains(j)) return j;
      }
      return 30;
    }();
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration,
        child: Column(
          children: [
            const Icon(
              Icons.menu_book_rounded,
              color: Color(0xFFC96A12),
              size: 30,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.ramadanEntryKhatma,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              '${l10n.ramadanKhatmaProgress(done, 30)} • '
              '${l10n.ramadanKhatmaRemaining(remaining)}',
              style: TextStyle(color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: done / 30,
                minHeight: 9,
                backgroundColor: ThalabPalette.border(context),
                valueColor: const AlwaysStoppedAnimation(Color(0xFFE86A17)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.ramadanKhatmaPercent(percent),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.ramadanJuzGridTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.ramadanKhatmaTapHint,
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 6,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 7,
              crossAxisSpacing: 7,
              children: [
                for (var j = 1; j <= 30; j++)
                  Semantics(
                    button: true,
                    selected: _juzDone.contains(j),
                    label: l10n.mushafJuzTitle(j),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _toggleJuz(j),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: _juzDone.contains(j)
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFF2E9E62),
                                    Color(0xFF1F7A49),
                                  ],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                )
                              : null,
                          color: _juzDone.contains(j) ? null : _cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: j == currentJuz && !_juzDone.contains(j)
                                ? ThalabPalette.readable(
                                    context,
                                    ThalabPalette.accent(context),
                                  )
                                : _borderColor,
                            width: j == currentJuz && !_juzDone.contains(j)
                                ? 2
                                : 1,
                          ),
                        ),
                        child: _juzDone.contains(j)
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 18,
                              )
                            : Text(
                                '$j',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: j == currentJuz
                                      ? const Color(0xFFC96A12)
                                      : thalabMuted(context),
                                ),
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.ramadanPlanTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.ramadanPlanLine(
                _planPerDay == 1 ? l10n.ramadanPlanOne : l10n.ramadanPlanTwo,
                daysToFinish,
              ),
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _planChip(l10n.ramadanPlanOne, 1)),
                const SizedBox(width: 8),
                Expanded(child: _planChip(l10n.ramadanPlanTwo, 2)),
              ],
            ),
            const SizedBox(height: 8),
            _alertRow(
              l10n.ramadanWirdReminder,
              l10n.ramadanWirdReminderSub(
                _fmt(DateTime(2026, 1, 1, _wirdHour, _wirdMin)),
              ),
              _wirdReminder,
              (v) async {
                setState(() => _wirdReminder = v);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('notif_quran_wird', v);
                // لا نكتب فوق وقت ورد اختاره المستخدم في مركز
                // الإشعارات؛ التفعيل هنا يبدّل المفتاح فقط.
                RafiqNotificationsService.instance
                    .requestResyncFromSavedLocation();
              },
              divider: false,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
            minimumSize: const Size(0, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: _openMushaf,
          child: Text(
            l10n.ramadanCompleteWird,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    ];
  }

  Widget _planChip(String label, int perDay) {
    final selected = _planPerDay == perDay;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: () => _setPlan(perDay),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? ThalabPalette.accent(context) : _cardBg,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? Colors.transparent : _borderColor,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: selected
                  ? ThalabPalette.onAccent(context)
                  : thalabMuted(context),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleJuz(int juz) async {
    final year = _hijriNow(_hijriOffset).hYear;
    setState(() {
      if (!_juzDone.remove(juz)) _juzDone.add(juz);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'ramadan_juz_done_$year',
      _juzDone.map((j) => '$j').toList()..sort(),
    );
  }

  Future<void> _setPlan(int perDay) async {
    setState(() => _planPerDay = perDay);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('ramadan_khatma_plan', perDay);
  }

  // تبويب العشر الأواخر
  List<Widget> _lastTenTab(AppLocalizations l10n, int dayNo, int monthLength) {
    final inTen = dayNo >= 21;
    final nightDesc = _selectedNight == 21
        ? l10n.ramadanNightFirst
        : _selectedNight.isOdd
        ? l10n.ramadanNightOddDesc
        : l10n.ramadanNightEvenDesc;
    return [
      _hero(
        icon: Icons.nightlight_round,
        title: l10n.ramadanTabLastTen,
        sub: inTen
            ? l10n.ramadanLastTenNow(dayNo)
            : l10n.ramadanLastTenStartsIn(21 - dayNo),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.ramadanNightsTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.ramadanLastTenSub,
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 5,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.82,
              children: [
                for (var night = 21; night <= monthLength; night++)
                  Semantics(
                    button: true,
                    selected: _selectedNight == night,
                    label: l10n.ramadanNightLabel(night),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => _selectedNight = night),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: night.isOdd
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFF2A2F52),
                                    Color(0xFF4A3568),
                                  ],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                )
                              : null,
                          color: night.isOdd ? null : _cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _selectedNight == night
                                ? ThalabPalette.readable(
                                    context,
                                    ThalabPalette.accent(context),
                                  )
                                : _borderColor,
                            width: _selectedNight == night ? 2.5 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$night',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: night.isOdd
                                    ? const Color(0xFFFFE9B8)
                                    : thalabMuted(context),
                              ),
                            ),
                            Text(
                              night == monthLength
                                  ? l10n.ramadanNightFinal
                                  : night.isOdd
                                  ? l10n.ramadanNightOdd
                                  : l10n.ramadanNightEven,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: night.isOdd
                                    ? const Color(0xFFE8D9BD)
                                    : thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              nightDesc,
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration,
        child: Column(
          children: [
            Text(
              l10n.ramadanQadrDuaTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Text(
              '«${l10n.ramadanQadrDua}»',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.ramadanQadrDuaSource,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: const Color(0xFF8A5A1D),
                  side: BorderSide(color: _borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: l10n.ramadanQadrDua),
                  );
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.ramadanDuaCopied)),
                  );
                },
                child: Text(
                  l10n.ramadanCopyDua,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.ramadanNightProgram,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            for (final (key, title) in <(String, String)>[
              ('qiyam', l10n.ramadanProgramQiyam),
              ('wird', l10n.ramadanProgramWird),
              ('dua', l10n.ramadanProgramDua),
              ('sadaqa', l10n.ramadanProgramSadaqa),
            ])
              _programCheck(key, title),
            const SizedBox(height: 6),
            _alertRow(
              l10n.ramadanSadaqaReminder,
              l10n.ramadanSadaqaReminderSub(_fmt(DateTime(2026, 1, 1, 21))),
              _sadaqaReminder,
              (v) => _saveAlert(
                'ramadan_sadaqa_reminder',
                v,
                (x) => _sadaqaReminder = x,
              ),
              divider: false,
            ),
          ],
        ),
      ),
    ];
  }

  Widget _programCheck(String key, String title) {
    final done = _programDone.contains(key);
    return Semantics(
      button: true,
      selected: done,
      label: title,
      child: InkWell(
        onTap: () async {
          // التعليم لليلة المختارة نفسها لا ليوم اليوم مهما كانت.
          final night = _selectedNight;
          setState(() {
            final done = _programByNight.putIfAbsent(night, () => {});
            if (!done.remove(key)) done.add(key);
          });
          final prefs = await SharedPreferences.getInstance();
          await prefs.setStringList(
            'ramadan_program_${_programYear}_$night',
            (_programByNight[night] ?? const <String>{}).toList()..sort(),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: _borderColor)),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: done ? const Color(0xFF2E9E62) : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: done ? Colors.transparent : const Color(0xFFD8BE8E),
                    width: 2,
                  ),
                ),
                child: done
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 17,
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// إمساكية الشهر كاملة من حساب المواقيت نفسه.
  Widget _timetableCard(AppLocalizations l10n, int dayNo, int monthLength) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => setState(() => _showTimetable = !_showTimetable),
              icon: Icon(
                _showTimetable
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
              ),
              label: Text(
                _showTimetable
                    ? l10n.ramadanTimetableHide
                    : l10n.ramadanTimetableShow(monthLength),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          if (_showTimetable) ...[
            const SizedBox(height: 8),
            for (final row in _timetable)
              _timetableRow(l10n, row, row.day == dayNo),
          ],
        ],
      ),
    );
  }

  Widget _timetableRow(AppLocalizations l10n, RamadanDayRow row, bool isToday) {
    final imsak = _fmt(row.imsak);
    final iftar = _fmt(row.iftar);
    return Semantics(
      label: l10n.ramadanRowSemantics(
        row.day,
        _fmtDate(row.date),
        imsak,
        iftar,
      ),
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            color: isToday
                ? ThalabPalette.accent(context).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.ramadanTimetableDay(row.day, _fmtDate(row.date)) +
                      (isToday ? ' • ${l10n.ramadanToday}' : ''),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isToday ? FontWeight.w900 : FontWeight.w600,
                  ),
                ),
              ),
              Text(
                imsak,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB83A18),
                ),
              ),
              const SizedBox(width: 14),
              Text(
                iftar,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFF18A3C),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// توثيق صريح للمستخدم: مصدر التاريخ والمواعيد وحدود دقّتهما.
  Widget _sourceCard(AppLocalizations l10n, int monthLength) {
    final offsetText = _hijriOffset > 0 ? '+$_hijriOffset' : '$_hijriOffset';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ramadanSourceTitle,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.ramadanSourceBody(monthLength, offsetText, _methodLabel(l10n)),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: thalabMuted(context),
            ),
          ),
          if (_usingDefaultLocation) ...[
            const SizedBox(height: 8),
            Text(
              l10n.ramadanSourceDefaultLocation,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.6,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB83A18),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
