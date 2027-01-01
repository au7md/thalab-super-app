// Slice D: إتمام الختمة داخل صفحة القراءة نفسها — زر
// «أكملت الصفحة» بعلامة صح ينقل للتالية و«إتمام الورد» عند
// آخر صفحة متبقية فقط، والقراءة العادية بلا زر إتمام
// إطلاقًا. حبة «صفحة/حزب» في الشريط السفلي تفتح كارت
// انتقال برقم صفحة مُتحقق منه (١–٦٠٤).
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
    expect(ar.mushafCompletePage, 'إتمام الصفحة ✓');
    expect(ar.mushafCompletePageNumber(20), 'إتمام الصفحة 20');
    expect(ar.mushafICompletedPage, 'أكملت الصفحة');
    expect(en.mushafICompletedPage, 'I completed the page');
    expect(ar.mushafHizbTitle(2), 'الحزب 2');
    expect(en.mushafHizbTitle(2), 'Hizb 2');
    expect(ar.mushafGoToPageTitle, 'الانتقال لصفحة');
    expect(en.mushafGoToPageTitle, 'Go to page');
    expect(ar.mushafGoToPageError, contains('٦٠٤'));
    expect(en.mushafGoToPageError, contains('604'));
  });

  testWidgets('القارئ بزر إتمام صفحة في الختمة، وحبة الصفحة تفتح '
      'كارت انتقال مُتحققًا منه', (tester) async {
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
        onDownloadAllRequested: ({onProgress}) async =>
            const MushafDownloadResult(
              fromPage: 1,
              toPage: 604,
              downloaded: 604,
              missing: 0,
            ),
      ),
    );
    // وضع الختمة داخل صفحة القراءة: حبة «صفحة ٢٠ / ٦٠٤ •
    // الحزب ٢» في الشريط السفلي، وتقدم الورد صغيرًا بجانب زر
    // «أكملت الصفحة» بعلامة صح لأنها ليست آخر متبقية في الورد
    // (٢٠ و٢١ متبقيتان)، فلا «إتمام الورد» بعد. والاختصارات
    // الدائرية موجودة في وضع الختمة أيضًا.
    expect(find.text('٢٠'), findsOneWidget);
    expect(find.bySemanticsLabel('أكملت الصفحة'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('إتمام الورد ✓'), findsNothing);
    expect(find.text('تلاوة'), findsNothing);
    await tester.tap(find.byKey(const Key('mushaf_more_lines')));
    await _pump(tester);
    expect(find.text('تلاوة'), findsNothing);
    expect(find.text('إعدادات المصحف'), findsOneWidget);
    expect(find.text('مظهر الصفحة'), findsOneWidget);
    expect(find.text('بحث'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // وحبة الصفحة تفتح كارت الانتقال.
    await tester.tap(find.text('٢٠'));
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

    // رقم صحيح بأرقام عربية: انتقال فعلي لصفحة ٢٢، وهي بعد
    // نهاية ورد اليوم (١–٢١) وقد مرّ بصفحتيه المتبقيتين
    // ٢٠ و٢١، فالزر «إتمام الورد» لا عودة لبداية الورد.
    await tester.enterText(find.byType(TextField), '٢٢');
    await tester.tap(find.text('انتقال'));
    await _pump(tester, 8);
    expect(find.text('الانتقال لصفحة'), findsNothing);
    expect(find.text('٢٢'), findsOneWidget);
    expect(find.bySemanticsLabel('إتمام الورد ✓'), findsOneWidget);
    expect(find.bySemanticsLabel('أكملت الصفحة'), findsNothing);

    // صح واحدة تحسب ٢٠ و٢١ معًا وتبقى مكانها في ٢٢.
    await tester.tap(find.bySemanticsLabel('إتمام الورد ✓'));
    await _pump(tester, 8);
    expect(find.text('٢٢'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final plan =
        (jsonDecode(prefs.getString('khatma_plan_v1')!) as List).single as Map;
    expect(plan['completedPages'], [
      for (var page = 1; page <= 21; page++) page,
    ]);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('القراءة العادية بلا زر إتمام إطلاقًا حتى مع وجود خطة ختمة', (
    tester,
  ) async {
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
        onDownloadAllRequested: ({onProgress}) async =>
            const MushafDownloadResult(
              fromPage: 1,
              toPage: 604,
              downloaded: 604,
              missing: 0,
            ),
      ),
    );
    // نفس الصفحة والخطة، لكن بلا وضع ختمة: لا «أكملت الصفحة»
    // ولا «إتمام الورد» ولا تقدم ورد، والشريط السفلي الهادئ
    // بحبة الصفحة/الحزب والاختصارات الدائرية كما هو.
    expect(find.bySemanticsLabel('أكملت الصفحة'), findsNothing);
    expect(find.bySemanticsLabel('إتمام الورد ✓'), findsNothing);
    expect(find.text('٢٠'), findsOneWidget);
    expect(find.text('تلاوة'), findsNothing);
    await tester.tap(find.byKey(const Key('mushaf_more_lines')));
    await _pump(tester);
    expect(find.text('تلاوة'), findsNothing);
    expect(find.text('تفسير الصفحة'), findsOneWidget);
    // دائرة حفظ الصفحة حُذفت من المزيد بأمر أحمد.
    expect(find.text('حفظ الصفحة كعلامة'), findsNothing);
    expect(find.text('إعدادات المصحف'), findsOneWidget);
    expect(find.text('بحث'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });
}
