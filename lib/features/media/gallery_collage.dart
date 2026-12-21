import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../core/image_guard.dart';
import '../../core/error_log.dart';

/// «لوحاتي» (G4): تجميع 2–9 صور في شبكات جاهزة، بحزمة `image`
/// القائمة فقط. الحفظ بنفس صدق المحرر: صورة جديدة بإعادة ترميز
/// كاملة فلا EXIF/GPS فيها، والأصول لا تُمسّ. لا قوالب خارجية ولا
/// خطوط غير مرخّصة — شبكات وألوان من رموز تصميم التطبيق فقط.
///
/// قرار النسخة الاحتياطية: لا شيء يدخلها؛ اللوحة ملف وسائط في
/// المعرض كأي صورة، ولا إعدادات محفوظة لهذا الركن أصلًا.
class CollageLayout {
  final String id;

  /// عدد الخلايا في كل صف، من الأعلى للأسفل.
  final List<int> rows;

  const CollageLayout(this.id, this.rows);

  int get cellCount => rows.fold(0, (a, b) => a + b);
}

/// الشبكات المتاحة لكل عدد صور؛ أولها الافتراضي.
List<CollageLayout> collageLayoutsFor(int count) => switch (count) {
  2 => const [
    CollageLayout('2-side', [2]),
    CollageLayout('2-stack', [1, 1]),
  ],
  3 => const [
    CollageLayout('3-row', [3]),
    CollageLayout('3-top', [1, 2]),
    CollageLayout('3-bottom', [2, 1]),
  ],
  4 => const [
    CollageLayout('4-grid', [2, 2]),
    CollageLayout('4-row', [4]),
    CollageLayout('4-top', [1, 3]),
  ],
  5 => const [
    CollageLayout('5-top', [2, 3]),
    CollageLayout('5-bottom', [3, 2]),
  ],
  6 => const [
    CollageLayout('6-grid', [3, 3]),
    CollageLayout('6-cols', [2, 2, 2]),
  ],
  7 => const [
    CollageLayout('7-top', [3, 4]),
    CollageLayout('7-bottom', [4, 3]),
  ],
  8 => const [
    CollageLayout('8-grid', [4, 4]),
    CollageLayout('8-cols', [2, 3, 3]),
  ],
  9 => const [
    CollageLayout('9-grid', [3, 3, 3]),
  ],
  _ => const [],
};

/// مستطيل خلية بنسب 0..1 من اللوحة، بترتيب الصور نفسه.
typedef CollageCell = ({double x, double y, double w, double h});

List<CollageCell> collageCells(CollageLayout layout) {
  final cells = <CollageCell>[];
  final rowH = 1 / layout.rows.length;
  for (var r = 0; r < layout.rows.length; r++) {
    final cols = layout.rows[r];
    for (var c = 0; c < cols; c++) {
      cells.add((x: c / cols, y: r * rowH, w: 1 / cols, h: rowH));
    }
  }
  return cells;
}

/// تركيب اللوحة من بايتات مصادر (مصغّرات نظام كبيرة من الشاشة،
/// فتُفكّ HEIC وغيرها بلا خلية فارغة) وإعادة ترميزها JPEG.
/// صورة لا تُفكّ تُستبدل بخلية بلون الخلفية وتُعدّ في [failed] —
/// لا انهيار ولا ادعاء نجاح كامل. الناتج مربع [outputSize] افتراضيًا.
({Uint8List jpeg, int failed}) composeCollageJpeg({
  required List<Uint8List> sources,
  required CollageLayout layout,
  required int backgroundRgb,
  double gapFraction = 0.012,
  double radiusFraction = 0.03,
  int outputSize = 1600,
}) {
  assert(sources.length == layout.cellCount);
  final bg = img.ColorRgb8(
    (backgroundRgb >> 16) & 0xFF,
    (backgroundRgb >> 8) & 0xFF,
    backgroundRgb & 0xFF,
  );
  final canvas = img.Image(width: outputSize, height: outputSize);
  img.fill(canvas, color: bg);
  final gap = (outputSize * gapFraction).round();
  final radius = (outputSize * radiusFraction).round();
  var failed = 0;
  final cells = collageCells(layout);
  for (var i = 0; i < cells.length; i++) {
    final cell = cells[i];
    final x = (cell.x * outputSize).round() + gap;
    final y = (cell.y * outputSize).round() + gap;
    final w = (cell.w * outputSize).round() - gap * 2;
    final h = (cell.h * outputSize).round() - gap * 2;
    if (w <= 0 || h <= 0) continue;
    img.Image? decoded;
    try {
      final raw = imageWithinPixelBudget(sources[i], maxPixels: 60000000)
          ? img.decodeImage(sources[i])
          : null;
      // اتجاه EXIF يُخبز في البكسلات قبل أي قص، وإلا ظهرت صور
      // الهاتف مدوّرة في اللوحة خلاف معاينتها.
      decoded = raw == null ? null : img.bakeOrientation(raw);
    } catch (e) {
      ErrorLog.instance.record(
        'media: collage image decode failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:collage-decode',
        errorType: '${e.runtimeType}',
      );
      decoded = null;
    }
    if (decoded == null) {
      failed++;
      continue;
    }
    // قصّ غطاء (cover) لملء الخلية دون مطّ الصورة: نقصّ من المصدر
    // أولًا بنسبة الخلية ثم نُحجّم المقصوص وحده، فلا نُحجّم صورة
    // كاملة ضخمة لنرمي معظمها.
    final targetAspect = w / h;
    final sourceAspect = decoded.width / decoded.height;
    final int cropW;
    final int cropH;
    if (sourceAspect > targetAspect) {
      cropH = decoded.height;
      cropW = math.max(1, (cropH * targetAspect).round());
    } else {
      cropW = decoded.width;
      cropH = math.max(1, (cropW / targetAspect).round());
    }
    final cropped = img.copyCrop(
      decoded,
      x: ((decoded.width - cropW) / 2).floor(),
      y: ((decoded.height - cropH) / 2).floor(),
      width: math.min(cropW, decoded.width),
      height: math.min(cropH, decoded.height),
    );
    final tile = img.copyResize(
      cropped,
      width: w,
      height: h,
      interpolation: img.Interpolation.linear,
    );
    img.compositeImage(canvas, tile, dstX: x, dstY: y);
    // زوايا مستديرة: ما خارج ربع الدائرة يعود للون الخلفية.
    if (radius > 0) {
      for (final (cx, cy, sx, sy) in [
        (x, y, 1, 1),
        (x + w - 1, y, -1, 1),
        (x, y + h - 1, 1, -1),
        (x + w - 1, y + h - 1, -1, -1),
      ]) {
        for (var dy = 0; dy < radius; dy++) {
          for (var dx = 0; dx < radius; dx++) {
            final px = cx + sx * dx;
            final py = cy + sy * dy;
            final ddx = radius - dx - 0.5;
            final ddy = radius - dy - 0.5;
            if (ddx * ddx + ddy * ddy > radius * radius &&
                px >= 0 &&
                py >= 0 &&
                px < outputSize &&
                py < outputSize) {
              canvas.setPixel(px, py, bg);
            }
          }
        }
      }
    }
  }
  return (jpeg: img.encodeJpg(canvas, quality: 92), failed: failed);
}
