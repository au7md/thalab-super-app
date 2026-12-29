// GEN-27: Readex Pro محزوم في pubspec بعائلة «Readex Pro»، فلا يجوز
// أن يحلّه الثيم عبر google_fonts (يبحث عن ReadexPro-*.ttf في
// assets/google_fonts غير الموجودة، والتنزيل معطّل، فيسقط لخط
// المنصة صامتًا). الثيم الأساسي مثبّت على العائلة المحزومة نفسها،
// والاحتياط الآمن هو الخط المحزوم الآخر فقط — بلا خط جديد.

import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/theme.dart';

List<TextStyle?> _allStyles(TextTheme theme) => [
  theme.displayLarge,
  theme.displayMedium,
  theme.displaySmall,
  theme.headlineLarge,
  theme.headlineMedium,
  theme.headlineSmall,
  theme.titleLarge,
  theme.titleMedium,
  theme.titleSmall,
  theme.bodyLarge,
  theme.bodyMedium,
  theme.bodySmall,
  theme.labelLarge,
  theme.labelMedium,
  theme.labelSmall,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الثيم الأساسي فاتحًا وداكنًا مثبّت على Readex Pro المحزوم', () {
    for (final theme in [
      ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange),
      ThalabTheme.buildDarkTheme(ThalabAccentPreset.foxOrange),
    ]) {
      for (final style in _allStyles(theme.textTheme)) {
        expect(style?.fontFamily, 'Readex Pro');
        expect(style?.fontFamilyFallback, ['Cairo']);
      }
      final title = theme.appBarTheme.titleTextStyle;
      expect(title?.fontFamily, 'Readex Pro');
      expect(title?.fontFamilyFallback, ['Cairo']);
      expect(title?.fontSize, 19);
      expect(title?.fontWeight, FontWeight.bold);
    }
  });

  test('لا اسم عائلة من google_fonts يتسرّب لأي نمط في الثيم', () {
    for (final theme in [
      ThalabTheme.buildLightTheme(ThalabAccentPreset.royalBlue),
      ThalabTheme.buildDarkTheme(ThalabAccentPreset.royalBlue),
      ThalabTheme.applyFontFamily(
        ThalabTheme.buildLightTheme(ThalabAccentPreset.royalBlue),
        'Cairo',
      ),
      ThalabTheme.applyFontFamily(
        ThalabTheme.buildDarkTheme(ThalabAccentPreset.royalBlue),
        'Readex Pro',
      ),
    ]) {
      final styles = [
        ..._allStyles(theme.textTheme),
        theme.appBarTheme.titleTextStyle,
        theme.listTileTheme.titleTextStyle,
        theme.tooltipTheme.textStyle,
      ];
      for (final style in styles) {
        expect(style?.fontFamily, isNot(startsWith('ReadexPro')));
        expect(
          style?.fontFamilyFallback ?? const <String>[],
          isNot(contains('ReadexPro')),
        );
      }
    }
  });

  test('مقاسات الثيم الأساسي كما كانت من TextTheme الافتراضي', () {
    final light = ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange);
    final defaults = _allStyles(ThemeData.light().textTheme);
    final actual = _allStyles(light.textTheme);
    for (var i = 0; i < defaults.length; i++) {
      expect(actual[i]?.fontSize, defaults[i]?.fontSize, reason: 'style $i');
      expect(
        actual[i]?.letterSpacing,
        defaults[i]?.letterSpacing,
        reason: 'style $i',
      );
    }
    // التجاوزات القائمة أصلًا تبقى كما هي.
    expect(light.textTheme.bodyLarge?.height, 1.6);
    expect(light.textTheme.bodyMedium?.height, 1.5);
    expect(light.textTheme.titleLarge?.fontWeight, FontWeight.bold);
  });

  test('الاحتياط الآمن هو الخط المحزوم الآخر عند اختيار أيٍّ منهما', () {
    final base = ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange);
    final cairo = ThalabTheme.applyFontFamily(base, 'Cairo');
    expect(cairo.textTheme.bodyMedium?.fontFamily, 'Cairo');
    expect(cairo.textTheme.bodyMedium?.fontFamilyFallback, ['Readex Pro']);
    expect(cairo.appBarTheme.titleTextStyle?.fontFamily, 'Cairo');
    expect(cairo.appBarTheme.titleTextStyle?.fontFamilyFallback, [
      'Readex Pro',
    ]);
    expect(cairo.listTileTheme.titleTextStyle?.fontFamilyFallback, [
      'Readex Pro',
    ]);

    final readex = ThalabTheme.applyFontFamily(base, 'Readex Pro');
    expect(readex.textTheme.bodyMedium?.fontFamily, 'Readex Pro');
    expect(readex.textTheme.bodyMedium?.fontFamilyFallback, ['Cairo']);
    expect(readex.appBarTheme.titleTextStyle?.fontFamilyFallback, ['Cairo']);
    expect(readex.listTileTheme.titleTextStyle?.fontFamilyFallback, ['Cairo']);
  });

  test('عقد المصدر: الثيم بلا google_fonts والخط محزوم في pubspec', () {
    final themeSource = File('lib/core/theme.dart').readAsStringSync();
    expect(themeSource, isNot(contains('GoogleFonts.readexPro')));
    expect(themeSource, isNot(contains('package:google_fonts')));

    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('family: Readex Pro'));
    expect(pubspec, contains('family: Cairo'));
    for (final asset in const [
      'assets/fonts/ReadexPro-Regular.ttf',
      'assets/fonts/ReadexPro-Medium.ttf',
      'assets/fonts/ReadexPro-Bold.ttf',
      'assets/fonts/Cairo-Regular.ttf',
    ]) {
      expect(pubspec, contains(asset));
      expect(File(asset).existsSync(), isTrue, reason: asset);
    }
    // عائلتا الاختيار تطابقان المحزوم حرفيًا.
    expect(ThalabFont.cairo.family, 'Cairo');
    expect(ThalabFont.readexPro.family, 'Readex Pro');
  });
}
