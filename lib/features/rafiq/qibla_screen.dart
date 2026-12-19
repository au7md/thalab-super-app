import 'dart:async';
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
import '../../core/rafiq_notifications_service.dart';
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

  /// الشاشة تفضل منورة أثناء القبلة فقط (قابل للإقفال من التفاصيل).
  bool _keepAwake = true;

  /// آخر معايرة عملها المستخدم (epoch ms) ودقة GPS بالمتر إن وجدت.
  int? _lastCalibrationMs;
  double? _gpsAccuracyM;

  /// هندسة محاكاة v2: رأس السهم البرتقالي يقف على بُعد 66 من المركز
  /// ومركز علامة الكعبة على بُعد 88، فيبقى فراغ هادئ بينهما ولا
  /// يغطي السهم الكعبة عند الوصول.
  static const double _needleTipRadius = 66;
  static const double _kaabaRadius = 88;
  static const double _compassSize = 288;

  /// Smoothed compass heading; raw magnetometer readings jitter several
  /// degrees, which made the dial shake and the aligned state flicker.
  /// يُحدَّث من اشتراك الحساس لا من build: تنعيم داخل build كان
  /// يتقدم مع كل إعادة بناء لأي سبب فينحرف عن قراءات الحساس.
  double? _smoothedHeading;
  double? _compassAccuracy;
  StreamSubscription<CompassEvent>? _compassSub;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => ThalabPalette.background(context);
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
    _compassSub = FlutterCompass.events?.listen(_onCompassEvent);
    _loadCoordinates();
  }

  void _onCompassEvent(CompassEvent event) {
    final raw = event.heading;
    if (!mounted || raw == null) return;
    final previous = _smoothedHeading;
    final smoothed = previous == null
        ? QiblaMath.normalize360(raw)
        : QiblaMath.smoothHeading(previous, raw, 0.25);
    final accuracyChanged =
        (event.accuracy ?? 0) > 25 != ((_compassAccuracy ?? 0) > 25);
    _smoothedHeading = smoothed;
    _compassAccuracy = event.accuracy;
    // اهتزاز الوصول عند عبور المحاذاة فقط، من الحدث لا من build.
    final aligned = QiblaMath.isAligned(
      QiblaMath.qiblaBearing(_lat, _lng),
      smoothed,
    );
    if (aligned && !_wasAligned && _vibrateOnArrive) {
      Haptics.mediumImpact();
    }
    _wasAligned = aligned;
    // إعادة بناء فقط عند تغير مرئي: حركة أقل من عُشر درجة لا
    // تغيّر القرص ولا النص، والحساس يرسل أسرع من العين.
    if (previous == null ||
        accuracyChanged ||
        QiblaMath.signedDiff(smoothed, previous).abs() >= 0.1) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // للخلفية/غير نشط: أطفئ العلم حتى لا يبقى عالقًا خارج القبلة؛
    // وعند العودة للواجهة والشاشة ما زالت هي الحالية: أعد تشغيله.
    if (state == AppLifecycleState.resumed) {
      if (_keepAwake && (ModalRoute.of(context)?.isCurrent ?? true)) {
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
    _compassSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    ScreenAwake.apply(false);
    super.dispose();
  }

  Future<void> _loadCoordinates() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    final locName = prefs.getString('saved_loc_name');
    if (!mounted) return;
    setState(() {
      _vibrateOnArrive = prefs.getBool('qibla_vibrate_on_arrive') ?? true;
      _useMiles = prefs.getBool('qibla_use_miles') ?? false;
      _keepAwake = prefs.getBool('qibla_keep_awake') ?? true;
      _lastCalibrationMs = prefs.getInt('qibla_last_calibration_ms');
      _gpsAccuracyM = prefs.getDouble('qibla_gps_accuracy_m');
      if (lat != null && lng != null) {
        _lat = lat;
        _lng = lng;
        _locationLabel =
            locName ?? AppLocalizations.of(context).qiblaSavedLocation;
      }
    });
    // الإعداد المحفوظ قد يقفل اليقظة؛ الافتراضي منوّرة في القبلة فقط.
    if (!_keepAwake) ScreenAwake.apply(false);
    if (lat == null || lng == null) _refreshLocation();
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
      await prefs.setDouble('qibla_gps_accuracy_m', pos.accuracy);
      RafiqNotificationsService.instance.requestResyncFromSavedLocation();

      if (mounted) {
        setState(() {
          _permissionDenied = false;
          _gpsAccuracyM = pos.accuracy;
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
    final l10n = AppLocalizations.of(context);
    var query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) {
          final isEn = l10n.localeName.startsWith('en');
          final cities = _quickCities
              .where(
                (c) =>
                    query.isEmpty ||
                    c.name.contains(query) ||
                    c.nameEn.toLowerCase().contains(query.toLowerCase()),
              )
              .toList();
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.86,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                18,
                18,
                24 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.qiblaChangeLocationTitle,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.qiblaLocationPrivacyBody,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.55,
                      color: thalabMuted(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ThalabPalette.accent(context),
                      foregroundColor: ThalabPalette.onAccent(context),
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _refreshLocation();
                    },
                    icon: _isUpdating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.my_location_rounded),
                    label: Text(l10n.qiblaUseCurrentLocation),
                  ),
                  TextButton(
                    onPressed: _openNoLocationSheet,
                    child: Text(l10n.qiblaDontEnableLocation),
                  ),
                  TextField(
                    onChanged: (v) => setSheet(() => query = v.trim()),
                    decoration: InputDecoration(
                      hintText: l10n.qiblaSearchCity,
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: _innerBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.qiblaQuickCities,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: cities.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final c = cities[idx];
                        final bearing = QiblaMath.qiblaBearing(
                          c.lat,
                          c.lng,
                        ).round();
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          tileColor: _innerBg,
                          leading: const Icon(
                            Icons.location_city_rounded,
                            color: Color(0xFFB83A18),
                          ),
                          title: Text(
                            isEn ? c.nameEn : c.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          trailing: Text(
                            '$bearing°',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFB83A18),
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
                            await prefs.remove('qibla_gps_accuracy_m');
                            RafiqNotificationsService.instance
                                .requestResyncFromSavedLocation();
                            if (mounted) {
                              setState(() {
                                _permissionDenied = false;
                                _gpsAccuracyM = null;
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
                  const SizedBox(height: 10),
                  Text(
                    l10n.qiblaPrivacyNote,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// بديل «مش عايز أفعّل الموقع»: شرح الخصوصية (الحساب على الجهاز)
  /// مع اختيار مدينة يدويًا بدل تفعيل الإذن.
  void _openNoLocationSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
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
            Text(
              l10n.qiblaPermissionTitle,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.qiblaPermissionBody,
              style: TextStyle(
                height: 1.65,
                color: thalabMuted(context),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ThalabPalette.accent(context),
                foregroundColor: ThalabPalette.onAccent(context),
                minimumSize: const Size(0, 48),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _refreshLocation();
              },
              child: Text(l10n.qiblaEnablePermission),
            ),
            TextButton(
              // يرجع لقائمة المدن اللي تحتها لاختيار مدينة يدويًا.
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.qiblaPickManually),
            ),
          ],
        ),
      ),
    );
  }

  String _accuracyLevel(AppLocalizations l10n, double? accuracy) {
    if (accuracy == null) return l10n.qiblaAccuracyUnknown;
    if (accuracy <= 15) return l10n.qiblaAccuracyGood;
    if (accuracy <= 25) return l10n.qiblaAccuracyMedium;
    return l10n.qiblaAccuracyLow;
  }

  String _locationAccuracyText(AppLocalizations l10n) {
    final acc = _gpsAccuracyM;
    if (acc == null) return l10n.qiblaLocationSet;
    return acc <= 50
        ? l10n.qiblaLocationAccuracyGood
        : l10n.qiblaLocationAccuracyMedium;
  }

  String _lastCalibrationText(AppLocalizations l10n, double? accuracy) {
    final ms = _lastCalibrationMs;
    if (ms == null) return l10n.qiblaNeverCalibrated;
    final when = DateTime.fromMillisecondsSinceEpoch(ms);
    final base = DateTime.now().difference(when).inMinutes < 60
        ? l10n.qiblaCalibratedJustNow
        : l10n.qiblaCalibratedOn('${when.day}/${when.month}/${when.year}');
    return '$base • ${_accuracyLevel(l10n, accuracy)}';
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

  void _openCalibrationSheet({
    required double? accuracy,
    required double angle,
    required String direction,
  }) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.compass_calibration_rounded,
                    color: Color(0xFFB83A18),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.qiblaCalibrateTitle,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  _AccuracyBadge(text: _accuracyLevel(l10n, accuracy)),
                ],
              ),
              const SizedBox(height: 8),
              const Center(child: _FigureEight()),
              const SizedBox(height: 8),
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
                        backgroundColor: ThalabPalette.accent(context),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(step, style: const TextStyle(height: 1.55)),
                      ),
                    ],
                  ),
                ),
              Text(
                l10n.qiblaCalibrateBody,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: thalabMuted(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.qiblaCalibrateNowAccuracy(_accuracyLevel(l10n, accuracy)),
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: thalabMuted(context),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: () async {
                  final now = DateTime.now().millisecondsSinceEpoch;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setInt('qibla_last_calibration_ms', now);
                  if (mounted) setState(() => _lastCalibrationMs = now);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(l10n.qiblaCalibrateDone),
              ),
              TextButton(
                onPressed: () => _openNoCompassSheet(angle, direction),
                child: Text(l10n.qiblaNoCompassQuestion),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// بديل «الهاتف مفيهوش بوصلة؟»: الزاوية مرجعًا ثابتًا من الشمال.
  void _openNoCompassSheet(double angle, String direction) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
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
                const Icon(Icons.explore_off_rounded, color: Color(0xFFB83A18)),
                const SizedBox(width: 10),
                Text(
                  l10n.qiblaNoCompassTitle,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.qiblaNoCompassBody(angle.toStringAsFixed(1), direction),
              style: const TextStyle(height: 1.65, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetailsSheet(
    double angle,
    double distanceKm,
    String direction,
    double? accuracy,
  ) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.qiblaDetails,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                resolveLocationLabel(l10n, _locationLabel),
                style: TextStyle(color: thalabMuted(context)),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _QiblaInfoTile(
                      icon: Icons.explore_rounded,
                      label:
                          '${l10n.qiblaAngleLabel} ${l10n.qiblaAngleFromTrueNorth}',
                      value: '${angle.toStringAsFixed(0)}° • $direction',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QiblaInfoTile(
                      icon: Icons.straighten_rounded,
                      label:
                          '${l10n.qiblaDistanceLabel} ${l10n.qiblaDistanceStraight}',
                      value: _useMiles
                          ? l10n.qiblaDistanceMiles(
                              (distanceKm * 0.621371).round(),
                            )
                          : l10n.qiblaDistanceKm(distanceKm.toStringAsFixed(0)),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.qiblaVibrateOnArrive),
                subtitle: Text(l10n.qiblaVibrateOnArriveSub),
                value: _vibrateOnArrive,
                onChanged: (v) async {
                  setState(() => _vibrateOnArrive = v);
                  setSheet(() {});
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('qibla_vibrate_on_arrive', v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.qiblaKeepAwake),
                subtitle: Text(l10n.qiblaKeepAwakeSub),
                value: _keepAwake,
                onChanged: (v) async {
                  setState(() => _keepAwake = v);
                  setSheet(() {});
                  // اليقظة للقبلة فقط: تشغيل/إطفاء فوري وأنت فيها،
                  // وdispose والخلفية يطفئانها دائمًا.
                  ScreenAwake.apply(v);
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('qibla_keep_awake', v);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.qiblaDistanceUnit),
                trailing: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(l10n.qiblaUnitKm)),
                    ButtonSegment(value: true, label: Text(l10n.qiblaUnitMile)),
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
                leading: const Icon(
                  Icons.all_inclusive_rounded,
                  color: Color(0xFFB83A18),
                ),
                title: Text(l10n.qiblaLastCalibration),
                subtitle: Text(_lastCalibrationText(l10n, accuracy)),
                trailing: TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openCalibrationSheet(
                      accuracy: accuracy,
                      angle: angle,
                      direction: direction,
                    );
                  },
                  child: Text(l10n.qiblaCalibrateAction),
                ),
              ),
            ],
          ),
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.qiblaTitle),
            Text(
              l10n.qiblaSubtitle,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: thalabMuted(context),
              ),
            ),
          ],
        ),
      ),
      body: Builder(
        builder: (context) {
          final hasCompass = _smoothedHeading != null;
          final heading = _smoothedHeading ?? 0.0;
          final accuracy = _compassAccuracy;
          final lowAccuracy = accuracy != null && accuracy > 25;

          final angleDiff = (qiblaDirection - heading) * (math.pi / 180);
          final normalizedDiff = QiblaMath.signedDiff(qiblaDirection, heading);
          final isAligned =
              hasCompass && QiblaMath.isAligned(qiblaDirection, heading);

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
                            color: ThalabPalette.accent(context)
                                .withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFF2E7D4F)
                                    .withValues(alpha: _isDark ? 0.22 : 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.my_location_rounded,
                                color: Color(0xFF2E7D4F),
                                size: 20,
                              ),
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
                                          '${_locationAccuracyText(l10n)} • ${l10n.qiblaChangeLocation}',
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
                            if (_isUpdating)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFFB83A18),
                                ),
                              )
                            else
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: thalabMuted(context),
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
                          color: ThalabPalette.accent(context)
                              .withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.qiblaPermissionTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.qiblaPermissionBody,
                            style: TextStyle(
                              height: 1.6,
                              color: thalabMuted(context),
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: ThalabPalette.accent(context),
                              foregroundColor: ThalabPalette.onAccent(context),
                              minimumSize: const Size(0, 48),
                            ),
                            onPressed: _refreshLocation,
                            child: Text(l10n.qiblaEnablePermission),
                          ),
                          TextButton(
                            onPressed: _openCityPickerSheet,
                            child: Text(l10n.qiblaPickManually),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Semantics(
                    // إعلان حي عند المحاذاة فقط؛ نص «تبقّى كذا
                    // درجة» المتغير كل لحظة كان يغرق قارئ الشاشة.
                    liveRegion: isAligned,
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
                            : ThalabPalette.accent(context)
                                  .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isAligned
                              ? const Color(0xFF78836A)
                              : ThalabPalette.accent(context)
                                    .withValues(alpha: 0.4),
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
                                  ? l10n.qiblaTurnRightRemaining(
                                      normalizedDiff.abs().round(),
                                    )
                                  : l10n.qiblaTurnLeftRemaining(
                                      normalizedDiff.abs().round(),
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
                      child: SizedBox(
                        width: _compassSize + 12,
                        height: _compassSize + 26,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // سهم اتجاه الهاتف فوق، صغير وهادئ.
                            Positioned(
                              top: 0,
                              child: Container(
                                width: 4,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: isAligned
                                      ? const Color(0xFF2E7D4F)
                                      : _textColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            // حلقة وصول خضراء هادئة حول البوصلة.
                            AnimatedContainer(
                              duration: ThalabMotion.effective(
                                context,
                                const Duration(milliseconds: 400),
                              ),
                              width: _compassSize + 10,
                              height: _compassSize + 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isAligned
                                      ? const Color(0xFFBFE6CD)
                                      : Colors.transparent,
                                  width: 5,
                                ),
                              ),
                            ),
                            Container(
                              width: _compassSize,
                              height: _compassSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  center: const Alignment(0, -0.16),
                                  colors: _isDark
                                      ? [_cardBg, _innerBg]
                                      : const [
                                          Color(0xFFFFFEF9),
                                          Color(0xFFFFF6E3),
                                          Color(0xFFF7E8CF),
                                        ],
                                  stops: _isDark ? null : const [0, 0.7, 1],
                                ),
                                border: Border.all(
                                  color: _isDark
                                      ? ThalabTheme.darkBorder
                                      : const Color(0xFFECD9B8),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        (isAligned
                                                ? const Color(0xFF2E7D4F)
                                                : const Color(0xFF784B14))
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
                                  textColor: _textColor,
                                ),
                              ),
                            ),
                            // علامة الكعبة عند زاوية القبلة: مركزها على
                            // بُعد 88 من المركز، والسهم أطول قليلًا ويقف قبلها.
                            Positioned(
                              left:
                                  (_compassSize + 12) / 2 +
                                  _kaabaRadius * math.sin(angleDiff) -
                                  22,
                              top:
                                  (_compassSize + 26) / 2 -
                                  _kaabaRadius * math.cos(angleDiff) -
                                  17,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2B2118),
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                        color: const Color(0xFF171310),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.28,
                                          ),
                                          blurRadius: 14,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Align(
                                      alignment: const Alignment(0, 0.35),
                                      child: Container(
                                        height: 4,
                                        color: const Color(0xFFC9A24B),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    l10n.qiblaKaabaMark,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF8A5A1D),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // سهم القبلة البرتقالي: رأسه على بُعد
                            // 66 من المركز فلا يغطي الكعبة أبدًا.
                            CustomPaint(
                              size: const Size(_compassSize, _compassSize),
                              painter: _QiblaNeedlePainter(
                                angleRad: angleDiff,
                                tipRadius: _needleTipRadius,
                                color: isAligned
                                    ? const Color(0xFF2E7D4F)
                                    : const Color(0xFFB83A18),
                              ),
                            ),
                            Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: _isDark
                                    ? _cardBg
                                    : const Color(0xFFFFFDF7),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFB83A18),
                                  width: 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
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
                          value: '${qiblaDirection.toStringAsFixed(0)}°',
                          subtitle:
                              '${l10n.qiblaAngleFromTrueNorth} • $directionName',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QiblaInfoTile(
                          icon: Icons.straighten_rounded,
                          label: l10n.qiblaDistanceLabel,
                          value: _useMiles
                              ? l10n.qiblaDistanceMiles(
                                  (distanceKm * 0.621371).round(),
                                )
                              : l10n.qiblaDistanceKm(
                                  distanceKm.toStringAsFixed(0),
                                ),
                          subtitle: l10n.qiblaDistanceStraight,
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
                          color: ThalabPalette.accent(context)
                              .withValues(alpha: 0.35),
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
                    icon: Icons.all_inclusive_rounded,
                    title: l10n.qiblaCalibrateTitle,
                    subtitle: l10n.qiblaCalibrateRowSub,
                    badge: _accuracyLevel(l10n, accuracy),
                    onTap: () => _openCalibrationSheet(
                      accuracy: accuracy,
                      angle: qiblaDirection,
                      direction: directionName,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _QiblaActionRow(
                    icon: Icons.settings_rounded,
                    title: l10n.qiblaDetailsSettingsTitle,
                    subtitle: l10n.qiblaDetailsSub,
                    onTap: () => _openDetailsSheet(
                      qiblaDirection,
                      distanceKm,
                      directionName,
                      accuracy,
                    ),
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
  final String? badge;
  final VoidCallback onTap;
  const _QiblaActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onTap,
  });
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
                : ThalabTheme.softBorder,
          ),
        ),
        leading: Icon(icon, color: const Color(0xFFB83A18)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null) ...[
              _AccuracyBadge(text: badge!),
              const SizedBox(width: 4),
            ],
            Icon(thalabForwardChevron(context)),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

