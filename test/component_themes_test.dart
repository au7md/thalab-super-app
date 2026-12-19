// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:thalab_app/core/design/thalab_design.dart';
import 'package:thalab_app/core/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final preset in ThalabAccentPreset.values) {
    for (final dark in [false, true]) {
      test('ثيمات مكونات ${preset.name} ${dark ? 'داكن' : 'فاتح'}', () {
        final theme = dark
            ? ThalabTheme.buildDarkTheme(preset)
            : ThalabTheme.buildLightTheme(preset);
        final cardShape = theme.cardTheme.shape as RoundedRectangleBorder;
        expect(cardShape.borderRadius, ThalabRadius.cardAll);
        final snackShape = theme.snackBarTheme.shape as RoundedRectangleBorder;
        expect(snackShape.borderRadius, ThalabRadius.mdAll);
        expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
        final sheetShape =
            theme.bottomSheetTheme.shape as RoundedRectangleBorder;
        expect(
          sheetShape.borderRadius,
          const BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet)),
        );
        final buttonStyle = theme.elevatedButtonTheme.style!;
        // فاتحًا الخام، وداكنًا النشط الهادئ (بني دافئ للبرتقالي).
        expect(
          buttonStyle.backgroundColor!.resolve(<WidgetState>{}),
          preset.primaryFor(dark),
        );
        expect(
          buttonStyle.foregroundColor!.resolve(<WidgetState>{}),
          preset.onPrimaryFor(dark),
        );
        expect(
          theme.progressIndicatorTheme.color,
          preset.primaryIconOnSurface(dark),
        );
        expect(
          theme.inputDecorationTheme.focusedBorder,
          isA<OutlineInputBorder>(),
        );
      });
    }
  }
}
