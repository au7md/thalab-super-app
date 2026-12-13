// ركن الورد/الختمة: حسابات الخطة، التخزين والترحيل، السلسلة،
// دخول النسخ الاحتياطي، وشاشة عربي/إنجليزي.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/khatma_plan.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/khatma_plan_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  group('حساب الورد من 604 صفحات', () {
    test('صفحات يومية لكل مدة معروضة، مقربة لأعلى', () {
      expect(KhatmaPlan.pagesPerDayForDays(7), 87);
      expect(KhatmaPlan.pagesPerDayForDays(15), 41);
      expect(KhatmaPlan.pagesPerDayForDays(30), 21);
      expect(KhatmaPlan.pagesPerDayForDays(60), 11);
      expect(KhatmaPlan.pagesPerDayForDays(90), 7);
      // كل مدة تنتهي داخلها لا بعدها.
      for (final days in KhatmaPlan.dayOptions) {
        expect(KhatmaPlan.pagesPerDayForDays(days) * days,
            greaterThanOrEqualTo(kMushafTotalPages));
      }
    });

    test('أيام ختمة كاملة لكل معدل صفحات معروض', () {
      expect(KhatmaPlan.daysForPagesPerDay(2), 302);
      expect(KhatmaPlan.daysForPagesPerDay(4), 151);
      expect(KhatmaPlan.daysForPagesPerDay(5), 121);
      expect(KhatmaPlan.daysForPagesPerDay(10), 61);
      expect(KhatmaPlan.daysForPagesPerDay(20), 31);
    });

    test('قيم شاذة لا تكسر الحساب', () {
      expect(KhatmaPlan.pagesPerDayForDays(0), kMushafTotalPages);
      expect(KhatmaPlan.daysForPagesPerDay(-3), kMushafTotalPages);
      expect(KhatmaPlan.remainingPages(700), 0);
      expect(KhatmaPlan.remainingPages(-5), kMushafTotalPages);
      expect(KhatmaPlan.progressFraction(302), 0.5);
      expect(KhatmaPlan.progressFraction(9999), 1.0);
    });

    test('أيام متبقية وتاريخ إتمام متوقع', () {
      const plan = KhatmaPlan(goalDays: 30); // 21 صفحة/يوم
      final today = DateTime(2026, 12, 13);
      expect(plan.daysLeft(0), 29); // ceil(604/21)
      expect(plan.daysLeft(604), 0);
      expect(plan.daysLeft(603), 1);
      expect(plan.expectedFinishDate(today, 603), today);
      expect(plan.expectedFinishDate(today, 604), isNull);
      expect(
        plan.expectedFinishDate(today, 0),
        today.add(const Duration(days: 28)),
      );
    });

    test('نطاق الورد من أول صفحة غير منجزة ومقصوص عند 604', () {
      const plan =
          KhatmaPlan(customPagesPerDay: 20, mode: KhatmaPlanMode.pagesPerDay);
      expect(plan.wirdRange({}), (start: 1, end: 20));
      // ثقب في المنتصف: يبدأ من أول غير منجزة لا من آخر منجزة.
      expect(plan.wirdRange({'1', '2', '4'}), (start: 3, end: 22));
      final almost = {for (var p = 1; p <= 595; p++) '$p'};
      expect(plan.wirdRange(almost), (start: 596, end: 604));
      final all = {for (var p = 1; p <= 604; p++) '$p'};
      expect(plan.wirdRange(all), isNull);
    });
  });

  group('الإيقاع وخط الأساس', () {
    final start = DateTime(2026, 12, 1);
    KhatmaPlan plan({int baseline = 100}) => KhatmaPlan(
          goalDays: 30, // 21/يوم
          startDate: start,
          baselinePages: baseline,
        );

    test('متوقع قبل اليوم يحسب من خط الأساس لا من الصفر', () {
      expect(plan().expectedBeforeToday(start), 100);
      expect(plan().expectedBeforeToday(DateTime(2026, 12, 2)), 121);
      expect(plan().expectedBeforeToday(DateTime(2027, 6, 1)), 604);
    });

    test('متقدم/على الإيقاع/متأخر', () {
      final day3 = DateTime(2026, 12, 3); // متوقع قبل اليوم 142
      expect(plan().pace(day3, 163), KhatmaPace.ahead);
      expect(plan().pace(day3, 142), KhatmaPace.onTrack);
      expect(plan().pace(day3, 150), KhatmaPace.onTrack);
      expect(plan().pace(day3, 141), KhatmaPace.behind);
      expect(plan().paceDeltaPages(day3, 130), -12);
      expect(plan().pace(day3, 604), KhatmaPace.finished);
    });

    test('بلا تاريخ بدء لا إيقاع مخترع', () {
      const noStart = KhatmaPlan();
      expect(noStart.pace(DateTime(2026, 12, 13), 50), KhatmaPace.notStarted);
      expect(noStart.plannedFinishDate, isNull);
    });

    test('تاريخ الإتمام المخطط من البدء وخط الأساس', () {
      // متبقٍ عند البدء 504 صفحات بمعدل 21 = 24 يومًا بالضبط.
      expect(plan().plannedFinishDate, DateTime(2026, 12, 24));
    });

    test('تغيير الهدف يعيد البدء من تقدم اليوم ويحتفظ بالسجل', () {
      final old = KhatmaPlan(
        goalDays: 30,
        startDate: start,
        baselinePages: 0,
        dailyLog: const {'2026-12-12': 21},
      );
      final next = old.restarted(
        mode: KhatmaPlanMode.pagesPerDay,
        goalDays: 30,
        customPagesPerDay: 10,
        today: DateTime(2026, 12, 13),
        donePages: 200,
      );
      expect(next.pagesPerDay, 10);
      expect(next.baselinePages, 200);
      expect(next.startDate, DateTime(2026, 12, 13));
      expect(next.dailyLog, {'2026-12-12': 21});
      expect(next.pace(DateTime(2026, 12, 13), 200), KhatmaPace.onTrack);
    });
  });

  group('السجل اليومي والسلسلة', () {
    final today = DateTime(2026, 12, 13);

    test('سلسلة تنتهي اليوم', () {
      const plan = KhatmaPlan(dailyLog: {
        '2026-12-11': 5,
        '2026-12-12': 5,
        '2026-12-13': 3,
      });
      expect(plan.streak(today), 3);
    });

    test('عدم قراءة اليوم بعد لا يكسر سلسلة أمس', () {
      const plan = KhatmaPlan(dailyLog: {
        '2026-12-11': 5,
        '2026-12-12': 5,
      });
      expect(plan.streak(today), 2);
    });

    test('فجوة تكسر السلسلة، ولا سجل يعني صفر', () {
      const plan = KhatmaPlan(dailyLog: {
        '2026-12-10': 5,
        '2026-12-12': 5,
        '2026-12-13': 5,
      });
      expect(plan.streak(today), 2);
      expect(const KhatmaPlan().streak(today), 0);
    });

    test('ورد اليوم المتبقي لا ينقص عن صفر', () {
      const plan = KhatmaPlan(
        customPagesPerDay: 10,
        mode: KhatmaPlanMode.pagesPerDay,
        dailyLog: {'2026-12-13': 14},
      );
      expect(plan.pagesOn(today), 14);
      expect(plan.todayRemaining(today), 0);
    });

    test('تسجيل وإلغاء لا يصنعان قيمًا سالبة والسجل يُقصّ', () {
      var plan = const KhatmaPlan(dailyLog: {'2025-01-01': 9});
      plan = plan.withRecordedDelta(today, 1);
      expect(plan.pagesOn(today), 1);
      expect(plan.dailyLog.containsKey('2025-01-01'), isFalse);
      plan = plan.withRecordedDelta(today, -1);
      expect(plan.pagesOn(today), 0);
      plan = plan.withRecordedDelta(today, -1);
      expect(plan.pagesOn(today), 0);
      expect(plan.dailyLog, isEmpty);
    });
  });

  group('التخزين والترحيل', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('ترحيل هدف الأيام القديم عند غياب الخطة', () async {
      SharedPreferences.setMockInitialValues({'khatmah_goal_days': 60});
      final prefs = await SharedPreferences.getInstance();
      final plan = KhatmaPlanStore.load(prefs);
      expect(plan.goalDays, 60);
      expect(plan.pagesPerDay, 11);
      expect(plan.startDate, isNull);
    });

    test('حفظ وقراءة كاملان، وهدف الأيام القديم يبقى محدّثًا', () async {
      final prefs = await SharedPreferences.getInstance();
      final plan = KhatmaPlan(
        mode: KhatmaPlanMode.pagesPerDay,
        customPagesPerDay: 10,
        startDate: DateTime(2026, 12, 1),
        baselinePages: 40,
        dailyLog: const {'2026-12-13': 7},
      );
      await KhatmaPlanStore.save(prefs, plan);
      final loaded = KhatmaPlanStore.load(prefs);
      expect(loaded.mode, KhatmaPlanMode.pagesPerDay);
      expect(loaded.customPagesPerDay, 10);
      expect(loaded.startDate, DateTime(2026, 12, 1));
      expect(loaded.baselinePages, 40);
      expect(loaded.dailyLog, {'2026-12-13': 7});
      expect(prefs.getInt('khatmah_goal_days'), 61);
    });

    test('JSON فاسد أو مفاتيح تواريخ فاسدة لا تكسر القراءة', () {
      expect(KhatmaPlan.decode('مش json', legacyGoalDays: 15).goalDays, 15);
      expect(KhatmaPlan.decode('[1,2]').goalDays, 30);
      final plan = KhatmaPlan.decode(
        '{"mode":"pagesPerDay","customPagesPerDay":99999,'
        '"startDate":"2026-13-40","baselinePages":-4,'
        '"dailyLog":{"2026-12-13":3,"2026-02-30":9,"x":1}}',
      );
      expect(plan.customPagesPerDay, kMushafTotalPages);
      expect(plan.startDate, isNull);
      expect(plan.baselinePages, 0);
      expect(plan.dailyLog, {'2026-12-13': 3});
    });

    test('أول صفحة متمة تبدأ الخطة من تقدم ما قبلها', () async {
      SharedPreferences.setMockInitialValues({'khatmah_goal_days': 90});
      final prefs = await SharedPreferences.getInstance();
      final plan = await KhatmaPlanStore.recordPageDelta(
        prefs,
        delta: 1,
        donePagesBefore: 120,
        now: DateTime(2026, 12, 13),
      );
      expect(plan.goalDays, 90);
      expect(plan.startDate, DateTime(2026, 12, 13));
      expect(plan.baselinePages, 120);
      expect(plan.pagesOn(DateTime(2026, 12, 13)), 1);
      // الصفحة الثانية لا تعيد بدء الخطة.
      final again = await KhatmaPlanStore.recordPageDelta(
        prefs,
        delta: 1,
        donePagesBefore: 121,
        now: DateTime(2026, 12, 13),
      );
      expect(again.baselinePages, 120);
      expect(again.pagesOn(DateTime(2026, 12, 13)), 2);
    });

    test('مفتاح الخطة يدخل النسخة الاحتياطية (تقدم مستخدم لا سر)', () async {
      final prefs = await SharedPreferences.getInstance();
      await KhatmaPlanStore.save(prefs, const KhatmaPlan(goalDays: 60));
      expect(isBackupSecretKey(KhatmaPlanStore.storageKey), isFalse);
      final snap = backupSnapshotPrefs(prefs);
      expect(snap[KhatmaPlanStore.storageKey], isA<String>());
      // والاسترجاع يعيدها كما هي.
      SharedPreferences.setMockInitialValues({});
      final restored = await SharedPreferences.getInstance();
      await restoreBackupPrefs(restored, snap);
      expect(KhatmaPlanStore.load(restored).goalDays, 60);
    });
  });

  group('الشاشة', () {
    setUpAll(loadFonts);
    setUp(seedPreferences);

    Widget app(Locale locale) => MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: locale,
          supportedLocales: LocaleController.supported,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: KhatmaPlanScreen(onOpenPage: (_) async {}),
        );

    Future<void> pump(WidgetTester t, Locale locale) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(locale));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('عربي: تقدم وورد وخطة 90 يومًا قابلة للاختيار', (t) async {
      SharedPreferences.setMockInitialValues({
        'quran_completed_pages': [for (var p = 1; p <= 21; p++) '$p'],
        'khatmah_goal_days': 30,
      });
      await pump(t, LocaleController.arabic);
      expect(find.text('ختمة القرآن'), findsWidgets);
      expect(find.text('ورد اليوم'), findsOneWidget);
      expect(find.text('من صفحة 22 إلى 42'), findsOneWidget);
      expect(find.text('ابدأ ورد اليوم (ص 22)'), findsOneWidget);
      expect(t.takeException(), isNull);

      await t.ensureVisible(find.text('90 يوم'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('90 يوم'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('7 صفحة يوميًا'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(KhatmaPlanStore.load(prefs).goalDays, 90);
      expect(KhatmaPlanStore.load(prefs).baselinePages, 21);
      await unmountScreen(t);
    });

    testWidgets('إنجليزي: نفس الشاشة مترجمة ووضع الصفحات اليومية', (t) async {
      SharedPreferences.setMockInitialValues({
        'quran_completed_pages': <String>[],
      });
      await pump(t, LocaleController.english);
      expect(find.text('Quran Khatma'), findsWidgets);
      expect(find.text("Today's wird"), findsOneWidget);
      expect(find.text('From page 1 to 21'), findsOneWidget);
      await t.ensureVisible(find.text('By pages per day'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('By pages per day'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('20 pp./day'), findsOneWidget);
      expect(find.textContaining('20 pages a day'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
