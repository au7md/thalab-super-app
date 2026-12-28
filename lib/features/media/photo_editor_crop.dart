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

// ───────────── سقف ذاكرة فك الترميز (GAL-07) ─────────────

/// سقفا فك ترميز الصورة للتحرير: أطول ضلع، ومجموع البكسلات.
/// سقف الضلع وحده يترك مربعة 4096×4096 = 16.8MP (~67MB RGBA)
/// وذروة الحفظ تنسخها مرات؛ سقف البكسلات يحدّ الذروة كلها.
/// 12MP يبقي صورة الهاتف المعتادة (4000×3000) كما هي بلا تصغير،
/// وما تجاوز السقفين يُصغَّر ويُعلن ذلك في خطة الحفظ أدناه.
const int photoEditorMaxSide = 4096;
const int photoEditorMaxPixels = 12000000;

/// أبعاد فك الترميز الفعلية لصورة [width]×[height]: تصغير موحّد
/// يحفظ النسبة ولا يتجاوز أي سقف، ولا تكبير أبدًا. التقريب لأسفل
/// يضمن بقاء الناتج داخل السقفين حرفيًا.
({int width, int height, bool downscaled}) editorDecodeTarget(
  int width,
  int height, {
  int maxSide = photoEditorMaxSide,
  int maxPixels = photoEditorMaxPixels,
}) {
  if (width <= 0 || height <= 0) {
    return (width: width, height: height, downscaled: false);
  }
  final scale = math.min(
    1.0,
    math.min(
      maxSide / math.max(width, height),
      math.sqrt(maxPixels / (width * height)),
    ),
  );
  if (scale >= 1.0) {
    return (width: width, height: height, downscaled: false);
  }
  return (
    width: math.max(1, (width * scale).floor()),
    height: math.max(1, (height * scale).floor()),
    downscaled: true,
  );
}

// ───────────── خطة الحفظ الصادقة ─────────────

/// سمات في الأصل تضيع عند إعادة الترميز من البكسلات وحدها:
/// حركة (الناتج إطار ثابت)، شفافية (تُسطَّح إن لم يكن الناتج PNG)،
/// وبيانات وصفية EXIF/GPS (نزعها مقصود للخصوصية، لكنه يُقال).
class PhotoSourceTraits {
  final bool hasMetadata;
  final bool isAnimated;
  final bool hasTransparency;

  const PhotoSourceTraits({
    this.hasMetadata = false,
    this.isAnimated = false,
    this.hasTransparency = false,
  });

  PhotoSourceTraits copyWith({
    bool? hasMetadata,
    bool? isAnimated,
    bool? hasTransparency,
  }) => PhotoSourceTraits(
    hasMetadata: hasMetadata ?? this.hasMetadata,
    isAnimated: isAnimated ?? this.isAnimated,
    hasTransparency: hasTransparency ?? this.hasTransparency,
  );
}

