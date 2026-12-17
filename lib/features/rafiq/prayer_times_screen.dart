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
import '../../core/adhan_sounds.dart';
import '../../core/fox_mascot.dart';
import 'adhkar_hub_screen.dart';
import 'qibla_screen.dart';
import 'prayer_location_sheet.dart';
import 'prayer_times_ui.dart';

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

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
  final Map<String, String> _notifMuezzin = {};
  final Map<String, int> _notifBefore = {};
  final Map<String, int> _notifAfter = {};
  final Map<String, bool> _notifOn = {};

  @override
  void initState() {
    super.initState();
    _initAllData();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      // مغطاة بشاشة أخرى: لا إعادة بناء كل ثانية بلا مشاهد؛
      // عند الرجوع أول نبضة تعيد الحساب إن عبر منتصف الليل.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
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
    _hijriOffset = offset.clamp(-2, 2);
    _loadNotifSummary(prefs);

    _calculatePrayerTimes();
    if (lat == null || lng == null) {
      _updateLocationOnline(explicit: false);
    }
  }

  /// ملخص إشعارات كل صلاة كما يعرضه حوار التفاصيل؛ يُقرأ عند
  /// الفتح ويُجدَّد عند الرجوع من مركز الإشعارات حتى لا يعرض
  /// مؤذنًا/تنبيهًا غيّره المستخدم للتو.
  void _loadNotifSummary(SharedPreferences prefs) {
    for (final key in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      _notifMuezzin[key] =
          prefs.getString('prayer_muezzin_$key') ?? AdhanSounds.defaultId;
      _notifBefore[key] = (prefs.getInt('prayer_notif_${key}_before') ??
              (key == 'fajr' ? 15 : 10))
          .clamp(0, 120);
      _notifAfter[key] = (prefs.getInt('prayer_notif_${key}_after') ??
              (key == 'fajr' ? 20 : 15))
          .clamp(0, 120);
      _notifOn[key] = prefs.getBool('prayer_notif_${key}_adhan') ?? true;
    }
  }

  Future<void> _openNotificationsHub() async {
    await AppRoutes.push(context, AppRoute.notificationsHub);
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _loadNotifSummary(prefs));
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
    final pt = PrayerTimes(_coords, date, params);
    // قد تُستدعى بعد انتظار (تحميل/موقع) والشاشة أُغلقت.
    if (mounted) {
      setState(() => _prayerTimes = pt);
    } else {
      _prayerTimes = pt;
    }
  }

  /// طلب إعادة جدولة في الخلفية بعد تغيير فعلي (موقع/طريقة/
  /// تعديل دقائق): الشاشة والورقة تردّان فورًا، والمزامنة
  /// الكاملة مجمّعة فلا تتراكم مع كل نقرة +/-.
  void _syncNotificationsNow() {
    final params = prayerParamsFor(_coords.latitude, _coords.longitude);
    RafiqNotificationsService.instance.requestSyncInBackground(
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

    if (!mounted) return;
    setState(() {
      _coords = Coordinates(lat, lng);
      _locationLabel = label;
      _locationSource = parseSavedLocMode(mode, hasSavedCoords: true);
    });
    _calculatePrayerTimes();
    _syncNotificationsNow();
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
          key: 'sunrise',
          prayer: Prayer.sunrise,
          name: l10n.prayerSunrise,
          fard: l10n.prayerSunriseSub,
          sunnahShort: '',
          sunnahDetail: l10n.prayerSunriseSub,
          icon: Icons.wb_twilight_rounded,
          time: pt?.sunrise,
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
    final remaining =
        nextTime != null ? nextTime.difference(DateTime.now()) : Duration.zero;
    final now = DateTime.now();
    final todayH = HijriCalendar.fromDate(
      now.add(Duration(days: _hijriOffset)),
    );
    final monthName = LocaleFormat.hijriMonthName(
      l10n,
      todayH.hMonth.clamp(1, 12),
    );
    final rows = _prayerRows(l10n, pt);

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF211E1A)
          : const Color(0xFFFFF7ED),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.prayerTimesTitle),
            Text(
              l10n.prayerDaySubtitle,
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
          ],
        ),
        actions: [
          const FoxMascot(size: 38, showBadge: false),
          IconButton(
            tooltip: l10n.prayerNotificationsHubTooltip,
            icon: const Icon(
              Icons.notifications_active_rounded,
              color: Color(0xFFB83A18),
            ),
            onPressed: _openNotificationsHub,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          // اختصار تحديد الموقع + ترس الإعدادات.
          Row(
            children: [
              Expanded(child: _locationRow()),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                tooltip: l10n.commonSettings,
                onPressed: () => _openSettingsSheet(l10n),
                icon: const Icon(Icons.settings_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _calcDisclosure(),
          const SizedBox(height: 12),
          // التاريخان الهجري والميلادي.
          Row(
            children: [
              Expanded(
                child: _dateCard(
                  Icons.nightlight_round,
                  l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _dateCard(
                  Icons.calendar_month_rounded,
                  '${LocaleFormat.weekdayName(l10n, now.weekday)} ${now.day} '
                  '${LocaleFormat.monthName(l10n, now.month)} ${now.year}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // خط زمني عمودي بست بطاقات سماء (بلا ويدجت صلاة قادمة).
          for (var i = 0; i < rows.length; i++)
            _buildPrayerCard(rows[i], i, nextPrayer, pt, remaining),
          _rawatibCard(l10n),
          _sectionHeader(
            l10n.prayerNawafilSection,
            Icons.volunteer_activism_rounded,
          ),
          Text(
            l10n.prayerNawafilSub,
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
          ),
          const SizedBox(height: 10),
          _buildNawafil(pt),
          const SizedBox(height: 14),
          Text(
            l10n.prayerSourcesNote,
            style: TextStyle(
              fontSize: 11,
              height: 1.6,
              color: thalabMuted(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateCard(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: const Color(0xFFB83A18)),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  /// السنن الرواتب: حلقة ١٢ ونقاط التوزيع، بلا سجل «صليت» (تحديث معتمد).
  Widget _rawatibCard(AppLocalizations l10n) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            height: 74,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: 1,
                  strokeWidth: 8,
                  backgroundColor:
                      const Color(0xFFB83A18).withValues(alpha: 0.15),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFB83A18),
                  ),
                ),
                Text(
                  l10n.prayerRawatibCount,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.prayerRawatibTitle,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (var i = 0; i < 12; i++)
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: const Color(0xFFB83A18)
                              .withValues(alpha: 0.35 + (i % 4) * 0.15),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.prayerRawatibHadith,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.55,
                    color: thalabMuted(context),
                  ),
                ),
              ],
            ),
          ),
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
          Icon(icon, color: const Color(0xFFB83A18), size: 18),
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
                    const Color(0xFFB83A18).withValues(alpha: 0.35),
                    const Color(0xFFB83A18).withValues(alpha: 0.0),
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
                      color: Color(0xFFB83A18),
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
                    Text(
                      l10n.prayerChange,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: Color(0xFFB83A18),
                      ),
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
                color: const Color(0xFFB83A18).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.my_location_rounded,
                color: Color(0xFFB83A18),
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
    final color = isFallback ? const Color(0xFFD59A2A) : thalabMuted(context);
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

  /// مشهد سماء لكل صلاة (فكرة ٢ المعتمدة): فجر بنفسجي، شروق ذهبي،
  /// ظهر سماوي، عصر كهرماني، مغرب غروب، عشاء ليلي كحلي.
  ({List<Color> bg, Color accent, bool dark}) _prayerPalette(String key) {
    switch (key) {
      case 'fajr':
        return (
          bg: const [Color(0xFF2A2145), Color(0xFF4A2E5C)],
          accent: const Color(0xFFE8CF8F),
          dark: true,
        );
      case 'sunrise':
        return (
          bg: const [Color(0xFFFFE3B3), Color(0xFFFFF3D6)],
          accent: const Color(0xFFB7791F),
          dark: false,
        );
      case 'dhuhr':
        return (
          bg: const [Color(0xFFD6ECFA), Color(0xFFEFF8FF)],
          accent: const Color(0xFF1D6FA5),
          dark: false,
        );
      case 'asr':
        return (
          bg: const [Color(0xFFFBD9A8), Color(0xFFFFEED3)],
          accent: const Color(0xFFB45F06),
          dark: false,
        );
      case 'maghrib':
        return (
          bg: const [Color(0xFF7A2E3F), Color(0xFFC65B3C), Color(0xFFF18A3C)],
          accent: const Color(0xFFFFE3C2),
          dark: true,
        );
      default:
        return (
          bg: const [Color(0xFF101A33), Color(0xFF1E2A4A)],
          accent: const Color(0xFFBFD3FF),
          dark: true,
        );
    }
  }

  String _windowEndLabel(AppLocalizations l10n, String key) => switch (key) {
        'fajr' => l10n.prayerWindowUntilSunrise,
        'sunrise' => l10n.prayerWindowUntil(l10n.prayerDhuhr),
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
      case 'sunrise':
        return pt.dhuhr;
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
        'asr' => [l10n.prayerSunnahDetailAsr],
        'sunrise' => [l10n.prayerSunriseSub],
        'maghrib' => [l10n.prayerSunnahAfter2],
        _ => [l10n.prayerSunnahAfter2],
      };

  String _prayerDescription(AppLocalizations l10n, String key) => switch (key) {
        'fajr' => l10n.prayerDescFajr,
        'sunrise' => l10n.prayerSunriseSub,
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

  String _notifSummary(AppLocalizations l10n, String key) {
    if (key == 'sunrise') return l10n.prayerSunriseSub;
    if (_notifOn[key] != true) return l10n.notifAdhanOff;
    final before = _notifBefore[key] ?? 0;
    final after = _notifAfter[key] ?? 0;
    // ملخص v3: المؤذن • تنبيه قبل • تنبيه بعد (لا قوة تنبيه).
    return '${AdhanSounds.nameOf(_notifMuezzin[key] ?? AdhanSounds.defaultId, l10n)} • '
        '${before > 0 ? l10n.notifChipBefore('$before') : l10n.notifChipBeforeOff} • '
        '${after > 0 ? l10n.notifChipAfter('$after') : l10n.notifChipAfterOff}';
  }

  Widget _buildPrayerCard(
    PrayerRowData d,
    int index,
    Prayer nextPrayer,
    PrayerTimes? pt,
    Duration remaining,
  ) {
    final l10n = AppLocalizations.of(context);
    final isNext = d.prayer == nextPrayer;
    final pal = _prayerPalette(d.key);
    final fg = pal.dark ? Colors.white : const Color(0xFF241A12);
    final muted = pal.dark
        ? Colors.white.withValues(alpha: 0.82)
        : const Color(0xFF6B5540);
    final end = _windowEnd(d.key, pt);
    final now = DateTime.now();
    final ended = end != null && !end.isAfter(now) && !isNext;
    final current = d.time != null &&
        !d.time!.isAfter(now) &&
        end != null &&
        end.isAfter(now);
    final status = isNext
        ? l10n.prayerNextIn(formatCountdown(remaining))
        : current
            ? l10n.prayerCurrentWindow
            : ended
                ? l10n.prayerEndedWindow
                : '';

    return FadeSlideIn(
      delay: Duration(milliseconds: 60 + index * 60),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: pal.bg,
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isNext ? const Color(0xFFF36B21) : _borderColor,
            width: isNext ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // شمس/قمر صغير بعيد عن منطقة الوقت ولا يغطيه (تحديث معتمد).
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color:
                        Colors.white.withValues(alpha: pal.dark ? 0.16 : 0.55),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(d.icon, color: pal.accent, size: 20),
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
                        status.isEmpty ? d.fard : '${d.fard} • $status',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // الوقت فوق كل شيء دائمًا، في منطقته الخاصة.
                Text(
                  formatPrayerTime(l10n, d.time),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: fg,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _prayerDescription(l10n, d.key),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: muted),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _pill(
                  l10n.prayerWindowPill(
                    formatPrayerTime(l10n, d.time),
                    _windowEndLabel(l10n, d.key),
                    end == null ? '' : ' ${formatPrayerTime(l10n, end)}',
                  ),
                  pal.accent,
                  pal.dark,
                ),
                for (final c in _sunnahChips(l10n, d.key))
                  _pill(c, pal.accent, pal.dark,
                      icon: Icons.add_circle_outline_rounded),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  size: 15,
                  color: pal.accent,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    _notifSummary(l10n, d.key),
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ),
                TextButton(
                  onPressed: () => _openPrayerDetail(l10n, d, pt),
                  child: Text(
                    '${l10n.prayerDetails} ›',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: pal.dark ? Colors.white : pal.accent,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// تفاصيل صلاة: بطاقة سماء كبيرة، سنتها، تنبيهها، القبلة، وباقي اليوم.
  /// بلا زر «صليتها» وبلا سجل صلاة (تحديث 2026-12-16).
  Future<void> _openPrayerDetail(
    AppLocalizations l10n,
    PrayerRowData d,
    PrayerTimes? pt,
  ) async {
    final pal = _prayerPalette(d.key);
    final bearing = Qibla(_coords).direction;
    final rows = _prayerRows(l10n, pt);
    final idx = rows.indexWhere((r) => r.key == d.key);
    final rest =
        idx < 0 ? const <PrayerRowData>[] : rows.skip(idx + 1).toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: pal.bg),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(d.icon, color: pal.accent, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${d.name} — ${d.fard}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: pal.dark
                                  ? Colors.white
                                  : const Color(0xFF241A12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatPrayerTime(l10n, d.time),
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        color:
                            pal.dark ? Colors.white : const Color(0xFF241A12),
                      ),
                    ),
                    Text(
                      '${_windowEndLabel(l10n, d.key)} '
                      '${formatPrayerTime(l10n, _windowEnd(d.key, pt))}',
                      style: TextStyle(
                        color:
                            pal.dark ? Colors.white70 : const Color(0xFF6B5540),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.mosque_rounded),
                title: Text(d.sunnahDetail),
              ),
              ListTile(
                leading: const Icon(Icons.auto_awesome_rounded),
                title: Text(l10n.notifAdhkarSection),
                trailing: Icon(thalabForwardChevron(context)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => AdhkarHubScreen(
                        initialCategoryKey:
                            d.key == 'maghrib' ? 'masaa' : 'salah',
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.notifications_none_rounded),
                title: Text(l10n.prayerNotifSummary),
                subtitle: Text(_notifSummary(l10n, d.key)),
                trailing: Text(l10n.notifEdit),
                onTap: () {
                  Navigator.pop(ctx);
                  _openNotificationsHub();
                },
              ),
              ListTile(
                leading: const Icon(Icons.explore_rounded),
                title: Text(l10n.prayerQiblaFromHere),
                subtitle: Text('${bearing.round()}°'),
                trailing: Icon(thalabForwardChevron(context)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const QiblaScreen(),
                    ),
                  );
                },
              ),
              if (rest.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.prayerRestOfDay(d.name),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                for (final r in rest)
                  ListTile(
                    leading: Icon(r.icon),
                    title: Text(r.name),
                    subtitle: Text(r.fard),
                    trailing: Text(formatPrayerTime(l10n, r.time)),
                  ),
              ],
              const SizedBox(height: 8),
              Text(
                l10n.prayerSourcesNote,
                style: TextStyle(fontSize: 11, color: thalabMuted(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// إعدادات المواقيت والموقع منظمة في خمس بطاقات مجمعة
  /// (الموقع/طريقة الحساب/المذهب/التعديل اليدوي/رؤية الهلال)
  /// وزر حفظ ثابت أسفلها بملخص الاختيار. تنظيم فقط: كل قيمة
  /// ومنطق حفظ ومزامنة كما كان تمامًا — كل تغيير يُحفظ ويُطبَّق
  /// فورًا كما قبل، والحفظ يغلق.
  Future<void> _openSettingsSheet(AppLocalizations l10n) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> refresh() async {
            _calculatePrayerTimes();
            // العرض يتحدّث فورًا؛ الجدولة في الخلفية مجمّعة.
            setSheet(() {});
            if (mounted) setState(() {});
            _syncNotificationsNow();
          }

          final summaryMethod = PrayerSettings.methodLabelFor(
            l10n,
            PrayerSettings.methodOverride.isEmpty
                ? activeMethodKey(_coords.latitude, _coords.longitude)
                : PrayerSettings.methodOverride,
          );
          final summaryMadhab = PrayerSettings.asrMadhab == 'hanafi'
              ? l10n.prayerMadhabHanafiShort
              : l10n.prayerMadhabMajorityShort;

          return SafeArea(
            child: FractionallySizedBox(
              heightFactor: 0.94,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.prayerSettingsTitle,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.commonClose,
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      children: [
                        _settingsGroup(
                          key: const ValueKey('prayer-settings-location'),
                          icon: Icons.location_on_rounded,
                          title: l10n.prayerSettingsLocation,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.place_rounded,
                                    color: Color(0xFFB83A18), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        resolveLocationLabel(
                                            l10n, _locationLabel),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        switch (_locationSource) {
                                          LocationSource.gps =>
                                            l10n.prayerLocationSourceGps,
                                          LocationSource.manual =>
                                            l10n.prayerLocationSourceManual,
                                          LocationSource.fallback =>
                                            l10n.prayerLocationFallback,
                                        },
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: thalabMuted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFFB83A18),
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: () async {
                                      await _updateLocationOnline();
                                      setSheet(() {});
                                    },
                                    icon: const Icon(Icons.my_location_rounded,
                                        size: 18),
                                    label: Text(l10n.prayerUseGpsSemantics),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _openLocationSelectorSheet();
                                    },
                                    icon: const Icon(Icons.search_rounded,
                                        size: 18),
                                    label: Text(l10n.prayerChangeCity),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              l10n.prayerQuickCities,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: thalabMuted(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final city in offlineCityPresets.take(5))
                                  ChoiceChip(
                                    label: Text(city.labelFor(l10n)),
                                    selected: _locationLabel == city.labelAr,
                                    onSelected: (_) async {
                                      await _applyLocation(
                                        lat: city.lat,
                                        lng: city.lng,
                                        label: city.labelAr,
                                        mode: savedLocModeOffline,
                                      );
                                      setSheet(() {});
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              l10n.prayerLocationPrivacy,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.55,
                                color: thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                        _settingsGroup(
                          key: const ValueKey('prayer-settings-method'),
                          icon: Icons.calculate_rounded,
                          title: l10n.prayerSettingsMethod,
                          children: [
                            // شبكة ثابتة عمودين بخانات متساوية الحجم
                            // والارتفاع — لا التفاف عشوائي.
                            GridView.builder(
                              key: const ValueKey('prayer-method-grid'),
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                mainAxisExtent: 84,
                              ),
                              itemCount: PrayerSettings.methods.length,
                              itemBuilder: (context, index) {
                                final method = PrayerSettings.methods[index];
                                final selected =
                                    PrayerSettings.methodOverride == method;
                                return Semantics(
                                  button: true,
                                  selected: selected,
                                  label: PrayerSettings.methodLabelFor(
                                      l10n, method),
                                  child: Material(
                                    color: selected
                                        ? const Color(0xFFB83A18)
                                            .withValues(alpha: 0.12)
                                        : _innerBg,
                                    borderRadius: BorderRadius.circular(16),
                                    child: InkWell(
                                      key: ValueKey('prayer-method-$method'),
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () async {
                                        await PrayerSettings.setMethod(method);
                                        await refresh();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 10),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: selected
                                                ? const Color(0xFFB83A18)
                                                : _borderColor,
                                            width: selected ? 1.6 : 1,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    PrayerSettings
                                                        .methodLabelFor(
                                                            l10n, method),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      height: 1.25,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: _textColor,
                                                    ),
                                                  ),
                                                ),
                                                if (selected)
                                                  const Icon(
                                                    Icons.check_circle_rounded,
                                                    size: 17,
                                                    color: Color(0xFFB83A18),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _methodAnglesLabel(l10n, method),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: thalabMuted(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        _settingsGroup(
                          key: const ValueKey('prayer-settings-madhab'),
                          icon: Icons.nightlight_round,
                          title: l10n.prayerSettingsMadhab,
                          children: [
                            SegmentedButton<String>(
                              key: const ValueKey('prayer-madhab-toggle'),
                              showSelectedIcon: false,
                              style: SegmentedButton.styleFrom(
                                selectedBackgroundColor:
                                    const Color(0xFFB83A18),
                                selectedForegroundColor: Colors.white,
                              ),
                              segments: [
                                ButtonSegment(
                                  value: 'shafi',
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(l10n.prayerMadhabMajorityShort),
                                  ),
                                ),
                                ButtonSegment(
                                  value: 'hanafi',
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(l10n.prayerMadhabHanafiShort),
                                  ),
                                ),
                              ],
                              selected: {PrayerSettings.asrMadhab},
                              onSelectionChanged: (selection) async {
                                await PrayerSettings.setAsrMadhab(
                                    selection.first);
                                await refresh();
                              },
                            ),
                            const SizedBox(height: 10),
                            Text(
                              l10n.prayerMadhabEffect,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.55,
                                color: thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                        _settingsGroup(
                          key: const ValueKey('prayer-settings-adjust'),
                          icon: Icons.tune_rounded,
                          title: l10n.prayerManualAdjust,
                          children: [
                            for (final key in PrayerSettings.offsetKeys)
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                        PrayerSettings.labelFor(l10n, key)),
                                  ),
                                  IconButton(
                                    tooltip: l10n.prayerOffsetDecrease(
                                        PrayerSettings.labelFor(l10n, key)),
                                    icon: const Icon(Icons.remove_rounded),
                                    onPressed: () async {
                                      await PrayerSettings.setOffset(
                                        key,
                                        PrayerSettings.offsetFor(key) - 1,
                                      );
                                      await refresh();
                                    },
                                  ),
                                  SizedBox(
                                    width: 64,
                                    child: Text(
                                      l10n.prayerOffsetMinutes(
                                          '${PrayerSettings.offsetFor(key)}'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: l10n.prayerOffsetIncrease(
                                        PrayerSettings.labelFor(l10n, key)),
                                    icon: const Icon(Icons.add_rounded),
                                    onPressed: () async {
                                      await PrayerSettings.setOffset(
                                        key,
                                        PrayerSettings.offsetFor(key) + 1,
                                      );
                                      await refresh();
                                    },
                                  ),
                                ],
                              ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.prayerManualAdjustHint,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.55,
                                color: thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                        _settingsGroup(
                          key: const ValueKey('prayer-settings-crescent'),
                          icon: Icons.dark_mode_rounded,
                          title: l10n.prayerSettingsCrescent,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(l10n.prayerHijriAdjust)),
                                IconButton(
                                  tooltip: l10n.hijriOffsetDecrease,
                                  icon: const Icon(Icons.remove_rounded),
                                  onPressed: () async {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    _hijriOffset =
                                        (_hijriOffset - 1).clamp(-2, 2);
                                    await prefs.setInt(
                                        'hijri_day_offset', _hijriOffset);
                                    setSheet(() {});
                                    if (mounted) setState(() {});
                                    RafiqNotificationsService.instance
                                        .requestResyncFromSavedLocation();
                                  },
                                ),
                                SizedBox(
                                  width: 52,
                                  child: Text(
                                    '$_hijriOffset',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w900),
                                  ),
                                ),
                                IconButton(
                                  tooltip: l10n.hijriOffsetIncrease,
                                  icon: const Icon(Icons.add_rounded),
                                  onPressed: () async {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    _hijriOffset =
                                        (_hijriOffset + 1).clamp(-2, 2);
                                    await prefs.setInt(
                                        'hijri_day_offset', _hijriOffset);
                                    setSheet(() {});
                                    if (mounted) setState(() {});
                                    RafiqNotificationsService.instance
                                        .requestResyncFromSavedLocation();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.prayerCrescentHint,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.55,
                                color: thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // زر حفظ ثابت أسفل الشاشة مع ملخص الاختيار الحالي.
                  Container(
                    key: const ValueKey('prayer-settings-save-bar'),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      border: Border(top: BorderSide(color: _borderColor)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.prayerSettingsSummary(
                            resolveLocationLabel(l10n, _locationLabel),
                            summaryMethod,
                            summaryMadhab,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: thalabMuted(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFB83A18),
                                  minimumSize: const Size(0, 50),
                                ),
                                onPressed: () => Navigator.pop(ctx),
                                child: Text(
                                  l10n.prayerSaveApply,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: Text(l10n.commonCancel),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }

  /// بطاقة مجموعة إعدادات: عنوان بأيقونة ومحتوى مجمع، بلا
  /// أي منطق — التنظيم وحده.
  Widget _settingsGroup({
    required Key key,
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFB83A18).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: const Color(0xFFB83A18)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  /// زوايا الطريقة كما تحسبها مكتبة adhan فعلًا (فجر/عشاء)،
  /// أو الطريقة الحالية الفعلية لخيار «تلقائي حسب الموقع».
  String _methodAnglesLabel(AppLocalizations l10n, String method) {
    if (method.isEmpty) {
      return l10n.prayerMethodAutoCurrent(
        PrayerSettings.methodLabelFor(
          l10n,
          activeMethodKey(_coords.latitude, _coords.longitude),
        ),
      );
    }
    final calculationMethod = CalculationMethod.values.firstWhere(
      (m) => m.name.toLowerCase().replaceAll('_', '') == method,
      orElse: () => CalculationMethod.egyptian,
    );
    final params = calculationMethod.getParameters();
    String angle(double value) =>
        value == value.roundToDouble() ? '${value.round()}' : '$value';
    final isha = params.ishaInterval > 0
        ? '${l10n.prayerMaghrib} +${params.ishaInterval}'
        : '${angle(params.ishaAngle ?? 0)}°';
    return '${l10n.prayerFajr} ${angle(params.fajrAngle)}° • '
        '${l10n.prayerIsha} $isha';
  }

  /// نوافل ملوّنة لا بيضاء: ضحى ذهبية ووتر كحلي جنب بعض، وقيام ليل بنفسجي عريض.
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
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _naflCard(
                    l10n.prayerNaflDuha,
                    l10n.prayerNaflDuhaSub,
                    '${formatPrayerTime(l10n, duhaStart)} – '
                    '${formatPrayerTime(l10n, duhaEnd)}',
                    Icons.wb_sunny_rounded,
                    const [Color(0xFFFFE3B3), Color(0xFFFFF3D6)],
                    const Color(0xFF9A6A12),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _naflCard(
                    l10n.prayerNaflWitr,
                    l10n.prayerNaflWitrSub,
                    '${formatPrayerTime(l10n, pt?.isha)} – '
                    '${formatPrayerTime(l10n, pt == null ? null : tomorrowFajr(pt, DateTime.now()))}',
                    Icons.bedtime_rounded,
                    const [Color(0xFF101A33), Color(0xFF1E2A4A)],
                    const Color(0xFFBFD3FF),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _naflCard(
            l10n.prayerNaflQiyam,
            l10n.prayerNaflQiyamSub,
            l10n.prayerNaflStartsAt(formatPrayerTime(l10n, lastThirdNight)),
            Icons.nights_stay_rounded,
            const [Color(0xFF3B2A5C), Color(0xFF5B3A8A)],
            const Color(0xFFE3D6FF),
            wide: true,
          ),
        ],
      ),
    );
  }

  Widget _naflCard(
    String title,
    String subtitle,
    String window,
    IconData icon,
    List<Color> gradient,
    Color accent, {
    bool wide = false,
  }) {
    final dark = gradient.first.computeLuminance() < 0.25;
    final fg = dark ? Colors.white : const Color(0xFF241A12);
    return Container(
      width: wide ? double.infinity : null,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: fg,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            window,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.45,
              color: dark ? Colors.white70 : const Color(0xFF6B5540),
            ),
          ),
        ],
      ),
    );
  }
}
