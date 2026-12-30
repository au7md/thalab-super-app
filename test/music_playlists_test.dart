import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/music/playlist_logic.dart';

void main() {
  group('فكّ قوائم التشغيل بتسامح', () {
    test('قيم سليمة تُفك بترتيبها وبلا تكرار معرّفات', () {
      final p = decodePlaylists('{"سفر":["1","2","1"],"تركيز":[]}');
      expect(p.keys.toList(), ['سفر', 'تركيز']);
      expect(p['سفر'], ['1', '2']);
    });

    test('JSON مشوّه أو نوع غلط لا يرمي — يرجع فارغًا', () {
      expect(decodePlaylists(null), isEmpty);
      expect(decodePlaylists(''), isEmpty);
      expect(decodePlaylists('{مش json'), isEmpty);
      expect(decodePlaylists('[1,2]'), isEmpty);
      expect(decodePlaylists('"نص"'), isEmpty);
    });

    test('قيمة قائمة مشوّهة تُتخطى وحدها لا القوائم كلها', () {
      // قبل التحصين cast مباشر كان بيوقّع تهيئة قسم الموسيقى كله.
      final p = decodePlaylists(
        '{"أ":"مش قائمة","ب":["3"],"  ":["4"],"ج":[5,null]}',
      );
      expect(p['أ'], isEmpty);
      expect(p['ب'], ['3']);
      expect(p.containsKey('  '), isFalse);
      expect(p['ج'], ['5', 'null']);
    });

    test('عدّادات وعناوين مشوّهة تُنقّى', () {
      expect(decodeIdCounts('{"1":3,"2":"x","3":-1,"4":0}'), {'1': 3});
      expect(decodeIdCounts('مش json'), isEmpty);
      expect(decodeIdTitles('{"1":"اسم","2":5,"3":"  "}'), {'1': 'اسم'});
    });
  });

  group('عمليات القوائم', () {
    test('إنشاء يرفض الفارغ والمكرر بعد القص', () {
      final p = <String, List<String>>{};
      expect(playlistCreate(p, '  سفر '), isTrue);
      expect(p.keys.single, 'سفر');
      expect(playlistCreate(p, 'سفر'), isFalse);
      expect(playlistCreate(p, '   '), isFalse);
    });

    test('إعادة التسمية تحفظ موضع القائمة في الترتيب', () {
      final p = <String, List<String>>{
        'أ': ['1'],
        'ب': ['2'],
        'ج': <String>[],
      };
      expect(playlistRename(p, 'ب', 'وسط'), isTrue);
      expect(p.keys.toList(), ['أ', 'وسط', 'ج']);
      expect(p['وسط'], ['2']);
      expect(playlistRename(p, 'وسط', 'أ'), isFalse);
      expect(playlistRename(p, 'مش موجودة', 'x'), isFalse);
      expect(playlistRename(p, 'وسط', 'وسط'), isTrue);
    });

    test('إضافة بلا تكرار ونقل داخل القائمة بحدود', () {
      final p = <String, List<String>>{
        'ق': ['1', '2'],
      };
      expect(playlistAdd(p, 'ق', ['2', '3', '']), 1);
      expect(p['ق'], ['1', '2', '3']);
      expect(playlistMove(p, 'ق', '3', -1), isTrue);
      expect(p['ق'], ['1', '3', '2']);
      expect(playlistMove(p, 'ق', '1', -1), isFalse);
      expect(playlistMove(p, 'ق', '2', 1), isFalse);
      expect(playlistMove(p, 'غائبة', '1', 1), isFalse);
    });

    test('غير المتاح يُعدّ ويُنظّف صراحةً فقط', () {
      final p = <String, List<String>>{
        'ق': ['1', '9', '8'],
      };
      expect(playlistUnavailableCount(p['ق']!, {'1', '2'}), 2);
      expect(playlistPrune(p, 'ق', {'1', '2'}), 2);
      expect(p['ق'], ['1']);
      expect(playlistPrune(p, 'غائبة', {'1'}), 0);
    });
  });

  group('القوائم الذكية', () {
    test('الأخيرة: دفع للأمام بلا تكرار وبسقف', () {
      expect(recentPush(['1', '2', '3'], '2'), ['2', '1', '3']);
      expect(recentPush(['1', '2'], '3', cap: 2), ['3', '1']);
    });

    test('الأكثر استماعًا: عدد ثم أحدث استماع ثم معرّف — ترتيب ثابت', () {
      final counts = {'a': 5, 'b': 5, 'c': 9, 'd': 0, 'e': 5};
      // b أحدث من a في الأخيرة، وe غائبة عنها فتأتي بعدهما.
      expect(topPlayedIds(counts, ['b', 'a']), ['c', 'b', 'a', 'e']);
      expect(topPlayedIds(counts, const [], cap: 2), ['c', 'a']);
    });
  });

  group('قرار النسخة الاحتياطية لقوائم الموسيقى', () {
    const pathId =
        '/data/user/0/com.au7md.thalab_app/files/voice_recordings/rec1.m4a';

    test('الأسماء والمعرّفات الرقمية تدخل، والمسارات المطلقة تُجرَّد', () {
      final raw = jsonEncode({
        'سفر': ['123', pathId, '456'],
        'تسجيلاتي': [pathId],
      });
      final out = jsonDecode(
        sanitizeAudioBackupValue('audio_custom_playlists', raw) as String,
      ) as Map<String, dynamic>;
      expect(out['سفر'], ['123', '456']);
      // اسم القائمة نفسه بيانات مستخدم ويبقى حتى لو فرغت.
      expect(out['تسجيلاتي'], isEmpty);
    });

    test('خرائط المعرّفات وقوائمها تُجرَّد بنفس القاعدة', () {
      final counts = jsonDecode(
        sanitizeAudioBackupValue(
          'audio_play_counts',
          jsonEncode({'123': 4, pathId: 9}),
        ) as String,
      ) as Map;
      expect(counts, {'123': 4});
      expect(sanitizeAudioBackupValue('audio_favorite_ids', ['123', pathId]), [
        '123',
      ]);
      expect(sanitizeAudioBackupValue('audio_recent_ids', [pathId]), isEmpty);
    });

    test('مفاتيح أخرى وقيم لا تُفكّ تمر كما هي', () {
      expect(sanitizeAudioBackupValue('theme_mode', 'dark'), 'dark');
      expect(
        sanitizeAudioBackupValue('audio_custom_playlists', 'مش json'),
        'مش json',
      );
      expect(sanitizeAudioBackupValue('audio_custom_playlists', null), isNull);
    });

    test('التصدير والاستيراد معًا لا يسرّبان مسارًا', () async {
      SharedPreferences.setMockInitialValues({
        'audio_custom_playlists': jsonEncode({
          'ق': ['123', pathId],
        }),
        'audio_favorite_ids': ['123', pathId],
      });
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      expect(jsonEncode(snap).contains('/data/'), isFalse);
      expect(snap['audio_custom_playlists'], contains('123'));

      // نسخة قديمة قبل القرار: الاستيراد يجرّدها أيضًا.
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs({
          'audio_custom_playlists': jsonEncode({
            'ق': [pathId, '789'],
          }),
        }),
      );
      expect(
        prefs.getString('audio_custom_playlists'),
        isNot(contains('/data/')),
      );
      expect(prefs.getString('audio_custom_playlists'), contains('789'));
    });
  });
}
