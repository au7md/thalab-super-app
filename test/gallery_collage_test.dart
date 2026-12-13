import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:thalab_app/features/media/gallery_collage.dart';
import 'package:thalab_app/features/more/more_registry.dart';

Uint8List solidPng(int r, int g, int b, {int w = 40, int h = 20}) {
  final image = img.Image(width: w, height: h);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return img.encodePng(image);
}

void main() {
  group('شبكات', () {
    test('كل عدد 2-9 له شبكة بعدد خلايا مطابق، وخارجه لا شيء', () {
      for (var n = 2; n <= 9; n++) {
        final layouts = collageLayoutsFor(n);
        expect(layouts, isNotEmpty, reason: '$n');
        for (final layout in layouts) {
          expect(layout.cellCount, n);
          expect(collageCells(layout), hasLength(n));
        }
      }
      expect(collageLayoutsFor(1), isEmpty);
      expect(collageLayoutsFor(10), isEmpty);
    });

    test('الخلايا تغطي اللوحة بلا تداخل', () {
      for (final layout in collageLayoutsFor(5)) {
        final area = collageCells(layout).fold(0.0, (a, c) => a + c.w * c.h);
        expect(area, closeTo(1, 1e-9));
      }
    });
  });

  group('تركيب', () {
    test('ناتج مربع بخلفيته وفجواته وألوان خلاياه', () {
      final result = composeCollageJpeg(
        sources: [solidPng(255, 0, 0), solidPng(0, 0, 255)],
        layout: collageLayoutsFor(2).first,
        backgroundRgb: 0xFFFFFF,
        outputSize: 200,
      );
      expect(result.failed, 0);
      final out = img.decodeJpg(result.jpeg)!;
      expect(out.width, 200);
      expect(out.height, 200);
      final left = out.getPixel(50, 100);
      final right = out.getPixel(150, 100);
      expect(left.r, greaterThan(200));
      expect(left.b, lessThan(60));
      expect(right.b, greaterThan(200));
      expect(right.r, lessThan(60));
      // الفجوة في المنتصف بلون الخلفية.
      final gap = out.getPixel(100, 100);
      expect(gap.r, greaterThan(240));
      expect(gap.g, greaterThan(240));
    });

    test('صورة تالفة تُعدّ وتترك خليتها للخلفية بلا انهيار', () {
      final result = composeCollageJpeg(
        sources: [
          solidPng(0, 200, 0),
          Uint8List.fromList([1, 2, 3]),
        ],
        layout: collageLayoutsFor(2).first,
        backgroundRgb: 0x000000,
        outputSize: 200,
      );
      expect(result.failed, 1);
      final out = img.decodeJpg(result.jpeg)!;
      final empty = out.getPixel(150, 100);
      expect(empty.r, lessThan(30));
      expect(empty.g, lessThan(30));
      expect(empty.b, lessThan(30));
    });

    test('إعادة الترميز لا تحمل EXIF من المصدر', () {
      // مصدر JPEG ببيانات EXIF مزروعة يدويًا في مقطع APP1.
      final base = img.Image(width: 20, height: 20);
      img.fill(base, color: img.ColorRgb8(10, 20, 30));
      final jpeg = img.encodeJpg(base);
      final withExif = Uint8List.fromList([
        ...jpeg.sublist(0, 2),
        0xFF,
        0xE1,
        0x00,
        0x10,
        ...'Exif\x00\x00GPSDATA!'.codeUnits,
        ...jpeg.sublist(2),
      ]);
      final result = composeCollageJpeg(
        sources: [withExif, solidPng(1, 2, 3)],
        layout: collageLayoutsFor(2).first,
        backgroundRgb: 0xFFFFFF,
        outputSize: 100,
      );
      expect(String.fromCharCodes(result.jpeg).contains('GPSDATA'), isFalse);
    });
  });

  test('السجل: بحث عربي وإنجليزي', () {
    final tool = MoreRegistry.byId('collage');
    expect(tool, isNotNull);
    expect(tool!.matches('لوحاتي'), isTrue);
    expect(tool.matches('كولاج'), isTrue);
    expect(tool.matches('collage'), isTrue);
  });
}
