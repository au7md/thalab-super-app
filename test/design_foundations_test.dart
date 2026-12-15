// أساسيات التصميم (مرحلة 3 من دليل الواجهات): اتجاه هادئ روحاني
// زمردي/رملي اختاره أحمد، زجاج على التنقل فقط، تباين جسم ≥ 4.5:1.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/design/thalab_design.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/widgets/floating_nav_bar.dart';

double ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('نص الجسم والخافت فوق أسطح الفاتح والداكن AA', () {
    expect(ratio(ThalabTheme.darkSlate, ThalabTheme.creamBackground),
        greaterThanOrEqualTo(4.5));
    expect(ratio(ThalabTheme.mutedSlate, ThalabTheme.creamBackground),
        greaterThanOrEqualTo(4.5));
    expect(ratio(ThalabTheme.mutedSlate, ThalabTheme.cardSurface),
        greaterThanOrEqualTo(4.5));
    expect(ratio(ThalabTheme.darkTextPrimary, ThalabTheme.darkBackground),
        greaterThanOrEqualTo(4.5));
    expect(ratio(ThalabTheme.darkTextMuted, ThalabTheme.darkBackground),
        greaterThanOrEqualTo(4.5));
    expect(ratio(ThalabTheme.darkTextMuted, ThalabTheme.darkCardSurface),
        greaterThanOrEqualTo(4.5));
  });

  test('لون التمييز كنص فوق السطح AA في كل الألوان والوضعين', () {
    for (final preset in ThalabAccentPreset.values) {
      expect(ratio(preset.primaryOnSurface(false), ThalabTheme.creamBackground),
          greaterThanOrEqualTo(4.5),
          reason: preset.name);
      expect(ratio(preset.primaryOnSurface(true), ThalabTheme.darkBackground),
          greaterThanOrEqualTo(4.5),
          reason: preset.name);
    }
  });

  test('زجاج التنقل: غير النشط AA حتى فوق محتوى أسود/أبيض خالص', () {
    for (final isDark in [false, true]) {
      final alpha = ThalabFloatingNavBar.glassAlpha(isDark);
      final under = isDark ? Colors.white : Colors.black;
      for (final stop in ThalabFloatingNavBar.barGradient(isDark)) {
        final bg = Color.alphaBlend(stop.withValues(alpha: alpha), under);
        final fg =
            Color.alphaBlend(ThalabFloatingNavBar.inactiveColor(isDark), bg);
        expect(ratio(fg, bg), greaterThanOrEqualTo(4.5),
            reason: 'isDark=$isDark');
      }
    }
    expect(ThalabFloatingNavBar.glassAlpha(false, highContrast: true), 1.0);
    expect(ThalabFloatingNavBar.glassAlpha(true, highContrast: true), 1.0);
  });

  test('رموز الأساسيات: لمس وارتفاع سطر عربي', () {
    expect(ThalabTouch.min, greaterThanOrEqualTo(44));
    expect(ThalabType.bodyLineHeight, greaterThanOrEqualTo(1.5));
    expect(ThalabGlass.blurSigma, greaterThan(0));
  });

  testWidgets('الشريط زجاجي عادة ومعتم عند التباين العالي', (tester) async {
    Widget app(bool highContrast) => MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(highContrast: highContrast),
            child: Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar:
                  ThalabFloatingNavBar(currentIndex: 0, onTap: (_) {}),
            ),
          ),
        );
    await tester.pumpWidget(app(false));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(BackdropFilter), findsOneWidget);
    await tester.pumpWidget(app(true));
    await tester.pump(const Duration(milliseconds: 600));
    final filter = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
    // sigma صفر = لا ضبابية، والصبغة معتمة (glassAlpha أعلاه).
    expect(filter.filter.toString(), contains('0.0'));
    expect(tester.takeException(), isNull);
  });
}
