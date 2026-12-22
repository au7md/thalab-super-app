import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// بصمة صفحات المصحف المصوّر المنزّلة (604 صفحات WebP).
///
/// مصدر البصمات هو بيان `SHA256SUMS` المنشور بجانب الصفحات
/// نفسها على نفس أصل GitHub Pages
/// (`$kMushafPagesBaseUrl/SHA256SUMS`، سطر لكل صفحة بصيغة
/// `sha256sum` القياسية: `<hex>  page_001.webp`). يُولَّد البيان
/// في CI مستودع thalab-legal من الملفات نفسها التي تُنشر
/// (انظر أداة التوليد المرافقة)، فلا بصمة مخترعة في الكود.
///
/// حدود الثقة بصراحة: البيان غير موقّع وغير مثبّت في الكود،
/// ويأتي من نفس أصل الصفحات عبر HTTPS، فهو يكشف فساد صفحة
/// أو عدم تطابقها مع المنشور (تنزيل ناقص، ملف تالف على
/// الجهاز، بيان قديم مع صفحات جديدة)، ولا يثبت أصالة
/// المحتوى لو اختُرق حساب/مستودع الاستضافة نفسه فاستُبدلت
/// الصفحات والبيان معًا. إثبات الأصالة يحتاج تثبيت بصمات
/// أو مفتاح توقيع في الكود، وهو قرار منفصل.
///
/// سياسة التحقق صادقة ومتدرجة:
/// - بيان متاح وكامل (604 مداخل): كل صفحة موجودة أو منزّلة
///   عند التنزيل الكامل يجب أن تطابق بصمتها، والمخالفة
///   تُعامل كصفحة مفقودة وتُعاد محاولة تنزيلها؛ لا تُعتمد
///   صفحة مخالفة في عدّ «المحمّل كاملًا» أبدًا، ولا يُحذف
///   ملف موجود عند فشل إعادة التنزيل فلا تنكسر قراءة قائمة.
/// - بيان غير متاح (404/شبكة/صيغة ناقصة) ولم يسبق نجاح
///   جلبه: يبقى فحص ترويسة WebP والحجم الحالي وحده، ولا
///   يُدّعى تحقق بصمة لم يحدث. غياب البيان لا يكسر تنزيلًا
///   يعمل اليوم، لكنه يبقى بندًا مفتوحًا حتى يُنشر البيان
///   من مستودع الاستضافة (لم يُنشر بعد: الرابط 404).
/// - بعد أول جلب ناجح يُحفظ آخر بيان صالح على الجهاز
///   ويُستخدم عند غياب/فساد بيان الشبكة، فلا يهبط التحقق
///   صامتًا إلى فحص الترويسة وحده (انظر fetchMushafManifest).
/// - مسار القراءة اليومي (صفحة محلية موجودة أو صورة شبكة
///   مفردة) لا يعيد حساب البصمة عند العرض؛ التحقق عند
///   التنزيل الكامل/الإكمال فقط، فصفحة محلية فاسدة لكن
///   قابلة للفك قد تُعرض حتى يُعاد التنزيل الكامل.
/// - بلا بيان منشور بعد، اكتمال الصفحة يُفحص بنيويًا عند
///   كل عدّ/مسح ([isStructurallyCompleteWebp]): حجم RIFF
///   المعلن داخل الملف يجب أن يساوي طوله الفعلي، فالملف
///   المقطوع أثناء التنزيل أو الكتابة لا يُعدّ صفحة كاملة
///   لمجرد أن ترويسته سليمة. هذا يكشف القطع والفساد
///   البنيوي، ولا يكشف قلب بتّات داخل بيانات الصورة نفسها؛
///   ذلك وحده دور بصمة البيان متى نُشر.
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
    // BOM محتمل لو حُرّر الملف يدويًا؛ sha256sum لا ينتجه،
    // لكن رفض بيان كامل بسببه هبوط صامت لفحص الترويسة وحده.
    final clean = text.startsWith('\uFEFF') ? text.substring(1) : text;
    final out = <int, String>{};
    for (final raw in const LineSplitter().convert(clean)) {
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

  /// فحص بنيوي لاكتمال WebP من أول ٢٠ بايتًا وطول الملف:
  /// ترويسة RIFF/WEBP، وحجم RIFF المعلن (بايتات ٤–٧،
  /// little-endian) يساوي طول الملف ناقص ٨ تمامًا، وقطعة
  /// الصورة الأولى VP8/VP8L/VP8X وحجمها المعلن لا يتجاوز
  /// باقي الملف. ملف مقطوع أو مُلحق به زوائد أو مكتوب
  /// جزئيًا يفشل هنا ولو بدأ بترويسة سليمة.
  static bool isStructurallyCompleteWebp(List<int> head, int totalLength) {
    if (head.length < 20 || totalLength < 20) return false;
    int u32le(int at) =>
        head[at] |
        (head[at + 1] << 8) |
        (head[at + 2] << 16) |
        (head[at + 3] << 24);
    final isRiff =
        head[0] == 0x52 &&
        head[1] == 0x49 &&
        head[2] == 0x46 &&
        head[3] == 0x46;
    final isWebp =
        head[8] == 0x57 &&
        head[9] == 0x45 &&
        head[10] == 0x42 &&
        head[11] == 0x50;
    if (!isRiff || !isWebp) return false;
    if (u32le(4) != totalLength - 8) return false;
    final chunk = String.fromCharCodes(head.sublist(12, 16));
    if (chunk != 'VP8 ' && chunk != 'VP8L' && chunk != 'VP8X') return false;
    // حجم القطعة + حشوة البايت الفردي لا يتجاوز ما بعد ترويستها.
    final chunkBytes = u32le(16);
    final padded = chunkBytes + (chunkBytes.isOdd ? 1 : 0);
    return 20 + padded <= totalLength;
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
