import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/features/more/focus/focus_stats.dart';

void main() {
  group('سجل التركيز اليومي', () {
    test('فكّ آمن: تلف وقيم سالبة وأيام غير حقيقية لا توقّع الشاشة', () {
      expect(decodeFocusHistory(null), isEmpty);
      expect(decodeFocusHistory(''), isEmpty);
      expect(decodeFocusHistory('مش json'), isEmpty);
      expect(decodeFocusHistory('[1,2]'), isEmpty);
      final h = decodeFocusHistory(
        '{"2026-12-13":{"m":50,"s":2},"2026-02-31":{"m":9,"s":1},'
        '"2026-12-12":{"m":-5,"s":-1},"x":{"m":1},"2026-12-11":7}',
      );
      expect(h.keys, unorderedEquals(['2026-12-13', '2026-12-12']));
      expect(h['2026-12-13']!.minutes, 50);
      expect(h['2026-12-13']!.sessions, 2);
      expect(h['2026-12-12']!.minutes, 0);
    });

    test('تسجيل يراكم في اليوم نفسه ويقصّ ما هو أقدم من سنة', () {
      var h = <String, FocusDay>{
        '2025-01-01': const FocusDay(minutes: 25, sessions: 1),
      };
      h = recordFocusSession(h, at: DateTime(2026, 12, 13, 10), minutes: 25);
      h = recordFocusSession(h, at: DateTime(2026, 12, 13, 12), minutes: 45);
      expect(h['2026-12-13']!.minutes, 70);
      expect(h['2026-12-13']!.sessions, 2);
      expect(h.containsKey('2025-01-01'), isFalse);
    });

    test('آخر 7 أيام آمنة عبر حدود الشهر والسنة وDST', () {
      // عبور سنة: 2026-01-02 ← الأيام تبدأ 2025-12-27
      final days = focusLastDays(const {}, DateTime(2026, 1, 2), 7);
      expect(days.first.key, DateTime(2025, 12, 27));
      expect(days.last.key, DateTime(2026, 1, 2));
      // كل يوم منتصف ليل تقويمي مهما كانت منطقة DST
      for (final d in days) {
        expect(d.key.hour, 0);
        expect(d.key.minute, 0);
      }
      // سنة كبيسة: 2024-03-01 ← 2024-02-29 موجود
      final leap = focusLastDays(const {}, DateTime(2024, 3, 1), 3);
      expect(leap[1].key, DateTime(2024, 2, 29));
    });

    test('أسبوع وأفضل يوم وأيام نشطة', () {
      final today = DateTime(2026, 12, 13);
      final h = {
        '2026-12-13': const FocusDay(minutes: 50, sessions: 2),
        '2026-12-10': const FocusDay(minutes: 90, sessions: 3),
        '2026-12-01': const FocusDay(minutes: 200, sessions: 8),
      };
      expect(focusMinutesLastDays(h, today, 7), 140);
      expect(focusSessionsLastDays(h, today, 7), 5);
      expect(focusBestDayMinutes(h), 200);
      expect(focusActiveDays(h), 3);
    });

    test('سلسلة حالية: اليوم أو أمس مرساة، وفجوة تكسرها', () {
      final today = DateTime(2026, 12, 13);
      FocusDay d(int m) => FocusDay(minutes: m, sessions: 1);
      // اليوم لم يبدأ بعد: سلسلة أمس ما زالت حية
      expect(
        focusCurrentStreak({
          '2026-12-12': d(25),
          '2026-12-11': d(25),
          '2026-12-10': d(25),
        }, today),
        3,
      );
      // اليوم نشط وفجوة قبل أمس
      expect(
        focusCurrentStreak({
          '2026-12-13': d(25),
          '2026-12-12': d(25),
          '2026-12-09': d(25),
        }, today),
        2,
      );
      // لا اليوم ولا أمس
      expect(focusCurrentStreak({'2026-12-10': d(25)}, today), 0);
      expect(focusCurrentStreak(const {}, today), 0);
      // عبور شهر في السلسلة
      expect(
        focusCurrentStreak({
          '2026-12-01': d(25),
          '2026-11-30': d(25),
          '2026-11-29': d(25),
        }, DateTime(2026, 12, 1)),
        3,
      );
    });

    test('أطول سلسلة في السجل', () {
      FocusDay d() => const FocusDay(minutes: 25, sessions: 1);
      expect(
        focusLongestStreak({
          '2026-12-01': d(),
          '2026-12-02': d(),
          '2026-12-04': d(),
          '2026-12-05': d(),
          '2026-12-06': d(),
          '2026-12-07': const FocusDay(),
        }),
        3,
      );
      expect(focusLongestStreak(const {}), 0);
    });
  });

  group('حساب المؤقت بالموعد النهائي', () {
    test('متبقي بتقريب لأعلى ويكتمل عند الصفر تمامًا', () {
      const start = 1000000;
      final deadline = start + 25 * 60 * 1000;
      expect(focusRemainingSeconds(deadline, start), 1500);
      expect(focusRemainingSeconds(deadline, start + 1), 1500);
      expect(focusRemainingSeconds(deadline, start + 1000), 1499);
      expect(focusRemainingSeconds(deadline, deadline - 1), 1);
      expect(focusRemainingSeconds(deadline, deadline), 0);
      expect(focusRemainingSeconds(deadline, deadline + 60000), 0);
    });

    test('خلفية طويلة لا تطيل الجلسة: الفرق من الموعد لا من التيكات', () {
      const start = 0;
      final deadline = start + 25 * 60 * 1000;
      // التطبيق عُلّق 20 دقيقة بلا أي tick
      expect(focusRemainingSeconds(deadline, 20 * 60 * 1000), 300);
    });

    test('إنهاء مبكر: دقائق كاملة فقط والعادة عند النصف', () {
      expect(focusElapsedWholeMinutes(1500, 1500), 0);
      expect(focusElapsedWholeMinutes(1500, 1441), 0);
      expect(focusElapsedWholeMinutes(1500, 1440), 1);
      expect(focusElapsedWholeMinutes(1500, 0), 25);
      expect(focusEarlyFinishCountsForHabit(1500, 751), isFalse);
      expect(focusEarlyFinishCountsForHabit(1500, 750), isTrue);
      expect(focusEarlyFinishCountsForHabit(0, 0), isFalse);
    });

    test('استراحة طويلة بعد كل 4 جلسات', () {
      expect(focusBreakMinutes(sessionsThisRun: 0, breakMin: 5), 5);
      expect(focusBreakMinutes(sessionsThisRun: 3, breakMin: 5), 5);
      expect(focusBreakMinutes(sessionsThisRun: 4, breakMin: 5), 15);
      expect(focusBreakMinutes(sessionsThisRun: 5, breakMin: 10), 10);
      expect(focusBreakMinutes(sessionsThisRun: 8, breakMin: 5), 15);
    });

    test('قرار الاستعادة بعد إغلاق التطبيق', () {
      FocusRestoreAction act({
        bool running = true,
        bool isWork = true,
        int deadline = 2000,
        int now = 1000,
      }) =>
          focusRestoreAction(
            hasState: true,
            running: running,
            isWork: isWork,
            deadlineMs: deadline,
            nowMs: now,
          );
      expect(
        focusRestoreAction(
          hasState: false,
          running: true,
          isWork: true,
          deadlineMs: 0,
          nowMs: 0,
        ),
        FocusRestoreAction.none,
      );
      expect(act(), FocusRestoreAction.resumeRunning);
      expect(act(running: false), FocusRestoreAction.resumePaused);
      expect(act(now: 2000), FocusRestoreAction.completeWork);
      expect(act(now: 99999), FocusRestoreAction.completeWork);
      expect(act(isWork: false, now: 99999), FocusRestoreAction.completeBreak);
    });
  });

  group('تكامل الخدمة والنسخة الاحتياطية', () {
    test('قرار النسخة: السجل يدخل وحالة المؤقت تُستثنى', () async {
      expect(isBackupSecretKey('focus_history_v1_json'), isFalse);
      expect(isBackupSecretKey('focus_timer_state_v1'), isTrue);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'focus_history_v1_json': '{"2026-12-13":{"m":50,"s":2}}',
        'focus_timer_state_v1': '{"running":true,"deadlineMs":123}',
      });
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      expect(snap.containsKey('focus_history_v1_json'), isTrue);
      expect(snap.containsKey('focus_timer_state_v1'), isFalse);
      // الاستيراد يرفض حالة المؤقت حتى لو وُجدت في ملف قديم
      await restoreBackupPrefs(prefs, {
        'focus_timer_state_v1': '{"running":true}',
        'focus_history_v1_json': '{"2026-12-12":{"m":25,"s":1}}',
      });
      expect(prefs.getString('focus_timer_state_v1'), contains('deadlineMs'));
      expect(prefs.getString('focus_history_v1_json'), contains('2026-12-12'));
    });

    test('إكمال جلسة: سجل يومي + عادة + مادة، وعبور منتصف الليل', () async {
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      SharedPreferences.setMockInitialValues(<String, Object>{
        // دقائق أمس ما زالت محفوظة بتاريخ أمس
        'thalab_focus_today_date': ThalabHubService.dayKey(yesterday),
        'thalab_focus_today_min': 50,
        'pomodoro_count': 2,
        'total_focus_minutes': 50,
        'thalab_habits_v2_json':
            '[{"title":"جلسة تركيز بومودورو","done":false,"route":"pomodoro"}]',
        'thalab_habits_date': ThalabHubService.dayKey(now),
        'student_subjects_json':
            '[{"name":"رياضيات","target":10,"done":0,"doneMinutes":30}]',
      });
      final hub = ThalabHubService.instance;
      await hub.init(force: true);
      expect(hub.focusTodayMinutes, 0); // أمس لا يُرحَّل لليوم
      expect(hub.focusHistory, isEmpty); // لا ماضٍ مخترع

      await hub.completeFocusSession(minutes: 25, linkedSubjectName: 'رياضيات');
      expect(hub.focusTodayMinutes, 25);
      expect(hub.pomodoroCount, 3);
      expect(hub.totalFocusMinutes, 75);
      expect(hub.focusSessionsToday, 1);
      expect(hub.focusWeekMinutes, 25);
      expect(hub.focusStreakDays, 1);
      expect(hub.focusHabitDoneToday, isTrue);
      expect(hub.subjects.first['doneMinutes'], 55);
      final prefs = await SharedPreferences.getInstance();
      expect(
        decodeFocusHistory(prefs.getString('focus_history_v1_json')).length,
        1,
      );

      // إنهاء مبكر قصير: دقائق تُحسب والعادة لا تتكرر ولا تُزرع
      await hub.completeFocusSession(minutes: 3, countsForHabit: false);
      expect(hub.focusTodayMinutes, 28);
      expect(hub.focusSessionsToday, 2);
    });

    test('جلسة انتهت أمس واكتُشفت اليوم تُسجل في يومها فقط', () async {
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1, 23, 59);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'thalab_habits_v2_json':
            '[{"title":"جلسة تركيز بومودورو","done":false,"route":"pomodoro"}]',
        'thalab_habits_date': ThalabHubService.dayKey(now),
      });
      final hub = ThalabHubService.instance;
      await hub.init(force: true);
      await hub.completeFocusSession(minutes: 25, at: yesterday);
      expect(hub.focusTodayMinutes, 0);
      expect(hub.focusSessionsToday, 0);
      expect(
        hub.focusHistory[ThalabHubService.dayKey(yesterday)]?.minutes,
        25,
      );
      expect(hub.focusHabitDoneToday, isFalse);
      expect(hub.totalFocusMinutes, 25);
    });

    test('بذر دقائق اليوم المعروفة بلا اختراع جلسات', () async {
      final now = DateTime.now();
      SharedPreferences.setMockInitialValues(<String, Object>{
        'thalab_focus_today_date': ThalabHubService.dayKey(now),
        'thalab_focus_today_min': 40,
        'pomodoro_count': 5,
        'total_focus_minutes': 125,
      });
      final hub = ThalabHubService.instance;
      await hub.init(force: true);
      expect(hub.focusWeekMinutes, 40);
      expect(hub.focusSessionsToday, 0);
      expect(hub.focusStreakDays, 1);
    });
  });
}
