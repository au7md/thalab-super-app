import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import '../../core/app_routes.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';

import '../../core/locale_format.dart';
import '../../core/location_places.dart';
import '../../core/prayer_calc.dart';
import '../../core/prayer_settings.dart';
import '../../l10n/app_localizations.dart';

import 'package:geolocator/geolocator.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/ui_kit.dart';
import '../../core/motion.dart';
import 'prayer_journal_screen.dart';
import 'prayer_location_sheet.dart';
import 'prayer_times_ui.dart';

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

  /// التسمية العربية القانونية المحفوظة؛ العرض يوطّنها عند البناء.
  String _locationLabel = offlineCityPresets.first.labelAr;

  /// مصدر الإحداثيات المعروضة فعليًا، للإفصاح الصادق أسفل الموقع.
  LocationSource _locationSource = LocationSource.fallback;

  /// يوم آخر حساب؛ الشاشة المفتوحة عبر منتصف الليل تعيد الحساب لليوم الجديد.
  DateTime? _calcDay;
  bool _isLoadingLocation = false;
  int _hijriOffset = 0;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _initAllData();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      final day = _calcDay;
      if (day != null &&
          (day.year != now.year ||
              day.month != now.month ||
              day.day != now.day)) {
        _calculatePrayerTimes();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  Future<void> _initAllData() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    final savedLocName = prefs.getString('saved_loc_name');
    final offset = prefs.getInt('hijri_day_offset') ?? 0;

    if (lat != null && lng != null) {
      _coords = Coordinates(lat, lng);
      _locationLabel = savedLocName ?? _nearestOfflineCity(lat, lng).labelAr;
    }
    _locationSource = parseSavedLocMode(
      prefs.getString('saved_loc_mode'),
      hasSavedCoords: lat != null && lng != null,
    );
    _hijriOffset = offset;

    _calculatePrayerTimes();
    if (lat == null || lng == null) {
      _updateLocationOnline(explicit: false);
    }
  }

  OfflineCityPreset _nearestOfflineCity(double lat, double lng) {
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
    return best;
  }

  void _calculatePrayerTimes() {
    final params = prayerParamsFor(_coords.latitude, _coords.longitude);
    final now = DateTime.now();
    _calcDay = DateTime(now.year, now.month, now.day);
    final date = DateComponents.from(now);
    setState(() {
      _prayerTimes = PrayerTimes(_coords, date, params);
    });
  }

  Future<void> _syncNotificationsNow() async {
    final params = prayerParamsFor(_coords.latitude, _coords.longitude);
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
      _locationSource = parseSavedLocMode(mode, hasSavedCoords: true);
    });
    _calculatePrayerTimes();
    await _syncNotificationsNow();
  }

  /// محاولة GPS ترجع نتيجتها الدقيقة: الورقة تعرض الخطأ داخلها،
  /// وزر الشاشة يعرض SnackBar. التحذير مرة واحدة يخص المحاولة
  /// التلقائية عند الفتح فقط — نقرة صريحة لا تصمت أبدًا (كانت تصمت
  /// بعد أول تحذير «الخدمة غير مفعّلة»).
  Future<GpsOutcome> _updateLocationOnline({
    bool explicit = true,
    bool fromSheet = false,
  }) async {
    if (_isLoadingLocation) return GpsOutcome.failed;
    setState(() => _isLoadingLocation = true);
    final l10n = AppLocalizations.of(context);

    void warn(String message) {
      if (!mounted || fromSheet) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (explicit || !_locationWarned) {
          _locationWarned = true;
          warn(l10n.locGpsServiceOff);
        }
        return GpsOutcome.serviceDisabled;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        warn(l10n.locGpsDeniedForever);
        return GpsOutcome.permissionDeniedForever;
      }
      if (permission == LocationPermission.denied) {
        warn(l10n.locGpsDenied);
        return GpsOutcome.permissionDenied;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final resolvedName = _nearestOfflineCity(
        pos.latitude,
        pos.longitude,
      ).labelAr;
      await _applyLocation(
        lat: pos.latitude,
        lng: pos.longitude,
        label:
            '$resolvedName (${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)})',
        mode: savedLocModeGps,
      );
      return GpsOutcome.success;
    } catch (_) {
      warn(l10n.locGpsFailed);
      return GpsOutcome.failed;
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
      currentSource: _locationSource,
      currentLat: _coords.latitude,
      currentLng: _coords.longitude,
      onUseGps: () => _updateLocationOnline(fromSheet: true),
      onPickCity: (city) => _applyLocation(
        lat: city.lat,
        lng: city.lng,
        label: city.labelAr,
        mode: savedLocModeOffline,
      ),
      onPickSavedPlace: (place) => _applyLocation(
        lat: place.lat,
        lng: place.lng,
        label: place.label,
        mode: savedLocModeOffline,
      ),
    );
  }

  List<PrayerRowData> _prayerRows(AppLocalizations l10n, PrayerTimes? pt) =>
      <PrayerRowData>[
        PrayerRowData(
          key: 'fajr',
          prayer: Prayer.fajr,
          name: l10n.prayerFajr,
          fard: l10n.prayerFardTwo,
          sunnahShort: l10n.prayerSunnahShortFajr,
          sunnahDetail: l10n.prayerSunnahDetailFajr,
          icon: Icons.wb_twilight_rounded,
          time: pt?.fajr,
        ),
        PrayerRowData(
          key: 'dhuhr',
          prayer: Prayer.dhuhr,
          name: l10n.prayerDhuhr,
          fard: l10n.prayerFardFour,
          sunnahShort: l10n.prayerSunnahShortDhuhr,
          sunnahDetail: l10n.prayerSunnahDetailDhuhr,
          icon: Icons.wb_sunny_rounded,
          time: pt?.dhuhr,
        ),
        PrayerRowData(
          key: 'asr',
          prayer: Prayer.asr,
          name: l10n.prayerAsr,
          fard: l10n.prayerFardFour,
          sunnahShort: l10n.prayerSunnahShortAsr,
          sunnahDetail: l10n.prayerSunnahDetailAsr,
          icon: Icons.wb_sunny_outlined,
          time: pt?.asr,
        ),
        PrayerRowData(
          key: 'maghrib',
          prayer: Prayer.maghrib,
          name: l10n.prayerMaghrib,
          fard: l10n.prayerFardThree,
          sunnahShort: l10n.prayerSunnahShortMaghrib,
          sunnahDetail: l10n.prayerSunnahDetailMaghrib,
          icon: Icons.nights_stay_outlined,
          time: pt?.maghrib,
        ),
        PrayerRowData(
          key: 'isha',
          prayer: Prayer.isha,
          name: l10n.prayerIsha,
          fard: l10n.prayerFardFour,
          sunnahShort: l10n.prayerSunnahShortIsha,
          sunnahDetail: l10n.prayerSunnahDetailIsha,
          icon: Icons.bedtime_rounded,
          time: pt?.isha,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pt = _prayerTimes;
    final nextPrayer = pt?.nextPrayer() ?? Prayer.none;
    DateTime? nextTime = pt?.timeForPrayer(nextPrayer);
    if (nextPrayer == Prayer.none && pt != null) {
      nextTime = tomorrowFajr(pt, DateTime.now());
    }
    final remaining = nextTime != null
        ? nextTime.difference(DateTime.now())
        : Duration.zero;
    final todayH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: _hijriOffset)),
    );
    final monthName = LocaleFormat.hijriMonthName(
      l10n,
      todayH.hMonth.clamp(1, 12),
    );
    final rows = _prayerRows(l10n, pt);

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF100C1E)
          : const Color(0xFFFBF6EC),
      appBar: AppBar(
        title: Text(l10n.prayerTimesTitle),
        actions: [
          IconButton(
            tooltip: l10n.prayerJournalOpenTooltip,
            icon: Icon(
              Icons.fact_check_rounded,
              color: const Color(0xFF4B2A85),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PrayerJournalScreen()),
            ),
          ),
          IconButton(
            tooltip: l10n.prayerNotificationsHubTooltip,
            icon: Icon(
              Icons.notifications_active_rounded,
              color: const Color(0xFF4B2A85),
            ),
            onPressed: () => AppRoutes.push(context, AppRoute.notificationsHub),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
        children: [
          _locationRow(),
          const SizedBox(height: 8),
          _calcDisclosure(),
          const SizedBox(height: 12),
          _buildDesignHero(pt, nextPrayer, nextTime, remaining),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.prayerRemainingToAdhan(
                    formatCountdown(remaining),
                    _nextPrayerLabel(l10n, nextPrayer),
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFC9A24B),
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < rows.length; i++)
            _buildPrayerCard(rows[i], i, nextPrayer, pt),
          _sectionHeader(
            l10n.prayerNawafilSection,
            Icons.volunteer_activism_rounded,
          ),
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
          Icon(icon, color: const Color(0xFF4B2A85), size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
                color: _textColor,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF4B2A85).withValues(alpha: 0.35),
                    const Color(0xFF4B2A85).withValues(alpha: 0.0),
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

  // ----------------------------- الواجهة الجديدة -----------------------------

  String _nextPrayerLabel(AppLocalizations l10n, Prayer p) =>
      localizedPrayerName(l10n, p);

  Widget _locationRow() {
    final l10n = AppLocalizations.of(context);
    final displayLabel = resolveLocationLabel(l10n, _locationLabel);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: l10n.prayerPickLocationSemantics(displayLabel),
            child: GestureDetector(
              onTap: _openLocationSelectorSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 18,
                      color: Color(0xFF4B2A85),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: thalabMuted(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          enabled: !_isLoadingLocation,
          label: AppLocalizations.of(context).prayerUseGpsSemantics,
          child: GestureDetector(
            onTap: _isLoadingLocation ? null : () => _updateLocationOnline(),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFF4B2A85).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.my_location_rounded,
                color: Color(0xFF4B2A85),
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// إفصاح صادق: مصدر الموقع الفعلي + طريقة الحساب الفعلية + مذهب العصر،
  /// حتى لا يظن المستخدم أن مواقيت القاهرة الافتراضية هي مواقيت مدينته.
  Widget _calcDisclosure() {
    final l10n = AppLocalizations.of(context);
    final method = switch (activeMethodKey(
      _coords.latitude,
      _coords.longitude,
    )) {
      'egyptian' => l10n.methodEgyptian,
      'ummalqura' => l10n.methodUmmAlQura,
      'muslimworldleague' => l10n.methodMuslimWorldLeague,
      'karachi' => l10n.methodKarachi,
      'dubai' => l10n.methodDubai,
      'kuwait' => l10n.methodKuwait,
      'qatar' => l10n.methodQatar,
      'turkey' => l10n.methodTurkey,
      'northamerica' => l10n.methodNorthAmerica,
      _ => activeMethodLabel(l10n, _coords.latitude, _coords.longitude),
    };
    final madhab = PrayerSettings.asrMadhab == 'hanafi'
        ? l10n.asrMadhabHanafi
        : l10n.asrMadhabShafi;
    final isFallback = _locationSource == LocationSource.fallback;
    final source = switch (_locationSource) {
      LocationSource.gps => l10n.prayerLocationSourceGps,
      LocationSource.manual => l10n.prayerLocationSourceManual,
      LocationSource.fallback => l10n.prayerLocationFallback,
    };
    final color = isFallback ? const Color(0xFFC9A24B) : thalabMuted(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          isFallback ? Icons.info_outline_rounded : Icons.calculate_outlined,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            '$source\n${l10n.prayerCalcDisclosure(method, madhab)}',
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              fontWeight: isFallback ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDesignHero(
    PrayerTimes? pt,
    Prayer nextPrayer,
    DateTime? nextTime,
    Duration remaining,
  ) {
    final l10n = AppLocalizations.of(context);
    final pv = prayerTheme(l10n, nextPrayer);
    final tabs = <(String, DateTime?, Prayer)>[
      (l10n.prayerFajr, pt?.fajr, Prayer.fajr),
      (l10n.prayerSunrise, pt?.sunrise, Prayer.sunrise),
      (l10n.prayerDhuhr, pt?.dhuhr, Prayer.dhuhr),
      (l10n.prayerAsr, pt?.asr, Prayer.asr),
      (l10n.prayerMaghrib, pt?.maghrib, Prayer.maghrib),
      (l10n.prayerIsha, pt?.isha, Prayer.isha),
    ];
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: const [
              Color(0xFF131E3A),
              Color(0xFF1D2B52),
              Color(0xFF3B2A6E),
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF131E3A).withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.rafiqHomeNextPrayer(
                          _nextPrayerLabel(l10n, nextPrayer),
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.prayerAdhanAt(formatPrayerTime(l10n, nextTime)),
                        style: TextStyle(color: pv.accentText, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Semantics(
                    label: l10n.prayerNextSemantics(
                      _nextPrayerLabel(l10n, nextPrayer),
                      formatPrayerTime(l10n, nextTime),
                    ),
                    child: ExcludeSemantics(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 1.0,
                          end: remaining.inSeconds.isEven ? 1.045 : 1.0,
                        ),
                        duration: ThalabMotion.effective(
                          context,
                          const Duration(milliseconds: 800),
                        ),
                        builder: (_, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatCountdown(remaining),
                            maxLines: 1,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  for (final t in tabs)
                    Expanded(child: _heroTab(t.$1, t.$2, t.$3 == nextPrayer)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroTab(String name, DateTime? time, bool selected) {
    final l10n = AppLocalizations.of(context);
    const purple = Color(0xFF4A1D5C);
    return AnimatedContainer(
      duration: ThalabMotion.effective(
        context,
        const Duration(milliseconds: 250),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: selected ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              name,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                color: selected ? purple : Colors.white70,
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatPrayerTime(l10n, time),
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? purple : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ألوان كل صلاة (خلفية فاتحة + لون مميّز). الصلاة القادمة تاخد التدرّج البنفسجي.
  ({List<Color> bg, Color accent}) _prayerPalette(String key) {
    switch (key) {
      case 'fajr':
        return (
          bg: const [Color(0xFFE6EEFB), Color(0xFFF7F9FD)],
          accent: const Color(0xFF2B5CA8),
        );
      case 'dhuhr':
        return (
          bg: const [Color(0xFFFFF1D6), Color(0xFFFFFBF2)],
          accent: const Color(0xFFB7791F),
        );
      case 'asr':
        return (
          bg: const [Color(0xFFFDE4D0), Color(0xFFFFF7F0)],
          accent: const Color(0xFF6D4AC8),
        );
      case 'maghrib':
        return (
          bg: const [Color(0xFFE9E2F3), Color(0xFFF8F5FC)],
          accent: const Color(0xFF6B2D7A),
        );
      default:
        return (
          bg: const [Color(0xFFE7EAF7), Color(0xFFF5F6FB)],
          accent: const Color(0xFF3730A3),
        );
    }
  }

  String _windowEndLabel(AppLocalizations l10n, String key) => switch (key) {
    'fajr' => l10n.prayerWindowUntilSunrise,
    'dhuhr' => l10n.prayerWindowUntil(l10n.prayerAsr),
    'asr' => l10n.prayerWindowUntil(l10n.prayerMaghrib),
    'maghrib' => l10n.prayerWindowUntil(l10n.prayerIsha),
    _ => l10n.prayerWindowUntil(l10n.prayerFajr),
  };

  DateTime? _windowEnd(String key, PrayerTimes? pt) {
    if (pt == null) return null;
    switch (key) {
      case 'fajr':
        return pt.sunrise;
      case 'dhuhr':
        return pt.asr;
      case 'asr':
        return pt.maghrib;
      case 'maghrib':
        return pt.isha;
      default:
        return tomorrowFajr(pt, DateTime.now());
    }
  }

  List<String> _sunnahChips(AppLocalizations l10n, String key) => switch (key) {
    'fajr' => [l10n.prayerSunnahBefore2],
    'dhuhr' => [l10n.prayerSunnahBefore4, l10n.prayerSunnahAfter2],
    'asr' => [l10n.prayerSunnahNoneAsr],
    'maghrib' => [l10n.prayerSunnahAfter2],
    _ => [l10n.prayerSunnahAfter2],
  };

  String _prayerDescription(AppLocalizations l10n, String key) => switch (key) {
    'fajr' => l10n.prayerDescFajr,
    'dhuhr' => l10n.prayerDescDhuhr,
    'asr' => l10n.prayerDescAsr,
    'maghrib' => l10n.prayerDescMaghrib,
    _ => l10n.prayerDescIsha,
  };

  Widget _pill(String text, Color accent, bool onDark, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.2)
            : (_isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.white.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: accent),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: onDark ? Colors.white : _textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerCard(
    PrayerRowData d,
    int index,
    Prayer nextPrayer,
    PrayerTimes? pt,
  ) {
    final l10n = AppLocalizations.of(context);
    final isNext = d.prayer == nextPrayer;
    final pal = _prayerPalette(d.key);
    final fg = isNext ? Colors.white : _textColor;
    final accent = isNext ? Colors.white : pal.accent;
    final muted = isNext
        ? Colors.white.withValues(alpha: 0.8)
        : thalabMuted(context);
    final end = _windowEnd(d.key, pt);
    final endText = end == null ? '' : ' ${formatPrayerTime(l10n, end)}';
    final List<Color> bgColors = isNext
        ? const [Color(0xFF4A1D5C), Color(0xFFA8385D)]
        : (_isDark ? [_cardBg, _cardBg] : pal.bg);

    return FadeSlideIn(
      delay: Duration(milliseconds: 100 + index * 70),
      child: Container(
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
            color: isNext ? const Color(0xFFE8A46B) : _borderColor,
            width: 1.2,
          ),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -12,
              bottom: -18,
              child: Icon(
                d.icon,
                size: 110,
                color: accent.withValues(alpha: 0.12),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isNext
                            ? Colors.white.withValues(alpha: 0.18)
                            : pal.accent.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(d.icon, color: accent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.name,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            d.fard,
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formatPrayerTime(l10n, d.time),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: isNext ? Colors.white : pal.accent,
                              ),
                            ),
                          ),
                          // خانة ثابتة تحت الوقت: الأرقام تفضل على خط واحد في كل الكروت
                          if (isNext) ...[
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 20,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  l10n.prayerNextBadge,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ] else
                            const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _prayerDescription(l10n, d.key),
                  style: TextStyle(fontSize: 12.5, height: 1.6, color: muted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill(
                      l10n.prayerWindowPill(
                        formatPrayerTime(l10n, d.time),
                        _windowEndLabel(l10n, d.key),
                        endText,
                      ),
                      accent,
                      isNext,
                    ),
                    for (final c in _sunnahChips(l10n, d.key))
                      _pill(
                        c,
                        accent,
                        isNext,
                        icon: Icons.add_circle_outline_rounded,
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNawafil(PrayerTimes? pt) {
    final l10n = AppLocalizations.of(context);
    final duhaStart = pt?.sunrise.add(const Duration(minutes: 20));
    final duhaEnd = pt?.dhuhr.subtract(const Duration(minutes: 15));
    DateTime? lastThirdNight;
    if (pt != null) {
      final nextFajr = tomorrowFajr(pt, DateTime.now());
      final nightDuration = nextFajr.difference(pt.maghrib);
      lastThirdNight = nextFajr.subtract(
        Duration(minutes: (nightDuration.inMinutes / 3).round()),
      );
    }
    return FadeSlideIn(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _naflCard(
                l10n.prayerNaflDuha,
                l10n.prayerNaflDuhaSub,
                '${formatPrayerTime(l10n, duhaStart)} – ${formatPrayerTime(l10n, duhaEnd)}',
                Icons.wb_sunny_rounded,
                const Color(0xFFC9A24B),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _naflCard(
                l10n.prayerNaflQiyam,
                l10n.prayerNaflQiyamSub,
                l10n.prayerNaflStartsAt(formatPrayerTime(l10n, lastThirdNight)),
                Icons.nights_stay_rounded,
                const Color(0xFF3730A3),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _naflCard(
                l10n.prayerNaflWitr,
                l10n.prayerNaflWitrSub,
                '${formatPrayerTime(l10n, pt?.isha)} – ${formatPrayerTime(l10n, pt == null ? null : tomorrowFajr(pt, DateTime.now()))}',
                Icons.bedtime_rounded,
                const Color(0xFF6B2D7A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _naflCard(
    String title,
    String subtitle,
    String window,
    IconData icon,
    Color color,
  ) {
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: _isDark ? 0.28 : 0.16),
            _cardBg,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            start: -12,
            bottom: -16,
            child: Icon(icon, size: 80, color: color.withValues(alpha: 0.13)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                window,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.4,
                  color: thalabMuted(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
