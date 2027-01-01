import 'package:quran/quran.dart' as quran;

enum AudioCatalogType { murattal, mujawwad, rare, tawashih }

enum TawashihCategory { all, fajr, ramadan, madih }

class AudioCatalogItem {
  final String id;
  final String title;
  final String? titleEn;
  final String performer;
  final String? performerEn;
  final AudioCatalogType type;
  final int? surah;
  final int? year;
  final String? occasion;
  final String streamUrl;
  final String source;
  final String sourceUrl;
  final String? artworkAsset;
  final bool live;
  final TawashihCategory? category;
  final String? edition;
  final String? rightsNote;
  final Duration? duration;

  const AudioCatalogItem({
    required this.id,
    required this.title,
    this.titleEn,
    required this.performer,
    this.performerEn,
    required this.type,
    this.surah,
    this.year,
    this.occasion,
    required this.streamUrl,
    required this.source,
    required this.sourceUrl,
    this.artworkAsset,
    this.live = false,
    this.category,
    this.edition,
    this.rightsNote,
    this.duration,
  });

  String get reciter => performerEn ?? performer;
  String get sourceAndRights => '$source · رابط بثّ موثّق من الكتالوج';
}

class MajlisSession {
  final String id;
  final String edition;
  final String reciterAr;
  final String reciterEn;
  final String style;
  final String baseUrl;
  final List<int> surahs;
  final int? year;
  final String? occasion;
  final String source;

  const MajlisSession({
    required this.id,
    required this.edition,
    required this.reciterAr,
    required this.reciterEn,
    required this.style,
    required this.baseUrl,
    required this.surahs,
    this.year,
    this.occasion,
    this.source = 'MP3Quran API v3',
  });
}

const _allSurahs = <int>[
  1,
  2,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
  16,
  17,
  18,
  19,
  20,
  21,
  22,
  23,
  24,
  25,
  26,
  27,
  28,
  29,
  30,
  31,
  32,
  33,
  34,
  35,
  36,
  37,
  38,
  39,
  40,
  41,
  42,
  43,
  44,
  45,
  46,
  47,
  48,
  49,
  50,
  51,
  52,
  53,
  54,
  55,
  56,
  57,
  58,
  59,
  60,
  61,
  62,
  63,
  64,
  65,
  66,
  67,
  68,
  69,
  70,
  71,
  72,
  73,
  74,
  75,
  76,
  77,
  78,
  79,
  80,
  81,
  82,
  83,
  84,
  85,
  86,
  87,
  88,
  89,
  90,
  91,
  92,
  93,
  94,
  95,
  96,
  97,
  98,
  99,
  100,
  101,
  102,
  103,
  104,
  105,
  106,
  107,
  108,
  109,
  110,
  111,
  112,
  113,
  114,
];
const _refaatSurahs = [
  1,
  10,
  11,
  12,
  17,
  18,
  19,
  20,
  48,
  54,
  55,
  56,
  69,
  72,
  73,
  75,
  76,
  77,
  78,
  79,
  81,
  82,
  83,
  85,
  86,
  87,
  88,
  89,
  96,
  98,
  100,
];
const _sayyadSurahs = [
  1,
  2,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
  16,
  17,
  18,
  19,
  20,
  21,
  22,
  23,
  24,
  25,
  26,
  27,
  28,
  29,
  30,
  31,
  32,
  33,
  34,
  35,
  36,
  37,
  38,
  39,
  40,
  41,
  42,
  43,
  44,
  45,
  46,
  47,
  48,
  49,
  50,
  51,
  52,
  53,
  54,
  55,
  56,
  57,
  58,
  59,
  60,
  61,
  62,
  63,
  64,
  65,
];

