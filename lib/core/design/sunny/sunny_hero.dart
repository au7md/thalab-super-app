// هيرو «نهاري مشمس»: خلفية كاملة بعرض الشاشة، سماء وأرض وتوهّج ونقشة
// هندسية خفيفة، وفوقها سلوت للهيدر (اسم/مدينة/جرس) وسلوت للمحتوى
// (عداد الصلاة القادمة). الشيت بتاع [SunnySheet] بيطلع فوقه.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'sunny_tokens.dart';

/// خلفية الهيرو. مش بتحمل أي منطق، بس بتلوّن وترتّب اللي بيتحط جوّاها.
class SunnyHero extends StatelessWidget {
  const SunnyHero({
    super.key,
    this.height = 220,
    this.header,
    this.child,
    this.illustration,
    this.showPattern = true,
    this.fadeToSheet = true,
  });

  /// ارتفاع الهيرو الكلي.
  final double height;

  /// شريط علوي فوق الهيرو (اسم المستخدم، المدينة، زر الإشعارات).
  final Widget? header;

  /// المحتوى الرئيسي فوق الهيرو (عداد، عنوان).
  final Widget? child;

  /// رسم المسجد/الشمس/الشجر. بيتحط فوق التدرّج وتحت المحتوى.
  final Widget? illustration;

  /// نقشة هندسية خفيفة فوق الخلفية.
  final bool showPattern;

  /// تفتيح آخر الهيرو لحد لون الشيت عشان الانتقال مايبقاش خط.
  final bool fadeToSheet;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    return SizedBox(
      height: height,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(decoration: BoxDecoration(gradient: p.skyGradient)),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: height * 0.42,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: p.groundGradient),
              ),
            ),
            if (showPattern)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SunnyPatternPainter(
                      color: p.isNight ? p.gold : p.oliveDeep,
                      opacity: p.patternOpacity,
                    ),
                  ),
                ),
              ),
            if (illustration != null) Positioned.fill(child: illustration!),
            if (fadeToSheet)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: height * 0.34,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: p.fadeGradient),
                  ),
                ),
              ),
            if (header != null)
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SunnySpace.page,
                    vertical: SunnySpace.lg,
                  ),
                  child: header!,
                ),
              ),
            if (child != null)
              Positioned(
                left: SunnySpace.page,
                right: SunnySpace.page,
                bottom: SunnySpace.hero,
                child: child!,
              ),
          ],
        ),
      ),
    );
  }
}

/// نقشة هندسية متكرّرة: شبكة معيّنات صغيرة بشفافية منخفضة جدًا،
/// عشان تدّي إحساس ورق مصحف من غير ما تنافس المحتوى.
class _SunnyPatternPainter extends CustomPainter {
  const _SunnyPatternPainter({required this.color, required this.opacity});

  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0 || size.isEmpty) return;
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    const step = 34.0;
    const half = step / 2;
    for (double y = -half; y < size.height + step; y += half) {
      for (double x = -half; x < size.width + step; x += step) {
        final path = Path()
          ..moveTo(x, y - half)
          ..lineTo(x + half, y)
          ..lineTo(x, y + half)
          ..lineTo(x - half, y)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SunnyPatternPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.opacity != opacity;
}