/// فحص ترويسة فقط (أول 512KB كحد أقصى، بلا فك بكسلات) لسمات الأصل
/// التي ستضيع في الحفظ. نتيجة false تعني «لم نجد» لا «مضمون الخلو»:
/// بيانات أبعد من الحد أو في صيغة لا نفحصها لا تظهر هنا، لكن تغيّر
/// الصيغة نفسه (HEIC/WebP/GIF...) ما يزال يفرض التحذير في الخطة.
/// الحركة تُستكمل في الشاشة بعدد إطارات فك الترميز الفعلي.
PhotoSourceTraits probePhotoSourceTraits(List<int> bytes) {
  final limit = math.min(bytes.length, 512 * 1024);
  bool asciiAt(int offset, String s) {
    if (offset < 0 || offset + s.length > limit) return false;
    for (var i = 0; i < s.length; i++) {
      if (bytes[offset + i] != s.codeUnitAt(i)) return false;
    }
    return true;
  }

  int u32be(int o) =>
      (bytes[o] << 24) |
      (bytes[o + 1] << 16) |
      (bytes[o + 2] << 8) |
      bytes[o + 3];
  int u32le(int o) =>
      bytes[o] |
      (bytes[o + 1] << 8) |
      (bytes[o + 2] << 16) |
      (bytes[o + 3] << 24);

  var metadata = false;
  var animated = false;
  var transparency = false;

  if (limit >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
    // JPEG: مسح مقاطع الترويسة حتى SOS؛ APP1 بـExif/XMP بيانات وصفية.
    var o = 2;
    while (o + 4 <= limit) {
      if (bytes[o] != 0xFF) break;
      var marker = bytes[o + 1];
      while (marker == 0xFF && o + 2 < limit) {
        o++;
        marker = bytes[o + 1];
      }
      if (marker == 0xDA || marker == 0xD9) break; // SOS/EOI
      if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD8)) {
        o += 2; // علامات بلا طول
        continue;
      }
      final length = (bytes[o + 2] << 8) | bytes[o + 3];
      if (length < 2) break;
      if (marker == 0xE1 &&
          (asciiAt(o + 4, 'Exif\x00\x00') ||
              asciiAt(o + 4, 'http://ns.adobe.com/xap/1.0/'))) {
        metadata = true;
      }
      o += 2 + length;
    }
  } else if (asciiAt(0, '\x89PNG\r\n\x1a\n')) {
    var o = 8;
    while (o + 8 <= limit) {
      final length = u32be(o);
      if (length < 0) break;
      if (asciiAt(o + 4, 'IHDR') && o + 8 + 10 <= limit) {
        final colorType = bytes[o + 8 + 9];
        if (colorType == 4 || colorType == 6) transparency = true;
      } else if (asciiAt(o + 4, 'tRNS')) {
        transparency = true;
      } else if (asciiAt(o + 4, 'acTL')) {
        animated = true;
      } else if (asciiAt(o + 4, 'eXIf')) {
        metadata = true;
      } else if (asciiAt(o + 4, 'IEND')) {
        break;
      }
      if (length > limit) break;
      o += 12 + length; // طول+نوع+بيانات+CRC
    }
  } else if (asciiAt(0, 'GIF87a') || asciiAt(0, 'GIF89a')) {
    // تحليل كتل GIF فعليًا (لا مسح بايتات مضغوطة): امتدادات وصور.
    if (limit >= 13) {
      var o = 13;
      final packed = bytes[10];
      if (packed & 0x80 != 0) o += 3 * (1 << ((packed & 0x07) + 1));
      var frames = 0;
      int skipSubBlocks(int start) {
        var p = start;
        while (p < limit) {
          final size = bytes[p];
          p++;
          if (size == 0) break;
          p += size;
        }
        return p;
      }

      while (o < limit) {
        final introducer = bytes[o];
        if (introducer == 0x3B) break;
        if (introducer == 0x21 && o + 2 < limit) {
          final label = bytes[o + 1];
          if (label == 0xF9 && o + 4 < limit && bytes[o + 3] & 0x01 != 0) {
            transparency = true; // علم الشفافية في GCE
          }
          if (label == 0xFF && asciiAt(o + 2, '\x0BNETSCAPE2.0')) {
            animated = true;
          }
          o = skipSubBlocks(o + 2);
        } else if (introducer == 0x2C && o + 10 <= limit) {
          frames++;
          final imagePacked = bytes[o + 9];
          o += 10;
          if (imagePacked & 0x80 != 0) {
            o += 3 * (1 << ((imagePacked & 0x07) + 1));
          }
          o++; // الحد الأدنى لحجم رمز LZW
          o = skipSubBlocks(o);
        } else {
          break;
        }
      }
      if (frames > 1) animated = true;
    }
  } else if (asciiAt(0, 'RIFF') && asciiAt(8, 'WEBP')) {
    var o = 12;
    while (o + 8 <= limit) {
      final length = u32le(o + 4);
      if (length < 0) break;
      if (asciiAt(o, 'VP8X') && o + 9 <= limit) {
        final flags = bytes[o + 8];
        if (flags & 0x02 != 0) animated = true;
        if (flags & 0x10 != 0) transparency = true;
        if (flags & 0x0C != 0) metadata = true; // EXIF أو XMP
      } else if (asciiAt(o, 'ANIM')) {
        animated = true;
      } else if (asciiAt(o, 'ALPH')) {
        transparency = true;
      } else if (asciiAt(o, 'EXIF') || asciiAt(o, 'XMP ')) {
        metadata = true;
      } else if (asciiAt(o, 'VP8L') &&
          o + 13 <= limit &&
          bytes[o + 8] == 0x2F &&
          bytes[o + 12] & 0x10 != 0) {
        transparency = true; // بت ألفا في ترويسة VP8L
      }
      o += 8 + length + (length.isOdd ? 1 : 0);
    }
  } else if (asciiAt(4, 'ftyp')) {
    // HEIF/AVIF: علامة العائلة في ftyp، وعنصر Exif يسبق بيانات الصورة
    // في meta عادة؛ البحث محصور في أول 64KB حتى لا نمسح mdat المضغوط.
    const brands = [
      'heic',
      'heix',
      'hevc',
      'heis',
      'mif1',
      'mif2',
      'msf1',
      'avif',
      'avis',
    ];
    if (brands.any((b) => asciiAt(8, b))) {
      final scanLimit = math.min(limit, 64 * 1024);
      for (var o = 0; o + 4 <= scanLimit; o++) {
        if (asciiAt(o, 'Exif')) {
          metadata = true;
          break;
        }
      }
      if (asciiAt(8, 'avis')) animated = true;
    }
  }

  return PhotoSourceTraits(
    hasMetadata: metadata,
    isAnimated: animated,
    hasTransparency: transparency,
  );
}

