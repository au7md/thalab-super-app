part of 'quran_screen.dart';

// التلاوة الصوتية: تنزيل عند الطلب من AlQuran Cloud (خدمة islamic.network)
// وكاش محلي على الجهاز. مفيش أي صوت محزَّم في التطبيق نفسه.
//
// الشروط المنشورة (alquran.cloud/terms-and-conditions، تحديث 2026-11-13):
// «You may stream, embed and download the recitations for personal and
// educational use» و«Please cache audio on your side»، والتسجيلات تبقى
// ملك قرّائها. التطبيق مجاني وغير ربحي، فنسبة القارئ والمصدر مطلوبة في
// شاشة «المصادر والحقوق».
//
// القرّاء الإضافيون (ياسر الدوسري/ناصر القطامي/أبو بكر الشاطري/
// سعد الغامدي) من كتالوج mp3quran الرسمي (docs.mp3quran.net،
// تحقق 2026-12-23): ملف سورة كاملة لكل سورة من ١١٤، وروابط آية
// من خدمة clip الرسمية نفسها. بيان حقوق mp3quran يسمح بنسخ
// موادها واستعمالها مع بقاء التسجيلات ملك قرّائها ونسبة المصدر
// في شاشة «المصادر والحقوق»؛ لا إعادة استضافة ولا صوت محزَّم.

/// مجلد الكاش داخل مستندات التطبيق.
const String kQuranAudioDirName = 'quran_audio';

/// سقف أمان لملف سورة واحدة (أطول سورة ١٢١٫٨ ميجا عند ١٢٨k).
const int kQuranSurahAudioMaxBytes = 200 * 1024 * 1024;

/// سقف إجمالي كاش التلاوة كله (سور + آيات + توقيتات آيات،
/// R-09): أطول سورة وحدها ١٢١٫٨ ميجا فتسعها الحدود دائمًا،
/// وما زاد يُخلى الأقدم استخدامًا أولًا (LRU) بعد كل تنزيل
/// ناجح وبعد كتابة كاش توقيتات. بلا هذا السقف كان تنزيل
/// سور كثيرة يملأ الجهاز بلا حدّ، والتوقيتات وبقاياها في
/// نفس المجلد كانت خارج الحساب فلا تُخلى أبدًا.
const int kQuranAudioCacheMaxBytes = 200 * 1024 * 1024;

/// عمر ملف `.part` الذي يُعتبر تنزيلًا ميتًا (قُتل التطبيق
/// أثناءه) فيُحذف عند الإخلاء. التنزيل الجاري يحدّث وقت
/// تعديل ملفه باستمرار وله مهلة تعثّر ٤٠ ثانية، فالأقدم من
/// ساعة لا يمكن أن يكون جاريًا.
const Duration kQuranAudioStalePartAge = Duration(hours: 1);

/// أقل حجم يُعتبر ملفًا صالحًا (ملف فاضي أو رد خطأ صغير لا يُعتمد).
const int kQuranAudioMinValidBytes = 50 * 1024;

/// سقف أمان لملف آية واحدة (أطول آية عند ١٢٨k أقل من ميجا).
const int kQuranAyahAudioMaxBytes = 5 * 1024 * 1024;

/// أقل حجم لملف آية واحدة: حدّ واحد لقبول التنزيل وعدّ المحفوظ
/// معًا. كان القبول ١KB والعدّ ٥٠KB، فآية قصيرة منزّلة بنجاح
/// لا تُعدّ محفوظة وتُعاد محاولة تنزيلها كل مرة. سلامة المحتوى
/// نفسها يفحصها اكتمال الحجم وترويسة MP3، لا هذا الحد وحده.
const int kQuranAyahAudioMinValidBytes = 1024;

/// قارئ تلاوة متاح فعليًا من AlQuran Cloud: معرّف الإصدار
/// واسمه عربيًا وإنجليزيًا. الاختيار يُحفظ ويغيّر روابط الصوت
/// وملفات الكاش معًا، فلا تختلط تلاوة شيخ بآخر.
class QuranReciter {
  final String edition;
  final String nameAr;
  final String nameEn;

  /// جودة ملفات الآيات عند المصدر: عبد الباسط والسديس
  /// متاحان 192 فقط، وطلب 128 لهما يرجع 403 فلا يعملان.
  final int ayahBitrate;

  /// جودة ملف السورة الكاملة، أو null إن لم يوفر المصدر
  /// ملف سورة لهذا القارئ (السديس) فيُسمع آية بآية بنطاق سورة.
  final int? surahBitrate;

  /// كود تلاوة mp3quran وقاعدة ملفات السورة، لقرّاء خارج
  /// AlQuran Cloud. عند وجودهما تُبنى روابط السورة/الآية
  /// من المصدر الرسمي بدل CDN islamic.network.
  final String? mp3QuranCode;
  final String? surahBaseUrl;

  /// صورة حقيقية موثقة المصدر والحقوق (Wikimedia Commons،
  /// التفصيل في docs/sources/RECITER_PHOTOS.md)، أو null
  /// إن تعذّر حقّ صورة فيُعرض بديل حرفي آمن (الشاطري).
  final String? photoAsset;
  const QuranReciter(
    this.edition,
    this.nameAr,
    this.nameEn, {
    this.ayahBitrate = 128,
    this.surahBitrate = 128,
    this.mp3QuranCode,
    this.surahBaseUrl,
    this.photoAsset,
  });

  bool get hasFullSurahFile => surahBitrate != null || surahBaseUrl != null;
}