const kMajlisSessions = <MajlisSession>[
  // مرتل المنشاوي من كتالوج MP3Quran v3 نفسه (moshaf 112:
  // «حفص عن عاصم - مرتل»، 114 سورة)؛ تحقق حي 2027-01-01.
  MajlisSession(
    id: 'minshawi-murattal',
    edition: 'mp3quran.majlis.minshawi-murattal',
    reciterAr: 'محمد صديق المنشاوي',
    reciterEn: 'Mohamed Siddiq Al-Minshawi',
    style: 'المصحف المرتل كاملًا',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/',
    surahs: _allSurahs,
  ),
  MajlisSession(
    id: 'minshawi-mujawwad',
    edition: 'mp3quran.majlis.minshawi-mujawwad',
    reciterAr: 'محمد صديق المنشاوي',
    reciterEn: 'Mohamed Siddiq Al-Minshawi',
    style: 'المصحف المجوّد',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r2/',
    surahs: _allSurahs,
  ),
  MajlisSession(
    id: 'minshawi-1387',
    edition: 'mp3quran.majlis.minshawi-1387',
    reciterAr: 'محمد صديق المنشاوي',
    reciterEn: 'Mohamed Siddiq Al-Minshawi',
    style: 'تسجيل عام 1387هـ/1967م',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r4/',
    surahs: _allSurahs,
    year: 1387,
    occasion: '1967م',
  ),
  MajlisSession(
    id: 'husary-mujawwad',
    edition: 'mp3quran.majlis.husary-mujawwad',
    reciterAr: 'محمود خليل الحصري',
    reciterEn: 'Mahmoud Khalil Al-Husary',
    style: 'المصحف المجوّد',
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r2/',
    surahs: _allSurahs,
  ),
  MajlisSession(
    id: 'abdulbasit-mujawwad',
    edition: 'mp3quran.majlis.abdulbasit-mujawwad',
    reciterAr: 'عبد الباسط عبد الصمد',
    reciterEn: 'Abdul Basit Abdul Samad',
    style: 'المصحف المجوّد',
    baseUrl: 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r1/',
    surahs: _allSurahs,
  ),
  MajlisSession(
    id: 'mustafa-ismail-mujawwad',
    edition: 'mp3quran.majlis.mustafa-ismail-mujawwad',
    reciterAr: 'مصطفى إسماعيل',
    reciterEn: 'Mustafa Ismail',
    style: 'المصحف المجوّد',
    baseUrl: 'https://cdn.mp3quran.net/audio/mustafa-ismail/r2/',
    surahs: _allSurahs,
  ),
  MajlisSession(
    id: 'banna-mujawwad',
    edition: 'mp3quran.majlis.banna-mujawwad',
    reciterAr: 'محمود علي البنا',
    reciterEn: 'Mahmoud Ali Al-Banna',
    style: 'المصحف المجوّد',
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-banna/r2/',
    surahs: _allSurahs,
  ),
  MajlisSession(
    id: 'tablawi-mujawwad',
    edition: 'mp3quran.majlis.tablawi-mujawwad',
    reciterAr: 'محمد محمود الطبلاوي',
    reciterEn: 'Mohamed Mahmoud Al-Tablawi',
    style: 'المصحف المجوّد',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-tablawi/r2/',
    surahs: _allSurahs,
  ),
  MajlisSession(
    id: 'refaat-mujawwad',
    edition: 'mp3quran.majlis.refaat-mujawwad',
    reciterAr: 'محمد رفعت',
    reciterEn: 'Mohamed Refaat',
    style: 'تلاوات مجوّدة',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-refaat/r1/',
    surahs: _refaatSurahs,
  ),
  MajlisSession(
    id: 'sayyad-mujawwad',
    edition: 'mp3quran.majlis.sayyad-mujawwad',
    reciterAr: 'شعبان الصياد',
    reciterEn: 'Shaban Al-Sayyad',
    style: 'تلاوات مجوّدة',
    baseUrl: 'https://cdn.mp3quran.net/audio/shaban-sayyad/r1/',
    surahs: _sayyadSurahs,
  ),
];

const kTawashihPerformers = <(String, String)>[
  ('سيد النقشبندي', 'Sayed Al-Naqshbandi'),
  ('نصر الدين طوبار', 'Nasr El-Din Toubaar'),
  ('محمد عمران', 'Mohamed Omran'),
  ('طه الفشني', 'Taha Al-Fashni'),
];

