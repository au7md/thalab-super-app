// GEN-12 (P3): تباين النص الخافت فاتحًا (WCAG 2.x AA للنص
// العادي ≥ 4.5:1) فوق سطحيه الفعليين: خلفية الصفحة وبطاقة
// المحتوى، لكل لون تمييز من الخمسة.
//
// الخافت الفاتح مشتق بمزج لون التمييز في قاعدة بنية رمادية،
// فتباينه يختلف باختلاف اللون: بالقاعدة القديمة كان البرتقالي
// 4.28:1 والزمردي 4.26:1 فوق الخلفية (تحت AA)، والباقي بهامش
// ضيق (4.54–4.62:1). الداكن كان محروسًا أصلًا في
// theme_accent_sections_test؛ هذا يحرس الفاتح بنفس الحد.

// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/theme.dart';

/// نسبة تباين WCAG بين لونين (1:1 إلى 21:1).
double _ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('الخافت الفاتح AA فوق الخلفية والبطاقة', () {
    for (final preset in ThalabAccentPreset.values) {
      test('${preset.name}: muted فاتحًا ≥ 4.5:1', () {
        final light = preset.surfaces(false);
        expect(
          _ratio(light.muted, light.background),
          greaterThanOrEqualTo(4.5),
          reason:
              '${preset.name}: muted فوق background = '
              '${_ratio(light.muted, light.background).toStringAsFixed(2)}:1',
        );
        expect(
          _ratio(light.muted, light.card),
          greaterThanOrEqualTo(4.5),
          reason:
              '${preset.name}: muted فوق card = '
              '${_ratio(light.muted, light.card).toStringAsFixed(2)}:1',
        );
      });
    }
  });

  test('الخافت يبقى أفتح من النص الأساسي فلا تنهار الهرمية', () {
    for (final preset in ThalabAccentPreset.values) {
      final light = preset.surfaces(false);
      expect(
        light.muted.computeLuminance(),
        greaterThan(light.text.computeLuminance()),
        reason: preset.name,
      );
      // والنص الأساسي نفسه AA فوق سطحيه كما كان.
      expect(
        _ratio(light.text, light.background),
        greaterThanOrEqualTo(4.5),
        reason: preset.name,
      );
      expect(
        _ratio(light.text, light.card),
        greaterThanOrEqualTo(4.5),
        reason: preset.name,
      );
    }
  });
}
