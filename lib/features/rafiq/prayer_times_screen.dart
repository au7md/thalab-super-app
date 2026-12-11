import 'dart:async';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import '../../core/app_routes.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/haptics.dart';
import 'package:adhan/adhan.dart';
import '../../core/prayer_calc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/fox_mascot.dart';
import '../../core/ui_kit.dart';
import 'prayer_location_sheet.dart';
import 'prayer_times_ui.dart';
import 'adhkar_screen.dart';
import 'hijri_events_screen.dart';

class PrayerTimesScreen extends StatefulWidget {
  final int initialTab;
  const PrayerTimesScreen({super.key, this.initialTab = 0});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  /// تنبيه "خدمة الموقع غير مفعّلة" يظهر مرة واحدة فقط في كل تشغيل.
  static bool _locationWarned = false;

  PrayerTimes? _prayerTimes;
  Coordinates _coords = Coordinates(30.0444, 31.2357);
  String _locationLabel = 'القاهرة، مصر';
  String _locationMode = 'أوفلاين';
  bool _isLoadingLocation = false;
  int _hijriOffset = 0;
  Timer? _countdownTimer;

  Map<String, int> _todayPrayerStatus = {
    'fajr': 0,
    'dhuhr': 0,
    'asr': 0,
    'maghrib': 0,
    'isha': 0,
  };
  Map<String, bool> _todaySunnahDone = {
    'fajr': false,
    'dhuhr': false,
    'asr': false,
    'maghrib': false,
    'isha': false,
  };
  int _totalPrayerPoints = 0;

  final ScrollController _scroll = ScrollController();
  final GlobalKey _trackerKey = GlobalKey();
  final Set<String> _openDetails = <String>{};

  static const List<String> _hijriMonthsAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  @override
  void initState() {
    super.initState();
    _initAllData();
    if (widget.initialTab == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _trackerKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor => _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  String get _todayDateKey {
    final now = DateTime.now();
    return '${now.year}_${now.month}_${now.day}';
  }

  Future<void> _initAllData() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    final savedLocName = prefs.getString('saved_loc_name');
    final savedMode = prefs.getString('saved_loc_mode') ?? 'أوفلاين';
    final offset = prefs.getInt('hijri_day_offset') ?? 0;

    if (lat != null && lng != null) {
      _coords = Coordinates(lat, lng);
      _locationLabel = savedLocName ?? _nearestOfflineCityName(lat, lng);
      _locationMode = savedMode;
    }
    _hijriOffset = offset;

    final dateKey = _todayDateKey;
    final keys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
    final loadedStatus = <String, int>{};
    final loadedSunnah = <String, bool>{};

    for (final k in keys) {
      loadedStatus[k] = prefs.getInt('prayer_log_${dateKey}_$k') ?? 0;
      loadedSunnah[k] = prefs.getBool('sunnah_log_${dateKey}_$k') ?? false;
    }

    setState(() {
      _todayPrayerStatus = loadedStatus;
      _todaySunnahDone = loadedSunnah;
      _totalPrayerPoints = prefs.getInt('total_prayer_points') ?? 0;
    });

    _calculatePrayerTimes();
    if (lat == null || lng == null) {
      _updateLocationOnline();
    }
  }

  String _nearestOfflineCityName(double lat, double lng) {
    OfflineCityPreset best = offlineCityPresets.first;
    double bestDist = double.infinity;
    for (final c in offlineCityPresets) {
      final dLat = c.lat - lat;
      final dLng = c.lng - lng;
      final dist = dLat * dLat + dLng * dLng;
      if (dist < bestDist) {
        bestDist = dist;
        best = c;
      }
    }
    return '${best.name}، ${best.country}';
  }

  void _calculatePrayerTimes() {
    final params = prayerParamsFor(_coords.latitude, _coords.longitude);
    params.madhab = Madhab.shafi;
    final date = DateComponents.from(DateTime.now());
    setState(() {
      _prayerTimes = PrayerTimes(_coords, date, params);
    });
  }

  Future<void> _syncNotificationsNow() async {
    final params = prayerParamsFor(_coords.latitude, _coords.longitude);
    params.madhab = Madhab.shafi;
    await RafiqNotificationsService.instance.syncAllScheduledNotifications(
      lat: _coords.latitude,
      lng: _coords.longitude,
      params: params,
    );
  }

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

    setState(() {
      _coords = Coordinates(lat, lng);
      _locationLabel = label;
      _locationMode = mode;
    });
    _calculatePrayerTimes();
    await _syncNotificationsNow();
  }

