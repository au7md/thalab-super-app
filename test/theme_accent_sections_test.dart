// لون الثيم ينطبق على الأقسام: خلفيات رفيق من أسطح الثيم لا
// كريمي ثابت، والعناصر التفاعلية في الصوتيات/المعرض/رفيق من
// لون الثيم المختار، ونسخته المقروءة تجتاز 4.5:1 لكل لون.

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thalab_app/core/design/thalab_design.dart';
import 'package:thalab_app/core/theme.dart';

double _ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final preset in ThalabAccentPreset.values) {
    for (final dark in [false, true]) {
      test('readable(accent) AA: ${preset.name} dark=$dark', () {
        // readable(accent): البرتقالي له بديل مدروس (جمر/خوخي)
        // وباقي الألوان تُضبط بنفس خوارزمية primaryOnSurface.
        final readable = preset == ThalabAccentPreset.foxOrange
            ? (dark ? ThalabPalette.peach : ThalabPalette.ember)
            : preset.primaryOnSurface(dark);
        final bg = preset.surfaces(dark).background;
        expect(_ratio(readable, bg), greaterThanOrEqualTo(4.5));
      });
    }
  }

  test('خلفيات رفيق وتفاعليات الأقسام تتبع الثيم لا ألوانًا ثابتة', () {
    String read(String path) => File(path).readAsStringSync();
    expect(
      read('lib/main_rafiq_tab.dart'),
      contains('ThalabPalette.card(context)'),
    );
    for (final path in [
      'lib/features/rafiq/adhkar_hub_screen.dart',
      'lib/features/rafiq/hijri_events_screen.dart',
      'lib/features/rafiq/notifications_hub_screen.dart',
      'lib/features/rafiq/prayer_times_screen.dart',
      'lib/features/rafiq/qibla_screen.dart',
      'lib/features/rafiq/ramadan_mode_screen.dart',
    ]) {
      expect(read(path), contains('scaffoldBackgroundColor'), reason: path);
    }
    // لا برتقالي ثابت تفاعلي في الصوتيات.
    final music = Directory('lib/features/music')
        .listSync()
        .whereType<File>()
        .map((f) => f.readAsStringSync())
        .join();
    expect(music, isNot(contains('MusicSunny.orange')));
    expect(music, contains('ThalabPalette.accent(context)'));
    // بطل المعرض من تدرج الثيم.
    expect(
      read('lib/features/media/gallery_screen_chrome.dart'),
      contains('ThalabPalette.heroGradient(context)'),
    );
  });

  test('أسطح سماوي: بطاقة فاتحة ثابتة وداكنة بلون الثيم، ونص AA', () {
    for (final preset in ThalabAccentPreset.values) {
      final light = preset.surfaces(false);
      final dark = preset.surfaces(true);
      expect(light.card, const Color(0xFFFFFDF7), reason: preset.name);
      expect(_ratio(light.text, light.card), greaterThanOrEqualTo(4.5));
      expect(_ratio(dark.text, dark.card), greaterThanOrEqualTo(4.5));
      expect(_ratio(dark.muted, dark.card), greaterThanOrEqualTo(3.0));
      // الداكن مغموس بلون الثيم فعلًا: يختلف باختلاف اللون.
      expect(dark.card, isNot(const Color(0xFF1E1B24)));
    }
    expect(
      ThalabAccentPreset.amethyst.surfaces(true).card,
      isNot(ThalabAccentPreset.emerald.surfaces(true).card),
    );
    // خلفية الشاشة شفافة ليظهر تدرج سماوي، والبطاقات صلبة.
    for (final preset in ThalabAccentPreset.values) {
      expect(
        ThalabTheme.buildLightTheme(preset).scaffoldBackgroundColor,
        Colors.transparent,
      );
      expect(
        ThalabTheme.buildDarkTheme(preset).scaffoldBackgroundColor,
        Colors.transparent,
      );
    }
  });

  test('ثيمات المكونات كاملة والويدجت تتبع وضع التطبيق ولونه', () {
    String read(String path) => File(path).readAsStringSync();
    final theme = read('lib/core/theme.dart');
    for (final name in [
      'popupMenuTheme',
      'segmentedButtonTheme',
      'datePickerTheme',
      'timePickerTheme',
      'tooltipTheme',
      'checkboxTheme',
      'radioTheme',
      '_refreshWidgets',
    ]) {
      expect(theme, contains(name), reason: name);
    }
    final widgetTheme = read(
      'android/app/src/main/kotlin/com/au7md/thalab_app/'
      'ThalabWidgetTheme.kt',
    );
    expect(widgetTheme, contains('flutter.app_theme_mode'));
    expect(widgetTheme, contains('flutter.app_accent_preset'));
    for (final suffix in ['fox', 'blue', 'emerald', 'amethyst', 'crimson']) {
      for (final kind in [
        'widget_card_bg_dark_',
        'widget_action_bg_',
        'widget_chip_bg_light_',
        'widget_chip_bg_dark_',
        'widget_cell_on_bg_',
      ]) {
        expect(
          File('android/app/src/main/res/drawable/$kind$suffix.xml')
              .existsSync(),
          isTrue,
          reason: '$kind$suffix',
        );
      }
    }
    expect(
      File('android/app/src/main/res/drawable/widget_card_bg_sky_light.xml')
          .existsSync(),
      isTrue,
    );
  });
}
