// مرحلة 4 دفعة 2 (المعرض): تباين محسوب فعليًا لألوان الفئات
// والمساعد العام، وحرّاس مصدر للمس 48 والدلالات وتقسيم الملف.
import 'dart:io';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/ui_kit.dart';

/// نص كل ملفات مكتبة واحدة (الأساس + الأجزاء) — الحارس بيتأكد إن الكود
/// موجود في المكتبة، مش في ملف بعينه، عشان التفكيك ما يكسرش الحارس.
String _library(String path, String prefix) {
  final dir = Directory(path);
  final files =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => f.uri.pathSegments.last.startsWith(prefix))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return files.map((f) => f.readAsStringSync()).join('\n');
}

double _ratio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

void main() {
  test('readableOnSurface يجتاز 4.5 فاتحًا وداكنًا لكل ألوان المعرض', () {
    const colors = [
      Color(0xFFF36B21), // برتقالي الثعلب
      Color(0xFF1E7E6C),
      Color(0xFF7C3AED),
      Color(0xFF0F766E),
      Color(0xFFBE123C),
      Color(0xFF2563EB),
      Color(0xFFB45309),
      Color(0xFFDB2777),
      Color(0xFF475569),
      Colors.amber,
      Colors.redAccent,
    ];
    for (final c in colors) {
      expect(
        _ratio(
          thalabReadableOnSurface(c, isDark: false),
          ThalabTheme.creamBackground,
        ),
        greaterThanOrEqualTo(4.5),
        reason: '$c light',
      );
      expect(
        _ratio(
          thalabReadableOnSurface(c, isDark: true),
          ThalabTheme.darkBackground,
        ),
        greaterThanOrEqualTo(4.5),
        reason: '$c dark',
      );
      // فوق بطاقة داكنة أيضًا (شارات الألبومات)
      expect(
        _ratio(
          thalabReadableOnSurface(c, isDark: true),
          ThalabTheme.darkCardSurface,
        ),
        greaterThanOrEqualTo(4.5),
        reason: '$c dark card',
      );
    }
    expect(
      _ratio(thalabDangerOnSurface(isDark: false), ThalabTheme.creamBackground),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('مقدمة شريحة الفئة المحددة (أبيض/أسود) تجتاز 4.5 دائمًا', () {
    const colors = [
      Color(0xFFF36B21),
      Color(0xFF1E7E6C),
      Color(0xFF7C3AED),
      Color(0xFF0F766E),
      Color(0xFFBE123C),
      Color(0xFF2563EB),
      Color(0xFFB45309),
      Color(0xFFDB2777),
      Color(0xFF475569),
    ];
    for (final c in colors) {
      final fg = c.computeLuminance() > 0.179 ? Colors.black : Colors.white;
      expect(_ratio(fg, c), greaterThanOrEqualTo(4.5), reason: '$c');
    }
  });

  test('مصدر: لمس 48 ودلالات ولا أبيض فوق التمييز في صفحات المعرض', () {
    final screen = _library('lib/features/media', 'gallery_screen');
    expect(screen.contains('minHeight: ThalabTouch.min'), isTrue);
    expect(screen.contains('selected: selected'), isTrue);
    expect(screen.contains("part 'gallery_screen_sections.dart';"), isTrue);
    expect(screen.contains('selected ? Colors.white'), isFalse);
    expect(screen.contains('Colors.redAccent'), isFalse);

    final sections = File('lib/features/media/gallery_screen_sections.dart')
        .readAsStringSync();
    expect(sections.contains("part of 'gallery_screen.dart';"), isTrue);
    expect(sections.contains('minWidth: ThalabTouch.min'), isTrue);
    expect(sections.contains('Colors.redAccent'), isFalse);

    final grid = File('lib/features/media/gallery_grid.dart')
        .readAsStringSync();
    expect(grid.contains('semanticLabel:'), isTrue);
    // علامة التحديد فوق لون الثيم بمقدمته الآمنة لكل لون
    // (الحبر الثابت ينهار فوق الأزرق/البنفسجي/القرمزي).
    expect(grid.contains('ThalabPalette.onAccent(context)'), isTrue);

    final viewer = _library('lib/features/media', 'media_viewer');
    expect(viewer.contains('effectiveSize'), isTrue);
    expect(viewer.contains('width: 44'), isFalse);
    // زر التشغيل يتبع لون التمييز المختار فعليًا، لا برتقالي ثابت.
    expect(viewer.contains('ThalabPalette.accent(context)'), isTrue);
    expect(viewer.contains('GallerySunny.peach'), isFalse);

    final trash = File('lib/features/media/gallery_trash_screen.dart')
        .readAsStringSync();
    expect(trash.contains('Colors.redAccent'), isFalse);
  });
}
