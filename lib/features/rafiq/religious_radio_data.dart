import 'dart:convert';

import '../../core/content_sources.dart';

enum RadioCategory { quran, adhkar, lessons, haramain, official }

bool isAllowedRadioStreamUrl(Uri uri) =>
    uri.scheme == 'https' &&
    (uri.host == 'backup.qurango.net' ||
        uri.host == 'mp3quran.net' ||
        uri.host.endsWith('.mp3quran.net')) &&
    uri.userInfo.isEmpty &&
    (!uri.hasPort || uri.port == 443);

/// A station may only claim the documented catalog as its source. Cached or
/// decoded records pointing anywhere else are rejected rather than shown
/// with an unverified source link.
bool isAllowedRadioSourceUrl(Uri uri) =>
    uri.scheme == 'https' &&
    (uri.host == 'mp3quran.net' || uri.host.endsWith('.mp3quran.net')) &&
    uri.userInfo.isEmpty &&
    (!uri.hasPort || uri.port == 443);

class RadioStation {
  const RadioStation({
    required this.id,
    required this.name,
    required this.category,
    required this.country,
    required this.language,
    required this.description,
    required this.streamUrl,
    required this.sourceName,
    required this.sourceUrl,
  });

  final String id;
  final String name;
  final RadioCategory category;
  final String country;
  final String language;
  final String description;
  final String streamUrl;
  final String sourceName;
  final String sourceUrl;

  String get artworkKey => id;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'category': category.name,
    'country': country,
    'language': language,
    'description': description,
    'streamUrl': streamUrl,
    'sourceName': sourceName,
    'sourceUrl': sourceUrl,
  };

  static RadioStation? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id']?.toString().trim() ?? '';
    final name = value['name']?.toString().trim() ?? '';
    final url = Uri.tryParse(value['streamUrl']?.toString() ?? '');
    final sourceUrl = Uri.tryParse(value['sourceUrl']?.toString() ?? '');
    final categoryName = value['category']?.toString();
    final category = RadioCategory.values
        .where((item) => item.name == categoryName)
        .firstOrNull;
    if (id.isEmpty ||
        name.isEmpty ||
        url == null ||
        !isAllowedRadioStreamUrl(url) ||
        radioSlugFromUri(url) == null ||
        sourceUrl == null ||
        !isAllowedRadioSourceUrl(sourceUrl) ||
        category == null) {
      return null;
    }
    return RadioStation(
      id: id,
      name: name,
      category: category,
      country: switch (value['country']?.toString().trim()) {
        null || '' => 'غير محدد',
        final value => value,
      },
      language: switch (value['language']?.toString().trim()) {
        null || '' => 'العربية',
        final value => value,
      },
      description: value['description']?.toString().trim() ?? '',
      streamUrl: url.toString(),
      sourceName: switch (value['sourceName']?.toString().trim()) {
        null || '' => radioCatalogSource,
        final value => value,
      },
      sourceUrl: sourceUrl.toString(),
    );
  }
}

class RadioProgram {
  const RadioProgram({
    required this.stationId,
    required this.title,
    required this.weekday,
    required this.startMinute,
    required this.endMinute,
    required this.sourceUrl,
  });

  final String stationId;
  final String title;
  final int weekday;
  final int startMinute;
  final int endMinute;
  final String sourceUrl;
}

class RadioNowNext {
  const RadioNowNext({this.now, this.next});

  final RadioProgram? now;
  final RadioProgram? next;
}