class _QiblaInfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? subtitle;

  const _QiblaInfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.subtitle,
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
                  if (subtitle != null)
                    Text(
                      subtitle!,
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
          ],
        ),
      ),
    );
  }
}

class _CompassDialPainter extends CustomPainter {
  final Map<int, String> labels;
  final double headingDeg;
  final Color textColor;

  _CompassDialPainter({
    required this.labels,
    required this.headingDeg,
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

    for (int deg = 0; deg < 360; deg += 5) {
      final isMajor = deg % 90 == 0;
      final isMid = deg % 30 == 0;
      tickPaint.color = deg == 0
          ? const Color(0xFFC0392B)
          : isMid
          ? const Color(0xFFB99C66)
          : const Color(0xFFD9C49C);
      tickPaint.strokeWidth = isMid ? 3 : 2;

      // الشرط الصغيرة داخل حافة الدائرة تمامًا بلا خروج: طرفها
      // الخارجي قبل الحافة بمسافة واضحة وطولها أقصر.
      final outerR = radius - 20;
      final innerR = outerR - (isMajor ? 12 : (isMid ? 11 : 7));
      final rad = (deg - 90) * math.pi / 180;

      canvas.drawLine(
        Offset(math.cos(rad) * innerR, math.sin(rad) * innerR),
        Offset(math.cos(rad) * outerR, math.sin(rad) * outerR),
        tickPaint,
      );
    }

    labels.forEach((deg, text) {
      final rad = (deg - 90) * math.pi / 180;
      final rText = radius - 44;
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: deg == 0
                ? const Color(0xFFC0392B)
                : textColor.withValues(alpha: 0.72),
            fontWeight: FontWeight.w800,
            fontSize: 15,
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
      oldDelegate.textColor != textColor;
}

/// شارة دقة هادئة (جيدة/متوسطة/منخفضة) لصف المعايرة وورقتها.
class _AccuracyBadge extends StatelessWidget {
  final String text;
  const _AccuracyBadge({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFD59A2A).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Color(0xFF8A5A1D),
        ),
      ),
    );
  }
}

/// سهم القبلة الأصغر (v2): رأس مثلث يقف على بُعد [tipRadius] من
/// المركز وساق قصيرة للمركز، فلا يغطي علامة الكعبة عند الوصول.
class _QiblaNeedlePainter extends CustomPainter {
  final double angleRad;
  final double tipRadius;
  final Color color;

