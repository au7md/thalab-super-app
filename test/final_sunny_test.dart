import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/fox_mascot.dart';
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

  test('no emoji badges and no old identity hex in swept files', () {
    for (final mood in FoxMood.values) {
      expect(foxBadgeFor(mood), isEmpty);
    }
    const old = [
      '131E3A', '3B2A6E', '4B2A85', '2563EB', '7C3AED', 'E11D48',
      '6D28D9', '0D9488', '0369A1', '1E7E6C', '0F766E', '101613',
    ];
    for (final path in [
      'lib/main.dart',
      'lib/main_rafiq_tab.dart',
      'lib/widgets/floating_nav_bar.dart',
      'lib/core/thalab_background.dart',
      'lib/features/onboarding/splash_screen.dart',
    ]) {
      final src = File(path).readAsStringSync();
      for (final hex in old) {
        expect(src.contains(hex), isFalse, reason: '$path still has $hex');
      }
    }
    final splash =
        File('lib/features/onboarding/splash_screen.dart').readAsStringSync();
    expect(splash.contains('fox_head.png'), isTrue);
    expect(splash.contains('_EmojiChip'), isFalse);
  });
}
