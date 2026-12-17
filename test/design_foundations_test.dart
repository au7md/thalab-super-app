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

  test('تدرّج التنقل: غير النشط AA فوق قاعدة التدرّج الصلبة', () {
    for (final isDark in [false, true]) {
      for (final stop in ThalabFloatingNavBar.barGradient(isDark)) {
        final fg =
            Color.alphaBlend(ThalabFloatingNavBar.inactiveColor(isDark), stop);
        expect(ratio(fg, stop), greaterThanOrEqualTo(4.5),
            reason: 'isDark=$isDark');
      }
    }
  });

  test('رموز الأساسيات: لمس وارتفاع سطر عربي', () {
    expect(ThalabTouch.min, greaterThanOrEqualTo(44));
    expect(ThalabType.bodyLineHeight, greaterThanOrEqualTo(1.5));
    expect(ThalabGlass.blurSigma, greaterThan(0));
  });

  testWidgets('الشريط بلا حاوية ولا ضبابية، وحلقة النشط 44', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox.expand(),
        bottomNavigationBar:
            ThalabFloatingNavBar(currentIndex: 0, onTap: (_) {}),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.getSize(find.byKey(const ValueKey('navRing'))),
        const Size(44, 44));
    expect(tester.takeException(), isNull);
  });
}