const List<QuranReciter> kQuranReciters = [
  QuranReciter(
    'ar.alafasy',
    'مشاري راشد العفاسي',
    'Mishary Rashid Alafasy',
    mp3QuranCode: 'mishary-alafasy/r1',
    surahBaseUrl: 'https://server8.mp3quran.net/afs/',
    photoAsset: 'assets/images/reciters/alafasy.jpg',
  ),
  QuranReciter(
    'ar.mahermuaiqly',
    'ماهر المعيقلي',
    'Maher Al Muaiqly',
    mp3QuranCode: 'maher-muaiqly/r1',
    surahBaseUrl: 'https://server12.mp3quran.net/maher/',
    photoAsset: 'assets/images/reciters/muaiqly.jpg',
  ),
  QuranReciter(
    'ar.husary',
    'محمود خليل الحصري',
    'Mahmoud Khalil Al-Husary',
    mp3QuranCode: 'mahmoud-husary/r1',
    surahBaseUrl: 'https://server13.mp3quran.net/husr/',
    photoAsset: 'assets/images/reciters/husary.jpg',
  ),
  QuranReciter(
    'ar.abdulbasitmurattal',
    'عبد الباسط عبد الصمد',
    'Abdul Basit Abdul Samad',
    ayahBitrate: 192,
    mp3QuranCode: 'abdulbasit-abdulsamad/r3',
    surahBaseUrl: 'https://server7.mp3quran.net/basit/',
    photoAsset: 'assets/images/reciters/abdulbasit.jpg',
  ),
  QuranReciter(
    'ar.abdurrahmaansudais',
    'عبد الرحمن السديس',
    'Abdul Rahman Al-Sudais',
    ayahBitrate: 192,
    mp3QuranCode: 'abdulrahman-sudais/r1',
    surahBaseUrl: 'https://server11.mp3quran.net/sds/',
    photoAsset: 'assets/images/reciters/sudais.jpg',
  ),
  QuranReciter(
    'mp3quran.yasser-dosari',
    'ياسر الدوسري',
    'Yasser Al-Dosari',
    mp3QuranCode: 'yasser-dosari/r1',
    surahBaseUrl: 'https://server11.mp3quran.net/yasser/',
    photoAsset: 'assets/images/reciters/dosari.jpg',
  ),
  QuranReciter(
    'mp3quran.nasser-qatami',
    'ناصر القطامي',
    'Nasser Al-Qatami',
    mp3QuranCode: 'nasser-qatami/r1',
    surahBaseUrl: 'https://server6.mp3quran.net/qtm/',
    photoAsset: 'assets/images/reciters/qatami.jpg',
  ),
  QuranReciter(
    'mp3quran.abubakr-shatri',
    'أبو بكر الشاطري',
    'Abu Bakr Al-Shatri',
    mp3QuranCode: 'abubakr-shatri/r1',
    surahBaseUrl: 'https://server11.mp3quran.net/shatri/',
  ),
  QuranReciter(
    'mp3quran.saad-ghamdi',
    'سعد الغامدي',
    'Saad Al-Ghamdi',
    mp3QuranCode: 'saad-ghamdi/r1',
    surahBaseUrl: 'https://server7.mp3quran.net/s_gmd/',
    photoAsset: 'assets/images/reciters/ghamdi.jpg',
  ),
];

/// تلاوات المجالس من كتالوج MP3Quran v3 المتحقق منه في 2026-12-31.
/// تبقى منفصلة عن القرّاء التسعة في المرتل حتى لا يتغير هذا القسم.
const List<QuranReciter> kQuranMajlisReciters = [
  QuranReciter(
    'mp3quran.majlis.minshawi-murattal',
    'محمد صديق المنشاوي',
    'Mohamed Siddiq Al-Minshawi',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/',
  ),
  QuranReciter(
    'mp3quran.majlis.minshawi-mujawwad',
    'محمد صديق المنشاوي',
    'Mohamed Siddiq Al-Minshawi',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r2/',
  ),
  QuranReciter(
    'mp3quran.majlis.minshawi-1387',
    'محمد صديق المنشاوي',
    'Mohamed Siddiq Al-Minshawi',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r4/',
  ),
  QuranReciter(
    'mp3quran.majlis.husary-mujawwad',
    'محمود خليل الحصري',
    'Mahmoud Khalil Al-Husary',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r2/',
  ),
  QuranReciter(
    'mp3quran.majlis.abdulbasit-mujawwad',
    'عبد الباسط عبد الصمد',
    'Abdul Basit Abdul Samad',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r1/',
  ),
  QuranReciter(
    'mp3quran.majlis.mustafa-ismail-mujawwad',
    'مصطفى إسماعيل',
    'Mustafa Ismail',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/mustafa-ismail/r2/',
  ),
  QuranReciter(
    'mp3quran.majlis.banna-mujawwad',
    'محمود علي البنا',
    'Mahmoud Ali Al-Banna',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-banna/r2/',
  ),
  QuranReciter(
    'mp3quran.majlis.tablawi-mujawwad',
    'محمد محمود الطبلاوي',
    'Mohamed Mahmoud Al-Tablawi',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/muhammad-tablawi/r2/',
  ),
  QuranReciter(
    'mp3quran.majlis.refaat-mujawwad',
    'محمد رفعت',
    'Mohamed Refaat',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/muhammad-refaat/r1/',
  ),
  QuranReciter(
    'mp3quran.majlis.sayyad-mujawwad',
    'شعبان الصياد',
    'Shaban Al-Sayyad',
    surahBaseUrl: 'https://cdn.mp3quran.net/audio/shaban-sayyad/r1/',
  ),
];

List<QuranReciter> get kAllQuranReciters => [
  ...kQuranReciters,
  ...kQuranMajlisReciters,
];

QuranReciter quranReciterByEdition(String edition) {
  for (final reciter in kAllQuranReciters) {
    if (reciter.edition == edition) return reciter;
  }
  return kQuranReciters.first;
}

/// رابط سورة كاملة بجودة القارئ عند المصدر.
String quranSurahAudioUrl(int surah, {String edition = kQuranAudioEdition}) {
  final reciter = quranReciterByEdition(edition);
  if (reciter.surahBaseUrl != null) {
    return '${reciter.surahBaseUrl}${surah.toString().padLeft(3, '0')}.mp3';
  }
  final bitrate = reciter.surahBitrate ?? 128;
  return 'https://cdn.islamic.network/quran/audio-surah/$bitrate/'
      '$edition/$surah.mp3';
}

/// رابط آية لقارئ mp3quran من خدمة clip الرسمية، أو null
/// لقرّاء AlQuran Cloud (رابطهم بالترقيم العام أدناه).
String? quranMp3QuranAyahUrl(int surah, int verse, {required String edition}) {
  final code = quranReciterByEdition(edition).mp3QuranCode;
  if (code == null) return null;
  return 'https://api.mp3quran.net/v4/recitations/$code'
      '/surahs/$surah/clip?ayah=$verse';
}

/// رابط توقيتات آيات سورة كاملة من mp3quran الرسمي:
/// [آية، بداية_ms، نهاية_ms] لملف السورة نفسه عند القارئ،
/// فتُكتب الآية الحالية متزامنة مع التشغيل لا تخمينًا.
String? quranAyahTimingsUrl(int surah, {required String edition}) {
  final code = quranReciterByEdition(edition).mp3QuranCode;
  if (code == null) return null;
  return 'https://api.mp3quran.net/v4/recitations/$code'
      '/surahs/$surah/ayah-timings';
}

