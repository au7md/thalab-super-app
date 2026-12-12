import 'dart:math' as math;
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/haptics.dart';
import 'package:adhan/adhan.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/fox_mascot.dart';
import '../../core/design/tokens.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  Coordinates _coords = Coordinates(30.0444, 31.2357);
  String _locationLabel = 'القاهرة، مصر';
  bool _isUpdating = false;
  bool _wasAligned = false;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  static const double _kaabaLat = 21.422487;
  static const double _kaabaLng = 39.826206;

  static const List<({String name, double lat, double lng})> _quickCities = [
    (name: 'القاهرة، مصر', lat: 30.0444, lng: 31.2357),
    (name: 'الإسكندرية، مصر', lat: 31.2001, lng: 29.9187),
    (name: 'الجيزة، مصر', lat: 30.0131, lng: 31.2089),
    (name: 'المنصورة، مصر', lat: 31.0409, lng: 31.3785),
    (name: 'طنطا، مصر', lat: 30.7865, lng: 31.0004),
    (name: 'الزقازيق، مصر', lat: 30.5877, lng: 31.5020),
    (name: 'أسيوط، مصر', lat: 27.1783, lng: 31.1859),
    (name: 'أسوان، مصر', lat: 24.0889, lng: 32.8998),
    (name: 'مكة المكرمة، السعودية', lat: 21.4225, lng: 39.8262),
    (name: 'المدينة المنورة، السعودية', lat: 24.4672, lng: 39.6111),
    (name: 'الرياض، السعودية', lat: 24.7136, lng: 46.6753),
    (name: 'دبي، الإمارات', lat: 25.2048, lng: 55.2708),
  ];

  @override
  void initState() {
    super.initState();
    _loadCoordinates();
  }

  Future<void> _loadCoordinates() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    final locName = prefs.getString('saved_loc_name');

    if (lat != null && lng != null && mounted) {
      setState(() {
        _coords = Coordinates(lat, lng);
        _locationLabel = locName ?? 'موقعك المحفوظ';
      });
    } else {
      _refreshLocation();
    }
  }

  double _distanceToKaabaKm(double lat1, double lng1) {
    const double r = 6371.0;
    final dLat = (_kaabaLat - lat1) * math.pi / 180.0;
    final dLng = (_kaabaLng - lng1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(_kaabaLat * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  Future<void> _refreshLocation() async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('يرجى تفعيل الموقع (GPS) أو اختيار مدينتك من القائمة'),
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
      await prefs.setString(
        'saved_loc_name',
        'موقعك الحالي (${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)})',
      );
      await prefs.setString('saved_loc_mode', 'GPS مباشر');

      if (mounted) {
        setState(() {
          _coords = Coordinates(pos.latitude, pos.longitude);
          _locationLabel =
              'موقعك الحالي (${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)})';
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
            const Text(
              'اختيار المدينة أوفلاين للقبلة',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 290,
              child: ListView.separated(
                itemCount: _quickCities.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (context, idx) {
                  final c = _quickCities[idx];
                  return ListTile(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    tileColor: _innerBg,
                    leading: Icon(Icons.location_city_rounded,
                        color: DomainHue.qibla.of(context)),
                    title: Text(c.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    onTap: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setDouble('saved_lat', c.lat);
                      await prefs.setDouble('saved_lng', c.lng);
                      await prefs.setString('saved_loc_name', c.name);
                      await prefs.setString('saved_loc_mode', 'أوفلاين');
                      if (mounted) {
                        setState(() {
                          _coords = Coordinates(c.lat, c.lng);
                          _locationLabel = c.name;
                        });
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final qiblaDirection = Qibla(_coords).direction;
    final distanceKm = _distanceToKaabaKm(_coords.latitude, _coords.longitude);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        actions: [
          IconButton(
            tooltip: 'اختيار المدينة أوفلاين',
            icon: Icon(Icons.edit_location_alt_rounded,
                color: DomainHue.qibla.of(context)),
            onPressed: _openCityPickerSheet,
          ),
          IconButton(
            tooltip: 'تحديث الموقع (GPS)',
            icon: _isUpdating
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: DomainHue.qibla.of(context)),
                  )
                : Icon(Icons.my_location_rounded,
                    color: DomainHue.qibla.of(context)),
            onPressed: _refreshLocation,
          ),
        ],
      ),
      body: StreamBuilder<CompassEvent>(
        stream: FlutterCompass.events,
        builder: (context, snapshot) {
          final hasCompass = snapshot.hasData && snapshot.data?.heading != null;
          final heading = snapshot.data?.heading ?? 0.0;
          final accuracy = snapshot.data?.accuracy;
          final lowAccuracy = accuracy != null && accuracy > 25;

          final angleDiff = (qiblaDirection - heading) * (math.pi / 180);
          final normalizedDiff = ((qiblaDirection - heading + 540) % 360) - 180;
          final isAligned = hasCompass && normalizedDiff.abs() < 5.0;

          if (isAligned && !_wasAligned) {
            Haptics.mediumImpact();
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
                              DomainHue.qibla
                                  .of(context)
                                  .withValues(alpha: _isDark ? 0.24 : 0.14),
                              _cardBg,
                            ],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                              color: DomainHue.qibla
                                  .of(context)
                                  .withValues(alpha: 0.28)),
                        ),
                        child: Row(
                          children: [
                            FoxMascot(
                              size: 56,
                              mood: isAligned ? FoxMood.happy : FoxMood.praying,
                              showBadge: false,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'اتجاه القبلة',
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Icon(Icons.location_on_rounded,
                                          size: 14,
                                          color: DomainHue.qibla.of(context)),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          _locationLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: thalabMuted(context)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: DomainHue.qibla.of(context),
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
                  const SizedBox(height: 14),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: isAligned
                          ? ThalabPalette.success(context)
                              .withValues(alpha: 0.15)
                          : DomainHue.qibla.of(context).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isAligned
                            ? ThalabPalette.success(context)
                            : DomainHue.qibla
                                .of(context)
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
                                ? ThalabPalette.success(context)
                                : DomainHue.qibla.of(context),
                            size: 20,
                          ),
                        if (hasCompass) const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            !hasCompass
                                ? 'زاوية القبلة: ${qiblaDirection.toStringAsFixed(1)}° من الشمال'
                                : isAligned
                                    ? 'أنت الآن باتجاه الكعبة المشرفة تماماً ✓'
                                    : normalizedDiff > 0
                                        ? 'أدِر الهاتف لليمين بمقدار ${normalizedDiff.abs().toStringAsFixed(0)}°'
                                        : 'أدِر الهاتف لليسار بمقدار ${normalizedDiff.abs().toStringAsFixed(0)}°',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: isAligned
                                  ? ThalabPalette.success(context)
                                  : DomainHue.qibla.of(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        top: 0,
                        child: Container(
                          width: 4,
                          height: 18,
                          decoration: BoxDecoration(
                            color: isAligned
                                ? ThalabPalette.success(context)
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
                                ? ThalabPalette.success(context)
                                : DomainHue.qibla.of(context),
                            width: isAligned ? 6 : 4.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (isAligned
                                      ? ThalabPalette.success(context)
                                      : DomainHue.qibla.of(context))
                                  .withValues(alpha: 0.16),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: CustomPaint(
                          painter: _CompassDialPainter(
                            headingDeg: hasCompass ? heading : 0.0,
                            activeColor: isAligned
                                ? ThalabPalette.success(context)
                                : DomainHue.qibla.of(context),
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
                                      ? ThalabPalette.success(context)
                                      : const Color(0xFF1E1E1E),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: ThalabPalette.gold(context),
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.mosque_rounded,
                                  color: Color(0xFFD4AF37),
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
                                          ? ThalabPalette.success(context)
                                          : DomainHue.qibla.of(context),
                                      (isAligned
                                              ? ThalabPalette.success(context)
                                              : DomainHue.qibla.of(context))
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
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: _QiblaInfoTile(
                          icon: Icons.explore_rounded,
                          label: 'زاوية القبلة',
                          value: '${qiblaDirection.toStringAsFixed(1)}°',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QiblaInfoTile(
                          icon: Icons.straighten_rounded,
                          label: 'المسافة للكعبة',
                          value: '${distanceKm.toStringAsFixed(0)} كم',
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
                      child: const Row(
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: Colors.amber),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'دقة الحساس المغناطيسي منخفضة؛ حرّك الهاتف في الهواء على شكل رقم 8 لمعايرة البوصلة.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    'ضع الهاتف أفقياً بعيداً عن المعادن وأدِره حتى ينطبق رمز الكعبة مع المؤشر العلوي ويهتز الهاتف',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12.5,
                        color: thalabMuted(context),
                        height: 1.5),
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
          Icon(icon, color: DomainHue.qibla.of(context), size: 22),
          const SizedBox(width: 10),
          Flexible(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      TextStyle(fontSize: 11.5, color: thalabMuted(context))),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ],
          )),
        ],
      ),
    ));
  }
}

class _CompassDialPainter extends CustomPainter {
  final double headingDeg;
  final Color activeColor;
  final Color textColor;

  _CompassDialPainter({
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

    const labels = {0: 'ش', 90: 'ق', 180: 'ج', 270: 'غ'};
    labels.forEach((deg, text) {
      final rad = (deg - 90) * math.pi / 180;
      final rText = radius - 34;
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          // خط صريح: الرسّام مش جوه شجرة الويدجتس، فمن غير family بيقع على
          // خط النظام وبيظهر مربّعات للحروف.
          style: TextStyle(
            fontFamily: 'ReadexPro',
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
      oldDelegate.headingDeg != headingDeg ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.textColor != textColor;
}
