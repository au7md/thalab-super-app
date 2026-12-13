// «محطة مكتبتي» (Mu4): قواعد توليد صريحة من الإحصاء والمفضلة
// والإضافة وعدم الاستماع، خلط صادق لا يغيّر المجموعة، محطات
// محفوظة كقواعد تدخل النسخة الاحتياطية، وعرض موطّن مدمج بالبحث
// والمفضلة والبحث الشامل.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/music/library_radio.dart';
import 'package:thalab_app/features/music/library_radio_view.dart';
import 'package:thalab_app/features/music/listening_stats.dart';
import 'package:thalab_app/features/music/music_models.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

const int _day = Duration.millisecondsPerDay;
final int _now = DateTime(2026, 12, 13).millisecondsSinceEpoch;

ThalabAudioTrack _track(String id, String title,
        {int addedDaysAgo = 0, String artist = ''}) =>
    ThalabAudioTrack(
      id: id,
      title: title,
      subtitle: 'مجلد',
      folder: 'مجلد',
      path: '/music/$id.mp3',
      durationSeconds: 180,
      dateAdded: _now - addedDaysAgo * _day,
      sourceType: 'device',
      artist: artist,
    );

/// مكتبة تغطي كل القواعد:
/// 1 قديم الاستماع (٩٠ يومًا)، 2 أقدم (٢٠٠)، 3 حديث الاستماع،
/// 4 في «آخر ما استمعت» رغم قدمه، 5 سُمع قبل تسجيل الوقت،
/// 6 لم يُسمع قط (الأقدم إضافة)، 7 لم يُسمع قط (أحدث)،
/// 8 سمع جزئيًا بلا عدّ، 9 مفضلة كثيرة الاستماع حديثًا.
List<ThalabAudioTrack> _library() => [
      _track('1', 'تلاوة قديمة', addedDaysAgo: 300, artist: 'أحمد المنشد'),
      _track('2', 'نشيد منسي', addedDaysAgo: 400, artist: 'احمد المنشد'),
      _track('3', 'درس حديث', addedDaysAgo: 10),
      _track('4', 'محاضرة أخيرة', addedDaysAgo: 500),
      _track('5', 'صوت بلا وقت', addedDaysAgo: 600),
      _track('6', 'جديد منسي', addedDaysAgo: 200),
      _track('7', 'وصل أمس', addedDaysAgo: 1),
      _track('8', 'بدأته ولم أكمل', addedDaysAgo: 50),
      _track('9', 'المفضل اليومي', addedDaysAgo: 100, artist: 'منشد آخر'),
    ];

Map<String, int> _plays() => {'1': 2, '2': 5, '3': 1, '4': 3, '5': 1, '9': 9};

Map<String, TrackListeningStat> _stats() => {
      '1': TrackListeningStat(
          listenedSeconds: 400, lastPlayedMs: _now - 90 * _day),
      '2': TrackListeningStat(
          listenedSeconds: 900, lastPlayedMs: _now - 200 * _day),
      '3': TrackListeningStat(
          listenedSeconds: 60, lastPlayedMs: _now - 2 * _day),
      '4': TrackListeningStat(
          listenedSeconds: 500, lastPlayedMs: _now - 120 * _day),
      '5': const TrackListeningStat(listenedSeconds: 120),
      '8': const TrackListeningStat(listenedSeconds: 20),
      '9': TrackListeningStat(listenedSeconds: 2000, lastPlayedMs: _now - _day),
    };

LibraryRadioQueue _gen(LibraryRadioMode mode,
        {bool shuffle = false, int? limit, math.Random? random}) =>
    generateLibraryRadioQueue(
      tracks: _library(),
      mode: mode,
      favorites: const {'9', '1', 'غير-موجود'},
      playCounts: _plays(),
      stats: _stats(),
      recentIds: const ['9', '3', '4'],
      titleOf: (t) => t.title,
      nowMs: _now,
      limit: limit ?? libraryRadioQueueLimit,
      shuffle: shuffle,
      random: random,
    );

List<String> _ids(LibraryRadioQueue q) => q.tracks.map((t) => t.id).toList();

