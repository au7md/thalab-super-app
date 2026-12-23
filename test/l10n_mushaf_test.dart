// توطين المصحف (U4): العربية كما كانت حرفيًا، والإنجليزية بلا
// عربية صلبة — اسم السورة ونص الآية يبقيان عربيًا من بيانات
// المصحف، وإطار الواجهة حولهما فقط هو المترجم.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/search/unified_search_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(Widget home, Locale locale) => MaterialApp(
  theme: ThalabTheme.lightTheme,
  locale: locale,
  supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: home,
);

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  group('نصوص المصحف العربية كما كانت', () {
    test('القارئ والإعدادات والتنزيل', () {
      expect(ar.mushafOfflineTitle, 'تنزيل المصحف المصور أوفلاين');
      expect(ar.mushafOfflineLater, 'لاحقاً (قراءة بالإنترنت)');
      expect(ar.mushafSettingsTitle, 'إعدادات المصحف');
      expect(ar.mushafPageVersesStrip, 'آيات الصفحة');
      expect(ar.mushafPageOf(5), 'صفحة \u20665 / 604\u2069');
    });

    test('الشاشة والبحث', () {
      expect(ar.mushafSearchResultsCount(3), '3 نتيجة');
      expect(
        ar.mushafSearchResultsCapped(61, 60),
        '61 نتيجة • تم عرض أول 60 آية، ضيّق البحث لنتائج أدق',
      );
      expect(ar.mushafSurahMeta(ar.mushafMakki, 7), 'مكية • 7 آية');
      expect(ar.mushafVerseRef('الفاتحة', 5), 'سورة الفاتحة • آية 5');
    });
  });

  group('الإنجليزية بلا عربية صلبة', () {
    test('إطار الواجهة مترجم واسم السورة يبقى عربيًا', () {
      final samples = <String>[
        en.mushafOfflineTitle,
        en.mushafOfflineBody,
        en.mushafPageImageError,
        en.mushafSearchScannedNote,
        en.mushafSearchNoResults('x'),
        en.mushafDownloadPartial(3),
      ];
      for (final s in samples) {
        expect(arabic.hasMatch(s), isFalse, reason: s);
      }
      // اسم السورة بيانات مصحف: يمر كما هو داخل الإطار الإنجليزي.
      expect(en.mushafSurahTitle('الفاتحة'), 'Surah الفاتحة');
      expect(en.mushafVerseRef('الفاتحة', 5), 'Surah الفاتحة • Verse 5');
      expect(en.mushafSearchResultsCount(1), '1 result');
      expect(en.mushafSearchResultsCount(3), '3 results');
    });
  });

  group('شاشة المصحف باللغتين', () {
    testWidgets('إنجليزية: قرآن وختمة بلا آياتي', (t) async {
      await t.pumpWidget(_app(const QuranScreen(), const Locale('en')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Quran'), findsWidgets);
      expect(find.text('My verses'), findsNothing);
      expect(find.byTooltip('Khatma'), findsOneWidget);
      expect(find.byTooltip('Search everything'), findsOneWidget);
      expect(find.byIcon(Icons.manage_search_rounded), findsOneWidget);
      await unmountScreen(t);
    });

    testWidgets('عربية: قرآن وختمة بلا آياتي', (t) async {
      await t.pumpWidget(_app(const QuranScreen(), const Locale('ar', 'EG')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('القرآن'), findsWidgets);
      expect(find.text('آياتي'), findsNothing);
      expect(find.byTooltip('الختمة'), findsOneWidget);
      expect(find.byTooltip('البحث الشامل'), findsOneWidget);
      await t.tap(find.byTooltip('البحث الشامل'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(UnifiedSearchScreen), findsOneWidget);
      await unmountScreen(t);
    });

    testWidgets('بحث شامل بلا فيض: ضيق وداكن وأكبر خط باللغتين', (t) async {
      t.view.physicalSize = const Size(320, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final locale in const [Locale('ar', 'EG'), Locale('en')]) {
        await t.pumpWidget(
          MaterialApp(
            theme: ThalabTheme.darkTheme,
            locale: locale,
            supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child ?? const SizedBox.shrink(),
            ),
            home: const QuranScreen(),
          ),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        expect(find.byIcon(Icons.manage_search_rounded), findsOneWidget);
        expect(t.takeException(), isNull);
        await unmountScreen(t);
      }
    });
  });
}
