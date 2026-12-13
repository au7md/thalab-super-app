import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/hijri_dates.dart';
import 'package:thalab_app/core/hijri_personal.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/hijri_personal_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  group('أقرب وقوع', () {
    test('مناسبة اليوم وغدًا والسنة القادمة', () {
      // 1 رمضان 1447هـ يقابل 18 فبراير 2026م في جدول أم القرى.
      final ramadan1 = HijriDates.hijriToGregorian(1447, 9, 1)!;
      const event = PersonalHijriEvent(
        id: 'a',
        title: 'ذكرى',
        month: 9,
        day: 1,
      );
      final today = nextPersonalOccurrence(
        event,
        today: ramadan1,
        offsetDays: 0,
      )!;
      expect(today.daysUntil, 0);
      expect(today.hijriYear, 1447);
      final after = nextPersonalOccurrence(
        event,
        today: ramadan1.add(const Duration(days: 1)),
        offsetDays: 0,
      )!;
      expect(after.hijriYear, 1448);
      expect(after.daysUntil, greaterThan(300));
    });

    test('يوم 30 في شهر من 29 يقع في آخره معلَّمًا لا متدحرجًا', () {
      var year = 1447, month = 1;
      outer:
      for (var y = 1447; y < 1452; y++) {
        for (var m = 1; m <= 12; m++) {
          if (HijriDates.daysInMonth(y, m) == 29) {
            year = y;
            month = m;
            break outer;
          }
        }
      }
      final first = HijriDates.hijriToGregorian(year, month, 1)!;
      final event = PersonalHijriEvent(
        id: 'b',
        title: 'ميلاد',
        month: month,
        day: 30,
      );
      final next = nextPersonalOccurrence(event, today: first, offsetDays: 0)!;
      expect(next.clamped, isTrue);
      expect(next.daysUntil, 28);
      expect(next.gregorian, HijriDates.hijriToGregorian(year, month, 29));
    });

    test('فرق الهلال يحرّك اليوم الميلادي والعدّاد معًا', () {
      final ramadan1 = HijriDates.hijriToGregorian(1447, 9, 1)!;
      const event = PersonalHijriEvent(
        id: 'a',
        title: 'ذكرى',
        month: 9,
        day: 1,
      );
      final shifted = nextPersonalOccurrence(
        event,
        today: ramadan1.subtract(const Duration(days: 2)),
        offsetDays: 1,
      )!;
      // بفرق +1 تقع المناسبة قبل يوم من تاريخ الجدول.
      expect(shifted.gregorian, ramadan1.subtract(const Duration(days: 1)));
      expect(shifted.daysUntil, 1);
    });
  });

  group('خطة التذكير', () {
    test('قبلها بأسبوع/بيوم/في يومها، ولا أثر رجعي', () {
      final ramadan1 = HijriDates.hijriToGregorian(1447, 9, 1)!;
      PersonalHijriEvent ev(int remind) => PersonalHijriEvent(
        id: 'e$remind',
        title: 'ذكرى',
        month: 9,
        day: 1,
        remindDaysBefore: remind,
      );
      final weekBefore = ramadan1.subtract(const Duration(days: 8));
      final plan = personalHijriReminderPlan(
        [ev(7), ev(1), ev(0)],
        weekBefore,
        0,
      );
      expect(plan, hasLength(3));
      expect(plan.first.daysBefore, 7);
      expect(plan.first.notifyAt.hour, 8);
      // بعد فوات كل المواعيد لا يُجدوَل شيء لهذه السنة.
      final late = personalHijriReminderPlan(
        [ev(7)],
        ramadan1.add(const Duration(days: 1)),
        0,
      );
      expect(late, isEmpty);
    });
  });

  group('مخزن محصّن وقرار النسخة', () {
    test('قيم مشوّهة تُرفض', () {
      expect(HijriPersonalStore.decode('لا'), isEmpty);
      final events = HijriPersonalStore.decode(
        '[{"i":"x","t":" ","m":9,"d":1},{"i":"y","t":"ذكرى","m":13,"d":1},'
        '{"i":"z","t":"ميلاد","m":9,"d":30,"r":99}]',
      );
      expect(events, hasLength(1));
      expect(events.single.remindDaysBefore, 1);
    });

    test('المناسبات تدخل النسخة الاحتياطية عمدًا', () {
      expect(isBackupSecretKey(HijriPersonalStore.prefsKey), isFalse);
    });
  });

  test('السجل: بحث عربي وإنجليزي', () {
    final tool = MoreRegistry.byId('hijri_personal');
    expect(tool, isNotNull);
    expect(tool!.matches('مناسبة'), isTrue);
    expect(tool.matches('birthday'), isTrue);
    expect(tool.matches('hijri'), isTrue);
  });

  testWidgets('الشاشة: فارغة بصدق ثم مناسبة بعدّاد', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Widget app() => const MaterialApp(
      locale: Locale('ar'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: HijriPersonalScreen(),
    );
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('لا مناسبات شخصية بعد'), findsOneWidget);

    final todayH = HijriDates.gregorianToHijri(DateTime.now())!;
    await HijriPersonalStore.upsert(
      PersonalHijriEvent(
        id: 'today',
        title: 'ذكرى اليوم',
        month: todayH.month,
        day: todayH.day,
        originYear: todayH.year - 5,
      ),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('ذكرى اليوم'), findsOneWidget);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.textContaining('يكمل 5 سنة'), findsOneWidget);
  });
}
