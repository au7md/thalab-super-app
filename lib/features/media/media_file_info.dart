// منطق نقي لعارض الوسائط: تنسيق معلومات الملف، وكشف بيانات الموقع في
// EXIF، وإنتاج نسخة مشاركة آمنة من الصورة بلا بيانات وصفية.
//
// المشاركة الآمنة تعيد ترميز الصورة بحزمة image الموجودة أصلًا في
// التطبيق (لا حزم جديدة): فكّ الترميز ثم مسح EXIF والنصوص المضمّنة
// وملف الألوان صراحةً ثم إعادة الترميز — لأن مرمّز JPEG في الحزمة
// يكتب EXIF إن وُجد في الصورة المفكوكة، ومرمّز PNG يكتب النصوص وICC،
// فمجرد إعادة الترميز دون المسح لا تكفي. اتجاه الصورة يُثبَّت في
// البكسلات (bakeOrientation) قبل مسح EXIF حتى لا تظهر مائلة عند
// المستقبِل. الفيديو خارج النطاق: لا أداة في الاعتماديات الحالية
// تستطيع إعادة ترميزه أو نزع بياناته، فلا ندّعي ذلك في الواجهة.

import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../core/image_guard.dart';
import '../../core/error_log.dart';

/// نتيجة تجهيز نسخة آمنة: البايتات وامتدادها ونوعها.
class SafeShareImage {
  final Uint8List bytes;
  final String extension; // jpg أو png
  final String mimeType;
  const SafeShareImage(this.bytes, this.extension, this.mimeType);
}

/// أقصى عدد بكسلات نعيد ترميزه: فوقه يصبح فكّ الترميز عبئ ذاكرة
/// خطيرًا على أجهزة ضعيفة، فنرفض بدل أن ننهار أو نشارك الأصل صامتًا.
const int kSafeShareMaxPixels = 60000000; // 60MP

/// أقصى حجم ملف نجلب بايتاته للنسخة الآمنة: فوقه تجتمع نسخ
/// الأصل والمفكوك والمعاد ترميزه في الذاكرة دفعة واحدة. يُفحص
/// من البيانات الوصفية (حجم الملف) قبل جلب أي بايت (GAL-10).
const int kSafeShareMaxBytes = 64 * 1024 * 1024; // 64MiB

/// سبب منع المشاركة الآمنة قبل جلب البايتات، أو [none].
enum SafeShareBlock { none, tooLarge, animated }

/// نتيجة الفحص المسبق: المنع إن وُجد، وهل الصيغة لا تفكّها حزمة
/// image (HEIC/HEIF/AVIF) فتحتاج فكًّا نظاميًا (JPEG من النظام)
/// قبل نزع البيانات — بلا ذلك كانت تفشل صامتة كـ«تعذّر التجهيز».
class SafeSharePreflight {
  final SafeShareBlock block;
  final bool needsSystemDecode;
  const SafeSharePreflight(this.block, {this.needsSystemDecode = false});
}

const _systemDecodeMimes = {'image/heic', 'image/heif', 'image/avif'};
const _systemDecodeExts = {'.heic', '.heif', '.avif'};

/// فحص المشاركة الآمنة من البيانات الوصفية وحدها (الأبعاد وحجم
/// الملف والنوع والاسم) قبل جلب البايتات كاملة: سقف البكسلات
/// والحجم والحركة يُحسم هنا، فلا تُحمَّل صورة عملاقة ثم تُرفض.
/// حجم مجهول (null/صفر) لا يرفض وحده — يُعاد فحص طول الملف
/// الفعلي قبل قراءته في مسار المشاركة.
SafeSharePreflight safeSharePreflight({
  required int width,
  required int height,
  int? fileSizeBytes,
  String? mimeType,
  String? title,
}) {
  final mime = mimeType?.split(';').first.trim().toLowerCase();
  final name = (title ?? '').toLowerCase();
  if (mime == 'image/gif' || isAnimatedImageName(title)) {
    return const SafeSharePreflight(SafeShareBlock.animated);
  }
  if (width > 32768 ||
      height > 32768 ||
      (width > 0 && height > 0 && width * height > kSafeShareMaxPixels) ||
      (fileSizeBytes != null && fileSizeBytes > kSafeShareMaxBytes)) {
    return const SafeSharePreflight(SafeShareBlock.tooLarge);
  }
  final needsSystemDecode =
      _systemDecodeMimes.contains(mime) || _systemDecodeExts.any(name.endsWith);
  return SafeSharePreflight(
    SafeShareBlock.none,
    needsSystemDecode: needsSystemDecode,
  );
}

