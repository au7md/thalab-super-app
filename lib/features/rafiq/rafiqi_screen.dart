import 'dart:async';

// material_ui migration is blocked: google_fonts and flutter_localizations
// still return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/locale_format.dart';
import '../../core/prayer_calc.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'adhkar_hub_screen.dart';
import 'hijri_events_screen.dart';
import 'notifications_hub_screen.dart';
import 'prayer_times_screen.dart';
import 'prayer_times_ui.dart';
import 'qibla_screen.dart';
import 'quran_screen.dart';
import 'ramadan_mode_screen.dart';
import 'tasbih_screen.dart';

/// شاشة «رفيقي»: يومك في مكان واحد (وردك • أذكارك • تنبيهاتك)
/// كما اعتُمدت بطاقتها في رفيق الرئيسية — غصن مريمي وبطاقات بيضاء
/// بزوايا مستديرة وشارات باستيل. كل الأرقام حقيقية من نفس مفاتيح
/// الحفظ التي تقرأها الرئيسية، وكل بطاقة تفتح شاشتها الأصلية؛
/// لا محتوى جديد ولا أقسام محذوفة تعود من هنا.
class RafiqiScreen extends StatefulWidget {
  const RafiqiScreen({super.key});

  @override
  State<RafiqiScreen> createState() => _RafiqiScreenState();
}

class _RafiqiScreenState extends State<RafiqiScreen> {
  Timer? _liveTimer;
  PrayerTimes? _prayerTimes;
  String _userName = '';
  String _locationName = offlineCityPresets.first.labelAr;
  int _hijriOffset = 0;
  int _lastMushafPage = 1;
  int _tasbihCurrent = 0;
  int _tasbihTarget = 33;
  int _adhkarDone = 0;
  int _adhkarTotal = 0;
  String _adhkarKey = 'sabah';
  String _adhkarTitle = '';

  @override
  void initState() {
    super.initState();
    _refresh();
    // عدّاد الصلاة القادمة حيّ ما دامت الشاشة هي الحالية فقط.
    _liveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    super.dispose();
  }

  /// نفس قاعدة الرئيسية لاختيار أذكار الوقت الحالي.
  String _timelyCategoryKey(PrayerTimes? pt) {
    final now = DateTime.now();
    if (pt != null) {
      for (final time in [pt.fajr, pt.dhuhr, pt.asr, pt.maghrib, pt.isha]) {
        final diff = now.difference(time);
        if (diff.inMinutes >= 0 && diff.inMinutes <= 30) return 'salah';
      }
    }
    final hour = now.hour;
    if (hour >= 4 && hour < 7) return 'istiqaz';
    if (hour >= 7 && hour < 15) return 'sabah';
    if (hour >= 15 && hour < 20) return 'masaa';
    return 'nawm';
  }

