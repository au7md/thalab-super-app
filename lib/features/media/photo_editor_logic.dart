// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'dart:math' as math;

// ═════════════════════════════════════════════════════════════════════
// منطق محرر الصور النقي (بلا ويدجتات): مصفوفات الألوان، حالة التعديل،
// سجل التراجع/الإعادة، هندسة القص، وخطة الحفظ الصادقة.
// مستخرج من الشاشة حتى يُختبر مباشرة؛ الشاشة ترسم فقط.
// ═════════════════════════════════════════════════════════════════════

// ───────────── مصفوفات الألوان (4×5) ─────────────
List<double> identityMatrix() => [
      1,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ];

/// نتيجة = تطبيق b أولًا ثم a
List<double> multiplyMatrix(List<double> a, List<double> b) {
  final r = List<double>.filled(20, 0);
  for (var i = 0; i < 4; i++) {
    for (var j = 0; j < 5; j++) {
      double v = 0;
      for (var k = 0; k < 4; k++) {
        v += a[i * 5 + k] * b[k * 5 + j];
      }
      if (j == 4) v += a[i * 5 + 4];
      r[i * 5 + j] = v;
    }
  }
  return r;
}

List<double> saturationMatrix(double s) {
  final ir = (1 - s) * 0.2126, ig = (1 - s) * 0.7152, ib = (1 - s) * 0.0722;
  return [
    ir + s, ig, ib, 0, 0, //
    ir, ig + s, ib, 0, 0, //
    ir, ig, ib + s, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

List<double> contrastMatrix(double c) {
  final t = 128 * (1 - c);
  return [c, 0, 0, 0, t, 0, c, 0, 0, t, 0, 0, c, 0, t, 0, 0, 0, 1, 0];
}

List<double> brightnessMatrix(double b) {
  final o = b * 255;
  return [1, 0, 0, 0, o, 0, 1, 0, 0, o, 0, 0, 1, 0, o, 0, 0, 0, 1, 0];
}

List<double> warmthMatrix(double w) {
  return [
    1 + 0.18 * w, 0, 0, 0, 0, //
    0, 1 + 0.04 * w, 0, 0, 0, //
    0, 0, 1 - 0.18 * w, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

/// الفلاتر الجاهزة (0 = الأصلي). الأسماء في ملفات ARB.
List<double> filterMatrix(int idx) {
  switch (idx) {
    case 1:
      return warmthMatrix(0.7);
    case 2:
      return warmthMatrix(-0.7);
    case 3:
      return multiplyMatrix(
        contrastMatrix(1.15),
        multiplyMatrix(saturationMatrix(0.88), [
          0.97, 0, 0.03, 0, -4, //
          0, 1, 0.02, 0, 0, //
          0.04, 0.02, 1.08, 0, 6, //
          0, 0, 0, 1, 0,
        ]),
      );
    case 4:
      return multiplyMatrix(contrastMatrix(1.1), saturationMatrix(0));
    case 5:
      return multiplyMatrix(contrastMatrix(1.08), saturationMatrix(1.45));
    case 6:
      return [
        0.393, 0.769, 0.189, 0, 0, //
        0.349, 0.686, 0.168, 0, 0, //
        0.272, 0.534, 0.131, 0, 0, //
        0, 0, 0, 1, 0,
      ];
    case 7:
      return multiplyMatrix(
        brightnessMatrix(0.05),
        multiplyMatrix(contrastMatrix(0.85), saturationMatrix(0.85)),
      );
    default:
      return identityMatrix();
  }
}

// ───────────── حالة التعديل (لقطة غير قابلة للتغيير) ─────────────

/// نسب القص الجاهزة: 0 حر، 1 أصلي، ثم 1:1، 4:3، 3:4، 16:9، 9:16.
// ───────────── التعليقات: رسم ونص وتمويه وممحاة ─────────────

/// نوع التعليق المرسوم فوق الصورة. «التمويه» مستطيل يُرسم مموَّهًا
/// من بكسلات الصورة نفسها عند الحفظ والمعاينة معًا، و«الممحاة» خط
/// يمسح طبقة التعليقات فقط ولا يمسّ بكسلات الصورة.
enum PhotoAnnotationKind { stroke, eraser, text, blur }

/// محاذاة النص داخل صندوقه.
enum PhotoTextAlign { center, right, left }

/// تعليق واحد بإحداثيات مُطبَّعة 0..1 على إطار ما بعد التدوير الربعي
/// (نفس فضاء القص)، حتى يلتصق بالمحتوى عند القص، ويتحوّل مع التدوير
/// الربعي والقلب، ويُقصّ ما خرج منه عن منطقة القص عند الحفظ.
/// العرض وحجم الخط نسبيان لعرض الإطار، فالنتيجة واحدة في المعاينة
/// والحفظ مهما اختلف حجم العرض. التدوير الدقيق لا يحرّك التعليقات:
/// النص يبقى أفقيًا مقروءًا، وهو سلوك معلن لا مفاجأة.
class PhotoAnnotation {
  final PhotoAnnotationKind kind;

  /// نقاط الخط (stroke/eraser) مُطبَّعة على الإطار.
  final List<Offset> points;

  /// لون الخط/النص ARGB. التمويه لا لون له.
  final int colorValue;

  /// عرض الخط نسبةً لعرض الإطار.
  final double width;

  /// نص التعليق (text فقط).
  final String text;

  /// مركز النص مُطبَّعًا على الإطار.
  final Offset center;

  /// حجم خط النص نسبةً لعرض الإطار.
  final double fontSize;

  /// مستطيل التمويه مُطبَّعًا على الإطار.
  final Rect rect;

  /// تدوير النص بالدرجات حول مركزه.
  final double rotationDeg;

  /// محاذاة النص داخل صندوقه.
  final PhotoTextAlign align;

  /// خلفية/حدّ/ظل النص؛ تُرسم بنفس الرسّام في المعاينة والحفظ.
  final bool background;
  final bool border;
  final bool shadow;

  /// قوة التمويه النسبية 0.25..2.
  final double blurStrength;

  const PhotoAnnotation._({
    required this.kind,
    this.points = const [],
    this.colorValue = 0xFFFFFFFF,
    this.width = 0.012,
    this.text = '',
    this.center = const Offset(0.5, 0.5),
    this.fontSize = 0.07,
    this.rect = Rect.zero,
    this.rotationDeg = 0,
    this.align = PhotoTextAlign.center,
    this.background = false,
    this.border = false,
    this.shadow = true,
    this.blurStrength = 1,
  });

  const PhotoAnnotation.stroke({
    required List<Offset> points,
    required int colorValue,
    required double width,
  }) : this._(
          kind: PhotoAnnotationKind.stroke,
          points: points,
          colorValue: colorValue,
          width: width,
        );

  const PhotoAnnotation.eraser({
    required List<Offset> points,
    required double width,
  }) : this._(
          kind: PhotoAnnotationKind.eraser,
          points: points,
          width: width,
        );

  const PhotoAnnotation.text({
    required String text,
    required Offset center,
    required int colorValue,
    required double fontSize,
    double rotationDeg = 0,
    PhotoTextAlign align = PhotoTextAlign.center,
    bool background = false,
    bool border = false,
    bool shadow = true,
  }) : this._(
          kind: PhotoAnnotationKind.text,
          text: text,
          center: center,
          colorValue: colorValue,
          fontSize: fontSize,
          rotationDeg: rotationDeg,
          align: align,
          background: background,
          border: border,
          shadow: shadow,
        );

  const PhotoAnnotation.blur({required Rect rect, double strength = 1})
      : this._(
          kind: PhotoAnnotationKind.blur,
          rect: rect,
          blurStrength: strength,
        );

  /// أصغر ضلع لمستطيل تمويه مُطبَّعًا؛ الأصغر منه لمسة لا قصد.
  static const double minBlurSide = 0.03;

  bool get isValid => switch (kind) {
        PhotoAnnotationKind.stroke ||
        PhotoAnnotationKind.eraser =>
          points.isNotEmpty && width > 0,
        PhotoAnnotationKind.text => text.trim().isNotEmpty && fontSize > 0,
        PhotoAnnotationKind.blur =>
          rect.width >= minBlurSide && rect.height >= minBlurSide,
      };

  PhotoAnnotation copyWith({
    List<Offset>? points,
    int? colorValue,
    double? width,
    String? text,
    Offset? center,
    double? fontSize,
    Rect? rect,
    double? rotationDeg,
    PhotoTextAlign? align,
    bool? background,
    bool? border,
    bool? shadow,
    double? blurStrength,
  }) =>
      PhotoAnnotation._(
        kind: kind,
        points: points ?? this.points,
        colorValue: colorValue ?? this.colorValue,
        width: width ?? this.width,
        text: text ?? this.text,
        center: center ?? this.center,
        fontSize: fontSize ?? this.fontSize,
        rect: rect ?? this.rect,
        rotationDeg: rotationDeg ?? this.rotationDeg,
        align: align ?? this.align,
        background: background ?? this.background,
        border: border ?? this.border,
        shadow: shadow ?? this.shadow,
        blurStrength: blurStrength ?? this.blurStrength,
      );

  /// نقل كل الإحداثيات بدالة، وضرب الأحجام النسبية في [sizeScale]
  /// (عند تبدّل عرض الإطار بالتدوير الربعي يبقى الحجم بالبكسل ثابتًا).
  PhotoAnnotation transformed(
    Offset Function(Offset) map,
    double sizeScale, {
    double rotationDeltaDeg = 0,
    bool mirrorRotation = false,
  }) {
    final a = map(rect.topLeft);
    final b = map(rect.bottomRight);
    return copyWith(
      points: [for (final p in points) map(p)],
      center: map(center),
      rect: Rect.fromLTRB(
        math.min(a.dx, b.dx),
        math.min(a.dy, b.dy),
        math.max(a.dx, b.dx),
        math.max(a.dy, b.dy),
      ),
      width: width * sizeScale,
      fontSize: fontSize * sizeScale,
      rotationDeg: normalizeTextRotation(
        (mirrorRotation ? -rotationDeg : rotationDeg) + rotationDeltaDeg,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! PhotoAnnotation ||
        other.kind != kind ||
        other.colorValue != colorValue ||
        other.width != width ||
        other.text != text ||
        other.center != center ||
        other.fontSize != fontSize ||
        other.rect != rect ||
        other.rotationDeg != rotationDeg ||
        other.align != align ||
        other.background != background ||
        other.border != border ||
        other.shadow != shadow ||
        other.blurStrength != blurStrength ||
        other.points.length != points.length) {
      return false;
    }
    for (var i = 0; i < points.length; i++) {
      if (other.points[i] != points[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        kind,
        Object.hashAll(points),
        colorValue,
        width,
        text,
        center,
        fontSize,
        rect,
        rotationDeg,
        align,
        background,
        border,
        shadow,
        blurStrength,
      );
}

/// لوحة ألوان الرسم/النص (ARGB). الأسماء في ملفات ARB بنفس الترتيب.
const List<int> annotationPalette = [
  0xFFFFFFFF, // أبيض
  0xFF111111, // أسود
  0xFFFF7A1A, // برتقالي الثعلب
  0xFFE53935, // أحمر
  0xFFFDD835, // أصفر
  0xFF43A047, // أخضر
  0xFF1E88E5, // أزرق
  0xFF8E24AA, // بنفسجي
];

/// حدود أحجام الأدوات نسبةً لعرض الإطار.
const double annotationMinWidth = 0.003;
const double annotationMaxWidth = 0.06;
const double annotationMinFont = 0.03;
const double annotationMaxFont = 0.18;

Offset clampNormPoint(Offset p) =>
    Offset(p.dx.clamp(0.0, 1.0).toDouble(), p.dy.clamp(0.0, 1.0).toDouble());

/// تخفيف نقاط السحب: إسقاط ما قرب من آخر نقطة محفوظة حتى لا تتضخم
/// الحالة بآلاف النقاط، مع إبقاء أول نقطة وآخرها دائمًا.
List<Offset> simplifyStrokePoints(
  List<Offset> points, {
  double minDistance = 0.0015,
}) {
  if (points.length <= 2) return List.of(points);
  final out = <Offset>[points.first];
  for (var i = 1; i < points.length - 1; i++) {
    if ((points[i] - out.last).distance >= minDistance) out.add(points[i]);
  }
  out.add(points.last);
  return out;
}

/// مستطيل تمويه من نقطتي سحب، أو null إن كان أصغر من أن يكون قصدًا.
Rect? normalizedBlurRect(Offset a, Offset b) {
  final p = clampNormPoint(a);
  final q = clampNormPoint(b);
  final r = Rect.fromLTRB(
    math.min(p.dx, q.dx),
    math.min(p.dy, q.dy),
    math.max(p.dx, q.dx),
    math.max(p.dy, q.dy),
  );
  return (r.width >= PhotoAnnotation.minBlurSide &&
          r.height >= PhotoAnnotation.minBlurSide)
      ? r
      : null;
}

/// اتجاه رسم النص من أول حرف قوي الاتجاه: العبرية/العربية يمين-ليسار.
bool annotationTextIsRtl(String text) {
  for (final rune in text.runes) {
    if ((rune >= 0x0590 && rune <= 0x08FF) ||
        (rune >= 0xFB1D && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF)) {
      return true;
    }
    if ((rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A)) {
      return false;
    }
  }
  return false;
}

/// فهرس أقرب نص مركزه ضمن [tolerance] من [point] (الأعلى رسمًا أولًا
/// عند التساوي)، أو null. التسامح مُطبَّع على الإطار.
int? hitTextAnnotation(
  List<PhotoAnnotation> annotations,
  Offset point,
  double tolerance,
) {
  int? best;
  var bestDist = tolerance;
  for (var i = annotations.length - 1; i >= 0; i--) {
    final a = annotations[i];
    if (a.kind != PhotoAnnotationKind.text) continue;
    final d = (a.center - point).distance;
    if (d <= tolerance && (best == null || d < bestDist)) {
      best = i;
      bestDist = d;
    }
  }
  return best;
}

double normalizeTextRotation(double deg) {
  var d = deg % 360;
  if (d > 180) d -= 360;
  if (d < -180) d += 360;
  return d;
}

/// حجم صندوق النص ببكسل إطار عرضه [frameWidth]، بنفس حدود الرسّام.
Size textAnnotationSize(
  PhotoAnnotation a,
  double frameWidth, {
  String? fontFamily,
}) {
  final fontPx = math.max(8.0, a.fontSize * frameWidth);
  final tp = TextPainter(
    text: TextSpan(
      text: a.text,
      style: TextStyle(
        fontSize: fontPx,
        fontWeight: FontWeight.w800,
        fontFamily: fontFamily,
        height: 1.25,
      ),
    ),
    textDirection:
        annotationTextIsRtl(a.text) ? TextDirection.rtl : TextDirection.ltr,
    textAlign: switch (a.align) {
      PhotoTextAlign.center => TextAlign.center,
      PhotoTextAlign.right => TextAlign.right,
      PhotoTextAlign.left => TextAlign.left,
    },
  )..layout(maxWidth: frameWidth * 0.92);
  final size = Size(tp.width + fontPx * 0.56, tp.height + fontPx * 0.36);
  tp.dispose();
  return size;
}

/// إصابة نص بحدوده المدوّرة لا بمركزه فقط. [point] و[frameSize]
/// بإحداثيات الإطار المُطبَّعة وحجمه بالبكسل على الترتيب.
int? hitRotatedTextAnnotation(
  List<PhotoAnnotation> annotations,
  Offset point,
  Size frameSize, {
  double tolerancePx = 22,
  String? fontFamily,
}) {
  final p = Offset(point.dx * frameSize.width, point.dy * frameSize.height);
  for (var i = annotations.length - 1; i >= 0; i--) {
    final a = annotations[i];
    if (a.kind != PhotoAnnotationKind.text) continue;
    final center = Offset(
      a.center.dx * frameSize.width,
      a.center.dy * frameSize.height,
    );
    final size = textAnnotationSize(a, frameSize.width, fontFamily: fontFamily);
    final th = -a.rotationDeg * math.pi / 180;
    final d = p - center;
    final local = Offset(
      d.dx * math.cos(th) - d.dy * math.sin(th),
      d.dx * math.sin(th) + d.dy * math.cos(th),
    );
    if (local.dx.abs() <= size.width / 2 + tolerancePx &&
        local.dy.abs() <= size.height / 2 + tolerancePx) {
      return i;
    }
  }
  return null;
}

/// موضع مقبض التكبير/التدوير مُطبَّعًا (ركن الصندوق السفلي الأيمن
/// بعد تدوير النص)، حتى يتطابق ما يُرسم مع ما يُلمس.
Offset textHandleNorm(
  PhotoAnnotation a,
  Size frameSize, {
  String? fontFamily,
}) {
  final size = textAnnotationSize(a, frameSize.width, fontFamily: fontFamily);
  final local = Offset(size.width / 2, size.height / 2);
  final th = a.rotationDeg * math.pi / 180;
  final rotated = Offset(
    local.dx * math.cos(th) - local.dy * math.sin(th),
    local.dx * math.sin(th) + local.dy * math.cos(th),
  );
  final center = Offset(
    a.center.dx * frameSize.width,
    a.center.dy * frameSize.height,
  );
  final px = center + rotated;
  return Offset(px.dx / frameSize.width, px.dy / frameSize.height);
}

class PhotoEditState {
  final int quarter; // تدوير ربعي 0..3
  final double angleDeg; // تدوير دقيق -45..45
  final bool flip;
  final Rect crop; // مُطبَّعة 0..1 داخل الإطار بعد التدوير الربعي
  final int aspectIdx;
  final double brightness; // -0.4..0.4، المحايد 0
  final double contrast; // 0.6..1.5، المحايد 1
  final double saturation; // 0..1.8، المحايد 1
  final double warmth; // -1..1، المحايد 0
  final int filterIdx;
  final double filterStrength; // 0..1، الافتراضي كما في المحاكاة 0.8
  final List<PhotoAnnotation> annotations; // رسم/نص/تمويه فوق الإطار

  const PhotoEditState({
    this.quarter = 0,
    this.angleDeg = 0,
    this.flip = false,
    this.crop = const Rect.fromLTWH(0, 0, 1, 1),
    this.aspectIdx = 0,
    this.brightness = 0,
    this.contrast = 1,
    this.saturation = 1,
    this.warmth = 0,
    this.filterIdx = 0,
    this.filterStrength = 0.8,
    this.annotations = const [],
  });

  static const PhotoEditState initial = PhotoEditState();

  PhotoEditState copyWith({
    int? quarter,
    double? angleDeg,
    bool? flip,
    Rect? crop,
    int? aspectIdx,
    double? brightness,
    double? contrast,
    double? saturation,
    double? warmth,
    int? filterIdx,
    double? filterStrength,
    List<PhotoAnnotation>? annotations,
  }) =>
      PhotoEditState(
        quarter: quarter ?? this.quarter,
        angleDeg: angleDeg ?? this.angleDeg,
        flip: flip ?? this.flip,
        crop: crop ?? this.crop,
        aspectIdx: aspectIdx ?? this.aspectIdx,
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
        saturation: saturation ?? this.saturation,
        warmth: warmth ?? this.warmth,
        filterIdx: filterIdx ?? this.filterIdx,
        filterStrength:
            (filterStrength ?? this.filterStrength).clamp(0.0, 1.0).toDouble(),
        annotations: annotations ?? this.annotations,
      );

  /// اختيار نسبة قص وحده لا يغيّر الصورة، فلا يجعلها «معدَّلة».
  bool get isDirty => copyWith(aspectIdx: 0) != initial;

  /// مصفوفة اللون الكاملة: الفلتر فوق الدفء فوق التشبع فوق التباين
  /// فوق السطوع (نفس ترتيب ما قبل الاستخراج حرفيًا).
  List<double> get matrix => matrixWithFilter(filterIdx);

  /// المصفوفة لو استُبدل الفلتر الحالي بـ[idx] مع بقاء بقية التعديلات —
  /// حتى تعرض مصغّرة الفلتر النتيجة الفعلية لا الفلتر وحده.
  List<double> matrixWithFilter(int idx) {
    var m = brightnessMatrix(brightness);
    m = multiplyMatrix(contrastMatrix(contrast), m);
    m = multiplyMatrix(saturationMatrix(saturation), m);
    m = multiplyMatrix(warmthMatrix(warmth), m);
    final f = filterMatrix(idx);
    final identity = identityMatrix();
    final strength = idx == 0 ? 0.0 : filterStrength.clamp(0.0, 1.0);
    final blended = [
      for (var i = 0; i < 20; i++)
        identity[i] + (f[i] - identity[i]) * strength,
    ];
    m = multiplyMatrix(blended, m);
    return m;
  }

  /// حجم الإطار بالبكسل بعد التدوير الربعي.
  Size frameSize(Size imageSize) =>
      quarter.isOdd ? Size(imageSize.height, imageSize.width) : imageSize;

  /// نسبة العرض/الارتفاع المطلوبة للقص، أو null للحر.
  double? cropRatio(Size imageSize) {
    final f = frameSize(imageSize);
    switch (aspectIdx) {
      case 1:
        return f.width / f.height;
      case 2:
        return 1.0;
      case 3:
        return 4 / 3;
      case 4:
        return 3 / 4;
      case 5:
        return 16 / 9;
      case 6:
        return 9 / 16;
      default:
        return null;
    }
  }

  /// أكبر قص مركزي بالنسبة المطلوبة داخل الإطار (مُطبَّعًا).
  /// الحر (نسبة null) يُبقي القص الحالي — اختيار «حر» لا يمحو قصًّا
  /// صنعه المستخدم كما كان يحدث سابقًا.
  PhotoEditState withAspect(int idx, Size imageSize) {
    final next = copyWith(aspectIdx: idx);
    final r = next.cropRatio(imageSize);
    if (r == null) return next;
    final f = next.frameSize(imageSize);
    // نحفظ مركز القص الحالي ومساحته قدر الإمكان بدل إعادة التوسيط
    // ومحو موضع اختاره المستخدم. nh = nw * fw / (r * fh).
    final maxNw = math.min(1.0, r * f.height / f.width);
    final area = math.max(0.0001, crop.width * crop.height);
    var nw = math.sqrt(area * r * f.height / f.width);
    nw = nw.clamp(0.02, maxNw).toDouble();
    final nh = nw * f.width / (r * f.height);
    final center = Offset(
      crop.center.dx.clamp(nw / 2, 1 - nw / 2).toDouble(),
      crop.center.dy.clamp(nh / 2, 1 - nh / 2).toDouble(),
    );
    return next.copyWith(
      crop: Rect.fromCenter(center: center, width: nw, height: nh),
    );
  }

  /// تدوير ربعي مع الحفاظ على منطقة القص: تُبدَّل محاور المستطيل
  /// المُطبَّع بدل مسحه. مع نسبة ثابتة يُعاد توسيط القص بالنسبة
  /// الجديدة لأن المبدَّل يحمل النسبة المعكوسة.
  PhotoEditState rotated(int dir, Size imageSize) {
    var q = (quarter + dir) % 4;
    if (q < 0) q += 4;
    // خطوة مع عقارب الساعة: (x,y) ← (1-y, x)؛ وعكسها: (x,y) ← (y, 1-x).
    // مع القلب النشط ينعكس اتجاه حركة المحتوى بصريًا، فيتحوّل القص
    // والتعليقات بعكس اتجاه التدوير الربعي حتى يبقيا ملتصقين به.
    final effectiveDir = flip ? -dir : dir;
    final steps = ((effectiveDir % 4) + 4) % 4;
    var transposed = crop;
    for (var i = 0; i < steps; i++) {
      transposed = Rect.fromLTRB(
        1 - transposed.bottom,
        transposed.left,
        1 - transposed.top,
        transposed.right,
      );
    }
    // التعليقات تتحوّل بنفس خطوات القص، وحجمها النسبي يُعاد ضبطه
    // على عرض الإطار الجديد حتى يبقى سمك الخط وحجم النص بالبكسل ثابتًا.
    final oldFrameW = frameSize(imageSize).width;
    final newFrameW =
        (q.isOdd ? Size(imageSize.height, imageSize.width) : imageSize).width;
    final sizeScale = newFrameW == 0 ? 1.0 : oldFrameW / newFrameW;
    Offset rotatePoint(Offset pt) {
      var r = pt;
      for (var i = 0; i < steps; i++) {
        r = Offset(1 - r.dy, r.dx);
      }
      return r;
    }

    final next = copyWith(
      quarter: q,
      crop: transposed,
      annotations: [
        for (final a in annotations)
          a.transformed(
            rotatePoint,
            sizeScale,
            rotationDeltaDeg: steps * 90,
          ),
      ],
    );
    if (aspectIdx == 0) return next;
    return next.withAspect(aspectIdx, imageSize);
  }

  /// قلب أفقي: الصورة تنعكس، والقص والتعليقات تنعكس إحداثياتهما
  /// لتبقى ملتصقة بالمحتوى، أما النص نفسه فيبقى مقروءًا لا معكوسًا.
  PhotoEditState flipped() => copyWith(
        flip: !flip,
        crop:
            Rect.fromLTRB(1 - crop.right, crop.top, 1 - crop.left, crop.bottom),
        annotations: [
          for (final a in annotations)
            a.transformed(
              (p) => Offset(1 - p.dx, p.dy),
              1,
              mirrorRotation: true,
            ),
        ],
      );

  /// إضافة تعليق صالح؛ غير الصالح (نص فارغ/تمويه ضئيل) لا يغيّر شيئًا.
  PhotoEditState withAnnotation(PhotoAnnotation a) =>
      a.isValid ? copyWith(annotations: [...annotations, a]) : this;

  PhotoEditState replaceAnnotation(int index, PhotoAnnotation a) {
    if (index < 0 || index >= annotations.length || !a.isValid) return this;
    final next = [...annotations];
    next[index] = a;
    return copyWith(annotations: next);
  }

  PhotoEditState removeAnnotation(int index) {
    if (index < 0 || index >= annotations.length) return this;
    return copyWith(annotations: [...annotations]..removeAt(index));
  }

  PhotoEditState withoutAnnotations() =>
      annotations.isEmpty ? this : copyWith(annotations: const []);

  @override
  bool operator ==(Object other) =>
      other is PhotoEditState &&
      other.quarter == quarter &&
      other.angleDeg == angleDeg &&
      other.flip == flip &&
      other.crop == crop &&
      other.aspectIdx == aspectIdx &&
      other.brightness == brightness &&
      other.contrast == contrast &&
      other.saturation == saturation &&
      other.warmth == warmth &&
      other.filterIdx == filterIdx &&
      other.filterStrength == filterStrength &&
      _annotationsEqual(other.annotations, annotations);

  @override
  int get hashCode => Object.hash(
        quarter,
        angleDeg,
        flip,
        crop,
        aspectIdx,
        brightness,
        contrast,
        saturation,
        warmth,
        filterIdx,
        filterStrength,
        Object.hashAll(annotations),
      );
}

bool _annotationsEqual(List<PhotoAnnotation> a, List<PhotoAnnotation> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// قيم تحسين تلقائي من إحصاءات الصورة الفعلية: متوسط الإضاءة
/// وانحرافها وتلوّنها (0..1)، لا إعداد ثابت يُسمى تلقائيًا كذبًا.
({double brightness, double contrast, double saturation}) autoEnhanceValues({
  required double meanLuminance,
  required double luminanceStdDev,
  required double colorfulness,
}) {
  final brightness =
      ((0.52 - meanLuminance) * 0.45).clamp(-0.18, 0.18).toDouble();
  final contrast = luminanceStdDev <= 0.01
      ? 1.12
      : (0.24 / luminanceStdDev).clamp(0.88, 1.28).toDouble();
  final saturation = (1.18 - colorfulness * 0.35).clamp(0.92, 1.22).toDouble();
  return (
    brightness: brightness,
    contrast: contrast,
    saturation: saturation,
  );
}

/// التصاق المنزلق بمحايده قربَه، حتى يعود «غير معدَّل» فعلًا بدل
/// بقاء الحالة متسخة بفارق كسري لا يُرى.
double snapNeutral(double value, double neutral, double epsilon) =>
    (value - neutral).abs() <= epsilon ? neutral : value;

// ───────────── سجل التراجع/الإعادة ─────────────

/// لقطات حالة: كل إجراء منفصل (أو نهاية سحب) لقطة واحدة. الالتزام
/// بحالة مطابقة للحالية لا يضيف شيئًا، وأي التزام جديد يمحو ذيل
/// الإعادة، والسقف يحمي الذاكرة في جلسات طويلة.
class PhotoEditHistory {
  PhotoEditHistory([PhotoEditState start = PhotoEditState.initial])
      : _states = [start];

  static const int maxStates = 50;

  final List<PhotoEditState> _states;
  int _index = 0;

  PhotoEditState get current => _states[_index];
  bool get canUndo => _index > 0;
  bool get canRedo => _index < _states.length - 1;
  int get length => _states.length;

  void commit(PhotoEditState next) {
    if (next == current) return;
    _states.removeRange(_index + 1, _states.length);
    _states.add(next);
    _index++;
    while (_states.length > maxStates) {
      _states.removeAt(0);
      _index--;
    }
  }

  PhotoEditState? undo() => canUndo ? _states[--_index] : null;
  PhotoEditState? redo() => canRedo ? _states[++_index] : null;
}

// ───────────── هندسة القص (ببكسل العرض) ─────────────

double _minCropSide(Size bounds) => math.min(48.0, bounds.shortestSide / 3);

/// تحجيم مستطيل القص من مقبض (hx, hy ∈ -1/0/1). مع نسبة ثابتة كان
/// أي سحب يخرج عن الإطار يُرفض كليًا فيعلق المقبض؛ الآن يُقلَّص
/// المستطيل لأكبر حجم يناسب الإطار مع بقاء النسبة والمرساة.
Rect resizeCropRect(
  Rect r,
  int hx,
  int hy,
  Offset d,
  Size bounds,
  double? ratio,
) {
  final minS = _minCropSide(bounds);
  double l = r.left, t = r.top, rt = r.right, bt = r.bottom;
  if (hx == -1) {
    l = (l + d.dx).clamp(0.0, math.max(0.0, rt - minS)).toDouble();
  }
  if (hx == 1) {
    rt = (rt + d.dx)
        .clamp(math.min(bounds.width, l + minS), bounds.width)
        .toDouble();
  }
  if (hy == -1) {
    t = (t + d.dy).clamp(0.0, math.max(0.0, bt - minS)).toDouble();
  }
  if (hy == 1) {
    bt = (bt + d.dy)
        .clamp(math.min(bounds.height, t + minS), bounds.height)
        .toDouble();
  }
  if (ratio == null) return Rect.fromLTRB(l, t, rt, bt);

  double w = rt - l, h = bt - t;
  // المرساة: الحافة/المركز الذي لا يتحرك أثناء التحجيم.
  final anchorX = hx == -1 ? r.right : (hx == 1 ? r.left : r.center.dx);
  final anchorY = hy == -1 ? r.bottom : (hy == 1 ? r.top : r.center.dy);
  if (hy == 0) {
    h = w / ratio;
  } else if (hx == 0) {
    w = h * ratio;
  } else {
    // مقبض ركن: المحوران يقودان معًا؛ تجاهل العمودي كان يعلّق السحب
    // الرأسي. للخارج يفوز الأكبر، وللداخل يفوز الأصغر.
    final outward = hx * d.dx + hy * d.dy > 0;
    final fromHeight = h * ratio;
    w = outward ? math.max(w, fromHeight) : math.min(w, fromHeight);
    h = w / ratio;
  }
  // أكبر تصغير موحّد يُبقي المستطيل داخل الإطار حول مرساته.
  double availW, availH;
  if (hx == -1) {
    availW = anchorX;
  } else if (hx == 1) {
    availW = bounds.width - anchorX;
  } else {
    availW = 2 * math.min(anchorX, bounds.width - anchorX);
  }
  if (hy == -1) {
    availH = anchorY;
  } else if (hy == 1) {
    availH = bounds.height - anchorY;
  } else {
    availH = 2 * math.min(anchorY, bounds.height - anchorY);
  }
  final scale = math.min(1.0, math.min(availW / w, availH / h));
  if (scale <= 0) return r;
  w *= scale;
  h *= scale;
  // حد أدنى يحترم النسبة: يُثبَّت عنده بدل رفض السحب كليًا وعلوق
  // المقبض عند الحجم القديم. إن ضاق المتاح عن الحد فالمتاح هو السقف.
  final minW = math.max(minS, minS * ratio);
  if (w < minW) {
    w = math.min(minW, availW);
    h = w / ratio;
    if (h > availH) {
      h = availH;
      w = h * ratio;
    }
  }
  l = hx == -1 ? anchorX - w : (hx == 1 ? anchorX : anchorX - w / 2);
  t = hy == -1 ? anchorY - h : (hy == 1 ? anchorY : anchorY - h / 2);
  return Rect.fromLTRB(l, t, l + w, t + h);
}

/// تحريك مستطيل القص داخل حدوده دون تغيير حجمه.
Rect moveCropRect(Rect r, Offset d, Size bounds) {
  final nl = (r.left + d.dx)
      .clamp(0.0, math.max(0.0, bounds.width - r.width))
      .toDouble();
  final nt = (r.top + d.dy)
      .clamp(0.0, math.max(0.0, bounds.height - r.height))
      .toDouble();
  return Rect.fromLTWH(nl, nt, r.width, r.height);
}

// ───────────── خطة الحفظ الصادقة ─────────────

/// ما سيحدث فعلًا عند الحفظ، محسوبًا قبل التنفيذ حتى تُقال الحقيقة
/// للمستخدم قبلها لا بعدها:
/// - الحفظ دائمًا نسخة جديدة؛ الأصل لا يُمسّ أبدًا (لا كتابة فوقه:
///   MediaStore لا يضمن استبدالًا آمنًا، وفقدان الأصل لا يُعوَّض).
/// - إعادة الترميز تنزع EXIF/GPS وكل البيانات الوصفية — خصوصية
///   جيدة لكنها تُقال صراحة، اتساقًا مع المشاركة الآمنة في العارض.
/// - PNG يبقى PNG (شفافيته محفوظة)؛ غيره JPEG، فالصيغ الشفافة
///   الأخرى (WebP/GIF) تُسطَّح على أبيض لا أسود صامت.
/// - الصور الأكبر من سقف فك الترميز تُحفظ أصغر من الأصل، ويُقال ذلك.
class PhotoSavePlan {
  final String extension; // 'png' أو 'jpg'
  final bool formatChanged;
  final bool flattenOnWhite;
  final bool downscaled;
  final bool needsNoChangeConfirm;

  const PhotoSavePlan({
    required this.extension,
    required this.formatChanged,
    required this.flattenOnWhite,
    required this.downscaled,
    required this.needsNoChangeConfirm,
  });

  factory PhotoSavePlan.forSave({
    required String sourcePath,
    required bool dirty,
    required Size originalSize,
    required int maxSide,
  }) {
    final lower = sourcePath.toLowerCase();
    final isPng = lower.endsWith('.png');
    final isJpeg = lower.endsWith('.jpg') || lower.endsWith('.jpeg');
    return PhotoSavePlan(
      extension: isPng ? 'png' : 'jpg',
      formatChanged: !isPng && !isJpeg,
      flattenOnWhite: !isPng,
      downscaled: math.max(originalSize.width, originalSize.height) > maxSide,
      needsNoChangeConfirm: !dirty,
    );
  }
}

/// أصغر تكبير موحّد يغطي الإطار كاملًا بعد تدوير دقيق بزاوية
/// [angleDeg]، بلا زوايا فارغة: ركن الإطار بعد التدوير العكسي يجب
/// أن يبقى داخل المستطيل المُكبَّر على المحورين معًا، فيلزم
/// cos+(h/w)·sin وcos+(w/h)·sin، ويؤخذ الأكبر.
double fineAngleCoverScale(Size frame, double angleDeg) {
  if (frame.width <= 0 || frame.height <= 0) return 1;
  final th = angleDeg.abs() * math.pi / 180.0;
  final c = math.cos(th);
  final sn = math.sin(th);
  return math.max(
    c + (frame.height / frame.width) * sn,
    c + (frame.width / frame.height) * sn,
  );
}

/// مستطيل القص ببكسل الإطار، مقربًا ومحصورًا داخله، وحجم الإخراج.
({Rect cropPx, int width, int height}) cropPixels(
  PhotoEditState state,
  Size imageSize,
) {
  final f = state.frameSize(imageSize);
  final crop = Rect.fromLTRB(
    (state.crop.left * f.width).roundToDouble().clamp(0, f.width).toDouble(),
    (state.crop.top * f.height).roundToDouble().clamp(0, f.height).toDouble(),
    (state.crop.right * f.width).roundToDouble().clamp(0, f.width).toDouble(),
    (state.crop.bottom * f.height)
        .roundToDouble()
        .clamp(0, f.height)
        .toDouble(),
  );
  return (
    cropPx: crop,
    width: math.max(1, crop.width.round()),
    height: math.max(1, crop.height.round()),
  );
}
