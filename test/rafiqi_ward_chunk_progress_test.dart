import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/khatma_ward_progress.dart';
import 'package:thalab_app/features/rafiq/rafiqi_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// R-14: منجز الورد في «رفيقي» كان `completed.length % wirdTotal`،
/// وهو لا يساوي المنجز داخل قطعة الورد الحالية إلا لو كان
/// الإنجاز متسلسلًا من الصفحة ١. ختمة تبدأ من صفحة لاحقة
/// (ما قبلها محسوب سلفًا) أو إنجاز بغير ترتيب يجعل الرقم
/// المعروض كاذبًا. الصح: عدّ المنجز داخل القطعة الحالية نفسها
/// كما يحسبه المصحف (`currentWardChunkPages`).
Widget _app() {
  return const MaterialApp(
    locale: Locale('ar'),
    localizationsDelegates: [
      AppLocalizations.delegate,
      // ignore: deprecated_member_use
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      // ignore: deprecated_member_use
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: [Locale('ar'), Locale('en')],
    home: RafiqiScreen(),
  );
}

Future<void> _pumpWithPlan(
  WidgetTester tester, {
  required int startPage,
  required List<int> completedPages,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'user_name': 'أحمد',
    'saved_loc_name': 'القاهرة',
    'khatma_plan_v1': jsonEncode([
      {
        'id': 'khatma-1',
        'number': 1,
        'mode': 'pages',
        'goalDays': 31,
        'pagesPerDay': 20,
        'startPage': startPage,
        'completedPages': completedPages,
        'createdAtMs': DateTime.now().millisecondsSinceEpoch,
        'completedWards': 0,
        'lastCompletedDate': '',
      },
    ]),
  });
  await tester.pumpWidget(_app());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.scrollUntilVisible(
    find.textContaining('صفحة • سورة'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ختمة من صفحة ١٠٢: المنجز داخل القطعة لا modulo الكل', (
    tester,
  ) async {
    // ما قبل البداية محسوب سلفًا (١–١٠١) وخمس صفحات من قطعة
    // الورد الحالية (١٠٢–١٢١): الصح ٥ من ٢٠، وmodulo يعطي ٦.
    await _pumpWithPlan(
      tester,
      startPage: 102,
      completedPages: [for (var page = 1; page <= 106; page++) page],
    );
    expect(find.textContaining('٥ من ٢٠ صفحة'), findsOneWidget);
    expect(find.textContaining('٦ من ٢٠ صفحة'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('إنجاز بغير ترتيب: قطعة لاحقة لا تُصفّر منجز الحالية', (
    tester,
  ) async {
    // خمس من القطعة الحالية (١–٢٠) وخمس عشرة من التالية:
    // الصح ٥ من ٢٠، وmodulo يعطي صفرًا لأن الكل ٢٠.
    await _pumpWithPlan(
      tester,
      startPage: 1,
      completedPages: [
        for (var page = 1; page <= 5; page++) page,
        for (var page = 21; page <= 35; page++) page,
      ],
    );
    expect(find.textContaining('٥ من ٢٠ صفحة'), findsOneWidget);
    expect(find.textContaining('٠ من ٢٠ صفحة'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('لا modulo لمنجز الورد في رفيقي، ولقطة الويدجت بلا ورد أصلًا', () {
    final rafiqi = File(
      'lib/features/rafiq/rafiqi_screen.dart',
    ).readAsStringSync();
    expect(
      rafiqi.contains('completed.length % wirdTotal'),
      isFalse,
      reason: 'رفيقي ما زال يحسب منجز الورد بـ modulo',
    );
    expect(
      rafiqi.contains('khatmaCurrentWardProgress'),
      isTrue,
      reason: 'رفيقي لا يستعمل حساب القطعة الحالية المشترك',
    );
    // GEN-09: حمولة الورد في اللقطة كانت ميتة بلا مستهلك
    // أصلي فحُذفت؛ اللقطة لا تقرأ خطة الختمة ولا تحسب وردًا.
    final snapshot = File(
      'lib/home_widgets/widget_snapshot_service.dart',
    ).readAsStringSync();
    expect(snapshot.contains('completed.length % wirdTotal'), isFalse);
    expect(snapshot.contains('khatma_plan_v1'), isFalse);
  });

  group('khatmaCurrentWardProgress', () {
    test('تسلسل عادي من الصفحة ١ بلا انحدار', () {
      final progress = khatmaCurrentWardProgress(
        startPage: 1,
        pagesPerDay: 20,
        completedPages: {for (var page = 1; page <= 223; page++) page},
      );
      expect(progress, (done: 3, total: 20));
    });

    test('آخر قطعة قصيرة: مجموعها الفعلي لا صفحات اليوم', () {
      // ٦٠٤ = ٣٠×٢٠ + ٤: آخر قطعة ٦٠١–٦٠٤.
      final progress = khatmaCurrentWardProgress(
        startPage: 1,
        pagesPerDay: 20,
        completedPages: {for (var page = 1; page <= 602; page++) page},
      );
      expect(progress, (done: 2, total: 4));
    });

    test('التفاف بعد ٦٠٤ بحسب صفحة البداية', () {
      // بداية ٦٠٠ وورد ٢٠: القطعة ٦٠٠–٦٠٤ ثم ١–١٥،
      // والمنجز قبل البداية (١٦–٥٩٩) لا يُحسب فيها.
      final progress = khatmaCurrentWardProgress(
        startPage: 600,
        pagesPerDay: 20,
        completedPages: {
          for (var page = 16; page <= 599; page++) page,
          600,
          601,
          1,
        },
      );
      expect(progress, (done: 3, total: 20));
    });

    test('ختمة منتهية: آخر قطعة كاملة بلا modulo وهمي', () {
      final progress = khatmaCurrentWardProgress(
        startPage: 1,
        pagesPerDay: 20,
        completedPages: {for (var page = 1; page <= 604; page++) page},
      );
      expect(progress, (done: 4, total: 4));
    });

    test('صفحات يوم غير صالحة: صفر صريح', () {
      final progress = khatmaCurrentWardProgress(
        startPage: 1,
        pagesPerDay: 0,
        completedPages: const {},
      );
      expect(progress, (done: 0, total: 0));
    });
  });
}