/// توقيت آية واحدة داخل ملف سورة كاملة.
class QuranAyahTiming {
  final int verse;
  final int startMs;
  final int endMs;
  const QuranAyahTiming(this.verse, this.startMs, this.endMs);
}

/// إصدار ملف كاش التوقيتات: رفعه يُبطل كل كاش سابق دفعة
/// واحدة. الإصدار الأول كان بلا رقم ويقبل الجزئي للأبد
/// (R-08)، فملفاته القديمة تُحذف عند أول تحميل لا تُقرأ.
const int kQuranTimingsCacheVersion = 2;

/// عمر كاش التوقيتات قبل إعادة جلبه: ملف القارئ عند
/// المصدر قد يُستبدل فتنحرف التوقيتات عن الصوت، فلا
/// يُوثق بكاش أقدم من هذا مهما كان كاملًا.
const Duration kQuranTimingsCacheMaxAge = Duration(days: 30);

/// اسم ملف كاش توقيتات سورة عند قارئ، بالإصدار الحالي.
String quranTimingsCacheFileName(String edition, int surah) =>
    'timings_v$kQuranTimingsCacheVersion'
    '_${edition.replaceAll('.', '_')}_$surah.json';

/// اسم ملف الكاش قبل الإصدار (R-08): جزئي محتمل ومحفوظ
/// للأبد، فيُحذف عند رؤيته بدل أن يُقرأ أو يبقى يتيمًا.
String quranTimingsLegacyCacheFileName(String edition, int surah) =>
    'timings_${edition.replaceAll('.', '_')}_$surah.json';

/// هل كاش التوقيتات ما زال داخل عمره؟ وقت تعديل في
/// المستقبل البعيد (ساعة جهاز منضبطة خطأ) يُعامل منتهيًا
/// حتى لا يصير الكاش أبديًا من باب آخر.
bool quranTimingsCacheFresh(DateTime modified, DateTime now) {
  final age = now.difference(modified);
  return age >= const Duration(days: -1) && age <= kQuranTimingsCacheMaxAge;
}

/// فكّ توقيتات mp3quran بتغطية كاملة فقط (R-08): كل آية
/// من ١ إلى [maxVerse] مرة واحدة ببدايات متزايدة مع ترتيب
/// الآيات (٠ بسملة و-١ استعاذة لا تُعرضان كآية). أي نقص
/// أو تكرار أو صف فاسد يرفض المجموعة كلها، فلا تُحفظ
/// جزئية في الكاش ولا تُزامن آية خطأ لبقية السورة.
List<QuranAyahTiming> parseQuranAyahTimings(
  String jsonText, {
  int maxVerse = 286,
}) {
  // رد شبكة/كاش فاسد أو ضخم لا يُفك أصلًا: أكبر سورة ٢٨٦ آية
  // وتوقيتاتها JSON صغير، فالسقف واسع ولا يمس بيانات حقيقية.
  if (jsonText.length > 1024 * 1024) return const [];
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const [];
  }
  if (decoded is! Map) return const [];
  final data = decoded['data'];
  if (data is! Map) return const [];
  final ayahs = data['ayahs'];
  if (ayahs is! List || ayahs.length > 300) return const [];
  final byVerse = <int, QuranAyahTiming>{};
  for (final row in ayahs) {
    if (row is! List || row.length < 3) return const [];
    final verse = row[0], start = row[1], end = row[2];
    if (verse is! int || start is! int || end is! int) return const [];
    // بسملة/استعاذة قبل الآية الأولى: تُتجاهل ولا تُعرض.
    if (verse < 1) continue;
    if (verse > maxVerse || start < 0 || end <= start) return const [];
    if (end > const Duration(hours: 24).inMilliseconds) return const [];
    if (byVerse.containsKey(verse)) return const [];
    byVerse[verse] = QuranAyahTiming(verse, start, end);
  }
  if (byVerse.length != maxVerse) return const [];
  final out = <QuranAyahTiming>[];
  for (var verse = 1; verse <= maxVerse; verse++) {
    final timing = byVerse[verse];
    if (timing == null) return const [];
    if (out.isNotEmpty && timing.startMs <= out.last.startMs) {
      return const [];
    }
    out.add(timing);
  }
  return out;
}

/// الآية المسموعة عند موضع تشغيل: آخر آية بدأت، أو الأولى
/// قبل بدايتها (بسملة/استعاذة)، أو الأخيرة بعد نهايتها.
int? quranVerseAtPosition(List<QuranAyahTiming> timings, Duration position) {
  if (timings.isEmpty) return null;
  final ms = position.inMilliseconds;
  var verse = timings.first.verse;
  for (final timing in timings) {
    if (ms >= timing.startMs) verse = timing.verse;
  }
  return verse;
}

/// رابط آية واحدة بالترقيم العام للمصحف بجودة القارئ عند
/// المصدر (192 لعبد الباسط والسديس، 128 لغيرهما).
String quranAyahAudioUrl(
  int ayahNumber, {
  String edition = kQuranAudioEdition,
}) {
  final bitrate = quranReciterByEdition(edition).ayahBitrate;
  return 'https://cdn.islamic.network/quran/audio/$bitrate/'
      '$edition/$ayahNumber.mp3';
}

/// رقم الآية العام في المصحف (١…٦٢٣٦) — الـCDN بيستخدم الترقيم العام.
int quranGlobalAyahNumber(int surah, int verse) {
  var n = verse;
  for (var s = 1; s < surah; s++) {
    n += quran.getVerseCount(s);
  }
  return n;
}

/// خطأ تنزيل مقروء للمستخدم.
class QuranAudioException implements Exception {
  final String code;
  const QuranAudioException(this.code);
  @override
  String toString() => 'QuranAudioException($code)';
}

/// وضع تكرار التلاوة: بلا تكرار، تكرار الآية الحالية،
/// أو إعادة السورة من أولها عند انتهائها.
enum QuranAudioRepeat { none, ayah, surah }

/// نطاق الاستماع آية بآية: آية واحدة، الصفحة، السورة، أو الجزء.
enum QuranAudioRange { verse, page, surah, juz }

/// الآية التالية في المصحف، عابرةً حدّ السورة، أو null عند
/// آخر آية (114:6).
(int, int)? quranNextVerse(int surah, int verse) {
  if (verse < quran.getVerseCount(surah)) return (surah, verse + 1);
  if (surah >= 114) return null;
  return (surah + 1, 1);
}