/// هل بايتات WebP متحركة؟ وجود chunk باسم ANIM في حاوية RIFF.
/// إعادة ترميزها تسطّحها لإطار واحد، فتُرفض كـGIF تمامًا —
/// والفحص على الترويسة فقط بلا فكّ بكسلات.
bool webpIsAnimated(Uint8List bytes) {
  if (bytes.length < 20) return false;
  bool tagAt(int offset, String tag) {
    for (var i = 0; i < 4; i++) {
      if (bytes[offset + i] != tag.codeUnitAt(i)) return false;
    }
    return true;
  }

  if (!tagAt(0, 'RIFF') || !tagAt(8, 'WEBP')) return false;
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    if (tagAt(offset, 'ANIM')) return true;
    final size =
        bytes[offset + 4] |
        (bytes[offset + 5] << 8) |
        (bytes[offset + 6] << 16) |
        (bytes[offset + 7] << 24);
    // chunks مبطّنة لحد زوجي؛ وحجم فاسد يوقف المسح بدل تجاوز الحدود.
    if (size < 0) return false;
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  return false;
}

/// هل الاسم يشير لصورة متحركة (GIF)؟ إعادة ترميزها تُسطّحها لإطار
/// واحد، فالمشاركة الآمنة لا تُعرض لها أصلًا.
bool isAnimatedImageName(String? name) {
  if (name == null) return false;
  final lower = name.toLowerCase();
  return lower.endsWith('.gif');
}

/// هل تحمل بايتات JPEG إحداثيات موقع في EXIF؟ يقرأ الترويسات فقط
/// (decodeJpgExif) فلا يفكّ البكسلات. نتيجة false تعني «لم نجد» لا
/// «مضمون الخلو» — فقد تكون البيانات أبعد من الجزء المقروء.
bool jpegHasGps(Uint8List bytes) {
  try {
    final exif = img.decodeJpgExif(bytes);
    if (exif == null) return false;
    final gps = exif.gpsIfd;
    // 0x0002 = GPSLatitude، 0x0004 = GPSLongitude
    return gps.containsKey(0x0002) || gps.containsKey(0x0004);
  } catch (e) {
    ErrorLog.instance.record(
      'media: EXIF GPS probe failed',
      StackTrace.current,
      kind: 'media',
      where: 'media:exif-gps-probe',
      errorType: '${e.runtimeType}',
    );
    return false;
  }
}

/// كشف GPS من ترويسة الصورة أيًّا كانت صيغتها القابلة للقراءة هنا:
/// JPEG عبر [jpegHasGps]، وPNG من chunk ‏eXIf، وWebP من chunk
/// ‏EXIF — وكلاهما TIFF يُقرأ منه مؤشر GPS (0x8825) ثم وسما
/// العرض/الطول. قبل GAL-10 كان الكشف JPEG فقط، فصورة PNG/WebP
/// بموقع تمرّ بلا تحذير. false تعني «لم نجد» لا «مضمون الخلو»
/// (HEIC مثلًا لا تُقرأ ترويسته هنا، والمشاركة الآمنة تنزع بياناته
/// عبر الفك النظامي وإعادة الترميز على أي حال).
bool imageHeadHasGps(Uint8List bytes) {
  if (jpegHasGps(bytes)) return true;
  final tiff = _pngExifTiff(bytes) ?? _webpExifTiff(bytes);
  return tiff != null && _tiffHasGps(tiff);
}

