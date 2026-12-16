// إحداثيات آيات صفحات المصحف المصوّرة: خريطة بيانات لا تخمين.
//
// الحقيقة الحالية (تحقق 2026-12-16): لا توجد أي إحداثيات آيات في
// المشروع — حزمة `quran` 1.3.3 فيها تقسيم الصفحات فقط
// (سورة/بداية/نهاية لكل صفحة)، وصور الصفحات WebP بعيدة بلا بيانات
// مواضع، ولا أصول محلية للصفحات. لذلك هذا الملف معمارية جاهزة
// لاستقبال مجموعة بيانات موثقة، لا بيانات مُختلقة: تقدير مواضع
// الآيات بتقسيم الصفحة على عدد الآيات ينسب الضغطة لآية خاطئة
// كثيرًا (آية طويلة بعدة أسطر، عنوان سورة، بسملة، صفحتا الفاتحة
// وأول البقرة بإطار مختلف)، فنسب آية خاطئة للمستخدم أسوأ من
// فتح قائمة آيات الصفحة ليختار بنفسه. عند غياب بيانات الصفحة أو
// عدم إصابة أي مستطيل، يرجع القارئ لقائمة الآيات (البديل الصريح).
//
// صيغة ملف البيانات (assets/mushaf/verse_coordinates.json):
// {
//   "version": 1,
//   "source": "وصف مصدر البيانات ورخصتها — إلزامي عند ملء الملف",
//   "imageWidth": 1300, "imageHeight": 2000,   // أبعاد صورة الصفحة
//   "pages": {
//     "1": [
//       {"s": 1, "v": 1, "rects": [[0.10, 0.20, 0.90, 0.26]]},
//       {"s": 1, "v": 2, "rects": [[0.55, 0.28, 0.90, 0.33],
//                                  [0.10, 0.35, 0.40, 0.40]]}
//     ]
//   }
// }
// كل مستطيل [يسار, أعلى, يمين, أسفل] بنسب 0..1 من عرض/ارتفاع
// صورة الصفحة نفسها (لا من الشاشة)، فيعمل مع أي حجم عرض وتكبير.
// الآية الواحدة قد تحمل عدة مستطيلات (تنكسر على أكثر من سطر)،
// وهذا شرط الدقة لا تحسين اختياري. ملء الملف ببيانات موثقة
// مطابقة لطبعة الصور المستضافة (رسم مجمع الملك فهد عبر quran.ws)
// هو الخطوة الوحيدة المتبقية لتفعيل الضغط المباشر؛ لا تغيير كود.

import 'dart:convert';
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/services.dart' show rootBundle;

/// مسار ملف بيانات الإحداثيات المدمج. فارغ حاليًا بصراحة
/// (pages: {}) حتى تتوفر مجموعة بيانات موثقة مطابقة للصور.
const String kMushafVerseCoordinatesAsset =
    'assets/mushaf/verse_coordinates.json';

/// مستطيل آية واحد بنسب 0..1 من أبعاد صورة الصفحة.
class MushafVerseRect {
  final int surah;
  final int verse;
  final Rect normalized;

  const MushafVerseRect({
    required this.surah,
    required this.verse,
    required this.normalized,
  });

  bool contains(Offset point) =>
      point.dx >= normalized.left &&
      point.dx <= normalized.right &&
      point.dy >= normalized.top &&
      point.dy <= normalized.bottom;

  double get area => normalized.width * normalized.height;
}

/// خريطة إحداثيات كل الصفحات. فارغة = لا ضغط مباشر، والبديل
/// قائمة آيات الصفحة.
class MushafVerseCoordinates {
  final Map<int, List<MushafVerseRect>> _byPage;

  /// مصدر البيانات كما في الملف، للتوثيق والتراخيص. فارغ عند
  /// غياب البيانات.
  final String source;

  const MushafVerseCoordinates._(this._byPage, {this.source = ''});

  static const MushafVerseCoordinates empty =
      MushafVerseCoordinates._(<int, List<MushafVerseRect>>{});

  bool get isEmpty => _byPage.isEmpty;

  /// هل لهذه الصفحة بيانات إحداثيات فعلًا؟
  bool hasPage(int page) => (_byPage[page] ?? const []).isNotEmpty;

  int get pageCount => _byPage.length;

  /// مستطيلات آية بعينها في صفحة (لإبرازها فوق الصورة).
  List<MushafVerseRect> rectsFor(int page, int surah, int verse) => [
        for (final r in _byPage[page] ?? const <MushafVerseRect>[])
          if (r.surah == surah && r.verse == verse) r,
      ];

