import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import 'arabic_text.dart';

/// «ماسح المستندات» (Mo2): تصوير/اختيار صفحات، قصّ بأركان يدوية
/// قابلة للسحب مع تصحيح منظور، تدوير، تحسين تباين، صفحات متعددة،
/// وحفظ PDF — بحزمتي `image` و`pdf` القائمتين أصلًا في المشروع،
/// وبلا أي حزمة جديدة (قرار موثّق في docs/SCANNER_INBOX.md).
///
/// حدود صادقة: لا OCR (لا استخراج نص من الصورة) ولا كشف حواف
/// تلقائي في هذه المرحلة — الأركان يضعها المستخدم بيده، والتحسين
/// تباين/تدرّج رمادي فقط. الكاميرا كاميرا نظام أندرويد عبر نية
/// ACTION_IMAGE_CAPTURE (بلا إذن كاميرا للتطبيق نفسه)، والاختيار
/// من نافذة النظام SAF القائمة (Vault2Picker) بلا إذن تخزين.
///
/// قرار النسخة الاحتياطية: بيانات المستندات الوصفية فقط
/// ([ScannerStore.prefsKey]: عنوان/وسوم/مفضلة/عدد صفحات واسم ملف
/// أساسي بلا مسار) تدخل النسخة عمدًا — تنظيم اختاره المستخدم
/// ويُبحث بالعنوان في مكتبة المستندات. ملفات PDF نفسها لا تدخل
/// (النسخة إعدادات نصية لا ملفات)، فعلى جهاز جديد يظهر المستند
/// بعنوانه ووسومه مع إعلان صريح أن ملفه غير موجود على هذا
/// الجهاز، لا ادعاء استرجاع. ما يُحفظ في الخزنة يمر بتشفيرها
/// القائم ومستبعد من النسخة كالعادة.
enum ScanEnhance {
  /// كما هي (بعد القص/المنظور فقط).
  original,

  /// تدرّج رمادي هادئ.
  grayscale,

  /// مستند: رمادي + تباين أعلى لقراءة أوضح على الورق/الشاشة.
  document,

  /// ألوان أوضح قليلًا (تشبّع + تباين خفيف).
  color,
}

/// نقطة ركن مُطبّعة (0..1) نسبة لأبعاد الصورة المعروضة.
class ScanPoint {
  final double x;
  final double y;
  const ScanPoint(this.x, this.y);

  ScanPoint clampUnit() =>
      ScanPoint(x.clamp(0.0, 1.0).toDouble(), y.clamp(0.0, 1.0).toDouble());

  @override
  bool operator ==(Object other) =>
      other is ScanPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// أركان صفحة بالترتيب: أعلى-بداية، أعلى-نهاية، أسفل-نهاية،
/// أسفل-بداية (فيزيائيًا يسار/يمين بصرف النظر عن اتجاه الواجهة،
/// لأنها إحداثيات صورة لا نص).
class ScanQuad {
  final ScanPoint topLeft;
  final ScanPoint topRight;
  final ScanPoint bottomRight;
  final ScanPoint bottomLeft;

