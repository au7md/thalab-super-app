// تصميم القبلة بمحاكاة v2 المعتمدة: بوصلة هادئة 288، سهم أطول قليلًا رأسه
// يقف قبل علامة الكعبة بفراغ هادئ، لا اختصار معايرة في الأعلى
// (رجوع وعنوان فقط)، بطاقة موقع/تغيير مدينة/GPS/يدوي، بطاقتا زاوية
// ومسافة، وصفّا معايرة (بشارة دقة) وتفاصيل وإعدادات داخل الشاشة.
// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/qibla_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';
import 'support/lib_source.dart';

Widget _app() => MaterialApp(
  theme: ThalabTheme.lightTheme,
  locale: const Locale('ar', 'EG'),
  supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: const QiblaScreen(),
);

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(375, 812);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app());
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await t.pump();
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    seedPreferences();
    SharedPreferences.setMockInitialValues({
      'saved_lat': 30.0444,
      'saved_lng': 31.2357,
      'saved_loc_name': 'القاهرة، مصر',
    });
    // بلا قراءة بوصلة: القناة صامتة والشاشة تعرض الزاوية مرجعًا.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('hemanthraj/flutter_compass'),
          MockStreamHandler.inline(
            onListen: (args, sink) {},
            onCancel: (args) {},
          ),
        );
  });

  test('عقد v2: سهم 66 وكعبة 88 ولا اختصارات في الأعلى', () {
    final src = libSource('lib/features/rafiq/qibla_screen.dart');
    expect(src, contains('static const double _needleTipRadius = 66;'));
    expect(src, contains('static const double _kaabaRadius = 88;'));
    expect(src, contains('static const double _compassSize = 288;'));
    // الأعلى رجوع وعنوان فقط: لا actions ولا أيقونة معايرة فوق.
    final appBar = src.substring(
      src.indexOf('appBar: AppBar('),
      src.indexOf('body: Builder('),
    );
    expect(appBar, isNot(contains('actions:')));
    expect(appBar, isNot(contains('compass_calibration')));
    // اليقظة للقبلة فقط وبإعداد محفوظ.
    expect(src, contains("prefs.getBool('qibla_keep_awake')"));
    expect(src, contains('ScreenAwake.apply(false)'));
  });

  testWidgets('القبلة 375×812: موقع وبوصلة وبطاقتان وصفّان داخل الشاشة', (
    t,
  ) async {
    await _pump(t);
    expect(find.text('اتجاه القبلة'), findsWidgets);
    expect(find.text('اتجاه الكعبة من مكانك، بهدوء'), findsOneWidget);
    expect(find.text('القاهرة، مصر'), findsOneWidget);
    expect(find.textContaining('تغيير'), findsWidgets);
    expect(find.text('الكعبة'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('معايرة البوصلة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('زاوية القبلة'), findsOneWidget);
    expect(find.textContaining('من الشمال الحقيقي'), findsWidgets);
    expect(find.text('المسافة للكعبة'), findsOneWidget);
    expect(find.text('لو الاتجاه بيتحرك أو مش ثابت'), findsOneWidget);
    expect(find.text('تفاصيل الاتجاه وإعداداته'), findsOneWidget);
    expect(find.text('الاهتزاز، الشاشة، وحدة المسافة'), findsOneWidget);
  });

  testWidgets('ورقة المعايرة: خطوات وعملت المعايرة وبديل بلا بوصلة', (t) async {
    await _pump(t);
    await t.scrollUntilVisible(
      find.text('معايرة البوصلة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('معايرة البوصلة'));
    await t.pump(const Duration(milliseconds: 450));
    expect(find.text('عملت المعايرة'), findsOneWidget);
    expect(find.text('الهاتف مفيهوش بوصلة؟'), findsOneWidget);
    await t.ensureVisible(find.text('الهاتف مفيهوش بوصلة؟'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('الهاتف مفيهوش بوصلة؟'));
    await t.pump(const Duration(milliseconds: 450));
    expect(find.text('لا توجد بوصلة متاحة'), findsWidgets);
    // أغلق الورقتين.
    await t.tapAt(const Offset(20, 20));
    await t.pump(const Duration(milliseconds: 450));
    await t.ensureVisible(find.text('عملت المعايرة'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('عملت المعايرة'));
    await t.pump(const Duration(milliseconds: 450));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('qibla_last_calibration_ms'), isNotNull);
  });

  testWidgets('تفاصيل الاتجاه: اهتزاز وشاشة منورة ووحدة وآخر معايرة', (
    t,
  ) async {
    await _pump(t);
    await t.scrollUntilVisible(
      find.text('تفاصيل الاتجاه وإعداداته'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('تفاصيل الاتجاه وإعداداته'));
    await t.pumpAndSettle();
    expect(find.text('اهتزاز عند الوصول'), findsOneWidget);
    expect(find.text('الشاشة تفضل منورة'), findsOneWidget);
    expect(find.text('أثناء شاشة القبلة بس'), findsOneWidget);
    expect(find.text('وحدة المسافة'), findsOneWidget);
    expect(find.text('آخر معايرة'), findsOneWidget);
  });

  testWidgets('تغيير الموقع: بحث ومدن بزواياها وGPS وبديل يدوي', (t) async {
    await _pump(t);
    await t.tap(find.text('القاهرة، مصر'));
    await t.pumpAndSettle();
    expect(find.text('تغيير الموقع'), findsOneWidget);
    expect(find.text('استخدم الموقع الحالي'), findsOneWidget);
    expect(find.text('مش عايز أفعّل الموقع'), findsOneWidget);
    expect(find.text('ابحث عن مدينة'), findsOneWidget);
    expect(find.text('136°'), findsWidgets);
    await t.tap(find.text('مش عايز أفعّل الموقع'));
    await t.pumpAndSettle();
    expect(find.text('اختار مدينة يدويًا'), findsOneWidget);
  });
}
