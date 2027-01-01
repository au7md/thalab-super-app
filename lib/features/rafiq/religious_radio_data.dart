// Curated religious radio stations.
//
// Every station below was verified live on 2027-01-01 (Cairo time) with a
// size-limited GET request returning HTTP 200 and an audio/* content type.
// Stations whose streams were dead or undocumented are not listed at all:
// no name is shown without a working broadcast behind it.

enum RadioStationGroup { official, sheikhs, calm }

bool isAllowedRadioStreamUrl(Uri uri) =>
    uri.scheme == 'https' &&
    (uri.host == 'backup.qurango.net' ||
        uri.host == 'qurango.net' ||
        uri.host == 'stream.radiojar.com') &&
    uri.userInfo.isEmpty &&
    (!uri.hasPort || uri.port == 443);

class RadioStation {
  const RadioStation({
    required this.id,
    required this.name,
    required this.nameEn,
    required this.group,
    required this.metaAr,
    required this.metaEn,
    required this.streamUrl,
    required this.sourceName,
    required this.sourceUrl,
    required this.letter,
    required this.colorA,
    required this.colorB,
  });

  final String id;
  final String name;
  final String nameEn;
  final RadioStationGroup group;
  final String metaAr;
  final String metaEn;
  final String streamUrl;
  final String sourceName;
  final String sourceUrl;
  final String letter;
  final int colorA;
  final int colorB;

  String title({required bool arabic}) => arabic ? name : nameEn;
  String meta({required bool arabic}) => arabic ? metaAr : metaEn;
}

const radioCatalogSource = 'MP3Quran.net';

