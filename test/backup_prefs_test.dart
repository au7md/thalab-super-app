import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';

void main() {
  test('المفاتيح السرّية ومفاتيح الخزنة مستثناة', () {
    expect(isBackupSecretKey('vault_pin_hash_v2'), isTrue);
    expect(isBackupSecretKey('vault2_dek_wrapped'), isTrue);
    expect(isBackupSecretKey('vault_biometric_enabled'), isTrue);
    expect(isBackupSecretKey('pin_salt'), isTrue);
    expect(isBackupSecretKey('some_token'), isTrue);
    // محتوى الخزنة القديمة: أسماؤه مش بتبدأ بـvault وكانت بتفلت
    expect(isBackupSecretKey('thalab_time_capsules_json'), isTrue);
    expect(isBackupSecretKey('thalab_vault_notes_json'), isTrue);
    expect(isBackupSecretKey('thalab_vault_dek_v1'), isTrue);
    // مفاتيح محلية للجهاز: سجل أخطاء ومسار ملف، لا مكان لها في نسخة نصية
    expect(isBackupSecretKey('error_log_v1'), isTrue);
    expect(isBackupSecretKey('notif_last_error'), isTrue);
    expect(isBackupSecretKey('last_audio_path'), isTrue);
    // علَم طلب إذن المنبهات الدقيقة حالة جهاز: استرجاعه على جهاز جديد
    // كان سيكتم طلب الإذن هناك.
    expect(isBackupSecretKey('exact_alarm_asked_v1'), isTrue);
    // إعدادات الأذان نفسها تفضيلات مستخدم وتدخل النسخة عمدًا.
    // الفجر بلا تنبيه قبل (قرار أحمد): مفتاحه محجوب عن النسخة
    // حتى لا تعيده نسخة قديمة، وقبل باقي الصلوات يسافر عاديًا.
    expect(isBackupSecretKey('prayer_notif_fajr_before'), isTrue);
    expect(isBackupSecretKey('prayer_notif_dhuhr_before'), isFalse);
    expect(isBackupSecretKey('prayer_notif_fajr_after'), isFalse);
    expect(isBackupSecretKey('adhan_follow_ringer'), isFalse);
    // قناة صوت الأذان وقفل الصوت بزرار الصوت يسافران في النسخة.
    expect(isBackupSecretKey('adhan_media_channel'), isFalse);
    expect(isBackupSecretKey('adhan_volume_key_stop'), isFalse);
    // M-01: المفتاح العام القديم بلا واجهة أُزيل جذريًا، فهو
    // محجوب عن النسخة كالمحذوفات حتى لا يعيد تسميم جهاز سليم.
    expect(isBackupSecretKey('notif_master_enabled'), isTrue);
    // وسوم المعرض: معرّفات MediaStore جهازية ونص حر قد يكون حساسًا —
    // قرار الاستبعاد موثّق في gallery_organize.dart
    expect(isBackupSecretKey('gallery_asset_tags_json'), isTrue);
    // قائمة سماح: الباقي يعدّي والمحذوف/المجهول محجوب.
    expect(isBackupSecretKey('thalab_habits_v2_json'), isTrue);
    expect(isBackupSecretKey('thalab_habit_history_json'), isTrue);
    expect(isBackupSecretKey('thalab_exams_json'), isTrue);
    expect(isBackupSecretKey('some_future_key'), isTrue);
    expect(isBackupSecretKey('prayer_muezzin_fajr'), isFalse);
    expect(isBackupSecretKey('prayer_method_override'), isFalse);
    expect(isBackupSecretKey('saved_lat'), isFalse);
    expect(isBackupSecretKey('quran_last_page'), isFalse);
    // خط التطبيق المختار تفضيل مظهر يسافر في النسخة، ومفتاح
    // إظهار رقم صفحة المصحف ميت (لا قارئ له) فمحجوب كالمجهول.
    expect(isBackupSecretKey('app_font_family'), isFalse);
    expect(isBackupSecretKey('mushaf_show_page_number'), isTrue);
    // الختمة وعلامات الآيات عادت جزءًا من المصحف: بياناتها تدخل النسخة.
    for (final key in [
      'quran_verse_marks_json',
      'khatma_plan_v1',
      'khatmah_goal_days',
      'khatmah_pages_read',
      'quran_completed_pages',
      'quran_recent_activities_v1',
    ]) {
      expect(isBackupSecretKey(key), isFalse, reason: key);
    }
    // مفاتيح أركان رفيق المحذوفة نهائيًا: لا تخرج في نسخة ولا
    // تُزرع من نسخة قديمة (backup_prefs.dart).
    for (final key in [
      'hifz_plan_v1',
      'hijri_personal_events_v1',
      'prayer_journal_v1',
      'travel_trips_v1',
      'dua_journal_v1',
      'verse_card_theme',
      'user_bio',
      // ألبومات ذكية وقصصي المحذوفتان نهائيًا من المعرض.
      'gallery_smart_albums_v1',
      'gallery_photo_stories_v1',
    ]) {
      expect(isBackupSecretKey(key), isTrue, reason: key);
    }
  });

  test('التصدير بياخد كل الإعدادات ويسيب الأسرار', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_muezzin_fajr': 'user_123_1',
      'prayer_method_override': 'ummalqura',
      'prayer_offset_fajr': 3,
      'saved_lat': 30.0444,
      'saved_lng': 31.2357,
      'notif_master_enabled': false,
      'quran_bookmarks': <String>['2:255', '18:10'],
      'vault_pin_hash_v2': 'deadbeef',
      'vault2_dek_wrapped': 'cipher',
      'thalab_time_capsules_json': 'encrypted-capsules',
      'thalab_vault_notes_json': 'encrypted-notes',
      'thalab_habits_v2_json': '[{"name":"قراءة"}]',
      'error_log_v1': '[{"msg":"boom"}]',
      'notif_last_error': '[2026-01-01] adhan: failed',
      'last_audio_path': '/storage/emulated/0/Music/track.mp3',
      'exact_alarm_asked_v1': true,
      'gallery_asset_tags_json': '{"42":["عائلة"]}',
      'gallery_smart_albums_v1': '[{"name":"سفر"}]',
      'gallery_photo_stories_v1': '[{"name":"ذكرى"}]',
    });
    final prefs = await SharedPreferences.getInstance();
    final snap = backupSnapshotPrefs(prefs);
    expect(snap['prayer_muezzin_fajr'], 'user_123_1');
    expect(snap['prayer_method_override'], 'ummalqura');
    expect(snap['prayer_offset_fajr'], 3);
    // إحداثيات الموقع تُدوَّر لثلاث خانات في النسخة (خصوصية GPS)
    expect(snap['saved_lat'], closeTo(30.044, 0.0001));
    expect(snap.containsKey('notif_master_enabled'), isFalse);
    expect(snap['quran_bookmarks'], ['2:255', '18:10']);
    expect(snap.containsKey('vault_pin_hash_v2'), isFalse);
    expect(snap.containsKey('vault2_dek_wrapped'), isFalse);
    expect(snap.containsKey('thalab_time_capsules_json'), isFalse);
    expect(snap.containsKey('thalab_vault_notes_json'), isFalse);
    // مفاتيح العادات المحذوفة لا تتصدّر.
    expect(snap.containsKey('thalab_habits_v2_json'), isFalse);
    // مفاتيح محلية للجهاز لا تتصدّر
    expect(snap.containsKey('error_log_v1'), isFalse);
    expect(snap.containsKey('notif_last_error'), isFalse);
    expect(snap.containsKey('last_audio_path'), isFalse);
    expect(snap.containsKey('exact_alarm_asked_v1'), isFalse);
    expect(snap.containsKey('gallery_asset_tags_json'), isFalse);
    // مفاتيح ركنين محذوفين لا تخرج في نسخة جديدة.
    expect(snap.containsKey('gallery_smart_albums_v1'), isFalse);
    expect(snap.containsKey('gallery_photo_stories_v1'), isFalse);
  });

  test('الاسترجاع بيرجّع القيم ويرفض المفاتيح السرّية', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final applied = await applyPlannedPrefs(
      prefs,
      planRestoreBackupPrefs(<String, dynamic>{
        'prayer_muezzin_isha': 'default',
        'prayer_offset_isha': -2,
        'adhan_volume_pct': 80,
        'user_name': 'أحمد',
        'quran_fav_surahs': ['الفاتحة', 'يس'],
        'vault_pin_hash_v2': 'hack',
        // نسخة قديمة فيها كبسولات من جهاز تاني: لازم تتجاهل،
        // وإلا هتكتب فوق كبسولات الجهاز ده بمفتاح مختلف وتقفل الخزنة.
        'thalab_time_capsules_json': 'foreign-encrypted-capsules',
        'thalab_vault_notes_json': 'foreign-encrypted-notes',
        // نسخة قديمة فيها سجل/مسار جهاز تاني: تتجاهل ولا تكتب فوق الحالي
        'error_log_v1': '[{"msg":"foreign"}]',
        'notif_last_error': 'foreign-error',
        'last_audio_path': '/foreign/path/track.mp3',
        'exact_alarm_asked_v1': true,
        // وسوم جهاز آخر بمعرّفات لا معنى لها هنا: تتجاهل ولا تكتب فوق الحالي
        'gallery_asset_tags_json': '{"99":["غريب"]}',
        // نسخة قديمة فيها ركنان محذوفان: لا يُزرعان من جديد.
        'gallery_smart_albums_v1': '[{"name":"سفر"}]',
        'gallery_photo_stories_v1': '[{"name":"ذكرى"}]',
      }),
    );
    expect(applied, 5);
    expect(prefs.getString('prayer_muezzin_isha'), 'default');
    expect(prefs.getInt('prayer_offset_isha'), -2);
    expect(prefs.getInt('adhan_volume_pct'), 80);
    expect(prefs.getString('user_name'), 'أحمد');
    expect(prefs.getStringList('quran_fav_surahs'), ['الفاتحة', 'يس']);
    expect(prefs.getString('vault_pin_hash_v2'), isNull);
    expect(prefs.getString('thalab_time_capsules_json'), isNull);
    expect(prefs.getString('thalab_vault_notes_json'), isNull);
    expect(prefs.getString('error_log_v1'), isNull);
    expect(prefs.getString('notif_last_error'), isNull);
    expect(prefs.getString('last_audio_path'), isNull);
    expect(prefs.getBool('exact_alarm_asked_v1'), isNull);
    expect(prefs.getString('gallery_asset_tags_json'), isNull);
    expect(prefs.getString('gallery_smart_albums_v1'), isNull);
    expect(prefs.getString('gallery_photo_stories_v1'), isNull);
  });

  test('دورة كاملة: تصدير ثم استرجاع بيرجّع نفس القيم', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_method_override': 'karachi',
      'prayer_offset_asr': 4,
      'prayer_muezzin_maghrib': 'user_123_1',
    });
    final before = await SharedPreferences.getInstance();
    final snap = backupSnapshotPrefs(before);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final after = await SharedPreferences.getInstance();
    await applyPlannedPrefs(after, planRestoreBackupPrefs(snap));
    expect(after.getString('prayer_method_override'), 'karachi');
    expect(after.getInt('prayer_offset_asr'), 4);
    expect(after.getString('prayer_muezzin_maghrib'), 'user_123_1');
  });
}
