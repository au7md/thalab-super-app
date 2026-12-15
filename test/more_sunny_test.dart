// هوية المزيد المشمسة: تباين الأزواج النصية ≥4.5:1،
// والدخول المتتابع يتوقف كاملًا مع تقليل حركة النظام.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/more/more_sunny.dart';

double _ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('أزواج النص المشمسة تجتاز 4.5:1', () {
    final pairs = <(Color, Color)>[
      (MoreSunny.ink, MoreSunny.orange),
      (MoreSunny.ink, MoreSunny.peach),
      (MoreSunny.ivory, MoreSunny.ember),
      (MoreSunny.ivory, MoreSunny.night),
      (MoreSunny.ink, MoreSunny.ivory),
      (MoreSunny.goldDeep, MoreSunny.ivory),
      (MoreSunny.sageDeep, MoreSunny.ivory),
      (MoreSunny.ember, MoreSunny.ivory),
      (MoreSunny.mutedLight, MoreSunny.ivory),
      (MoreSunny.mutedDark, MoreSunny.night),
      (MoreSunny.peach, MoreSunny.night),
    ];
    for (final (fg, bg) in pairs) {
      expect(_ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: '$fg فوق $bg');
    }
  });

  testWidgets('الدخول بلا حركة عند تقليل حركة النظام', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MoreSunnyEntrance(child: Text('المزيد')),
        ),
      ),
    );
    expect(find.text('المزيد'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  testWidgets('الدخول المتتابع يعمل بلا تقليل حركة', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MoreSunnyEntrance(index: 2, child: Text('المزيد')),
      ),
    );
    expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('المزيد'), findsOneWidget);
  });
}
