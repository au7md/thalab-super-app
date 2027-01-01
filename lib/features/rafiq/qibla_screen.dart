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

  /// الكعبة جالسة على حلقة الشرط نفسها: مركزها على بُعد 118
  /// (شرط الحلقة بين 112 و124 من المركز في بوصلة 288)،
  /// ورأس السهم الطويل يصل إلى حافتها الداخلية عند 101 دون
  /// أن يغطيها عند الوصول.
  static const double _needleTipRadius = 101;
  static const double _kaabaRadius = 118;
  static const double _compassSize = 288;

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
                            // سهم القبلة البرتقالي: يصل إلى حافة علامة
                            // الكعبة، وتُرسم العلامة فوق رأسه.
                            CustomPaint(
                              size: const Size(_compassSize, _compassSize),
                              painter: _QiblaNeedlePainter(
                                angleRad: angleDiff,
                                tipRadius: _needleTipRadius,
                                color: isAligned
                                    ? const Color(0xFF2E7D4F)
                                    : ThalabPalette.accentReadable(context),
                              ),
                            ),
                            // علامة الكعبة مرسومة فوق السهم عند جهة
                            // القبلة، فتظل واضحة حتى مع امتداد الإبرة.
                            Positioned(
                              left:
                                  (_compassSize + 12) / 2 +
                                  _kaabaRadius * math.sin(angleDiff) -
                                  22,
                              top:
                                  (_compassSize + 26) / 2 -
                                  _kaabaRadius * math.cos(angleDiff) -
                                  15,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 30,
                                    height: 30,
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
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: _textColor,
                                    ),
                                  ),
                                ],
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
                                  color: ThalabPalette.accentReadable(context),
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
                                color: ThalabPalette.accentReadable(context),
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

/// سهم القبلة الطويل: رأس مثلث يقف على بُعد [tipRadius] من
/// المركز عند حافة علامة الكعبة على حلقة الشرط، وساقه
/// ممتدة للمركز، فلا يغطي العلامة عند الوصول.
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
