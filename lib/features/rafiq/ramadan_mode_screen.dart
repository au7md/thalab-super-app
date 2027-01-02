import 'dart:async';

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/labelled_switch.dart';

import '../../core/transitions.dart';
import '../../core/pausable_ticker.dart';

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
part 'ramadan_logic.dart';
part 'ramadan_gate.dart';
part 'ramadan_full.dart';
part 'ramadan_crescent.dart';
part 'ramadan_day.dart';
part 'ramadan_khatma.dart';
part 'ramadan_lastten.dart';
part 'ramadan_timetable.dart';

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

class _RamadanModeScreenState extends State<RamadanModeScreen>
    with PausableTicker<RamadanModeScreen> {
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
    startTicker();
    bindTickerLifecycle();
  }

  @override
  void startTicker() {
    _ticker?.cancel();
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
  void stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  @override
  void dispose() {
    unbindTickerLifecycle();
    _ticker?.cancel();
    _tick.dispose();
    super.dispose();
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
}
