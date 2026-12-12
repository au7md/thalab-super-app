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

const int ramadanPagesTotal = 604;
const int ramadanMonth = 9;
const int ramadanDaysCount = 30;

/// أيام متبقية على أول رمضان القادم.
/// صفر في أول رمضان نفسه فقط؛ وداخل رمضان بعد يومه الأول (أو بعده)
/// تُحسب حتى رمضان العام التالي، فعلى المستدعي فحص الشهر بنفسه
/// إن أراد معاملة «رمضان الآن» معاملة خاصة.
int ramadanDaysUntil(HijriCalendar today, int hijriOffset) {
  final now = DateTime.now().add(Duration(days: hijriOffset));
  var targetYear = today.hYear;
  if (ramadanMonth < today.hMonth || (ramadanMonth == today.hMonth && 1 < today.hDay)) {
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

  final Map<String, bool> _today = {'fast': false, 'qiyam': false, 'sadaqa': false};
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
    final lat = prefs.getDouble('saved_lat') ?? prefs.getDouble('prayer_lat') ?? 30.0444;
    final lng = prefs.getDouble('saved_lng') ?? prefs.getDouble('prayer_lng') ?? 31.2357;
    final params = prayerParamsFor(lat, lng);
    params.madhab = Madhab.shafi;
    final pt = PrayerTimes(Coordinates(lat, lng), DateComponents.from(DateTime.now()), params);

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
  ({String label, DateTime target}) _nextEvent() {
    final pt = _pt!;
    final now = DateTime.now();
    if (now.isBefore(pt.fajr)) {
      return (label: 'متبقي على الإمساك', target: pt.fajr);
    }
    if (now.isBefore(pt.maghrib)) {
      return (label: 'متبقي على الإفطار', target: pt.maghrib);
    }
    return (label: 'متبقي على الإمساك', target: tomorrowFajr(pt, now));
  }

  String _countdown(DateTime target) {
    final d = target.difference(DateTime.now());
    final h = d.inHours.clamp(0, 99).toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  }

  @override
  Widget build(BuildContext context) {
    final h = _hijriNow(_hijriOffset);
    final inRamadan = h.hMonth == ramadanMonth;
    final dayNo = h.hDay;
    final daysLeft = ramadanDaysUntil(h, _hijriOffset);
    final perDay = (ramadanPagesTotal / ramadanDaysCount).ceil();
    final int startPage =
        inRamadan ? ((dayNo - 1) * perDay + 1).clamp(1, ramadanPagesTotal).toInt() : 1;
    final int endPage =
        inRamadan ? (dayNo * perDay).clamp(1, ramadanPagesTotal).toInt() : perDay;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('وضع رمضان')),
      body: !_loaded
          ? Center(child: CircularProgressIndicator(color: ThalabTheme.foxOrange))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                _header(inRamadan, dayNo, daysLeft),
                const SizedBox(height: 12),
                if (_pt != null) _imsakiaCard(),
                const SizedBox(height: 12),
                if (inRamadan) _wirdCard(startPage, endPage, perDay, dayNo),
                if (inRamadan) const SizedBox(height: 12),
                if (inRamadan) _trackerCard(dayNo),
                if (!inRamadan) _beforeRamadanNote(),
              ],
            ),
    );
  }

  Widget _header(bool inRamadan, int dayNo, int daysLeft) {
    final title = inRamadan
        ? 'اليوم $dayNo من رمضان'
        : (daysLeft <= 0 ? 'رمضان كريم' : 'متبقي $daysLeft يوم على رمضان');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F4C45), Color(0xFF1E7E6C)],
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
                Text(title,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(
                  inRamadan
                      ? 'تقبّل الله صيامك وقيامك'
                      : 'استعد لرمضان بنيّة صادقة وورد ثابت',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _imsakiaCard() {
    final next = _nextEvent();
    final pt = _pt!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('الإمساكية',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _timeTile('الإمساك (الفجر)', _fmt(pt.fajr), ThalabTheme.foxOrange)),
              const SizedBox(width: 10),
              Expanded(child: _timeTile('الإفطار (المغرب)', _fmt(pt.maghrib), const Color(0xFF1E7E6C))),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: Column(
              children: [
                Text(next.label,
                    style: TextStyle(fontSize: 12, color: thalabMuted(context))),
                const SizedBox(height: 4),
                Text(_countdown(next.target),
                    style: const TextStyle(
                        fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
              ],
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
          Text(label, style: TextStyle(fontSize: 11, color: thalabMuted(context))),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  Widget _wirdCard(int startPage, int endPage, int perDay, int dayNo) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('ورد اليوم من الختمة',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              ),
              Text('$dayNo / $ramadanDaysCount',
                  style: TextStyle(fontSize: 12, color: thalabMuted(context))),
            ],
          ),
          const SizedBox(height: 10),
          Text('من صفحة $startPage إلى صفحة $endPage  •  $perDay صفحة',
              style: TextStyle(fontSize: 13, color: thalabMuted(context))),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (dayNo / ramadanDaysCount).clamp(0.0, 1.0).toDouble(),
              minHeight: 6,
              backgroundColor: ThalabTheme.foxOrange.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(ThalabTheme.foxOrange),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ThalabTheme.foxOrange,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => AppRoutes.push(context, AppRoute.quran),
              icon: const Icon(Icons.menu_book_rounded),
              label: const Text('ابدأ ورد اليوم', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trackerCard(int dayNo) {
    final items = <({String key, String label, IconData icon, int total})>[
      (key: 'fast', label: 'الصيام', icon: Icons.restaurant_rounded, total: _fastDays),
      (key: 'qiyam', label: 'القيام', icon: Icons.nightlight_round, total: _qiyamDays),
      (key: 'sadaqa', label: 'الصدقة', icon: Icons.volunteer_activism_rounded, total: _sadaqaDays),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('عبادات اليوم',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final it in items) ...[
                Expanded(
                  child: _habitChip(
                    label: it.label,
                    icon: it.icon,
                    done: _today[it.key] ?? false,
                    subtitle: '${it.total} من $dayNo',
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
    final color = ThalabTheme.foxOrange;
    return InkWell(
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
            Icon(done ? Icons.check_circle_rounded : icon,
                color: done ? Colors.white : color, size: 26),
            const SizedBox(height: 6),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: done ? Colors.white : null,
                    fontSize: 13)),
            const SizedBox(height: 2),
            Text(subtitle,
                style: TextStyle(
                    fontSize: 10.5,
                    color: done ? Colors.white70 : thalabMuted(context))),
          ],
        ),
      ),
    );
  }

  Widget _beforeRamadanNote() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        'الورد اليومي ومتتبع الصيام والقيام والصدقة بيفتحوا تلقائياً أول يوم في رمضان.',
        style: TextStyle(fontSize: 12.5, height: 1.6, color: thalabMuted(context)),
      ),
    );
  }
}