const List<RadioStation> curatedRadioStations = [
  RadioStation(
    id: 'cairo',
    name: 'إذاعة القرآن الكريم من القاهرة',
    nameEn: 'Quran Radio from Cairo',
    group: RadioStationGroup.official,
    metaAr: 'مصر · تلاوات وبرامج على مدار اليوم · 98.2 FM القاهرة الكبرى',
    metaEn:
        'Egypt · Recitations and programmes all day · 98.2 FM Greater Cairo',
    streamUrl: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
    sourceName: 'البث المباشر للإذاعة المصرية عبر RadioJar',
    sourceUrl: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
    letter: 'ق',
    colorA: 0xFF2A7A72,
    colorB: 0xFF123F3C,
  ),
  RadioStation(
    id: 'saudi',
    name: 'إذاعة القرآن الكريم من السعودية',
    nameEn: 'Quran Radio from Saudi Arabia',
    group: RadioStationGroup.official,
    metaAr: 'مكة المكرمة · تلاوات وبرامج دينية',
    metaEn: 'Makkah · Recitations and religious programmes',
    streamUrl: 'https://stream.radiojar.com/0tpy1h0kxtzuv',
    sourceName: 'MP3Quran.net · RadioJar',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'س',
    colorA: 0xFF3D7A63,
    colorB: 0xFF1D4034,
  ),
  RadioStation(
    id: 'minshawi',
    name: 'إذاعة الشيخ محمد صديق المنشاوي',
    nameEn: 'Sheikh Mohamed Siddiq El-Minshawi Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/mohammed_siddiq_alminshawi',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'م',
    colorA: 0xFFC99A4A,
    colorB: 0xFF7A5514,
  ),
  RadioStation(
    id: 'minshawi-mojawwad',
    name: 'إذاعة الشيخ محمد صديق المنشاوي مجوّد',
    nameEn: 'Sheikh Mohamed Siddiq El-Minshawi (Mujawwad) Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مجوّد',
    metaEn: 'Mujawwad',
    streamUrl:
        'https://backup.qurango.net/radio/mohammed_siddiq_alminshawi_mojawwad',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'م',
    colorA: 0xFFB98A3E,
    colorB: 0xFF6B4A12,
  ),
  RadioStation(
    id: 'hussary',
    name: 'إذاعة الشيخ محمود خليل الحصري',
    nameEn: 'Sheikh Mahmoud Khalil Al-Hussary Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'المصحف المرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/mahmoud_khalil_alhussary',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ح',
    colorA: 0xFF2A7A72,
    colorB: 0xFF123F3C,
  ),
  RadioStation(
    id: 'hussary-mojawwad',
    name: 'إذاعة الشيخ محمود خليل الحصري مجوّد',
    nameEn: 'Sheikh Mahmoud Khalil Al-Hussary (Mujawwad) Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مجوّد',
    metaEn: 'Mujawwad',
    streamUrl:
        'https://backup.qurango.net/radio/mahmoud_khalil_alhussary_mojawwad',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ح',
    colorA: 0xFF256B64,
    colorB: 0xFF0F3532,
  ),
  RadioStation(
    id: 'basit',
    name: 'إذاعة الشيخ عبد الباسط عبد الصمد',
    nameEn: 'Sheikh Abdul Basit Abdul Samad Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/abdulbasit_abdulsamad',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ع',
    colorA: 0xFF4A5A94,
    colorB: 0xFF242E52,
  ),
  RadioStation(
    id: 'basit-mojawwad',
    name: 'إذاعة الشيخ عبد الباسط عبد الصمد مجوّد',
    nameEn: 'Sheikh Abdul Basit Abdul Samad (Mujawwad) Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مجوّد',
    metaEn: 'Mujawwad',
    streamUrl:
        'https://backup.qurango.net/radio/abdulbasit_abdulsamad_mojawwad',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ع',
    colorA: 0xFF42508A,
    colorB: 0xFF1E2747,
  ),
  RadioStation(
    id: 'mustafa-ismail',
    name: 'إذاعة الشيخ مصطفى إسماعيل',
    nameEn: 'Sheikh Mustafa Ismail Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'تلاوات مجوّدة',
    metaEn: 'Mujawwad recitations',
    streamUrl: 'https://backup.qurango.net/radio/mustafa_ismail',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'م',
    colorA: 0xFF7D639E,
    colorB: 0xFF44305E,
  ),
  RadioStation(
    id: 'banna',
    name: 'إذاعة الشيخ محمود علي البنا',
    nameEn: 'Sheikh Mahmoud Ali Al-Banna Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/mahmoud_ali__albanna',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ب',
    colorA: 0xFF8A5A33,
    colorB: 0xFF4E3018,
  ),
  RadioStation(
    id: 'tablawi',
    name: 'إذاعة الشيخ محمد الطبلاوي',
    nameEn: 'Sheikh Mohamed El-Tablawi Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/mohammad_altablaway',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ط',
    colorA: 0xFF6B7A4A,
    colorB: 0xFF39431F,
  ),
  RadioStation(
    id: 'afasy',
    name: 'إذاعة الشيخ مشاري راشد العفاسي',
    nameEn: 'Sheikh Mishary Rashid Alafasy Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'المصحف المرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/mishary_alafasi',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ع',
    colorA: 0xFF2A8A7D,
    colorB: 0xFF14524A,
  ),
  RadioStation(
    id: 'muaiqly',
    name: 'إذاعة الشيخ ماهر المعيقلي',
    nameEn: 'Sheikh Maher Al-Muaiqly Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'تلاوات الحرم',
    metaEn: 'Haram recitations',
    streamUrl: 'https://backup.qurango.net/radio/maher',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'م',
    colorA: 0xFFA8842F,
    colorB: 0xFF5F4A1C,
  ),
  RadioStation(
    id: 'sudais',
    name: 'إذاعة الشيخ عبد الرحمن السديس',
    nameEn: 'Sheikh Abdul Rahman Al-Sudais Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'تلاوات الحرم',
    metaEn: 'Haram recitations',
    streamUrl: 'https://backup.qurango.net/radio/abdulrahman_alsudaes',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'س',
    colorA: 0xFF3D7A63,
    colorB: 0xFF1D4034,
  ),
  RadioStation(
    id: 'shuraim',
    name: 'إذاعة الشيخ سعود الشريم',
    nameEn: 'Sheikh Saud Al-Shuraim Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'تلاوات الحرم',
    metaEn: 'Haram recitations',
    streamUrl: 'https://backup.qurango.net/radio/saud_alshuraim',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ش',
    colorA: 0xFF4A6B8A,
    colorB: 0xFF24394E,
  ),
  RadioStation(
    id: 'dosari',
    name: 'إذاعة الشيخ ياسر الدوسري',
    nameEn: 'Sheikh Yasser Al-Dosari Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'تلاوات الحرم',
    metaEn: 'Haram recitations',
    streamUrl: 'https://backup.qurango.net/radio/yasser_aldosari',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'د',
    colorA: 0xFF5A6AB0,
    colorB: 0xFF2C3766,
  ),
  RadioStation(
    id: 'qatami',
    name: 'إذاعة الشيخ ناصر القطامي',
    nameEn: 'Sheikh Nasser Al-Qatami Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/nasser_alqatami',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ق',
    colorA: 0xFF7A4A5E,
    colorB: 0xFF422635,
  ),
  RadioStation(
    id: 'ghamdi',
    name: 'إذاعة الشيخ سعد الغامدي',
    nameEn: 'Sheikh Saad Al-Ghamdi Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/saad_alghamdi',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'غ',
    colorA: 0xFF4A7A6B,
    colorB: 0xFF234037,
  ),
  RadioStation(
    id: 'shatri',
    name: 'إذاعة الشيخ أبو بكر الشاطري',
    nameEn: 'Sheikh Abu Bakr Al-Shatri Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/shaik_abu_bakr_al_shatri',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ش',
    colorA: 0xFFB4552D,
    colorB: 0xFF66260F,
  ),
  RadioStation(
    id: 'ajmy',
    name: 'إذاعة الشيخ أحمد بن علي العجمي',
    nameEn: 'Sheikh Ahmad Al-Ajmy Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/ahmad_alajmy',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ع',
    colorA: 0xFF5E7A3D,
    colorB: 0xFF31431A,
  ),
  RadioStation(
    id: 'jibreel',
    name: 'إذاعة الشيخ محمد جبريل',
    nameEn: 'Sheikh Mohamed Jibreel Radio',
    group: RadioStationGroup.sheikhs,
    metaAr: 'مرتل',
    metaEn: 'Murattal',
    streamUrl: 'https://backup.qurango.net/radio/mohammed_jibreel',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ج',
    colorA: 0xFF6B5A94,
    colorB: 0xFF372C52,
  ),
  RadioStation(
    id: 'baqara',
    name: 'إذاعة سورة البقرة',
    nameEn: 'Surah Al-Baqarah Radio',
    group: RadioStationGroup.calm,
    metaAr: 'البقرة بتلاوات متتابعة',
    metaEn: 'Al-Baqarah in continuous recitations',
    streamUrl: 'https://backup.qurango.net/radio/albaqarah',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ب',
    colorA: 0xFF5A6AB0,
    colorB: 0xFF2C3766,
  ),
  RadioStation(
    id: 'mulk',
    name: 'إذاعة سورة الملك',
    nameEn: 'Surah Al-Mulk Radio',
    group: RadioStationGroup.calm,
    metaAr: 'الملك بتلاوات متتابعة',
    metaEn: 'Al-Mulk in continuous recitations',
    streamUrl: 'https://backup.qurango.net/radio/Surah_Al-Mulk',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'م',
    colorA: 0xFF4A5A94,
    colorB: 0xFF242E52,
  ),
  RadioStation(
    id: 'adhkar-sabah',
    name: 'إذاعة أذكار الصباح',
    nameEn: 'Morning Adhkar Radio',
    group: RadioStationGroup.calm,
    metaAr: 'أذكار الصباح',
    metaEn: 'Morning remembrances',
    streamUrl: 'https://backup.qurango.net/radio/athkar_sabah',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ذ',
    colorA: 0xFFC99A4A,
    colorB: 0xFF7A5514,
  ),
  RadioStation(
    id: 'adhkar-masa',
    name: 'إذاعة أذكار المساء',
    nameEn: 'Evening Adhkar Radio',
    group: RadioStationGroup.calm,
    metaAr: 'أذكار المساء',
    metaEn: 'Evening remembrances',
    streamUrl: 'https://backup.qurango.net/radio/athkar_masa',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ذ',
    colorA: 0xFF7D639E,
    colorB: 0xFF44305E,
  ),
  RadioStation(
    id: 'roqiah',
    name: 'إذاعة الرقية الشرعية',
    nameEn: 'Ruqyah Radio',
    group: RadioStationGroup.calm,
    metaAr: 'رقية شرعية متواصلة',
    metaEn: 'Continuous ruqyah',
    streamUrl: 'https://backup.qurango.net/radio/roqiah',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ر',
    colorA: 0xFF2A8A7D,
    colorB: 0xFF14524A,
  ),
  RadioStation(
    id: 'sakeenah',
    name: 'إذاعة آيات السكينة',
    nameEn: 'Verses of Tranquility Radio',
    group: RadioStationGroup.calm,
    metaAr: 'آيات السكينة',
    metaEn: 'Verses of tranquility',
    streamUrl: 'https://backup.qurango.net/radio/sakeenah',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'س',
    colorA: 0xFF3D7A63,
    colorB: 0xFF1D4034,
  ),
  RadioStation(
    id: 'tarateel',
    name: 'إذاعة تراتيل قصيرة',
    nameEn: 'Short Recitations Radio',
    group: RadioStationGroup.calm,
    metaAr: 'تراتيل قصيرة متميزة',
    metaEn: 'Selected short recitations',
    streamUrl: 'https://backup.qurango.net/radio/tarateel',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ت',
    colorA: 0xFF8A5A33,
    colorB: 0xFF4E3018,
  ),
  RadioStation(
    id: 'mix',
    name: 'إذاعة متنوعة',
    nameEn: 'Varied Recitations Radio',
    group: RadioStationGroup.calm,
    metaAr: 'تلاوات لمختلف القراء',
    metaEn: 'Recitations by various reciters',
    streamUrl: 'https://backup.qurango.net/radio/mix',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'م',
    colorA: 0xFF6B7A4A,
    colorB: 0xFF39431F,
  ),
  RadioStation(
    id: 'tafsir',
    name: 'إذاعة تفسير القرآن الكريم',
    nameEn: 'Quran Tafsir Radio',
    group: RadioStationGroup.calm,
    metaAr: 'تفسير مسموع',
    metaEn: 'Audio tafsir',
    streamUrl: 'https://backup.qurango.net/radio/tafseer',
    sourceName: 'MP3Quran.net · QuranGo',
    sourceUrl: 'https://www.mp3quran.net/',
    letter: 'ت',
    colorA: 0xFF4A6B8A,
    colorB: 0xFF24394E,
  ),
];

