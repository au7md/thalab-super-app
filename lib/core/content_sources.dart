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
/// ويكيميديا كومنز (المؤلف Adam-synagda). اسمه في الناحية الأصلية
/// وحدها (FALLBACK_ADHAN_RAW في AdhanSystem.kt) ويطابق ملفًا في
/// `android/app/src/main/res/raw`.

/// صفحة الملف على ويكيميديا كومنز (نص الرخصة وال attribution).
const String kFallbackAdhanSourceUrl =
    'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg';

/// اسم مؤلف التسجيل الاحتياطي كما نشره المصدر.
const String kFallbackAdhanAuthor = 'Adam-synagda';

/// التلاوة الصوتية: القرّاء والمصدر والشروط. خمسة من
/// AlQuran Cloud/islamic.network وأربعة من mp3quran الرسمي
/// (بيان حقوقه يسمح لأي زائر/مطوّر بنسخ أي مادة أو استعمال
/// أي رابط). القائمة الفعلية في kQuranReciters.
const String kQuranAudioEdition = 'ar.alafasy';
const String kQuranAudioReciterAr =
    'مشاري راشد العفاسي، ماهر المعيقلي، محمود خليل الحصري، '
    'عبد الباسط عبد الصمد، عبد الرحمن السديس، ياسر الدوسري، '
    'ناصر القطامي، أبو بكر الشاطري، سعد الغامدي';
const String kQuranAudioReciterEn =
    'Mishary Rashid Alafasy, Maher Al Muaiqly, Mahmoud Khalil '
    'Al-Husary, Abdul Basit Abdul Samad, Abdul Rahman Al-Sudais, '
    'Yasser Al-Dosari, Nasser Al-Qatami, Abu Bakr Al-Shatri, '
    'Saad Al-Ghamdi';
const String kQuranAudioSourceUrl = 'https://alquran.cloud/api';
const String kQuranAudioTermsUrl = 'https://alquran.cloud/terms-and-conditions';
const String kMp3QuranSourceUrl = 'https://www.mp3quran.net/';
const String kMp3QuranRightsUrl = 'https://www.mp3quran.net/ar/privacy';
const String kMp3QuranRecitersApiUrl =
    'https://www.mp3quran.net/api/v3/reciters?language=ar';
const String kMp3QuranRadiosApiUrl =
    'https://www.mp3quran.net/api/v3/radios?language=ar';
const String kQuranGoRadioSourceUrl = 'https://qurango.net/radio';

/// بث إذاعة القرآن الكريم من القاهرة عبر RadioJar: أول بثوث
/// «بثوث هادئة» الستة، ورابطه كما في كتالوج التلاوات.
const String kCairoQuranRadioStreamUrl =
    'https://stream.radiojar.com/8s5u5tpdtwzuv';

/// استضافة صور صفحات المصحف: تُنزَّل عند الطلب من GitHub Pages
/// وتُحفظ على الجهاز. لازم يطابق kMushafPagesBaseUrl في
/// quran_screen.dart — ده رابط الإفصاح في شاشة المصادر.
const String kMushafPagesHostUrl =
    'https://au7md.github.io/thalab/mushaf/v1.1.1';
