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
        // readable(accent): البرتقالي له بديل مدروس (جمر فاتحًا
        // ومشمشي هادئ داكنًا) وباقي الألوان بنفس primaryOnSurface.
        final readable = preset == ThalabAccentPreset.foxOrange
            ? (dark ? ThalabPalette.apricotLight : ThalabPalette.ember)
            : preset.primaryOnSurface(dark);
        final bg = preset.surfaces(dark).background;
        expect(_ratio(readable, bg), greaterThanOrEqualTo(4.5));
      });
    }
  }

  test('خلفيات رفيق وتفاعليات الأقسام تتبع الثيم لا ألوانًا ثابتة', () {
    String read(String path) => path.contains('ramadan_mode_screen')
        ? [
                'ramadan_mode_screen.dart',
                'ramadan_logic.dart',
                'ramadan_gate.dart',
                'ramadan_full.dart',
                'ramadan_crescent.dart',
                'ramadan_day.dart',
                'ramadan_khatma.dart',
                'ramadan_lastten.dart',
                'ramadan_timetable.dart',
              ]
              .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
              .join('\n')
        : File(path).readAsStringSync();
    expect(
      read('lib/features/rafiq/rafiq_tab_doors.dart'),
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

  test('أسطح سماوي فاتحًا وداكن هادئ ليلًا، ونص AA', () {
    for (final preset in ThalabAccentPreset.values) {
      final light = preset.surfaces(false);
      final dark = preset.surfaces(true);
      expect(light.card, const Color(0xFFFFFDF7), reason: preset.name);
      expect(_ratio(light.text, light.card), greaterThanOrEqualTo(4.5));
      // الداكن الهادئ المعتمد: أسطح ناعمة محايدة دافئة ثابتة،
      // حد فاتح شفاف، ونص وخافت AA فوق البطاقة والخلفية.
      expect(dark.background, const Color(0xFF12100E), reason: preset.name);
      expect(dark.card, const Color(0xFF1E1915), reason: preset.name);
      expect(dark.border.a, lessThan(0.2), reason: preset.name);
      expect(_ratio(dark.text, dark.card), greaterThanOrEqualTo(4.5));
      expect(_ratio(dark.muted, dark.card), greaterThanOrEqualTo(4.5));
      expect(_ratio(dark.muted, dark.background), greaterThanOrEqualTo(4.5));
      expect(
        _ratio(dark.onHero, dark.heroGradient.colors.first),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _ratio(dark.onHero, dark.heroGradient.colors.last),
        greaterThanOrEqualTo(4.5),
      );
    }
    // لمسة الثيم ليلًا في النشط/اللمسة لا في غمس الأسطح.
    expect(
      ThalabAccentPreset.amethyst.darkSecondary,
      isNot(ThalabAccentPreset.emerald.darkSecondary),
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

  test('ثيمات المكونات كاملة والويدجت الست بهوية داكنة ثابتة', () {
    String read(String path) => path.contains('ramadan_mode_screen')
        ? [
                'ramadan_mode_screen.dart',
                'ramadan_logic.dart',
                'ramadan_gate.dart',
                'ramadan_full.dart',
                'ramadan_crescent.dart',
                'ramadan_day.dart',
                'ramadan_khatma.dart',
                'ramadan_lastten.dart',
                'ramadan_timetable.dart',
              ]
              .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
              .join('\n')
        : File(path).readAsStringSync();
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
    // الويدجت الست بهوية داكنة ثابتة كما المحاكاة المعتمدة،
    // بلا تتبع لوضع التطبيق ولا أسطح أكسنت ملونة.
    expect(widgetTheme, isNot(contains('flutter.app_theme_mode')));
    expect(widgetTheme, isNot(contains('flutter.app_accent_preset')));
    expect(widgetTheme, contains('0xFFF0B27A'));
    for (final kind in ['card', 'chip', 'tile', 'cell', 'refresh']) {
      for (final mode in ['light', 'dark']) {
        expect(
          File(
            'android/app/src/main/res/drawable/'
            'widget_${kind}_bg_$mode.xml',
          ).existsSync(),
          isTrue,
          reason: '$kind $mode',
        );
      }
    }
    final darkCard = read(
      'android/app/src/main/res/drawable/widget_card_bg_dark.xml',
    );
    expect(darkCard, contains('#2A2118'));
    expect(darkCard, contains('#101827'));
    final cellOn = read(
      'android/app/src/main/res/drawable/widget_cell_on_bg.xml',
    );
    expect(cellOn, contains('#FFD9AE'));
    expect(cellOn, contains('#FFB26B'));
  });
}
