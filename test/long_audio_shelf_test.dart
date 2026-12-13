import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/music/long_audio_shelf.dart';
import 'package:thalab_app/features/music/long_audio_shelf_view.dart';
import 'package:thalab_app/features/music/music_models.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

ThalabAudioTrack _track(
  String id,
  String title,
  int seconds, {
  String path = '/storage/emulated/0/Music/x.mp3',
}) =>
    ThalabAudioTrack(
      id: id,
      title: title,
      subtitle: '',
      folder: 'Music',
      path: path,
      durationSeconds: seconds,
      dateAdded: 0,
      sourceType: 'media',
    );

void main() {
  final lesson = _track('42', 'درس الفقه الأول', 3600);
  String titleOf(ThalabAudioTrack t) => t.title;

  group('مفتاح اسم/مدة وحلّ على الجهاز', () {
    test('المفتاح بلا مسار ولا معرّف جهاز', () {
      final item = LongShelfItem.fromTrack(lesson, displayTitle: lesson.title);
      expect(item.key, contains('3600'));
      expect(item.key, isNot(contains('/')));
      expect(item.key, isNot(contains('42')));
      expect(encodeLongShelf([item]), isNot(contains('/storage')));
    });

    test('حلّ تام، وتقارب مدة وحيد، وغموض = لا حلّ', () {
      final item = LongShelfItem.fromTrack(lesson, displayTitle: lesson.title);
      expect(
        resolveLongShelfTrack(item, [lesson], titleOf: titleOf)?.id,
        '42',
      );
      final near = _track('7', 'درس الفقه الأول', 3601);
      expect(
        resolveLongShelfTrack(item, [near], titleOf: titleOf)?.id,
        '7',
      );
      final near2 = _track('8', 'درس الفقه الأول', 3599);
      expect(
        resolveLongShelfTrack(item, [near, near2], titleOf: titleOf),
        isNull,
      );
      expect(resolveLongShelfTrack(item, const [], titleOf: titleOf), isNull);
    });

    test('اقتراح الطويل فقط وغير الموجود على الرف', () {
      final short = _track('1', 'أغنية', 200);
      final long2 = _track('2', 'كتاب صوتي', 7200);
      final item = LongShelfItem.fromTrack(lesson, displayTitle: lesson.title);
      final candidates = longShelfCandidates(
        [short, lesson, long2],
        [item],
        titleOf: titleOf,
      );
      expect(candidates.map((t) => t.id), ['2']);
    });
  });

  group('موضع وعلامات وترتيب', () {
    test('تقدّم وباقٍ ومنتهٍ بصدق', () {
      const item = LongShelfItem(
        key: 'k',
        title: 'درس',
        durationSeconds: 3600,
        positionSeconds: 1800,
      );
      expect(item.progress, 0.5);
      expect(item.remainingSeconds, 1800);
      expect(item.finished, isFalse);
      expect(item.copyWith(positionSeconds: 3595).finished, isTrue);
      expect(item.copyWith(positionSeconds: 0).started, isFalse);
    });

    test('علامات مرتبة، نفس الثانية تحدّث، وحذف يعمل', () {
      var item = const LongShelfItem(
        key: 'k',
        title: 'درس',
        durationSeconds: 3600,
      );
      item = item.withBookmark(600, 'باب ثانٍ').withBookmark(60, '');
      expect(item.bookmarks.map((b) => b.positionSeconds), [60, 600]);
      item = item.withBookmark(600, 'ملاحظة جديدة');
      expect(item.bookmarks, hasLength(2));
      expect(item.bookmarks.last.note, 'ملاحظة جديدة');
      item = item.withoutBookmark(60);
      expect(item.bookmarks.single.positionSeconds, 600);
      // علامة بعد النهاية تُثبّت عند النهاية لا تتجاوزها.
      expect(item.withBookmark(99999, '').bookmarks.last.positionSeconds, 3600);
    });

    test('الترتيب: جارٍ ثم جديد ثم منتهٍ', () {
      LongShelfItem make(String title, int pos, int played, int added) =>
          LongShelfItem(
            key: title,
            title: title,
            durationSeconds: 1000,
            positionSeconds: pos,
            lastPlayedMs: played,
            addedAtMs: added,
          );
      final sorted = sortedLongShelf([
        make('منتهٍ', 1000, 900, 1),
        make('جديد', 0, 0, 500),
        make('جارٍ قديم', 100, 100, 1),
        make('جارٍ حديث', 100, 800, 1),
      ]);
      expect(sorted.map((i) => i.title),
          ['جارٍ حديث', 'جارٍ قديم', 'جديد', 'منتهٍ']);
    });
  });

  group('مخزن محصّن وقرار النسخة', () {
    test('مفتاح مستورد مشوّه يُعاد اشتقاقه ومسار لا يصبح هوية', () {
      final items = decodeLongShelf(
        '[{"k":"/storage/secret.mp3","t":"درس","d":3600,"p":99999,"v":99,'
        '"b":[{"s":60,"n":"علامة"},{"s":99999},{"s":-1}]},'
        '{"t":"","d":10},{"t":"بلا مدة"}]',
      );
      expect(items, hasLength(1));
      expect(items.single.key, isNot(contains('/')));
      expect(items.single.positionSeconds, 3600);
      expect(items.single.speed, 2.5);
      expect(items.single.bookmarks.single.note, 'علامة');
      expect(decodeLongShelf('لا'), isEmpty);
    });

    test('يدخل النسخة بلا مسارات جهاز', () async {
      final item = LongShelfItem.fromTrack(lesson, displayTitle: lesson.title)
          .copyWith(positionSeconds: 600)
          .withBookmark(300, 'وقفت هنا');
      SharedPreferences.setMockInitialValues({
        longShelfPrefsKey: encodeLongShelf([item]),
      });
      final prefs = await SharedPreferences.getInstance();
      expect(isBackupSecretKey(longShelfPrefsKey), isFalse);
      final snapshot = backupSnapshotPrefs(prefs);
      expect(snapshot, contains(longShelfPrefsKey));
      expect('${snapshot[longShelfPrefsKey]}', isNot(contains('/storage')));
      expect('${snapshot[longShelfPrefsKey]}', contains('وقفت هنا'));
    });
  });

  group('اكتشاف وبحث ومفضلة', () {
    test('في السجل ويُبحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.byId('long_shelf');
      expect(tool, isNotNull);
      expect(tool!.matches('رف الصوتيات'), isTrue);
      expect(tool.matches('كتاب صوتي'), isTrue);
      expect(tool.matches('audiobook'), isTrue);
      expect(tool.matches('Long Audio'), isTrue);
    });
  });

  group('عرض بلغتين', () {
    Future<void> pump(WidgetTester tester, Locale locale) async {
      final item = LongShelfItem.fromTrack(lesson, displayTitle: lesson.title)
          .copyWith(positionSeconds: 1800)
          .withBookmark(600, 'باب مهم');
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LongAudioShelfView(
            shelf: [item],
            tracks: [lesson],
            titleOf: titleOf,
            onPlayItem: (item, {fromSeconds}) async => true,
            onAddTrack: (_) async => true,
            onRemoveItem: (_) async {},
            onSetSpeed: (_, __) async {},
            onBookmarkHere: (_, __) async => null,
            onDeleteBookmark: (_, __) async {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('عربي: استكمال وعلامات', (tester) async {
      await pump(tester, const Locale('ar'));
      expect(find.textContaining('استكمل من'), findsWidgets);
      expect(find.textContaining('علامات الاستماع'), findsOneWidget);
    });

    testWidgets('إنجليزي: استكمال موطّن', (tester) async {
      await pump(tester, const Locale('en'));
      expect(find.textContaining('Resume at'), findsWidgets);
      expect(find.textContaining('Listening bookmarks'), findsOneWidget);
    });
  });
}
