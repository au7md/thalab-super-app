// بطاقات «المزيد» المتكاملة (2026-12-26): أزواج الصف بنفس
// الحجم، الخزنة والنسخ وحول التطبيق عريضة، فاتحًا وداكنًا،
// ومخطط ألوان كامل هادئ لكل الواجهات.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/more_hub_screen.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('البطاقات المتكاملة: أزواج متساوية وخزنة ونسخ عريضان', (
    tester,
  ) async {
    seedPreferences();
    tester.view.physicalSize = const Size(1080, 6600);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appFor(const MoreHubScreen()));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    Size sizeOf(String id) =>
        tester.getSize(find.byKey(ValueKey('more-tool-$id')));
    // منبّه/ملاحظات: الزوج نفس الحجم حرفيًا. كلمات المرور
    // محذوفة وحاسبة العمر داخل الملف الشخصي فلا بطاقة لهما.
    expect(sizeOf('alarm').width, closeTo(sizeOf('notes').width, 0.5));
    expect(sizeOf('alarm').height, closeTo(sizeOf('notes').height, 0.5));
    expect(find.byKey(const ValueKey('more-tool-password')), findsNothing);
    expect(find.byKey(const ValueKey('more-tool-age')), findsNothing);
    // الخزنة والنسخ وحول التطبيق بعرض الصف كله.
    expect(sizeOf('vault').width, greaterThan(sizeOf('alarm').width * 1.8));
    expect(sizeOf('backup').width, closeTo(sizeOf('vault').width, 0.5));
    expect(
      tester.getSize(find.byKey(const ValueKey('more-about-card'))).width,
      closeTo(sizeOf('vault').width, 0.5),
    );
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('الرئيسية المتكاملة فاتحًا وداكنًا بلا فيض', (tester) async {
    seedPreferences();
    tester.view.physicalSize = const Size(1080, 6600);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        appFor(
          Theme(
            data: dark
                ? ThalabTheme.buildDarkTheme(ThalabAccentPreset.foxOrange)
                : ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange),
            child: const MoreHubScreen(),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('أدواتك اليومية'), findsOneWidget);
      expect(find.text('حول التطبيق'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await unmountScreen(tester);
  });

  test('مخطط ألوان كامل هادئ لكل لون تمييز في الوضعين', () {
    double ratio(Color a, Color b) {
      final l1 = a.computeLuminance();
      final l2 = b.computeLuminance();
      return l1 > l2 ? (l1 + 0.05) / (l2 + 0.05) : (l2 + 0.05) / (l1 + 0.05);
    }

    for (final preset in ThalabAccentPreset.values) {
      for (final theme in [
        ThalabTheme.buildLightTheme(preset),
        ThalabTheme.buildDarkTheme(preset),
      ]) {
        final scheme = theme.colorScheme;
        // لا صبغة سطح مشبعة من البذرة.
        expect(scheme.surfaceTint, Colors.transparent);
        // مقدمات الحاويات والخطأ مقروءة فوقها.
        expect(
          ratio(scheme.onPrimaryContainer, scheme.primaryContainer),
          greaterThanOrEqualTo(3.0),
          reason: preset.name,
        );
        expect(
          ratio(scheme.onErrorContainer, scheme.errorContainer),
          greaterThanOrEqualTo(4.5),
          reason: preset.name,
        );
        expect(
          ratio(scheme.onSurface, scheme.surface),
          greaterThanOrEqualTo(7.0),
          reason: preset.name,
        );
        // مكونات Material من الأسطح لا من افتراضيات غريبة.
        expect(theme.navigationBarTheme.backgroundColor, theme.cardColor);
        expect(theme.searchBarTheme.backgroundColor?.resolve({}), isNotNull);
        expect(theme.drawerTheme.backgroundColor, theme.cardColor);
        expect(theme.floatingActionButtonTheme.backgroundColor, scheme.primary);
      }
    }
  });
}
