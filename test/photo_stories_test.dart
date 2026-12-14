import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/media/photo_stories.dart';
import 'package:thalab_app/features/more/more_registry.dart';

PhotoStoryRecipe _recipe({
  String id = 's1',
  StorySourceKind kind = StorySourceKind.album,
  String source = 'Family',
  String track = 'Song',
  int duration = 200,
  int interval = 4,
}) =>
    PhotoStoryRecipe(
      id: id,
      name: 'My story',
      sourceKind: kind,
      sourceName: source,
      trackTitle: track,
      trackDurationSeconds: duration,
      intervalSeconds: interval,
      createdAtMs: 123,
    );

void main() {
  group('قصصي G3 — وصفات', () {
    test('ترميز/فكّ دائري يحفظ الوصفة بلا معرّفات جهاز', () {
      final encoded = encodePhotoStories(<PhotoStoryRecipe>[_recipe()]);
      expect(encoded, isNot(contains('/storage')));
      final decoded = decodePhotoStories(encoded);
      expect(decoded, hasLength(1));
      expect(decoded.single.sourceName, 'Family');
      expect(decoded.single.trackTitle, 'Song');
      expect(decoded.single.intervalSeconds, 4);
    });

    test('فكّ متسامح: مشوّه يُسقط وحده والتكرار والسقف محترمان', () {
      expect(decodePhotoStories(null), isEmpty);
      expect(decodePhotoStories('not json'), isEmpty);
      expect(decodePhotoStories('{"a":1}'), isEmpty);
      final raw = encodePhotoStories(<PhotoStoryRecipe>[
        _recipe(id: 'a'),
        _recipe(id: 'a'),
        _recipe(id: 'b', kind: StorySourceKind.tag, source: ''),
      ]);
      // الوسم بلا اسم مصدر وصفة لا تُحلّ — تُسقط عند الفكّ.
      expect(decodePhotoStories(raw).map((s) => s.id), <String>['a']);
    });

    test('الإيقاع يُقيَّد 2..15 عند الفكّ', () {
      final fast = PhotoStoryRecipe.fromJson(<String, dynamic>{
        'id': 'x',
        'n': 'n',
        'k': 'favorites',
        'i': 1,
      });
      final slow = PhotoStoryRecipe.fromJson(<String, dynamic>{
        'id': 'x',
        'n': 'n',
        'k': 'memory',
        'i': 99,
      });
      expect(fast!.intervalSeconds, photoStoryIntervalMinSec);
      expect(slow!.intervalSeconds, photoStoryIntervalMaxSec);
    });

    test('إضافة/استبدال/حذف والسقف بلا إسقاط صامت', () {
      var stories = upsertPhotoStory(const <PhotoStoryRecipe>[], _recipe())!;
      stories = upsertPhotoStory(stories, _recipe(id: 's2'))!;
      expect(stories.map((s) => s.id), <String>['s2', 's1']);
      stories = upsertPhotoStory(stories, _recipe(id: 's1', source: 'Trips'))!;
      expect(stories.map((s) => s.id), <String>['s2', 's1']);
      expect(stories.last.sourceName, 'Trips');
      expect(removePhotoStory(stories, 's2').single.id, 's1');

      final full = List<PhotoStoryRecipe>.generate(
          photoStoriesCap, (i) => _recipe(id: 'id$i'));
      expect(upsertPhotoStory(full, _recipe(id: 'new')), isNull);
      expect(upsertPhotoStory(full, _recipe(id: 'id0')), isNotNull);
    });
  });

  group('قصصي G3 — حلّ على جهاز آخر', () {
    test('ألبوم ومقطع بالاسم المطبّع، والمفقود يُعلن لا يُخفى', () {
      final recipe = _recipe(source: 'عائلة', track: 'أغنية');
      final found = resolvePhotoStory(
        recipe,
        albumNames: const <String>['عائله'],
        tagNames: const <String>[],
        trackKeys: <String>[storyTrackKeyOf('اغنيه', 200)],
      );
      expect(found.complete, isTrue);

      final missing = resolvePhotoStory(
        recipe,
        albumNames: const <String>['Other'],
        tagNames: const <String>[],
        trackKeys: const <String>[],
      );
      expect(missing.sourceFound, isFalse);
      expect(missing.trackFound, isFalse);
      expect(missing.playable, isFalse);
    });

    test('ذكرى/مفضلة مصدر دائم، وبلا موسيقى ليست ناقصة', () {
      final recipe = _recipe(
          kind: StorySourceKind.memory, source: '', track: '', duration: 0);
      final r = resolvePhotoStory(
        recipe,
        albumNames: const <String>[],
        tagNames: const <String>[],
        trackKeys: const <String>[],
      );
      expect(r.complete, isTrue);
      expect(r.trackWanted, isFalse);
    });
  });

  group('قصصي G3 — ترتيب العرض', () {
    test('سقف الشرائح يُعلن والخلط حتمي بالبذرة', () {
      final items = List<int>.generate(photoStorySlidesCap + 5, (i) => i);
      final ordered = orderStorySlides<int>(items, shuffle: false);
      expect(ordered.slides, hasLength(photoStorySlidesCap));
      expect(ordered.truncated, isTrue);

      final a = orderStorySlides<int>(items, shuffle: true, seed: 7).slides;
      final b = orderStorySlides<int>(items, shuffle: true, seed: 7).slides;
      expect(a, b);
      expect(a.toSet(), hasLength(photoStorySlidesCap));
    });

    test('الفهرس التالي دائري في الاتجاهين', () {
      expect(nextStoryIndex(2, 3), 0);
      expect(nextStoryIndex(0, 3, forward: false), 2);
      expect(nextStoryIndex(0, 0), -1);
    });
  });

  test('قرار النسخة: الوصفات تدخل بلا معرّفات جهاز', () async {
    expect(isBackupSecretKey(photoStoriesPrefsKey), isFalse);
    SharedPreferences.setMockInitialValues(<String, Object>{
      photoStoriesPrefsKey: encodePhotoStories(<PhotoStoryRecipe>[_recipe()]),
    });
    final prefs = await SharedPreferences.getInstance();
    final snapshot = backupSnapshotPrefs(prefs);
    expect(snapshot[photoStoriesPrefsKey], isA<String>());
    expect(
        snapshot[photoStoriesPrefsKey] as String, isNot(contains('/storage')));
  });

  test('السجل: قصصي يصل للبحث بالعربية والإنجليزية', () {
    final tool = MoreRegistry.byId('photo_stories');
    expect(tool, isNotNull);
    expect(tool!.matches('قصصي'), isTrue);
    expect(tool.matches('slideshow'), isTrue);
    expect(tool.matches('عرض شرائح'), isTrue);
  });
}
