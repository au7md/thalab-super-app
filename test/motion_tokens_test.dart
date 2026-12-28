// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/motion.dart';
import 'package:thalab_app/core/ui_kit.dart';

void main() {
  test('توكنات الحركة مرتبة: ضغط < ظهور <= صفحة', () {
    expect(ThalabMotion.press, lessThan(ThalabMotion.entrance));
    expect(ThalabMotion.entrance, lessThanOrEqualTo(ThalabMotion.page));
    expect(ThalabMotion.stagger * 3, const Duration(milliseconds: 180));
    expect(ThalabMotion.entrance, const Duration(milliseconds: 280));
    expect(ThalabMotion.staggerCap, const Duration(milliseconds: 180));
  });

  testWidgets('تقليل الحركة: FadeSlideIn يظهر فورًا بلا انتظار', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: FadeSlideIn(
            delay: Duration(seconds: 5),
            child: Text('مرحبًا'),
          ),
        ),
      ),
    );
    final opacity = tester.widget<AnimatedOpacity>(
      find.byType(AnimatedOpacity),
    );
    expect(opacity.opacity, 1);
    expect(opacity.duration, Duration.zero);
  });

  testWidgets('بدون تقليل: يبدأ مخفيًا ثم يظهر', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: FadeSlideIn(child: Text('مرحبًا'))),
    );
    var opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(opacity.opacity, 0);
    await tester.pump(const Duration(milliseconds: 600));
    opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(opacity.opacity, 1);
  });
}
