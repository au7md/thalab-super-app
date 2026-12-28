part of 'photo_editor_logic.dart';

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
  }) : this._(kind: PhotoAnnotationKind.eraser, points: points, width: width);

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
    PhotoAnnotationKind.eraser => points.isNotEmpty && width > 0,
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
  }) => PhotoAnnotation._(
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

/// مسافة دنيا مُطبَّعة بين نقطتي سحب محفوظتين متتاليتين.
const double strokeMinPointDistance = 0.0015;

/// جامع نقاط سحب أثناء الحركة: قائمة واحدة نامية في مكانها، فلا
/// تُنسخ كل النقاط مع كل حدث حركة (كان النسخ O(n²) في السحبة
/// الطويلة)، وما قرب من آخر نقطة محفوظة بأقل من [minDistance]
/// يُسقط فورًا لا عند الإفلات فقط. آخر نقطة خام تُحفظ عند
/// [finish] ولو قربت، فنتيجة التخفيف بعدها هي نفسها نتيجة
/// تخفيف كل النقاط الخام كما كان.
class StrokePointsBuilder {
  StrokePointsBuilder(Offset first, {this.minDistance = strokeMinPointDistance})
    : points = [first],
      _lastSeen = first;

  final double minDistance;

  /// النقاط المحفوظة؛ نفس القائمة بعينها طوال السحبة تنمو في مكانها.
  final List<Offset> points;

  Offset _lastSeen;

  /// يضيف [p] إن بعدت عن آخر محفوظة؛ يرجع هل نمت القائمة فعلًا.
  bool add(Offset p) {
    _lastSeen = p;
    if ((p - points.last).distance < minDistance) return false;
    points.add(p);
    return true;
  }

  /// يختم بآخر نقطة خام رُئيت ولو كانت أقرب من المسافة الدنيا.
  List<Offset> finish() {
    if (_lastSeen != points.last) points.add(_lastSeen);
    return points;
  }
}

/// تخفيف نقاط السحب: إسقاط ما قرب من آخر نقطة محفوظة حتى لا تتضخم
/// الحالة بآلاف النقاط، مع إبقاء أول نقطة وآخرها دائمًا.
List<Offset> simplifyStrokePoints(
  List<Offset> points, {
  double minDistance = strokeMinPointDistance,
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
    textDirection: annotationTextIsRtl(a.text)
        ? TextDirection.rtl
        : TextDirection.ltr,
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
Offset textHandleNorm(PhotoAnnotation a, Size frameSize, {String? fontFamily}) {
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
