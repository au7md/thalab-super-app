part of 'photo_editor_logic.dart';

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