  Future<void> _refresh() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng = prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final pt = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(DateTime.now()),
      prayerParamsFor(lat, lng),
    );
    final timelyKey = _timelyCategoryKey(pt);
    final timelyCat =
        adhkarCategories().where((c) => c.key == timelyKey).firstOrNull;
    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month}-${now.day}';
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _prayerTimes = pt;
      _userName = (prefs.getString('user_name') ?? '').trim();
      _locationName =
          prefs.getString('saved_loc_name') ?? offlineCityPresets.first.labelAr;
      _hijriOffset = prefs.getInt('hijri_day_offset') ?? 0;
      _lastMushafPage = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
      _tasbihTarget =
          (prefs.getInt('tasbih_custom_target') ?? 33).clamp(1, 100000);
      final savedCurrent = prefs.getInt('tasbih_current') ?? 0;
      _tasbihCurrent = (savedCurrent < 0 || savedCurrent >= _tasbihTarget)
          ? 0
          : savedCurrent;
      _adhkarKey = timelyKey;
      _adhkarTitle = timelyCat?.titleFor(l10n) ?? '';
      _adhkarTotal = timelyCat?.items.length ?? 0;
      _adhkarDone = (prefs.getInt('adhkar_v2_${timelyKey}_$dateKey') ?? 0)
          .clamp(0, _adhkarTotal);
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _refresh();
  }

  String _prayerName(Prayer p) {
    final l10n = AppLocalizations.of(context);
    switch (p) {
      case Prayer.fajr:
      case Prayer.none:
        return l10n.prayerFajr;
      case Prayer.sunrise:
        return l10n.prayerSunrise;
      case Prayer.dhuhr:
        return l10n.prayerDhuhr;
      case Prayer.asr:
        return l10n.prayerAsr;
      case Prayer.maghrib:
        return l10n.prayerMaghrib;
      case Prayer.isha:
        return l10n.prayerIsha;
    }
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '--:--';
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final l10n = AppLocalizations.of(context);
    final period = dt.hour >= 12 ? l10n.rafiqHomePm : l10n.rafiqHomeAm;
    return '$h:$m $period';
  }

  double get _mushafProgress => (_lastMushafPage / 604).clamp(0.0, 1.0);
  double get _adhkarProgress =>
      _adhkarTotal == 0 ? 0 : (_adhkarDone / _adhkarTotal).clamp(0.0, 1.0);
  double get _tasbihProgress =>
      (_tasbihCurrent / _tasbihTarget).clamp(0.0, 1.0);
  double get _dayProgress =>
      (_mushafProgress + _adhkarProgress + _tasbihProgress) / 3;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final todayH = HijriCalendar.fromDate(
      now.add(Duration(days: _hijriOffset)),
    );
    final monthName = LocaleFormat.hijriMonthName(
      l10n,
      todayH.hMonth.clamp(1, 12),
    );
    final hijriText =
        l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear);
    final gregorianText =
        '${LocaleFormat.weekdayName(l10n, now.weekday)} ${now.day} '
        '${LocaleFormat.monthName(l10n, now.month)} ${now.year}';
    final ramadanDays = ramadanDaysUntil(todayH, _hijriOffset);
    final pt = _prayerTimes;
    final nextPrayer = pt?.nextPrayer() ?? Prayer.none;
    DateTime? nextTime = pt?.timeForPrayer(nextPrayer);
    if (nextPrayer == Prayer.none && pt != null) {
      nextTime = tomorrowFajr(pt, now);
    }
    final remaining =
        nextTime != null ? nextTime.difference(now) : Duration.zero;
    final remH = remaining.inHours.clamp(0, 23);
    final remM = (remaining.inMinutes % 60).clamp(0, 59);
    final remS = (remaining.inSeconds % 60).clamp(0, 59);
    final countdown =
        '$remH:${remM.toString().padLeft(2, '0')}:${remS.toString().padLeft(2, '0')}';
    final greeting = _userName.isEmpty
        ? l10n.rafiqHomeGreeting
        : l10n.rafiqHomeGreetingNamed(_userName);
    final ink = isDark ? FoxBrand.nightInk : FoxBrand.charcoal;
    final muted = isDark ? Colors.white60 : const Color(0xFF8A6A4F);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.rafiqHomeTileRafiqi)),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF17130F), Color(0xFF211912)]
                : const [Color(0xFFFFF7ED), Color(0xFFFDEEDD)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
          children: [
            FadeSlideIn(
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9F0DF)
                          .withValues(alpha: isDark ? 0.3 : 1),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.eco_rounded,
                      color: Color(0xFF4D6B3A),
                      size: 27,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                        Text(
                          l10n.rafiqiDayTitle,
                          style: TextStyle(
                            fontSize: 21,
                            height: 1.35,
                            fontWeight: FontWeight.w900,
                            color: ink,
                          ),
                        ),
                        Text(
                          l10n.rafiqiDaySubtitle,
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // بطاقة الصلاة الليلية نفسها كما في الرئيسية.
            FadeSlideIn(
              delay: const Duration(milliseconds: 60),
              child: PressableScale(
                semanticLabel:
                    '${l10n.rafiqHomeNextPrayer(_prayerName(nextPrayer))}'
                    '${l10n.commonSemanticSeparator}'
                    '${l10n.rafiqHomeRemainingToAdhan} $countdown',
                onTap: () => _open(const PrayerTimesScreen()),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF171126),
                        Color(0xFF2C1A2E),
                        Color(0xFF3B2417),
                      ],
                      stops: [0, 0.6, 1],
                    ),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.wb_sunny_rounded,
                                size: 20,
                                color: Color(0xFFFFB26B),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                l10n.rafiqHomeNextPrayer(
                                  _prayerName(nextPrayer),
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  resolveLocationLabel(l10n, _locationName),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          countdown,
                          textDirection: TextDirection.ltr,
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 46,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Text(
                        l10n.rafiqHomeUntilAdhan(
                          _prayerName(nextPrayer),
                          _formatTime(nextTime),
                        ),
                        textAlign: TextAlign.center,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 15),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.nightlight_round,
                                  size: 14,
                                  color: Color(0xFFFFB26B),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  hijriText,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFB26B),
                                shape: BoxShape.circle,
                              ),
                            ),
                            Text(
                              gregorianText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // تقدّم اليوم: متوسط الورد والأذكار والسبحة الحقيقي.
            FadeSlideIn(
              delay: const Duration(milliseconds: 110),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2B211B) : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: isDark
                      ? const []
                      : [
                          BoxShadow(
                            color:
                                const Color(0xFFB83A18).withValues(alpha: 0.06),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.rafiqiProgressTitle,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: ink,
                            ),
                          ),
                        ),
                        Text(
                          l10n.percentValue('${(_dayProgress * 100).round()}'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF4D6B3A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.rafiqiProgressDone((_dayProgress * 100).round()),
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: _dayProgress,
                        minHeight: 9,
                        backgroundColor: Colors.black.withValues(alpha: 0.08),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF4D6B3A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _DayRow(
              index: 0,
              icon: Icons.menu_book_rounded,
              bg: const Color(0xFFE9F0DF),
              fg: const Color(0xFF4D6B3A),
              title: l10n.rafiqiWirdTitle,
              value: l10n.rafiqiWirdValue(_lastMushafPage),
              subtitle: l10n.rafiqHomeMushafSub,
              progress: _mushafProgress,
              onTap: () => _open(const QuranScreen()),
            ),
            _DayRow(
              index: 1,
              icon: Icons.layers_rounded,
              bg: const Color(0xFFFFE4D1),
              fg: const Color(0xFFC2410C),
              title: l10n.rafiqiAdhkarTitle,
              value: _adhkarTitle.isEmpty
                  ? l10n.rafiqHomeAdhkarAll
                  : '$_adhkarTitle • '
                      '${l10n.rafiqHomeCountOf('$_adhkarDone', '$_adhkarTotal')}',
              subtitle: l10n.rafiqHomeNowTime,
              progress: _adhkarProgress,
              onTap: () => _open(
                AdhkarHubScreen(initialCategoryKey: _adhkarKey),
              ),
            ),
            _DayRow(
              index: 2,
              icon: Icons.radio_button_checked_rounded,
              bg: const Color(0xFFF1E9FF),
              fg: const Color(0xFF6D4AC8),
              title: l10n.rafiqiTasbihTitle,
              value: l10n.rafiqHomeCountOf(
                '$_tasbihCurrent',
                '$_tasbihTarget',
              ),
              subtitle: l10n.rafiqHomeQuickTasbih,
              progress: _tasbihProgress,
              onTap: () => _open(const TasbihScreen()),
            ),
            _DayRow(
              index: 3,
              icon: Icons.calendar_month_rounded,
              bg: const Color(0xFFE8EEFC),
              fg: const Color(0xFF3157A4),
              title: l10n.rafiqiCalendarTitle,
              value: hijriText,
              subtitle: gregorianText,
              progress: (todayH.hDay / 30).clamp(0.0, 1.0),
              onTap: () => _open(const HijriEventsScreen()),
            ),
            _DayRow(
              index: 4,
              icon: Icons.nightlight_round,
              bg: const Color(0xFFFFF1CF),
              fg: const Color(0xFF9A6A12),
              title: l10n.rafiqiRamadanTitle,
              value: todayH.hMonth == ramadanMonth
                  ? l10n.ramadanCardValueDay(todayH.hDay)
                  : (ramadanDays == 0
                      ? l10n.ramadanToday
                      : l10n.ramadanCardDaysValue(ramadanDays)),
              subtitle: todayH.hMonth == ramadanMonth || ramadanDays == 0
                  ? l10n.ramadanKareem
                  : l10n.ramadanCardUntilStart,
              progress: todayH.hMonth == ramadanMonth
                  ? (todayH.hDay / 30).clamp(0.0, 1.0)
                  : (1 - ramadanDays / 354).clamp(0.0, 1.0),
              onTap: () => _open(const RamadanModeScreen()),
            ),
            _DayRow(
              index: 5,
              icon: Icons.explore_rounded,
              bg: const Color(0xFFE0F2F1),
              fg: const Color(0xFF0F766E),
              title: l10n.rafiqiQiblaTitle,
              value: l10n.rafiqHomeQiblaReady,
              subtitle: l10n.rafiqiQiblaSub,
              progress: null,
              onTap: () => _open(const QiblaScreen()),
            ),
            _DayRow(
              index: 6,
              icon: Icons.notifications_none_rounded,
              bg: const Color(0xFFFFE4D1),
              fg: const Color(0xFFC2410C),
              title: l10n.rafiqiNotificationsTitle,
              value: l10n.notifHubTitle,
              subtitle: l10n.rafiqiNotificationsSub,
              progress: null,
              onTap: () => _open(const NotificationsHubScreen()),
            ),
          ],
        ),
      ),
    );
  }
}