  /// الآية التي يقع [point] (بنسب 0..1 من الصورة) داخل أحد
  /// مستطيلاتها، أو null إن لم يصب أي مستطيل — وعندها يفتح
  /// القارئ قائمة آيات الصفحة بدل تخمين أقرب آية.
  /// عند تداخل مستطيلات (بيانات غير نظيفة) يفوز الأصغر مساحة
  /// لأنه الأخص بالموضع المضغوط.
  MushafVerseRect? verseAt(int page, Offset point) {
    if (point.dx < 0 || point.dx > 1 || point.dy < 0 || point.dy > 1) {
      return null;
    }
    MushafVerseRect? best;
    for (final rect in _byPage[page] ?? const <MushafVerseRect>[]) {
      if (!rect.contains(point)) continue;
      if (best == null || rect.area < best.area) best = rect;
    }
    return best;
  }

  /// تحليل ملف البيانات. أي قيم فاسدة تُتجاهل قطعةً قطعة ولا
  /// تُسقط الخريطة كلها ولا القارئ: صفحة خارج 1..604، سورة خارج
  /// 1..114، مستطيل خارج 0..1 أو مقلوب أو صفري المساحة.
  /// المستطيلات المكررة للآية نفسها تُدمج بلا تكرار.
  factory MushafVerseCoordinates.fromJson(Object? raw) {
    if (raw is! Map) return empty;
    final pages = raw['pages'];
    if (pages is! Map) return empty;
    final byPage = <int, List<MushafVerseRect>>{};
    for (final entry in pages.entries) {
      final page = int.tryParse('${entry.key}');
      if (page == null || page < 1 || page > 604) continue;
      if (entry.value is! List) continue;
      final rects = <MushafVerseRect>[];
      final seen = <String>{};
      for (final item in entry.value as List) {
        if (item is! Map) continue;
        final surah = item['s'];
        final verse = item['v'];
        if (surah is! int || verse is! int) continue;
        if (surah < 1 || surah > 114 || verse < 1) continue;
        final rawRects = item['rects'];
        if (rawRects is! List) continue;
        for (final rawRect in rawRects) {
          final rect = _parseRect(rawRect);
          if (rect == null) continue;
          final key = '$surah:$verse:${rect.left},${rect.top},'
              '${rect.right},${rect.bottom}';
          if (!seen.add(key)) continue;
          rects.add(
            MushafVerseRect(surah: surah, verse: verse, normalized: rect),
          );
        }
      }
      if (rects.isNotEmpty) byPage[page] = rects;
    }
    return MushafVerseCoordinates._(
      byPage,
      source: raw['source'] is String ? raw['source'] as String : '',
    );
  }

  static Rect? _parseRect(Object? raw) {
    if (raw is! List || raw.length != 4) return null;
    final values = <double>[];
    for (final value in raw) {
      if (value is! num || !value.isFinite) return null;
      values.add(value.toDouble());
    }
    final rect = Rect.fromLTRB(values[0], values[1], values[2], values[3]);
    if (rect.left < 0 ||
        rect.top < 0 ||
        rect.right > 1 ||
        rect.bottom > 1 ||
        rect.width <= 0 ||
        rect.height <= 0) {
      return null;
    }
    return rect;
  }

  static MushafVerseCoordinates? _cached;

  /// تحميل الملف المدمج مرة واحدة. غياب الملف أو فساده يرجع
  /// خريطة فارغة (بديل القائمة) ولا يرمي أبدًا.
  static Future<MushafVerseCoordinates> loadBundled() async {
    final cached = _cached;
    if (cached != null) return cached;
    try {
      final text = await rootBundle.loadString(kMushafVerseCoordinatesAsset);
      return _cached = MushafVerseCoordinates.fromJson(jsonDecode(text));
    } catch (_) {
      return _cached = empty;
    }
  }
}

/// مستطيل الصورة الفعلي داخل حاويتها عند BoxFit.contain
/// (أشرطة فارغة أعلى/أسفل أو يمين/يسار حسب نسبة الأبعاد).
/// [imageAspect] = عرض الصورة ÷ ارتفاعها.
Rect mushafImageContentRect(Size container, double imageAspect) {
  if (container.isEmpty || imageAspect <= 0 || !imageAspect.isFinite) {
    return Rect.zero;
  }
  final containerAspect = container.width / container.height;
  final Size fitted;
  if (imageAspect > containerAspect) {
    fitted = Size(container.width, container.width / imageAspect);
  } else {
    fitted = Size(container.height * imageAspect, container.height);
  }
  return Rect.fromCenter(
    center: Offset(container.width / 2, container.height / 2),
    width: fitted.width,
    height: fitted.height,
  );
}

/// تحويل نقطة ضغط بإحداثيات الحاوية إلى نسب 0..1 من الصورة،
/// أو null إن وقعت الضغطة في الشريط الفارغ خارج الصورة نفسها.
Offset? mushafNormalizeTap(Offset local, Rect contentRect) {
  if (contentRect.isEmpty || !contentRect.contains(local)) return null;
  return Offset(
    (local.dx - contentRect.left) / contentRect.width,
    (local.dy - contentRect.top) / contentRect.height,
  );
}
