// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Icons, Key, TextField;
import 'package:flutter_test/flutter_test.dart';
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
    expect(kMajlisSessions, hasLength(9));
    expect(kMajlisCatalog, hasLength(894));
    expect(kTawashihRadios, hasLength(5));
  });

  test(
    'majlis records use the supplied catalog patterns and exact coverage',
    () {
      expect(kMajlisSessions.first.surahs, hasLength(114));
      expect(kMajlisSessions[1].year, 1387);
      expect(kMajlisSessions[1].surahs, hasLength(114));
      expect(kMajlisSessions[7].surahs, hasLength(31));
      expect(kMajlisSessions[8].surahs, hasLength(65));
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
    expect(searchAudioCatalog('المنشاوي'), hasLength(228));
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

  testWidgets('four tabs, collapsible unified search and clear behavior', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    RecitationsController.instance.debugResetForTest();
    await RecitationsController.instance.ensureLoaded();
    await renderScreen(tester, const RecitationsScreen());

    for (final label in ['المرتل', 'المجالس', 'تواشيح', 'مكتبتي']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byKey(const Key('recitations_search_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recitations_unified_search')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('recitations_unified_search')),
      'المنشاوي',
    );
    await tester.pumpAndSettle();
    expect(find.text('المجالس'), findsWidgets);
    expect(find.textContaining('محمد صديق المنشاوي'), findsWidgets);
    await tester.tap(find.byTooltip('مسح البحث'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recitations_unified_search')), findsNothing);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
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

  testWidgets('player mode toggle switches from artwork to surah text', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = RecitationsController.instance;
    c.debugResetForTest();
    await c.ensureLoaded();
    c.current = const RecitationItem('ar.husary', 18);
    c.currentVerse = 1;
    await renderScreen(tester, const RecitationsPlayerScreen());
    expect(find.byType(CatalogArtwork), findsOneWidget);
    await tester.tap(find.byKey(const Key('recitations_player_mode_toggle')));
    await tester.pumpAndSettle();
    expect(find.byType(CatalogArtwork), findsNothing);
    expect(
      find.textContaining(quran.getVerse(18, 1, verseEndSymbol: false)),
      findsOneWidget,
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
