import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/app_routes.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/more/utilities/quick_utilities.dart';

/// غياب المحذوفات من إعادة بناء «المزيد»: لا مدخل في السجل، ولا
/// مفتاح يسافر في النسخة الاحتياطية بأي اتجاه، ولا زرع من نسخة
/// عتيقة، ولا وجهة إشعار لميزة محذوفة.
void main() {
  const removedIds = [
    // إسلاميات مكررة من رفيق
    'adhkar',
    'tasbih',
    'qibla',
    'quran',
    'calendar',
    'ramadan',
    // محذوفات صريحة
    'habits',
    'units',
    'coords',
    'utm',
    'bearing',
    'polygon_area',
    'leveling',
    'scale',
    'zakat',
    'expenses',
    'medications',
    'voice_studio',
    'ringtone_maker',
    'private_album',
    'compare_cull',
    'document_scanner',
    'share_inbox',
    'dashboard',
    'qr-reader',
    // نسبة مئوية وفرق تواريخ (حُذفتا من اللوحة الحية)
    'percent',
    'date_diff',
    // مداخل مكررة لأركان باقية في أقسامها (الميزة نفسها باقية)
    'collage',
    'library_radio',
    'long_shelf',
    'practice_studio',
    'transcript_desk',
    'error_log',
    'report_problem',
  ];

  test(
    'السجل للباقي فقط: منبّه/ملاحظات/خزنة/أدوات/نسخ/مطوّر (صدقة في رفيق)',
    () {
      // ركن الطلاب وواحة التركيز ومنشئ QR حُذفت نهائيًا بأمر أحمد.
      expect(MoreRegistry.all.map((t) => t.id), [
        'alarm',
        'notes',
        'vault',
        'age',
        'password',
        'backup',
        'developer',
      ]);
      for (final id in ['student_hub', 'focus', 'qr']) {
        expect(MoreRegistry.byId(id), isNull, reason: id);
      }
      expect(MoreRegistry.smallTools.map((t) => t.id), ['age', 'password']);
      // محلل النصوص محذوف نهائيًا، والملاحظات السريعة مكانه.
      expect(MoreRegistry.byId('text'), isNull);
      for (final id in removedIds) {
        expect(MoreRegistry.byId(id), isNull, reason: id);
      }
      // الأداتان الصغيرتان فقط بأيقونات موحّدة الأسلوب؛ صدقة
      // والملاحظات كارتان عاديان في السجل لا داخل ورقة الأدوات.
      expect(MoreRegistry.smallTools.map((t) => t.icon).toSet(), {
        QuickUtilitiesSheet.ageIcon,
        QuickUtilitiesSheet.passwordIcon,
      });
    },
  );

  const blockedKeys = [
    // خزنة قديمة وجديدة
    'thalab_vault_notes_json',
    'thalab_time_capsules_json',
    'thalab_vault_dek_v1',
    'vault_kek_bundle_v1',
    'vault_pin_hash_v2',
    'vault_screen_secure',
    'vault2_index_v1',
    'vault2_kek_bundle_v1',
    'vault2_pin_hash',
    'vault2_biometric',
    'vault2_legacy_migrated',
    // GIS/مساحة/ميزانية/زكاة
    'gis_projects_v1',
    'zakat_history_v1',
    'zakat_gold_price_24',
    'zakat_silver_price',
    // مصروفات وأدوية
    'expenses_v1',
    'expenses_backup_optin',
    'expenses_remind_month_end',
    'medications_v1',
    'medication_log_v1',
    'medications_backup_optin',
    'medications_hide_name_notif',
    // عادات ومفضلة/أخيرة/لوحتي
    'thalab_habits_v2_json',
    'thalab_habit_history_json',
    'thalab_habits_date',
    'thalab_lifetime_habits',
    'daily_habits_goal',
    'thalab_fav_tools',
    'thalab_recent_tools',
    'dashboard_tile_order_v1',
    // استوديو صوت/نغمات/ألبوم خاص/ماسح/وارد
    'audio_ringtone_history_v1',
    'gallery_private_ids_v1',
    'gallery_private_album_ids_v1',
    'scanner_documents_v1',
    'share_inbox_v1',
    // ركن الطلاب وواحة التركيز ومنشئ QR المحذوفة نهائيًا:
    // مفاتيحها القديمة على الجهاز لا تسافر ولا تُزرع.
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
    // تركيز موسيقى/أصوات تركيز (أي مفتاح مستقبلي بهذا الشكل)
    'focus_ambient_sound',
    'ambient_sound_v1',
    'music_focus_mode',
    // حاسبة النسبة المحذوفة: لم تحفظ مفاتيح، وأي اسم لها محجوب
    'percent_history_v1',
    'quick_percent_last',
    'percent_mode',
    // تحديث محلي لا يسافر
    'update_last_check_v1',
    'update_latest_v1',
    'update_dismissed_v1',
    'update_check_enabled_v1',
    'last_seen_version',
    // مجهول مستقبلي: قائمة السماح تحجبه افتراضيًا
    'some_future_secret_key',
  ];

  test('مفاتيح المحذوفات محجوبة من النسخة في الاتجاهين', () async {
    for (final key in blockedKeys) {
      expect(isBackupSecretKey(key), isTrue, reason: key);
      expect(isBackupAllowedKey(key), isFalse, reason: key);
    }
    SharedPreferences.setMockInitialValues(<String, Object>{
      for (final key in blockedKeys) key: 'x',
      'user_name': 'أحمد',
      'prayer_muezzin_fajr': 'default',
      'audio_library_radio_stations_v1': '[]',
      'audio_long_shelf_v1': '[]',
    });
    final prefs = await SharedPreferences.getInstance();
    final snap = backupSnapshotPrefs(prefs);
    for (final key in blockedKeys) {
      expect(snap.containsKey(key), isFalse, reason: key);
    }
    expect(snap['user_name'], 'أحمد');
    expect(snap['prayer_muezzin_fajr'], 'default');
    expect(snap['audio_library_radio_stations_v1'], '[]');
    expect(snap['audio_long_shelf_v1'], '[]');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final restored = await SharedPreferences.getInstance();
    final applied = await restoreBackupPrefs(restored, <String, dynamic>{
      for (final key in blockedKeys) key: 'planted',
      'user_name': 'أحمد',
    });
    expect(applied, 1);
    for (final key in blockedKeys) {
      expect(restored.containsKey(key), isFalse, reason: key);
    }
  });

  test('قيم مستعادة محصورة وأنواع خاطئة تُسقَط لا تسمّم', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await restoreBackupPrefs(prefs, <String, dynamic>{
      // مفاتيح التركيز المحذوفة تُسقَط لا تُحصر وتُزرع.
      'daily_focus_goal_min': -50,
      'adhan_volume_pct': 150,
      'hijri_day_offset': 9,
      'quran_last_page': 9999,
      'pomodoro_count': -3,
      'notif_morning_hour': 25,
      'prayer_offset_fajr': 'not-a-number',
      'notif_master_enabled': 'yes',
      'saved_lat': 30.04444,
      // بلا saved_lng: نصف زوج موقع لا يُقبل
    });
    expect(prefs.containsKey('daily_focus_goal_min'), isFalse);
    expect(prefs.getInt('adhan_volume_pct'), 100);
    expect(prefs.getInt('hijri_day_offset'), 2);
    expect(prefs.getInt('quran_last_page'), 604);
    expect(prefs.containsKey('pomodoro_count'), isFalse);
    expect(prefs.getInt('notif_morning_hour'), 23);
    expect(prefs.containsKey('prayer_offset_fajr'), isFalse);
    expect(prefs.containsKey('notif_master_enabled'), isFalse);
    expect(prefs.containsKey('saved_lat'), isFalse);
  });

  test('استيراد نسخة عتيقة لا يزرع خزنة صريحة ولا عادات ولا مفضلة', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final old = jsonEncode({
      'app': 'Thalab Super App',
      'version': 3,
      'profile': {'userName': 'أحمد', 'dailyFocusGoalMinutes': 99999},
      // حقول الطلاب/التركيز في نسخة عتيقة تُتجاهل ولا تُزرع.
      'stats': {'pomodoroCount': 7, 'totalFocusMinutes': 175},
      'subjects': [
        {'name': 'رياضيات', 'target': 10, 'doneMinutes': 60},
      ],
      'schedule': {
        'sat': ['مذاكرة'],
      },
      'habits': [
        {'title': 'قراءة', 'done': true},
      ],
      'habitHistory': {'2026-12-01': 3},
      'favoriteTools': ['zakat'],
      'notes': [
        {'title': 'سر', 'body': 'plaintext'},
      ],
      'timeCapsules': [
        {'title': 'كبسولة', 'body': 'plaintext'},
      ],
      'prefs': {
        'thalab_vault_notes_json': 'plaintext-notes',
        'expenses_v1': 'planted',
        'update_dismissed_v1': '9.9.9',
        'user_name': 'أحمد',
      },
    });
    final result = await ThalabHubService.instance.importBackup(old);
    expect(result, BackupImportResult.success);
    expect(prefs.getString('user_name'), 'أحمد');
    expect(prefs.containsKey('daily_focus_goal_min'), isFalse);
    expect(prefs.containsKey('pomodoro_count'), isFalse);
    expect(prefs.containsKey('total_focus_minutes'), isFalse);
    expect(prefs.containsKey('student_subjects_json'), isFalse);
    expect(prefs.containsKey('student_schedule_json'), isFalse);
    for (final key in [
      'thalab_habits_v2_json',
      'thalab_habit_history_json',
      'thalab_fav_tools',
      'thalab_vault_notes_json',
      'thalab_time_capsules_json',
      'expenses_v1',
      'update_dismissed_v1',
    ]) {
      expect(prefs.containsKey(key), isFalse, reason: key);
    }
  });

  test('تصدير جديد بلا حقول محذوفات', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_name': 'أحمد',
      'thalab_habits_v2_json': '[{"title":"قراءة"}]',
      'expenses_v1': 'secret',
      'vault2_index_v1': 'secret',
      'student_subjects_json': '[]',
      'focus_history_v1_json': '{}',
      'qr_history_v1': '[]',
      'pomodoro_count': 7,
    });
    final json = await ThalabHubService.instance.exportBackupJson();
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded.containsKey('habits'), isFalse);
    expect(decoded.containsKey('habitHistory'), isFalse);
    expect(decoded.containsKey('favoriteTools'), isFalse);
    expect(decoded.containsKey('stats'), isFalse);
    expect(decoded.containsKey('subjects'), isFalse);
    expect(decoded.containsKey('schedule'), isFalse);
    expect(
      (decoded['profile'] as Map).containsKey('dailyFocusGoalMinutes'),
      isFalse,
    );
    expect(json.contains('student_subjects_json'), isFalse);
    expect(json.contains('focus_history_v1_json'), isFalse);
    expect(json.contains('qr_history_v1'), isFalse);
    expect(json.contains('pomodoro_count'), isFalse);
    expect(json.contains('expenses_v1'), isFalse);
    expect(json.contains('vault2_index_v1'), isFalse);
    expect(json.contains('thalab_habits_v2_json'), isFalse);
  });

  test('لا وجهة إشعار لمحذوف ولا مسار عادات', () {
    expect(RafiqNotificationsService.payloadForId(2000), 'rafiqi');
    expect(RafiqNotificationsService.payloadForId(2599), 'rafiqi');
    expect(RafiqNotificationsService.payloadForId(2600), 'rafiqi');
    expect(RafiqNotificationsService.payloadForId(2699), 'rafiqi');
    // الصلاة والأذكار كما هي.
    expect(RafiqNotificationsService.payloadForId(100), 'prayer');
    expect(RafiqNotificationsService.payloadForId(501), 'adhkar:sabah');
    expect(RafiqNotificationsService.payloadForId(508), 'sadaqah');
    expect(AppRoute.values.map((r) => r.name), isNot(contains('habits')));
    expect(AppRoute.values.map((r) => r.name), isNot(contains('pomodoro')));
    expect(AppRoute.values.map((r) => r.name), isNot(contains('studentHub')));
    // إشعار تركيز قديم (3900/3901) لا وجهة له بعد الحذف.
    expect(RafiqNotificationsService.payloadForId(3900), 'rafiqi');
    expect(RafiqNotificationsService.payloadForId(3901), 'rafiqi');
  });
}