void main() {
  group('قواعد التوليد', () {
    test('لم أسمعه منذ زمن: الأقدم أولًا، وبلا وقت في الآخر، بلا حديث/أخير',
        () {
      final q = _gen(LibraryRadioMode.rediscover);
      // 2 (٢٠٠ يوم) ثم 1 (٩٠) ثم 5 بلا وقت؛ 3 حديث، 4 في الأخيرة،
      // 9 حديث وفي الأخيرة، و6/7/8 بلا استماعة محسوبة.
      expect(_ids(q), ['2', '1', '5']);
      expect(q.eligibleCount, 3);
    });

    test('مفضلتي: المفضلة الموجودة فقط، الأكثر استماعًا أولًا', () {
      expect(_ids(_gen(LibraryRadioMode.favorites)), ['9', '1']);
    });

    test('أحدث ما أُضيف: كل المكتبة من الأحدث إضافة', () {
      expect(_ids(_gen(LibraryRadioMode.recentlyAdded)),
          ['7', '3', '8', '9', '6', '1', '2', '4', '5']);
    });

    test('لم أسمعه قط: بلا عدّ وبلا ثانية متراكمة، الأقدم إضافة أولًا', () {
      // 8 سمع ٢٠ ثانية فليس «قط» بصدق، فيُستبعد.
      expect(_ids(_gen(LibraryRadioMode.unplayed)), ['6', '7']);
    });

    test('الأكثر استماعًا: بالعدّ ثم وقت الاستماع', () {
      expect(_ids(_gen(LibraryRadioMode.mostPlayed)),
          ['9', '2', '4', '1', '5', '3']);
    });

    test('فنان واحد: مطابقة مطبّعة للاسم، الأكثر استماعًا أولًا', () {
      final q = generateLibraryRadioQueue(
        tracks: _library(),
        mode: LibraryRadioMode.artist,
        favorites: const {},
        playCounts: _plays(),
        stats: _stats(),
        recentIds: const [],
        titleOf: (t) => t.title,
        nowMs: _now,
        artist: 'أحمد المنشد',
      );
      // 1 و2 نفس الفنان بصورتين إملائيتين؛ 2 أكثر استماعًا.
      expect(_ids(q), ['2', '1']);
      expect(q.eligibleCount, 2);
      final none = generateLibraryRadioQueue(
        tracks: _library(),
        mode: LibraryRadioMode.artist,
        favorites: const {},
        playCounts: _plays(),
        stats: _stats(),
        recentIds: const [],
        titleOf: (t) => t.title,
        nowMs: _now,
      );
      expect(none.tracks, isEmpty);
      final artists = libraryRadioArtists(_library());
      expect(artists.map((a) => a.count), containsAll([2, 1]));
      expect(artists.length, 2);
    });

    test('السقف يقطع الطابور ويُبقي عدد المطابقين صادقًا', () {
      final q = _gen(LibraryRadioMode.recentlyAdded, limit: 3);
      expect(_ids(q), ['7', '3', '8']);
      expect(q.eligibleCount, 9);
    });

    test('معرّفات مكررة في المكتبة لا تتكرر في الطابور', () {
      final dup = [..._library(), _track('7', 'نسخة مكررة', addedDaysAgo: 0)];
      final q = generateLibraryRadioQueue(
        tracks: dup,
        mode: LibraryRadioMode.recentlyAdded,
        favorites: const {},
        playCounts: const {},
        stats: const {},
        recentIds: const [],
        titleOf: (t) => t.title,
        nowMs: _now,
      );
      expect(_ids(q).where((id) => id == '7').length, 1);
      expect(q.eligibleCount, 9);
    });

    test('الخلط يعيد ترتيب نفس المختارين فقط وببذرة ثابتة يتكرر', () {
      final plain = _gen(LibraryRadioMode.recentlyAdded, limit: 5);
      final shuffled = _gen(LibraryRadioMode.recentlyAdded,
          limit: 5, shuffle: true, random: math.Random(42));
      final again = _gen(LibraryRadioMode.recentlyAdded,
          limit: 5, shuffle: true, random: math.Random(42));
      expect(_ids(shuffled).toSet(), _ids(plain).toSet());
      expect(_ids(shuffled), _ids(again));
      expect(shuffled.eligibleCount, plain.eligibleCount);
    });

    test('مكتبة فارغة: طابور فارغ بلا استثناء في كل وضع', () {
      for (final mode in LibraryRadioMode.values) {
        final q = generateLibraryRadioQueue(
          tracks: const [],
          mode: mode,
          favorites: const {},
          playCounts: const {},
          stats: const {},
          recentIds: const [],
          titleOf: (t) => t.title,
          nowMs: _now,
          shuffle: true,
        );
        expect(q.tracks, isEmpty);
        expect(q.eligibleCount, 0);
      }
    });
  });

  group('المحطات المحفوظة', () {
    test('ذهاب وعودة: الاسم والوضع والخلط ومعامل الفنان فقط', () {
      const stations = [
        LibraryRadioStation(
            name: 'صباحي', mode: LibraryRadioMode.rediscover, shuffle: true),
        LibraryRadioStation(name: 'مفضلتي', mode: LibraryRadioMode.favorites),
        LibraryRadioStation(
            name: 'منشدي', mode: LibraryRadioMode.artist, param: 'أحمد المنشد'),
      ];
      final encoded = encodeLibraryRadioStations(stations);
      expect(encoded, isNot(contains('/music')));
      expect(decodeLibraryRadioStations(encoded), stations);
    });

    test('فكّ متسامح: المشوّه يُتخطى والمكرر يُبقي الأول وبسقف', () {
      final raw = '[ {"name":"أ","mode":"unplayed","shuffle":true},'
          ' {"name":"أ","mode":"favorites"},'
          ' {"name":"","mode":"favorites"},'
          ' {"name":"ب","mode":"وضع-مجهول"},'
          ' "نص", 42,'
          ' {"name":"ج","mode":"most_played","shuffle":"نعم"} ]';
      final stations = decodeLibraryRadioStations(raw);
      expect(stations.map((s) => s.name), ['أ', 'ج']);
      expect(stations.first.shuffle, isTrue);
      expect(stations.last.shuffle, isFalse);
      expect(decodeLibraryRadioStations('ليس JSON'), isEmpty);
      expect(decodeLibraryRadioStations('{"name":"أ"}'), isEmpty);
      expect(decodeLibraryRadioStations(null), isEmpty);

      final many = encodeLibraryRadioStations([
        for (var i = 0; i < 30; i++)
          LibraryRadioStation(
              name: 'محطة $i', mode: LibraryRadioMode.recentlyAdded),
      ]);
      expect(decodeLibraryRadioStations(many).length, libraryRadioStationsCap);
    });

    test('قرار النسخة: القواعد تدخل النسخة كما هي وتُسترجع', () async {
      final encoded = encodeLibraryRadioStations(const [
        LibraryRadioStation(
            name: 'ليلي', mode: LibraryRadioMode.unplayed, shuffle: true),
      ]);
      SharedPreferences.setMockInitialValues({
        libraryRadioStationsPrefsKey: encoded,
      });
      final prefs = await SharedPreferences.getInstance();
      final snapshot = backupSnapshotPrefs(prefs);
      expect(snapshot[libraryRadioStationsPrefsKey], encoded);
      expect(isBackupSecretKey(libraryRadioStationsPrefsKey), isFalse);

      SharedPreferences.setMockInitialValues({});
      final fresh = await SharedPreferences.getInstance();
      await restoreBackupPrefs(fresh, snapshot);
      expect(fresh.getString(libraryRadioStationsPrefsKey), encoded);
    });
  });

  group('الدمج في البحث الشامل والمفضلة', () {
    test('أداة المحطة في السجل وتطابق البحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.all.firstWhere((t) => t.id == 'library_radio');
      expect(tool.matches('محطة مكتبتي'), isTrue);
      expect(tool.matches('راديو'), isTrue);
      expect(tool.matches('library radio'), isTrue);
      expect(tool.matches('unplayed'), isTrue);
      expect(tool.titleFor(lookupAppLocalizations(const Locale('ar'))),
          'محطة مكتبتي');
      expect(tool.titleFor(lookupAppLocalizations(const Locale('en'))),
          'My library radio');
    });
  });

  group('العرض', () {
    setUpAll(loadFonts);

    void tallView(WidgetTester t) {
      t.view.physicalSize = const Size(1080, 3200);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
    }

    Widget app({
      Locale locale = LocaleController.arabic,
      bool reducedMotion = false,
      String query = '',
      List<LibraryRadioStation> stations = const [],
      void Function(List<ThalabAudioTrack>, int)? onPlay,
      void Function(String)? onToggleFavorite,
      Future<bool> Function(LibraryRadioStation)? onSaveStation,
    }) {
      return MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThalabTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: reducedMotion),
              child: LibraryRadioView(
                tracks: _library(),
                favorites: const {'9', '1'},
                playCounts: _plays(),
                stats: _stats(),
                recentIds: const ['9', '3', '4'],
                stations: stations,
                titleOf: (t) => t.title,
                query: query,
                onPlay: onPlay ?? (_, __) {},
                onToggleFavorite: onToggleFavorite ?? (_) {},
                onSaveStation: onSaveStation ?? (_) async => true,
                onDeleteStation: (_) async {},
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('بالعربية: الأوضاع والقاعدة والطابور وسبب كل مقطع', (t) async {
      tallView(t);
      await t.pumpWidget(app());
      await t.pump(const Duration(milliseconds: 1600));
      expect(find.text('محطة مكتبتي'), findsWidgets);
      expect(find.text('لم أسمعه منذ زمن'), findsOneWidget);
      expect(find.text('لم أسمعه قط'), findsOneWidget);
      expect(find.textContaining('أكثر من ٣٠ يومًا'), findsOneWidget);
      expect(find.textContaining('لا يضيف مقاطع من خارجها'), findsOneWidget);
      expect(find.text('3 من 3 مطابقة للقاعدة'), findsOneWidget);
      expect(find.text('نشيد منسي'), findsOneWidget);
      expect(find.textContaining('آخر استماعة محسوبة'), findsWidgets);
      expect(find.text('سُمع قبل بدء تسجيل وقت آخر استماعة'), findsOneWidget);
      expect(find.text('تشغيل المحطة'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('تبديل الوضع يعيد التوليد، والتشغيل بالترتيب المعروض',
        (t) async {
      tallView(t);
      List<String>? playedIds;
      int? playedIndex;
      await t.pumpWidget(app(onPlay: (queue, index) {
        playedIds = queue.map((e) => e.id).toList();
        playedIndex = index;
      }));
      await t.pump(const Duration(milliseconds: 1600));
      await t.tap(find.text('لم أسمعه قط'));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('جديد منسي'), findsOneWidget);
      expect(find.text('لم تُحسب له استماعة بعد'), findsWidgets);
      await t.tap(find.text('تشغيل المحطة'));
      await t.pump();
      expect(playedIds, ['6', '7']);
      expect(playedIndex, 0);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('البحث داخل المحطة يصفّي المعروض والتشغيل يتبعه', (t) async {
      tallView(t);
      List<String>? playedIds;
      await t.pumpWidget(app(
        query: 'منسي',
        onPlay: (queue, _) => playedIds = queue.map((e) => e.id).toList(),
      ));
      await t.pump(const Duration(milliseconds: 1600));
      expect(find.text('نتائج البحث داخل المحطة: 1'), findsOneWidget);
      expect(find.text('نشيد منسي'), findsOneWidget);
      expect(find.text('تلاوة قديمة'), findsNothing);
      await t.tap(find.text('تشغيل المحطة'));
      await t.pump();
      expect(playedIds, ['2']);
      await unmountScreen(t);
    });

    testWidgets('قلب المفضلة معلن بالعنوان ويبدّل', (t) async {
      tallView(t);
      String? toggled;
      await t.pumpWidget(app(onToggleFavorite: (id) => toggled = id));
      await t.pump(const Duration(milliseconds: 1600));
      final fav = find.byTooltip('إضافة «نشيد منسي» إلى المفضلة');
      expect(fav, findsOneWidget);
      await t.tap(fav);
      await t.pump();
      expect(toggled, '2');
      await unmountScreen(t);
    });

    testWidgets('حفظ محطة بالاسم الحالي ووضعها وخلطها', (t) async {
      tallView(t);
      LibraryRadioStation? saved;
      await t.pumpWidget(app(onSaveStation: (s) async {
        saved = s;
        return true;
      }));
      await t.pump(const Duration(milliseconds: 1600));
      await t.tap(find.text('حفظ كمحطة'));
      await t.pump(const Duration(milliseconds: 600));
      await t.enterText(find.byType(TextField), 'محطة الصباح');
      await t.tap(find.text('حفظ'));
      await t.pump(const Duration(milliseconds: 600));
      expect(saved?.name, 'محطة الصباح');
      expect(saved?.mode, LibraryRadioMode.rediscover);
      expect(saved?.shuffle, isFalse);
      await unmountScreen(t);
    });

    testWidgets('محطة محفوظة تظهر بقاعدتها وتحمّلها عند النقر', (t) async {
      tallView(t);
      await t.pumpWidget(app(stations: const [
        LibraryRadioStation(
            name: 'اكتشافاتي', mode: LibraryRadioMode.unplayed, shuffle: true),
      ]));
      await t.pump(const Duration(milliseconds: 1600));
      expect(find.text('محطاتي المحفوظة'), findsOneWidget);
      expect(find.text('لم أسمعه قط • بترتيب مخلوط'), findsOneWidget);
      await t.tap(find.text('اكتشافاتي'));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('جديد منسي'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('فنان واحد: اختيار افتراضي للأكبر وتبديل الفنان', (t) async {
      tallView(t);
      await t.pumpWidget(app());
      await t.pump(const Duration(milliseconds: 1600));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.text('فنان واحد'));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('فقط، الأكثر استماعًا أولًا'), findsOneWidget);
      expect(find.text('نشيد منسي'), findsOneWidget);
      expect(find.text('تلاوة قديمة'), findsOneWidget);
      expect(find.text('المفضل اليومي'), findsNothing);
      await t.tap(find.textContaining('منشد آخر'));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('المفضل اليومي'), findsOneWidget);
      expect(find.text('نشيد منسي'), findsNothing);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('بالإنجليزية وتقليل الحركة: يظهر فورًا بلا استثناء', (t) async {
      tallView(t);
      await t.pumpWidget(
          app(locale: LocaleController.english, reducedMotion: true));
      await t.pump();
      expect(find.text('My library radio'), findsWidgets);
      expect(find.text('Not heard in a while'), findsOneWidget);
      expect(find.text('Never played'), findsOneWidget);
      expect(find.textContaining('over 30 days ago'), findsOneWidget);
      expect(find.text('Play station'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
