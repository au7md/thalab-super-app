import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/m3u_playlist.dart';

M3uTrackRef track(
  String id,
  String path, {
  String title = '',
  int durationSeconds = 0,
}) => M3uTrackRef(
  id: id,
  path: path,
  title: title,
  durationSeconds: durationSeconds,
);

void main() {
  group('مطابقة M3U بالمدة والعنوان — AUD-15', () {
    test('اسم ملف فريد وحده لا يكفي إن خالفته المدة مخالفة صريحة', () {
      final library = [
        track('1', '/Music/01.mp3', title: 'مقدمة', durationSeconds: 30),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:300,محاضرة طويلة\n/old/phone/01.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, isEmpty);
      expect(r.unmatchedLocations, ['/old/phone/01.mp3']);
    });

    test('اسم فريد ومدة متوافقة بهامش ثوانٍ يطابق كما كان', () {
      final library = [
        track('1', '/Music/one.mp3', title: 'أولى', durationSeconds: 181),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:180,أولى\n/old/one.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, ['1']);
    });

    test('اسم فريد وعنوان مؤكد يطابق ولو خالفت المدة', () {
      final library = [
        track('1', '/Music/one.mp3', title: 'أولى', durationSeconds: 180),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:240,أولى\n/old/one.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, ['1']);
    });

    test('لاحقة مجلد وملف دليل مسار يطابق ولو خالفت المدة', () {
      final library = [
        track(
          '1',
          '/storage/Music/one.mp3',
          title: 'أولى',
          durationSeconds: 180,
        ),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:300,غيرها\n/elsewhere/Music/one.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, ['1']);
    });

    test('اسم مكرر بلا لاحقة: المدة تحسم بين المرشحين', () {
      final library = [
        track('3', '/Podcasts/ep1.mp3', title: 'حلقة', durationSeconds: 600),
        track(
          '4',
          '/Download/ep1.mp3',
          title: 'حلقة أخرى',
          durationSeconds: 60,
        ),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:61,\nep1.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, ['4']);
      expect(r.ambiguousLocations, isEmpty);
    });

    test('اسم مكرر وعنوان واحد للاثنين: المدة تحسم', () {
      final library = [
        track('3', '/Podcasts/ep1.mp3', title: 'حلقة', durationSeconds: 600),
        track('4', '/Download/ep1.mp3', title: 'حلقة', durationSeconds: 60),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:599,حلقة\nep1.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, ['3']);
    });

    test('بلا مرشح مسار وعنوان مكرر: المدة تحسم', () {
      final library = [
        track('1', '/Music/a.mp3', title: 'نشيد', durationSeconds: 200),
        track('2', '/Music/b.mp3', title: 'نشيد', durationSeconds: 90),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:90,نشيد\n/old/renamed.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, ['2']);
      expect(r.ambiguousLocations, isEmpty);
    });

    test('بلا مرشح مسار وعنوان فريد تخالفه المدة: لا مطابقة', () {
      final library = [
        track('1', '/Music/a.mp3', title: 'نشيد', durationSeconds: 200),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:90,نشيد\n/old/renamed.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, isEmpty);
      expect(r.unmatchedLocations, ['/old/renamed.mp3']);
    });

    test('اسم فريد تخالفه المدة وعنوانه لمقطع آخر متوافق: العنوان يفوز', () {
      final library = [
        track('1', '/Music/01.mp3', title: 'مقدمة', durationSeconds: 30),
        track('2', '/Music/lecture.mp3', title: 'محاضرة', durationSeconds: 300),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:300,محاضرة\n/old/01.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, ['2']);
    });

    test('مدة متوافقة مع مرشحين أو مجهولة عند أحدهما: يبقى ملتبسًا', () {
      final both = [
        track('3', '/Podcasts/ep1.mp3', title: 'حلقة', durationSeconds: 600),
        track(
          '4',
          '/Download/ep1.mp3',
          title: 'حلقة أخرى',
          durationSeconds: 601,
        ),
      ];
      expect(
        matchM3uEntries(
          parseM3u('#EXTINF:600,\nep1.mp3\n').entries,
          both,
        ).ambiguousLocations,
        ['ep1.mp3'],
      );
      final unknown = [
        track('3', '/Podcasts/ep1.mp3', title: 'حلقة', durationSeconds: 600),
        track('4', '/Download/ep1.mp3', title: 'حلقة أخرى'),
      ];
      expect(
        matchM3uEntries(
          parseM3u('#EXTINF:600,\nep1.mp3\n').entries,
          unknown,
        ).ambiguousLocations,
        ['ep1.mp3'],
      );
    });

    test('اسم مكرر وعنوانه لمقطع خارج المرشحين: تعارض يبقى ملتبسًا', () {
      final library = [
        track('3', '/Podcasts/ep1.mp3', title: 'حلقة', durationSeconds: 600),
        track(
          '4',
          '/Download/ep1.mp3',
          title: 'حلقة أخرى',
          durationSeconds: 60,
        ),
        track('5', '/Music/lecture.mp3', title: 'محاضرة', durationSeconds: 300),
      ];
      final r = matchM3uEntries(
        parseM3u('#EXTINF:60,محاضرة\nep1.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, isEmpty);
      expect(r.ambiguousLocations, ['ep1.mp3']);
    });

    test('مدة المدخل مجهولة: السلوك القديم كما هو', () {
      final library = [
        track('1', '/Music/one.mp3', title: 'أولى', durationSeconds: 180),
        track('3', '/Podcasts/ep1.mp3', title: 'حلقة', durationSeconds: 600),
        track(
          '4',
          '/Download/ep1.mp3',
          title: 'حلقة أخرى',
          durationSeconds: 60,
        ),
      ];
      final r = matchM3uEntries(
        parseM3u('/old/one.mp3\nep1.mp3\n').entries,
        library,
      );
      expect(r.matchedIds, ['1']);
      expect(r.ambiguousLocations, ['ep1.mp3']);
    });
  });
}