  Future<void> _updateLocationOnline() async {
    if (_isLoadingLocation) return;
    setState(() => _isLoadingLocation = true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted && !_locationWarned) {
          _locationWarned = true;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('خدمة الموقع غير مفعّلة — يمكنك اختيار محافظتك أوفلاين من القائمة'),
            ),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم رفض إذن الموقع — اختر محافظتك يدوياً أوفلاين')),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final resolvedName = _nearestOfflineCityName(pos.latitude, pos.longitude);
      await _applyLocation(
        lat: pos.latitude,
        lng: pos.longitude,
        label: '$resolvedName (${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)})',
        mode: 'GPS مباشر',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر التحديد التلقائي حالياً — تم الإبقاء على وضع الأوفلاين')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  void _openLocationSelectorSheet() {
    showPrayerLocationSheet(
      context: context,
      currentLabel: _locationLabel,
      cardBg: _cardBg,
      innerBg: _innerBg,
      textColor: _textColor,
      onUseGps: _updateLocationOnline,
      onPickCity: (city) => _applyLocation(
        lat: city.lat,
        lng: city.lng,
        label: '${city.name}، ${city.country}',
        mode: 'أوفلاين',
      ),
    );
  }



  Future<void> _updatePrayerLogStatus(String prayerKey, int newStatus) async {
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    final dateKey = _todayDateKey;
    final oldStatus = _todayPrayerStatus[prayerKey] ?? 0;

    int pointsDelta = 0;
    if (oldStatus == 0 && newStatus > 0) {
      pointsDelta = newStatus == 2 ? 27 : 10;
    } else if (oldStatus > 0 && newStatus == 0) {
      pointsDelta = oldStatus == 2 ? -27 : -10;
    } else if (oldStatus != newStatus) {
      pointsDelta = (newStatus == 2 ? 27 : 10) - (oldStatus == 2 ? 27 : 10);
    }

    final updatedPoints = (_totalPrayerPoints + pointsDelta).clamp(0, 9999999);
    setState(() {
      _todayPrayerStatus[prayerKey] = newStatus;
      _totalPrayerPoints = updatedPoints;
    });
    await prefs.setInt('prayer_log_${dateKey}_$prayerKey', newStatus);
    await prefs.setInt('total_prayer_points', updatedPoints);
  }

  Future<void> _toggleSunnahLog(String prayerKey) async {
    Haptics.lightImpact();
    final prefs = await SharedPreferences.getInstance();
    final dateKey = _todayDateKey;
    final nextVal = !(_todaySunnahDone[prayerKey] ?? false);
    final updatedPoints = (_totalPrayerPoints + (nextVal ? 5 : -5)).clamp(0, 9999999);

    setState(() {
      _todaySunnahDone[prayerKey] = nextVal;
      _totalPrayerPoints = updatedPoints;
    });
    await prefs.setBool('sunnah_log_${dateKey}_$prayerKey', nextVal);
    await prefs.setInt('total_prayer_points', updatedPoints);
  }

  // ---------------------------------------------------------------------------
  // الواجهة الموحّدة: صفحة واحدة فيها الهيرو والاختصارات والصلوات والنوافل
  // ---------------------------------------------------------------------------

  static const Color _green = Color(0xFF1B8A5A);
  static const Color _teal = Color(0xFF0F766E);
  static const Color _slate = Color(0xFF64748B);

  List<PrayerRowData> _prayerRows(PrayerTimes? pt) => <PrayerRowData>[
        PrayerRowData(
          key: 'fajr',
          prayer: Prayer.fajr,
          name: 'الفجر',
          fard: 'ركعتان فرض',
          sunnahShort: '2 قبلية',
          sunnahDetail: 'سنة الفجر: ركعتان قبلية (خير من الدنيا وما فيها)',
          icon: Icons.wb_twilight_rounded,
          time: pt?.fajr,
        ),
        PrayerRowData(
          key: 'dhuhr',
          prayer: Prayer.dhuhr,
          name: 'الظهر',
          fard: '4 ركعات فرض',
          sunnahShort: '4 قبلية • 2 بعدية',
          sunnahDetail: 'السنن الرواتب: 4 ركعات قبلية + ركعتان بعدية (مجموع 6 سنن)',
          icon: Icons.wb_sunny_rounded,
          time: pt?.dhuhr,
        ),
        PrayerRowData(
          key: 'asr',
          prayer: Prayer.asr,
          name: 'العصر',
          fard: '4 ركعات فرض',
          sunnahShort: '4 قبلية',
          sunnahDetail: 'سنة غير مؤكدة: 4 ركعات قبلية (رحم الله امرأً صلى قبل العصر أربعاً)',
          icon: Icons.wb_sunny_outlined,
          time: pt?.asr,
        ),
        PrayerRowData(
          key: 'maghrib',
          prayer: Prayer.maghrib,
          name: 'المغرب',
          fard: '3 ركعات فرض',
          sunnahShort: '2 بعدية',
          sunnahDetail: 'السنة الراتبة: ركعتان بعدية بعد الفرض',
          icon: Icons.nights_stay_outlined,
          time: pt?.maghrib,
        ),
        PrayerRowData(
          key: 'isha',
          prayer: Prayer.isha,
          name: 'العشاء',
          fard: '4 ركعات فرض',
          sunnahShort: '2 بعدية + الوتر',
          sunnahDetail: 'السنة الراتبة: ركعتان بعدية + صلاة الشفع والوتر',
          icon: Icons.bedtime_rounded,
          time: pt?.isha,
        ),
      ];

  /// نسبة مرور الوقت بين الصلاة السابقة والقادمة (لشريط التقدّم في الهيرو).
  double _progressToNext(PrayerTimes? pt, DateTime? nextTime) {
    if (pt == null || nextTime == null) return 0;
    final now = DateTime.now();
    final times = [pt.fajr, pt.sunrise, pt.dhuhr, pt.asr, pt.maghrib, pt.isha];
    DateTime prev = pt.isha.subtract(const Duration(days: 1));
    for (final t in times) {
      if (!t.isAfter(now)) prev = t;
    }
    final total = nextTime.difference(prev).inSeconds;
    if (total <= 0) return 0;
    return (now.difference(prev).inSeconds / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final pt = _prayerTimes;
    final nextPrayer = pt?.nextPrayer() ?? Prayer.none;
    DateTime? nextTime = pt?.timeForPrayer(nextPrayer);
    if (nextPrayer == Prayer.none && pt != null) {
      nextTime = pt.fajr.add(const Duration(days: 1));
    }
    final remaining = nextTime != null ? nextTime.difference(DateTime.now()) : Duration.zero;

    final todayH = HijriCalendar.fromDate(DateTime.now().add(Duration(days: _hijriOffset)));
    final monthName = _hijriMonthsAr[(todayH.hMonth - 1).clamp(0, 11)];
    final hijriFullText = '${todayH.hDay} $monthName ${todayH.hYear} هـ';

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('مواقيت الصلاة'),
        actions: [
          IconButton(
            tooltip: 'مركز الإشعارات وتخصيص الأذان',
            icon: Icon(Icons.notifications_active_rounded, color: ThalabTheme.foxOrange),
            onPressed: () => AppRoutes.push(context, AppRoute.notificationsHub),
          ),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          _buildHero(
            pt: pt,
            nextPrayer: nextPrayer,
            nextTime: nextTime,
            remaining: remaining,
            hijriText: hijriFullText,
          ),
          const SizedBox(height: 16),
          _buildShortcuts(),
          _sectionHeader('سجل صلوات اليوم', Icons.task_alt_rounded, key: _trackerKey),
          _buildSummaryCard(),
          const SizedBox(height: 12),
          ...List<Widget>.generate(5, (i) {
            final row = _prayerRows(pt)[i];
            return _buildPrayerCard(row, i, nextPrayer);
          }),
          _sectionHeader('النوافل والأوقات المباركة', Icons.volunteer_activism_rounded),
          _buildNawafil(pt),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon, {Key? key}) {
    return Padding(
      key: key,
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 12),
      child: Row(
        children: [
          Icon(icon, color: ThalabTheme.foxOrange, size: 18),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: _textColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    ThalabTheme.foxOrange.withValues(alpha: 0.35),
                    ThalabTheme.foxOrange.withValues(alpha: 0.0),
                  ],
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------- الهيرو -----------------------------
  Widget _buildHero({
    required PrayerTimes? pt,
    required Prayer nextPrayer,
    required DateTime? nextTime,
    required Duration remaining,
    required String hijriText,
  }) {
    final pVisual = prayerTheme(nextPrayer);
    final accent = pVisual.accentText;
    final h = remaining.inHours.clamp(0, 23).toString().padLeft(2, '0');
    final m = (remaining.inMinutes % 60).clamp(0, 59).toString().padLeft(2, '0');
    final s = (remaining.inSeconds % 60).clamp(0, 59).toString().padLeft(2, '0');
    final progress = _progressToNext(pt, nextTime);
    final now = DateTime.now();

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: pVisual.gradient,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: pVisual.gradient.first.withValues(alpha: 0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _openLocationSelectorSheet,
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    children: [
                      Icon(Icons.location_on_rounded, color: accent, size: 15),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '$_locationLabel ($_locationMode)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: accent, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  hijriText,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(pVisual.skyIcon, color: Colors.white, size: 20),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'الصلاة القادمة: ${arabicPrayerName(nextPrayer)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'موعد الأذان: ${formatPrayerTime(nextTime)} • ${pVisual.periodBadge}',
                      style: TextStyle(color: accent, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$h:$m:$s',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  Text('متبقي على الأذان', style: TextStyle(color: accent, fontSize: 10.5)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final r in _prayerRows(pt))
                Expanded(
                  child: _heroPrayerPill(
                    r,
                    isNext: r.prayer == nextPrayer,
                    isPassed: r.time != null && r.time!.isBefore(now) && r.prayer != nextPrayer,
                    accent: accent,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroPrayerPill(
    PrayerRowData r, {
    required bool isNext,
    required bool isPassed,
    required Color accent,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      decoration: BoxDecoration(
        color: isNext ? Colors.white.withValues(alpha: 0.22) : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: isNext ? Border.all(color: Colors.white.withValues(alpha: 0.5)) : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            r.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isNext ? Colors.white : accent,
              fontSize: 11,
              fontWeight: isNext ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatPrayerTime(r.time),
              style: TextStyle(
                color: Colors.white.withValues(alpha: isPassed ? 0.55 : 1),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 12,
            child: isPassed
                ? const Icon(Icons.check_circle_rounded, size: 12, color: Colors.white70)
                : null,
          ),
        ],
      ),
    );
  }

  // ----------------------------- الاختصارات -----------------------------
  Widget _buildShortcuts() {
    final items = <ShortcutData>[
      ShortcutData(
        'القبلة',
        Icons.explore_rounded,
        const Color(0xFF2563EB),
        () => AppRoutes.push(context, AppRoute.qibla),
      ),
      ShortcutData(
        'المصحف',
        Icons.menu_book_rounded,
        const Color(0xFF1E7E6C),
        () => AppRoutes.push(context, AppRoute.quran),
      ),
      ShortcutData(
        'الأذكار',
        Icons.wb_sunny_rounded,
        const Color(0xFFF59E0B),
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AdhkarScreen(initialTabIndex: 0)),
        ),
      ),
      ShortcutData(
        'التقويم',
        Icons.calendar_month_rounded,
        const Color(0xFF0F766E),
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const HijriEventsScreen(initialTab: 0)),
        ),
      ),
      ShortcutData(
        'التنبيهات',
        Icons.notifications_active_rounded,
        const Color(0xFFBE123C),
        () => AppRoutes.push(context, AppRoute.notificationsHub),
      ),
      ShortcutData(
        'المدينة',
        Icons.edit_location_alt_rounded,
        const Color(0xFF7C3AED),
        _openLocationSelectorSheet,
      ),
      ShortcutData(
        'تحديث GPS',
        Icons.my_location_rounded,
        const Color(0xFF0369A1),
        _updateLocationOnline,
        busy: _isLoadingLocation,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SizedBox(
        height: 100,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final it = items[i];
            return FadeSlideIn(
              delay: Duration(milliseconds: 60 + i * 50),
              child: PressableScale(
                onTap: it.onTap,
                child: SizedBox(
                  width: 70,
                  child: Column(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [it.color.withValues(alpha: 0.32), it.color.withValues(alpha: 0.12)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          border: Border.all(color: it.color.withValues(alpha: 0.45)),
                          boxShadow: [
                            BoxShadow(
                              color: it.color.withValues(alpha: 0.18),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: it.busy
                            ? Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2.2, color: it.color),
                                ),
                              )
                            : Icon(it.icon, color: it.color, size: 25),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        it.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _textColor),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ----------------------------- ملخص اليوم -----------------------------
  Widget _buildSummaryCard() {
    final done = _todayPrayerStatus.values.where((v) => v > 0).length;
    final sunnah = _todaySunnahDone.values.where((v) => v).length;
    final progress = (done / 5.0).clamp(0.0, 1.0);

    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [ThalabTheme.foxOrange.withValues(alpha: 0.14), _cardBg],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: ThalabTheme.foxOrange.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FoxMascot(size: 50, mood: done == 5 ? FoxMood.happy : FoxMood.praying, showBadge: false),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        done == 5 ? 'ما شاء الله، أتممت الفروض 🌟' : 'يومك مع صلواتك',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textColor),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'الفروض $done من 5  •  السنن $sunnah من 5',
                        style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: ThalabTheme.foxOrange.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.stars_rounded, color: ThalabTheme.foxOrange, size: 17),
                      const SizedBox(width: 4),
                      Text(
                        '$_totalPrayerPoints نقطة',
                        style: TextStyle(
                          color: ThalabTheme.foxOrange,
                          fontWeight: FontWeight.w900,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: v,
                  minHeight: 8,
                  backgroundColor: _innerBg,
                  valueColor: const AlwaysStoppedAnimation<Color>(_green),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _pointsLegend('جماعة', '+27', _green),
                _pointsLegend('في وقتها', '+10', ThalabTheme.foxOrange),
                _pointsLegend('قضاء', '+10', _slate),
                _pointsLegend('سنة', '+5', _teal),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pointsLegend(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }

  // ----------------------------- كارت الصلاة (مواقيت + تسجيل + سنن) -----------------------------
  /// ألوان كل صلاة (خلفية فاتحة + لون مميّز). الصلاة القادمة تاخد تدرّج داكن ثابت.
  ({List<Color> bg, Color accent}) _prayerPalette(String key) {
    switch (key) {
      case 'fajr':
        return (bg: const [Color(0xFFE6EEFB), Color(0xFFF7F9FD)], accent: const Color(0xFF2B5CA8));
      case 'dhuhr':
        return (bg: const [Color(0xFFFFF1D6), Color(0xFFFFFBF2)], accent: const Color(0xFFB7791F));
      case 'asr':
        return (bg: const [Color(0xFFFDE4D0), Color(0xFFFFF7F0)], accent: const Color(0xFFC2410C));
      case 'maghrib':
        return (bg: const [Color(0xFFE9E2F3), Color(0xFFF8F5FC)], accent: const Color(0xFF6B2D7A));
      default:
        return (bg: const [Color(0xFFE7EAF7), Color(0xFFF5F6FB)], accent: const Color(0xFF3730A3));
    }
  }

  Widget _buildPrayerCard(PrayerRowData d, int index, Prayer nextPrayer) {
    final status = _todayPrayerStatus[d.key] ?? 0;
    final sunnahDone = _todaySunnahDone[d.key] ?? false;
    final done = status > 0;
    final isNext = d.prayer == nextPrayer;
    final passed = !isNext && d.time != null && d.time!.isBefore(DateTime.now());
    final detailOpen = _openDetails.contains(d.key);
    final pal = _prayerPalette(d.key);

    final Color fg = isNext ? Colors.white : _textColor;
    final Color accent = isNext ? Colors.white : pal.accent;
    final Color timeColor = isNext ? Colors.white : (done ? _green : pal.accent);

    final String statusText = switch (status) {
      2 => 'صلّيتها جماعة  •  +27',
      1 => 'صلّيتها في وقتها  •  +10',
      3 => 'قضاء  •  +10',
      _ => d.fard,
    };

    final List<Color> bgColors = isNext
        ? const [Color(0xFF4A1D5C), Color(0xFF8E3A6E)]
        : (_isDark ? [_cardBg, _cardBg] : pal.bg);

    return FadeSlideIn(
      delay: Duration(milliseconds: 100 + index * 70),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: bgColors,
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: done
                ? _green.withValues(alpha: 0.6)
                : (isNext ? ThalabTheme.foxOrange.withValues(alpha: 0.7) : _borderColor),
            width: 1.4,
          ),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -10,
              bottom: -16,
              child: Icon(
                d.icon,
                size: 100,
                color: (isNext ? Colors.white : accent).withValues(alpha: 0.12),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.name,
                            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: fg),
                          ),
                          const SizedBox(height: 2),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            child: Text(
                              statusText,
                              key: ValueKey('st_$status'),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isNext ? Colors.white70 : thalabMuted(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isNext
                            ? Colors.white.withValues(alpha: 0.18)
                            : accent.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        done ? Icons.check_rounded : d.icon,
                        color: done ? _green : accent,
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      formatPrayerTime(d.time),
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: timeColor),
                    ),
                    const SizedBox(width: 10),
                    _stateBadge(isNext: isNext, passed: passed, done: done),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _statusSegment('جماعة', status == 2, _green,
                        () => _updatePrayerLogStatus(d.key, status == 2 ? 0 : 2)),
                    _statusSegment('في وقتها', status == 1, ThalabTheme.foxOrange,
                        () => _updatePrayerLogStatus(d.key, status == 1 ? 0 : 1)),
                    _statusSegment('قضاء', status == 3, _slate,
                        () => _updatePrayerLogStatus(d.key, status == 3 ? 0 : 3)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() {
                          if (detailOpen) {
                            _openDetails.remove(d.key);
                          } else {
                            _openDetails.add(d.key);
                          }
                        }),
                        child: Row(
                          children: [
                            Icon(
                              detailOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                              size: 18,
                              color: isNext ? Colors.white70 : thalabMuted(context),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              'تفاصيل السنة',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isNext ? Colors.white70 : thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _sunnahPill(d.key, sunnahDone, d.sunnahShort),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  alignment: Alignment.topCenter,
                  child: detailOpen
                      ? Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: isNext
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : _innerBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              d.sunnahDetail,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.5,
                                color: isNext ? Colors.white : _textColor,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stateBadge({required bool isNext, required bool passed, required bool done}) {
    if (done) {
      return _badge('مسجّلة', _green, icon: Icons.check_circle_rounded);
    }
    if (isNext) {
      return _badge('القادمة', ThalabTheme.foxOrange);
    }
    if (passed) {
      return _badge('مضت', _slate, icon: Icons.schedule_rounded);
    }
    return const SizedBox(height: 18);
  }

  Widget _badge(String text, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 3)],
          Text(
            text,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }

  Widget _statusSegment(String label, bool selected, Color color, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(colors: [color, color.withValues(alpha: 0.78)])
                : null,
            color: selected ? null : _innerBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? color : _borderColor),
            boxShadow: selected
                ? [BoxShadow(color: color.withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 3))]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : _textColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _sunnahPill(String key, bool done, String label) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggleSunnahLog(key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: done ? _teal : _innerBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: done ? _teal : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              done ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
              size: 15,
              color: done ? Colors.white : ThalabTheme.foxOrange,
            ),
            const SizedBox(width: 5),
            Text(
              'السنن ($label)',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: done ? Colors.white : _textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------- النوافل -----------------------------
  Widget _buildNawafil(PrayerTimes? pt) {
    final duhaStart = pt?.sunrise.add(const Duration(minutes: 20));
    final duhaEnd = pt?.dhuhr.subtract(const Duration(minutes: 15));
    DateTime? lastThirdNight;
    if (pt != null) {
      final nextFajr = pt.fajr.add(const Duration(days: 1));
      final nightDuration = nextFajr.difference(pt.maghrib);
      lastThirdNight = nextFajr.subtract(Duration(minutes: (nightDuration.inMinutes / 3).round()));
    }

    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: ThalabTheme.foxOrange.withValues(alpha: 0.35), width: 1.4),
        ),
        child: Column(
          children: [
            NaflRow(
              title: 'صلاة الضحى (صلاة الأوابين)',
              subtitle: 'أقلها ركعتان وأفضلها 8 ركعات',
              timeWindow: '${formatPrayerTime(duhaStart)} — ${formatPrayerTime(duhaEnd)}',
            ),
            const Divider(height: 18),
            NaflRow(
              title: 'الثلث الأخير من الليل وقيام الليل',
              subtitle: 'وقت النزول الإلهي واستجابة الدعاء',
              timeWindow: 'يبدأ ${formatPrayerTime(lastThirdNight)}',
            ),
            const Divider(height: 18),
            NaflRow(
              title: 'صلاة الوتر',
              subtitle: 'من بعد العشاء حتى طلوع الفجر (ركعة أو 3 أو أكثر)',
              timeWindow: '${formatPrayerTime(pt?.isha)} — ${formatPrayerTime(pt?.fajr)}',
            ),
          ],
        ),
      ),
    );
  }
}

