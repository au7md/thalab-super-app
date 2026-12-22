// خط الواجهة المختار لازم يوصل لكل نصوص الثيم، مش للـTextTheme بس.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:thalab_app/core/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final preset in ThalabAccentPreset.values) {
    for (final family in const ['Cairo', 'Alexandria', 'Readex Pro']) {
      group('${preset.name} + $family', () {
        final theme = ThalabTheme.applyFontFamily(
          ThalabTheme.buildLightTheme(preset),
          family,
        );

        test('الـTextTheme', () {
          expect(theme.textTheme.bodyMedium?.fontFamily, family);
          expect(theme.textTheme.titleLarge?.fontFamily, family);
        });

        test('عناوين القوائم', () {
          expect(theme.listTileTheme.titleTextStyle?.fontFamily, family);
          expect(theme.listTileTheme.subtitleTextStyle?.fontFamily, family);
        });

        test('أزرار النص والأزرار الممتلئة', () {
          final text = theme.textButtonTheme.style?.textStyle?.resolve(
            <WidgetState>{},
          );
          final filled = theme.filledButtonTheme.style?.textStyle?.resolve(
            <WidgetState>{},
          );
          expect(text?.fontFamily, family);
          expect(filled?.fontFamily, family);
        });

        test('تلميحات الخانات والحوارات والشرائح', () {
          expect(theme.inputDecorationTheme.hintStyle?.fontFamily, family);
          expect(theme.dialogTheme.titleTextStyle?.fontFamily, family);
          expect(theme.snackBarTheme.contentTextStyle?.fontFamily, family);
          expect(theme.chipTheme.labelStyle?.fontFamily, family);
        });

        test('عنوان شريط التطبيق', () {
          expect(theme.appBarTheme.titleTextStyle?.fontFamily, family);
        });
      });
    }
  }

  test('الحجم والوزن ما اتغيروش من تظبيط الخط', () {
    final base = ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange);
    final themed = ThalabTheme.applyFontFamily(base, 'Cairo');
    expect(
      themed.listTileTheme.titleTextStyle?.fontSize,
      base.listTileTheme.titleTextStyle?.fontSize,
    );
    expect(
      themed.listTileTheme.titleTextStyle?.fontWeight,
      base.listTileTheme.titleTextStyle?.fontWeight,
    );
    expect(
      themed.textButtonTheme.style?.textStyle
          ?.resolve(<WidgetState>{})
          ?.fontSize,
      base.textButtonTheme.style?.textStyle?.resolve(<WidgetState>{})?.fontSize,
    );
  });

  test('الثيم الداكن بيتظبط كمان', () {
    final themed = ThalabTheme.applyFontFamily(
      ThalabTheme.buildDarkTheme(ThalabAccentPreset.royalBlue),
      'Alexandria',
    );
    expect(themed.listTileTheme.titleTextStyle?.fontFamily, 'Alexandria');
    expect(themed.textTheme.bodyLarge?.fontFamily, 'Alexandria');
  });
}
