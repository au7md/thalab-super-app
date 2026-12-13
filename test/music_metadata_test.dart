import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/music_models.dart';

ThalabAudioTrack track(
  String title, {
  String artist = '',
  String album = '',
  String folder = 'Music',
  String subtitle = 'Music',
}) => ThalabAudioTrack(
  id: title,
  title: title,
  subtitle: subtitle,
  folder: folder,
  path: '/$title.mp3',
  durationSeconds: 60,
  dateAdded: 0,
  sourceType: 'device',
  artist: artist,
  album: album,
);

void main() {
  group('sanitizeAudioMeta', () {
    test('unknown وفراغ وnull تعني بلا وسم', () {
      expect(sanitizeAudioMeta(null), '');
      expect(sanitizeAudioMeta('  '), '');
      expect(sanitizeAudioMeta('<unknown>'), '');
      expect(sanitizeAudioMeta('  أم كلثوم '), 'أم كلثوم');
    });
  });

  group('metadataLine وغلاف مولّد', () {
    test('فنان وألبوم معًا، أو أحدهما، أو بديل صادق', () {
      expect(
        track('أ', artist: 'فنان', album: 'ألبوم').metadataLine,
        'فنان • ألبوم',
      );
      expect(track('أ', album: 'ألبوم').metadataLine, 'ألبوم');
      expect(
        track('أ', subtitle: 'تسجيلات الثعلب').metadataLine,
        'تسجيلات الثعلب',
      );
    });

    test('مقاطع الألبوم الواحد تتشارك بذرة الألوان والحرف', () {
      final a = track('أغنية أولى', artist: 'فنان', album: 'الأطلال');
      final b = track('أغنية ثانية', artist: 'آخر', album: 'الأطلال');
      expect(a.coverSeed, b.coverSeed);
      expect(audioCoverColors(a.coverSeed), audioCoverColors(b.coverSeed));
      expect(a.coverInitial, 'ا');
    });

    test('حرف الغلاف يتخطى الأرقام والرموز', () {
      expect(track('01 - Hello').coverInitial, 'H');
      expect(track('123').coverInitial, '♪');
    });
  });

  group('بحث وترتيب', () {
    test('البحث يصل للفنان والألبوم بتطبيع عربي', () {
      final t = track('قصيدة', artist: 'إبراهيم', album: 'الليلة الكبيرة');
      expect(trackMatchesQuery(t, t.title, normalizeArabic('ابراهيم')), isTrue);
      expect(trackMatchesQuery(t, t.title, normalizeArabic('الليله')), isTrue);
      expect(
        trackMatchesQuery(t, t.title, normalizeArabic('غير موجود')),
        isFalse,
      );
    });

    test('الترتيب بالألبوم: المعروف أولًا ثم الفنان ثم العنوان', () {
      final list =
          <ThalabAudioTrack>[
            track('ز', album: ''),
            track('ب', artist: 'يوسف', album: 'ألبوم'),
            track('أ', artist: 'أحمد', album: 'ألبوم'),
            track('ج', artist: 'أحمد', album: 'ألبوم'),
          ]..sort(
            (a, b) => compareTracksByMeta(
              a,
              b,
              byAlbum: true,
              titleOf: (t) => t.title,
            ),
          );
      expect(list.map((t) => t.title), <String>['أ', 'ج', 'ب', 'ز']);
    });

    test('الترتيب بالفنان يضع غير المعروف أخيرًا', () {
      final list =
          <ThalabAudioTrack>[track('أ', artist: ''), track('ب', artist: 'سارة')]
            ..sort(
              (a, b) => compareTracksByMeta(
                a,
                b,
                byAlbum: false,
                titleOf: (t) => t.title,
              ),
            );
      expect(list.map((t) => t.title), <String>['ب', 'أ']);
    });
  });

  test('القناة الأصلية تجلب الألبوم والحجم من نفس استعلام MediaStore', () {
    final kt = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();
    expect(kt, contains('MediaStore.Audio.Media.ALBUM'));
    expect(kt, contains('item["album"]'));
    expect(kt, contains('item["size"]'));
  });
}
