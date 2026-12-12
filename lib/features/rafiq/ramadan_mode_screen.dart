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

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/haptics.dart';
import '../../core/prayer_calc.dart';
import '../../core/ui_kit.dart';

const int ramadanPagesTotal = 604;
const int ramadanMonth = 9;
const int ramadanDaysCount = 30;

/// أيام متبقية على أول رمضان (صفر لو رمضان الآن).
int ramadanDaysUntil(HijriCalendar today, int hijriOffset) {
  final now = DateTime.now().add(Duration(days: hijriOffset));
  var targetYear = today.hYear;
  if (ramadanMonth < today.hMonth ||
      (ramadanMonth == today.hMonth && 1 < today.hDay)) {
    targetYear++;
  }
  final g = HijriCalendar().hijriToGregorian(targetYear, ramadanMonth, 1);
  final target = DateTime(g.year, g.month, g.day);
  final todayClean = DateTime(now.year, now.month, now.day);
  return (target.difference(todayClean).inHours / 24).round();
}

/// وضع رمضان: الإمساكية، والورد اليومي، ومتتبع العبادات.
class RamadanModeScreen extends StatefulWidget {
  const RamadanModeScreen({super.key});

  @override
  State<RamadanModeScreen> createState() => _RamadanModeScreenState();
}

class _RamadanModeScreenState extends State<RamadanModeScreen> {
  int _hijriOffset = 0;
  PrayerTimes? _pt;
  Timer? _ticker;
  bool _loaded = false;

  final Map<String, bool> _today = {
    'fast': false,
    'qiyam': false,
    'sadaqa': false
  };
  int _fastDays = 0, _qiyamDays = 0, _sadaqaDays = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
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
    final lat = prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng = prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final params = prayerParamsFor(lat, lng);
    params.madhab = Madhab.shafi;
    final pt = PrayerTimes(
        Coordinates(lat, lng), DateComponents.from(DateTime.now()), params);

    final h = _hijriNow(offset);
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
      _pt = pt;
      _today['fast'] = prefs.getBool('${todayKey}_fast') ?? false;
      _today['qiyam'] = prefs.getBool('${todayKey}_qiyam') ?? false;
      _today['sadaqa'] = prefs.getBool('${todayKey}_sadaqa') ?? false;
      _fastDays = fast;
      _qiyamDays = qiyam;
      _sadaqaDays = sadaqa;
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

  String _fmt(DateTime t) {
    final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h12:$m ${t.hour < 12 ? 'ص' : 'م'}';
  }

  /// الوقت المتبقي للإمساك أو الإفطار، مع اسم الحدث.
  ({String label, DateTime target}) _nextEvent({bool fasting = true}) {
    final pt = _pt!;
    final now = DateTime.now();
    // برّه رمضان مفيش إمساك ولا إفطار، فالعدّاد بيقول اسم الوقت اللي جاي.
    final fajrLabel = fasting ? 'متبقي على الإمساك' : 'متبقي على الفجر';
    final maghribLabel = fasting ? 'متبقي على الإفطار' : 'متبقي على المغرب';
    if (now.isBefore(pt.fajr)) {
      return (label: fajrLabel, target: pt.fajr);
    }
    if (now.isBefore(pt.maghrib)) {
      return (label: maghribLabel, target: pt.maghrib);
    }
    return (label: fajrLabel, target: pt.fajr.add(const Duration(days: 1)));
  }