/// بثوث تبويب «بثوث هادئة»: إذاعة القرآن الكريم من القاهرة
/// أولًا ثم بثوث QuranGo الموضوعية. تحقق حي بطلب GET محدود
/// 2027-01-01: الستة ترد 200 audio/mpeg (رابط القاهرة يحوّل
/// 302 إلى عقدة RadioJar ثم يبث؛ HEAD لا يصلح للفحص).
const kTawashihRadios = <AudioCatalogItem>[
  AudioCatalogItem(
    id: 'radio-cairo-quran',
    title: 'إذاعة القرآن الكريم من القاهرة',
    titleEn: 'Quran Radio from Cairo',
    performer: 'بث إذاعي حي',
    type: AudioCatalogType.tawashih,
    streamUrl: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
    source: 'إذاعة القرآن الكريم من القاهرة · RadioJar',
    sourceUrl: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
    live: true,
    category: TawashihCategory.all,
  ),
  AudioCatalogItem(
    id: 'radio-athkar-sabah',
    title: 'أذكار الصباح',
    titleEn: 'Morning Athkar',
    performer: 'بث إذاعي حي',
    type: AudioCatalogType.tawashih,
    streamUrl: 'https://backup.qurango.net/radio/athkar_sabah',
    source: 'QuranGo Radio',
    sourceUrl: 'https://www.mp3quran.net/api/v3/radios?language=ar',
    live: true,
    category: TawashihCategory.fajr,
  ),
  AudioCatalogItem(
    id: 'radio-athkar-masa',
    title: 'أذكار المساء',
    titleEn: 'Evening Athkar',
    performer: 'بث إذاعي حي',
    type: AudioCatalogType.tawashih,
    streamUrl: 'https://backup.qurango.net/radio/athkar_masa',
    source: 'QuranGo Radio',
    sourceUrl: 'https://www.mp3quran.net/api/v3/radios?language=ar',
    live: true,
    category: TawashihCategory.all,
  ),
  AudioCatalogItem(
    id: 'radio-roqiah',
    title: 'الرقية الشرعية',
    titleEn: 'Ruqyah',
    performer: 'بث إذاعي حي',
    type: AudioCatalogType.tawashih,
    streamUrl: 'https://backup.qurango.net/radio/roqiah',
    source: 'QuranGo Radio',
    sourceUrl: 'https://www.mp3quran.net/api/v3/radios?language=ar',
    live: true,
    category: TawashihCategory.all,
  ),
  AudioCatalogItem(
    id: 'radio-eid',
    title: 'تكبيرات العيد',
    titleEn: 'Eid Takbeers',
    performer: 'بث إذاعي حي',
    type: AudioCatalogType.tawashih,
    streamUrl: 'https://backup.qurango.net/radio/eid',
    source: 'QuranGo Radio',
    sourceUrl: 'https://www.mp3quran.net/api/v3/radios?language=ar',
    live: true,
    category: TawashihCategory.all,
  ),
  AudioCatalogItem(
    id: 'radio-mix',
    title: 'إذاعة متنوعة',
    titleEn: 'Quran Radio Mix',
    performer: 'بث إذاعي حي',
    type: AudioCatalogType.tawashih,
    streamUrl: 'https://backup.qurango.net/radio/mix',
    source: 'QuranGo Radio',
    sourceUrl: 'https://www.mp3quran.net/api/v3/radios?language=ar',
    live: true,
    category: TawashihCategory.all,
  ),
];

