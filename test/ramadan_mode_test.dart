// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:thalab_app/features/rafiq/ramadan_mode_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// التاريخ الميلادي المقابل لتاريخ هجري (من بيانات أم القرى نفسها،
/// فلا تُخترع تواريخ في الاختبار).
DateTime gregorianOf(int y, int m, int d) =>
    HijriCalendar().hijriToGregorian(y, m, d);

HijriCalendar hijriOf(int y, int m, int d) =>
    HijriCalendar.fromDate(gregorianOf(y, m, d));

void main() {
  group('ramadanDaysUntil', () {
    test('قبل رمضان: آخر يوم في شعبان متبقٍّ يوم واحد', () {
      final shabanLen = HijriCalendar().getDaysInMonth(1447, 8);
      final today = hijriOf(1447, 8, shabanLen);
      expect(
        ramadanDaysUntil(today, 0, now: gregorianOf(1447, 8, shabanLen)),
        1,
      );
    });

    test('أول رمضان نفسه: صفر', () {
      final today = hijriOf(1447, 9, 1);
      expect(ramadanDaysUntil(today, 0, now: gregorianOf(1447, 9, 1)), 0);
    });

    test('داخل رمضان بعد يومه الأول: يُحسب لرمضان العام التالي', () {
      final today = hijriOf(1447, 9, 15);
      final days = ramadanDaysUntil(today, 0, now: gregorianOf(1447, 9, 15));
      // باقي الشهر + 11 شهرًا تقريبًا — لا صفر ولا سالب.
      expect(days, greaterThan(300));
      expect(days, lessThan(365));
    });

    test('بعد رمضان (شوال): يُحسب لرمضان العام التالي', () {
      final today = hijriOf(1447, 10, 1);
      final days = ramadanDaysUntil(today, 0, now: gregorianOf(1447, 10, 1));
      expect(days, greaterThan(300));
      expect(days, lessThan(365));
    });

    test('الإزاحة الموجبة تقدّم البداية يومًا والسالبة تؤخّرها', () {
      // قبل رمضان بعشرة أيام حسابيًا.
      final base = gregorianOf(1447, 9, 1).subtract(const Duration(days: 10));
      final todayPlus = HijriCalendar.fromDate(
        base.add(const Duration(days: 1)),
      );
      final todayMinus = HijriCalendar.fromDate(
        base.subtract(const Duration(days: 1)),
      );
      expect(ramadanDaysUntil(todayPlus, 1, now: base), 9);
      expect(ramadanDaysUntil(todayMinus, -1, now: base), 11);
    });
  });

  group('طول الشهر وبدايته', () {
    test('الطول 29 أو 30 من بيانات أم القرى لا افتراض 30 دائمًا', () {
      // 1446 رمضان 29 يومًا و1447 رمضان 30 يومًا في تقويم أم القرى.
      expect(ramadanMonthLength(1446), 29);
      expect(ramadanMonthLength(1447), 30);
    });

    test('بداية رمضان المحلية تنزاح عكس إزاحة المستخدم', () {
      final start = ramadanStartGregorian(1447, 0);
      expect(start, gregorianOf(1447, 9, 1));
      expect(
        ramadanStartGregorian(1447, 1),
        start.subtract(const Duration(days: 1)),
      );
      expect(
        ramadanStartGregorian(1447, -1),
        start.add(const Duration(days: 1)),
      );
    });

    test('السنة المستهدفة: الحالي قبل/أثناء رمضان والتالي بعده', () {
      expect(ramadanTargetYear(hijriOf(1447, 8, 1)), 1447);
      expect(ramadanTargetYear(hijriOf(1447, 9, 15)), 1447);
      expect(ramadanTargetYear(hijriOf(1447, 10, 1)), 1448);
    });
  });

  group('الحدث القادم والعدّاد', () {
    final fajr = DateTime(2026, 2, 18, 5, 0);
    final maghrib = DateTime(2026, 2, 18, 18, 0);
    final tomorrowFajrTime = DateTime(2026, 2, 19, 4, 59);

    ({RamadanEventKind kind, DateTime target}) next(DateTime now) =>
        ramadanNextEvent(
          now: now,
          fajr: fajr,
          maghrib: maghrib,
          tomorrowFajrTime: tomorrowFajrTime,
        );

    test('قبل الفجر: إمساك اليوم', () {
      final e = next(DateTime(2026, 2, 18, 3, 30));
      expect(e.kind, RamadanEventKind.imsak);
      expect(e.target, fajr);
    });

    test('بين الفجر والمغرب: إفطار اليوم، وعند الفجر تمامًا كذلك', () {
      expect(next(fajr).kind, RamadanEventKind.iftar);
      final e = next(DateTime(2026, 2, 18, 12, 0));
      expect(e.kind, RamadanEventKind.iftar);
      expect(e.target, maghrib);
    });

    test('بعد المغرب (وعنده تمامًا): إمساك الغد بفجر الغد الفعلي', () {
      expect(next(maghrib).target, tomorrowFajrTime);
      final e = next(DateTime(2026, 2, 18, 23, 0));
      expect(e.kind, RamadanEventKind.imsak);
      expect(e.target, tomorrowFajrTime);
    });

    test('تنسيق العدّاد: سالب يظهر 00:00 لا قيمة ملفوفة', () {
      expect(formatRamadanCountdown(const Duration(minutes: -5)), '00:00');
      expect(formatRamadanCountdown(Duration.zero), '00:00');
      expect(formatRamadanCountdown(const Duration(minutes: 90)), '01:30');
      expect(
        formatRamadanCountdown(const Duration(hours: 13, minutes: 5)),
        '13:05',
      );
    });
  });

  group('بوابة الانتظار والعدّ التنازلي', () {
    test('قبل رمضان انتظار، ومن أول يوم بالضبط وضع كامل', () {
      final shabanLen = HijriCalendar().getDaysInMonth(1447, 8);
      expect(ramadanIsWaiting(hijriOf(1447, 8, shabanLen)), isTrue);
      expect(ramadanIsWaiting(hijriOf(1447, 9, 1)), isFalse);
      expect(ramadanIsWaiting(hijriOf(1447, 9, 30)), isFalse);
      expect(ramadanIsWaiting(hijriOf(1447, 10, 1)), isTrue);
    });

    test('هدف البوابة منتصف ليل أول رمضان مع إزاحة الرؤية', () {
      final today = hijriOf(1447, 8, 1);
      expect(ramadanGateTarget(today, 0), gregorianOf(1447, 9, 1));
      expect(
        ramadanGateTarget(today, 1),
        gregorianOf(1447, 9, 1).subtract(const Duration(days: 1)),
      );
    });

    test('أجزاء العدّ: يوم/ساعة/دقيقة/ثانية والسالب صفر', () {
      final parts = ramadanCountdownParts(
        const Duration(days: 54, hours: 3, minutes: 7, seconds: 9),
      );
      expect(
        (parts.days, parts.hours, parts.minutes, parts.seconds),
        (54, 3, 7, 9),
      );
      final neg = ramadanCountdownParts(const Duration(seconds: -5));
      expect((neg.days, neg.hours, neg.minutes, neg.seconds), (0, 0, 0, 0));
    });

    test('محطة يوم الصائم الحالية من مواقيت اليوم', () {
      int at(int h, [int m = 0]) => ramadanCurrentStation(
        now: DateTime(2026, 2, 18, h, m),
        fajr: DateTime(2026, 2, 18, 5),
        sunrise: DateTime(2026, 2, 18, 6, 30),
        asr: DateTime(2026, 2, 18, 15),
        maghrib: DateTime(2026, 2, 18, 18),
        isha: DateTime(2026, 2, 18, 19, 30),
      );
      expect(at(4), 0);
      expect(at(5, 30), 1);
      expect(at(10), 2);
      expect(at(16), 3);
      expect(at(18, 30), 4);
      expect(at(19, 45), 5);
      expect(at(22), 6);
    });

    test('تنبيها البوابة: قبلها بأسبوع وليلة الرؤية، لا داخل رمضان', () {
      final start = gregorianOf(1447, 9, 1);
      final plan = ramadanGateReminderPlan(
        now: start.subtract(const Duration(days: 30)),
        hijriOffset: 0,
      );
      expect(plan.map((e) => e.$1), ['week', 'sighting']);
      expect(plan[0].$2, DateTime(start.year, start.month, start.day - 7, 8));
      expect(plan[1].$2, DateTime(start.year, start.month, start.day - 1, 20));
      expect(
        ramadanGateReminderPlan(now: gregorianOf(1447, 9, 2), hijriOffset: 0),
        isEmpty,
      );
      expect(
        ramadanGateReminderPlan(
          now: start.subtract(const Duration(days: 30)),
          hijriOffset: 0,
          weekBefore: false,
        ).map((e) => e.$1),
        ['sighting'],
      );
    });

    test('صدقة العشر: ٩ مساءً من ليلة ٢١ فقط', () {
      final plan = ramadanSadaqaReminderPlan(
        now: gregorianOf(1447, 9, 20),
        hijriOffset: 0,
        daysAhead: 14,
      );
      expect(plan.length, 10);
      expect(plan.first.hour, 21);
      expect(
        ramadanSadaqaReminderPlan(
          now: gregorianOf(1447, 9, 20),
          hijriOffset: 0,
          enabled: false,
        ),
        isEmpty,
      );
    });
  });

  group('الشاشة', () {
    Future<void> pumpScreen(
      WidgetTester tester,
      Locale locale, {
      DateTime? now,
    }) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: RamadanModeScreen(nowOverride: now),
        ),
      );
      // لا pumpAndSettle: مؤقّت العدّ التنازلي كل ثانية لا يستقر أبدًا.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> disposeScreen(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }

    testWidgets('قبل رمضان: شاشة الانتظار فقط، بلا تبويبات ولا تكامل', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // آخر يوم في شعبان: غدًا أول رمضان.
      final shabanLen = HijriCalendar().getDaysInMonth(1447, 8);
      await pumpScreen(
        tester,
        const Locale('ar'),
        now: gregorianOf(1447, 8, shabanLen),
      );
      expect(find.text('باقي على رمضان'), findsOneWidget);
      expect(find.text('أهلًا بالشهر الكريم'), findsOneWidget);
      expect(find.text('تنبيه قبلها بأسبوع'), findsOneWidget);
      expect(find.text('تنبيه ليلة الرؤية'), findsOneWidget);
      // لا تبويبات ولا ختمة ولا محطات قبل الشهر.
      expect(find.text('يوم الصائم'), findsNothing);
      expect(find.text('الختمة'), findsNothing);
      expect(find.text('العشر الأواخر'), findsNothing);
      expect(find.textContaining('✨'), findsNothing);
      expect(tester.takeException(), isNull);
      await disposeScreen(tester);
    });

    testWidgets('أول يوم رمضان بالضبط: يفتح الوضع الكامل بتبويباته', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpScreen(
        tester,
        const Locale('ar'),
        now: gregorianOf(1447, 9, 1).add(const Duration(hours: 10)),
      );
      expect(find.text('باقي على رمضان'), findsNothing);
      expect(find.text('الهلال'), findsOneWidget);
      expect(find.text('يوم الصائم'), findsWidgets);
      expect(find.text('الختمة'), findsOneWidget);
      expect(find.text('العشر الأواخر'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('تنبيهات رمضان'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('تنبيهات رمضان'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // تبويب الختمة: شبكة الأجزاء وخطة الورد.
      await tester.tap(find.text('الختمة'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.scrollUntilVisible(
        find.text('أجزاؤك الثلاثون'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('أجزاؤك الثلاثون'), findsOneWidget);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('خطة الورد'),
        200,
        scrollable: scrollable,
      );
      expect(find.text('خطة الورد'), findsOneWidget);
      expect(find.text('أكمل ورد اليوم'), findsOneWidget);

      // تبويب العشر: دعاء ليلة القدر بمصدره وبرنامج الليلة.
      await tester.tap(find.text('العشر الأواخر').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.scrollUntilVisible(
        find.text('ليالي العشر'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('ليالي العشر'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('دعاء ليلة القدر'),
        200,
        scrollable: scrollable,
      );
      expect(find.textContaining('عفو تحب العفو'), findsOneWidget);
      expect(find.textContaining('الترمذي وابن ماجه'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposeScreen(tester);
    });

    testWidgets('English: waiting gate before Ramadan', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpScreen(
        tester,
        const Locale('en'),
        now: gregorianOf(1447, 8, 1),
      );
      expect(find.text('Until Ramadan'), findsOneWidget);
      expect(find.text('Fasting day'), findsNothing);
      expect(tester.takeException(), isNull);
      await disposeScreen(tester);
    });
  });
}
