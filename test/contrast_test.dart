// تباين محسوب، مش بالعين: كل سطح مليان (لون التمييز أو لون نطاق) لازم
// ياخد لون نص عنده نسبة تباين WCAG 4.5 على الأقل، في الوضعين النهاري والليلي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:thalab_app/core/design/tokens.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/prayer_times_ui.dart';
import 'package:adhan/adhan.dart' show Prayer;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test('كل سطح مليان بياخد نص بتباين 4.5 على الأقل', () {
    final lines = <String>[];
    final failures = <String>[];

    void check(String name, Color fill) {
      final ink = ThalabPalette.on(fill);
      final ratio = ThalabPalette.contrastRatio(fill, ink);
      final tag = ink.computeLuminance() > 0.5 ? 'فاتح' : 'غامق';
      lines.add('$name  ${_hex(fill)} → نص $tag ${_hex(ink)}  '
          '${ratio.toStringAsFixed(2)}:1');
      if (ratio < 4.5) {
        failures.add('$name ${ratio.toStringAsFixed(2)}:1');
      }
    }

    for (final preset in ThalabAccentPreset.values) {
      final light = ThalabTheme.buildLightTheme(preset).colorScheme.primary;
      final dark = ThalabTheme.buildDarkTheme(preset).colorScheme.primary;
      check('accent ${preset.name} نهاري', light);
      check('accent ${preset.name} ليلي', dark);
    }
    for (final hue in DomainHue.values) {
      check('نطاق ${hue.name} نهاري', hue.light);
      check('نطاق ${hue.name} ليلي', hue.dark);
    }

    // ignore: avoid_print
    print(lines.join('\n'));
    expect(failures, isEmpty, reason: 'سطوح تحت 4.5: ${failures.join(' | ')}');
  });
  test('نص هيرو الصلاة بيعدّي 4.5 على كل درجة في تدرّج كل وقت', () {
    const heroWhite = Color(0xFFFDFAF6);
    final failures = <String>[];
    for (final p in Prayer.values) {
      final v = prayerTheme(p);
      for (final stop in v.gradient) {
        final a = ThalabPalette.contrastRatio(stop, heroWhite);
        final b = ThalabPalette.contrastRatio(stop, v.accentText);
        final worst = a < b ? a : b;
        if (worst < 4.5) {
          failures.add('$p ${_hex(stop)} ${worst.toStringAsFixed(2)}:1');
        }
      }
    }
    expect(failures, isEmpty, reason: 'درجات تحت 4.5: ${failures.join(' | ')}');
  });
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
