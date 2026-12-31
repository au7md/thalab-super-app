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
        searchRadioStations(
          [station],
          '',
          category: RadioCategory.adhkar,
        ),
        isEmpty,
      );
    });

    test('decodes only unique records with required values and URL shape', () {
      final stations = decodeMp3QuranRadios('''
        {"radios":[
          {"id":1,"name":"إذاعة القرآن","url":"https://server1.mp3quran.net/one"},
          {"id":1,"name":"تكرار","url":"https://server1.mp3quran.net/two"},
          {"id":2,"name":"بلا رابط","url":""},
          {"id":3,"name":"","url":"https://server1.mp3quran.net/three"},
          {"id":4,"name":"رابط غير صالح","url":"file:///tmp/audio"}
        ]}
      ''');
      expect(stations, hasLength(1));
      expect(stations.single.id, 'mp3quran-1');
      expect(stations.single.country, isNotEmpty);
      expect(stations.single.language, isNotEmpty);
      expect(stations.single.description, isNotEmpty);
      expect(stations.single.sourceName, isNotEmpty);
      expect(
        Uri.parse(stations.single.streamUrl).scheme,
        'https',
      );
      expect(
        isMp3QuranStreamUrl(Uri.parse(stations.single.streamUrl)),
        isTrue,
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
      final now = radioNowNext(
        [morning, evening, sunday],
        DateTime(2026, 12, 28, 1, 30),
      );
      expect(now.now?.title, 'Morning');
      expect(now.next?.title, 'Evening');

      final overnight = radioNowNext(
        [evening],
        DateTime(2026, 12, 29, 0, 15),
      );
      expect(overnight.now?.title, 'Evening');

      final wrap = radioNowNext(
        [sunday, morning],
        DateTime(2026, 12, 28, 0, 15),
      );
      expect(wrap.now, isNull);
      expect(wrap.next?.title, 'Morning');
    });

    test('bundle references always point to catalog stations', () {
      final bundles = radioBundles([station]);
      final stationIds = {station.id};
      expect(bundles, hasLength(5));
      for (final bundle in bundles) {
        expect(bundle.stationIds.every(stationIds.contains), isTrue);
        expect(
          bundle.featuredStationId == null ||
              bundle.stationIds.contains(bundle.featuredStationId),
          isTrue,
        );
        expect(bundle.artworkKey, isNotEmpty);
      }
      expect(
        bundles.singleWhere((bundle) => bundle.id == 'fajr').stationIds,
        [station.id],
      );
    });

    test('favorites and recent stations are persisted in preferences', () async {
      SharedPreferences.setMockInitialValues({});
      final library = ReligiousRadioLibrary.instance;
      await library.toggleFavorite(station);
      await library.recordPlayed(station);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList(ReligiousRadioLibrary.favoritesKey),
        [station.id],
      );
      expect(
        prefs.getStringList(ReligiousRadioLibrary.recentKey),
        [station.id],
      );
      await library.removeFavorite(station);
      await library.removeRecent(station);
    });
  });
}
