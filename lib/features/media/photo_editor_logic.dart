// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'dart:math' as math;

// ═════════════════════════════════════════════════════════════════════
// منطق محرر الصور النقي (بلا ويدجتات): مصفوفات الألوان، حالة التعديل،
// سجل التراجع/الإعادة، هندسة القص، وخطة الحفظ الصادقة.
// مستخرج من الشاشة حتى يُختبر مباشرة؛ الشاشة ترسم فقط.
// ═════════════════════════════════════════════════════════════════════

part 'photo_editor_matrices.dart';
part 'photo_editor_annotations.dart';
part 'photo_editor_crop.dart';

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
    filterStrength: (filterStrength ?? this.filterStrength)
        .clamp(0.0, 1.0)
        .toDouble(),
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
          a.transformed(rotatePoint, sizeScale, rotationDeltaDeg: steps * 90),
      ],
    );
    if (aspectIdx == 0) return next;
    return next.withAspect(aspectIdx, imageSize);
  }

  /// قلب أفقي: الصورة تنعكس، والقص والتعليقات تنعكس إحداثياتهما
  /// لتبقى ملتصقة بالمحتوى، أما النص نفسه فيبقى مقروءًا لا معكوسًا.
  PhotoEditState flipped() => copyWith(
    flip: !flip,
    crop: Rect.fromLTRB(1 - crop.right, crop.top, 1 - crop.left, crop.bottom),
    annotations: [
      for (final a in annotations)
        a.transformed((p) => Offset(1 - p.dx, p.dy), 1, mirrorRotation: true),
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
  final brightness = ((0.52 - meanLuminance) * 0.45)
      .clamp(-0.18, 0.18)
      .toDouble();
  final contrast = luminanceStdDev <= 0.01
      ? 1.12
      : (0.24 / luminanceStdDev).clamp(0.88, 1.28).toDouble();
  final saturation = (1.18 - colorfulness * 0.35).clamp(0.92, 1.22).toDouble();
  return (brightness: brightness, contrast: contrast, saturation: saturation);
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
