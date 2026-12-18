import 'dart:math' as math;
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'design/thalab_design.dart';

/// خلفية الثعلب الهادئة: تدرّج لوني ناعم + إضاءة خفيفة + نقش هندسي إسلامي شفاف جدًا.
/// تتبدّل تلقائيًا بين الوضعين الفاتح والليلي، وتوضع خلف كل الشاشات من MaterialApp.builder.
class ThalabBackground extends StatelessWidget {
  final Widget child;
  const ThalabBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _CalmBackdropPainter(
              dark: dark,
              accent: theme.colorScheme.primary,
              background: ThalabPalette.background(context),
            ),
            size: Size.infinite,
          ),
        ),
        child,
      ],
    );
  }
}

class _CalmBackdropPainter extends CustomPainter {
  final bool dark;
  final Color accent;
  final Color background;
  const _CalmBackdropPainter({
    required this.dark,
    required this.accent,
    required this.background,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    // 1) التدرّج الأساسي من سطح الثيم المفعّل إلى صبغة أعمق
    // من لونه، فيتلون المشهد كله بلون الثيم لا إضاءة صغيرة فقط.
    final top = background;
    final bottom = Color.alphaBlend(
      accent.withValues(alpha: dark ? 0.16 : 0.14),
      background,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );

    // 2) إضاءتان ناعمتان (لون التطبيق + درجة هادئة مكمّلة)
    void glow(Offset c, double r, Color color, double alpha) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0)
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    final w = size.width, h = size.height;
    glow(Offset(w * 0.85, h * 0.08), w * 0.9, accent, dark ? 0.12 : 0.13);
    glow(
      Offset(w * 0.1, h * 0.92),
      w * 0.95,
      dark ? const Color(0xFFD59A2A) : const Color(0xFF78836A),
      dark ? 0.12 : 0.08,
    );

    // 3) نقش النجمة الثمانية (خاتم سليماني) شفاف جدًا
    const cell = 76.0;
    final s = cell * 0.30;
    final path = Path();
    for (var y = cell / 2; y < h + cell; y += cell) {
      for (var x = cell / 2; x < w + cell; x += cell) {
        for (var k = 0; k < 2; k++) {
          final a0 = k * math.pi / 4 + math.pi / 4;
          for (var i = 0; i < 4; i++) {
            final a = a0 + i * math.pi / 2;
            final px = x + s * math.sqrt2 * math.cos(a);
            final py = y + s * math.sqrt2 * math.sin(a);
            if (i == 0) {
              path.moveTo(px, py);
            } else {
              path.lineTo(px, py);
            }
          }
          path.close();
        }
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = (dark ? Colors.white : accent)
            .withValues(alpha: dark ? 0.035 : 0.05),
    );
  }

  @override
  bool shouldRepaint(covariant _CalmBackdropPainter old) =>
      old.dark != dark || old.accent != accent || old.background != background;
}
