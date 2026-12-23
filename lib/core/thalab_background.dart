// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// خلفية التطبيق المعتمدة: فاتح «تدرّج سماوي» أبيض مصفرّ
/// بلمسة لون الثيم خفيفة جدًا أعلى الشاشة تذوب قبل البطاقات
/// (كما هو)، وداكن هادئ ناعم #171412–#12100E بلمسة مشمشية
/// 6% فقط بلا توهّج ولا نقط ولا نجوم. البطاقات ثابتة واضحة
/// فوقها في الحالين فلا تنافسها الخلفية أبدًا. توضع خلف كل
/// الشاشات من MaterialApp.builder، والسقالات شفافة فتظهر في
/// كل الأقسام.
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

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    if (!dark) {
      // الأساس المصفرّ المعتمد لبرتقالي الثعلب: دفء خفيف أعلى
      // الشاشة يستقر على الأبيض المصفرّ قبل منطقة البطاقات.
      // لون آخر مختار يصبغ الأساس نفسه بلمسته حتى لا تبقى
      // الخلفية صفراء برتقالية فوق اختيار أخضر/أزرق.
      final fox = accent == const Color(0xFFF36B21);
      Color stop(Color base, double a) =>
          fox ? base : Color.alphaBlend(secondary.withValues(alpha: a), base);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              stop(const Color(0xFFFFF6E3), 0.16),
              stop(const Color(0xFFFDF1DA), 0.12),
              stop(const Color(0xFFFBF4E6), 0.08),
              stop(const Color(0xFFFAF3E7), 0.06),
            ],
            stops: const [0, 0.30, 0.62, 1],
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
              secondary.withValues(alpha: fox ? 0.20 : 0.30),
              secondary.withValues(alpha: 0),
            ],
            stops: const [0, 0.70],
          ).createShader(glowRect),
      );
      return;
    }

    // الداكن الهادئ المعتمد: أسطح ناعمة #171412 ← #12100E
    // ← #151210 ولمسة مشمشية (ثانوي الثيم الهادئ) 6% فقط في
    // الركن العلوي تذوب بهدوء — بلا توهّج برتقالي ولا زخرفة.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF171412), Color(0xFF12100E), Color(0xFF151210)],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );
    final glowRect = Rect.fromCenter(
      center: Offset(size.width * 0.92, -size.height * 0.04),
      width: size.width * 1.1,
      height: size.height * 0.72,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            secondary.withValues(
              alpha: accent == const Color(0xFF96653A) ? 0.06 : 0.13,
            ),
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
