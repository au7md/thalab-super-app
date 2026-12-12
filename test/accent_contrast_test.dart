// تباين لون المقدمة فوق ألوان التمييز (WCAG 2.x AA للنص العادي ≥ 4.5:1).
//
// الأبيض وحده كان يفشل فوق البرتقالي (3.23:1) والزمردي (3.77:1) وفوق
// كل الألوان الثانوية الفاتحة (< 2.8:1)؛ توكنا onAccent /
// onAccentSecondary في ThalabAccentPreset هما المقدمة الصحيحة لكل لون.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thalab_app/core/theme.dart';

/// نسبة تباين WCAG بين لونين (1:1 إلى 21:1).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  // buildLightTheme/buildDarkTheme يستخدمان GoogleFonts؛ بلا binding
  // ومنع الجلب وقت التشغيل يفشل بناء الثيم داخل الاختبار.
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('onAccent فوق اللون الأساسي', () {
    for (final preset in ThalabAccentPreset.values) {
      test('${preset.name}: تباين AA على الأقل', () {
        final ratio = contrastRatio(preset.onAccent, preset.primary);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason:
              '${preset.label}: onAccent فوق primary = ${ratio.toStringAsFixed(2)}:1',
        );
      });
    }
  });

  group('onAccentSecondary فوق اللون الثانوي', () {
    for (final preset in ThalabAccentPreset.values) {
      test('${preset.name}: تباين AA على الأقل', () {
        final ratio = contrastRatio(preset.onAccentSecondary, preset.secondary);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason:
              '${preset.label}: onAccentSecondary فوق secondary = '
              '${ratio.toStringAsFixed(2)}:1',
        );
      });
    }
  });

  test('الأبيض وحده لا يكفي فوق البرتقالي والزمردي (سبب التوكن)', () {
    expect(
      contrastRatio(Colors.white, ThalabAccentPreset.foxOrange.primary),
      lessThan(4.5),
    );
    expect(
      contrastRatio(Colors.white, ThalabAccentPreset.emerald.primary),
      lessThan(4.5),
    );
    for (final preset in ThalabAccentPreset.values) {
      expect(
        contrastRatio(Colors.white, preset.secondary),
        lessThan(4.5),
        reason: '${preset.label}: الأبيض فوق secondary يفشل دائمًا',
      );
    }
  });

  // حدّ معروف موثّق لا ادّعاء نجاح: سطح متدرّج primary→secondary لا
  // يوجد لون مقدمة واحد يحقق 4.5:1 فوق طرفيه في الأزرق والبنفسجي
  // والياقوتي، لذا أسطح التدرّج خارج هجرة هذه الوحدة وتحتاج قرارًا
  // بصريًا (تغميق الطرف الفاتح أو خلفية مصمتة).
  test(
    'قيد التدرّج: onAccent لا يحقق AA فوق الطرفين إلا للبرتقالي والزمردي',
    () {
      for (final preset in ThalabAccentPreset.values) {
        final worst = math.min(
          contrastRatio(preset.onAccent, preset.primary),
          contrastRatio(preset.onAccent, preset.secondary),
        );
        if (preset == ThalabAccentPreset.foxOrange ||
            preset == ThalabAccentPreset.emerald) {
          expect(worst, greaterThanOrEqualTo(4.5), reason: preset.label);
        } else {
          expect(worst, lessThan(4.5), reason: preset.label);
        }
      }
    },
  );

  test('الثيمان يمرّران التوكن إلى onPrimary/onSecondary', () {
    for (final preset in ThalabAccentPreset.values) {
      for (final theme in [
        ThalabTheme.buildLightTheme(preset),
        ThalabTheme.buildDarkTheme(preset),
      ]) {
        expect(theme.colorScheme.primary, preset.primary);
        expect(theme.colorScheme.onPrimary, preset.onAccent);
        expect(theme.colorScheme.secondary, preset.secondary);
        expect(theme.colorScheme.onSecondary, preset.onAccentSecondary);
      }
    }
  });
}
