/// مصادر المحتوى التي يعرضها التطبيق وأين توجد بيانات حقوقها.
///
/// كل رابط هنا ثابت في الكود (لا يأتي من مستخدم أو شبكة)، ويُفتح بعد
/// ضغطة صريحة من المستخدم عبر قناة النظام المسموح لها بذلك.
library;

/// بيان حقوق مجمع الملك فهد لطباعة المصحف الشريف.
const String kQuranComplexRightsUrl = 'https://qurancomplex.gov.sa/';

/// صفحة مورد QUL/Tarteel الذي نُزِّل منه نص «التفسير الميسر»؛
/// العمل نفسه لمجمع الملك فهد، لا تنزيل مباشر من المجمع.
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

/// التلاوة الصوتية: القرّاء والمصدر والشروط (AlQuran Cloud /
/// islamic.network). القائمة الفعلية في kQuranReciters.
const String kQuranAudioEdition = 'ar.alafasy';
const String kQuranAudioReciterAr =
    'مشاري راشد العفاسي، ماهر المعيقلي، محمود خليل الحصري، '
    'عبد الباسط عبد الصمد، عبد الرحمن السديس';
const String kQuranAudioReciterEn =
    'Mishary Rashid Alafasy, Maher Al Muaiqly, Mahmoud Khalil '
    'Al-Husary, Abdul Basit Abdul Samad, Abdul Rahman Al-Sudais';
const String kQuranAudioSourceUrl = 'https://alquran.cloud/api';
const String kQuranAudioTermsUrl = 'https://alquran.cloud/terms-and-conditions';

/// استضافة صور صفحات المصحف: تُنزَّل عند الطلب من GitHub Pages
/// وتُحفظ على الجهاز. لازم يطابق kMushafPagesBaseUrl في
/// quran_screen.dart — ده رابط الإفصاح في شاشة المصادر.
const String kMushafPagesHostUrl =
    'https://au7md.github.io/thalab-legal/mushaf/v1.1.1';