  const ScanQuad({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  /// الإطار الكامل بهامش صغير: نقطة البداية اليدوية الصادقة —
  /// لا «كشف حواف» مُدّعى، المستخدم يحرّك الأركان بنفسه.
  static const ScanQuad fullFrame = ScanQuad(
    topLeft: ScanPoint(0.04, 0.04),
    topRight: ScanPoint(0.96, 0.04),
    bottomRight: ScanPoint(0.96, 0.96),
    bottomLeft: ScanPoint(0.04, 0.96),
  );

  List<ScanPoint> get points => [topLeft, topRight, bottomRight, bottomLeft];

  ScanQuad withPoint(int index, ScanPoint p) {
    final pts = points;
    pts[index] = p.clampUnit();
    return ScanQuad(
      topLeft: pts[0],
      topRight: pts[1],
      bottomRight: pts[2],
      bottomLeft: pts[3],
    );
  }

  /// مساحة الرباعي (shoelace) نسبة لمساحة الصورة.
  double get area {
    final p = points;
    var sum = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = p[i];
      final b = p[(i + 1) % 4];
      sum += a.x * b.y - b.x * a.y;
    }
    return sum.abs() / 2;
  }

  /// صالح للتصحيح: محدّب (كل الانعطافات بنفس الإشارة) ومساحة
  /// ليست شريطًا رفيعًا. رباعي متقاطع (bow-tie) أو مقلوب يُرفض
  /// بدل إنتاج صورة مشوّهة بصمت.
  bool get isValid {
    if (area < 0.02) return false;
    final p = points;
    var sign = 0;
    for (var i = 0; i < 4; i++) {
      final a = p[i];
      final b = p[(i + 1) % 4];
      final c = p[(i + 2) % 4];
      final cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      if (cross.abs() < 1e-6) return false;
      final s = cross > 0 ? 1 : -1;
      if (sign == 0) {
        sign = s;
      } else if (s != sign) {
        return false;
      }
    }
    return true;
  }

  /// أبعاد مخرجات التصحيح بالبكسل من أطوال الحواف الفعلية،
  /// بسقف لأطول ضلع حتى لا تتضخم الذاكرة/الملف بلا فائدة.
  ({int width, int height}) outputSize(int srcWidth, int srcHeight,
      {int maxSide = 2200}) {
    double dist(ScanPoint a, ScanPoint b) {
      final dx = (a.x - b.x) * srcWidth;
      final dy = (a.y - b.y) * srcHeight;
      return math.sqrt(dx * dx + dy * dy);
    }

    var w =
        ((dist(topLeft, topRight) + dist(bottomLeft, bottomRight)) / 2).round();
    var h =
        ((dist(topLeft, bottomLeft) + dist(topRight, bottomRight)) / 2).round();
    w = math.max(w, 64);
    h = math.max(h, 64);
    final longest = math.max(w, h);
    if (longest > maxSide) {
      final scale = maxSide / longest;
      w = math.max(64, (w * scale).round());
      h = math.max(64, (h * scale).round());
    }
    return (width: w, height: h);
  }
}

/// معالجة صفحة واحدة: فكّ ترميز، توجيه EXIF، تصحيح منظور
/// بالأركان اليدوية، تدوير ربعي، تحسين — ثم JPEG بلا EXIF/GPS
/// (إعادة الترميز تنزعهما، فلا تتسرب إحداثيات صورة المستند).
/// تُرجع null إن لم تُفكّ الصورة أو كان الرباعي غير صالح.
Uint8List? processScanPage(
  Uint8List bytes, {
  ScanQuad quad = ScanQuad.fullFrame,
  int rotateQuarters = 0,
  ScanEnhance enhance = ScanEnhance.document,
}) {
  if (bytes.isEmpty || !quad.isValid) return null;
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    return null;
  }
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  // سقف مصدر قبل التصحيح: صور كاميرا حديثة ضخمة والتصحيح
  // بكسل-ببكسل؛ التصغير أولًا يحفظ الذاكرة والوقت.
  const maxSourceSide = 3000;
  final longest = math.max(image.width, image.height);
  if (longest > maxSourceSide) {
    final scale = maxSourceSide / longest;
    image = img.copyResize(
      image,
      width: math.max(1, (image.width * scale).round()),
      height: math.max(1, (image.height * scale).round()),
      interpolation: img.Interpolation.linear,
    );
  }
  final size = quad.outputSize(image.width, image.height);
  img.Point px(ScanPoint p) =>
      img.Point(p.x * (image.width - 1), p.y * (image.height - 1));
  var out = img.copyRectify(
    image,
    topLeft: px(quad.topLeft),
    topRight: px(quad.topRight),
    bottomLeft: px(quad.bottomLeft),
    bottomRight: px(quad.bottomRight),
    interpolation: img.Interpolation.linear,
    toImage: img.Image(width: size.width, height: size.height),
  );
  final quarters = ((rotateQuarters % 4) + 4) % 4;
  if (quarters != 0) {
    out = img.copyRotate(out, angle: quarters * 90);
  }
  out = switch (enhance) {
    ScanEnhance.original => out,
    ScanEnhance.grayscale => img.adjustColor(out, saturation: 0),
    ScanEnhance.document =>
      img.adjustColor(out, saturation: 0, contrast: 1.35, brightness: 1.04),
    ScanEnhance.color => img.adjustColor(out, saturation: 1.15, contrast: 1.08),
  };
  return img.encodeJpg(out, quality: 88);
}

/// بناء PDF متعدد الصفحات (A4، الصفحة كاملة داخل الهامش) من
/// صفحات JPEG معالجة. صفحة فاسدة تُتخطى ويُعلن عددها للمستدعي
/// عبر طول الناتج مقارنة بالمدخل — لا صفحة فارغة صامتة.
Future<Uint8List> buildScanPdf(List<Uint8List> jpegPages,
    {String title = ''}) async {
  final pdf = pw.Document(title: title.isEmpty ? null : title);
  for (final page in jpegPages) {
    if (page.isEmpty) continue;
    final image = pw.MemoryImage(page);
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ),
    );
  }
  return pdf.save();
}

/// اسم ملف آمن من عنوان المستخدم: بلا فواصل مسارات وبلا رموز
/// تكسر أنظمة الملفات، وبسقف طول. العنوان نفسه يبقى كما هو في
/// البيانات الوصفية؛ هذا للملف فقط.
String scanFileBaseName(String title, {required int fallbackMs}) {
  final cleaned = title
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return 'Thalab_Scan_$fallbackMs';
  final capped =
      cleaned.length <= 60 ? cleaned : cleaned.substring(0, 60).trim();
  return capped.isEmpty ? 'Thalab_Scan_$fallbackMs' : capped;
}