class RadioBundle {
  const RadioBundle({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.stationIds,
    required this.featuredStationId,
    required this.artworkKey,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String descriptionAr;
  final String descriptionEn;
  final List<String> stationIds;
  final String? featuredStationId;
  final String artworkKey;
}

const Map<String, List<RadioProgram>> publishedRadioSchedules = {};

const radioCatalogEndpoint =
    'https://www.mp3quran.net/api/v3/radios?language=ar';
const radioCatalogSource = 'MP3Quran.net';
const radioCatalogRightsUrl = kMp3QuranRightsUrl;
const radioStreamHost = 'backup.qurango.net';

const List<(String, String, RadioCategory)> _radioSeedRecords = [
  ('ibrahim_akhdar', 'إذاعة إبراهيم الأخضر', RadioCategory.quran),
  ('ahmad_trabulsi', 'أحمد الطرابلسي', RadioCategory.quran),
  ('ahmed_ajmy', 'أحمد بن علي العجمي', RadioCategory.quran),
  ('ahmed_hawashi', 'أحمد حواشي', RadioCategory.quran),
  ('ahmed_khader_tarabulsi', 'أحمد خضر الطرابلسي', RadioCategory.quran),
  ('ahmed_saber', 'أحمد صابر', RadioCategory.quran),
  ('ahmed_amer', 'أحمد عامر', RadioCategory.quran),
  ('ahmed_nauina', 'أحمد نعينع', RadioCategory.quran),
  ('athkar_sabah', 'أذكار الصباح', RadioCategory.adhkar),
  ('athkar_masa', 'أذكار المساء', RadioCategory.adhkar),
  ('roqiah', 'الرقية الشرعية', RadioCategory.adhkar),
  ('eid', 'تكبيرات العيد', RadioCategory.adhkar),
  ('mix', 'إذاعة متنوعة', RadioCategory.quran),
  ('khushu', 'تلاوات خاشعة', RadioCategory.quran),
  ('makkah', 'الحرم المكي', RadioCategory.haramain),
  ('madinah', 'الحرم النبوي', RadioCategory.haramain),
  ('translation', 'ترجمة معاني القرآن الكريم', RadioCategory.lessons),
  ('tafsir', 'تفسير', RadioCategory.lessons),
  ('fatwa', 'فتاوى', RadioCategory.lessons),
  ('seera', 'السيرة النبوية', RadioCategory.lessons),
  ('bukhari', 'صحيح البخاري', RadioCategory.lessons),
  ('muslim', 'صحيح مسلم', RadioCategory.lessons),
  ('riyad', 'رياض الصالحين', RadioCategory.lessons),
  ('fi_zilal_alsiyra', 'في ظلال السيرة', RadioCategory.lessons),
  ('sawtiat', 'صوتيات منوعة', RadioCategory.quran),
  (
    'mahmoud_ali__albanna_mojawwad',
    'محمود علي البنا مجود',
    RadioCategory.quran,
  ),
  ('mahmoud_ali__albanna', 'محمود علي البنا', RadioCategory.quran),
  ('mohammad_refaat', 'محمد رفعت', RadioCategory.quran),
  ('mohammed_siddiq_alminshawi', 'محمد صديق المنشاوي', RadioCategory.quran),
  (
    'mohammed_siddiq_alminshawi_mojawwad',
    'محمد صديق المنشاوي مجود',
    RadioCategory.quran,
  ),
  ('mostafa_ismaeel', 'مصطفى إسماعيل', RadioCategory.quran),
  ('abdulbasit_abdulsamad', 'عبد الباسط عبد الصمد', RadioCategory.quran),
  (
    'abdulbasit_abdulsamad_mojawwad',
    'عبد الباسط عبد الصمد مجود',
    RadioCategory.quran,
  ),
  ('mahmoud_khalil_alhussary', 'محمود خليل الحصري', RadioCategory.quran),
  (
    'mahmoud_khalil_alhussary_mojawwad',
    'محمود خليل الحصري مجود',
    RadioCategory.quran,
  ),
  ('mishary_alafasi', 'مشاري راشد العفاسي', RadioCategory.quran),
  ('maher_almuaiqly', 'ماهر المعيقلي', RadioCategory.quran),
  ('saad_alghamdi', 'سعد الغامدي', RadioCategory.quran),
  ('abdulrahman_alsudaes', 'عبد الرحمن السديس', RadioCategory.quran),
  ('saud_alshuraim', 'سعود الشريم', RadioCategory.quran),
  ('khaled_aljaleel', 'خالد الجليل', RadioCategory.quran),
  ('yasser_aldosari', 'ياسر الدوسري', RadioCategory.quran),
  ('nasser_alqatami', 'ناصر القطامي', RadioCategory.quran),
  ('idrees_abkr', 'إدريس أبكر', RadioCategory.quran),
  ('fares_abbad', 'فارس عباد', RadioCategory.quran),
  ('hazza_albalushi', 'هزاع البلوشي', RadioCategory.quran),
  ('ali_jaber', 'علي جابر', RadioCategory.quran),
  ('mohammed_ayyub', 'محمد أيوب', RadioCategory.quran),
  ('mohamed_gibreel', 'محمد جبريل', RadioCategory.quran),
  ('abu_bakr_alshatri', 'أبو بكر الشاطري', RadioCategory.quran),
  ('tawfeeq_alsayegh', 'توفيق الصايغ', RadioCategory.quran),
];

final List<RadioStation> seedRadioStations = List<RadioStation>.unmodifiable(
  _radioSeedRecords.map(
    (record) => RadioStation(
      id: 'mp3quran-${record.$1}',
      name: record.$2,
      category: record.$3,
      country: record.$3 == RadioCategory.haramain ? 'السعودية' : 'غير محدد',
      language: 'العربية',
      description: 'بث مباشر من كتالوج mp3quran الرسمي.',
      streamUrl: 'https://$radioStreamHost/radio/${record.$1}',
      sourceName: radioCatalogSource,
      sourceUrl: kMp3QuranSourceUrl,
    ),
  ),
);

String radioCategoryLabel(RadioCategory category, {required bool arabic}) {
  if (arabic) {
    return switch (category) {
      RadioCategory.quran => 'قرآن',
      RadioCategory.adhkar => 'أذكار',
      RadioCategory.lessons => 'دروس وفتاوى',
      RadioCategory.haramain => 'الحرمين',
      RadioCategory.official => 'إذاعات رسمية',
    };
  }
  return switch (category) {
    RadioCategory.quran => 'Quran',
    RadioCategory.adhkar => 'Adhkar',
    RadioCategory.lessons => 'Lessons & fatwas',
    RadioCategory.haramain => 'Haramain',
    RadioCategory.official => 'Official stations',
  };
}

/// Honest, category-level description. The catalog publishes no per-station
/// programme information, so nothing more specific is claimed.
String radioStationDescription(RadioStation station, {required bool arabic}) {
  final own = station.description.trim();
  if (own.isNotEmpty &&
      own != 'بث مباشر من كتالوج mp3quran الرسمي.') {
    return own;
  }
  if (arabic) {
    return switch (station.category) {
      RadioCategory.quran => 'بث قرآني متواصل من كتالوج MP3Quran.',
      RadioCategory.adhkar => 'بث أذكار ورقية متواصل من كتالوج MP3Quran.',
      RadioCategory.lessons => 'بث دروس ومحتوى شرعي من كتالوج MP3Quran.',
      RadioCategory.haramain => 'بث من الحرمين عبر كتالوج MP3Quran.',
      RadioCategory.official => 'بث إذاعي من كتالوج MP3Quran.',
    };
  }
  return switch (station.category) {
    RadioCategory.quran => 'Continuous Quran stream from the MP3Quran catalog.',
    RadioCategory.adhkar =>
      'Continuous adhkar and ruqya stream from the MP3Quran catalog.',
    RadioCategory.lessons =>
      'Lessons and religious content stream from the MP3Quran catalog.',
    RadioCategory.haramain => 'Haramain stream via the MP3Quran catalog.',
    RadioCategory.official => 'Radio stream from the MP3Quran catalog.',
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
  String query, {
  RadioCategory? category,
}) {
  final normalized = normalizeRadioSearch(query);
  return stations
      .where((station) {
        if (category != null && station.category != category) return false;
        if (normalized.isEmpty) return true;
        final searchable = normalizeRadioSearch(
          '${station.name} ${radioCategoryLabel(station.category, arabic: true)} '
          '${radioCategoryLabel(station.category, arabic: false)} '
          '${station.country} ${station.language}',
        );
        return normalized
            .split(' ')
            .every((token) => token.isEmpty || searchable.contains(token));
      })
      .toList(growable: false);
}

RadioCategory classifyRadio(String name) {
  final value = normalizeRadioSearch(name);
  if (value.contains('الحرم') ||
      value.contains('haram') ||
      value.contains('makkah') ||
      value.contains('madinah')) {
    return RadioCategory.haramain;
  }
  if (value.contains('اذكار') ||
      value.contains('رقيه') ||
      value.contains('adhkar') ||
      value.contains('ruqya')) {
    return RadioCategory.adhkar;
  }
  if (value.contains('درس') ||
      value.contains('فتوي') ||
      value.contains('تفسير') ||
      value.contains('lesson') ||
      value.contains('fatwa') ||
      value.contains('tafsir')) {
    return RadioCategory.lessons;
  }
  return RadioCategory.quran;
}

String _apiText(Object? value) {
  if (value is Map) {
    return (value['name'] ?? value['ar'] ?? value['en'])?.toString().trim() ??
        '';
  }
  return value?.toString().trim() ?? '';
}

List<RadioStation> decodeMp3QuranRadios(String body) {
  final decoded = jsonDecode(body);
  final records = switch (decoded) {
    Map<String, dynamic> map when map['radios'] is List =>
      map['radios'] as List,
    List<dynamic> list => list,
    _ => const <dynamic>[],
  };
  final stations = <RadioStation>[];
  final ids = <String>{};
  for (final record in records) {
    if (record is! Map) continue;
    final name = _apiText(record['name']);
    final stream = record['url']?.toString().trim() ?? '';
    final uri = Uri.tryParse(stream);
    final slug = uri == null ? null : radioSlugFromUri(uri);
    if (slug == null ||
        name.isEmpty ||
        uri == null ||
        !isAllowedRadioStreamUrl(uri)) {
      continue;
    }
    if (!ids.add(slug)) continue;
    stations.add(
      RadioStation(
        id: 'mp3quran-$slug',
        name: name,
        category: classifyRadio(
          '${_apiText(record['category'])} ${_apiText(record['type'])} $name',
        ),
        country: _apiText(record['country']).isEmpty
            ? 'غير محدد'
            : _apiText(record['country']),
        language: switch (_apiText(record['language']).toLowerCase()) {
          '' || 'ar' || 'arabic' || 'العربية' => 'العربية',
          'en' || 'english' => 'English',
          final value => value,
        },
        description: _apiText(record['description']).isEmpty
            ? 'بث مباشر من كتالوج mp3quran الرسمي.'
            : _apiText(record['description']),
        streamUrl: uri.toString(),
        sourceName: radioCatalogSource,
        sourceUrl: kMp3QuranSourceUrl,
      ),
    );
  }
  return List<RadioStation>.unmodifiable(stations);
}

String? radioSlugFromUri(Uri uri) {
  final match = RegExp(r'^/radio/([a-zA-Z0-9_-]+)/?$').firstMatch(uri.path);
  return match?.group(1)?.toLowerCase();
}

String? radioStationSlug(RadioStation station) {
  final uri = Uri.tryParse(station.streamUrl);
  if (uri == null || !isAllowedRadioStreamUrl(uri)) return null;
  return radioSlugFromUri(uri);
}

List<RadioStation> mergeRadioStations(
  Iterable<RadioStation> seed,
  Iterable<RadioStation> live,
) {
  final bySlug = <String, RadioStation>{};
  for (final station in seed) {
    final slug = radioStationSlug(station);
    if (slug != null) bySlug[slug] = station;
  }
  for (final station in live) {
    final slug = radioStationSlug(station);
    if (slug != null) bySlug[slug] = station;
  }
  return List<RadioStation>.unmodifiable(bySlug.values);
}

RadioNowNext radioNowNext(Iterable<RadioProgram> programs, DateTime localTime) {
  final now =
      (localTime.weekday - 1) * 1440 + localTime.hour * 60 + localTime.minute;
  final occurrences = <(RadioProgram, int, int)>[];
  for (final program in programs) {
    if (program.weekday < 1 ||
        program.weekday > 7 ||
        program.startMinute < 0 ||
        program.startMinute >= 1440 ||
        program.endMinute < 0 ||
        program.endMinute >= 1440 ||
        program.startMinute == program.endMinute) {
      continue;
    }
    final start = (program.weekday - 1) * 1440 + program.startMinute;
    final end =
        (program.weekday - 1) * 1440 +
        program.endMinute +
        (program.endMinute <= program.startMinute ? 1440 : 0);
    for (final weekOffset in [-10080, 0, 10080]) {
      occurrences.add((program, start + weekOffset, end + weekOffset));
    }
  }
  occurrences.sort((a, b) => a.$2.compareTo(b.$2));
  final active = occurrences.where(
    (entry) => now >= entry.$2 && now < entry.$3,
  );
  final current = active.isEmpty ? null : active.first.$1;
  final next = occurrences.where((entry) => entry.$2 > now).firstOrNull?.$1;
  return RadioNowNext(now: current, next: next);
}

/// Curated, small bundles picked by catalog slug. Each bundle is a short,
/// distinct selection from the verified catalog — not a whole category
/// repeated under several names. Bundles with no catalog members are omitted.
List<RadioBundle> radioBundles(Iterable<RadioStation> stations) {
  final bySlug = <String, RadioStation>{};
  for (final station in stations) {
    final slug = radioStationSlug(station);
    if (slug != null) bySlug[slug] = station;
  }
  final definitions =
      <(String, String, String, String, String, List<String>)>[
        (
          'fajr',
          'باقة الفجر',
          'Fajr bundle',
          'أذكار الصباح وتلاوات هادئة لبداية اليوم.',
          'Morning adhkar and calm recitations to start the day.',
          ['athkar_sabah', 'khushu', 'makkah', 'mohammed_siddiq_alminshawi'],
        ),
        (
          'ramadan',
          'باقة رمضان',
          'Ramadan bundle',
          'تلاوات وأذكار وتكبيرات لأيام رمضان ولياليه.',
          'Recitations, adhkar, and takbir for Ramadan days and nights.',
          ['mix', 'athkar_masa', 'eid', 'madinah', 'maher_almuaiqly'],
        ),
        (
          'adhkar-ruqya',
          'باقة الأذكار والرقية',
          'Adhkar & ruqya bundle',
          'أذكار الصباح والمساء والرقية الشرعية والتكبيرات.',
          'Morning and evening adhkar, ruqya, and takbir.',
          ['athkar_sabah', 'athkar_masa', 'roqiah', 'eid'],
        ),
        (
          'haramain',
          'باقة الحرمين',
          'Haramain bundle',
          'بث الحرم المكي والحرم النبوي من الكتالوج.',
          'Makkah and Madinah Haram streams from the catalog.',
          ['makkah', 'madinah'],
        ),
        (
          'lessons',
          'باقة الدروس',
          'Lessons bundle',
          'تفسير وفتاوى وسيرة وكتب حديث من الكتالوج.',
          'Tafsir, fatwas, seerah, and hadith books from the catalog.',
          ['tafsir', 'fatwa', 'seera', 'bukhari', 'muslim', 'riyad'],
        ),
      ];
  final bundles = <RadioBundle>[];
  for (final definition in definitions) {
    final members = definition.$6
        .map((slug) => bySlug[slug])
        .whereType<RadioStation>()
        .toList(growable: false);
    if (members.isEmpty) continue;
    bundles.add(
      RadioBundle(
        id: definition.$1,
        nameAr: definition.$2,
        nameEn: definition.$3,
        descriptionAr: definition.$4,
        descriptionEn: definition.$5,
        stationIds: members.map((station) => station.id).toList(growable: false),
        featuredStationId: members.first.id,
        artworkKey: 'bundle-${definition.$1}',
      ),
    );
  }
  return List<RadioBundle>.unmodifiable(bundles);
}
