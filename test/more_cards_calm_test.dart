// بطاقات «المزيد» بشكل واحد هادئ (لقطة 2026-12-23): سطح
// موحّد بنقش مميز لكل بطاقة، وطلاب/تركيز بنفس الحجم حرفيًا،
// ومخطط ألوان كامل هادئ لكل الواجهات فاتحًا وداكنًا.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/more_hub_screen.dart';
import 'package:thalab_app/features/more/more_hub_widgets.dart';
import 'package:thalab_app/features/more/more_registry.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('طلاب وتركيز نفس الحجم رغم اختلاف الوصف والشارة', (tester) async {
    seedPreferences();
    tester.view.physicalSize = const Size(1080, 6600);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appFor(const MoreHubScreen()));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final corners = find.byType(MoreCornerCard);
    expect(corners, findsNWidgets(2));
    final a = tester.getSize(corners.at(0));
    final b = tester.getSize(corners.at(1));
    expect(a.width, closeTo(b.width, 0.5));
    expect(a.height, closeTo(b.height, 0.5));
    // كل بطاقات الصفحة على السطح الموحّد نفسه.
    expect(find.byType(ThalabCardSurface), findsAtLeastNWidgets(8));
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('بطاقة أداة وجيب بنفس قالب السطح في الفاتح والداكن', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        appFor(
          Theme(
            data: dark
                ? ThalabTheme.buildDarkTheme(ThalabAccentPreset.foxOrange)
                : ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange),
            child: Scaffold(
              body: Column(
                children: [
                  MoreToolCard(
                    icon: Icons.alarm_rounded,
                    color: const Color(0xFF2C4470),
                    title: 'منبّه',
                    subtitle: 'وصف',
                    seed: 'alarm',
                    onTap: () {},
                  ),
                  MorePocketCard(
                    tool: MoreRegistry.byId('vault')!,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ThalabCardSurface), findsNWidgets(2));
      final heights = [
        tester.getSize(find.byType(MoreToolCard).first).height,
        tester.getSize(find.byType(MorePocketCard)).height,
      ];
      expect(heights[0], closeTo(heights[1], 0.5));
      expect(tester.takeException(), isNull);
    }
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
