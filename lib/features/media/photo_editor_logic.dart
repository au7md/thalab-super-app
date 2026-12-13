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

/// عدد الفلاتر الجاهزة (0 = الأصلي). الأسماء في ملفات ARB.
const int photoFilterCount = 8;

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
const int cropAspectCount = 7;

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
  }) => PhotoEditState(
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
  );

  bool get cropIsFull =>
      crop.left <= 0.001 &&
      crop.top <= 0.001 &&
      crop.right >= 0.999 &&
      crop.bottom >= 0.999;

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
    m = multiplyMatrix(filterMatrix(idx), m);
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
    final fa = f.width / f.height;
    final double nw, nh;
    if (r > fa) {
      nw = 1;
      nh = fa / r;
    } else {
      nh = 1;
      nw = r / fa;
    }
    return next.copyWith(
      crop: Rect.fromCenter(
        center: const Offset(0.5, 0.5),
        width: nw,
        height: nh,
      ),
    );
  }

  /// تدوير ربعي مع الحفاظ على منطقة القص: تُبدَّل محاور المستطيل
  /// المُطبَّع بدل مسحه. مع نسبة ثابتة يُعاد توسيط القص بالنسبة
  /// الجديدة لأن المبدَّل يحمل النسبة المعكوسة.
  PhotoEditState rotated(int dir, Size imageSize) {
    var q = (quarter + dir) % 4;
    if (q < 0) q += 4;
    // خطوة مع عقارب الساعة: (x,y) ← (1-y, x)؛ وعكسها: (x,y) ← (y, 1-x).
    final steps = ((dir % 4) + 4) % 4;
    var transposed = crop;
    for (var i = 0; i < steps; i++) {
      transposed = Rect.fromLTRB(
        1 - transposed.bottom,
        transposed.left,
        1 - transposed.top,
        transposed.right,
      );
    }
    final next = copyWith(quarter: q, crop: transposed);
    if (aspectIdx == 0) return next;
    return next.withAspect(aspectIdx, imageSize);
  }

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
      other.filterIdx == filterIdx;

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
  if (w < minS || h < minS) return r;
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

  /// إعادة الترميز تنزع البيانات الوصفية دائمًا.
  bool get stripsMetadata => true;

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
