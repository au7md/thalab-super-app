/// سياسة روابط شاشة «عن المطور»: قائمة سماح مغلقة، لا روابط حرة.
///
/// الشاشة دي واجهة تعريف وتواصل عامة، مش أداة تشخيص: ما بتعرضش ولا
/// بتنسخ أي سر أو PIN أو توكن أو محتوى خزنة أو موقع. عشان كده الروابط
/// اللي تقدر تفتحها أو تنسخها للحافظة هي الأربعة المعلنة هنا حرفيًا،
/// وأي رابط تاني — حتى لو على نفس النطاق، أو شايل query/fragment/
/// بيانات اعتماد — بيترفض قبل ما يوصل لقناة النظام أو للحافظة.
/// إضافة وسيلة تواصل جديدة قرار مقصود بيحصل بتعديل القائمة دي ومراجعته،
/// مش بتمرير نص جاي من برة.
enum DeveloperContact { whatsapp, facebook, instagram, telegram }

extension DeveloperContactUrl on DeveloperContact {
  /// الرابط العام المعلن لوسيلة التواصل، كما هو بلا أي معاملات.
  String get url => switch (this) {
    DeveloperContact.whatsapp => 'https://wa.me/201124539443',
    DeveloperContact.facebook => 'https://www.facebook.com/au7md',
    DeveloperContact.instagram => 'https://www.instagram.com/au7md',
    DeveloperContact.telegram => 'https://t.me/au7md',
  };
}

/// المعرّف العام الوحيد اللي الشاشة بتنسخه للحافظة عند الضغط عليه.
const String developerHandle = '@au7md';

/// هل [raw] واحد من الروابط الأربعة المعلنة حرفيًا؟
///
/// المطابقة الحرفية مقصودة: بتقفل الباب على مخططات خطرة
/// (intent/file/tel/sms/javascript…)، وعلى نطاقات شبيهة، وعلى أي
/// رابط شايل توكن أو معامل تتبع في الـquery أو الـfragment.
bool isAllowedDeveloperUrl(String raw) =>
    DeveloperContact.values.any((contact) => contact.url == raw);

/// الرابط المسموح كـ[Uri]، أو null لو مش من القائمة المعلنة.
Uri? allowedDeveloperUri(String raw) =>
    isAllowedDeveloperUrl(raw) ? Uri.parse(raw) : null;
