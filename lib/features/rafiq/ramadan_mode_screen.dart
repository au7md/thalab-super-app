import 'dart:async';

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_routes.dart';
import 'adhkar_hub_screen.dart';
import 'quran_screen.dart';
import 'tasbih_screen.dart';
import '../../core/prayer_calc.dart';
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

/// وضع رمضان: الإمساكية ومتتبع العبادات والأهداف.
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

  // ختمة رمضان: أجزاء منجزة وخطة جزء/جزأين يوميًا (بلا سجل صيام).
  Set<int> _juzDone = {};
  int _planPerDay = 1;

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
    final juzDone = (prefs.getStringList('ramadan_juz_done_$targetYear') ??
            const <String>[])
        .map(int.tryParse)
        .whereType<int>()
        .where((j) => j >= 1 && j <= 30)
        .toSet();
    final plan = (prefs.getInt('ramadan_khatma_plan') ?? 1).clamp(1, 2);
    if (!mounted) return;
    setState(() {
      _hijriOffset = offset;
      _lat = lat;
      _lng = lng;
      _usingDefaultLocation = savedLat == null || savedLng == null;
      _params = params;
      _timetable = timetable;
      _loadedDayKey = todayKey;
      _juzDone = juzDone;
      _planPerDay = plan;
      _loaded = true;
    });
  }

  String _fmt(DateTime t) => MaterialLocalizations.of(context)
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
          ? const Color(0xFF211E1A)
          : const Color(0xFFFFF7ED),
      appBar: AppBar(title: Text(l10n.ramadanTitle)),
      body: !_loaded
          ? Center(
              child: CircularProgressIndicator(color: const Color(0xFFB83A18)),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                _header(l10n, inRamadan, dayNo, daysLeft),
                const SizedBox(height: 12),
                if (pt != null) _imsakiaCard(l10n, pt),
                const SizedBox(height: 12),
                if (pt != null) _stationsCard(l10n, pt),
                const SizedBox(height: 12),
                _khatmaCard(l10n),
                const SizedBox(height: 12),
                _lastTenCard(l10n, inRamadan, dayNo, monthLength),
                const SizedBox(height: 12),
                _timetableCard(l10n, inRamadan, dayNo, monthLength),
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
        : (daysLeft <= 0
            ? l10n.ramadanKareem
            : l10n.ramadanUntilStart(daysLeft));
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF241A3D), Color(0xFF4B2A6E)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          const Icon(Icons.nightlight_round,
              color: Color(0xFFF7C948), size: 42),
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
                  '${l10n.ramadanSubtitle} • '
                  '${inRamadan ? l10n.ramadanHeaderIn : l10n.ramadanStartNote}',
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 12, height: 1.55),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFF7C948),
                      padding: EdgeInsets.zero),
                  onPressed: () =>
                      AppRoutes.push(context, AppRoute.notificationsHub),
                  icon: const Icon(Icons.notifications_rounded, size: 17),
                  label: Text(l10n.ramadanNotificationsEntry),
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
                  const Color(0xFFB83A18),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _timeTile(
                  l10n.ramadanIftarMaghrib,
                  _fmt(pt.maghrib),
                  const Color(0xFFF18A3C),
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
                ? const Color(0xFFB83A18).withValues(alpha: 0.12)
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
                  color: const Color(0xFFB83A18),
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

  Future<void> _toggleJuz(int juz) async {
    final h = _hijriNow(_hijriOffset);
    final year = ramadanTargetYear(h);
    setState(() {
      if (!_juzDone.remove(juz)) _juzDone.add(juz);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'ramadan_juz_done_$year', _juzDone.map((j) => '$j').toList()..sort());
  }

  Future<void> _setPlan(int perDay) async {
    setState(() => _planPerDay = perDay);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('ramadan_khatma_plan', perDay);
  }

  void _openAdhkar(String key) => Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => AdhkarHubScreen(initialCategoryKey: key)));

  /// محطات يوم الصائم: كل محطة تفتح مكانها (أذكار/مصحف/سبحة).
  Widget _stationsCard(AppLocalizations l10n, PrayerTimes pt) {
    final stations = <(IconData, String, String, String, VoidCallback)>[
      (
        Icons.nightlight_round,
        l10n.ramadanStationSuhur,
        l10n.ramadanStationSuhurSub,
        _fmt(pt.fajr),
        () => _openAdhkar('nawm')
      ),
      (
        Icons.wb_sunny_rounded,
        l10n.ramadanStationFajr,
        l10n.ramadanStationFajrSub,
        _fmt(pt.fajr),
        () => _openAdhkar('sabah')
      ),
      (
        Icons.menu_book_rounded,
        l10n.ramadanStationDuha,
        l10n.ramadanStationDuhaSub,
        _fmt(pt.sunrise),
        () => Navigator.push(context,
            MaterialPageRoute<void>(builder: (_) => const QuranScreen()))
      ),
      (
        Icons.wb_twilight_rounded,
        l10n.ramadanStationAsr,
        l10n.ramadanStationAsrSub,
        _fmt(pt.asr),
        () => _openAdhkar('masaa')
      ),
      (
        Icons.restaurant_rounded,
        l10n.ramadanStationIftar,
        l10n.ramadanStationIftarSub,
        _fmt(pt.maghrib),
        () => _openAdhkar('masaa')
      ),
      (
        Icons.mosque_rounded,
        l10n.ramadanStationTaraweeh,
        l10n.ramadanStationTaraweehSub,
        _fmt(pt.isha),
        () => Navigator.push(context,
            MaterialPageRoute<void>(builder: (_) => const TasbihScreen()))
      ),
      (
        Icons.star_rounded,
        l10n.ramadanStationWitr,
        l10n.ramadanStationWitrSub,
        _fmt(pt.isha),
        () => _openAdhkar('nawm')
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.ramadanDayStations,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 10),
        for (var i = 0; i < stations.length; i++)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: stations[i].$5,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                Column(children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: const Color(0xFFB83A18).withValues(alpha: 0.12),
                        shape: BoxShape.circle),
                    child: Icon(stations[i].$1,
                        size: 18, color: const Color(0xFFB83A18)),
                  ),
                  if (i < stations.length - 1)
                    Container(
                        width: 2,
                        height: 14,
                        color: const Color(0xFFD59A2A).withValues(alpha: 0.5)),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(stations[i].$2,
                            style:
                                const TextStyle(fontWeight: FontWeight.w900)),
                        Text(stations[i].$3,
                            style: TextStyle(
                                fontSize: 11.5, color: thalabMuted(context))),
                      ]),
                ),
                Text(stations[i].$4,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, color: Color(0xFFB83A18))),
                const Icon(Icons.chevron_left_rounded, size: 18),
              ]),
            ),
          ),
        Text(l10n.ramadanStationsNote,
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context))),
      ]),
    );
  }

  /// ختمة وورد: شبكة الأجزاء الثلاثين وخطة جزء/جزأين يوميًا.
  Widget _khatmaCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(l10n.ramadanKhatmaTitle,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 15))),
          Text(l10n.ramadanKhatmaProgress(_juzDone.length, 30),
              style: const TextStyle(
                  fontWeight: FontWeight.w900, color: Color(0xFFB83A18))),
        ]),
        const SizedBox(height: 4),
        Text(l10n.ramadanKhatmaTapHint,
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context))),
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
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _toggleJuz(j),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _juzDone.contains(j)
                          ? const Color(0xFF78836A)
                          : const Color(0xFFD59A2A).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: _juzDone.contains(j)
                              ? const Color(0xFF78836A)
                              : const Color(0xFFD59A2A)
                                  .withValues(alpha: 0.45)),
                    ),
                    child: _juzDone.contains(j)
                        ? const Icon(Icons.check_rounded,
                            color: Colors.white, size: 18)
                        : Text('$j',
                            style:
                                const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: ChoiceChip(
              label: Text('${l10n.ramadanPlanOne} • ${l10n.ramadanPlanOneSub}',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              selected: _planPerDay == 1,
              selectedColor: const Color(0xFFB83A18),
              labelStyle: TextStyle(
                  color: _planPerDay == 1 ? Colors.white : null,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold),
              onSelected: (_) => _setPlan(1),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ChoiceChip(
              label: Text('${l10n.ramadanPlanTwo} • ${l10n.ramadanPlanTwoSub}',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              selected: _planPerDay == 2,
              selectedColor: const Color(0xFFB83A18),
              labelStyle: TextStyle(
                  color: _planPerDay == 2 ? Colors.white : null,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold),
              onSelected: (_) => _setPlan(2),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.menu_book_rounded),
            label: Text(l10n.ramadanOpenMushaf),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute<void>(builder: (_) => const QuranScreen())),
          ),
        ),
      ]),
    );
  }

  /// العشر الأواخر: ليالٍ وترية مميزة ودعاء ليلة القدر بمصدره.
  Widget _lastTenCard(
      AppLocalizations l10n, bool inRamadan, int dayNo, int monthLength) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF241A3D), Color(0xFF2B3A67)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.nightlight_round, color: Color(0xFFF7C948)),
          const SizedBox(width: 8),
          Text(l10n.ramadanLastTenTitle,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16)),
        ]),
        const SizedBox(height: 6),
        Text(l10n.ramadanLastTenSub,
            style: const TextStyle(color: Colors.white70, height: 1.55)),
        const SizedBox(height: 12),
        Wrap(spacing: 7, runSpacing: 7, children: [
          for (var night = 21; night <= monthLength; night++)
            Container(
              width: 62,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: night.isOdd
                    ? const Color(0xFFF7C948).withValues(alpha: 0.22)
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: inRamadan && night == dayNo
                        ? const Color(0xFFF7C948)
                        : Colors.white24,
                    width: inRamadan && night == dayNo ? 2 : 1),
              ),
              child: Column(children: [
                Text('$night',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w900)),
                Text(
                    night == monthLength
                        ? l10n.ramadanNightFinal
                        : night.isOdd
                            ? l10n.ramadanNightOdd
                            : l10n.ramadanNightEven,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 10.5)),
              ]),
            ),
        ]),
        const SizedBox(height: 14),
        Text('«${l10n.ramadanQadrDua}»',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
                height: 1.7)),
        Text(l10n.ramadanQadrDuaSource,
            style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
        const SizedBox(height: 14),
        Text(l10n.ramadanNightProgram,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w900)),
        for (final (icon, title, sub, action)
            in <(IconData, String, String, VoidCallback)>[
          (
            Icons.star_rounded,
            l10n.ramadanProgramQiyam,
            l10n.ramadanProgramQiyamSub,
            () => _openAdhkar('nawm')
          ),
          (
            Icons.menu_book_rounded,
            l10n.ramadanProgramWird,
            '',
            () => Navigator.push(context,
                MaterialPageRoute<void>(builder: (_) => const QuranScreen()))
          ),
          (
            Icons.volunteer_activism_rounded,
            l10n.ramadanProgramSadaqa,
            l10n.ramadanProgramSadaqaSub,
            () => AppRoutes.push(context, AppRoute.notificationsHub)
          ),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: const Color(0xFFF7C948)),
            title: Text(title, style: const TextStyle(color: Colors.white)),
            subtitle: sub.isEmpty
                ? null
                : Text(sub, style: const TextStyle(color: Colors.white60)),
            trailing:
                const Icon(Icons.chevron_left_rounded, color: Colors.white60),
            onTap: action,
          ),
      ]),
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
                color: const Color(0xFFB83A18),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
