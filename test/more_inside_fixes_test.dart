// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/more/academic/academic_hub.dart';
import 'package:thalab_app/features/more/academic/academic_logic.dart';
import 'package:thalab_app/features/more/focus/focus_dnd.dart';
import 'package:thalab_app/features/more/focus/focus_stats.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/features/more/focus/pomodoro_screen.dart';
import 'package:thalab_app/features/rafiq/sadaqah_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  group('ركن الطلاب: منطق إضافي', () {
    test('ترتيب المواد بفهارس أصلية مستقر', () {
      final subjects = [
        {'name': 'ب', 'target': 10, 'doneMinutes': 300},
        {'name': 'أ', 'target': 10, 'doneMinutes': 60},
        {'name': 'ج', 'target': 10, 'doneMinutes': 600},
      ];
      expect(sortSubjectIndexes(subjects, 0), [0, 1, 2]);
      expect(sortSubjectIndexes(subjects, 1), [1, 0, 2]);
      expect(sortSubjectIndexes(subjects, 2), [1, 0, 2]);
    });

    test('اسم مادة مكرر يُكتشف بلا حساسية حالة/مسافات', () {
      final subjects = [
        {'name': 'GIS', 'target': 10, 'doneMinutes': 0},
      ];
      expect(subjectNameTaken(subjects, ' gis '), isTrue);
      expect(subjectNameTaken(subjects, 'GIS', exceptIndex: 0), isFalse);
      expect(subjectNameTaken(subjects, 'مساحة'), isFalse);
    });

    test('نظرة الأسبوع: مهام وأيام فعلية فقط', () {
      final totals = weekTaskTotals({
        'sat': ['أ', 'ب'],
        'sun': <String>[],
        'mon': ['ج'],
      });
      expect(totals.tasks, 3);
      expect(totals.days, 2);
    });

    test('هدف GPA: مطلوب ممكن ومحقق ومستحيل وتالف', () {
      // سابق 60 ساعة بمعدل 3، فصل 15، هدف 3.2 ← يحتاج 4.0
      expect(
        requiredSemesterGpa(
          prevCredits: 60,
          prevGpa: 3,
          semesterCredits: 15,
          target: 3.2,
        ),
        closeTo(4.0, 1e-9),
      );
      // هدف منخفض: المطلوب سالب = محقق أصلًا
      expect(
        requiredSemesterGpa(
          prevCredits: 60,
          prevGpa: 3.5,
          semesterCredits: 15,
          target: 2.7,
        )!,
        lessThan(0),
      );
      // هدف عالٍ: فوق 4 = مستحيل هذا الفصل
      expect(
        requiredSemesterGpa(
          prevCredits: 60,
          prevGpa: 2.5,
          semesterCredits: 15,
          target: 3.5,
        )!,
        greaterThan(4),
      );
      expect(
        requiredSemesterGpa(
          prevCredits: 0,
          prevGpa: 3,
          semesterCredits: 15,
          target: 3.2,
        ),
        isNull,
      );
      expect(
        requiredSemesterGpa(
          prevCredits: 60,
          prevGpa: 3,
          semesterCredits: 15,
          target: 4.5,
        ),
        isNull,
      );
      expect(
        gpaTotalPoints([
          {'credits': 3, 'grade': 4.0},
          {'credits': 2, 'grade': 3.0},
        ]),
        18,
      );
    });

    test('بطاقات: تصفية وبحث وإضافة جماعية بلا تكرار داخلي', () {
      final cards = [
        {'front': 'ما GIS؟', 'back': 'نظم معلومات', 'known': true},
        {'front': 'مساحة', 'back': 'قياس الأرض', 'known': false},
      ];
      expect(filterFlashcardIndexes(cards, filter: 1), [0]);
      expect(filterFlashcardIndexes(cards, filter: 2), [1]);
      expect(filterFlashcardIndexes(cards, query: 'gis'), [0]);
      expect(filterFlashcardIndexes(cards, query: 'قياس'), [1]);

      final parsed = parseBulkFlashcards(
        'س1 | ج1\nسطر ناقص\n| بلا سؤال\nس2\tج2\nس1 | ج1\n\nس3 |',
      );
      expect(parsed.length, 2);
      expect(parsed.first, {'front': 'س1', 'back': 'ج1', 'known': false});
      expect(parsed.last['front'], 'س2');
    });

    test('مفاتيح تفضيل الطلاب الجديدة تدخل النسخة الاحتياطية', () {
      expect(isBackupAllowedKey('students_subject_sort'), isTrue);
      expect(isBackupAllowedKey('students_adjust_step_min'), isTrue);
      // حالة المؤقت الجاري تبقى محلية للجهاز كما كانت.
      expect(isBackupAllowedKey('focus_timer_state_v1'), isFalse);
    });
  });

  group('واحة التركيز: تخصيص وإحصاء', () {
    test('استراحة طويلة ودورة قابلتان للتخصيص والافتراضي كما كان', () {
      expect(
        focusBreakMinutes(sessionsThisRun: 4, breakMin: 5),
        focusLongBreakMinutes,
      );
      expect(
        focusBreakMinutes(
          sessionsThisRun: 3,
          breakMin: 5,
          longBreakMin: 30,
          sessionsPerCycle: 3,
        ),
        30,
      );
      expect(
        focusBreakMinutes(
          sessionsThisRun: 2,
          breakMin: 7,
          longBreakMin: 30,
          sessionsPerCycle: 3,
        ),
        7,
      );
      expect(focusIsLongBreakAfter(6, 3), isTrue);
      expect(focusIsLongBreakAfter(0, 3), isFalse);
    });

    test('إحصاءات من السجل الفعلي: متوسطات وهدف وفرق أسبوع', () {
      final today = DateTime(2026, 12, 17);
      final history = {
        '2026-12-17': const FocusDay(minutes: 90, sessions: 3),
        '2026-12-16': const FocusDay(minutes: 30, sessions: 1),
        '2026-12-10': const FocusDay(minutes: 60, sessions: 2),
        '2026-12-09': const FocusDay(minutes: 20, sessions: 1),
      };
      expect(focusActiveDaysLastDays(history, today, 7), 2);
      expect(
        focusAveragePerActiveDayLastDays(history, today, 7),
        closeTo(60, 1e-9),
      );
      expect(focusAveragePerActiveDayLastDays(const {}, today, 7), isNull);
      expect(focusGoalHitDaysLastDays(history, today, 7, 60), 1);
      // آخر 7: 120، السابق: 80 ← +40
      expect(focusWeekDeltaMinutes(history, today), 40);
      expect(focusAverageSessionMinutes(200, 8), 25);
      expect(focusAverageSessionMinutes(200, 0), isNull);
    });

    test('قناة DND باسمها الثابت وفلتر الأولوية', () {
      expect(FocusDnd.channelName, 'com.au7md.thalab_app/focus_dnd');
      expect(FocusDnd.filterPriority, 2);
      expect(FocusDndStatus.unavailable.granted, isFalse);
    });
  });

  group('عرض على مقاس هاتف', () {
    Future<void> pumpPhone(WidgetTester tester, Widget child) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: c!,
          ),
          home: child,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('تبويبات الطلاب الأربعة ظاهرة بلا قصّ أو تجاوز', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await pumpPhone(tester, const StudentHubScreen());
      final l10n = lookupAppLocalizations(const Locale('ar'));
      for (final label in [
        l10n.studentsTabGoals,
        l10n.studentsTabSchedule,
        l10n.studentsTabGpa,
        l10n.studentsTabCards,
      ]) {
        // «الأهداف» عنوان قسم داخل تبويبها أيضًا، فتظهر مرتين بصدق.
        expect(find.text(label), findsWidgets, reason: label);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('صدقة في رفيق: بذرة وازرع وسجل، وبلا عدّاد آمين', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SadaqahPrefs.streakDays: 2,
        SadaqahPrefs.totalDays: 5,
        SadaqahPrefs.lastDoneDate: sadaqahDayKey(
          DateTime.now().subtract(const Duration(days: 1)),
        ),
      });
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(appFor(const SadaqahScreen(), textScale: 1.3));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      final l10n = lookupAppLocalizations(const Locale('ar'));
      expect(find.text(l10n.sadaqahSeedTitle), findsOneWidget);
      expect(find.text(l10n.sadaqahWeekPath), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(l10n.sadaqahPlantFromRafiq),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(l10n.sadaqahPlantShareVerse), findsOneWidget);
      expect(find.text(l10n.sadaqahPlantDuaParents), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(l10n.sadaqahLogTitle),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      // عدّاد آمين وبطاقة الدعاء محذوفان نهائيًا من الركن.
      expect(find.text(l10n.developerDuaTitle), findsNothing);
      expect(find.textContaining('آمين'), findsNothing);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });

    testWidgets('واحة التركيز تُعرض بحلقة ووقت بلا تجاوز', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pumpPhone(tester, const PomodoroProScreen());
      expect(find.text('25:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
