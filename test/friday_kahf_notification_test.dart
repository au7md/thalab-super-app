// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/notifications_hub_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// تنبيه سورة الكهف الأسبوعي داخل «تنبيهات أخرى» وإعادة
/// تصميم مركز الإشعارات: مفتاح هادئ مدمج، بلا قصّ عند
/// الضيق والخط الكبير، عربي/إنجليزي وفاتح/ليلي.
void main() {
  group('خطة تنبيه الكهف الأسبوعية', () {
    test('أقرب جمعة قادمة في الوقت المختار', () {
      // الخميس 2026-12-31 -> الجمعة 2027-01-01 صباحًا.
      expect(
        nextFridayKahfOccurrence(DateTime(2026, 12, 31, 20), 8, 0),
        DateTime(2027, 1, 1, 8),
      );
      // الجمعة قبل الموعد: اليوم نفسه.
      expect(
        nextFridayKahfOccurrence(DateTime(2027, 1, 1, 6, 30), 8, 0),
        DateTime(2027, 1, 1, 8),
      );
      // الجمعة بعد الموعد (أو عنده تمامًا): الجمعة التالية.
      expect(
        nextFridayKahfOccurrence(DateTime(2027, 1, 1, 8), 8, 0),
        DateTime(2027, 1, 8, 8),
      );
      expect(
        nextFridayKahfOccurrence(DateTime(2027, 1, 2, 9), 7, 45),
        DateTime(2027, 1, 8, 7, 45),
      );
      // وقت مستعاد خارج النطاق يُحصر ولا ينزاح ليوم آخر.
      final clamped = nextFridayKahfOccurrence(
        DateTime(2026, 12, 31, 20),
        25,
        90,
      );
      expect(clamped.weekday, DateTime.friday);
      expect(clamped.hour, 23);
      expect(clamped.minute, 59);
    });

    test('المعرّف والحمولة يفتحان المصحف على أول الكهف', () {
      expect(
        RafiqNotificationsService.payloadForId(
          RafiqNotificationsService.fridayKahfNotificationId,
        ),
        'verse:18:1',
      );
      expect(RafiqNotificationsService.fridayKahfPayload, 'verse:18:1');
      // لا وجهة لشاشة محذوفة في نطاق المركز/الخدمة.
      expect(RafiqNotificationsService.payloadForId(508), 'notifications');
      expect(RafiqNotificationsService.payloadForId(505), 'notifications');
    });

    test('مفاتيح الكهف تسافر في النسخة الاحتياطية', () {
      for (final key in [
        RafiqNotificationsService.fridayKahfEnabledKey,
        RafiqNotificationsService.fridayKahfHourKey,
        RafiqNotificationsService.fridayKahfMinuteKey,
      ]) {
        expect(isBackupAllowedKey(key), isTrue, reason: key);
      }
    });

    test('الجدولة أسبوعية حقيقية من المزامنة الكاملة', () {
      final extras = File('lib/core/rafiq_notifications_extras.dart')
          .readAsStringSync();
      final sync = File('lib/core/rafiq_notifications_sync.dart')
          .readAsStringSync();
      expect(extras, contains('DateTimeComponents.dayOfWeekAndTime'));
      expect(extras, contains('nextFridayKahfOccurrence'));
      expect(sync, contains('_scheduleFridayKahfReminder(prefs)'));
      // مراجع الإذاعة/الصدقة خرجت من نطاق الخدمة.
      expect(extras, isNot(contains('syncSadaqahReminder')));
      final schedule = File('lib/core/rafiq_notifications_schedule.dart')
          .readAsStringSync();
      expect(schedule, isNot(contains('scheduleRadioProgramReminder')));
    });
  });

  group('مركز الإشعارات بعد إعادة التصميم', () {
    const adhanChannel = MethodChannel('com.au7md.thalab_app/adhan');
    const pluginChannel = MethodChannel(
      'dexterous.com/flutter/local_notifications',
    );

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      AdhanSounds.testDirOverride = Directory.systemTemp.createTempSync(
        'thalab_kahf_test',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(adhanChannel, (call) async {
        if (call.method == 'diagnostics') {
          return <String, dynamic>{
            'notificationsEnabled': true,
            'canExact': true,
            'batteryIgnored': true,
            'dnd': false,
            'ringer': 'normal',
            'scheduledCount': 10,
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

    Future<void> pumpHub(
      WidgetTester tester, {
      required Locale locale,
      required ThemeData theme,
      double textScale = 1,
    }) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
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
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const NotificationsHubScreen(initialTab: 2),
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

    testWidgets('الكهف أول تنبيهات أخرى بمفتاح هادئ ويُحفظ إطفاؤه', (
      tester,
    ) async {
      await pumpHub(
        tester,
        locale: const Locale('ar', 'EG'),
        theme: ThalabTheme.lightTheme,
      );
      expect(find.text('تنبيهات أخرى'), findsOneWidget);
      expect(find.text('سورة الكهف يوم الجمعة'), findsOneWidget);
      expect(
        find.textContaining('الضغط يفتح المصحف على الكهف'),
        findsOneWidget,
      );
      // الوقت الافتراضي ٢ مساءً في حبته (قرار أحمد).
      expect(find.textContaining('2:00'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // أول مفتاح في التبويب هو الكهف: مفعّل افتراضيًا،
      // بلون هادئ لا برتقالي الثيم الضخم.
      final kahfSwitch = find.byType(Switch).first;
      final widget = tester.widget<Switch>(kahfSwitch);
      expect(widget.value, isTrue);
      expect(widget.activeTrackColor, const Color(0xFF4E7A5A));

      await tester.tap(kahfSwitch);
      await tester.pump(const Duration(milliseconds: 400));
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool(RafiqNotificationsService.fridayKahfEnabledKey),
        isFalse,
      );
      await unmount(tester);
    });

    testWidgets('ضيق وخط كبير عربي فاتح بلا تجاوز في التبويبات الثلاثة', (
      tester,
    ) async {
      await pumpHub(
        tester,
        locale: const Locale('ar', 'EG'),
        theme: ThalabTheme.lightTheme,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('ساعات الهدوء'), 300);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      // الرجوع للتبويبات ثم الأذكار والصلوات.
      for (var i = 0; i < 8 && find.text('الأذكار').evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, 600));
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.tap(find.text('الأذكار').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('أذكار الاستيقاظ'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('الصلوات').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('إنجليزي ليلي ضيق: الكهف ظاهر بلا تجاوز', (tester) async {
      await pumpHub(
        tester,
        locale: const Locale('en'),
        theme: ThalabTheme.darkTheme,
        textScale: 1.3,
      );
      expect(find.text('Other notifications'), findsOneWidget);
      expect(find.text('Surah Al-Kahf on Friday'), findsOneWidget);
      expect(find.textContaining('open Al-Kahf in the Mushaf'), findsOneWidget);
      final widget = tester.widget<Switch>(find.byType(Switch).first);
      expect(widget.activeTrackColor, const Color(0xFF7FA98C));
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Adhan status and permissions'),
        300,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });
}