/// الآية التالية داخل نطاق الاستماع المحفوظ، أو null عند
/// حدّ النطاق فيقف التشغيل. النطاق يُحسب من آية البداية
/// [anchorSurah]/[anchorVerse] (الآية التي بدأ منها
/// الاستماع)، لا من الآية الحالية، فلا ينزلق الحدّ مع كل
/// انتقال: نطاق الصفحة/الجزء يعبر حدود السور داخل الصفحة/
/// الجزء نفسه ويقف عند آخر آية فيهما، ونطاق السورة يقف
/// عند آخر آية في سورة البداية، ونطاق الآية لا يتقدّم أصلًا.
/// يستخدمها شيت التلاوة والمشغّل الفوري معًا فلا يختلف
/// سلوكهما.
(int, int)? quranAudioNextInRange({
  required QuranAudioRange range,
  required int anchorSurah,
  required int anchorVerse,
  required int surah,
  required int verse,
}) {
  if (range == QuranAudioRange.verse) return null;
  final next = quranNextVerse(surah, verse);
  if (next == null) return null;
  final inside = switch (range) {
    QuranAudioRange.page =>
      quran.getPageNumber(next.$1, next.$2) ==
          quran.getPageNumber(anchorSurah, anchorVerse),
    QuranAudioRange.surah => next.$1 == anchorSurah,
    QuranAudioRange.juz =>
      quran.getJuzNumber(next.$1, next.$2) ==
          quran.getJuzNumber(anchorSurah, anchorVerse),
    QuranAudioRange.verse => false,
  };
  return inside ? next : null;
}

/// إعدادات التلاوة المحفوظة على الجهاز (SharedPreferences
/// نفس آلية بقية رفيق): الوضع والسرعة والتكرار ووقفة ما
/// بين الآيات وإظهار نص الآية، فلا يعيد المستخدم ضبطها
/// كل مرة يفتح فيها الشيت. القيم الشاذة تُقصّ لحدود آمنة
/// عند القراءة، فلا يكسر مفتاح قديم/تالف التشغيل.
class QuranAudioSettings {
  final bool ayahMode;
  final double speed;
  final QuranAudioRepeat repeat;

  /// مرات تكرار الآية قبل الانتقال لما بعدها؛ صفر = بلا حدّ.
  final int repeatAyahTimes;
  final bool pauseBetweenAyahs;
  final int pauseSeconds;
  final bool showVerseText;
  final String reciterEdition;
  final QuranAudioRange range;

  const QuranAudioSettings({
    this.ayahMode = false,
    this.speed = 1.0,
    this.repeat = QuranAudioRepeat.none,
    this.repeatAyahTimes = 3,
    this.pauseBetweenAyahs = false,
    this.pauseSeconds = 2,
    this.showVerseText = true,
    this.reciterEdition = kQuranAudioEdition,
    this.range = QuranAudioRange.surah,
  });

  /// السرعات المعروضة في الشيت (من المحاكاة ١١).
  static const List<double> speeds = [0.75, 1.0, 1.25, 1.5];

  static const String _prefix = 'quran_audio_';

  static Future<QuranAudioSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final speed = prefs.getDouble('${_prefix}speed') ?? 1.0;
    final repeatIndex = prefs.getInt('${_prefix}repeat') ?? 0;
    final rangeIndex = prefs.getInt('${_prefix}range') ?? 2;
    return QuranAudioSettings(
      ayahMode: prefs.getBool('${_prefix}ayah_mode') ?? false,
      speed: speeds.contains(speed) ? speed : 1.0,
      repeat: QuranAudioRepeat
          .values[repeatIndex.clamp(0, QuranAudioRepeat.values.length - 1)],
      repeatAyahTimes: (prefs.getInt('${_prefix}repeat_ayah_times') ?? 3).clamp(
        0,
        99,
      ),
      pauseBetweenAyahs: prefs.getBool('${_prefix}pause_between') ?? false,
      pauseSeconds: (prefs.getInt('${_prefix}pause_seconds') ?? 2).clamp(1, 10),
      showVerseText: prefs.getBool('${_prefix}show_text') ?? true,
      reciterEdition: quranReciterByEdition(
        prefs.getString('${_prefix}reciter') ?? kQuranAudioEdition,
      ).edition,
      range: QuranAudioRange
          .values[rangeIndex.clamp(0, QuranAudioRange.values.length - 1)],
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_prefix}ayah_mode', ayahMode);
    await prefs.setDouble('${_prefix}speed', speed);
    await prefs.setInt('${_prefix}repeat', repeat.index);
    await prefs.setInt('${_prefix}repeat_ayah_times', repeatAyahTimes);
    await prefs.setBool('${_prefix}pause_between', pauseBetweenAyahs);
    await prefs.setInt('${_prefix}pause_seconds', pauseSeconds);
    await prefs.setBool('${_prefix}show_text', showVerseText);
    await prefs.setString('${_prefix}reciter', reciterEdition);
    await prefs.setInt('${_prefix}range', range.index);
  }

  QuranAudioSettings copyWith({
    bool? ayahMode,
    double? speed,
    QuranAudioRepeat? repeat,
    int? repeatAyahTimes,
    bool? pauseBetweenAyahs,
    int? pauseSeconds,
    bool? showVerseText,
    String? reciterEdition,
    QuranAudioRange? range,
  }) {
    return QuranAudioSettings(
      ayahMode: ayahMode ?? this.ayahMode,
      speed: speed ?? this.speed,
      repeat: repeat ?? this.repeat,
      repeatAyahTimes: repeatAyahTimes ?? this.repeatAyahTimes,
      pauseBetweenAyahs: pauseBetweenAyahs ?? this.pauseBetweenAyahs,
      pauseSeconds: pauseSeconds ?? this.pauseSeconds,
      showVerseText: showVerseText ?? this.showVerseText,
      reciterEdition: reciterEdition ?? this.reciterEdition,
      range: range ?? this.range,
    );
  }
}

/// كاش التلاوة: ملف لكل سورة، تنزيل ذرّي (ملف مؤقت ثم إعادة تسمية)،
/// وحذف فردي أو كلي. كل المسارات هنا تحت مستندات التطبيق وحدها.
abstract final class QuranAudioStore {
  /// مجلد بديل للاختبارات فقط.
  @visibleForTesting
  static Directory? debugDirOverride;

  /// مسارات محمية من الإخلاء الآن: ملف يُشغَّل أو يُنزَّل
  /// حاليًا. المشغّل يحمي ملفه بـ[protect] قبل التشغيل
  /// ويحرّره بـ[unprotect] بعده، والتنزيلات تحمي هدفها
  /// تلقائيًا أثناء جريانها.
  static final Set<String> _protectedPaths = <String>{};

