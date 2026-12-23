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
    String read(String path) {
      final src = File(path).readAsStringSync();
      final dir = path.substring(0, path.lastIndexOf('/') + 1);
      final parts = RegExp(r"part '([^']+)';")
          .allMatches(src)
          .map((m) => m.group(1)!)
          .toList();
      return [
        src,
        ...parts.map((p) => File(dir + p).readAsStringSync()),
      ].join('\n');
    }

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

  test('ثيمات المكونات كاملة والويدجت الأربع بالكحلي العملي', () {
    String read(String path) {
      final src = File(path).readAsStringSync();
      final dir = path.substring(0, path.lastIndexOf('/') + 1);
      final parts = RegExp(r"part '([^']+)';")
          .allMatches(src)
          .map((m) => m.group(1)!)
          .toList();
      return [
        src,
        ...parts.map((p) => File(dir + p).readAsStringSync()),
      ].join('\n');
    }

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
    // الويدجت الثلاث بالكحلي العملي رقم ١ كما اعتمده أحمد:
    // افتراضي كحلي ولمسة برتقالية، ولمستها تتبع لون التطبيق
    // المؤكد عبر مزامنة التخصيص لا قراءة أصلية مباشرة.
    expect(widgetTheme, isNot(contains('flutter.app_theme_mode')));
    expect(widgetTheme, isNot(contains('flutter.app_accent_preset')));
    expect(widgetTheme, contains('0xFFF2A65A'));
    for (final surface in ['navy', 'light', 'dark']) {
      expect(
        File(
          'android/app/src/main/res/drawable/'
          'widget_navy_surface_${surface}_solid_balanced.xml',
        ).existsSync(),
        isTrue,
        reason: surface,
      );
    }
    final navySurface = read(
      'android/app/src/main/res/drawable/widget_navy_surface.xml',
    );
    expect(navySurface, contains('#1D2C4D'));
    expect(navySurface, contains('#14213D'));
    final cellOn = read(
      'android/app/src/main/res/drawable/widget_navy_cell_on_navy.xml',
    );
    expect(cellOn, contains('#0E1830'));
    final customization = read('lib/home_widgets/widget_customization.dart');
    expect(customization, contains('syncAccentFromAppPreset'));
    expect(customization, contains("'emerald' => 'teal'"));
  });

  testWidgets('الأخضر المؤكد يلوّن الهوية فاتحًا وداكنًا لا برتقالي', (
    t,
  ) async {
    for (final dark in [false, true]) {
      late Color readableEmber;
      late Color identityOrange;
      late Color identityClay;
      late Color primary;
      await t.pumpWidget(
        MaterialApp(
          theme: dark
              ? ThalabTheme.buildDarkTheme(ThalabAccentPreset.emerald)
              : ThalabTheme.buildLightTheme(ThalabAccentPreset.emerald),
          home: Builder(
            builder: (context) {
              readableEmber = ThalabPalette.readable(
                context,
                ThalabPalette.ember,
              );
              identityOrange = ThalabPalette.identity(
                context,
                ThalabPalette.orange,
              );
              identityClay = ThalabPalette.identity(
                context,
                ThalabPalette.clay,
              );
              primary = ThalabPalette.accent(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      // انتقال الثيم المتحرك يستقر قبل القياس.
      await t.pump(const Duration(milliseconds: 400));
      expect(identityOrange, primary, reason: 'dark=$dark');
      // عائلة خضراء: الأخضر أعلى من الأحمر، لا جمر برتقالي.
      expect(
        readableEmber.g,
        greaterThan(readableEmber.r),
        reason: 'dark=$dark',
      );
      expect(identityClay.g, greaterThan(identityClay.r), reason: 'dark=$dark');
      final surfaces = ThalabAccentPreset.emerald.surfaces(dark);
      expect(
        _ratio(readableEmber, surfaces.card),
        greaterThanOrEqualTo(4.5),
        reason: 'dark=$dark',
      );
    }
    // برتقالي الثعلب يبقى حرفيًا كما اعتُمد.
    late Color foxReadable;
    await t.pumpWidget(
      MaterialApp(
        theme: ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange),
        home: Builder(
          builder: (context) {
            foxReadable = ThalabPalette.readable(context, ThalabPalette.ember);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    expect(foxReadable, ThalabPalette.ember);
  });
}
