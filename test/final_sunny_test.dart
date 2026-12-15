// تباين وتوكنز الثيم المشمس النهائي. (حُذف حارس مصدر الهوية
// القديمة عند توحيد نظام التصميم؛ بقي اختبار التباين.)
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/widgets/floating_nav_bar.dart';

double ratio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  return l1 > l2 ? (l1 + 0.05) / (l2 + 0.05) : (l2 + 0.05) / (l1 + 0.05);
}

void main() {
  test('final sunny theme tokens and contrast', () {
    expect(ThalabTheme.creamBackground, const Color(0xFFFFF7ED));
    expect(ThalabTheme.darkBackground, const Color(0xFF211E1A));
    expect(ThalabTheme.darkCardSurface, const Color(0xFF2B2721));
    expect(ThalabAccentPreset.foxOrange.primary, const Color(0xFFF36B21));
    expect(ratio(ThalabTheme.darkSlate, ThalabTheme.creamBackground),
        greaterThanOrEqualTo(4.5));
    expect(ratio(ThalabTheme.mutedSlate, ThalabTheme.creamBackground),
        greaterThanOrEqualTo(4.5));
    expect(ratio(ThalabTheme.darkTextPrimary, ThalabTheme.darkBackground),
        greaterThanOrEqualTo(4.5));
    expect(ratio(ThalabTheme.darkTextMuted, ThalabTheme.darkCardSurface),
        greaterThanOrEqualTo(4.5));
    for (final end in ThalabFloatingNavBar.barGradient(true)) {
      expect(ratio(ThalabFloatingNavBar.inactiveColor(true), end),
          greaterThanOrEqualTo(4.5));
    }
  });
}
