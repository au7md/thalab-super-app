part of 'rafiq_tab.dart';

/// حبات سبحة منقطة حول العدد كما في بطاقة v15.
class _BeadsPainter extends CustomPainter {
  final bool isDark;
  const _BeadsPainter(this.isDark);
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      size.shortestSide / 2 - 3,
      Paint()..color = isDark ? ThalabPalette.nightSoft : Colors.white,
    );
    final bead = Paint()..color = const Color(0xFF7A5FD0);
    for (var i = 0; i < 18; i++) {
      final a = i * 3.141592653589793 / 9;
      // تقريب جيب/جيب تمام كافٍ لنقاط صغيرة.
      final x = center.dx + 18 * _trig(a, true);
      final y = center.dy + 18 * _trig(a, false);
      canvas.drawCircle(Offset(x, y), 2.6, bead);
    }
  }

  double _trig(double a, bool cos) {
    var x = a % (2 * 3.141592653589793);
    if (x > 3.141592653589793) x -= 2 * 3.141592653589793;
    if (!cos) x = 3.141592653589793 / 2 - x;
    var term = 1.0;
    var sum = 1.0;
    for (var i = 1; i <= 8; i++) {
      term *= -x * x / ((2 * i - 1) * (2 * i));
      sum += term;
    }
    return sum;
  }

  @override
  bool shouldRepaint(_BeadsPainter old) => old.isDark != isDark;
}

class _RibbonClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height * 0.78)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_RibbonClipper oldClipper) => false;
}

/// بوصلة قبلة مرسومة: حلقة بدرجات وجهات وإبرة برتقالية على
/// اتجاه القبلة الحقيقي ومربع كعبة صغير عند طرفها.
class _QiblaCompassPainter extends CustomPainter {
  final double bearing;
  const _QiblaCompassPainter(this.bearing);
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 3;
    final tick = Paint()
      ..color = const Color(0xFF2E7D74).withValues(alpha: 0.45)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final a = i * 3.141592653589793 / 6;
      final inner = i % 3 == 0 ? radius - 5 : radius - 3;
      canvas.drawLine(
        center + Offset(inner * _cos(a), inner * _sin(a)),
        center + Offset(radius * _cos(a), radius * _sin(a)),
        tick,
      );
    }
    // شمال: نقطة حمراء صغيرة أعلى الحلقة.
    canvas.drawCircle(
      center + const Offset(0, -1) * (radius - 1),
      2.2,
      Paint()..color = const Color(0xFFC0392B),
    );
    final rad = (bearing - 90) * 3.141592653589793 / 180;
    final dir = Offset(_cos(rad), _sin(rad));
    final needle = Path()
      ..moveTo(
        center.dx + dir.dx * (radius - 6),
        center.dy + dir.dy * (radius - 6),
      )
      ..lineTo(center.dx - dir.dy * 4, center.dy + dir.dx * 4)
      ..lineTo(center.dx - dir.dx * 7, center.dy - dir.dy * 7)
      ..lineTo(center.dx + dir.dy * 4, center.dy - dir.dx * 4)
      ..close();
    canvas.drawPath(needle, Paint()..color = const Color(0xFFF36B21));
    canvas.drawCircle(center, 3, Paint()..color = const Color(0xFF211A14));
    canvas.drawCircle(center, 1.4, Paint()..color = Colors.white);
    // الكعبة: مربع داكن بشريط ذهبي عند طرف الإبرة.
    final kaaba = center + dir * (radius - 7);
    canvas.save();
    canvas.translate(kaaba.dx, kaaba.dy);
    canvas.rotate(rad + 3.141592653589793 / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4, -3.5, 8, 7),
        const Radius.circular(1),
      ),
      Paint()..color = const Color(0xFF211A14),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-4, -2.2, 8, 1.6),
      Paint()..color = const Color(0xFFC9A24B),
    );
    canvas.restore();
  }

  double _cos(double a) => _trig(a, true);
  double _sin(double a) => _trig(a, false);
  double _trig(double a, bool cos) {
    // تجنب استيراد dart:math في ملف part: متسلسلة تايلور بعد
    // اختزال الزاوية تكفي لدقة رسم أيقونة صغيرة.
    var x = a % (2 * 3.141592653589793);
    if (x > 3.141592653589793) x -= 2 * 3.141592653589793;
    if (!cos) x = 3.141592653589793 / 2 - x;
    var term = 1.0;
    var sum = 1.0;
    for (var i = 1; i <= 8; i++) {
      term *= -x * x / ((2 * i - 1) * (2 * i));
      sum += term;
    }
    return sum;
  }

  @override
  bool shouldRepaint(_QiblaCompassPainter old) => old.bearing != bearing;
}
