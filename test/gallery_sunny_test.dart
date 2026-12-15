// هوية المعرض المشمسة: تباين الأزواج النصية ≥4.5:1، والدخول
// المتتابع يتوقف كاملًا مع تقليل حركة النظام.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_sunny.dart';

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
      (GallerySunny.ink, GallerySunny.orange),
      (GallerySunny.ink, GallerySunny.peach),
      (GallerySunny.ivory, GallerySunny.ember),
      (GallerySunny.ivory, GallerySunny.night),
      (GallerySunny.ink, GallerySunny.ivory),
      (GallerySunny.goldDeep, GallerySunny.ivory),
      (GallerySunny.sageDeep, GallerySunny.ivory),
      (GallerySunny.mutedLight, GallerySunny.ivory),
      (GallerySunny.mutedDark, GallerySunny.night),
      (GallerySunny.peach, GallerySunny.night),
      (Colors.white, GallerySunny.sageDeep),
      (Colors.white, GallerySunny.ember),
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
          child: GallerySunnyEntrance(child: Text('معرض')),
        ),
      ),
    );
    expect(find.text('معرض'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  testWidgets('الدخول المتتابع يعمل بلا تقليل حركة', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: GallerySunnyEntrance(index: 2, child: Text('معرض')),
      ),
    );
    expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('معرض'), findsOneWidget);
  });
}
