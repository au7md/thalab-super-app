/// تطبيع عربي موحّد للبحث: يتجاهل التشكيل وفروق الهمزات والتاء
/// المربوطة والألف المقصورة، حتى يجد المستخدم ما يكتبه بلا تشكيل.
/// كانت ثلاث نسخ مكررة (أذكار/قرآن/موسيقى) — هذه هي المرجع، والهجرة
/// إليها تتم مع لمس كل شاشة.
String normalizeArabic(String input) {
  return input
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .trim()
      .toLowerCase();
}

bool arabicContains(String haystack, String query) {
  final q = normalizeArabic(query);
  if (q.isEmpty) return true;
  return normalizeArabic(haystack).contains(q);
}