final List<AudioCatalogItem> kMajlisCatalog = List.unmodifiable([
  for (final session in kMajlisSessions)
    for (final surah in session.surahs)
      AudioCatalogItem(
        id: 'majlis:${session.id}:$surah',
        title: quranSurahNameAr(surah),
        titleEn: quran.getSurahName(surah),
        performer: session.reciterAr,
        performerEn: session.reciterEn,
        type: session.style.contains('مرتل')
            ? AudioCatalogType.murattal
            : session.year == null
            ? AudioCatalogType.mujawwad
            : AudioCatalogType.rare,
        surah: surah,
        year: session.year,
        occasion: session.occasion,
        streamUrl: '${session.baseUrl}${surah.toString().padLeft(3, '0')}.mp3',
        source: session.source,
        sourceUrl: 'https://www.mp3quran.net/api/v3/reciters?language=ar',
        artworkAsset: _majlisPhoto(session.reciterAr),
        edition: session.edition,
      ),
]);

final List<AudioCatalogItem> kAudioCatalog = List.unmodifiable([
  ...kMajlisCatalog,
  ...kTawashihRadios,
]);

final Map<String, AudioCatalogItem> _catalogById = Map.unmodifiable({
  for (final item in kAudioCatalog) item.id: item,
});

AudioCatalogItem? catalogItemById(String id) => _catalogById[id];

AudioCatalogItem? majlisItemFor(String edition, int surah) {
  const prefix = 'mp3quran.majlis.';
  if (!edition.startsWith(prefix)) return null;
  return catalogItemById('majlis:${edition.substring(prefix.length)}:$surah');
}

String? _majlisPhoto(String name) => switch (name) {
  'محمود خليل الحصري' => 'assets/images/reciters/husary.jpg',
  'عبد الباسط عبد الصمد' => 'assets/images/reciters/abdulbasit.jpg',
  _ => null,
};

String quranSurahNameAr(int surah) {
  return quran.getSurahNameArabic(surah);
}

String _searchText(String input) => normalizeCatalogArabic(input);

String normalizeCatalogArabic(String input) => input
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll('ؤ', 'و')
    .replaceAll('ئ', 'ي')
    .replaceAll('\u0640', '')
    .toLowerCase()
    .trim();

List<AudioCatalogItem> searchAudioCatalog(String query) {
  final needle = _searchText(query);
  if (needle.isEmpty) return const [];
  return kAudioCatalog
      .where(
        (item) =>
            _searchText(item.title).contains(needle) ||
            _searchText(item.performer).contains(needle) ||
            _searchText(item.performerEn ?? '').contains(needle) ||
            _searchText(item.titleEn ?? '').contains(needle) ||
            _searchText(item.source).contains(needle) ||
            (item.year?.toString().contains(needle) ?? false) ||
            _searchText(item.occasion ?? '').contains(needle) ||
            (item.surah?.toString() == needle),
      )
      .toList();
}

List<(String, String)> searchTawashihPerformers(String query) {
  final needle = _searchText(query);
  if (needle.isEmpty) return const [];
  return kTawashihPerformers
      .where(
        (performer) =>
            _searchText(performer.$1).contains(needle) ||
            _searchText(performer.$2).contains(needle),
      )
      .toList();
}

Map<String, List<AudioCatalogItem>> groupedAudioSearch(String query) {
  final matches = searchAudioCatalog(query);
  return {
    'majlis': matches
        .where((item) => item.type != AudioCatalogType.tawashih)
        .toList(),
    'tawashih': matches
        .where((item) => item.type == AudioCatalogType.tawashih)
        .toList(),
  };
}

/// جلسة كتالوج بإصدارها، أو null لتلاوة مرتل التسعة.
MajlisSession? majlisSessionForEdition(String edition) {
  for (final session in kMajlisSessions) {
    if (session.edition == edition) return session;
  }
  return null;
}

/// كود تلاوة mp3quran الرسمي من قاعدة ملفات الجلسة
/// (…/audio/الاسم/rN/ ← الاسم/rN) لخدمات clip والتوقيتات.
String? majlisTimingsCode(MajlisSession session) {
  final match = RegExp(r'/audio/([^/]+)/(r\d+)/$').firstMatch(session.baseUrl);
  if (match == null) return null;
  return '${match.group(1)}/${match.group(2)}';
}

int get kMajlisCatalogCount => kMajlisCatalog.length;
