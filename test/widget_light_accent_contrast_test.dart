import 'dart:io';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/home_widgets/widget_customization.dart';

/// GEN-13 (P2): لمسات الويدجت على السطح الفاتح كانت أقل من 3:1
/// (برتقالي 1.73:1 على خلية الصلاة النشطة)، وهي لون نص الصلاة
/// القادمة وأيقونات الاختصارات وشريط التقدم. على الفاتح وحده
/// تُستعمل درجات داكنة من نفس اللمسات؛ الكحلي والداكن كما هما.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  // خلية الصلاة النشطة على الفاتح: أغمق خلفية تقع عليها اللمسة نصًا.
  const lightCellOn = Color(0xFFE7EEF9);
  // دائرة أداة الاختصار: #1214213D فوق نهاية تدرج الفاتح #EEF3FA.
  const lightTool = Color(0xFFDFE4ED);
  const navyEnd = Color(0xFF14213D);
  const darkEnd = Color(0xFF0B0F16);

  const bright = <String, int>{
    'orange': 0xFFF2A65A,
    'gold': 0xFFE7B958,
    'teal': 0xFF39C2A5,
    'blue': 0xFF6EA8FE,
    'rose': 0xFFF28BA8,
    'purple': 0xFFB79CFF,
  };
  const darkOnLight = <String, int>{
    'orange': 0xFFA6530E,
    'gold': 0xFF8A6414,
    'teal': 0xFF0E7A63,
    'blue': 0xFF2B62C4,
    'rose': 0xFFB93A63,
    'purple': 0xFF6D4BD8,
  };

  test('كل لمسة على السطح الفاتح داكنة وتباينها آمن للنص والأيقونة', () {
    for (final accent in WidgetCustomization.accentOptions) {
      final custom = WidgetCustomization(surface: 'light', accent: accent);
      expect(
        custom.accentColor.toARGB32(),
        darkOnLight[accent],
        reason: 'لمسة $accent على الفاتح ليست الدرجة الداكنة',
      );
      expect(
        _contrast(custom.accentColor, lightCellOn),
        greaterThanOrEqualTo(4.5),
        reason: 'لمسة $accent نصًا على خلية النشط أقل من 4.5:1',
      );
      expect(
        _contrast(custom.accentColor, lightTool),
        greaterThanOrEqualTo(3.0),
        reason: 'لمسة $accent أيقونة على دائرة الأداة أقل من 3:1',
      );
    }
  });

  test('الكحلي والداكن يحتفظان باللمسات المضيئة المعتمدة حرفيًا', () {
    for (final accent in WidgetCustomization.accentOptions) {
      for (final surface in ['navy', 'dark']) {
        final custom = WidgetCustomization(surface: surface, accent: accent);
        expect(custom.accentColor.toARGB32(), bright[accent]);
        expect(
          _contrast(custom.accentColor, surface == 'navy' ? navyEnd : darkEnd),
          greaterThanOrEqualTo(3.0),
        );
      }
    }
  });

  test('Kotlin يطابق Dart: داكنة للفاتح ومضيئة لغيره', () {
    final theme = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/'
      'ThalabWidgetTheme.kt',
    ).readAsStringSync();
    final start = theme.indexOf('val accentColor');
    final end = theme.indexOf('val onAccent', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final block = theme.substring(start, end);
    expect(block, contains('surface == "light"'));
    for (final entry in darkOnLight.entries) {
      final hex = entry.value.toRadixString(16).toUpperCase();
      expect(
        block,
        contains('0x$hex'),
        reason: 'درجة ${entry.key} الداكنة غائبة من Kotlin',
      );
    }
    for (final entry in bright.entries) {
      final hex = entry.value.toRadixString(16).toUpperCase();
      expect(
        block,
        contains('0x$hex'),
        reason: 'لمسة ${entry.key} المضيئة تغيرت في Kotlin',
      );
    }
  });
}
