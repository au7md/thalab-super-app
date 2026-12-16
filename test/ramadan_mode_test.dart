// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
      final todayPlus =
          HijriCalendar.fromDate(base.add(const Duration(days: 1)));
      final todayMinus =
          HijriCalendar.fromDate(base.subtract(const Duration(days: 1)));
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
      expect(ramadanStartGregorian(1447, 1),
          start.subtract(const Duration(days: 1)));
      expect(
          ramadanStartGregorian(1447, -1), start.add(const Duration(days: 1)));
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
      expect(formatRamadanCountdown(const Duration(hours: 13, minutes: 5)),
          '13:05');
    });
  });

  group('الشاشة', () {
    Future<void> pumpScreen(WidgetTester tester, Locale locale) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const RamadanModeScreen(),
      ));
      // لا pumpAndSettle: حركة الثعلب ومؤقّت العدّاد لا يستقرّان أبدًا.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> disposeScreen(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }

    testWidgets('عربي: إمساكية ومصدر موثّق وتنبيه الموقع الافتراضي',
        (tester) async {
      await pumpScreen(tester, const Locale('ar'));
      expect(find.text('وضع رمضان'), findsOneWidget);
      expect(find.text('الإمساكية'), findsOneWidget);
      // المواصفة: ختمة وورد، بلا سجل صيام ولا أهداف/إحصاءات.
      // scrollable صريح: شبكة أجزاء الختمة Scrollable ثانٍ في الشجرة،
      // والافتراضي في scrollUntilVisible يشترط واحدًا فقط.
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('ختمة وورد'), 200,
          scrollable: scrollable);
      expect(find.text('ختمة وورد'), findsOneWidget);
      expect(find.text('أهدافي في رمضان'), findsNothing);
      // بلا موقع محفوظ يجب إعلان افتراض القاهرة لا إخفاؤه.
      await tester.scrollUntilVisible(
          find.textContaining('افتراضيًا على القاهرة'), 200,
          scrollable: scrollable);
      expect(find.textContaining('افتراضيًا على القاهرة'), findsOneWidget);
      expect(find.textContaining('أم القرى الحسابي'), findsOneWidget);
      await disposeScreen(tester);
    });

    testWidgets('إمساكية الشهر كاملة تُفتح بعدد أيام الشهر التقديري',
        (tester) async {
      await pumpScreen(tester, const Locale('ar'));
      // بطاقة الإمساكية الكاملة أسفل محطات اليوم والختمة والعشر
      // الأواخر في التصميم المعتمد، فلا تُبنى قبل التمرير إليها.
      final toggle = find.textContaining('عرض إمساكية الشهر كاملة');
      await tester.scrollUntilVisible(toggle, 200,
          scrollable: find.byType(Scrollable).first);
      expect(toggle, findsOneWidget);
      await tester.tap(toggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // أول صف ظاهر؛ وبقية الصفوف تُبنى في القائمة نفسها.
      expect(find.textContaining('1 رمضان'), findsWidgets);
      expect(find.text('إخفاء إمساكية الشهر'), findsOneWidget);
      await disposeScreen(tester);
    });

    testWidgets('English: localized title and source note', (tester) async {
      await pumpScreen(tester, const Locale('en'));
      expect(find.text('Ramadan mode'), findsOneWidget);
      // المواصفة المعتمدة: ختمة وورد بدل الأهداف، بالإنجليزية أيضًا.
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('Khatma and wird'), 200,
          scrollable: scrollable);
      expect(find.text('Khatma and wird'), findsOneWidget);
      expect(find.text('My Ramadan goals'), findsNothing);
      await tester.scrollUntilVisible(
          find.textContaining('Umm al-Qura calculated calendar'), 200,
          scrollable: scrollable);
      expect(find.textContaining('Umm al-Qura calculated calendar'),
          findsOneWidget);
      await disposeScreen(tester);
    });
  });
}