  static void protect(File file) => _protectedPaths.add(file.path);

  static void unprotect(File file) => _protectedPaths.remove(file.path);

  /// يعلّم ملفًا كمستخدم الآن فيتقدّم في ترتيب LRU. ترتيب
  /// الإخلاء بوقت آخر تعديل، ووقت الوصول على أندرويد غير
  /// موثوق، فالتشغيل يحدّث وقت التعديل صراحة من هنا.
  static Future<void> markUsed(File file) async {
    try {
      if (await file.exists()) {
        await file.setLastModified(DateTime.now());
      }
    } catch (e) {
      // فشل التعليم لا يكسر تشغيلًا؛ أثره الوحيد أن الملف
      // قد يُخلى أبكر مما يستحق.
      ErrorLog.instance.record(
        'quran audio: mark used failed',
        StackTrace.current,
        kind: 'quran',
        where: 'quran-audio:mark-used',
        errorType: '${e.runtimeType}',
      );
    }
  }

  static final RegExp _cacheFileName = RegExp(
    r'^(surah_(mp3q_)?([a-z0-9-]+_)*\d+|ayah_([a-z0-9-]+_)*\d+)\.mp3$',
  );

  /// كاش توقيتات بالإصدار الحالي (R-09): يدخل السقف
  /// والإخلاء مع الصوت في مجموعة LRU واحدة.
  static final RegExp _timingsCacheFileName = RegExp(
    r'^timings_v(\d+)_[a-z0-9]+(?:[_-][a-z0-9]+)*_\d+\.json$',
  );

  /// بقايا توقيتات بلا إصدار (قبل R-08): لا تُقرأ أبدًا،
  /// فتُكنس عند كل فرض للسقف لا عند فتح سورتها فقط.
  /// يُفحص بعد [_timingsCacheFileName] لأن اسم المُصدَّر
  /// يطابق هذا النمط أيضًا بقراءة `v…` جزءًا من القارئ.
  static final RegExp _timingsLegacyFileName = RegExp(
    r'^timings_[a-z0-9]+(?:[_-][a-z0-9]+)*_\d+\.json$',
  );

  /// يفرض سقف الكاش الإجمالي: يحذف الأقدم استخدامًا (وقت
  /// آخر تعديل) حتى يهبط مجموع ملفات التلاوة (صوتًا
  /// وتوقيتات حالية، R-09) إلى [maxBytes] أو أقل. لا يحذف
  /// أبدًا: ملفًا محميًا ([protect] أو [keepPaths])، ولا
  /// أحدث ملف في الكاش ولو وحده فوق السقف، ولا ملف `.part`
  /// جاريًا (حديث التعديل أو محميًا)؛ `.part` الميت الأقدم
  /// من [kQuranAudioStalePartAge] يُحذف، وبقايا التوقيتات
  /// بلا إصدار أو بإصدار قديم تُكنس ولو تحت السقف.
  /// ملفات غريبة في المجلد ليست للتلاوة فلا تُلمس ولا تُحسب.
  /// يرجّع عدد البايتات المحرّرة، وفشل حذف ملف لا يوقف
  /// الباقي ولا يُفشل تنزيلًا ناجحًا استدعاه.
  static Future<int> enforceCacheLimit({
    int maxBytes = kQuranAudioCacheMaxBytes,
    Set<String> keepPaths = const {},
  }) async {
    final base = await dir();
    if (!await base.exists()) return 0;
    final now = DateTime.now();
    final entries = <({File file, int bytes, DateTime modified})>[];
    var total = 0;
    var freed = 0;
    await for (final entity in base.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      final isPart = name.endsWith('.part');
      final baseName = isPart ? name.substring(0, name.length - 5) : name;
      final timingsVersion = _timingsCacheFileName
          .firstMatch(baseName)
          ?.group(1);
      final isCurrentTimings =
          timingsVersion != null &&
          int.tryParse(timingsVersion) == kQuranTimingsCacheVersion;
      // بقايا توقيتات (بلا إصدار أو بإصدار قديم، R-09):
      // لا تُقرأ أبدًا فتُكنس دائمًا، و`.part` منها كذلك
      // إن مات؛ الجاري منها حديث التعديل فيبقى كأي تنزيل.
      final isTimingsResidue =
          !isCurrentTimings &&
          (timingsVersion != null || _timingsLegacyFileName.hasMatch(baseName));
      if (!isCurrentTimings &&
          !isTimingsResidue &&
          !_cacheFileName.hasMatch(baseName)) {
        continue;
      }
      final stat = await entity.stat();
      // اختفى بين الإدراج والفحص (إخلاء متزامن): لا يُحسب.
      if (stat.type != FileSystemEntityType.file) continue;
      if (isPart || isTimingsResidue) {
        final stale =
            !isPart || now.difference(stat.modified) > kQuranAudioStalePartAge;
        if (stale && !_protectedPaths.contains(entity.path)) {
          freed += await _evictFile(entity, stat.size);
        }
        continue;
      }
      entries.add((file: entity, bytes: stat.size, modified: stat.modified));
      total += stat.size;
    }
    if (total <= maxBytes || entries.length <= 1) return freed;
    entries.sort((a, b) => a.modified.compareTo(b.modified));
    // الأحدث محمي دائمًا: هو غالبًا ما نزّله المستخدم للتوّ
    // أو يشغّله، وحذفه يجعل السقف يلغي آخر فعل له.
    final newestPath = entries.last.file.path;
    for (final entry in entries) {
      if (total <= maxBytes) break;
      final path = entry.file.path;
      if (path == newestPath ||
          keepPaths.contains(path) ||
          _protectedPaths.contains(path)) {
        continue;
      }
      final deleted = await _evictFile(entry.file, entry.bytes);
      freed += deleted;
      total -= deleted;
    }
    return freed;
  }

  /// فرض السقف بعد تنزيل ناجح: أي تعثّر هنا يُسجَّل ولا
  /// يحوّل تنزيلًا اكتمل واعتُمد إلى فشل يُعاد من الصفر.
  static Future<void> _enforceAfterDownload(File downloaded) async {
    try {
      await enforceCacheLimit(keepPaths: {downloaded.path});
    } catch (e) {
      ErrorLog.instance.record(
        'quran audio: cache enforce after download failed',
        StackTrace.current,
        kind: 'quran',
        where: 'quran-audio:cache-enforce',
        errorType: '${e.runtimeType}',
      );
    }
  }