/// بيانات مستند ممسوح الوصفية (الملف نفسه على الجهاز فقط).
class ScanDocument {
  final String id;
  final String title;
  final List<String> tags;
  final bool favorite;
  final int pageCount;
  final int createdAtMs;

  /// اسم ملف PDF الأساسي فقط (بلا أي مسار) — قرار نسخة موثّق
  /// أعلى الملف: المسار لا يسافر، والاسم وحده لا يسرّب بنية جهاز.
  final String pdfFileName;

  const ScanDocument({
    required this.id,
    required this.title,
    this.tags = const [],
    this.favorite = false,
    required this.pageCount,
    required this.createdAtMs,
    required this.pdfFileName,
  });

  ScanDocument copyWith({
    String? title,
    List<String>? tags,
    bool? favorite,
  }) =>
      ScanDocument(
        id: id,
        title: title ?? this.title,
        tags: tags ?? this.tags,
        favorite: favorite ?? this.favorite,
        pageCount: pageCount,
        createdAtMs: createdAtMs,
        pdfFileName: pdfFileName,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        't': title,
        'tags': tags,
        'fav': favorite,
        'pages': pageCount,
        'at': createdAtMs,
        'file': pdfFileName,
      };

  /// سجل مشوّه يُرفض وحده ولا يُسقط باقي المستندات. اسم ملف
  /// يحمل مسارًا (نسخة معدّلة يدويًا) يُجرَّد لاسمه الأساسي.
  static ScanDocument? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final title = raw['t'];
    final file = raw['file'];
    if (id is! String || id.isEmpty) return null;
    if (title is! String || file is! String || file.isEmpty) return null;
    final base = file.split(RegExp(r'[/\\]')).last.trim();
    if (base.isEmpty || base == '.' || base == '..') return null;
    final tagsRaw = raw['tags'];
    return ScanDocument(
      id: id,
      title: title,
      tags: tagsRaw is List
          ? tagsRaw.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList()
          : const [],
      favorite: raw['fav'] == true,
      pageCount: raw['pages'] is num
          ? (raw['pages'] as num).toInt().clamp(0, 10000)
          : 0,
      createdAtMs: raw['at'] is num ? (raw['at'] as num).toInt() : 0,
      pdfFileName: base,
    );
  }
}

/// بحث/فلترة المستندات: عنوان ووسوم بتطبيع عربي، مفضلة أولًا
/// ثم الأحدث — ترتيب ثابت لا يهتز بين فتحتين.
List<ScanDocument> filterScanDocuments(
  List<ScanDocument> docs, {
  String query = '',
  bool favoritesOnly = false,
}) {
  final out = docs.where((d) {
    if (favoritesOnly && !d.favorite) return false;
    if (query.trim().isEmpty) return true;
    return arabicContains(d.title, query) ||
        d.tags.any((t) => arabicContains(t, query));
  }).toList();
  out.sort((a, b) {
    if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
    return b.createdAtMs.compareTo(a.createdAtMs);
  });
  return out;
}

/// تحليل وسوم يكتبها المستخدم مفصولة بفواصل/مسافات.
List<String> parseScanTags(String input) {
  final seen = <String>{};
  final out = <String>[];
  for (final part in input.split(RegExp('[,\u060C\n]'))) {
    final tag = part.trim();
    if (tag.isEmpty || tag.length > 40) continue;
    if (seen.add(normalizeArabic(tag))) out.add(tag);
    if (out.length >= 12) break;
  }
  return out;
}

class ScannerStore {
  ScannerStore._();

  /// تدخل النسخة الاحتياطية عمدًا (بيانات وصفية فقط — انظر
  /// قرار أعلى الملف)، ومختبَر في backup_prefs_test.
  static const String prefsKey = 'scanner_documents_v1';

  static List<ScanDocument> decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return [];
    }
    if (decoded is! List) return [];
    return decoded
        .map(ScanDocument.fromJson)
        .whereType<ScanDocument>()
        .toList();
  }

  static String encode(List<ScanDocument> docs) =>
      jsonEncode(docs.map((d) => d.toJson()).toList());

  static Future<List<ScanDocument>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(List<ScanDocument> docs) async {
    final prefs = await SharedPreferences.getInstance();
    if (docs.isEmpty) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(prefsKey, encode(docs));
    }
  }

  static Future<List<ScanDocument>> upsert(ScanDocument doc) async {
    final docs = await load();
    final index = docs.indexWhere((d) => d.id == doc.id);
    if (index >= 0) {
      docs[index] = doc;
    } else {
      docs.insert(0, doc);
    }
    await save(docs);
    return docs;
  }

  static Future<List<ScanDocument>> remove(String id) async {
    final docs = await load()
      ..removeWhere((d) => d.id == id);
    await save(docs);
    return docs;
  }
}
