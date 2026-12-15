// هوية الموسيقى والمسجّل المشمسة: تباين الأزواج النصية ≥4.5:1،
// والدخول المتتابع يتوقف كاملًا مع تقليل حركة النظام.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/music_models.dart';
import 'package:thalab_app/features/music/music_sunny.dart';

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
      (MusicSunny.ink, MusicSunny.orange),
      (MusicSunny.ink, MusicSunny.peach),
      (MusicSunny.ivory, MusicSunny.ember),
      (MusicSunny.ivory, MusicSunny.night),
      (MusicSunny.ink, MusicSunny.ivory),
      (MusicSunny.goldDeep, MusicSunny.ivory),
      (MusicSunny.sageDeep, MusicSunny.ivory),
      (MusicSunny.ember, MusicSunny.ivory),
      (MusicSunny.mutedLight, MusicSunny.ivory),
      (MusicSunny.mutedDark, MusicSunny.night),
      (MusicSunny.peach, MusicSunny.night),
    ];
    for (final (fg, bg) in pairs) {
      expect(_ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: '$fg فوق $bg');
    }
  });

  test('أغلفة المقاطع من عائلة الهوية والعاجي فوق طرفيها يجتاز 4.5:1', () {
    final seen = <String>{};
    for (var i = 0; i < 60; i++) {
      final colors = audioCoverColors('مقطع $i');
      seen.add(colors.toString());
      for (final c in colors) {
        expect(_ratio(MusicSunny.ivory, c), greaterThanOrEqualTo(4.5),
            reason: 'عاجي فوق $c');
      }
    }
    expect(seen.length, 6);
  });

  testWidgets('الدخول بلا حركة عند تقليل حركة النظام', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MusicSunnyEntrance(child: Text('موسيقى')),
        ),
      ),
    );
    expect(find.text('موسيقى'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  testWidgets('الدخول المتتابع يعمل بلا تقليل حركة', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MusicSunnyEntrance(index: 2, child: Text('موسيقى')),
      ),
    );
    expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('موسيقى'), findsOneWidget);
  });
}