  /// حذف ملف إخلاء واحد: يرجّع حجمه عند النجاح وصفرًا عند
  /// الفشل (يُسجَّل ولا يرمي، فإخلاء جزئي خير من لا إخلاء).
  static Future<int> _evictFile(File file, int bytes) async {
    try {
      await file.delete();
      return bytes;
    } catch (e) {
      ErrorLog.instance.record(
        'quran audio: cache evict failed',
        StackTrace.current,
        kind: 'quran',
        where: 'quran-audio:cache-evict',
        errorType: '${e.runtimeType}',
      );
      return 0;
    }
  }

  static Future<Directory> dir() async {
    final override = debugDirOverride;
    if (override != null) return override;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/$kQuranAudioDirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static String _editionTag(String edition) =>
      edition == kQuranAudioEdition ? '' : '${edition.replaceAll('.', '_')}_';

  static Future<File> fileForSurah(
    int surah, {
    String edition = kQuranAudioEdition,
  }) async {
    // ملفات السورة للقرّاء الخمسة صارت من mp3quran لتطابق
    // توقيتات آياتها؛ بادئة جديدة حتى لا يُقرأ ملف مصدر قديم
    // بتوقيتات ملف آخر.
    final sourceTag = edition.startsWith('ar.') ? 'mp3q_' : '';
    return File(
      '${(await dir()).path}/surah_$sourceTag${_editionTag(edition)}$surah.mp3',
    );
  }

  static Future<File> fileForAyah(
    int globalAyah, {
    String edition = kQuranAudioEdition,
  }) async =>
      File('${(await dir()).path}/ayah_${_editionTag(edition)}$globalAyah.mp3');

  /// الآيات المحفوظة لسورة معيّنة (بالترقيم العام).
  static Future<Set<int>> cachedAyahsOfSurah(
    int surah, {
    String edition = kQuranAudioEdition,
  }) async {
    final first = quranGlobalAyahNumber(surah, 1);
    final last = quranGlobalAyahNumber(surah, quran.getVerseCount(surah));
    final out = <int>{};
    for (var n = first; n <= last; n++) {
      final file = await fileForAyah(n, edition: edition);
      if (await file.exists() &&
          await file.length() >= kQuranAyahAudioMinValidBytes) {
        out.add(n);
      }
    }
    return out;
  }

  /// حذف ملف `.part` بهدوء: فشل الحذف لا يخفي خطأ التنزيل الأصلي.
  static Future<void> _deletePart(File tmp) async {
    try {
      if (await tmp.exists()) await tmp.delete();
    } catch (e) {
      // يبقى للتنظيف اللاحق؛ الخطأ الأصلي أهم، ويُسجَّل هنا
      // حتى لا يبقى صامتًا.
      ErrorLog.instance.record(
        'quran audio: .part delete failed',
        StackTrace.current,
        kind: 'quran',
        where: 'quran-audio:delete-part',
        errorType: '${e.runtimeType}',
      );
    }
  }

  /// ترويسة MP3 صالحة؟ إما وسم ID3 أو مزامنة إطار MPEG
  /// (0xFF ثم ثلاث بتات مزامنة). ردّ خطأ HTML/JSON بحجم مقبول
  /// كان يُحفظ كأنه صوت قبل هذا الفحص.
  static Future<bool> _hasMp3Header(File tmp) async {
    final raf = await tmp.open();
    try {
      final head = await raf.read(3);
      if (head.length < 3) return false;
      final isId3 = head[0] == 0x49 && head[1] == 0x44 && head[2] == 0x33;
      final isFrameSync = head[0] == 0xFF && (head[1] & 0xE0) == 0xE0;
      return isId3 || isFrameSync;
    } finally {
      await raf.close();
    }
  }

  /// تحقق ما بعد التنزيل قبل اعتماد الملف: اكتمال الحجم المعلن
  /// (ملف مقطوع عند contentLength معروف يُرفض ولو تجاوز الحد
  /// الأدنى)، والحد الأدنى، وترويسة MP3.
  static Future<void> _validateDownloaded(
    File tmp, {
    required int received,
    required int total,
    required int minBytes,
  }) async {
    if (total > 0 && received != total) {
      throw const QuranAudioException('truncated');
    }
    if (received < minBytes) {
      throw const QuranAudioException('short_body');
    }
    if (!await _hasMp3Header(tmp)) {
      throw const QuranAudioException('invalid_mp3');
    }
  }

  /// تنزيل آية واحدة (نفس القواعد: ملف مؤقت ثم إعادة تسمية).
  static Future<File> downloadAyah(
    int globalAyah, {
    String edition = kQuranAudioEdition,
    void Function(int received, int total)? onProgress,
  }) async {
    final file = await fileForAyah(globalAyah, edition: edition);
    final tmp = File('${file.path}.part');
    protect(file);
    protect(tmp);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client
          .getUrl(Uri.parse(quranAyahAudioUrl(globalAyah, edition: edition)))
          .timeout(const Duration(seconds: 20));
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw QuranAudioException('http_${res.statusCode}');
      }
      final total = res.contentLength > 0 ? res.contentLength : 0;
      final sink = tmp.openWrite();
      var received = 0;
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 40))) {
          received += chunk.length;
          if (received > kQuranAyahAudioMaxBytes) {
            throw const QuranAudioException('too_large');
          }
          sink.add(chunk);
          onProgress?.call(received, total);
        }
      } finally {
        await sink.close();
      }
      await _validateDownloaded(
        tmp,
        received: received,
        total: total,
        minBytes: kQuranAyahAudioMinValidBytes,
      );
      if (await file.exists()) await file.delete();
      await tmp.rename(file.path);
      // سقف الكاش الإجمالي بعد كل تنزيل، والملف الجديد محمي.
      await _enforceAfterDownload(file);
      return file;
    } catch (e) {
      // أي فشل (شبكة/مهلة/حجم/تحقق) لا يترك `.part` وراءه،
      // ويُسجَّل قبل إعادة رميه لمن نادى.
      ErrorLog.instance.record(
        'quran audio: ayah download failed',
        StackTrace.current,
        kind: 'quran',
        where: 'quran-audio:download-ayah',
        errorType: '${e.runtimeType}',
      );
      await _deletePart(tmp);
      rethrow;
    } finally {
      unprotect(file);
      unprotect(tmp);
      client.close(force: true);
    }
  }

  /// حذف آية محفوظة واحدة بالترقيم العام.
  static Future<void> deleteAyah(
    int globalAyah, {
    String edition = kQuranAudioEdition,
  }) async {
    final file = await fileForAyah(globalAyah, edition: edition);
    if (await file.exists()) await file.delete();
    final part = File('${file.path}.part');
    if (await part.exists()) await part.delete();
  }

  /// حذف كل آيات سورة.
  static Future<void> deleteAyahsOfSurah(
    int surah, {
    String edition = kQuranAudioEdition,
  }) async {
    final first = quranGlobalAyahNumber(surah, 1);
    final last = quranGlobalAyahNumber(surah, quran.getVerseCount(surah));
    for (var n = first; n <= last; n++) {
      final file = await fileForAyah(n, edition: edition);
      if (await file.exists()) await file.delete();
    }
  }

  /// هل السورة محفوظة كاملة وصالحة؟
  static Future<bool> isDownloaded(
    int surah, {
    String edition = kQuranAudioEdition,
  }) async {
    final file = await fileForSurah(surah, edition: edition);
    if (!await file.exists()) return false;
    return await file.length() >= kQuranAudioMinValidBytes;
  }

  /// السور المحفوظة حاليًا.
  static Future<Set<int>> downloadedSurahs({
    String edition = kQuranAudioEdition,
  }) async {
    final base = await dir();
    final out = <int>{};
    await for (final entity in base.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      final sourceTag = edition.startsWith('ar.') ? 'mp3q_' : '';
      final match = RegExp(
        '^surah_$sourceTag${_editionTag(edition)}([0-9]+)[.]mp3\$',
      ).firstMatch(name);
      if (match == null) continue;
      if (await entity.length() < kQuranAudioMinValidBytes) continue;
      final surah = int.tryParse(match.group(1)!);
      if (surah != null && surah >= 1 && surah <= 114) out.add(surah);
    }
    return out;
  }

  /// إجمالي ما تشغله التلاوة على الجهاز.
  static Future<int> totalBytes() async {
    final base = await dir();
    var total = 0;
    await for (final entity in base.list()) {
      if (entity is File) total += await entity.length();
    }
    return total;
  }

  static Future<void> deleteSurah(
    int surah, {
    String edition = kQuranAudioEdition,
  }) async {
    final file = await fileForSurah(surah, edition: edition);
    if (await file.exists()) await file.delete();
    final part = File('${file.path}.part');
    if (await part.exists()) await part.delete();
  }

  static Future<void> deleteAll() async {
    final base = await dir();
    if (!await base.exists()) return;
    await for (final entity in base.list()) {
      if (entity is File) await entity.delete();
    }
  }

  /// تنزيل سورة كاملة مع تقدّم بالبايت. يرجّع الملف بعد التحقق من
  /// الحجم؛ ويرمي [QuranAudioException] بالسبب عند الفشل.
  static Future<File> downloadSurah(
    int surah, {
    String edition = kQuranAudioEdition,
    void Function(int received, int total)? onProgress,
  }) async {
    final file = await fileForSurah(surah, edition: edition);
    final part = File('${file.path}.part');
    protect(file);
    protect(part);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      Object? lastError;
      File? tmp;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          final req = await client
              .getUrl(Uri.parse(quranSurahAudioUrl(surah, edition: edition)))
              .timeout(const Duration(seconds: 20));
          final res = await req.close().timeout(const Duration(seconds: 30));
          if (res.statusCode != 200) {
            lastError = QuranAudioException('http_${res.statusCode}');
            continue;
          }
          final total = res.contentLength > 0 ? res.contentLength : 0;
          tmp = File('${file.path}.part');
          final sink = tmp.openWrite();
          var received = 0;
          var tooBig = false;
          try {
            await for (final chunk in res.timeout(
              const Duration(seconds: 40),
            )) {
              received += chunk.length;
              if (received > kQuranSurahAudioMaxBytes) {
                tooBig = true;
                break;
              }
              sink.add(chunk);
              onProgress?.call(received, total);
            }
          } finally {
            await sink.close();
          }
          if (tooBig) {
            throw const QuranAudioException('too_large');
          }
          // مقطوع/قصير/ليس MP3: يرمي، فيحذف catch ملف `.part`
          // وتُعاد المحاولة كأي فشل تنزيل آخر.
          await _validateDownloaded(
            tmp,
            received: received,
            total: total,
            minBytes: kQuranAudioMinValidBytes,
          );
          if (await file.exists()) await file.delete();
          await tmp.rename(file.path);
          // سقف الكاش الإجمالي بعد كل تنزيل، والملف الجديد محمي.
          await _enforceAfterDownload(file);
          return file;
        } catch (e) {
          lastError = e;
          // لا `.part` باقيًا بعد أي محاولة فاشلة، مهما كان السبب.
          if (tmp != null) await _deletePart(tmp);
        }
      }
      throw lastError is QuranAudioException
          ? lastError
          : const QuranAudioException('download_failed');
    } finally {
      unprotect(file);
      unprotect(part);
      client.close(force: true);
    }
  }
}

