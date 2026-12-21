import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/rafiq/rafiqi_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

Widget _app(Locale locale) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      // ignore: deprecated_member_use
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      // ignore: deprecated_member_use
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('ar'), Locale('en')],
    home: const RafiqiScreen(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('رفيقي بالمحاكاة: فترة ومسار وذكر وبطاقات حية على 360x800', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month}-${now.day}';
    SharedPreferences.setMockInitialValues({
      'user_name': 'أحمد',
      'saved_loc_name': 'القاهرة',
      'quran_last_page': 224,
      'khatma_plan_v1': jsonEncode([
        {
          'id': 'khatma-1',
          'number': 1,
          'mode': 'days',
          'goalDays': 30,
          'pagesPerDay': 20,
          'startPage': 1,
          'completedPages': [for (var page = 1; page <= 223; page++) page],
          'createdAtMs': now.millisecondsSinceEpoch,
          'completedWards': 11,
          'lastCompletedDate': '',
        },
      ]),
      'adhkar_v2_sabah_$dateKey': 21,
      'adhkar_v2_masaa_$dateKey': 14,
      'adhkar_v2_nawm_$dateKey': 0,
      'tasbih_current': 12,
      'tasbih_custom_target': 33,
      'tasbih_phrase_idx': 0,
    });

    await tester.pumpWidget(_app(const Locale('ar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('رفيقي'), findsOneWidget);
    expect(find.text('رفيق يومك، خطوة بخطوة'), findsOneWidget);
    for (final label in ['الفجر', 'الصباح', 'العصر', 'المغرب', 'الليل']) {
      expect(find.text(label), findsWidgets);
    }

    await tester.tap(find.text('العصر').first);
    await tester.pump();
    expect(find.text('أهلًا يا أحمد'), findsOneWidget);
    expect(find.text('أذكار المساء بعد العصر'), findsOneWidget);
    expect(find.text('ابدأ أذكار المساء'), findsOneWidget);
    expect(find.text('بعدين'), findsOneWidget);
    expect(find.text('باقي على الأذان'), findsOneWidget);
    expect(find.text('مسار يومك'), findsOneWidget);
    expect(find.textContaining('أنجزت'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('ذكر وقتك'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('أستغفر الله وأتوب إليه'), findsOneWidget);
    await tester.ensureVisible(find.text('٠'));
    await tester.pump();
    await tester.tap(find.text('٠'));
    await tester.pump();
    expect(find.text('١'), findsOneWidget);
    expect(find.textContaining('باقي ٩٩'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('وردك وختمتك'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('٣ من ٢٠ صفحة'), findsOneWidget);
    expect(find.textContaining('الجزء الثاني عشر'), findsOneWidget);
    expect(find.textContaining('٣٧٪'), findsOneWidget);
    expect(find.textContaining('١٢ من ٣٣'), findsOneWidget);
    expect(find.textContaining('١٤ من ١٦'), findsOneWidget);

    await tester.ensureVisible(find.text('سبّح مرة'));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('سبّح مرة'));
    await tester.pump();
    expect(find.textContaining('١٣ من ٣٣'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('رفيقي بالإنجليزية وخط أكبر بلا فيض', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'user_name': 'Ahmed'});

    await tester.pumpWidget(_app(const Locale('en')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Your daily companion, step by step'), findsOneWidget);
    expect(find.text('Your next step now'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Your day path'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Your day path'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
