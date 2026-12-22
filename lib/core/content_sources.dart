/// مصادر المحتوى التي يعرضها التطبيق وأين توجد بيانات حقوقها.
///
/// كل رابط هنا ثابت في الكود (لا يأتي من مستخدم أو شبكة)، ويُفتح بعد
/// ضغطة صريحة من المستخدم عبر قناة النظام المسموح لها بذلك.
library;

/// بيان حقوق مجمع الملك فهد لطباعة المصحف الشريف.
const String kQuranComplexRightsUrl = 'https://qurancomplex.gov.sa/';

/// صفحة المورد الذي نُزِّل منه نص «التفسير الميسر».
const String kTafsirSourcePageUrl =
    'https://qul.tarteel.ai/resources/tafsir/tafsir-muyassar';

/// المؤذن الاحتياطي المدمج برخصة CC0 1.0: ملف Beautiful_adhan.ogg من
/// ويكيميديا كومنز (المؤلف Adam-synagda). اسمه لازم يطابق ملفًا في
/// `android/app/src/main/res/raw` وFALLBACK_ADHAN_RAW في AdhanSystem.kt.
const String kFallbackAdhanRawName = 'fallback_cc0_adhan';

/// صفحة الملف على ويكيميديا كومنز (نص الرخصة وال attribution).
const String kFallbackAdhanSourceUrl =
    'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg';

/// اسم مؤلف التسجيل الاحتياطي كما نشره المصدر.
const String kFallbackAdhanAuthor = 'Adam-synagda';
