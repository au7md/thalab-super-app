import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/backup_prefs.dart';

void main() {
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

  test('مفاتيح الإذاعة والصدقة المحذوفتين لا تدخل النسخة الاحتياطية', () {
    // حُذف الركنان نهائيًا: مفاتيحهما القديمة تبقى على الجهاز
    // ولا تسافر ولا تُزرع من نسخة عتيقة.
    for (final key in [
      'more_sadaqah_intention',
      'more_sadaqah_last_done_date',
      'more_sadaqah_done_log',
      'more_sadaqah_selected_idea',
      'more_sadaqah_selected_day',
      'more_sadaqah_reminder_enabled',
      'more_sadaqah_streak_days',
      'more_sadaqah_total_days',
      'more_sadaqah_reminder_hour',
      'more_sadaqah_reminder_minute',
      'religious_radio_favorites_v1',
      'religious_radio_recent_v1',
      'religious_radio_catalog_cache_v1',
      'religious_radio_reminders_v1',
    ]) {
      expect(isBackupAllowedKey(key), isFalse, reason: key);
      expect(isBackupSecretKey(key), isTrue, reason: key);
    }
  });
}
