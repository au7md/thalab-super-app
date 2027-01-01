// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart'
    show Icons, Key, Locale, MaterialApp, Scaffold, Size, ThemeData;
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
    expect(kTawashihRadios, hasLength(5));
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

  testWidgets('two tabs only, sheikh index holds every recitation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    RecitationsController.instance.debugResetForTest();
    await RecitationsController.instance.ensureLoaded();
    await renderScreen(tester, const RecitationsScreen());

    for (final label in ['قسم تلاوات', 'القرآن', 'المزيد']) {
      expect(find.text(label), findsOneWidget);
    }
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
    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    expect(find.textContaining('المفضلة'), findsWidgets);
    expect(find.textContaining('التنزيلات'), findsWidgets);
    // البثوث الهادئة لم تضِع مع حذف تبويب النوادر.
    await tester.scrollUntilVisible(find.textContaining('بثوث هادئة'), 300);
    expect(find.textContaining('بثوث هادئة'), findsWidgets);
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

  testWidgets('english dark: two tabs and player render without overflow', (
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
}
