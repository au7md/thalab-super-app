import 'dart:convert';

import '../../core/content_sources.dart';

enum RadioCategory { quran, adhkar, lessons, official }

bool isMp3QuranStreamUrl(Uri uri) =>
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
        !isMp3QuranStreamUrl(url) ||
        sourceUrl == null ||
        sourceUrl.scheme != 'https' ||
        sourceUrl.host.isEmpty ||
        category == null) {
      return null;
    }
    return RadioStation(
      id: id,
      name: name,
      category: category,
      country: value['country']?.toString() ?? 'غير محدد',
      language: value['language']?.toString() ?? 'العربية',
      description: value['description']?.toString() ?? '',
      streamUrl: url.toString(),
      sourceName: value['sourceName']?.toString() ?? radioCatalogSource,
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
    'https://mp3quran.net/api/v3/radios?language=ar';
const radioCatalogSource = 'mp3quran.net';
const radioCatalogRightsUrl = kMp3QuranRightsUrl;

String radioCategoryLabel(RadioCategory category, {required bool arabic}) {
  if (arabic) {
    return switch (category) {
      RadioCategory.quran => 'قرآن',
      RadioCategory.adhkar => 'أذكار',
      RadioCategory.lessons => 'دروس وفتاوى',
      RadioCategory.official => 'إذاعات رسمية',
    };
  }
  return switch (category) {
    RadioCategory.quran => 'Quran',
    RadioCategory.adhkar => 'Adhkar',
    RadioCategory.lessons => 'Lessons & fatwas',
    RadioCategory.official => 'Official stations',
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
  return stations.where((station) {
    if (category != null && station.category != category) return false;
    if (normalized.isEmpty) return true;
    final searchable = normalizeRadioSearch(
      '${station.name} ${radioCategoryLabel(station.category, arabic: true)} '
      '${radioCategoryLabel(station.category, arabic: false)} '
      '${station.country} ${station.language}',
    );
    return searchable.contains(normalized);
  }).toList(growable: false);
}

RadioCategory classifyRadio(String name) {
  final value = normalizeRadioSearch(name);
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
    Map<String, dynamic> map when map['radios'] is List => map['radios'] as List,
    List<dynamic> list => list,
    _ => const <dynamic>[],
  };
  final stations = <RadioStation>[];
  final ids = <String>{};
  for (final record in records) {
    if (record is! Map) continue;
    final id = record['id']?.toString().trim() ?? '';
    final name = _apiText(record['name']);
    final stream = record['url']?.toString().trim() ?? '';
    final uri = Uri.tryParse(stream);
    if (id.isEmpty ||
        name.isEmpty ||
        uri == null ||
        !isMp3QuranStreamUrl(uri)) {
      continue;
    }
    if (!ids.add('mp3quran-$id')) continue;
    stations.add(
      RadioStation(
        id: 'mp3quran-$id',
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

RadioNowNext radioNowNext(
  Iterable<RadioProgram> programs,
  DateTime localTime,
) {
  final now = (localTime.weekday - 1) * 1440 +
      localTime.hour * 60 +
      localTime.minute;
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
    final end = (program.weekday - 1) * 1440 +
        program.endMinute +
        (program.endMinute <= program.startMinute ? 1440 : 0);
    for (final weekOffset in [-10080, 0, 10080]) {
      occurrences.add((program, start + weekOffset, end + weekOffset));
    }
  }
  occurrences.sort((a, b) => a.$2.compareTo(b.$2));
  final active = occurrences.where((entry) => now >= entry.$2 && now < entry.$3);
  final current = active.isEmpty ? null : active.first.$1;
  final next = occurrences
      .where((entry) => entry.$2 > now)
      .firstOrNull
      ?.$1;
  return RadioNowNext(now: current, next: next);
}

List<RadioBundle> radioBundles(Iterable<RadioStation> stations) {
  final all = stations.toList(growable: false);
  final definitions = <(String, String, String, String, String, Set<RadioCategory>)>[
    (
      'fajr',
      'باقة الفجر',
      'Fajr bundle',
      'تلاوات قرآنية للبداية الهادئة لليوم.',
      'Quran recitations for a calm start to the day.',
      {RadioCategory.quran},
    ),
    (
      'ramadan',
      'باقة رمضان',
      'Ramadan bundle',
      'محطات قرآنية وأذكار للاستماع في رمضان.',
      'Quran and remembrance stations for Ramadan.',
      {RadioCategory.quran, RadioCategory.adhkar},
    ),
    (
      'adhkar-ruqya',
      'باقة الأذكار والرقية',
      'Adhkar & ruqya bundle',
      'محطات الأذكار والرقية المتاحة في الكتالوج.',
      'Available remembrance and ruqya stations.',
      {RadioCategory.adhkar},
    ),
    (
      'calm-recitation',
      'باقة التلاوات الخاشعة',
      'Reflective recitations bundle',
      'محطات القرآن المتاحة للاستماع.',
      'Available Quran stations for listening.',
      {RadioCategory.quran},
    ),
    (
      'lessons',
      'باقة الدروس',
      'Lessons bundle',
      'الدروس والفتاوى المتاحة في الكتالوج.',
      'Available lessons and fatwa stations.',
      {RadioCategory.lessons},
    ),
  ];
  return definitions.map((definition) {
    final members = all
        .where((station) => definition.$6.contains(station.category))
        .toList(growable: false);
    return RadioBundle(
      id: definition.$1,
      nameAr: definition.$2,
      nameEn: definition.$3,
      descriptionAr: definition.$4,
      descriptionEn: definition.$5,
      stationIds: members.map((station) => station.id).toList(growable: false),
      featuredStationId: members.isEmpty ? null : members.first.id,
      artworkKey: 'bundle-${definition.$1}',
    );
  }).toList(growable: false);
}
