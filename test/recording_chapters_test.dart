import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/music/audio_channel_hub.dart';
import 'package:thalab_app/features/music/recording_chapters.dart';

void main() {
  group('normalizeChapters', () {
    test('يرتب ويزيل التكرار والسالب وغير العددي', () {
      expect(
        normalizeChapters(<Object?>[90, 10, 90, -5, 'x', null, 30.9, 0]),
        <int>[0, 10, 30, 90],
      );
    });

    test('سقف 200 فصل والأبكر يبقى', () {
      final many = List<int>.generate(300, (i) => 300 - i);
      final out = normalizeChapters(many);
      expect(out.length, kMaxRecordingChapters);
      expect(out.first, 1);
      expect(out.last, kMaxRecordingChapters);
    });
  });

  group('add/remove', () {
    test('الإضافة مرتبة والمكرر لا يغيّر شيئًا', () {
      expect(addChapter(<int>[10, 90], 30), <int>[10, 30, 90]);
      expect(addChapter(<int>[10, 30], 30), <int>[10, 30]);
      expect(addChapter(<int>[10], -1), <int>[10]);
    });

    test('لا إضافة بعد بلوغ السقف', () {
      final full = List<int>.generate(kMaxRecordingChapters, (i) => i * 2);
      expect(addChapter(full, 99999).length, kMaxRecordingChapters);
    });

    test('الحذف يزيل الموجود فقط', () {
      expect(removeChapter(<int>[10, 30, 90], 30), <int>[10, 90]);
      expect(removeChapter(<int>[10], 99), <int>[10]);
    });
  });

  group('التنقل بين الفصول', () {
    const chapters = <int>[0, 60, 150];

    test('chapterIndexAt قبل أول فصل وعنده وبين الفصول', () {
      expect(chapterIndexAt(<int>[60, 150], 30), -1);
      expect(chapterIndexAt(chapters, 0), 0);
      expect(chapterIndexAt(chapters, 149), 1);
      expect(chapterIndexAt(chapters, 9999), 2);
    });

    test('التالي والسابق بسلوك إعادة بداية الفصل', () {
      expect(nextChapterSec(chapters, 60), 150);
      expect(nextChapterSec(chapters, 150), isNull);
      // بعد 3 ثوانٍ من بداية الفصل: السابق يعيد لبدايته.
      expect(previousChapterSec(chapters, 100), 60);
      // قريب من البداية: السابق يذهب للفصل الذي قبله.
      expect(previousChapterSec(chapters, 62), 0);
      expect(previousChapterSec(chapters, 1), isNull);
      expect(previousChapterSec(<int>[60], 30), isNull);
    });
  });

  group('خريطة التخزين', () {
    test('فك متسامح: فاسد أو أنواع غريبة لا ترمي', () {
      expect(decodeChaptersMap(null), isEmpty);
      expect(decodeChaptersMap('ليس json'), isEmpty);
      expect(decodeChaptersMap('[1,2]'), isEmpty);
      expect(
        decodeChaptersMap('{"a":[90,10,10,-1,"x"],"b":"نص","c":[]}'),
        <String, List<int>>{
          'a': <int>[10, 90],
        },
      );
    });

    test('تشفير ينظّف ويحذف الفارغ ويرجع كما هو عند الفك', () {
      final encoded = encodeChaptersMap(<String, List<int>>{
        'a': <int>[90, 10, 10],
        'b': <int>[],
      });
      expect(decodeChaptersMap(encoded), <String, List<int>>{
        'a': <int>[10, 90],
      });
    });
  });

  group('AudioStudioUtils bookmarks', () {
    test('حفظ وقراءة منظّفة، والفارغ يمسح المدخل فعلًا', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const path = '/music/Thalab Recordings/تسجيل_1.m4a';
      await AudioStudioUtils.saveBookmarks(path, <int>[90, 10, 10, -3]);
      expect(await AudioStudioUtils.loadBookmarks(path), <int>[10, 90]);
      expect(
        (await AudioStudioUtils.loadAllBookmarks()).keys,
        contains('تسجيل_1'),
      );

      await AudioStudioUtils.saveBookmarks(path, const <int>[]);
      expect(await AudioStudioUtils.loadBookmarks(path), isEmpty);
      expect(await AudioStudioUtils.loadAllBookmarks(), isEmpty);
    });

    test('removeBookmarks لا يمس فصول تسجيل آخر', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await AudioStudioUtils.saveBookmarks('/a/واحد.m4a', <int>[5]);
      await AudioStudioUtils.saveBookmarks('/a/اتنين.m4a', <int>[7]);
      await AudioStudioUtils.removeBookmarks('/a/واحد.m4a');
      expect(await AudioStudioUtils.loadBookmarks('/a/واحد.m4a'), isEmpty);
      expect(await AudioStudioUtils.loadBookmarks('/a/اتنين.m4a'), <int>[7]);
    });

    test('بيانات قديمة فاسدة في التخزين لا تكسر القراءة', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'audio_bookmarks': '{"تسجيل":["x",null,45]}',
      });
      expect(
        await AudioStudioUtils.loadBookmarks('/a/تسجيل.m4a'),
        <int>[45],
      );
    });
  });
}