/// Kept name for existing callers: the curated, verified list is the seed.
const List<RadioStation> seedRadioStations = curatedRadioStations;

RadioStation? radioStationById(String id) {
  for (final station in curatedRadioStations) {
    if (station.id == id) return station;
  }
  return null;
}

List<RadioStation> radioStationsInGroup(RadioStationGroup group) =>
    curatedRadioStations
        .where((station) => station.group == group)
        .toList(growable: false);

String radioGroupLabel(RadioStationGroup group, {required bool arabic}) {
  if (arabic) {
    return switch (group) {
      RadioStationGroup.official => 'إذاعات رسمية',
      RadioStationGroup.sheikhs => 'إذاعات الشيوخ',
      RadioStationGroup.calm => 'باقات هادئة',
    };
  }
  return switch (group) {
    RadioStationGroup.official => 'Official stations',
    RadioStationGroup.sheikhs => 'Sheikh stations',
    RadioStationGroup.calm => 'Calm bundles',
  };
}

String radioGroupHint(RadioStationGroup group, {required bool arabic}) {
  if (arabic) {
    return switch (group) {
      RadioStationGroup.official => 'بث حي من مصدره',
      RadioStationGroup.sheikhs => 'صوت واحد طوال اليوم',
      RadioStationGroup.calm => 'لأوقات معينة',
    };
  }
  return switch (group) {
    RadioStationGroup.official => 'Live from the source',
    RadioStationGroup.sheikhs => 'One voice all day',
    RadioStationGroup.calm => 'For certain times',
  };
}

String normalizeRadioSearch(String value) {
  return value
      .toLowerCase()
      .replaceAll(
        RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'),
        '',
      )
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

List<RadioStation> searchRadioStations(
  Iterable<RadioStation> stations,
  String query,
) {
  final normalized = normalizeRadioSearch(query);
  if (normalized.isEmpty) return stations.toList(growable: false);
  return stations
      .where((station) {
        final searchable = normalizeRadioSearch(
          '${station.name} ${station.nameEn} ${station.metaAr} '
          '${station.metaEn} '
          '${radioGroupLabel(station.group, arabic: true)} '
          '${radioGroupLabel(station.group, arabic: false)}',
        );
        return searchable.contains(normalized);
      })
      .toList(growable: false);
}
