// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/notifications_hub_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// ADH-06: حالة إذن الشاشة الكاملة (fullScreenIntent) كانت
/// تُحسب في التشخيص الأصلي (`canUseFullScreenIntent`) ولا
/// تصل لأي صف حالة أو زر إعدادات، فمن مُنع عنه الإذن على
/// أندرويد 14+ لا يعرف لماذا لا تفتح شاشة الأذان فوق القفل
/// ولا يجد طريقًا لمنحه. الصف والزر يظهران عند المنع فقط.
void main() {
  const adhanChannel = MethodChannel('com.au7md.thalab_app/adhan');
  const pluginChannel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );

  var canUseFullScreen = false;
  final nativeCalls = <String>[];

  setUp(() {
    canUseFullScreen = false;
    nativeCalls.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AdhanSounds.testDirOverride = Directory.systemTemp.createTempSync(
      'thalab_adh06_test',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(adhanChannel, (call) async {
      nativeCalls.add(call.method);
      if (call.method == 'diagnostics') {
        return <String, dynamic>{
          'notificationsEnabled': true,
          'canExact': true,
          'batteryIgnored': true,
          'canUseFullScreenIntent': canUseFullScreen,
          'dnd': false,
          'ringer': 'normal',
          'scheduledCount': 150,
          'nextAlarmMs': DateTime.now()
              .add(const Duration(hours: 3))
              .millisecondsSinceEpoch,
          'device': 'test',
          'sdk': 35,
        };
      }
      return true;
    });
    messenger.setMockMethodCallHandler(pluginChannel, (call) async {
      switch (call.method) {
        case 'pendingNotificationRequests':
          return <dynamic>[];
        case 'areNotificationsEnabled':
        case 'canScheduleExactNotifications':
          return true;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(adhanChannel, null);
    messenger.setMockMethodCallHandler(pluginChannel, null);
    AdhanSounds.testDirOverride?.deleteSync(recursive: true);
    AdhanSounds.testDirOverride = null;
  });

  Future<void> pumpHub(WidgetTester tester, Locale locale) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThalabTheme.lightTheme,
        locale: locale,
        supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const NotificationsHubScreen(),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> openStatus(WidgetTester tester, String moreTab) async {
    await tester.tap(find.text(moreTab));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('منع الشاشة الكاملة يظهر صفًا وزر إعدادات بالعربية', (
    tester,
  ) async {
    await pumpHub(tester, const Locale('ar', 'EG'));
    await openStatus(tester, 'المزيد');
    await tester.scrollUntilVisible(find.text('شاشة الأذان الكاملة'), 300);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.textContaining('من غير ما الشاشة تفتح فوق القفل'),
      findsOneWidget,
    );
    final button = find.text('السماح بشاشة الأذان الكاملة');
    expect(button, findsOneWidget);
    await tester.ensureVisible(button);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 300));
    // الزر يفتح صفحة إذن الشاشة الكاملة في إعدادات النظام
    // عبر المعالج الأصلي الموجود أصلًا.
    expect(nativeCalls, contains('openFullScreenSettings'));
    await unmount(tester);
  });

  testWidgets('منع الشاشة الكاملة يظهر صفًا وزرًا بالإنجليزية', (tester) async {
    await pumpHub(tester, const Locale('en'));
    await openStatus(tester, 'More');
    await tester.scrollUntilVisible(find.text('Full-screen adhan'), 300);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.textContaining('without opening over the lock screen'),
      findsOneWidget,
    );
    expect(find.text('Allow full-screen adhan'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('منح الشاشة الكاملة لا يعرض صفًا ولا زرًا', (tester) async {
    canUseFullScreen = true;
    await pumpHub(tester, const Locale('ar', 'EG'));
    await openStatus(tester, 'المزيد');
    await tester.scrollUntilVisible(find.text('حالة الأذان والأذونات'), 300);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('شاشة الأذان الكاملة'), findsNothing);
    expect(find.text('السماح بشاشة الأذان الكاملة'), findsNothing);
    await unmount(tester);
  });
}