  String _countdown(DateTime target) {
    final d = target.difference(DateTime.now());
    final h = d.inHours.clamp(0, 99).toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final h = _hijriNow(_hijriOffset);
    final inRamadan = h.hMonth == ramadanMonth;
    final dayNo = h.hDay;
    final daysLeft = ramadanDaysUntil(h, _hijriOffset);
    final perDay = (ramadanPagesTotal / ramadanDaysCount).ceil();
    final int startPage = inRamadan
        ? ((dayNo - 1) * perDay + 1).clamp(1, ramadanPagesTotal).toInt()
        : 1;
    final int endPage = inRamadan
        ? (dayNo * perDay).clamp(1, ramadanPagesTotal).toInt()
        : perDay;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('وضع رمضان')),
      body: !_loaded
          ? Center(
              child: CircularProgressIndicator(
                  color: ThalabPalette.accent(context)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                _header(inRamadan, dayNo, daysLeft),
                const SizedBox(height: 12),
                if (_pt != null) _imsakiaCard(inRamadan),
                const SizedBox(height: 12),
                if (!inRamadan) ...[
                  _readinessCard(),
                  const SizedBox(height: 12),
                ],
                _wirdCard(startPage, endPage, perDay, inRamadan ? dayNo : 1,
                    enabled: inRamadan),
                const SizedBox(height: 12),
                _trackerCard(inRamadan ? dayNo : 1, enabled: inRamadan),
              ],
            ),
    );
  }

  Widget _header(bool inRamadan, int dayNo, int daysLeft) {
    final title = inRamadan
        ? 'اليوم $dayNo من رمضان'
        : (daysLeft <= 0 ? 'رمضان كريم' : 'متبقي $daysLeft يوم على رمضان');
    return ThalabCard(
      kind: CardKind.calendar,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          ThalabIconChip(
              icon: Icons.nights_stay_rounded,
              color: DomainHue.calendar.of(context),
              size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: ThalabPalette.ink(context),
                        fontSize: 17,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(
                  inRamadan
                      ? 'تقبّل الله صيامك وقيامك'
                      : 'استعد لرمضان بنيّة صادقة وورد ثابت',
                  style: TextStyle(
                      color: ThalabPalette.inkSecondary(context), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// جوه رمضان دي إمساكية اليوم؛ برّه رمضان الأرقام هي مواقيت النهارده،
  /// فالعنوان بيقول كده بصراحة بدل ما يدّعي إنها إمساكية.
  Widget _imsakiaCard(bool inRamadan) {
    final next = _nextEvent(fasting: inRamadan);
    final pt = _pt!;
    return ThalabCard(
      kind: CardKind.calendar,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(inRamadan ? 'الإمساكية' : 'مواقيت اليوم',
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: _timeTile(inRamadan ? 'بداية الصيام' : 'الفجر',
                      _fmt(pt.fajr), next.target.isAtSameMomentAs(pt.fajr))),
              const SizedBox(width: 10),
              Expanded(
                  child: _timeTile(
                      inRamadan ? 'الإفطار' : 'المغرب',
                      _fmt(pt.maghrib),
                      next.target.isAtSameMomentAs(pt.maghrib))),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: Column(
              children: [
                Text(next.label,
                    style:
                        TextStyle(fontSize: 12, color: thalabMuted(context))),
                const SizedBox(height: 4),
                Text(_countdown(next.target),
                    style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// خانة وقت واحدة. المميّزة هي اللي العدّاد بيعدّ لها بس — التمييزين
  /// مع بعض بيعملوا تنافس ومستخدم مش عارف إيه اللي جاي.
  Widget _timeTile(String label, String value, bool highlight) {
    final hue = DomainHue.calendar.of(context);
    final tint = highlight ? hue : ThalabPalette.inkSecondary(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: highlight ? 0.16 : 0.06),
        borderRadius: BorderRadius.circular(ThalabRadius.inner),
        border:
            Border.all(color: tint.withValues(alpha: highlight ? 0.5 : 0.16)),
      ),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: ThalabPalette.inkSecondary(context))),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: highlight
                      ? ThalabPalette.accentInk(context)
                      : ThalabPalette.inkSecondary(context))),
        ],
      ),
    );
  }

  Widget _wirdCard(int startPage, int endPage, int perDay, int dayNo,
      {bool enabled = true}) {
    return ThalabCard(
      kind: CardKind.quran,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('ورد اليوم من الختمة',
                    style:
                        TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              ),
              Text('اليوم $dayNo من $ramadanDaysCount',
                  style: TextStyle(fontSize: 12, color: thalabMuted(context))),
            ],
          ),
          if (!enabled) _reasonPill('يفتح أول يوم رمضان'),
          const SizedBox(height: 10),
          Text('من صفحة $startPage إلى صفحة $endPage  •  $perDay صفحة',
              style: TextStyle(fontSize: 13, color: thalabMuted(context))),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            // مسار محايد + اتجاه RTL صريح: في العربي التعبئة بتبدأ من اليمين،
            // ومسار بلون الأكسنت الباهت كان بيقرأ كأن الشريط مليان.
            // مسار محايد + RTL صريح: في العربي التعبئة بتبدأ من اليمين،
            // ومسار بلون الأكسنت الباهت كان بيقرأ كأن الشريط مليان.
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: LinearProgressIndicator(
                value: (dayNo / ramadanDaysCount).clamp(0.0, 1.0).toDouble(),
                minHeight: 6,
                backgroundColor: ThalabPalette.line(context),
                valueColor: AlwaysStoppedAnimation<Color>(
                    ThalabPalette.accent(context)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: enabled
                    ? ThalabPalette.accent(context)
                    : ThalabPalette.surfaceSunken(context),
                foregroundColor: enabled
                    ? ThalabPalette.onAccent(context)
                    : ThalabPalette.inkSecondary(context),
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: enabled
                  ? () => AppRoutes.push(context, AppRoute.quran)
                  : null,
              icon: const Icon(Icons.menu_book_rounded),
              // السبب مكتوب فوق في سطر القفل؛ الزرار بيسمّي الفعل بس.
              label: const Text('ابدأ ورد اليوم',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trackerCard(int dayNo, {bool enabled = true}) {
    final items = <({String key, String label, IconData icon, int total})>[
      (
        key: 'fast',
        label: 'الصيام',
        icon: Icons.restaurant_rounded,
        total: _fastDays
      ),
      (
        key: 'qiyam',
        label: 'القيام',
        icon: Icons.nightlight_round,
        total: _qiyamDays
      ),
      (
        key: 'sadaqa',
        label: 'الصدقة',
        icon: Icons.volunteer_activism_rounded,
        total: _sadaqaDays
      ),
    ];
    return ThalabCard(
      kind: CardKind.calendar,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('عبادات اليوم',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          if (!enabled) _reasonPill('يفتح أول يوم رمضان'),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final it in items) ...[
                Expanded(
                  child: _habitChip(
                    label: it.label,
                    icon: it.icon,
                    done: enabled && (_today[it.key] ?? false),
                    subtitle: enabled ? '${it.total} من $dayNo' : 'لسه',
                    onTap: enabled ? () => _toggle(it.key) : () {},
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
    final color = ThalabPalette.accent(context);
    return InkWell(
      borderRadius: BorderRadius.circular(ThalabRadius.inner),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: done ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(ThalabRadius.inner),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          children: [
            Icon(done ? Icons.check_circle_rounded : icon,
                color: done ? ThalabPalette.on(color) : color, size: 26),
            const SizedBox(height: 6),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: done ? ThalabPalette.on(color) : null,
                    fontSize: 13)),
            const SizedBox(height: 2),
            Text(subtitle,
                style: TextStyle(
                    fontSize: 10.5,
                    // مفيش شفافية على نص فوق سطح مليان (بتكسر التباين).
                    color:
                        done ? ThalabPalette.on(color) : thalabMuted(context))),
          ],
        ),
      ),
    );
  }

  /// سبب إن الحاجة لسه مفتتحتش — نص مقروء، مش شفافية على الكارت كله.
  Widget _reasonPill(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.lock_clock_rounded,
              size: 13, color: ThalabPalette.inkSecondary(context)),
          const SizedBox(width: 5),
          Text(text,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: ThalabPalette.inkSecondary(context))),
        ],
      ),
    );
  }

  /// استعداد رمضان: حاجات حقيقية تتعمل دلوقتي، مش مكان فاضي.
  Widget _readinessCard() {
    final hue = DomainHue.calendar.of(context);
    final rows = <({IconData icon, String title, String sub, AppRoute to})>[
      (
        icon: Icons.menu_book_rounded,
        title: 'وردك من القرآن',
        sub: 'اختار هدف الختمة قبل ما الشهر يبدأ',
        to: AppRoute.quran
      ),
      (
        icon: Icons.auto_stories_rounded,
        title: 'أذكار الصباح والمساء',
        sub: 'ثبّت ورد الأذكار من دلوقتي',
        to: AppRoute.adhkar
      ),
      (
        icon: Icons.notifications_active_rounded,
        title: 'تنبيهات رمضان',
        sub: 'السحور والإفطار قبل معادهم',
        to: AppRoute.notificationsHub
      ),
    ];
    return ThalabCard(
      kind: CardKind.calendar,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('استعدادك لرمضان',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 4),
          Text('ثلاث حاجات تخلصها قبل أول يوم وتبقى جاهز',
              style: TextStyle(
                  fontSize: 11.5, color: ThalabPalette.inkTertiary(context))),
          const SizedBox(height: 8),
          for (final r in rows)
            InkWell(
              borderRadius: BorderRadius.circular(ThalabRadius.inner),
              onTap: () => AppRoutes.push(context, r.to),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    ThalabIconChip(icon: r.icon, color: hue, size: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.title,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: ThalabPalette.ink(context))),
                          Text(r.sub,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: ThalabPalette.inkTertiary(context))),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_left_rounded,
                        textDirection: TextDirection.ltr,
                        size: 18,
                        color: ThalabPalette.inkTertiary(context)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
