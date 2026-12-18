import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// بصمة صفحات المصحف المصوّر المنزّلة (604 صفحات WebP).
///
/// المصدر الوحيد الموثوق للبصمات هو بيان `SHA256SUMS` المنشور
/// بجانب الصفحات نفسها على نفس أصل GitHub Pages
/// (`$kMushafPagesBaseUrl/SHA256SUMS`، سطر لكل صفحة بصيغة
/// `sha256sum` القياسية: `<hex>  page_001.webp`). يُولَّد البيان
/// في CI مستودع thalab-legal من الملفات نفسها التي تُنشر
/// (انظر أداة التوليد المرافقة)، فلا بصمة مخترعة في الكود.
///
/// سياسة التحقق صادقة ومتدرجة:
/// - بيان متاح وكامل (604 مداخل): كل صفحة موجودة أو منزّلة
///   يجب أن تطابق بصمتها، والمخالفة تُعامل كصفحة مفقودة
///   وتُعاد محاولة تنزيلها؛ لا تُعتمد صفحة مخالفة أبدًا.
/// - بيان غير متاح (404/شبكة/صيغة ناقصة): يبقى فحص ترويسة
///   WebP والحجم الحالي وحده، ولا يُدّعى تحقق بصمة لم يحدث.
///   غياب البيان لا يكسر تنزيلًا يعمل اليوم، لكنه يبقى بندًا
///   مفتوحًا حتى يُنشر البيان من مستودع الاستضافة.
abstract final class MushafPageIntegrity {
  static const int totalPages = 604;
  static const String manifestName = 'SHA256SUMS';

  static final RegExp _line = RegExp(
    r'^([0-9a-fA-F]{64})[ \t]+\*?page_(\d{3})\.webp$',
  );

  /// يفك بيان SHA256SUMS إلى خريطة رقم صفحة ← بصمة hex صغيرة.
  /// يعيد null لو أي سطر غير فارغ لا يطابق الصيغة، أو تكررت
  /// صفحة، أو نقص العدد عن [totalPages]؛ بيان ناقص لا يُعتمد
  /// جزئيًا حتى لا تمر صفحات بلا بصمة تحت غطاء «تم التحقق».
  static Map<int, String>? parseManifest(String text) {
    final out = <int, String>{};
    for (final raw in const LineSplitter().convert(text)) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final match = _line.firstMatch(line);
      if (match == null) return null;
      final page = int.parse(match.group(2)!);
      if (page < 1 || page > totalPages) return null;
      if (out.containsKey(page)) return null;
      out[page] = match.group(1)!.toLowerCase();
    }
    return out.length == totalPages ? out : null;
  }

  /// بصمة SHA-256 لبايتات صفحة، hex صغير.
  static String sha256Hex(List<int> bytes) {
    final digest = SHA256Digest();
    final input = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    return digest
        .process(input)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  /// هل بايتات الصفحة تطابق بصمة البيان؟ بلا مدخل في البيان
  /// الجواب false دائمًا (لا اعتماد بلا بصمة).
  static bool matchesManifest(
    Map<int, String> manifest,
    int page,
    List<int> bytes,
  ) {
    final expected = manifest[page];
    if (expected == null) return false;
    return sha256Hex(bytes) == expected;
  }
}
