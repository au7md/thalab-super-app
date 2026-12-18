// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// خلفية «تدرّج سماوي» المعتمدة (خلفية 2 المطوّرة): فاتح أبيض
/// مصفرّ معتمد بلمسة لون الثيم خفيفة جدًا أعلى الشاشة تذوب قبل
/// البطاقات، وداكن غامق ملوّن بلون الثيم بخفوت بلا نقط ولا
/// نجوم ولا نقش. البطاقات ثابتة واضحة فوقها في الحالين فلا
/// تنافسها الخلفية أبدًا. توضع خلف كل الشاشات من
/// MaterialApp.builder، والسقالات شفافة فتظهر في كل الأقسام.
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
            painter: _SkyBackdropPainter(
              dark: dark,
              accent: theme.colorScheme.primary,
              secondary: theme.colorScheme.secondary,
            ),
            size: Size.infinite,
          ),
        ),
        child,
      ],
    );
  }
}

class _SkyBackdropPainter extends CustomPainter {
  final bool dark;
  final Color accent;
  final Color secondary;
  const _SkyBackdropPainter({
    required this.dark,
    required this.accent,
    required this.secondary,
  });

  Color _blend(Color c, double a, Color base) =>
      Color.alphaBlend(c.withValues(alpha: a), base);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    if (!dark) {
      // الأساس المصفرّ المعتمد: دفء خفيف أعلى الشاشة يستقر
      // على الأبيض المصفرّ قبل منطقة البطاقات.
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFF6E3),
              Color(0xFFFDF1DA),
              Color(0xFFFBF4E6),
              Color(0xFFFAF3E7),
            ],
            stops: [0, 0.30, 0.62, 1],
          ).createShader(rect),
      );
      // لمسة الثيم السماوية: بيضاوية واسعة فوق الحافة العليا
      // تذوب تمامًا قبل البطاقات (ellipse 120%×34% عند -6%).
      final glowRect = Rect.fromCenter(
        center: Offset(size.width / 2, -size.height * 0.06),
        width: size.width * 1.2,
        height: size.height * 0.68,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              secondary.withValues(alpha: 0.20),
              secondary.withValues(alpha: 0),
            ],
            stops: const [0, 0.70],
          ).createShader(glowRect),
      );
      return;
    }

    // الداكن: غامق ملوّن بلون الثيم بخفوت، أفتح قليلًا أعلى
    // الشاشة ويستقر غامقًا أسفلها، بلا أي زخرفة.
    const base = Color(0xFF100E12);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _blend(accent, 0.20, base),
            _blend(accent, 0.15, base),
            _blend(accent, 0.11, base),
          ],
          stops: const [0, 0.42, 1],
        ).createShader(rect),
    );
    final glowRect = Rect.fromCenter(
      center: Offset(size.width / 2, -size.height * 0.08),
      width: size.width * 1.2,
      height: size.height * 0.72,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            secondary.withValues(alpha: 0.16),
            secondary.withValues(alpha: 0),
          ],
          stops: const [0, 0.72],
        ).createShader(glowRect),
    );
  }

  @override
  bool shouldRepaint(covariant _SkyBackdropPainter old) =>
      old.dark != dark || old.accent != accent || old.secondary != secondary;
}
