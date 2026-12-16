// توطين المصحف (U4): العربية كما كانت حرفيًا، والإنجليزية بلا
// عربية صلبة — اسم السورة ونص الآية يبقيان عربيًا من بيانات
// المصحف، وإطار الواجهة حولهما فقط هو المترجم.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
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
      expect(ar.mushafDisplaySettings, 'إعدادات عرض المصحف');
      expect(
        ar.mushafModeImageDesc,
        'المصور: صفحات المصحف كما هي في المصحف المطبوع.',
      );
      expect(ar.mushafUthmaniFontSize(23), 'حجم الخط العثماني: 23');
      expect(ar.mushafJuzPage(1, 5), 'الجزء 1  •  صفحة \u20665 / 604\u2069');
      expect(ar.mushafPageOf(5), 'صفحة \u20665 / 604\u2069');
      expect(ar.mushafPageVersesTitle(5), 'آيات صفحة 5 — اختر آية');
      expect(ar.mushafSurahVerseCount(7), 'آياتها 7');
      expect(ar.mushafVerseChip('٥'), 'آية ٥');
    });

    test('الشاشة والبحث', () {
      expect(ar.mushafTitle, 'المصحف');
      expect(ar.mushafContinueMeta(5, 1), 'ص 5 • الجزء 1');
      expect(ar.mushafBookmarkChip(5, 'الفاتحة'), 'ص 5 (الفاتحة)');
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
        en.mushafDisplaySettings,
        en.mushafModeImageDesc,
        en.mushafModeUthmaniDesc,
        en.mushafJuzPage(1, 5),
        en.mushafPageImageError,
        en.mushafSearchIdleTitle,
        en.mushafSearchNoResults('x'),
        en.mushafDownloadPartial(3),
        en.mushafContinueMeta(5, 1),
        en.mushafFavEmptyHint,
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
      await unmountScreen(t);
    });

    testWidgets('عربية: قرآن وختمة بلا آياتي', (t) async {
      await t.pumpWidget(_app(const QuranScreen(), const Locale('ar', 'EG')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('القرآن'), findsWidgets);
      expect(find.text('آياتي'), findsNothing);
      expect(find.byTooltip('الختمة'), findsOneWidget);
      await unmountScreen(t);
    });
  });
}