Uint8List? _pngExifTiff(Uint8List bytes) {
  const signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (bytes.length < 8) return null;
  for (var i = 0; i < 8; i++) {
    if (bytes[i] != signature[i]) return null;
  }
  var offset = 8;
  while (offset + 8 <= bytes.length) {
    final size =
        (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
    if (size < 0 || offset + 8 + size > bytes.length) return null;
    final type = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
    if (type == 'eXIf') {
      return Uint8List.sublistView(bytes, offset + 8, offset + 8 + size);
    }
    if (type == 'IEND') return null;
    offset += 8 + size + 4; // + CRC
  }
  return null;
}

Uint8List? _webpExifTiff(Uint8List bytes) {
  if (bytes.length < 20) return null;
  bool tagAt(int offset, String tag) {
    for (var i = 0; i < 4; i++) {
      if (bytes[offset + i] != tag.codeUnitAt(i)) return false;
    }
    return true;
  }

  if (!tagAt(0, 'RIFF') || !tagAt(8, 'WEBP')) return null;
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final size =
        bytes[offset + 4] |
        (bytes[offset + 5] << 8) |
        (bytes[offset + 6] << 16) |
        (bytes[offset + 7] << 24);
    if (size < 0 || offset + 8 + size > bytes.length) return null;
    if (tagAt(offset, 'EXIF')) {
      return Uint8List.sublistView(bytes, offset + 8, offset + 8 + size);
    }
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  return null;
}

/// قراءة TIFF دنيا: تتبع مؤشر GPS في IFD0 ثم وسوم العرض/الطول
/// في GPS IFD. أي خلل بنيوي يرجع false بلا استثناء.
bool _tiffHasGps(Uint8List tiff) {
  try {
    if (tiff.length < 8) return false;
    final data = ByteData.sublistView(tiff);
    final Endian endian;
    if (tiff[0] == 0x49 && tiff[1] == 0x49) {
      endian = Endian.little;
    } else if (tiff[0] == 0x4d && tiff[1] == 0x4d) {
      endian = Endian.big;
    } else {
      return false;
    }
    if (data.getUint16(2, endian) != 42) return false;

    int? gpsIfdOffset;
    var ifdOffset = data.getUint32(4, endian);
    // IFD0 ثم التالي إن وُجد، بحدّ صغير ضد حلقات فاسدة.
    for (var hop = 0; hop < 4 && ifdOffset != 0; hop++) {
      if (ifdOffset + 2 > tiff.length) return false;
      final count = data.getUint16(ifdOffset, endian);
      for (var i = 0; i < count; i++) {
        final entry = ifdOffset + 2 + i * 12;
        if (entry + 12 > tiff.length) return false;
        if (data.getUint16(entry, endian) == 0x8825) {
          gpsIfdOffset = data.getUint32(entry + 8, endian);
        }
      }
      final nextAt = ifdOffset + 2 + count * 12;
      if (nextAt + 4 > tiff.length) break;
      ifdOffset = data.getUint32(nextAt, endian);
    }
    if (gpsIfdOffset == null || gpsIfdOffset + 2 > tiff.length) return false;
    final gpsCount = data.getUint16(gpsIfdOffset, endian);
    for (var i = 0; i < gpsCount; i++) {
      final entry = gpsIfdOffset + 2 + i * 12;
      if (entry + 12 > tiff.length) return false;
      final tag = data.getUint16(entry, endian);
      if (tag == 0x0002 || tag == 0x0004) return true;
    }
    return false;
  } catch (e) {
    ErrorLog.instance.record(
      'media: TIFF GPS probe failed',
      StackTrace.current,
      kind: 'media',
      where: 'media:tiff-gps-probe',
      errorType: '${e.runtimeType}',
    );
    return false;
  }
}

/// ينتج نسخة من الصورة بلا EXIF/موقع/نصوص مضمّنة، أو null إن تعذّر
/// فكّها أو تجاوزت حد البكسلات. PNG (أو أي صورة بشفافية) تبقى PNG
/// حتى لا تضيع الشفافية، وغيرها JPEG بجودة 92.
SafeShareImage? stripImageMetadata(Uint8List bytes) {
  // دفاع أخير لو وصلت بايتات فوق السقف رغم الفحص المسبق،
  // وWebP المتحرك يُرفض بدل تسطيحه صامتًا (GAL-10).
  if (bytes.length > kSafeShareMaxBytes) return null;
  if (webpIsAnimated(bytes)) return null;
  // حد البكسلات من الترويسة قبل الفك: فحص ما بعد الفك متأخر،
  // لأن التخصيص العملاق يكون قد حدث فعلًا.
  if (!imageWithinPixelBudget(bytes, maxPixels: kSafeShareMaxPixels)) {
    return null;
  }
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (e) {
    ErrorLog.instance.record(
      'media: image decode failed',
      StackTrace.current,
      kind: 'media',
      where: 'media:file-info-decode',
      errorType: '${e.runtimeType}',
    );
    return null;
  }
  if (decoded == null) return null;
  if (decoded.width * decoded.height > kSafeShareMaxPixels) return null;

  final format = img.findFormatForData(bytes);
  final oriented = img.bakeOrientation(decoded);
  // المسح الصريح: المرمّزات تكتب هذه البيانات إن بقيت في الصورة.
  oriented.exif = img.ExifData();
  oriented.textData = null;
  oriented.iccProfile = null;

  final keepPng = format == img.ImageFormat.png || oriented.numChannels == 4;
  try {
    if (keepPng) {
      return SafeShareImage(
        Uint8List.fromList(img.encodePng(oriented)),
        'png',
        'image/png',
      );
    }
    return SafeShareImage(
      Uint8List.fromList(img.encodeJpg(oriented, quality: 92)),
      'jpg',
      'image/jpeg',
    );
  } catch (e) {
    ErrorLog.instance.record(
      'media: image resize failed',
      StackTrace.current,
      kind: 'media',
      where: 'media:file-info-resize',
      errorType: '${e.runtimeType}',
    );
    return null;
  }
}

/// مدخل compute: بايتات فقط حتى يصلح للعزل (isolate).
SafeShareImage? stripImageMetadataIsolate(Uint8List bytes) =>
    stripImageMetadata(bytes);

/// اسم ملف النسخة الآمنة: الاسم الأصلي منظّفًا من رموز المسارات مع
/// لاحقة _safe وامتداد النسخة الفعلي (قد يختلف عن الأصل، كـHEIC→JPG).
String safeShareFileName(String? originalName, String extension) {
  var base = (originalName ?? '').trim();
  final dot = base.lastIndexOf('.');
  if (dot > 0) base = base.substring(0, dot);
  base = base.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
  base = base.replaceAll(RegExp(r'^[_.]+|[_.]+$'), '');
  // قص الأساس لحد آمن قبل _safe والامتداد: اسم أصلي طويل
  // كان يتجاوز حد 255 بايت لاسم الملف فيفشل إنشاء النسخة
  // الآمنة. 80 حرفًا يبقي الاسم الكلي بعيدًا عن الحد حتى
  // مع حروف متعددة البايتات.
  if (base.length > 80) {
    base = base.substring(0, 80).replaceAll(RegExp(r'[_.]+$'), '');
  }
  if (base.isEmpty) base = 'thalab_image';
  return '${base}_safe.$extension';
}

/// تنسيق حجم ملف بوحدات يمرّرها المستدعي من التوطين
/// [بايت، كيلوبايت، ميجابايت، جيجابايت]. الأعداد الصحيحة بلا كسور،
/// وما دون 10 بوحدة أكبر برقم عشري واحد، وغيره بلا كسور.
String formatMediaBytes(int bytes, List<String> units) {
  if (bytes < 0) bytes = 0;
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final text = unit == 0
      ? '${value.round()}'
      : value < 10
      ? value.toStringAsFixed(1)
      : '${value.round()}';
  return '$text ${units[unit]}';
}

/// مدة بصيغة m:ss أو h:mm:ss (لا «3725 ثانية»).
String formatMediaDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$ss';
  return '$m:$ss';
}

/// نسبة أبعاد مختزلة «4:3» إن كانت بسيطة، وإلا null (لا نعرض
/// «4032:3024» ولا نسبًا غريبة كـ«117:83»).
String? aspectRatioLabel(int width, int height) {
  if (width <= 0 || height <= 0) return null;
  final g = _gcd(width, height);
  final w = width ~/ g;
  final h = height ~/ g;
  if (w > 32 || h > 32) return null;
  return '$w:$h';
}

/// ميجابكسل برقم عشري واحد إن بلغت 0.1، وإلا null.
String? megapixelsLabel(int width, int height) {
  if (width <= 0 || height <= 0) return null;
  final mp = width * height / 1000000;
  if (mp < 0.1) return null;
  return '${mp.toStringAsFixed(1)} MP';
}

int _gcd(int a, int b) {
  while (b != 0) {
    final t = b;
    b = a % b;
    a = t;
  }
  return a;
}
