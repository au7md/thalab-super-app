// التقويم الهجري: تحويل جدول أم القرى (حزمة hijri) وحدوده.
//
// التواريخ المعروفة هنا من مصدرين مستقلين عن كودنا: أمثلة توثيق
// الحزمة نفسها (README)، وتواريخ أم القرى الرسمية المعلنة لعام
// 1446هـ (رمضان 1 مارس 2025م، عيد الفطر 30 مارس، عرفة 5 يونيو،
// عيد الأضحى 6 يونيو، رأس سنة 1447 في 26 يونيو 2025م).

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/hijri_dates.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/hijri_events_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);
  group('تواريخ معروفة — جدول أم القرى', () {
    test('أمثلة توثيق حزمة hijri', () {
      // README: 2018-11-12 ← 04/03/1440هـ
      expect(HijriDates.gregorianToHijri(DateTime(2018, 11, 12)), (
        year: 1440,
        month: 3,
        day: 4,
      ));
      // README: 1415/07/27هـ ← 1994-12-29م
      expect(HijriDates.hijriToGregorian(1415, 7, 27), DateTime(1994, 12, 29));
    });

    test('مناسبات 1446–1447هـ المعلنة رسميًا بأم القرى', () {
      expect(HijriDates.hijriToGregorian(1446, 9, 1), DateTime(2025, 3, 1));
      expect(HijriDates.hijriToGregorian(1446, 10, 1), DateTime(2025, 3, 30));
      expect(HijriDates.hijriToGregorian(1446, 12, 9), DateTime(2025, 6, 5));
      expect(HijriDates.hijriToGregorian(1446, 12, 10), DateTime(2025, 6, 6));
      expect(HijriDates.hijriToGregorian(1447, 1, 1), DateTime(2025, 6, 26));
      expect(HijriDates.gregorianToHijri(DateTime(2025, 3, 1)), (
        year: 1446,
        month: 9,
        day: 1,
      ));
    });

    test('طرفا نطاق الجدول', () {
      expect(HijriDates.hijriToGregorian(1356, 1, 1), DateTime(1937, 3, 14));
      expect(HijriDates.hijriToGregorian(1500, 12, 30), DateTime(2077, 11, 16));
      expect(HijriDates.gregorianToHijri(HijriDates.minGregorian), (
        year: 1356,
        month: 1,
        day: 1,
      ));
      expect(HijriDates.gregorianToHijri(HijriDates.maxGregorian), (
        year: 1500,
        month: 12,
        day: 30,
      ));
    });
  });

  group('رحلة رايح-جاي', () {
    test('ميلادي ← هجري ← ميلادي عبر النطاق كله بعينة منتظمة', () {
      var d = HijriDates.minGregorian;
      while (!d.isAfter(HijriDates.maxGregorian)) {
        final h = HijriDates.gregorianToHijri(d);
        expect(h, isNotNull, reason: '$d');
        expect(
          HijriDates.hijriToGregorian(h!.year, h.month, h.day),
          d,
          reason: '$d ← $h',
        );
        d = d.add(const Duration(days: 37));
      }
    });

    test('أول وآخر يوم من كل شهر لسنوات مختارة', () {
      for (final year in [1356, 1400, 1446, 1447, 1499, 1500]) {
        for (var month = 1; month <= 12; month++) {
          final length = HijriDates.daysInMonth(year, month)!;
          expect(length, anyOf(29, 30));
          for (final day in [1, length]) {
            final g = HijriDates.hijriToGregorian(year, month, day)!;
            expect(HijriDates.gregorianToHijri(g), (
              year: year,
              month: month,
              day: day,
            ), reason: '$year/$month/$day');
          }
        }
      }
    });
  });

  group('حراسة الحدود — لا انهيار ولا تاريخ مختلق', () {
    test('خارج نطاق الجدول يعيد null بدل ArgumentError الحزمة', () {
      expect(HijriDates.gregorianToHijri(DateTime(1937, 3, 13)), isNull);
      expect(HijriDates.gregorianToHijri(DateTime(2077, 11, 17)), isNull);
      expect(HijriDates.hijriToGregorian(1355, 12, 29), isNull);
      expect(HijriDates.hijriToGregorian(1501, 1, 1), isNull);
    });

    test('يوم غير موجود لا يتدحرج للشهر التالي', () {
      // رمضان 1446 شهر ناقص (29 يومًا): 30 رمضان غير موجود.
      expect(HijriDates.daysInMonth(1446, 9), 29);
      expect(HijriDates.hijriToGregorian(1446, 9, 30), isNull);
      expect(HijriDates.isValidHijriDate(1446, 9, 30), isFalse);
      expect(HijriDates.hijriToGregorian(1446, 13, 1), isNull);
      expect(HijriDates.hijriToGregorian(1446, 0, 1), isNull);
      expect(HijriDates.hijriToGregorian(1446, 1, 0), isNull);
    });
  });

  group('أقرب وقوع للمناسبة مع فرق الهلال', () {
    test('بدون فرق: عاشوراء 1447 في 5 يوليو 2025م', () {
      // 1 محرم 1447 = 26 يونيو 2025م، فعاشوراء بعدها بتسعة أيام.
      final occ = HijriDates.nextOccurrence(
        today: DateTime(2025, 6, 26),
        offsetDays: 0,
        month: 1,
        day: 10,
      )!;
      expect(occ.hijriYear, 1447);
      expect(occ.gregorian, DateTime(2025, 7, 5));
      expect(occ.daysUntil, 9);
    });

    test('المناسبة اليوم عدّادها صفر، وبعدها بيوم تنتقل للعام التالي', () {
      final today = HijriDates.nextOccurrence(
        today: DateTime(2025, 7, 5),
        offsetDays: 0,
        month: 1,
        day: 10,
      )!;
      expect(today.daysUntil, 0);

      final nextYear = HijriDates.nextOccurrence(
        today: DateTime(2025, 7, 6),
        offsetDays: 0,
        month: 1,
        day: 10,
      )!;
      expect(nextYear.hijriYear, 1448);
      expect(nextYear.daysUntil, greaterThan(300));
    });

    test('فرق +1 يقدّم اليوم الميلادي للمناسبة يومًا والعدّاد معه', () {
      // بفرق +1 يرى المستخدم 26 يونيو = 2 محرم، فعاشوراء عنده
      // 4 يوليو لا 5 — والعدّاد والعرض يجب أن يتفقا.
      final occ = HijriDates.nextOccurrence(
        today: DateTime(2025, 6, 26),
        offsetDays: 1,
        month: 1,
        day: 10,
      )!;
      expect(occ.gregorian, DateTime(2025, 7, 4));
      expect(occ.daysUntil, 8);
    });

    test('فرق -1 يؤخر اليوم الميلادي للمناسبة يومًا والعدّاد معه', () {
      final occ = HijriDates.nextOccurrence(
        today: DateTime(2025, 6, 26),
        offsetDays: -1,
        month: 1,
        day: 10,
      )!;
      expect(occ.gregorian, DateTime(2025, 7, 6));
      expect(occ.daysUntil, 10);
    });
  });

  group('الأيام البيض', () {
    test('داخلها الآن', () {
      for (final day in [13, 14, 15]) {
        final w = HijriDates.whiteDays(
          hijriYear: 1446,
          hijriMonth: 9,
          hijriDay: day,
        );
        expect(w.isNow, isTrue);
        expect(w.daysUntilStart, 0);
        expect(w.startMonth, 9);
      }
    });

    test('قبلها في نفس الشهر', () {
      final w = HijriDates.whiteDays(
        hijriYear: 1446,
        hijriMonth: 9,
        hijriDay: 1,
      );
      expect(w.isNow, isFalse);
      expect(w.daysUntilStart, 12);
      expect(w.startMonth, 9);
    });

    test('بعدها في شهر ناقص: العدّاد بطول الشهر الفعلي والشهر التالي', () {
      // رمضان 1446 = 29 يومًا. الصيغة القديمة (30-20)+13 = 23 خطأ،
      // والصح (29-20)+13 = 22، والبداية في شوال لا رمضان.
      final w = HijriDates.whiteDays(
        hijriYear: 1446,
        hijriMonth: 9,
        hijriDay: 20,
      );
      expect(w.daysUntilStart, 22);
      expect(w.startMonth, 10);
    });

    test('بعدها في ذي الحجة تلفّ لمحرم', () {
      final w = HijriDates.whiteDays(
        hijriYear: 1446,
        hijriMonth: 12,
        hijriDay: 29,
      );
      expect(w.startMonth, 1);
    });
  });

  group('واجهة المحوّل', () {
    Widget app(Locale locale) => MaterialApp(
      theme: ThalabTheme.lightTheme,
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HijriEventsScreen(initialTab: 2),
    );

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    testWidgets('عربي: تبويب المحوّل وملحوظة المصدر واتجاها التحويل', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const Locale('ar')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('المحوّل'), findsOneWidget);
      expect(find.text('من ميلادي إلى هجري'), findsOneWidget);
      expect(find.text('من هجري إلى ميلادي'), findsOneWidget);
      expect(find.textContaining('بتقويم أم القرى'), findsOneWidget);
      // حقول رقمية بتسمية فوقها، وحقل السنة أوسع حتى يظهر الرقم كاملًا.
      expect(find.byType(TextField), findsNWidgets(3));
      expect(find.text('السنة الهجرية'), findsOneWidget);
      final fields = find.byType(TextField);
      expect(
        tester.getSize(fields.at(2)).width,
        greaterThan(tester.getSize(fields.at(0)).width),
      );
      await tester.tap(find.text('من ميلادي إلى هجري'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('السنة الميلادية'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });

    testWidgets('إنجليزي: نصوص المحوّل والمصدر مترجمة', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const Locale('en')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Converter'), findsOneWidget);
      expect(find.text('Gregorian to Hijri'), findsOneWidget);
      expect(find.text('Hijri to Gregorian'), findsOneWidget);
      expect(find.textContaining('Umm al-Qura calendar'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });
  });
}
