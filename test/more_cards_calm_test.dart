// بطاقات «المزيد» بمشاهد مرسومة (تصور 2026-12-25): كل بطاقة
// بهوية قسمها، وأزواج الصف بنفس الحجم حرفيًا،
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

  testWidgets('بطاقات المشهد: أزواج الصف نفس الحجم والخزنة عريضة', (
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
    // عمر/كلمات مرور ونسخ/مطوّر: كل زوج نفس الحجم حرفيًا.
    expect(sizeOf('age').width, closeTo(sizeOf('password').width, 0.5));
    expect(sizeOf('age').height, closeTo(sizeOf('password').height, 0.5));
    expect(sizeOf('backup').width, closeTo(sizeOf('developer').width, 0.5));
    expect(sizeOf('backup').height, closeTo(sizeOf('developer').height, 0.5));
    // المنبّه والملاحظات والخزنة عريضة بعرض الصف كله.
    expect(sizeOf('alarm').width, greaterThan(sizeOf('age').width * 1.8));
    expect(sizeOf('vault').width, closeTo(sizeOf('alarm').width, 0.5));
    expect(find.byType(MoreSceneCard), findsNWidgets(7));
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('بطاقة مشهد وخزنة بنفس القالب في الفاتح والداكن', (tester) async {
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
                  MoreSceneCard(
                    kind: MoreSceneKind.alarm,
                    accent: const Color(0xFF2C4470),
                    title: 'منبّه',
                    subtitle: 'وصف',
                    onTap: () {},
                  ),
                  MoreSceneCard(
                    kind: MoreSceneKind.vault,
                    accent: const Color(0xFF7C5CBF),
                    title: 'خزنة الثعلب السرية',
                    subtitle: 'حساباتك وملفاتك في أمان',
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(MoreSceneCard), findsNWidgets(2));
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
