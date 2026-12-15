import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/design/fox_brand.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  test('كل قسم له لوحة مستقلة وأسطح نهارية وليلية', () {
    expect(FoxBrand.sections.length, FoxSection.values.length);
    for (final section in FoxSection.values) {
      final palette = FoxBrand.forSection(section);
      expect(palette.accent, isNot(palette.tint));
      expect(palette.cardFor(Brightness.light), palette.surface);
      expect(palette.cardFor(Brightness.dark), palette.surfaceNight);
      expect(palette.backgroundFor(Brightness.dark), FoxBrand.nightBackground);
    }
  });

  test('نصوص الأقسام تحقق تباين AA على أسطحها', () {
    for (final section in FoxSection.values) {
      final palette = FoxBrand.forSection(section);
      expect(contrast(palette.ink, palette.surface), greaterThanOrEqualTo(4.5),
          reason: section.name);
      expect(contrast(palette.inkNight, palette.surfaceNight),
          greaterThanOrEqualTo(4.5), reason: section.name);
    }
  });

  test('ثوابت الهوية الأساسية مستوحاة من الشعار', () {
    expect(FoxBrand.orange, const Color(0xFFF36B21));
    expect(FoxBrand.ember, const Color(0xFFB83A18));
    expect(FoxBrand.ivory, const Color(0xFFFFF7ED));
    expect(FoxBrand.charcoal, const Color(0xFF191714));
  });
}
