// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/rafiq/sadaqah_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  test('مفاتيح الطلاب والتركيز وQR المحذوفة لا تدخل النسخة الاحتياطية', () {
    // حُذفت الأركان الثلاثة نهائيًا بأمر أحمد: مفاتيحها القديمة
    // تبقى على الجهاز ولا تسافر ولا تُزرع من نسخة عتيقة.
    for (final key in [
      'student_subjects_json',
      'student_schedule_json',
      'thalab_exams_json',
      'thalab_flashcards_json',
      'thalab_gpa_courses_v2',
      'thalab_gpa_prev_v1',
      'students_subject_sort',
      'students_adjust_step_min',
      'daily_focus_goal_min',
      'pomodoro_count',
      'total_focus_minutes',
      'thalab_focus_today_date',
      'thalab_focus_today_min',
      'focus_history_v1_json',
      'focus_timer_state_v1',
      'qr_history_v1',
    ]) {
      expect(isBackupAllowedKey(key), isFalse, reason: key);
      expect(isBackupSecretKey(key), isTrue, reason: key);
    }
  });

  group('عرض على مقاس هاتف', () {
    testWidgets('صدقة في رفيق: بذرة ونية وسجل بلا زر ازرع أو عدّاد آمين', (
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
        find.text(l10n.moreSadaqahIntentionTitle),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('ازرع من داخل رفيق'), findsNothing);
      // حقل النية وحده مبني هنا؛ بطاقة تصفح الصدقات آخر
      // الشاشة فلا تُبنى كسولًا قبل الوصول إليها.
      expect(find.byType(TextField), findsOneWidget);
      expect(sadaqahIdeas(l10n), hasLength(sadaqahIdeaCount));
      expect(sadaqahIdeas(l10n).toSet(), hasLength(sadaqahIdeaCount));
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
  });
}
