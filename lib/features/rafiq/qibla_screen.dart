import 'dart:async';
import 'dart:math' as math;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/magnetic_declination.dart';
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
part 'qibla_location.dart';
part 'qibla_city_sheet.dart';
part 'qibla_texts.dart';
part 'qibla_calibration_sheet.dart';
part 'qibla_details_sheet.dart';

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

  /// مشهد السجادة الحية (فكرة «شعاع إلى الكعبة»): كعبة ثابتة
  /// أعلى المشهد، وسجادة زمردية تلف مع البوصلة، وشعاع نور
  /// بينهما يقوى كلما صحّ الاتجاه. أبعاد المشهد ثابتة ويُصغَّر
  /// كله عند ضيق الشاشة فلا يتشوّه تناسقه.
  static const double _sceneWidth = 320;
  static const double _sceneHeight = 392;

  /// Smoothed compass heading in true north; raw magnetometer
  /// readings jitter several degrees, which made the dial shake and
  /// the aligned state flicker.
  /// يُحدَّث من اشتراك الحساس لا من build: تنعيم داخل build كان
  /// يتقدم مع كل إعادة بناء لأي سبب فينحرف عن قراءات الحساس.
  double? _smoothedHeading;

  /// الانحراف المغناطيسي لموقع الشاشة الحالي بالدرجات (شرقي موجب):
  /// البوصلة تقرأ الشمال المغناطيسي والقبلة محسوبة من الحقيقي،
  /// فتُصحَّح كل قراءة به قبل التنعيم. صفر حتى يردّ النظام أو عند
  /// فشل القناة — أي سلوك ما قبل التصحيح، لا انهيار.
  double _declinationDeg = 0;
  double? _compassAccuracy;
  StreamSubscription<CompassEvent>? _compassSub;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => ThalabPalette.background(context);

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
    _refreshDeclination();
    _loadCoordinates();
  }

  /// يجلب انحراف موقع الشاشة الحالي من GeomagneticField الأصلي.
  /// يُنادى عند الفتح وكلما تغيّرت الإحداثيات (محفوظة/GPS/مدينة):
  /// الانحراف خاص بالمكان، وردّ متأخر لموقع سابق يُهمل بمطابقة
  /// الإحداثيات فلا يصحّح قراءات مكان بانحراف مكان آخر.
  Future<void> _refreshDeclination() async {
    final lat = _lat;
    final lng = _lng;
    final value = await MagneticDeclination.declinationDeg(lat, lng);
    if (!mounted || value == null || lat != _lat || lng != _lng) return;
    if (value == _declinationDeg) return;
    setState(() {
      // إزاحة الاتجاه المنعّم بفرق التصحيح نفسه حتى ينعكس فورًا
      // على القرص والمحاذاة ولو ثبت الهاتف بلا حدث حساس جديد.
      final smoothed = _smoothedHeading;
      if (smoothed != null) {
        _smoothedHeading = QiblaMath.normalize360(
          smoothed + (value - _declinationDeg),
        );
      }
      _declinationDeg = value;
    });
  }

  void _onCompassEvent(CompassEvent event) {
    final raw = event.heading;
    if (!mounted || raw == null) return;
    // ورقة فوق القبلة (معايرة/مدن/تفاصيل): القرص غير ظاهر، فلا
    // بناء ولا اهتزاز محاذاة خلفها — أول حدث بعد إغلاقها يحدّث.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    // قراءة الحساس مغناطيسية؛ التصحيح للشمال الحقيقي قبل التنعيم
    // فالقرص والمحاذاة واهتزاز الوصول كلها على مرجع القبلة نفسه.
    final trueRaw = QiblaMath.trueHeading(raw, _declinationDeg);
    final previous = _smoothedHeading;
    final smoothed = previous == null
        ? trueRaw
        : QiblaMath.smoothHeading(previous, trueRaw, 0.25);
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
      // استئناف الحساس مع العودة دائمًا (حارس الحدث يمنع البناء
      // خلف ورقة مفتوحة، وبلا استئناف يعلّق الحساس بعد إغلاقها):
      // pause على EventChannel يلغي تسجيل الحساس أصلًا، فلا
      // قراءات ولا بطارية في الخلفية.
      _compassSub?.resume();
      if (_keepAwake && (ModalRoute.of(context)?.isCurrent ?? true)) {
        ScreenAwake.apply(true);
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _compassSub?.pause();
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
                              ThalabPalette.accentReadable(context)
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
                                        color: ThalabPalette.accentReadable(
                                          context,
                                        ),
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
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: ThalabPalette.accentReadable(context),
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
                                  : ThalabPalette.accentReadable(context),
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
                                    : ThalabPalette.accentReadable(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    label: l10n.qiblaDialSemantics(
                      qiblaDirection.toStringAsFixed(0),
                      directionName,
                    ),
                    child: ExcludeSemantics(
                      child: _QiblaRugScene(
                        // بلا بوصلة: السجادة على زاوية القبلة من
                        // الشمال (الأعلى = الشمال) مرجعًا ثابتًا،
                        // والشعاع خافت حتى تردّ قراءة حقيقية.
                        angleRad: angleDiff,
                        headingDeg: hasCompass ? heading : 0.0,
                        strength: hasCompass
                            ? _QiblaRugScene.strengthFor(normalizedDiff)
                            : 0.0,
                        aligned: isAligned,
                        kaabaLabel: l10n.qiblaKaabaMark,
                        northLabel: l10n.qiblaDialN,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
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
                                color: ThalabPalette.accentReadable(context),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.qiblaNoCompassTitle,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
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
        leading: Icon(icon, color: ThalabPalette.accentReadable(context)),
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
            Icon(icon, color: ThalabPalette.accentReadable(context), size: 22),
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

/// مشهد السجادة الحية: كعبة ثابتة أعلى المشهد، سجادة صلاة
/// زمردية بمحراب وكعبة وشراشيب تلف مع البوصلة (زاويتها هي
/// الفرق بين القبلة واتجاه الهاتف، فتستقيم لأعلى عند
/// المحاذاة)، وشعاع نور من محرابها إلى الكعبة يقوى ويتضح
/// كلما صحّ الاتجاه، وعلامة شمال تدور حولها مرجعًا هادئًا.
/// حركة طفو ونبض نور بطيئة، وتتوقف تمامًا عند تقليل الحركة
/// (MediaQuery.disableAnimations) فيبقى المشهد ثابتًا بمعناه.
class _QiblaRugScene extends StatefulWidget {
  /// زاوية السجادة من الأعلى بالراديان (موجبة = يمين).
  final double angleRad;

  /// اتجاه الهاتف من الشمال بالدرجات؛ علامة الشمال عند عكسه.
  final double headingDeg;

  /// قوة الشعاع 0..1 من قرب الاتجاه؛ 1 عند الاستقامة.
  final double strength;
  final bool aligned;
  final String kaabaLabel;
  final String northLabel;

  const _QiblaRugScene({
    required this.angleRad,
    required this.headingDeg,
    required this.strength,
    required this.aligned,
    required this.kaabaLabel,
    required this.northLabel,
  });

  /// قوة النور من باقي الدرجات: صفر عند 90° فأكثر، وتتصاعد
  /// بمنحنى هادئ حتى تكتمل داخل حدّ المحاذاة نفسه، فلا يكتمل
  /// النور قبل أن تتحقق حالة الوصول فعلًا.
  static double strengthFor(double diffDeg) {
    final abs = diffDeg.abs();
    if (abs <= QiblaMath.alignedToleranceDeg) return 1;
    final t = (1 - (abs / 90)).clamp(0.0, 1.0);
    return math.pow(t, 1.6).toDouble();
  }

  @override
  State<_QiblaRugScene> createState() => _QiblaRugSceneState();
}

class _QiblaRugSceneState extends State<_QiblaRugScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduced = ThalabMotion.reduced(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF16211F), Color(0xFF101A24)]
              : const [Color(0xFFFFF8E9), Color(0xFFF6EAD2)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: widget.aligned
              ? const Color(0xFFC5A059).withValues(alpha: 0.75)
              : (isDark ? ThalabTheme.darkBorder : const Color(0xFFECD9B8)),
          width: widget.aligned ? 1.6 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color:
                (widget.aligned
                        ? const Color(0xFFC5A059)
                        : const Color(0xFF784B14))
                    .withValues(alpha: widget.aligned ? 0.30 : 0.12),
            blurRadius: widget.aligned ? 30 : 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: _QiblaScreenState._sceneWidth,
          height: _QiblaScreenState._sceneHeight,
          child: Stack(
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  size: const Size(
                    _QiblaScreenState._sceneWidth,
                    _QiblaScreenState._sceneHeight,
                  ),
                  painter: _QiblaRugPainter(
                    angleRad: widget.angleRad,
                    headingDeg: widget.headingDeg,
                    strength: widget.strength,
                    aligned: widget.aligned,
                    isDark: isDark,
                    // عند تقليل الحركة: طور ثابت في المنتصف،
                    // لا طفو ولا نبض، والنور بقوته الحقيقية فقط.
                    phase: reduced ? 0.5 : _controller.value,
                    motion: !reduced,
                    northLabel: widget.northLabel,
                    northColor: isDark
                        ? ThalabTheme.darkTextPrimary
                        : ThalabTheme.darkSlate,
                  ),
                ),
              ),
              // اسم الكعبة تحتها مباشرة، نص حقيقي لا رسم.
              Positioned(
                top: 62,
                left: 0,
                right: 0,
                child: Text(
                  widget.kaabaLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? ThalabTheme.darkTextPrimary
                        : ThalabTheme.darkSlate,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// رسم المشهد كله: هالة الكعبة، الشعاع، السجادة بشراشيبها،
/// وعلامة الشمال. إحداثيات ثابتة على مقاس المشهد 320×392:
/// الكعبة عند (160,38)، ومركز السجادة عند (160,240).
class _QiblaRugPainter extends CustomPainter {
  final double angleRad;
  final double headingDeg;
  final double strength;
  final bool aligned;
  final bool isDark;

  /// طور الحركة 0..1؛ الطفو والنبض مشتقان منه بموجة جيبية.
  final double phase;
  final bool motion;
  final String northLabel;
  final Color northColor;

  const _QiblaRugPainter({
    required this.angleRad,
    required this.headingDeg,
    required this.strength,
    required this.aligned,
    required this.isDark,
    required this.phase,
    required this.motion,
    required this.northLabel,
    required this.northColor,
  });

  static const _gold = Color(0xFFC5A059);
  static const _goldLight = Color(0xFFD9B36A);
  static const _emeraldDeep = Color(0xFF123F3C);
  static const _emerald = Color(0xFF1F5E5B);
  static const _cream = Color(0xFFFDF6E3);
  static const _kaabaBlack = Color(0xFF1C1C1E);

  static const _kaabaCenter = Offset(160, 38);
  static const _rugCenter = Offset(160, 240);

  @override
  void paint(Canvas canvas, Size size) {
    final wave = math.sin(phase * 2 * math.pi);
    // نبض النور 0..1؛ ثابت في المنتصف عند تقليل الحركة.
    final glow = motion ? 0.5 + 0.5 * wave : 0.5;
    // طفو السجادة ±4px بهدوء؛ صفر عند تقليل الحركة.
    final floatY = motion ? wave * -4 : 0.0;

    _paintKaabaHalo(canvas, glow);
    _paintBeam(canvas, glow, floatY);
    _paintNorthMark(canvas);
    _paintRug(canvas, floatY, glow);
    _paintKaaba(canvas, _kaabaCenter, 44);
  }

  /// هالة ذهبية حول كعبة الأعلى تقوى مع صحة الاتجاه وتنبض.
  void _paintKaabaHalo(Canvas canvas, double glow) {
    final alpha = (0.05 + 0.30 * strength) * (0.75 + 0.25 * glow);
    final radius = 46 + 10 * strength + (motion ? 3 * glow : 0);
    canvas.drawCircle(
      _kaabaCenter,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _goldLight.withValues(alpha: alpha),
            _goldLight.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: _kaabaCenter, radius: radius)),
    );
  }

  /// شعاع النور: مخروط متدرج من محراب السجادة (نقطة تدور معها)
  /// إلى كعبة الأعلى، عرضه وسطوعه من قوة الاتجاه، وخط نور
  /// مركزي يكتمل عند الاستقامة. عند البعد الكبير يكاد يختفي
  /// فلا يدّعي قربًا غير موجود.
  void _paintBeam(Canvas canvas, double glow, double floatY) {
    if (strength <= 0.01) return;
    // محراب السجادة محليًا عند (0,-72) من مركزها.
    final origin = Offset(
      _rugCenter.dx + 72 * math.sin(angleRad),
      _rugCenter.dy + floatY - 72 * math.cos(angleRad),
    );
    // يقف الشعاع تحت اسم الكعبة فلا يمرّ خلف النص، والهالة
    // حول الكعبة تكمل وصله بصريًا بها.
    const target = Offset(160, 88);
    final dir = target - origin;
    final length = dir.distance;
    if (length < 1) return;
    final unit = dir / length;
    final perp = Offset(-unit.dy, unit.dx);
    final halfAtRug = 10 + 22 * strength;
    final halfAtKaaba = 4 + 12 * strength;
    final beam = Path()
      ..moveTo(origin.dx + perp.dx * halfAtRug, origin.dy + perp.dy * halfAtRug)
      ..lineTo(
        target.dx + perp.dx * halfAtKaaba,
        target.dy + perp.dy * halfAtKaaba,
      )
      ..lineTo(
        target.dx - perp.dx * halfAtKaaba,
        target.dy - perp.dy * halfAtKaaba,
      )
      ..lineTo(origin.dx - perp.dx * halfAtRug, origin.dy - perp.dy * halfAtRug)
      ..close();
    final alpha = (0.04 + 0.30 * strength) * (0.8 + 0.2 * glow);
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            _goldLight.withValues(alpha: alpha * 0.55),
            _goldLight.withValues(alpha: alpha),
          ],
        ).createShader(Rect.fromPoints(origin, target)),
    );
    canvas.drawLine(
      origin,
      target,
      Paint()
        ..color = _goldLight.withValues(
          alpha: (0.10 + 0.60 * strength) * (0.85 + 0.15 * glow),
        )
        ..strokeWidth = 1.6 + 2.6 * strength
        ..strokeCap = StrokeCap.round,
    );
  }

  /// علامة الشمال: نقطة وحرف يدوران حول السجادة عكس اتجاه
  /// الهاتف، مرجع هادئ بلا قرص كامل يزاحم المشهد.
  void _paintNorthMark(Canvas canvas) {
    final rad = -headingDeg * math.pi / 180;
    final pos = Offset(
      _rugCenter.dx + 140 * math.sin(rad),
      _rugCenter.dy - 140 * math.cos(rad),
    );
    canvas.drawCircle(
      pos,
      11,
      Paint()
        ..color = (isDark ? const Color(0xFF22303A) : _cream).withValues(
          alpha: 0.92,
        ),
    );
    canvas.drawCircle(
      pos,
      11,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _gold.withValues(alpha: 0.65),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: northLabel,
        style: TextStyle(
          color: northColor.withValues(alpha: 0.85),
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  /// السجادة نفسها: جسم زمردي بإطار ذهبي، محراب كريمي فيه
  /// كعبة صغيرة، معينات زخرفية، وشراشيب ذهبية أسفلها — كلها
  /// تلف كوحدة واحدة بزاوية البوصلة حول مركزها.
  void _paintRug(Canvas canvas, double floatY, double glow) {
    canvas.save();
    canvas.translate(_rugCenter.dx, _rugCenter.dy + floatY);
    // ظل أرضي هادئ تحت السجادة لا يلف معها.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, 128 - floatY), width: 150, height: 22),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.35 : 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.rotate(angleRad);

    // توهج وصول حول السجادة عند الاستقامة فقط.
    if (aligned) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-70, -120, 140, 240),
          const Radius.circular(22),
        ),
        Paint()
          ..color = _goldLight.withValues(alpha: 0.16 + 0.10 * glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }

    // الجسم الخارجي والداخلي بإطار ذهبي.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-64, -114, 128, 228),
        const Radius.circular(18),
      ),
      Paint()..color = _emeraldDeep,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-54, -104, 108, 208),
        const Radius.circular(13),
      ),
      Paint()
        ..color = _emerald
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-54, -104, 108, 208),
        const Radius.circular(13),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = _gold,
    );

    // المحراب: قوس كريمي أعلى السجادة، يضيء أكثر مع الاتجاه.
    final mihrab = Path()
      ..moveTo(-38, -6)
      ..lineTo(-38, -52)
      ..arcToPoint(const Offset(38, -52), radius: const Radius.circular(38))
      ..lineTo(38, -6)
      ..close();
    canvas.drawPath(
      mihrab,
      Paint()
        ..color = Color.lerp(
          _cream,
          const Color(0xFFFFE9B8),
          0.25 + 0.75 * strength,
        )!,
    );
    canvas.drawPath(
      mihrab,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _gold.withValues(alpha: 0.8),
    );
    _paintKaaba(canvas, const Offset(0, -52), 34);

    // معينات زخرفية ذهبية تحت المحراب.
    for (var k = 0; k < 3; k++) {
      final cy = 22.0 + k * 32;
      final diamond = Path()
        ..moveTo(0, cy - 11)
        ..lineTo(11, cy)
        ..lineTo(0, cy + 11)
        ..lineTo(-11, cy)
        ..close();
      canvas.drawPath(
        diamond,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _gold.withValues(alpha: 0.9),
      );
    }

    // الشراشيب الذهبية أسفل السجادة.
    final fringePaint = Paint()
      ..color = _goldLight
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i <= 16; i++) {
      final x = -56.0 + i * (112 / 16);
      canvas.drawLine(Offset(x, 114), Offset(x, 128), fringePaint);
    }

    canvas.restore();
  }

  /// كعبة مرسومة: جسم أسود بحزام ذهبي، كما في المحاكاة.
  void _paintKaaba(Canvas canvas, Offset center, double size) {
    final rect = Rect.fromCenter(center: center, width: size, height: size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(size * 0.16)),
      Paint()..color = _kaabaBlack,
    );
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(size * 0.16)),
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.top + size * 0.30, size, size * 0.15),
      Paint()..color = _gold,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _QiblaRugPainter oldDelegate) =>
      oldDelegate.angleRad != angleRad ||
      oldDelegate.headingDeg != headingDeg ||
      oldDelegate.strength != strength ||
      oldDelegate.aligned != aligned ||
      oldDelegate.isDark != isDark ||
      oldDelegate.phase != phase ||
      oldDelegate.motion != motion ||
      oldDelegate.northLabel != northLabel ||
      oldDelegate.northColor != northColor;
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
        painter: _FigureEightPainter(
          progress: _controller.value,
          color: ThalabPalette.accentReadable(context),
        ),
      ),
    );
  }
}

class _FigureEightPainter extends CustomPainter {
  final double progress;
  final Color color;
  _FigureEightPainter({required this.progress, required this.color});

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
    canvas.drawCircle(_point(size, progress), 6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _FigureEightPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
