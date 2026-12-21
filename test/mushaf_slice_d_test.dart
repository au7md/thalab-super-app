// Slice D: الختمة وحدة مستقلة — لا زر إتمام في شريط الآيات داخل
// القارئ، وضغط رقم الصفحة يفتح كارت انتقال
// برقم صفحة مُتحقق منه (١–٦٠٤).
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester tester, [int times = 5]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);

  test('مفاتيح Slice D عربيًا وإنجليزيًا', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(ar.mushafCompleteWard, 'إتمام الورد ✓');
    expect(en.mushafCompleteWard, 'Complete wird ✓');
    expect(ar.mushafGoToPageTitle, 'الانتقال لصفحة');
    expect(en.mushafGoToPageTitle, 'Go to page');
    expect(ar.mushafGoToPageError, contains('٦٠٤'));
    expect(en.mushafGoToPageError, contains('604'));
  });

  testWidgets('القارئ بلا زر إتمام ورد، ورقم الصفحة يفتح كارت انتقال '
      'مُتحققًا منه', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mushaf_offline_downloaded': true,
      'mushaf_asked_offline_download': true,
      'mushaf_legacy_png_cleared': true,
      'quran_last_page': 20,
      'khatma_plan_v1': jsonEncode([
        {
          'id': 'khatma-1',
          'number': 1,
          'mode': 'pages',
          'goalDays': 29,
          'pagesPerDay': 21,
          'startPage': 1,
          'completedPages': [for (var page = 1; page <= 19; page++) page],
          'createdAtMs': 1,
          'completedWards': 0,
          'lastCompletedDate': '',
        },
      ]),
    });

    await renderScreen(
      tester,
      QuranPageReaderScreen(
        initialPage: 20,
        isKhatmahMode: true,
        khatmaPlanId: 'khatma-1',
        onDownloadAllRequested: () {},
      ),
    );
    // الختمة وحدة مستقلة: شريط الآيات في القارئ ما فيهوش أي زر
    // إتمام — الزر مكانه شاشة الختمة.
    expect(find.text('ص ٢٠'), findsOneWidget);
    expect(find.text('إتمام الصفحة ✓'), findsNothing);
    expect(find.text('إتمام الورد ✓'), findsNothing);

    // ورقم الصفحة يفتح كارت الانتقال.
    await tester.tap(find.text('ص ٢٠'));
    await _pump(tester);
    expect(find.text('الانتقال لصفحة'), findsOneWidget);
    expect(find.text('اكتب رقم الصفحة من ١ إلى ٦٠٤'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    // رقم خارج النطاق: تنبيه وبقاء في الكارت بلا انتقال.
    await tester.enterText(find.byType(TextField), '605');
    await tester.tap(find.text('انتقال'));
    await _pump(tester);
    expect(find.text('اكتب رقمًا من ١ إلى ٦٠٤'), findsOneWidget);
    expect(find.text('الانتقال لصفحة'), findsOneWidget);

    // صفر أيضًا خارج النطاق.
    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('انتقال'));
    await _pump(tester);
    expect(find.text('اكتب رقمًا من ١ إلى ٦٠٤'), findsOneWidget);

    // رقم صحيح بأرقام عربية: انتقال فعلي لصفحة ٢٢، وبلا أي زر
    // إتمام في شريط الآيات (مكانه شاشة الختمة).
    await tester.enterText(find.byType(TextField), '٢٢');
    await tester.tap(find.text('انتقال'));
    await _pump(tester, 8);
    expect(find.text('الانتقال لصفحة'), findsNothing);
    expect(find.text('ص ٢٢'), findsOneWidget);
    expect(find.text('إتمام الصفحة ✓'), findsNothing);
    expect(find.text('إتمام الورد ✓'), findsNothing);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });
}