/// صف بطاقة يوم واحد بنفس لغة بطاقات الرئيسية الست.
class _DayRow extends StatelessWidget {
  final int index;
  final IconData icon;
  final Color bg;
  final Color fg;
  final String title;
  final String value;
  final String subtitle;
  final double? progress;
  final VoidCallback onTap;

  const _DayRow({
    required this.index,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? FoxBrand.nightInk : FoxBrand.charcoal;
    final muted = isDark ? Colors.white60 : const Color(0xFF8A6A4F);
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: FadeSlideIn(
        delay: Duration(milliseconds: 140 + index * 45),
        child: PressableScale(
          semanticLabel:
              '$title${AppLocalizations.of(context).commonSemanticSeparator}'
              '$value${AppLocalizations.of(context).commonSemanticSeparator}'
              '$subtitle',
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2B211B) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: isDark
                  ? const []
                  : [
                      BoxShadow(
                        color: const Color(0xFFB83A18).withValues(alpha: 0.06),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: bg.withValues(alpha: isDark ? 0.3 : 1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(icon, color: fg, size: 23),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 16.5,
                              height: 1.4,
                              fontWeight: FontWeight.w900,
                              color: ink,
                            ),
                          ),
                          Text(
                            value,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              fontWeight: FontWeight.w800,
                              color: fg,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.5,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFFFFF7ED),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        color: fg,
                        size: 18,
                      ),
                    ),
                  ],
                ),
                if (progress != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: Colors.black.withValues(alpha: 0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(fg),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