/// ما سيحدث فعلًا عند الحفظ، محسوبًا قبل التنفيذ حتى تُقال الحقيقة
/// للمستخدم قبلها لا بعدها:
/// - الحفظ دائمًا نسخة جديدة؛ الأصل لا يُمسّ أبدًا (لا كتابة فوقه:
///   MediaStore لا يضمن استبدالًا آمنًا، وفقدان الأصل لا يُعوَّض).
/// - إعادة الترميز تنزع EXIF/GPS وكل البيانات الوصفية — خصوصية
///   جيدة لكنها تُقال صراحة، اتساقًا مع المشاركة الآمنة في العارض.
/// - PNG يبقى PNG (شفافيته محفوظة)؛ غيره JPEG، فالصيغ الشفافة
///   الأخرى (WebP/GIF) تُسطَّح على أبيض لا أسود صامت.
/// - الحركة تضيع دائمًا: الناتج إطار ثابت واحد.
/// - الصور الأكبر من سقف فك الترميز تُحفظ أصغر من الأصل، ويُقال ذلك.
/// أي فقد فعلي (حركة/تسطيح شفافية/بيانات/تغيّر صيغة) يفرض تحذيرًا
/// صريحًا قبل الحفظ؛ الحفظ العادي بلا فقد لا يُزعَج بحوار.
class PhotoSavePlan {
  final String extension; // 'png' أو 'jpg'
  final bool formatChanged;
  final bool flattenOnWhite;
  final bool downscaled;
  final bool needsNoChangeConfirm;
  final bool losesAnimation;
  final bool flattensTransparency;
  final bool stripsMetadata;

  const PhotoSavePlan({
    required this.extension,
    required this.formatChanged,
    required this.flattenOnWhite,
    required this.downscaled,
    required this.needsNoChangeConfirm,
    this.losesAnimation = false,
    this.flattensTransparency = false,
    this.stripsMetadata = false,
  });

  /// تحذير قبل الحفظ لأي فقد لا رجعة فيه في النسخة (الأصل باقٍ).
  bool get needsLossyConfirm =>
      formatChanged || losesAnimation || flattensTransparency || stripsMetadata;

  factory PhotoSavePlan.forSave({
    required String sourcePath,
    required bool dirty,
    required Size originalSize,
    required int maxSide,
    int maxPixels = photoEditorMaxPixels,
    PhotoSourceTraits traits = const PhotoSourceTraits(),
  }) {
    final lower = sourcePath.toLowerCase();
    final isPng = lower.endsWith('.png');
    final isJpeg = lower.endsWith('.jpg') || lower.endsWith('.jpeg');
    return PhotoSavePlan(
      extension: isPng ? 'png' : 'jpg',
      formatChanged: !isPng && !isJpeg,
      flattenOnWhite: !isPng,
      // التصغير يُعلن عند تجاوز أيٍّ من سقفي فك الترميز، لا الضلع وحده:
      // مربعة داخل سقف الضلع وفوق سقف البكسلات تُحفظ أصغر فعلًا.
      downscaled:
          math.max(originalSize.width, originalSize.height) > maxSide ||
          originalSize.width * originalSize.height > maxPixels,
      needsNoChangeConfirm: !dirty,
      losesAnimation: traits.isAnimated,
      // شفافية PNG محفوظة في PNG؛ غيرها تُسطَّح على أبيض في JPEG.
      flattensTransparency: traits.hasTransparency && !isPng,
      stripsMetadata: traits.hasMetadata,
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
