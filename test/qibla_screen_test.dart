// شاشة القبلة مع mock لقناة البوصلة: بلا قراءة تعرض الزاوية والاتجاه
// بالاسم وبطاقة إرشاد بدون بوصلة، ومع قراءة محاذية تعرض حالة المحاذاة
// ودقة الحساس — بالعربية والإنجليزية.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/qibla_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

MockStreamHandlerEventSink? _compassSink;

Widget _app(Locale locale) => MaterialApp(
  theme: ThalabTheme.lightTheme.copyWith(
    textTheme: ThalabTheme.lightTheme.textTheme.apply(fontFamily: 'ReadexPro'),
  ),
  locale: locale,
  supportedLocales: LocaleController.supported,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: const QiblaScreen(),
);

Future<void> _pump(WidgetTester t, Locale locale) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(locale));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  // Let the one-off system-fonts platform message land and flush its
  // transient callback before the test body ends.
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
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
    // R-12: انحراف مغناطيسي وهمي +10° (أكبر من انحراف القاهرة
    // الحقيقي ~+4.5° عمدًا حتى يفرّق الاختبار بين المصحَّح وغيره:
    // قراءة مغناطيسية 126° + انحراف 10° = 136° حقيقي على القبلة،
    // وبلا تصحيح تبعد 10° فلا محاذاة).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.au7md.thalab_app/geomagnetic'),
          (call) async => call.method == 'declination' ? 10.0 : null,
        );
    // flutter_compass caches its stream statically, so one mock handler
    // serves every test; tests push events through the captured sink.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('hemanthraj/flutter_compass'),
          MockStreamHandler.inline(
            onListen: (args, sink) {
              _compassSink = sink;
            },
            onCancel: (args) {
              _compassSink = null;
            },
          ),
        );
  });

  // First: flutter_compass caches its broadcast stream statically and
  // does not re-listen on the channel after a cancel, so the event test
  // must run before the no-compass ones (which get no replayed event).
  testWidgets('قراءة بوصلة محاذية من القاهرة: حالة محاذاة ودقة معروضة', (
    t,
  ) async {
    await _pump(t, LocaleController.arabic);
    // Cairo qibla bearing is ~136° true; the compass reads magnetic
    // north, so with the mocked +10° declination the aligned magnetic
    // reading is 126°. Accuracy 10° is a healthy reading.
    expect(_compassSink, isNotNull);
    _compassSink!.success([126.0, 126.0, 10.0]);
    // Mock channel events travel through the real messenger; give them
    // real time to land, then pump the rebuild.
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('باتجاه الكعبة المشرفة تماماً'), findsOneWidget);
    expect(find.textContaining('دقة البوصلة'), findsOneWidget);
    expect(find.text('لا توجد بوصلة متاحة'), findsNothing);
    expect(find.text('الكعبة'), findsOneWidget);

    // الابتعاد عن الاتجاه: تختفي حالة الوصول وتظهر رسالة
    // باقي الدرجات واتجاه اللف (مغناطيسي 86 + انحراف 10 =
    // 96 حقيقي، والقبلة ~136 فيبقى ~40 يمينًا). قراءات
    // متكررة حتى يستقر التنعيم على القيمة الجديدة.
    for (var i = 0; i < 10; i++) {
      _compassSink!.success([86.0, 86.0, 10.0]);
    }
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('باتجاه الكعبة المشرفة تماماً'), findsNothing);
    expect(find.textContaining('لف يمين شوية — باقي'), findsOneWidget);
  });

  testWidgets('بالعربية بلا بوصلة: زاوية واتجاه جنوب شرقي وبطاقة إرشاد', (
    t,
  ) async {
    await _pump(t, LocaleController.arabic);
    expect(find.text('اتجاه القبلة'), findsWidgets);
    expect(find.textContaining('الجنوب الشرقي'), findsWidgets);
    expect(find.text('لا توجد بوصلة متاحة'), findsOneWidget);
    expect(find.text('المسافة للكعبة'), findsOneWidget);
  });

  testWidgets('بالإنجليزية بلا بوصلة: نفس المحتوى مترجمًا', (t) async {
    await _pump(t, const Locale('en'));
    expect(find.text('Qibla direction'), findsWidgets);
    expect(find.textContaining('south-east'), findsWidgets);
    expect(find.text('No compass available'), findsOneWidget);
    expect(find.text('Distance to Kaaba'), findsOneWidget);
  });
}
