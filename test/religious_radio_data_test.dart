import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/rafiq/religious_radio_data.dart';
import 'package:thalab_app/features/rafiq/religious_radio_library.dart';

void main() {
  group('religious radio search and catalog', () {
    test('normalizes diacritics, hamza, ta marbuta, and ya', () {
      expect(normalizeRadioSearch('إِذَاعَةُ الْقُرْآنِ'), 'اذاعه القران');
      expect(
        normalizeRadioSearch('فتوى هدى'),
        normalizeRadioSearch('فتوي هدي'),
      );
    });

    test('searches names, normalized categories, and country', () {
      const station = RadioStation(
        id: 'egypt-quran',
        name: 'إذاعة القرآن الكريم',
        category: RadioCategory.quran,
        country: 'مصر',
        language: 'العربية',
        description: 'بث قرآني',
        streamUrl: 'https://radio.example/live',
        sourceName: 'Official catalog',
        sourceUrl: 'https://example.com/',
      );
      expect(searchRadioStations([station], 'القران').single, station);
      expect(searchRadioStations([station], 'quran').single, station);
      expect(searchRadioStations([station], 'مِصر').single, station);
      expect(
        searchRadioStations([station], '', category: RadioCategory.adhkar),
        isEmpty,
      );
    });

    test('decodes only unique records with required values and URL shape', () {
      final stations = decodeMp3QuranRadios('''
        {"radios":[
          {"id":1,"name":"إذاعة القرآن","url":"https://backup.qurango.net/radio/one"},
          {"id":2,"name":"تكرار","url":"https://backup.qurango.net/radio/one"},
          {"id":2,"name":"بلا رابط","url":""},
          {"id":3,"name":"","url":"https://backup.qurango.net/radio/three"},
          {"id":5,"name":"مسار غير صحيح","url":"https://backup.qurango.net/elsewhere/one"},
          {"id":4,"name":"رابط غير صالح","url":"file:///tmp/audio"}
        ]}
      ''');
      expect(stations, hasLength(1));
      expect(stations.single.id, 'mp3quran-one');
      expect(stations.single.country, isNotEmpty);
      expect(stations.single.language, isNotEmpty);
      expect(stations.single.description, isNotEmpty);
      expect(stations.single.sourceName, isNotEmpty);
      expect(Uri.parse(stations.single.streamUrl).scheme, 'https');
      expect(
        isAllowedRadioStreamUrl(Uri.parse(stations.single.streamUrl)),
        isTrue,
      );
    });

    test('allows official HTTPS stream hosts only', () {
      expect(
        isAllowedRadioStreamUrl(
          Uri.parse('https://backup.qurango.net/radio/athkar_sabah'),
        ),
        isTrue,
      );
      expect(
        isAllowedRadioStreamUrl(
          Uri.parse('http://backup.qurango.net/radio/athkar_sabah'),
        ),
        isFalse,
      );
      expect(
        isAllowedRadioStreamUrl(Uri.parse('https://other.example/radio/test')),
        isFalse,
      );
      expect(
        radioSlugFromUri(Uri.parse('https://backup.qurango.net/radio/test/')),
        'test',
      );
      expect(
        radioSlugFromUri(
          Uri.parse('https://backup.qurango.net/elsewhere/test'),
        ),
        isNull,
      );
      expect(
        radioSlugFromUri(
          Uri.parse('https://backup.qurango.net/radio/nested/test'),
        ),
        isNull,
      );
      expect(
        radioSlugFromUri(Uri.parse('https://backup.qurango.net/radio//test')),
        isNull,
      );
      expect(
        radioSlugFromUri(Uri.parse('https://backup.qurango.net/radio/test//')),
        isNull,
      );
    });

    test(
      'provides all verified seed stations and merges live records by slug',
      () {
        expect(seedRadioStations, hasLength(51));
        expect(
          seedRadioStations.map((station) => station.id).toSet(),
          hasLength(51),
        );
        expect(
          seedRadioStations.where((s) => s.category == RadioCategory.quran),
          hasLength(37),
        );
        expect(
          seedRadioStations.where((s) => s.category == RadioCategory.adhkar),
          hasLength(4),
        );
        expect(
          seedRadioStations.where((s) => s.category == RadioCategory.lessons),
          hasLength(8),
        );
        expect(
          seedRadioStations.where((s) => s.category == RadioCategory.haramain),
          hasLength(2),
        );
        expect(
          seedRadioStations.every(
            (station) =>
                station.name.isNotEmpty &&
                station.category != RadioCategory.official &&
                station.country.isNotEmpty &&
                station.language.isNotEmpty &&
                station.description.isNotEmpty &&
                station.sourceName.isNotEmpty &&
                isAllowedRadioStreamUrl(Uri.parse(station.streamUrl)),
          ),
          isTrue,
        );

        final live = RadioStation(
          id: 'mp3quran-live-override',
          name: 'اسم محدث',
          category: RadioCategory.quran,
          country: 'غير محدد',
          language: 'العربية',
          description: 'بث مباشر',
          streamUrl: 'https://backup.qurango.net/radio/ibrahim_akhdar',
          sourceName: radioCatalogSource,
          sourceUrl: 'https://www.mp3quran.net/',
        );
        final merged = mergeRadioStations(seedRadioStations, [live]);
        expect(merged, hasLength(51));
        expect(
          merged.singleWhere((station) => station.id == live.id).name,
          live.name,
        );

        final wrongPath = RadioStation(
          id: 'wrong-path',
          name: 'يجب ألا يستبدل محطة البذرة',
          category: RadioCategory.quran,
          country: 'غير محدد',
          language: 'العربية',
          description: 'بث مباشر',
          streamUrl: 'https://backup.qurango.net/elsewhere/ibrahim_akhdar',
          sourceName: radioCatalogSource,
          sourceUrl: 'https://www.mp3quran.net/',
        );
        final safeMerge = mergeRadioStations(seedRadioStations, [wrongPath]);
        expect(
          safeMerge
              .singleWhere((station) => station.id == 'mp3quran-ibrahim_akhdar')
              .name,
          'إذاعة إبراهيم الأخضر',
        );
      },
    );

    test('search matches every word, not only the whole phrase', () {
      expect(
        searchRadioStations(seedRadioStations, 'اذكار الصباح').map((s) => s.id),
        contains('mp3quran-athkar_sabah'),
      );
      expect(
        searchRadioStations(seedRadioStations, 'منشاوي مجود').length,
        greaterThanOrEqualTo(1),
      );
      expect(searchRadioStations(seedRadioStations, 'منشاوي صباح'), isEmpty);
    });

    test('cached records with unverified sources are rejected', () {
      Map<String, Object> record(String sourceUrl, String sourceName) => {
        'id': 'mp3quran-mix',
        'name': 'إذاعة متنوعة',
        'category': 'quran',
        'country': '',
        'language': '',
        'description': '',
        'streamUrl': 'https://backup.qurango.net/radio/mix',
        'sourceName': sourceName,
        'sourceUrl': sourceUrl,
      };
      expect(
        RadioStation.fromJson(record('https://example.com/', 'مصدر مجهول')),
        isNull,
      );
      final ok = RadioStation.fromJson(
        record('https://www.mp3quran.net/', ''),
      );
      expect(ok, isNotNull);
      expect(ok!.sourceName, radioCatalogSource);
      expect(
        radioStationDescription(ok, arabic: true),
        contains('MP3Quran'),
      );
      expect(
        radioStationDescription(ok, arabic: false),
        contains('MP3Quran'),
      );
    });
  });

  group('religious radio schedules and bundles', () {
    const station = RadioStation(
      id: 'quran-one',
      name: 'Quran Radio',
      category: RadioCategory.quran,
      country: 'Egypt',
      language: 'Arabic',
      description: 'Live radio',
      streamUrl: 'https://radio.example/quran',
      sourceName: 'Catalog',
      sourceUrl: 'https://example.com/',
    );

    test('returns now/next and handles overnight and week-boundary times', () {
      const morning = RadioProgram(
        stationId: 'quran-one',
        title: 'Morning',
        weekday: DateTime.monday,
        startMinute: 60,
        endMinute: 120,
        sourceUrl: 'https://example.com/schedule',
      );
      const evening = RadioProgram(
        stationId: 'quran-one',
        title: 'Evening',
        weekday: DateTime.monday,
        startMinute: 23 * 60,
        endMinute: 30,
        sourceUrl: 'https://example.com/schedule',
      );
      const sunday = RadioProgram(
        stationId: 'quran-one',
        title: 'Sunday',
        weekday: DateTime.sunday,
        startMinute: 22 * 60,
        endMinute: 23 * 60,
        sourceUrl: 'https://example.com/schedule',
      );
      final now = radioNowNext([
        morning,
        evening,
        sunday,
      ], DateTime(2026, 12, 28, 1, 30));
      expect(now.now?.title, 'Morning');
      expect(now.next?.title, 'Evening');

      final overnight = radioNowNext([evening], DateTime(2026, 12, 29, 0, 15));
      expect(overnight.now?.title, 'Evening');

      final wrap = radioNowNext([
        sunday,
        morning,
      ], DateTime(2026, 12, 28, 0, 15));
      expect(wrap.now, isNull);
      expect(wrap.next?.title, 'Morning');
    });

    test('bundle references always point to catalog stations', () {
      // A station outside the verified catalog belongs to no bundle.
      expect(radioBundles([station]), isEmpty);
      final bundles = radioBundles(seedRadioStations);
      final stationIds = seedRadioStations.map((s) => s.id).toSet();
      for (final bundle in bundles) {
        expect(bundle.stationIds.every(stationIds.contains), isTrue);
        expect(bundle.stationIds, isNotEmpty);
        expect(bundle.stationIds.length, lessThanOrEqualTo(6));
        expect(bundle.featuredStationId, bundle.stationIds.first);
        expect(bundle.artworkKey, isNotEmpty);
      }
    });

    test('every bundle has offline seed members', () {
      final bundles = radioBundles(seedRadioStations);
      expect(bundles, hasLength(5));
      expect(bundles.every((bundle) => bundle.stationIds.isNotEmpty), isTrue);
      expect(
        bundles.every(
          (bundle) =>
              bundle.featuredStationId != null &&
              bundle.stationIds.contains(bundle.featuredStationId),
        ),
        isTrue,
      );
    });

    test(
      'favorites and recent stations are persisted in preferences',
      () async {
        SharedPreferences.setMockInitialValues({});
        final library = ReligiousRadioLibrary.instance;
        await library.toggleFavorite(station);
        await library.recordPlayed(station);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getStringList(ReligiousRadioLibrary.favoritesKey), [
          station.id,
        ]);
        expect(prefs.getStringList(ReligiousRadioLibrary.recentKey), [
          station.id,
        ]);
        await library.removeFavorite(station);
        await library.removeRecent(station);
      },
    );
  });
}
