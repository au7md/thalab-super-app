// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart'
    show
        Brightness,
        GridView,
        Icons,
        Key,
        Locale,
        MaterialApp,
        Scaffold,
        Scrollable,
        Size,
        Slider,
        ThemeData;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/rafiq/recitations_catalog.dart';
import 'package:thalab_app/features/rafiq/recitations_controller.dart';
import 'package:thalab_app/features/rafiq/recitations_screen.dart';
import 'package:thalab_app/features/rafiq/recitations_tabs.dart';

import 'support/screen_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test('catalog IDs and required source metadata are unique and complete', () {
    final catalog = kAudioCatalog;
    expect(catalog.map((item) => item.id).toSet(), hasLength(catalog.length));
    for (final item in catalog) {
      expect(item.id, isNotEmpty);
      expect(item.title, isNotEmpty);
      expect(item.performer, isNotEmpty);
      expect(item.streamUrl, startsWith('https://'));
      expect(item.source, isNotEmpty);
      expect(item.sourceUrl, startsWith('https://'));
    }
    expect(kMajlisSessions, hasLength(10));
    expect(kMajlisCatalog, hasLength(1008));
    expect(kTawashihRadios, hasLength(6));
    // إذاعة القرآن الكريم من القاهرة أول البثوث برابطها المباشر.
    expect(kTawashihRadios.first.id, 'radio-cairo-quran');
    expect(kTawashihRadios.first.title, 'إذاعة القرآن الكريم من القاهرة');
    expect(
      kTawashihRadios.first.streamUrl,
      'https://stream.radiojar.com/8s5u5tpdtwzuv',
    );
    expect(kTawashihRadios.every((item) => item.live), isTrue);
  });

  test(
    'majlis records use the supplied catalog patterns and exact coverage',
    () {
      expect(kMajlisSessions.first.surahs, hasLength(114));
      expect(kMajlisSessions.first.style, contains('مرتل'));
      expect(kMajlisSessions[2].year, 1387);
      expect(kMajlisSessions[2].surahs, hasLength(114));
      expect(kMajlisSessions[8].surahs, hasLength(31));
      expect(kMajlisSessions[9].surahs, hasLength(65));
      for (final item in kMajlisCatalog) {
        expect(
          item.streamUrl,
          matches(
            RegExp(r'^https://cdn\.mp3quran\.net/audio/.+/r[124]/\d{3}\.mp3$'),
          ),
        );
        expect(
          item.streamUrl,
          endsWith('${item.surah.toString().padLeft(3, '0')}.mp3'),
        );
      }
    },
  );

  test('Arabic search normalizes hamza, taa marbuta, ya and diacritics', () {
    expect(
      normalizeCatalogArabic('إِبْتِهَالَاتٌ'),
      normalizeCatalogArabic('ابتِهالات'),
    );
    expect(
      normalizeCatalogArabic('سُورَةُ الرَّحْمَة'),
      normalizeCatalogArabic('سوره الرحمه'),
    );
    expect(searchAudioCatalog('المنشاوي'), hasLength(342));
    expect(searchAudioCatalog('1387').first.year, 1387);
    expect(groupedAudioSearch('اذكار الصباح')['tawashih'], hasLength(1));
    expect(searchTawashihPerformers('النقشبندي').single.$1, 'سيد النقشبندي');
  });

  test(
    'catalog favorites persist and reject IDs outside the catalog',
    () async {
      SharedPreferences.setMockInitialValues({});
      final c = RecitationsController.instance;
      c.debugResetForTest();
      await c.ensureLoaded();
      await c.toggleCatalogFavorite(kTawashihRadios.first.id);
      await c.toggleCatalogFavorite('unknown-item');
      final prefs = await SharedPreferences.getInstance();
      expect(c.catalogFavorites, {kTawashihRadios.first.id});
      expect(prefs.getStringList('recitations_catalog_favorites'), [
        kTawashihRadios.first.id,
      ]);
    },
  );

  testWidgets('three tabs in order, sheikh index holds every recitation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    RecitationsController.instance.debugResetForTest();
    await RecitationsController.instance.ensureLoaded();
    await renderScreen(tester, const RecitationsScreen());

    for (final label in ['قسم تلاوات', 'القرآن', 'بثوث هادئة', 'المزيد']) {
      expect(find.text(label), findsOneWidget);
    }
    // الترتيب: القرآن ثم بثوث هادئة ثم المزيد (يمينًا لليسار عربيًا).
    final quranX = tester.getCenter(find.text('القرآن')).dx;
    final streamsX = tester.getCenter(find.text('بثوث هادئة')).dx;
    final moreX = tester.getCenter(find.text('المزيد')).dx;
    expect(quranX, greaterThan(streamsX));
    expect(streamsX, greaterThan(moreX));
    // لا كلمة ركن ولا تبويب نوادر ولا اختصار قمر علوي.
    expect(find.textContaining('ركن'), findsNothing);
    expect(find.text('ركن النوادر'), findsNothing);
    expect(find.byIcon(Icons.bedtime_outlined), findsNothing);
    expect(find.textContaining('العفاسي'), findsWidgets);
    expect(find.byType(CircleArtwork), findsWidgets);
    expect(find.byKey(const Key('recitations_sheikh_search')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('recitations_sheikh_search')),
      'المنشاوي',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('محمد صديق المنشاوي'), findsWidgets);
    // فهرس المنشاوي: مرتل ومجوّد وتسجيل 1387هـ باختيار تلاوة.
    await tester.tap(find.textContaining('محمد صديق المنشاوي').first);
    await tester.pumpAndSettle();
    expect(find.text('فهرس السور'), findsOneWidget);
    expect(find.text('اختر تلاوة ثم سورة'), findsOneWidget);
    for (final edition in [
      'mp3quran.majlis.minshawi-murattal',
      'mp3quran.majlis.minshawi-mujawwad',
      'mp3quran.majlis.minshawi-1387',
    ]) {
      expect(
        find.byKey(Key('recitations_recitation_chip_$edition')),
        findsOneWidget,
      );
    }
    expect(find.textContaining('سورة الفاتحة'), findsWidgets);
    final chip1387 = find.byKey(
      const Key('recitations_recitation_chip_mp3quran.majlis.minshawi-1387'),
    );
    await tester.ensureVisible(chip1387);
    await tester.pumpAndSettle();
    await tester.tap(chip1387);
    await tester.pumpAndSettle();
    expect(find.textContaining('1387'), findsWidgets);
    expect(find.textContaining('نادر'), findsWidgets);
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('recitations_sheikh_search')),
      '',
    );
    await tester.pumpAndSettle();
    // تبويب بثوث هادئة في النص: القاهرة أولًا ثم بثوث QuranGo.
    await tester.tap(find.text('بثوث هادئة'));
    await tester.pumpAndSettle();
    expect(find.text('إذاعة القرآن الكريم من القاهرة'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('إذاعة القرآن الكريم من القاهرة')).dy,
      lessThan(tester.getTopLeft(find.text('أذكار الصباح')).dy),
    );
    await tester.scrollUntilVisible(
      find.text('إذاعة متنوعة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('إذاعة متنوعة'), findsOneWidget);
    // المزيد: مفضلة/تنزيلات/مصادر فقط، بلا بثوث.
    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    expect(find.textContaining('المفضلة'), findsWidgets);
    expect(find.textContaining('التنزيلات'), findsWidgets);
    expect(find.text('إذاعة القرآن الكريم من القاهرة'), findsNothing);
    await tester.scrollUntilVisible(
      find.textContaining('المصادر والحقوق'),
      300,
    );
    expect(find.textContaining('المصادر والحقوق'), findsWidgets);
    // لا أسماء منشدين فارغة بلا تسجيلات موثقة.
    expect(find.textContaining('النقشبندي'), findsNothing);
    expect(find.textContaining('طوبار'), findsNothing);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('resume card is shown when a saved position exists', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'recitations_resume':
          '{"item":"ar.husary|18","verse":12,"pos":42,"ayah":false}',
    });
    RecitationsController.instance.debugResetForTest();
    await RecitationsController.instance.ensureLoaded();
    await renderScreen(tester, const RecitationsScreen());
    expect(
      find.byKey(const Key('recitations_continue_resume')),
      findsOneWidget,
    );
    expect(find.textContaining(quran.getSurahNameArabic(18)), findsWidgets);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('continue strips are absent without resume or catalog history', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    await renderScreen(tester, const RecitationsScreen());
    expect(find.byKey(const Key('recitations_continue_resume')), findsNothing);
    expect(find.byKey(const Key('recitations_continue_catalog')), findsNothing);
    await unmountScreen(tester);
  });

  testWidgets('catalog history shows its own continue strip without resume', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'recitations_catalog_history': ['radio-athkar-sabah'],
    });
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    await renderScreen(tester, const RecitationsScreen());
    expect(find.byKey(const Key('recitations_continue_resume')), findsNothing);
    expect(
      find.byKey(const Key('recitations_continue_catalog')),
      findsOneWidget,
    );
    await unmountScreen(tester);
  });

  testWidgets('full player shows circle photo, halo verse and actions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    c.current = const RecitationItem('ar.husary', 18);
    c.currentVerse = 1;
    await renderScreen(tester, const RecitationsPlayerScreen());
    expect(find.byType(CircleArtwork), findsOneWidget);
    expect(
      find.textContaining(quran.getVerse(18, 1, verseEndSymbol: false)),
      findsOneWidget,
    );
    expect(find.textContaining('الآية 1'), findsWidgets);
    expect(find.text('مشغل التلاوة'), findsOneWidget);
    for (final label in ['المفضلة', 'تنزيل', 'تكرار', 'السرعة', 'مؤقت النوم']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('english dark: three tabs and player render without overflow', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const RecitationsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Quran'), findsOneWidget);
    expect(find.text('Calm streams'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
    expect(find.textContaining('Sheikh'), findsWidgets);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(
      scaffold.backgroundColor?.a,
      0,
      reason: 'خلفية القسم هي خلفية التطبيق شفافة فاتحًا وليليًا',
    );
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('majlis player favorites use the catalog favorite identity', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    final item = kMajlisCatalog.first;
    c.current = RecitationItem(item.edition!, item.surah!);
    c.currentVerse = 1;
    await renderScreen(tester, const RecitationsPlayerScreen());

    final favoriteButton = find.byKey(
      const Key('recitations_player_favorite_toggle'),
    );
    await tester.ensureVisible(favoriteButton);
    await tester.tap(favoriteButton);
    await tester.pumpAndSettle();

    expect(c.catalogFavorites, contains(item.id));
    expect(c.favItems, isEmpty);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  test('sleep timer: every option arms and off disarms', () {
    final c = RecitationsController.instance;
    c.debugResetForTest();
    expect(RecitationsController.sleepTimerOptions, [
      5,
      10,
      15,
      30,
      45,
      60,
      90,
    ]);
    for (final m in RecitationsController.sleepTimerOptions) {
      c.setSleepTimer(m);
      expect(c.sleepTimerMinutes, m, reason: 'خيار $m دقيقة يعمل');
      expect(c.sleepMinutesLeft, m);
    }
    c.setSleepTimer(0);
    expect(c.sleepTimerMinutes, 0);
    expect(c.sleepMinutesLeft, 0);
  });

  testWidgets('long verse: small artwork, full verse scrolls, controls fit', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    // أطول آية في القرآن (البقرة 282): لا قصّ ولا ازدحام.
    c.current = const RecitationItem('ar.husary', 2);
    c.currentVerse = 282;
    await renderScreen(tester, const RecitationsPlayerScreen());
    final verse = quran.getVerse(2, 282, verseEndSymbol: false);
    expect(verse.length, greaterThan(320));
    expect(find.textContaining(verse), findsOneWidget);
    expect(
      find.byKey(const Key('recitations_player_verse_scroll')),
      findsOneWidget,
    );
    // الصورة صغُرت مع الآية الطويلة (كانت 196).
    final artwork = tester.getSize(
      find.byKey(const Key('recitations_player_artwork')),
    );
    expect(artwork.width, lessThanOrEqualTo(140));
    expect(tester.takeException(), isNull);
    // التحكم والاختصارات الموحدة بتسمياتها وأهداف لمس ≥48.
    for (final label in [
      'السابق',
      'ترجيع ١٠',
      'تشغيل',
      'تقديم ١٠',
      'التالي',
      'المفضلة',
      'تنزيل',
      'تكرار',
      'السرعة',
      'مؤقت النوم',
    ]) {
      await tester.scrollUntilVisible(
        find.text(label),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(label), findsOneWidget, reason: label);
    }
    for (final key in [
      'recitations_player_previous',
      'recitations_player_back10',
      'recitations_player_play_pause',
      'recitations_player_forward10',
      'recitations_player_next',
      'recitations_player_favorite_toggle',
      'recitations_player_download',
      'recitations_player_repeat',
      'recitations_player_speed',
      'recitations_player_sleep',
    ]) {
      final size = tester.getSize(find.byKey(Key(key)));
      expect(size.width, greaterThanOrEqualTo(48), reason: key);
      expect(size.height, greaterThanOrEqualTo(48), reason: key);
    }
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('sleep sheet: grid options, current marked, tap arms timer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    c.current = const RecitationItem('ar.husary', 18);
    c.currentVerse = 1;
    c.setSleepTimer(30);
    await renderScreen(tester, const RecitationsPlayerScreen());
    await tester.scrollUntilVisible(
      find.text('30 دقيقة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('recitations_player_sleep')));
    await tester.pumpAndSettle();
    for (final m in [5, 10, 15, 30, 45, 60, 90, 0]) {
      expect(
        find.byKey(Key('recitations_sleep_option_$m')),
        findsOneWidget,
        reason: 'خيار $m',
      );
    }
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tester.tap(find.byKey(const Key('recitations_sleep_option_45')));
    await tester.pumpAndSettle();
    expect(c.sleepTimerMinutes, 45);
    expect(c.sleepMinutesLeft, 45);
    // الإيقاف من الورقة نفسها.
    await tester.scrollUntilVisible(
      find.text('45 دقيقة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('recitations_player_sleep')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('recitations_sleep_option_0')));
    await tester.pumpAndSettle();
    expect(c.sleepTimerMinutes, 0);
    expect(c.sleepMinutesLeft, 0);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('live stream: calm screen, no verse or surah leftovers', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    // سورة سابقة بآيتها واستكمالها المحفوظ، ثم انتقال لبث حي:
    // لا آية ولا سورة في شاشة البث ولا في المصغر.
    c.current = null;
    c.currentVerse = 11;
    c.resume = const RecitationResume(
      item: RecitationItem('ar.husary', 35),
      verse: 11,
      positionSeconds: 20,
      ayahMode: false,
    );
    c.radioCurrent = kTawashihRadios.first;
    await renderScreen(tester, const RecitationsPlayerScreen());
    expect(find.text('إذاعة القرآن الكريم من القاهرة'), findsOneWidget);
    expect(find.byKey(const Key('recitations_live_badge')), findsOneWidget);
    expect(find.text('بث مباشر'), findsWidgets);
    expect(
      find.byKey(const Key('recitations_live_play_pause')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('recitations_player_sleep')), findsOneWidget);
    expect(
      find.byKey(const Key('recitations_player_favorite_toggle')),
      findsOneWidget,
    );
    // المحذوف نهائيًا من شاشة البث.
    expect(
      find.byKey(const Key('recitations_player_verse_scroll')),
      findsNothing,
    );
    expect(find.byType(Slider), findsNothing);
    for (final key in [
      'recitations_player_previous',
      'recitations_player_back10',
      'recitations_player_forward10',
      'recitations_player_next',
      'recitations_player_download',
      'recitations_player_repeat',
      'recitations_player_speed',
    ]) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
    for (final label in [
      'السابق',
      'التالي',
      'ترجيع ١٠',
      'تقديم ١٠',
      'تكرار',
      'السرعة',
      'تنزيل',
    ]) {
      expect(find.text(label), findsNothing, reason: label);
    }
    // آية السورة السابقة (35:11) غير موجودة بأي صورة.
    expect(
      find.textContaining(quran.getVerse(35, 11, verseEndSymbol: false)),
      findsNothing,
    );
    expect(find.textContaining('الآية 11'), findsNothing);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);

    // المشغل المصغر باسم المحطة وحده بلا سورة/آية.
    await renderScreen(tester, const RecitationsScreen());
    expect(find.text('إذاعة القرآن الكريم من القاهرة'), findsWidgets);
    expect(find.byKey(const Key('recitations_continue_resume')), findsNothing);
    expect(find.textContaining('الآية'), findsNothing);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('streams tab: hero card, grid tiles, full names, favorite', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    await renderScreen(tester, const RecitationsScreen());
    await tester.tap(find.text('بثوث هادئة'));
    await tester.pumpAndSettle();
    // بطاقة الإذاعة الكبيرة أولًا واسمها كامل بلا قص.
    expect(find.byKey(const Key('recitations_stream_hero')), findsOneWidget);
    expect(find.text('إذاعة القرآن الكريم من القاهرة'), findsOneWidget);
    expect(find.text('بث مباشر الآن'), findsOneWidget);
    expect(
      find.byKey(const Key('recitations_stream_hero_play')),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byKey(const Key('recitations_stream_hero_play'))),
      const Size(54, 54),
    );
    // الشبكة: خمسة مربعات للبثوث الباقية بأسمائها الكاملة.
    expect(find.byType(GridView), findsOneWidget);
    for (final item in kTawashihRadios.skip(1)) {
      expect(
        find.byKey(Key('recitations_stream_tile_${item.id}')),
        findsOneWidget,
        reason: item.id,
      );
      expect(find.text(item.title), findsOneWidget, reason: item.title);
    }
    expect(find.text('مصادر موثقة'), findsOneWidget);
    // لا «يُبث الآن» لأي محطة غير شغالة.
    expect(find.text('يُبث الآن'), findsNothing);
    // قلب البطاقة والمربع يعملان ويظهران الحالة.
    await tester.tap(find.byKey(const Key('recitations_stream_hero_favorite')));
    await tester.pumpAndSettle();
    expect(c.catalogFavorites, contains('radio-cairo-quran'));
    await tester.tap(
      find.byKey(const Key('recitations_stream_favorite_radio-roqiah')),
    );
    await tester.pumpAndSettle();
    expect(c.catalogFavorites, contains('radio-roqiah'));
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);

    // الليلي: التبويب نفسه يرسم بلا استثناء وبنفس البنية.
    c.debugResetForTest();
    await c.ensureLoaded();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(
          body: RecitationsStreamsTab(onPlayCatalog: _noopCatalog),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recitations_stream_hero')), findsOneWidget);
    expect(find.text('إذاعة القرآن الكريم من القاهرة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });
}

void _noopCatalog(AudioCatalogItem item) {}
