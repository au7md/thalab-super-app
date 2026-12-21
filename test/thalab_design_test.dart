// نظام التصميم الموحّد: تباين أزواج اللوحة المشمسة ≥4.5:1،
// والدخول المتتابع يتوقف مع تقليل الحركة، ولوحات أقسام الثعلب.
// (دمج اختبارات gallery/music/more_sunny وfox_brand بعد توحيد
// اللوحات في lib/core/design/thalab_design.dart.)
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/design/thalab_design.dart';
import 'package:thalab_app/features/music/music_models.dart';

double _ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('أزواج النص المشمسة تجتاز 4.5:1', () {
    final pairs = <(Color, Color)>[
      (ThalabPalette.ink, ThalabPalette.orange),
      (ThalabPalette.ink, ThalabPalette.peach),
      (ThalabPalette.ivory, ThalabPalette.ember),
      (ThalabPalette.ivory, ThalabPalette.night),
      (ThalabPalette.ink, ThalabPalette.ivory),
      (ThalabPalette.goldDeep, ThalabPalette.ivory),
      (ThalabPalette.sageDeep, ThalabPalette.ivory),
      (ThalabPalette.ember, ThalabPalette.ivory),
      (ThalabPalette.mutedLight, ThalabPalette.ivory),
      (ThalabPalette.mutedDark, ThalabPalette.night),
      (ThalabPalette.peach, ThalabPalette.night),
      (Colors.white, ThalabPalette.sageDeep),
      (Colors.white, ThalabPalette.ember),
    ];
    for (final (fg, bg) in pairs) {
      expect(_ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: '$fg فوق $bg');
    }
  });

  test('الأسماء القديمة هي اللوحة نفسها بنفس القيم', () {
    expect(GallerySunny.orange, ThalabPalette.orange);
    expect(MusicSunny.ember, ThalabPalette.ember);
    expect(MoreSunny.ivory, ThalabPalette.ivory);
    expect(RafiqV6.purple, ThalabPalette.ember);
    expect(RafiqV6.purpleLight, ThalabPalette.orange);
    expect(RafiqV6.navy, ThalabPalette.ember);
    expect(RafiqV6.navyEnd, ThalabPalette.peach);
    expect(RafiqV6.cream, ThalabPalette.ivory);
    expect(ThalabPalette.orange, const Color(0xFFF36B21));
    expect(ThalabPalette.ember, const Color(0xFFB83A18));
    expect(ThalabPalette.ivory, const Color(0xFFFFF7ED));
    expect(ThalabPalette.ink, const Color(0xFF191714));
    expect(ThalabPalette.night, const Color(0xFF12100E));
  });

  test('أغلفة المقاطع من عائلة الهوية والعاجي فوق طرفيها يجتاز 4.5:1', () {
    final seen = <String>{};
    for (var i = 0; i < 60; i++) {
      final colors = audioCoverColors('مقطع $i');
      seen.add(colors.toString());
      for (final c in colors) {
        expect(
          _ratio(ThalabPalette.ivory, c),
          greaterThanOrEqualTo(4.5),
          reason: 'عاجي فوق $c',
        );
      }
    }
    expect(seen.length, 6);
  });

  testWidgets('الدخول بلا حركة عند تقليل حركة النظام', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: ThalabEntrance(child: Text('ثعلب')),
        ),
      ),
    );
    expect(find.text('ثعلب'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  testWidgets('الدخول المتتابع يعمل بلا تقليل حركة', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ThalabEntrance(index: 2, child: Text('ثعلب'))),
    );
    expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('ثعلب'), findsOneWidget);
  });

  test('كل قسم له لوحة مستقلة وأسطح نهارية وليلية', () {
    expect(FoxBrand.sections.length, FoxSection.values.length);
    for (final section in FoxSection.values) {
      final palette = FoxBrand.forSection(section);
      expect(palette.accent, isNot(palette.tint));
      expect(palette.cardFor(Brightness.light), palette.surface);
      expect(palette.cardFor(Brightness.dark), palette.surfaceNight);
      expect(palette.backgroundFor(Brightness.dark), FoxBrand.nightBackground);
    }
  });

  test('نصوص الأقسام تحقق تباين AA على أسطحها', () {
    for (final section in FoxSection.values) {
      final palette = FoxBrand.forSection(section);
      expect(
        _ratio(palette.ink, palette.surface),
        greaterThanOrEqualTo(4.5),
        reason: section.name,
      );
      expect(
        _ratio(palette.inkNight, palette.surfaceNight),
        greaterThanOrEqualTo(4.5),
        reason: section.name,
      );
    }
  });

  test('ثوابت الهوية الأساسية مستوحاة من الشعار', () {
    expect(FoxBrand.orange, const Color(0xFFF36B21));
    expect(FoxBrand.ember, const Color(0xFFB83A18));
    expect(FoxBrand.ivory, const Color(0xFFFFF7ED));
    expect(FoxBrand.charcoal, const Color(0xFF191714));
  });
}
