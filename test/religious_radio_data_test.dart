import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/religious_radio_data.dart';

void main() {
  group('curated radio stations', () {
    test('every station has a verified-shape HTTPS stream and source', () {
      expect(curatedRadioStations, isNotEmpty);
      final ids = <String>{};
      for (final station in curatedRadioStations) {
        expect(ids.add(station.id), isTrue, reason: station.id);
        expect(station.name, isNotEmpty);
        expect(station.nameEn, isNotEmpty);
        expect(station.metaAr, isNotEmpty);
        expect(station.metaEn, isNotEmpty);
        expect(station.sourceName, isNotEmpty);
        expect(
          isAllowedRadioStreamUrl(Uri.parse(station.streamUrl)),
          isTrue,
          reason: station.streamUrl,
        );
        expect(Uri.parse(station.sourceUrl).scheme, 'https');
      }
    });

    test('Cairo and Saudi official stations lead the catalog', () {
      expect(curatedRadioStations.first.id, 'cairo');
      expect(curatedRadioStations.first.name, contains('القاهرة'));
      expect(
        curatedRadioStations.first.streamUrl,
        'https://stream.radiojar.com/8s5u5tpdtwzuv',
      );
      final saudi = radioStationById('saudi');
      expect(saudi, isNotNull);
      expect(saudi!.group, RadioStationGroup.official);
      expect(saudi.streamUrl, 'https://stream.radiojar.com/0tpy1h0kxtzuv');
    });

    test('groups are organized and non-empty', () {
      for (final group in RadioStationGroup.values) {
        expect(radioStationsInGroup(group), isNotEmpty, reason: group.name);
        expect(radioGroupLabel(group, arabic: true), isNotEmpty);
        expect(radioGroupLabel(group, arabic: false), isNotEmpty);
      }
      expect(
        radioStationsInGroup(RadioStationGroup.sheikhs).length,
        greaterThan(10),
      );
      expect(
        radioStationsInGroup(RadioStationGroup.calm).length,
        greaterThan(5),
      );
    });

    test('allows only documented HTTPS stream hosts', () {
      expect(
        isAllowedRadioStreamUrl(
          Uri.parse('https://backup.qurango.net/radio/mix'),
        ),
        isTrue,
      );
      expect(
        isAllowedRadioStreamUrl(
          Uri.parse('https://stream.radiojar.com/8s5u5tpdtwzuv'),
        ),
        isTrue,
      );
      expect(
        isAllowedRadioStreamUrl(
          Uri.parse('http://backup.qurango.net/radio/mix'),
        ),
        isFalse,
      );
      expect(
        isAllowedRadioStreamUrl(Uri.parse('https://example.com/stream')),
        isFalse,
      );
    });
  });

  group('radio search', () {
    test('normalizes diacritics, hamza, ta marbuta, and ya', () {
      expect(normalizeRadioSearch('إِذَاعَةُ الْقُرْآن'), 'اذاعه القران');
    });

    test('finds stations by Arabic and English names', () {
      expect(
        searchRadioStations(curatedRadioStations, 'القاهرة').map((s) => s.id),
        contains('cairo'),
      );
      expect(
        searchRadioStations(curatedRadioStations, 'minshawi').map((s) => s.id),
        contains('minshawi'),
      );
      expect(
        searchRadioStations(curatedRadioStations, 'البقرة').map((s) => s.id),
        contains('baqara'),
      );
      expect(searchRadioStations(curatedRadioStations, 'zzzz'), isEmpty);
      expect(
        searchRadioStations(curatedRadioStations, '').length,
        curatedRadioStations.length,
      );
    });
  });
}
