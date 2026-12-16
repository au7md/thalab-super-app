import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/screen_awake.dart';
import 'package:thalab_app/features/rafiq/rafiqi_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ScreenAwake يرسل set على قناته الخاصة', () async {
    final calls = <MethodCall>[];
    const channel = MethodChannel(ScreenAwake.channelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await ScreenAwake.apply(true);
    await ScreenAwake.apply(false);

    expect(calls.map((c) => c.method), ['set', 'set']);
    expect(calls.map((c) => c.arguments), [true, false]);
  });

  test('عقد القبلة: يقظة عند الفتح وإطفاء عند المغادرة والخلفية', () {
    final qibla =
        File('lib/features/rafiq/qibla_screen.dart').readAsStringSync();
    final mainActivity = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();

    expect(qibla, contains('WidgetsBindingObserver'));
    expect(qibla, contains('ScreenAwake.apply(true)'));
    expect(qibla, contains('didChangeAppLifecycleState'));
    expect(qibla, contains('AppLifecycleState.paused'));
    // dispose يطفئ العلم قبل super.dispose().
    final disposeBody = qibla.substring(qibla.indexOf('void dispose()'));
    expect(
      disposeBody.indexOf('ScreenAwake.apply(false)'),
      lessThan(disposeBody.indexOf('super.dispose()')),
    );
    expect(mainActivity, contains('com.au7md.thalab_app/screen_awake'));
    expect(mainActivity, contains('FLAG_KEEP_SCREEN_ON'));
    expect(mainActivity, contains('clearFlags'));
  });

  test('بطاقة رفيقي تفتح شاشة اليوم لا مركز الإشعارات', () {
    final home = File('lib/main_rafiq_tab.dart').readAsStringSync();
    final card = home.substring(home.indexOf('index: 5,'));
    expect(card, contains('_open(const RafiqiScreen())'));
  });

  testWidgets('شاشة رفيقي تعرض يومك ببيانات حقيقية محفوظة', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'user_name': 'أحمد',
      'quran_last_page': 120,
      'tasbih_current': 10,
      'tasbih_custom_target': 33,
    });

    await tester.pumpWidget(
      const MaterialApp(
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
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('يومك في مكان واحد'), findsOneWidget);
    expect(find.text('وردك • أذكارك • تنبيهاتك'), findsOneWidget);
    expect(find.text('تقدّم يومك'), findsOneWidget);
    expect(find.text('ورد المصحف'), findsOneWidget);
    expect(find.textContaining('120'), findsWidgets);
    expect(find.text('أذكار الوقت'), findsOneWidget);
    expect(find.text('سبحة اليوم'), findsOneWidget);

    // مرّر حتى بطاقة التنبيهات: موجودة داخل الشاشة لا بديلًا عنها.
    await tester.scrollUntilVisible(
      find.text('تنبيهاتك'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('تنبيهاتك'), findsOneWidget);
    expect(find.text('اتجاه القبلة'), findsOneWidget);
  });
}