  _QiblaNeedlePainter({
    required this.angleRad,
    required this.tipRadius,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angleRad);
    // الساق: من المركز حتى قاعدة الرأس.
    final shaft = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [color.withValues(alpha: 0.45), color],
      ).createShader(Rect.fromLTWH(-2, -tipRadius, 4, tipRadius))
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, Offset(0, -(tipRadius - 20)), shaft);
    // الرأس: مثلث قمته عند tipRadius بالضبط.
    final head = Path()
      ..moveTo(0, -tipRadius)
      ..lineTo(7, -(tipRadius - 22))
      ..lineTo(-7, -(tipRadius - 22))
      ..close();
    canvas.drawPath(head, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _QiblaNeedlePainter oldDelegate) =>
      oldDelegate.angleRad != angleRad ||
      oldDelegate.tipRadius != tipRadius ||
      oldDelegate.color != color;
}

/// حركة ٨ متحركة لورقة المعايرة؛ ثابتة عند تقليل الحركة.
class _FigureEight extends StatefulWidget {
  const _FigureEight();

  @override
  State<_FigureEight> createState() => _FigureEightState();
}

class _FigureEightState extends State<_FigureEight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ThalabMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => CustomPaint(
        size: const Size(120, 64),
        painter: _FigureEightPainter(progress: _controller.value),
      ),
    );
  }
}

class _FigureEightPainter extends CustomPainter {
  final double progress;
  _FigureEightPainter({required this.progress});

  Offset _point(Size size, double t) {
    final a = t * 2 * math.pi;
    return Offset(
      size.width / 2 + math.sin(a) * size.width * 0.42,
      size.height / 2 + math.sin(a) * math.cos(a) * size.height * 0.72,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (var i = 0; i <= 72; i++) {
      final pt = _point(size, i / 72);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFD59A2A).withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      _point(size, progress),
      6,
      Paint()..color = const Color(0xFFB83A18),
    );
  }

  @override
  bool shouldRepaint(covariant _FigureEightPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
