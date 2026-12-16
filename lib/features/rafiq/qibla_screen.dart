import 'dart:math' as math;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/screen_awake.dart';

import 'package:geolocator/geolocator.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../core/location_places.dart';
import '../../core/qibla_math.dart';
import 'prayer_times_ui.dart';
import '../../core/ui_kit.dart';
import '../../core/motion.dart';
import '../../l10n/app_localizations.dart';

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> with WidgetsBindingObserver {
  double _lat = 30.0444;
  double _lng = 31.2357;
  String _locationLabel = offlineCityPresets.first.labelAr;
  bool _isUpdating = false;
  bool _wasAligned = false;
  bool _permissionDenied = false;
  bool _vibrateOnArrive = true;
  bool _useMiles = false;

  /// Smoothed compass heading; raw magnetometer readings jitter several
  /// degrees, which made the dial shake and the aligned state flicker.
  double? _smoothedHeading;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  /// مدن سريعة: الاسم العربي هو التسمية القانونية المحفوظة في
  /// `saved_loc_name` كما كانت دائمًا، والإنجليزي للعرض فقط.
  static const List<({String name, String nameEn, double lat, double lng})>
      _quickCities = [
    (name: 'القاهرة، مصر', nameEn: 'Cairo, Egypt', lat: 30.0444, lng: 31.2357),
    (
      name: 'الإسكندرية، مصر',
      nameEn: 'Alexandria, Egypt',
      lat: 31.2001,
      lng: 29.9187,
    ),
    (name: 'الجيزة، مصر', nameEn: 'Giza, Egypt', lat: 30.0131, lng: 31.2089),
    (
      name: 'المنصورة، مصر',
      nameEn: 'Mansoura, Egypt',
      lat: 31.0409,
      lng: 31.3785,
    ),
    (name: 'طنطا، مصر', nameEn: 'Tanta, Egypt', lat: 30.7865, lng: 31.0004),
    (
      name: 'الزقازيق، مصر',
      nameEn: 'Zagazig, Egypt',
      lat: 30.5877,
      lng: 31.5020,
    ),
    (name: 'أسيوط، مصر', nameEn: 'Asyut, Egypt', lat: 27.1783, lng: 31.1859),
    (name: 'أسوان، مصر', nameEn: 'Aswan, Egypt', lat: 24.0889, lng: 32.8998),
    (
      name: 'مكة المكرمة، السعودية',
      nameEn: 'Makkah, Saudi Arabia',
      lat: 21.4225,
      lng: 39.8262,
    ),
    (
      name: 'المدينة المنورة، السعودية',
      nameEn: 'Madinah, Saudi Arabia',
      lat: 24.4672,
      lng: 39.6111,
    ),
    (
      name: 'الرياض، السعودية',
      nameEn: 'Riyadh, Saudi Arabia',
      lat: 24.7136,
      lng: 46.6753,
    ),
    (name: 'دبي، الإمارات', nameEn: 'Dubai, UAE', lat: 25.2048, lng: 55.2708),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // الشاشة تبقى مستيقظة ما دامت القبلة ظاهرة فقط: المستخدم يحرّك
    // الهاتف وينتظر المحاذاة بلا لمس، فلا تنطفئ الشاشة في وجهه.
    ScreenAwake.apply(true);
    _loadCoordinates();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // للخلفية/غير نشط: أطفئ العلم حتى لا يبقى عالقًا خارج القبلة؛
    // وعند العودة للواجهة والشاشة ما زالت هي الحالية: أعد تشغيله.
    if (state == AppLifecycleState.resumed) {
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        ScreenAwake.apply(true);
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      ScreenAwake.apply(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ScreenAwake.apply(false);
    super.dispose();
  }

  Future<void> _loadCoordinates() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    final locName = prefs.getString('saved_loc_name');
    _vibrateOnArrive = prefs.getBool('qibla_vibrate_on_arrive') ?? true;
    _useMiles = prefs.getBool('qibla_use_miles') ?? false;

    if (lat != null && lng != null && mounted) {
      setState(() {
        _lat = lat;
        _lng = lng;
        _locationLabel =
            locName ?? AppLocalizations.of(context).qiblaSavedLocation;
      });
    } else {
      _refreshLocation();
    }
  }

  Future<void> _refreshLocation() async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).qiblaEnableGps),
            ),
          );
        }
        return;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        // حالة رفض صريحة في الشاشة مع بديل اختيار مدينة يدويًا.
        if (mounted) setState(() => _permissionDenied = true);
        if (mounted) {
          final l10n = AppLocalizations.of(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                perm == LocationPermission.deniedForever
                    ? l10n.locGpsDeniedForever
                    : l10n.locGpsDenied,
              ),
            ),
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

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('saved_lat', pos.latitude);
      await prefs.setDouble('saved_lng', pos.longitude);
      final coordsText =
          '${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)}';
      // التسمية المحفوظة عربية قانونية دائمًا مهما كانت لغة
      // الواجهة، والعرض يترجمها (resolveLocationLabel).
      await prefs.setString(
        'saved_loc_name',
        lookupAppLocalizations(const Locale('ar'))
            .qiblaCurrentLocation(coordsText),
      );
      await prefs.setString('saved_loc_mode', savedLocModeGps);

      if (mounted) {
        setState(() {
          _permissionDenied = false;
          _lat = pos.latitude;
          _lng = pos.longitude;
          _locationLabel = lookupAppLocalizations(const Locale('ar'))
              .qiblaCurrentLocation(coordsText);
        });
      }
    } catch (e) {
      debugPrint('qibla_screen: read compass sensor failed: $e');
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  void _openCityPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppLocalizations.of(context).qiblaPickCityOfflineTitle,
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB83A18),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48)),
              onPressed: () {
                Navigator.pop(ctx);
                _refreshLocation();
              },
              icon: const Icon(Icons.my_location_rounded),
              label: Text(AppLocalizations.of(context).qiblaUseCurrentLocation),
            ),
            const SizedBox(height: 10),
            Text(AppLocalizations.of(context).qiblaQuickCities,
                style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            SizedBox(
              height: 290,
              child: ListView.separated(
                itemCount: _quickCities.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (context, idx) {
                  final c = _quickCities[idx];
                  final isEn =
                      AppLocalizations.of(context).localeName.startsWith('en');
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    tileColor: _innerBg,
                    leading: Icon(
                      Icons.location_city_rounded,
                      color: const Color(0xFFB83A18),
                    ),
                    title: Text(
                      isEn ? c.nameEn : c.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    onTap: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setDouble('saved_lat', c.lat);
                      await prefs.setDouble('saved_lng', c.lng);
                      await prefs.setString('saved_loc_name', c.name);
                      await prefs.setString(
                        'saved_loc_mode',
                        savedLocModeOffline,
                      );
                      if (mounted) {
                        setState(() {
                          _permissionDenied = false;
                          _lat = c.lat;
                          _lng = c.lng;
                          _locationLabel = c.name;
                        });
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Text(AppLocalizations.of(context).qiblaPrivacyNote,
                style: TextStyle(
                    fontSize: 12, height: 1.5, color: thalabMuted(context))),
          ],
        ),
      ),
    );
  }

  String _directionName(AppLocalizations l10n, double bearing) {
    switch (QiblaMath.cardinalSector(bearing)) {
      case 0:
        return l10n.qiblaDirN;
      case 1:
        return l10n.qiblaDirNE;
      case 2:
        return l10n.qiblaDirE;
      case 3:
        return l10n.qiblaDirSE;
      case 4:
        return l10n.qiblaDirS;
      case 5:
        return l10n.qiblaDirSW;
      case 6:
        return l10n.qiblaDirW;
      default:
        return l10n.qiblaDirNW;
    }
  }

  void _openCalibrationSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.compass_calibration_rounded,
                  color: const Color(0xFFB83A18),
                ),
                const SizedBox(width: 10),
                Text(
                  l10n.qiblaCalibrateTitle,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Center(
                child: Icon(Icons.all_inclusive_rounded,
                    size: 54, color: Color(0xFFD59A2A))),
            const SizedBox(height: 14),
            for (final (i, step) in [
              l10n.qiblaCalibrateStep1,
              l10n.qiblaCalibrateStep2,
              l10n.qiblaCalibrateStep3,
            ].indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                          radius: 13,
                          backgroundColor: const Color(0xFFB83A18),
                          child: Text('${i + 1}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900))),
                      const SizedBox(width: 10),
                      Expanded(
                          child:
                              Text(step, style: const TextStyle(height: 1.55))),
                    ]),
              ),
            Text(l10n.qiblaCalibrateBody,
                style: TextStyle(
                    fontSize: 12.5, height: 1.6, color: thalabMuted(context))),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB83A18),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.qiblaCalibrateDone),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetailsSheet(double angle, double distanceKm, String direction) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.qiblaDetails,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(resolveLocationLabel(l10n, _locationLabel),
                    style: TextStyle(color: thalabMuted(context))),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                      child: _QiblaInfoTile(
                          icon: Icons.explore_rounded,
                          label:
                              '${l10n.qiblaAngleLabel} ${l10n.qiblaAngleFromTrueNorth}',
                          value: '${angle.toStringAsFixed(0)}° • $direction')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _QiblaInfoTile(
                          icon: Icons.straighten_rounded,
                          label:
                              '${l10n.qiblaDistanceLabel} ${l10n.qiblaDistanceStraight}',
                          value: _useMiles
                              ? l10n.qiblaDistanceMiles(
                                  (distanceKm * 0.621371).round())
                              : l10n.qiblaDistanceKm(
                                  distanceKm.toStringAsFixed(0)))),
                ]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.qiblaVibrateOnArrive),
                  subtitle: Text(l10n.qiblaVibrateOnArriveSub),
                  value: _vibrateOnArrive,
                  activeThumbColor: const Color(0xFFB83A18),
                  onChanged: (v) async {
                    setState(() => _vibrateOnArrive = v);
                    setSheet(() {});
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('qibla_vibrate_on_arrive', v);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.qiblaDistanceUnit),
                  trailing: SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                          value: false, label: Text(l10n.qiblaUnitKm)),
                      ButtonSegment(
                          value: true, label: Text(l10n.qiblaUnitMile)),
                    ],
                    selected: {_useMiles},
                    onSelectionChanged: (sel) async {
                      setState(() => _useMiles = sel.first);
                      setSheet(() {});
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('qibla_use_miles', _useMiles);
                    },
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.all_inclusive_rounded,
                      color: Color(0xFFB83A18)),
                  title: Text(l10n.qiblaCalibrateTitle),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openCalibrationSheet();
                  },
                ),
              ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final qiblaDirection = QiblaMath.qiblaBearing(_lat, _lng);
    final distanceKm = QiblaMath.distanceToKaabaKm(_lat, _lng);
    final directionName = _directionName(l10n, qiblaDirection);

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF211E1A)
          : const Color(0xFFFFF7ED),
      appBar: AppBar(
        title: Text(l10n.qiblaTitle),
        actions: [
          IconButton(
            tooltip: l10n.qiblaPickCityOffline,
            icon: Icon(
              Icons.edit_location_alt_rounded,
              color: const Color(0xFFB83A18),
            ),
            onPressed: _openCityPickerSheet,
          ),
          IconButton(
            tooltip: l10n.qiblaRefreshGps,
            icon: _isUpdating
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: const Color(0xFFB83A18),
                    ),
                  )
                : Icon(
                    Icons.my_location_rounded,
                    color: const Color(0xFFB83A18),
                  ),
            onPressed: _refreshLocation,
          ),
          IconButton(
            tooltip: l10n.qiblaCalibrateTitle,
            icon: Icon(
              Icons.compass_calibration_rounded,
              color: const Color(0xFFB83A18),
            ),
            onPressed: _openCalibrationSheet,
          ),
        ],
      ),
      body: StreamBuilder<CompassEvent>(
        stream: FlutterCompass.events,
        builder: (context, snapshot) {
          final hasCompass = snapshot.hasData && snapshot.data?.heading != null;
          final rawHeading = snapshot.data?.heading;
          if (rawHeading != null) {
            _smoothedHeading = _smoothedHeading == null
                ? QiblaMath.normalize360(rawHeading)
                : QiblaMath.smoothHeading(_smoothedHeading!, rawHeading, 0.25);
          }
          final heading = _smoothedHeading ?? 0.0;
          final accuracy = snapshot.data?.accuracy;
          final lowAccuracy = accuracy != null && accuracy > 25;

          final angleDiff = (qiblaDirection - heading) * (math.pi / 180);
          final normalizedDiff = QiblaMath.signedDiff(qiblaDirection, heading);
          final isAligned =
              hasCompass && QiblaMath.isAligned(qiblaDirection, heading);

          if (isAligned && !_wasAligned) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _vibrateOnArrive) Haptics.mediumImpact();
            });
          }
          _wasAligned = isAligned;

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FadeSlideIn(
                    child: PressableScale(
                      onTap: _openCityPickerSheet,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFFB83A18)
                                  .withValues(alpha: _isDark ? 0.24 : 0.14),
                              _cardBg,
                            ],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color:
                                const Color(0xFFB83A18).withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFB83A18)
                                    .withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.explore_rounded,
                                  color: Color(0xFFB83A18), size: 26),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    resolveLocationLabel(l10n, _locationLabel),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_rounded,
                                        size: 14,
                                        color: const Color(0xFFB83A18),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '${l10n.qiblaLocationSet} • ${l10n.qiblaChangeLocation}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: thalabMuted(context),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFB83A18),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                '${qiblaDirection.toStringAsFixed(0)}°',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_permissionDenied) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color:
                                const Color(0xFFB83A18).withValues(alpha: 0.4)),
                      ),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(l10n.qiblaPermissionTitle,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900, fontSize: 15)),
                            const SizedBox(height: 6),
                            Text(l10n.qiblaPermissionBody,
                                style: TextStyle(
                                    height: 1.6,
                                    color: thalabMuted(context),
                                    fontSize: 12.5)),
                            const SizedBox(height: 12),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFB83A18),
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 48)),
                              onPressed: _refreshLocation,
                              child: Text(l10n.qiblaEnablePermission),
                            ),
                            TextButton(
                                onPressed: _openCityPickerSheet,
                                child: Text(l10n.qiblaPickManually)),
                          ]),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: AnimatedContainer(
                      duration: ThalabMotion.effective(
                        context,
                        const Duration(milliseconds: 250),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isAligned
                            ? const Color(0xFF78836A).withValues(alpha: 0.15)
                            : const Color(0xFFB83A18).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isAligned
                              ? const Color(0xFF78836A)
                              : const Color(0xFFB83A18).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (hasCompass)
                            Icon(
                              isAligned
                                  ? Icons.check_circle_rounded
                                  : (normalizedDiff > 0
                                      ? Icons.turn_right_rounded
                                      : Icons.turn_left_rounded),
                              color: isAligned
                                  ? const Color(0xFF78836A)
                                  : const Color(0xFFB83A18),
                              size: 20,
                            ),
                          if (hasCompass) const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              !hasCompass
                                  ? l10n.qiblaAngleFromNorth(
                                      qiblaDirection.toStringAsFixed(1),
                                      directionName,
                                    )
                                  : isAligned
                                      ? l10n.qiblaAligned
                                      : normalizedDiff > 0
                                          ? l10n.qiblaTurnRight(
                                              normalizedDiff
                                                  .abs()
                                                  .toStringAsFixed(0),
                                            )
                                          : l10n.qiblaTurnLeft(
                                              normalizedDiff
                                                  .abs()
                                                  .toStringAsFixed(0),
                                            ),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isAligned
                                    ? const Color(0xFF78836A)
                                    : const Color(0xFFB83A18),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Semantics(
                    label: l10n.qiblaDialSemantics(
                      qiblaDirection.toStringAsFixed(0),
                      directionName,
                    ),
                    child: ExcludeSemantics(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            top: 0,
                            child: Container(
                              width: 4,
                              height: 18,
                              decoration: BoxDecoration(
                                color: isAligned
                                    ? const Color(0xFF78836A)
                                    : _textColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.only(top: 10),
                            width: 285,
                            height: 285,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _cardBg,
                              border: Border.all(
                                color: isAligned
                                    ? const Color(0xFF78836A)
                                    : const Color(0xFFB83A18),
                                width: isAligned ? 6 : 4.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (isAligned
                                          ? const Color(0xFF78836A)
                                          : const Color(0xFFB83A18))
                                      .withValues(alpha: 0.16),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: CustomPaint(
                              painter: _CompassDialPainter(
                                labels: {
                                  0: l10n.qiblaDialN,
                                  90: l10n.qiblaDialE,
                                  180: l10n.qiblaDialS,
                                  270: l10n.qiblaDialW,
                                },
                                headingDeg: hasCompass ? heading : 0.0,
                                activeColor: isAligned
                                    ? const Color(0xFF78836A)
                                    : const Color(0xFFB83A18),
                                textColor: _textColor,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Transform.rotate(
                              angle: angleDiff,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      color: isAligned
                                          ? const Color(0xFF78836A)
                                          : const Color(0xFF1E1E1E),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0xFFD59A2A),
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.mosque_rounded,
                                      color: Color(0xFFD59A2A),
                                      size: 28,
                                    ),
                                  ),
                                  Container(
                                    width: 6,
                                    height: 86,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          isAligned
                                              ? const Color(0xFF78836A)
                                              : const Color(0xFFB83A18),
                                          (isAligned
                                                  ? const Color(0xFF78836A)
                                                  : const Color(0xFFB83A18))
                                              .withValues(alpha: 0.25),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 82),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: _textColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: _QiblaInfoTile(
                          icon: Icons.explore_rounded,
                          label: l10n.qiblaAngleLabel,
                          value: '${qiblaDirection.toStringAsFixed(1)}°',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QiblaInfoTile(
                          icon: Icons.straighten_rounded,
                          label: l10n.qiblaDistanceLabel,
                          value: _useMiles
                              ? l10n.qiblaDistanceMiles(
                                  (distanceKm * 0.621371).round())
                              : l10n.qiblaDistanceKm(
                                  distanceKm.toStringAsFixed(0)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (lowAccuracy)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.amber,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.qiblaLowAccuracy,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (hasCompass && accuracy != null && !lowAccuracy)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        l10n.qiblaAccuracyLabel(accuracy.toStringAsFixed(0)),
                        style: TextStyle(
                          fontSize: 12,
                          color: thalabMuted(context),
                        ),
                      ),
                    ),
                  if (!hasCompass)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color:
                              const Color(0xFFB83A18).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.explore_off_rounded,
                                color: const Color(0xFFB83A18),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                l10n.qiblaNoCompassTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.qiblaNoCompassBody(
                              qiblaDirection.toStringAsFixed(1),
                              directionName,
                            ),
                            style: const TextStyle(fontSize: 12.5, height: 1.6),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    l10n.qiblaHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: thalabMuted(context),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _QiblaActionRow(
                    icon: Icons.info_outline_rounded,
                    title: l10n.qiblaDetails,
                    subtitle: l10n.qiblaDetailsSub,
                    onTap: () => _openDetailsSheet(
                        qiblaDirection, distanceKm, directionName),
                  ),
                  const SizedBox(height: 10),
                  _QiblaActionRow(
                    icon: Icons.all_inclusive_rounded,
                    title: l10n.qiblaCalibrateTitle,
                    subtitle: l10n.qiblaLowAccuracy,
                    onTap: _openCalibrationSheet,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QiblaActionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _QiblaActionRow(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(18),
      child: ListTile(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
                color: Theme.of(context).brightness == Brightness.dark
                    ? ThalabTheme.darkBorder
                    : ThalabTheme.softBorder)),
        leading: Icon(icon, color: const Color(0xFFB83A18)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_left_rounded),
        onTap: onTap,
      ),
    );
  }
}

class _QiblaInfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _QiblaInfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFFB83A18), size: 22),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: thalabMuted(context),
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompassDialPainter extends CustomPainter {
  final Map<int, String> labels;
  final double headingDeg;
  final Color activeColor;
  final Color textColor;

  _CompassDialPainter({
    required this.labels,
    required this.headingDeg,
    required this.activeColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-headingDeg * math.pi / 180);

    final tickPaint = Paint()..strokeCap = StrokeCap.round;

    for (int deg = 0; deg < 360; deg += 15) {
      final isMajor = deg % 90 == 0;
      final isMid = deg % 45 == 0;
      tickPaint.color = deg == 0
          ? Colors.redAccent
          : isMajor
              ? activeColor
              : ThalabTheme.mutedSlate.withValues(alpha: 0.35);
      tickPaint.strokeWidth = isMajor ? 2.6 : 1.3;

      final outerR = radius - 10;
      final innerR = outerR - (isMajor ? 12 : (isMid ? 8 : 5));
      final rad = (deg - 90) * math.pi / 180;

      canvas.drawLine(
        Offset(math.cos(rad) * innerR, math.sin(rad) * innerR),
        Offset(math.cos(rad) * outerR, math.sin(rad) * outerR),
        tickPaint,
      );
    }

    labels.forEach((deg, text) {
      final rad = (deg - 90) * math.pi / 180;
      final rText = radius - 34;
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: deg == 0 ? Colors.redAccent : textColor,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();

      canvas.save();
      canvas.translate(math.cos(rad) * rText, math.sin(rad) * rText);
      canvas.rotate(headingDeg * math.pi / 180);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    });

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CompassDialPainter oldDelegate) =>
      oldDelegate.labels != labels ||
      oldDelegate.headingDeg != headingDeg ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.textColor != textColor;
}