// بيانات اختيار الشيخ والتلاوة من المصحف (أسماء وتلاوات
// ثنائية اللغة كما في كتالوج التلاوات، بيانات لا نص واجهة؛
// نصوص المنتقي نفسها في ARB).

/// تلاوة واحدة قابلة للاختيار من المصحف نفسه: إصدارها
/// المحفوظ، واسمها المعروض، وسورها المتاحة فعلًا، وقاعدة
/// ملفات سورتها الكاملة إن كانت جلسة كتالوج (مجوّد/نادر/
/// مرتل المنشاوي) لا مرتل التسعة.
class MushafRecitationOption {
  final String edition;
  final String labelAr;
  final String labelEn;

  /// السور المتاحة في هذه التلاوة؛ null يعني المصحف كله.
  final List<int>? surahs;

  /// قاعدة ملف السورة الكاملة الموثقة في كتالوج التلاوات
  /// لجلسات المجالس، وnull لمرتل التسعة (رابط آية مباشر).
  final String? surahBaseUrl;

  const MushafRecitationOption({
    required this.edition,
    required this.labelAr,
    required this.labelEn,
    this.surahs,
    this.surahBaseUrl,
  });

  bool get isMajlisSession => surahBaseUrl != null;

  bool coversSurah(int surah) => surahs == null || surahs!.contains(surah);

  /// كود التلاوة الرسمي عند mp3quran من قاعدة ملفات
  /// الجلسة (…/audio/الاسم/rN/ ← الاسم/rN) لخدمة
  /// توقيتات الآيات، كما في كتالوج التلاوات نفسه.
  String? get timingsCode {
    final base = surahBaseUrl;
    if (base == null) return null;
    final match = RegExp(r'/audio/([^/]+)/(r\d+)/$').firstMatch(base);
    if (match == null) return null;
    return '${match.group(1)}/${match.group(2)}';
  }

