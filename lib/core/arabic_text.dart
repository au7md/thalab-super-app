// نمط التشكيل يُبنى مرة واحدة: إنشاء RegExp جديد مع كل استدعاء
// كان يضيف كلفة ثابتة على كل عنوان في فلترة/فرز المكتبات الكبيرة.
final RegExp _arabicDiacritics = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]');

/// تطبيع عربي موحّد للبحث: يتجاهل التشكيل وفروق الهمزات والتاء
/// المربوطة والألف المقصورة، حتى يجد المستخدم ما يكتبه بلا تشكيل.
/// كانت ثلاث نسخ مكررة (أذكار/قرآن/موسيقى) — هذه هي المرجع، والهجرة
/// إليها تتم مع لمس كل شاشة.
String normalizeArabic(String input) {
  return input
      .replaceAll(_arabicDiacritics, '')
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

/// تحويل الأرقام الغربية (0–9) إلى عربية-هندية (٠–٩) بلا أي نص عربي
/// مكتوب في الكود: الإزاحة ثابتة في يونيكود (U+0660…U+0669).
String easternDigits(String value) => String.fromCharCodes(
  value.codeUnits.map((c) => (c >= 0x30 && c <= 0x39) ? c + 0x660 - 0x30 : c),
);
