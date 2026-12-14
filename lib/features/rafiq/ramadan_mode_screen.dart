import 'dart:async';

import '../../core/app_routes.dart';

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/prayer_calc.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

const int ramadanPagesTotal = 604;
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

/// نطاق صفحات ورد اليوم من ختمة 604 صفحات موزّعة بالتساوي على أيام
/// الشهر الفعلية (29 أو 30)، بحيث ينتهي آخر يوم عند 604 تمامًا وتكون
/// النطاقات متصلة بلا فجوات أو تكرار.
({int start, int end, int pages}) ramadanWirdRange(int day, int monthLength) {
  final len = monthLength.clamp(1, 30);
  final d = day.clamp(1, len);
  final start = ((d - 1) * ramadanPagesTotal / len).floor() + 1;
  final end = (d * ramadanPagesTotal / len).floor();
  return (start: start, end: end, pages: end - start + 1);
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

/// وضع رمضان: الإمساكية، والورد اليومي، ومتتبع العبادات والأهداف.
///
/// مصدر البيانات (موثّق للمستخدم داخل الشاشة أيضًا): بداية رمضان وطوله
/// تقدير من تقويم أم القرى الحسابي (حزمة hijri) مع إزاحة المستخدم
/// الهجرية، وقد يختلفان عن الرؤية المحلية. الإمساك = الفجر والإفطار =
/// المغرب من حساب المواقيت نفسه ([prayerParamsFor]) للموقع المحفوظ،
/// بلا دقائق احتياطية مضافة؛ وتعديلات المستخدم اليدوية تسري عليهما.
class RamadanModeScreen extends StatefulWidget {
  const RamadanModeScreen({super.key});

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
  bool _loaded = false;
  bool _showTimetable = false;
  String _loadedDayKey = '';

  final Map<String, bool> _today = {
    'fast': false,
    'qiyam': false,
    'sadaqa': false,
  };
  final Map<String, int> _goals = {};
  int _fastDays = 0, _qiyamDays = 0, _sadaqaDays = 0;

  static const List<String> _kinds = ['fast', 'qiyam', 'sadaqa'];

  @override
  void initState() {
    super.initState();
    _load();
    // إعادة بناء دورية للعدّاد؛ وعند عبور منتصف الليل تُعاد القراءة
    // كاملة حتى لا تبقى مواعيد الأمس أو يوم هجري قديم على الشاشة.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      if (_dayKey(_hijriNow(_hijriOffset)) != _loadedDayKey) {
        _load();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  HijriCalendar _hijriNow(int offset) =>
      HijriCalendar.fromDate(DateTime.now().add(Duration(days: offset)));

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

    final todayKey = _dayKey(h);
    var fast = 0, qiyam = 0, sadaqa = 0;
    if (h.hMonth == ramadanMonth) {
      for (var d = 1; d <= h.hDay; d++) {
        final k = 'ramadan_${h.hYear}_${h.hMonth}_$d';
        if (prefs.getBool('${k}_fast') ?? false) fast++;
        if (prefs.getBool('${k}_qiyam') ?? false) qiyam++;
        if (prefs.getBool('${k}_sadaqa') ?? false) sadaqa++;
      }
    }
    if (!mounted) return;
    setState(() {
      _hijriOffset = offset;
      _lat = lat;
      _lng = lng;
      _usingDefaultLocation = savedLat == null || savedLng == null;
      _params = params;
      _timetable = timetable;
      _loadedDayKey = todayKey;
      _today['fast'] = prefs.getBool('${todayKey}_fast') ?? false;
      _today['qiyam'] = prefs.getBool('${todayKey}_qiyam') ?? false;
      _today['sadaqa'] = prefs.getBool('${todayKey}_sadaqa') ?? false;
      _fastDays = fast;
      _qiyamDays = qiyam;
      _sadaqaDays = sadaqa;
      for (final kind in _kinds) {
        _goals[kind] =
            (prefs.getInt('ramadan_goal_${kind}_$targetYear') ?? monthLength)
                .clamp(1, monthLength);
      }
      _loaded = true;
    });
  }

  Future<void> _toggle(String kind) async {
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    final h = _hijriNow(_hijriOffset);
    final next = !(_today[kind] ?? false);
    await prefs.setBool('${_dayKey(h)}_$kind', next);
    if (!mounted) return;
    setState(() => _today[kind] = next);
    _load();
  }

  Future<void> _changeGoal(String kind, int delta, int monthLength) async {
    Haptics.selectionClick();
    final h = _hijriNow(_hijriOffset);
    final targetYear = ramadanTargetYear(h);
    final next = ((_goals[kind] ?? monthLength) + delta).clamp(1, monthLength);
    if (next == _goals[kind]) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('ramadan_goal_${kind}_$targetYear', next);
    if (!mounted) return;
    setState(() => _goals[kind] = next);
  }

  String _fmt(DateTime t) =>
      MaterialLocalizations.of(context)
          .formatTimeOfDay(TimeOfDay.fromDateTime(t));

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  }

  BoxDecoration get _cardDecoration => BoxDecoration(
    color: _cardBg,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: _borderColor),
  );

  String _kindLabel(AppLocalizations l10n, String kind) => switch (kind) {
    'fast' => l10n.ramadanFast,
    'qiyam' => l10n.ramadanQiyam,
    _ => l10n.ramadanSadaqa,
  };

  int _kindTotal(String kind) => switch (kind) {
    'fast' => _fastDays,
    'qiyam' => _qiyamDays,
    _ => _sadaqaDays,
  };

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final h = _hijriNow(_hijriOffset);
    final inRamadan = h.hMonth == ramadanMonth;
    final dayNo = h.hDay;
    final daysLeft = ramadanDaysUntil(h, _hijriOffset);
    final monthLength = ramadanMonthLength(ramadanTargetYear(h));
    final wird = ramadanWirdRange(inRamadan ? dayNo : 1, monthLength);
    // مواعيد اليوم تُحسب عند كل بناء، فلا تبقى مواعيد الأمس بعد منتصف الليل.
    final params = _params;
    final pt = params == null
        ? null
        : PrayerTimes(
            Coordinates(_lat, _lng),
            DateComponents.from(DateTime.now()),
            params,
          );

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF100C1E)
          : const Color(0xFFFBF6EC),
      appBar: AppBar(title: Text(l10n.ramadanTitle)),
      body: !_loaded
          ? Center(
              child: CircularProgressIndicator(color: const Color(0xFF4B2A85)),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                _header(l10n, inRamadan, dayNo, daysLeft),
                const SizedBox(height: 12),
                if (pt != null) _imsakiaCard(l10n, pt),
                const SizedBox(height: 12),
                _timetableCard(l10n, inRamadan, dayNo, monthLength),
                const SizedBox(height: 12),
                if (inRamadan) ...[
                  _wirdCard(l10n, wird, dayNo, monthLength),
                  const SizedBox(height: 12),
                  _trackerCard(l10n, dayNo),
                  const SizedBox(height: 12),
                ],
                _goalsCard(l10n, inRamadan, monthLength),
                const SizedBox(height: 12),
                if (!inRamadan) ...[
                  _beforeRamadanNote(l10n),
                  const SizedBox(height: 12),
                ],
                _sourceCard(l10n, monthLength),
              ],
            ),
    );
  }

  Widget _header(
    AppLocalizations l10n,
    bool inRamadan,
    int dayNo,
    int daysLeft,
  ) {
    final title = inRamadan
        ? l10n.ramadanDayOf(dayNo)
        : (daysLeft <= 0 ? l10n.ramadanKareem : l10n.ramadanDaysLeft(daysLeft));
    return Container(
      padding: const EdgeInsets.all(18),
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
          const FoxMascot(size: 56, mood: FoxMood.praying, showBadge: false),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  inRamadan ? l10n.ramadanHeaderIn : l10n.ramadanHeaderBefore,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _imsakiaCard(AppLocalizations l10n, PrayerTimes pt) {
    final now = DateTime.now();
    final next = ramadanNextEvent(
      now: now,
      fajr: pt.fajr,
      maghrib: pt.maghrib,
      tomorrowFajrTime: tomorrowFajr(pt, now),
    );
    final label = next.kind == RamadanEventKind.imsak
        ? l10n.ramadanUntilImsak
        : l10n.ramadanUntilIftar;
    final remaining = next.target.difference(now);
    final totalMinutes = remaining.isNegative ? 0 : remaining.inMinutes;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ramadanImsakia,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _timeTile(
                  l10n.ramadanImsakFajr,
                  _fmt(pt.fajr),
                  const Color(0xFF4B2A85),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _timeTile(
                  l10n.ramadanIftarMaghrib,
                  _fmt(pt.maghrib),
                  const Color(0xFF3B2A6E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: Semantics(
              label: l10n.ramadanCountdownSemantics(
                label,
                totalMinutes ~/ 60,
                totalMinutes % 60,
              ),
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: thalabMuted(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatRamadanCountdown(remaining),
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeTile(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: thalabMuted(context)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// إمساكية الشهر كاملة من حساب المواقيت نفسه؛ الفتح والإغلاق بلا
  /// حركة أصلًا، فيحترم تقليل الحركة بطبيعته.
  Widget _timetableCard(
    AppLocalizations l10n,
    bool inRamadan,
    int dayNo,
    int monthLength,
  ) {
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
              _timetableRow(l10n, row, inRamadan && row.day == dayNo),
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
                ? const Color(0xFF4B2A85).withValues(alpha: 0.12)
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
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF4B2A85),
                ),
              ),
              const SizedBox(width: 14),
              Text(
                iftar,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF3B2A6E),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wirdCard(
    AppLocalizations l10n,
    ({int start, int end, int pages}) wird,
    int dayNo,
    int monthLength,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.ramadanWirdTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                '$dayNo / $monthLength',
                style: TextStyle(fontSize: 12, color: thalabMuted(context)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.ramadanWirdRange(wird.start, wird.end, wird.pages),
            style: TextStyle(fontSize: 13, color: thalabMuted(context)),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: l10n.ramadanWirdProgressSemantics(dayNo, monthLength),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (dayNo / monthLength).clamp(0.0, 1.0).toDouble(),
                minHeight: 6,
                backgroundColor: const Color(0xFF4B2A85)
                    .withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(
                  const Color(0xFF4B2A85),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF4B2A85),
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => AppRoutes.push(context, AppRoute.quran),
              icon: const Icon(Icons.menu_book_rounded),
              label: Text(
                l10n.ramadanWirdStart,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trackerCard(AppLocalizations l10n, int dayNo) {
    final items = <({String key, IconData icon})>[
      (key: 'fast', icon: Icons.restaurant_rounded),
      (key: 'qiyam', icon: Icons.nightlight_round),
      (key: 'sadaqa', icon: Icons.volunteer_activism_rounded),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ramadanTrackerTitle,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final it in items) ...[
                Expanded(
                  child: _habitChip(
                    label: _kindLabel(l10n, it.key),
                    icon: it.icon,
                    done: _today[it.key] ?? false,
                    subtitle: l10n.ramadanOfDays(_kindTotal(it.key), dayNo),
                    onTap: () => _toggle(it.key),
                  ),
                ),
                if (it.key != 'sadaqa') const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _habitChip({
    required String label,
    required IconData icon,
    required bool done,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final color = const Color(0xFF4B2A85);
    return Semantics(
      button: true,
      toggled: done,
      label:
          '$label${AppLocalizations.of(context).commonSemanticSeparator}$subtitle',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: BoxDecoration(
              color: done ? color : color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Column(
              children: [
                Icon(
                  done ? Icons.check_circle_rounded : icon,
                  color: done ? Colors.white : color,
                  size: 26,
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: done ? Colors.white : null,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: done ? Colors.white70 : thalabMuted(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// أهداف شخصية بعدد الأيام لكل عبادة، محفوظة لكل سنة هجرية على حدة
  /// (نفس نمط تخزين المتتبع)، وتُجهَّز قبل رمضان وتُتابَع أثناءه.
  Widget _goalsCard(AppLocalizations l10n, bool inRamadan, int monthLength) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ramadanGoalsTitle,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          const SizedBox(height: 6),
          for (final kind in _kinds)
            Row(
              children: [
                Expanded(
                  child: Text(
                    inRamadan
                        ? '${_kindLabel(l10n, kind)} • ${l10n.ramadanOfDays(_kindTotal(kind), _goals[kind] ?? monthLength)}'
                        : _kindLabel(l10n, kind),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.ramadanGoalDecrease(_kindLabel(l10n, kind)),
                  onPressed: (_goals[kind] ?? monthLength) <= 1
                      ? null
                      : () => _changeGoal(kind, -1, monthLength),
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
                Text(
                  l10n.ramadanGoalDays(_goals[kind] ?? monthLength),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                IconButton(
                  tooltip: l10n.ramadanGoalIncrease(_kindLabel(l10n, kind)),
                  onPressed: (_goals[kind] ?? monthLength) >= monthLength
                      ? null
                      : () => _changeGoal(kind, 1, monthLength),
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _beforeRamadanNote(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Text(
        l10n.ramadanBeforeNote,
        style: TextStyle(
          fontSize: 12.5,
          height: 1.6,
          color: thalabMuted(context),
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
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF4B2A85),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