  String surahUrl(int surah) =>
      '$surahBaseUrl${surah.toString().padLeft(3, '0')}.mp3';
}

/// شيخ واحد بكل تلاواته كما في قسم التلاوات: صورة دائرية
/// موثقة إن وُجدت، وإلا بديل حرفي، وتلاواته للاختيار.
class MushafSheikhOption {
  final String nameAr;
  final String nameEn;
  final String? photoAsset;
  final List<MushafRecitationOption> recitations;

  const MushafSheikhOption({
    required this.nameAr,
    required this.nameEn,
    required this.photoAsset,
    required this.recitations,
  });
}

/// جلسات كتالوج التلاوات العشر (recitations_catalog.dart)
/// بنفس الإصدارات والقواعد والتغطية، مكررة هنا لأن ملف
/// القارئ جزء من مكتبة quran_screen التي لا تستورد
/// الكتالوج، واختبار التكافؤ يمنع انحراف النسختين.
const List<
  ({
    String edition,
    String nameAr,
    String nameEn,
    String styleAr,
    String labelEn,
    String baseUrl,
    List<int>? surahs,
  })
>
_mushafMajlisSessions = [
  (
    edition: 'mp3quran.majlis.minshawi-murattal',
    nameAr: 'محمد صديق المنشاوي',
    nameEn: 'Mohamed Siddiq Al-Minshawi',
    styleAr: 'المصحف المرتل كاملًا',
    labelEn: 'Complete murattal mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.minshawi-mujawwad',
    nameAr: 'محمد صديق المنشاوي',
    nameEn: 'Mohamed Siddiq Al-Minshawi',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.minshawi-1387',
    nameAr: 'محمد صديق المنشاوي',
    nameEn: 'Mohamed Siddiq Al-Minshawi',
    styleAr: 'تسجيل عام 1387هـ/1967م',
    labelEn: '1387 AH recording',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r4/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.husary-mujawwad',
    nameAr: 'محمود خليل الحصري',
    nameEn: 'Mahmoud Khalil Al-Husary',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.abdulbasit-mujawwad',
    nameAr: 'عبد الباسط عبد الصمد',
    nameEn: 'Abdul Basit Abdul Samad',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r1/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.mustafa-ismail-mujawwad',
    nameAr: 'مصطفى إسماعيل',
    nameEn: 'Mustafa Ismail',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/mustafa-ismail/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.banna-mujawwad',
    nameAr: 'محمود علي البنا',
    nameEn: 'Mahmoud Ali Al-Banna',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-banna/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.tablawi-mujawwad',
    nameAr: 'محمد محمود الطبلاوي',
    nameEn: 'Mohamed Mahmoud Al-Tablawi',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-tablawi/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.refaat-mujawwad',
    nameAr: 'محمد رفعت',
    nameEn: 'Mohamed Refaat',
    styleAr: 'تلاوات مجوّدة · 30 سورة',
    labelEn: 'Mujawwad recitations · 30 surahs',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-refaat/r1/',
    surahs: [
      1, 10, 11, 12, 17, 18, 19, 20, 48, 54, 55, 56, 69, 72, 73, //
      75, 76, 77, 78, 79, 81, 82, 83, 85, 86, 87, 88, 89, 96, 98, 100,
    ],
  ),
  (
    edition: 'mp3quran.majlis.sayyad-mujawwad',
    nameAr: 'شعبان الصياد',
    nameEn: 'Shaban Al-Sayyad',
    styleAr: 'تلاوات مجوّدة · 65 سورة',
    labelEn: 'Mujawwad recitations · 65 surahs',
    baseUrl: 'https://cdn.mp3quran.net/audio/shaban-sayyad/r1/',
    surahs: [
      1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, //
      18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32,
      33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47,
      48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62,
      63, 64, 65,
    ],
  ),
];

MushafRecitationOption _mushafSessionOption(
  ({
    String edition,
    String nameAr,
    String nameEn,
    String styleAr,
    String labelEn,
    String baseUrl,
    List<int>? surahs,
  })
  session,
) => MushafRecitationOption(
  edition: session.edition,
  labelAr: session.styleAr,
  labelEn: session.labelEn,
  surahs: session.surahs,
  surahBaseUrl: session.baseUrl,
);

/// كل شيوخ قسم التلاوات للاختيار من المصحف: مرتل التسعة
/// أولًا بتلاواتهم المكررة من الكتالوج، ثم شيوخ المجالس
/// وحدهم — ١٥ شيخًا و١٩ تلاوة، بنفس ترتيب القسم نفسه.
List<MushafSheikhOption> get kMushafSheikhOptions {
  final out = <MushafSheikhOption>[];
  for (final reciter in kQuranReciters) {
    out.add(
      MushafSheikhOption(
        nameAr: reciter.nameAr,
        nameEn: reciter.nameEn,
        photoAsset: reciter.photoAsset,
        recitations: [
          MushafRecitationOption(
            edition: reciter.edition,
            labelAr: 'المصحف المرتل كاملًا',
            labelEn: 'Complete murattal mushaf',
          ),
          for (final session in _mushafMajlisSessions.where(
            (s) => s.nameAr == reciter.nameAr,
          ))
            _mushafSessionOption(session),
        ],
      ),
    );
  }
  final seen = out.map((s) => s.nameAr).toSet();
  for (final session in _mushafMajlisSessions) {
    if (!seen.add(session.nameAr)) continue;
    out.add(
      MushafSheikhOption(
        nameAr: session.nameAr,
        nameEn: session.nameEn,
        // لا صورة موثقة لشيوخ المجالس وحدهم في أصول
        // التطبيق، فيُعرض البديل الحرفي كما في القسم.
        photoAsset: null,
        recitations: [
          for (final s in _mushafMajlisSessions.where(
            (s) => s.nameAr == session.nameAr,
          ))
            _mushafSessionOption(s),
        ],
      ),
    );
  }
  return out;
}

/// تلاوة إصدار محفوظ وشيخها، أو null لإصدار غير معروف.
(MushafSheikhOption, MushafRecitationOption)? mushafSheikhRecitationForEdition(
  String edition,
) {
  for (final sheikh in kMushafSheikhOptions) {
    for (final recitation in sheikh.recitations) {
      if (recitation.edition == edition) return (sheikh, recitation);
    }
  }
  return null;
}
