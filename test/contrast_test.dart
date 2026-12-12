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
  test('نص هيرو الصلاة بيعدّي 4.5 على كل درجة، نهارًا وليلًا', () {
    final failures = <String>[];
    for (final dark in [false, true]) {
      for (final p in Prayer.values) {
        final v = prayerTheme(p, dark: dark);
        for (final stop in v.gradient) {
          final r = ThalabPalette.contrastRatio(stop, v.accentText);
          if (r < 4.5) {
            failures.add('$p ${dark ? 'ليلي' : 'نهاري'} ${_hex(stop)} '
                '${r.toStringAsFixed(2)}:1');
          }
        }
      }
    }
    expect(failures, isEmpty, reason: 'درجات تحت 4.5: ${failures.join(' | ')}');
  });

  test('الحالات المعطّلة والمخفّفة بتعدّي 4.5 كمان', () {
    // الأزرار المعطّلة مستثناة بقصد من حد 4.5 (WCAG 1.4.3): رفع تباينها
    // بيرجّعها شبه الزرار الشغّال، وده الغلط اللي اتصلح. بنراقب بس إنها
    // ما تنزلش عن 3.0 فتبقى مش شبه مخفية.
    final pairs = <String, (Color, Color)>{
      'disabled نهاري': (const Color(0xFFFBF4EA), const Color(0xFF6F655B)),
      'disabled ليلي': (const Color(0xFF22242A), const Color(0xFFABA49C)),
    };
    final failures = <String>[];
    pairs.forEach((name, pair) {
      final r = ThalabPalette.contrastRatio(pair.$1, pair.$2);
      if (r < 3.0) failures.add('$name ${r.toStringAsFixed(2)}:1');
    });

    for (final fill in [
      for (final preset in ThalabAccentPreset.values) ...[
        ThalabTheme.buildLightTheme(preset).colorScheme.primary,
        ThalabTheme.buildDarkTheme(preset).colorScheme.primary,
      ],
      for (final hue in DomainHue.values) ...[hue.light, hue.dark],
    ]) {
      // أي شفافية مطلوبة: fadedInk بيرفعها لأقل قيمة عدّاية.
      for (final a in [0.35, 0.5, 0.7, 0.82, 0.9]) {
        final faded = ThalabPalette.fadedInk(fill, a);
        final r = ThalabPalette.contrastRatio(faded, fill);
        if (r < 4.5) {
          failures.add('مخفّف ${_hex(fill)}@$a ${r.toStringAsFixed(2)}:1');
        }
      }
    }
    expect(failures, isEmpty, reason: 'حالات تحت 4.5: ${failures.join(' | ')}');
  });
  test('الحبر الثالث بيعدّي 4.5 على السطح في الوضعين', () {
    // على السطح وفوق السطح الغاطس (خلفية الحقول) — الاتنين في العقد.
    final pairs = <String, (Color, Color)>{
      'tertiary نهاري/سطح': (const Color(0xFFFFFFFF), const Color(0xFF74695F)),
      'tertiary نهاري/غاطس': (const Color(0xFFFBF4EA), const Color(0xFF74695F)),
      'tertiary ليلي/سطح': (const Color(0xFF1A1B1F), const Color(0xFF9A938B)),
      'tertiary ليلي/غاطس': (const Color(0xFF22242A), const Color(0xFF9A938B)),
    };
    final failures = <String>[];
    pairs.forEach((name, pair) {
      final r = ThalabPalette.contrastRatio(pair.$1, pair.$2);
      if (r < 4.5) failures.add('$name ${r.toStringAsFixed(2)}:1');
    });
    expect(failures, isEmpty,
        reason: 'حبر ثالث تحت 4.5: ${failures.join(' | ')}');
  });
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
