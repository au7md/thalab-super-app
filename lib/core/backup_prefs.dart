import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'fajr_pre_alarm.dart';
import 'error_log.dart';

/// النسخ الاحتياطي لإعدادات التطبيق — قائمة سماح صريحة.
///
/// قبل إعادة بناء «المزيد» كانت القاعدة قائمة حظر: أي مفتاح جديد
/// يدخل النسخة العادية تلقائيًا ما لم يُضف يدويًا لقائمة الحظر،
/// فمفتاح حساس مستقبلي كان سيتسرّب بصمت. الآن العكس: لا يخرج
/// ولا يُستورد إلا مفتاح معروف هنا بنوعه، وكل ما عداه محجوب في
/// الاتجاهين — أسرار الخزنة القديمة والجديدة («جيب الثعلب
/// السري»)، ومفاتيح كل المحذوفات (إسلاميات مكررة بلا مفاتيح
/// أصلًا، GIS والمساحة وجدول الميزانية، مصروفات، أدوية، عادات،
/// زكاة، استوديو صوت، صانع نغمات، ألبوم خاص، ماسح، قارن وصفِّ،
/// صندوق وارد، حاسبة النسبة المئوية (لم تحفظ مفاتيح أصلًا،
/// وأي مفتاح باسمها في نسخة قديمة/معدّلة محجوب كغيره)، وضع
/// تركيز الموسيقى وأصوات التركيز، مفضلة/أخيرة/
/// لوحتي)، ومفاتيح الجهاز المحلية (سجل أخطاء، مسارات ملفات،
/// سجلات QR، وسوم معرض، سلة، حالة مؤقت جارٍ، أعلام أذونات)،
/// ومفاتيح التحديث المحلية و«شوهد» (update_* وlast_seen_version:
/// سفرها كان يكتم تنبيه نسخة على جهاز آخر).
///
/// أي ميزة جديدة بمفتاح تفضيلات يجب أن تُضاف هنا صراحة بنوعها
/// وإلا لن تسافر في النسخة — هذا مقصود.
/// الاستيراد: تُبنى خطة كتابة كاملة أولًا (سماح + نوع + حصر
/// قيم + أزواج موقع) ثم تُطبَّق دفعة واحدة مع تراجع كامل عند أي
/// فشل، فلا استعادة جزئية ولا زرع صامت لنسخة قديمة.

enum _PrefType { string, boolean, integer, double, stringList }

const Set<String> _allowedStringKeys = <String>{
  // الملف الشخصي (profile_bio/photo/color مفاتيح الملف الجديد؛
  // الصورة مصغّرة base64 صغيرة بلا مسار ملف محلي).
  'user_name',
  'user_gender',
  'user_avatar_id',
  'user_faculty',
  'profile_bio',
  'profile_photo_b64',
  'profile_mood',
  'profile_birthdate',
  // المظهر واللغة
  'app_theme_mode',
  'app_accent_preset',
  'app_font_family',
  'app_locale',
  // مواقيت وموقع
  'prayer_method',
  'prayer_method_override',
  'prayer_asr_madhab',
  'saved_loc_name',
  'saved_loc_mode',
  'saved_places_v1',
  // رفيق
  'adhkar_progress_date',
  'quran_reader_theme',
  'quran_verse_marks_json',
  'quran_recent_activities_v1',
  'khatma_plan_v1',
  'khatma_tasks_v1',
  'ramadan_khatma_plan',
  // طلاب وتركيز
  'student_subjects_json',
  'student_schedule_json',
  'thalab_exams_json',
  'thalab_flashcards_json',
  'thalab_gpa_courses_v2',
  'thalab_gpa_prev_v1',
  'focus_history_v1_json',
  // ملاحظات سريعة (محتوى مستخدم، لا أسرار)
  'more_quick_notes_v1',
  // منبّه الثعلب: المنبّهات والإعدادات والسجل (أصوات الهاتف نفسها لا تسافر)
  'alarm_alarms_v1',
  'alarm_settings_v1',
  'alarm_history_v1',
  'thalab_focus_today_date',
  // موسيقى باقية (قوائم/عناوين/إحصاء/رف طويل/محطة/فصول)
  'audio_custom_playlists',
  'audio_custom_titles',
  'audio_play_counts',
  'audio_resume_positions',
  'audio_listening_stats_v1',
  'audio_lyrics_v1',
  'audio_equalizer_v1',
  'audio_long_shelf_v1',
  'audio_library_radio_stations_v1',
  'audio_bookmarks',
  'audio_sort',
  // صدقة جارية الموحّدة: مفاتيح more_sadaqah_* فقط
  // (عادة شخصية وتقدم، لا سر ولا بيانات جهاز)
  // منبّه قبل الفجر: اسم مورد fajr_pre_* لا مسار جهاز
  'fajr_pre_sound',
  'more_sadaqah_intention',
  'more_sadaqah_last_done_date',
  'more_sadaqah_done_log',
  // ركن التلاوات: قوائم وموضع استكمال (أسماء قوائم من المستخدم)
  'recitations_playlists',
  'recitations_resume',
};

const Set<String> _allowedBoolKeys = <String>{
  'settings_haptic',
  'settings_reduce_motion',
  // إخفاء بطاقة الخزنة من «المزيد» إعداد عرض فقط، لا سر خزنة.
  'vault_hidden_from_more',
  'adhan_follow_ringer',
  // قناة صوت الأذان (وسائط/إشعارات) وقفل الصوت بزرار الصوت:
  // إعدادا تشغيل يسافران مع النسخة كباقي إعدادات الأذان.
  'adhan_media_channel',
  'adhan_volume_key_stop',
  'notif_master_enabled',
  'notif_after_prayer',
  'notif_azkar_evening',
  'notif_azkar_morning',
  'notif_azkar_sleep',
  'notif_azkar_waking',
  'notif_daily_dhikr',
  'notif_fajr_special',
  'fajr_pre_enabled',
  'fajr_pre_vibrate',
  'fajr_pre_respect_silent',
  'notif_hijri_events',
  'notif_quran_wird',
  'notif_rafiqi_daily',
  'notif_ramadan',
  'notif_tasbih_goal',
  'notif_quiet_hours',
  'ramadan_alert_iftar',
  'ramadan_alert_sighting',
  'ramadan_alert_suhoor',
  'ramadan_alert_taraweeh',
  'ramadan_alert_week',
  'ramadan_sadaqa_reminder',
  'calendar_show_events',
  'calendar_show_white',
  'quran_night_paper',
  'mushaf_keep_awake',
  'tasbih_auto_next',
  'tasbih_open_target',
  'tasbih_repeat_rounds',
  'tasbih_vibration',
  'qibla_keep_awake',
  'qibla_use_miles',
  'qibla_vibrate_on_arrive',
  'audio_shuffle',
  'video_player_loop',
  'video_player_fill',
  'more_sadaqah_reminder_enabled',
  'age_birthday_reminder_enabled',
};

const Set<String> _allowedIntKeys = <String>{
  'profile_color',
  'daily_focus_goal_min',
  'age_birth_date_ms',
  'age_birthday_reminder_hour',
  'age_birthday_reminder_min',
  'adhan_volume_pct',
  'fajr_pre_minutes',
  'fajr_pre_repeat',
  'fajr_pre_volume_pct',
  'hijri_day_offset',
  'calendar_week_start',
  'notif_after_prayer_mins',
  'notif_daily_dhikr_hour',
  'notif_daily_dhikr_min',
  'notif_evening_hour',
  'notif_evening_min',
  'notif_morning_hour',
  'notif_morning_min',
  'notif_quiet_hour',
  'notif_quiet_min',
  'notif_rafiqi_hour',
  'notif_rafiqi_min',
  'notif_sleep_hour',
  'notif_sleep_min',
  'notif_wird_hour',
  'notif_wird_min',
  'notif_waking_hour',
  'notif_waking_min',
  'adhkar_completed_today',
  'quran_last_page',
  'khatmah_goal_days',
  'khatmah_pages_read',
  'tasbih_current',
  'tasbih_custom_target',
  'tasbih_feel_mode',
  'tasbih_lifetime',
  'tasbih_phrase_idx',
  'tasbih_rounds',
  'pomodoro_count',
  'students_subject_sort',
  'students_adjust_step_min',
  'total_focus_minutes',
  'thalab_focus_today_min',
  'gallery_album_sort',
  'gallery_grid_cols',
  'gallery_grouping',
  'gallery_sort_type',
  'audio_repeat_mode',
  'rec_quality_idx',
  'more_sadaqah_streak_days',
  'more_sadaqah_total_days',
  'more_sadaqah_reminder_hour',
  'more_sadaqah_reminder_minute',
};

const Set<String> _allowedDoubleKeys = <String>{
  'saved_lat',
  'saved_lng',
  'prayer_lat',
  'prayer_lng',
  'adhkar_font_size',
  'app_text_scale',
  'audio_speed',
  'video_player_speed',
};

const Set<String> _allowedListKeys = <String>{
  'adhkar_favorites',
  'adhkar_progress_items',
  'quran_bookmarks',
  'quran_completed_pages',
  'quran_fav_surahs',
  'tasbih_custom_phrases',
  'tasbih_phrase_order',
  'gallery_favorite_ids',
  'audio_favorite_ids',
  'audio_recent_ids',
  'recitations_fav_reciters',
  'recitations_fav_items',
};

const String _prayers = '(fajr|sunrise|dhuhr|asr|maghrib|isha)';
final RegExp _muezzinKey = RegExp('^prayer_muezzin_$_prayers\$');
final RegExp _prayerNotifBoolKey = RegExp(
  '^prayer_notif_${_prayers}_(adhan|adhkar)\$',
);
// قبل لغير الفجر فقط (الفجر بلا تنبيه قبل بقرار أحمد فلا تعيده
// نسخة قديمة)، وبعد للكل.
final RegExp _prayerNotifIntKey = RegExp(
  '^prayer_notif_((dhuhr|asr|maghrib|isha)_before|${_prayers}_(after|adhkar_mins))\$',
);
final RegExp _prayerOffsetKey = RegExp('^prayer_offset_$_prayers\$');
final RegExp _adhkarDayKey = RegExp(
  r'^adhkar_v2_[a-z]+_\d{4}-\d{1,2}-\d{1,2}$',
);
final RegExp _rafiqiDhikrKey = RegExp(
  r'^rafiqi_dhikr_[a-z]+_\d{4}-\d{1,2}-\d{1,2}$',
);
final RegExp _rafiqiStepsKey = RegExp(
  r'^rafiqi_(steps|step_overrides)_\d{4}-\d{1,2}-\d{1,2}$',
);
final RegExp _ramadanJuzKey = RegExp(r'^ramadan_juz_done_\d{4}$');
final RegExp _ramadanProgramKey = RegExp(r'^ramadan_program_\d{4}_\d{1,2}$');

_PrefType? _allowedType(String key) {
  if (_allowedStringKeys.contains(key) || _muezzinKey.hasMatch(key)) {
    return _PrefType.string;
  }
  if (_allowedBoolKeys.contains(key) || _prayerNotifBoolKey.hasMatch(key)) {
    return _PrefType.boolean;
  }
  if (_allowedIntKeys.contains(key) ||
      _prayerNotifIntKey.hasMatch(key) ||
      _prayerOffsetKey.hasMatch(key) ||
      _adhkarDayKey.hasMatch(key) ||
      _rafiqiDhikrKey.hasMatch(key)) {
    return _PrefType.integer;
  }
  if (_allowedDoubleKeys.contains(key)) return _PrefType.double;
  if (_allowedListKeys.contains(key) ||
      _rafiqiStepsKey.hasMatch(key) ||
      _ramadanJuzKey.hasMatch(key) ||
      _ramadanProgramKey.hasMatch(key)) {
    return _PrefType.stringList;
  }
  return null;
}

/// هل المفتاح مسموح له بالسفر في النسخة الاحتياطية؟
bool isBackupAllowedKey(String key) => _allowedType(key) != null;

/// هل المفتاح محجوب عن النسخة (سرّي/محذوف/جهازي/غير معروف)؟
/// بقائمة السماح، كل ما ليس مسموحًا صراحة محجوب في الاتجاهين.
bool isBackupSecretKey(String key) => !isBackupAllowedKey(key);

/// مفاتيح موسيقى قيمها تحمل معرّفات مقاطع: معرّف الملفات الداخلية
/// مسار مطلق على هذا الجهاز، فيُجرَّد الشبيه بالمسارات عند
/// التصدير والاستيراد معًا وتبقى الأسماء وباقي المعرّفات.
const Set<String> _audioPlaylistJsonKeys = <String>{'audio_custom_playlists'};
const Set<String> _audioIdMapJsonKeys = <String>{
  'audio_custom_titles',
  'audio_play_counts',
  'audio_resume_positions',
  'audio_listening_stats_v1',
  'audio_lyrics_v1',
};
const Set<String> _audioIdListKeys = <String>{
  'audio_favorite_ids',
  'audio_recent_ids',
};

bool _isPathLikeId(String id) => id.contains('/');

/// تجريد المعرّفات الشبيهة بالمسارات من قيمة مفتاح موسيقى معروف.
/// أي قيمة لا تُفكّ تُرجع كما هي (لا نكسر نسخة لا نفهمها).
Object? sanitizeAudioBackupValue(String key, Object? value) {
  if (_audioIdListKeys.contains(key) && value is List) {
    return value.map((e) => '$e').where((id) => !_isPathLikeId(id)).toList();
  }
  if (value is! String || value.isEmpty) return value;
  Object? decoded;
  try {
    decoded = jsonDecode(value);
  } catch (e) {
    ErrorLog.instance.record(
      'backup: stored value revive failed',
      StackTrace.current,
      kind: 'backup',
      where: 'backup:prefs-revive',
      errorType: '${e.runtimeType}',
    );
    return value;
  }
  if (decoded is! Map) return value;
  if (_audioPlaylistJsonKeys.contains(key)) {
    final out = <String, List<String>>{};
    for (final e in decoded.entries) {
      final ids = e.value is List
          ? (e.value as List)
                .map((v) => '$v')
                .where((id) => !_isPathLikeId(id))
                .toList()
          : <String>[];
      out['${e.key}'] = ids;
    }
    return jsonEncode(out);
  }
  if (_audioIdMapJsonKeys.contains(key)) {
    final out = <String, dynamic>{
      for (final e in decoded.entries)
        if (!_isPathLikeId('${e.key}')) '${e.key}': e.value,
    };
    return jsonEncode(out);
  }
  return value;
}

/// إحداثيات الموقع تسافر مدوّرة لثلاث خانات عشرية (~110م):
/// الدقيقة عنوان بيت تقريبًا ولا مكان لها في ملف قابل للمشاركة،
/// والتدوير لا يغيّر مواقيت الصلاة عمليًا.
const Set<String> _roundedCoordKeys = <String>{
  'saved_lat',
  'saved_lng',
  'prayer_lat',
  'prayer_lng',
};

double _roundCoord3(double v) => (v * 1000).round() / 1000;

/// حصر قيمة عددية مستعادة في نطاقها المعروف. نسخة معدّلة يدويًا
/// قد تحمل هدف تركيز سالبًا أو عدّادًا هائلًا أو ساعة 25: تُحصر
/// هنا مرة واحدة بدل أن تنفجر في منزلق/جدولة لاحقًا.
int _clampRestoredInt(String key, int value) {
  int clamp(int lo, int hi) => value.clamp(lo, hi);
  if (key == 'adhan_volume_pct') return clamp(0, 100);
  if (key == 'fajr_pre_minutes') {
    return clamp(
      FajrPreAlarmSettings.minMinutes,
      FajrPreAlarmSettings.maxMinutes,
    );
  }
  if (key == 'fajr_pre_repeat') {
    return clamp(
      FajrPreAlarmSettings.minRepeat,
      FajrPreAlarmSettings.maxRepeat,
    );
  }
  if (key == 'fajr_pre_volume_pct') return clamp(0, 100);
  if (key == 'hijri_day_offset') return clamp(-2, 2);
  if (key == 'calendar_week_start') {
    return value == DateTime.sunday ? DateTime.sunday : DateTime.saturday;
  }
  if (key.startsWith('prayer_offset_')) return clamp(-30, 30);
  if (key.startsWith('prayer_notif_') &&
      (key.endsWith('_before') ||
          key.endsWith('_after') ||
          key.endsWith('_adhkar_mins'))) {
    return clamp(0, 120);
  }
  if (key == 'notif_after_prayer_mins') return clamp(0, 120);
  if (key.startsWith('notif_') && key.endsWith('_hour')) return clamp(0, 23);
  if (key.startsWith('notif_') && key.endsWith('_min')) return clamp(0, 59);
  if (key == 'more_sadaqah_reminder_hour') return clamp(0, 23);
  if (key == 'age_birthday_reminder_hour') return clamp(0, 23);
  if (key == 'age_birthday_reminder_min') return clamp(0, 59);
  if (key == 'more_sadaqah_reminder_minute') return clamp(0, 59);
  if (key == 'daily_focus_goal_min') return clamp(15, 480);
  if (key == 'quran_last_page') return clamp(1, 604);
  if (key == 'khatmah_goal_days') return clamp(1, 3650);
  if (key == 'khatmah_pages_read') return clamp(0, 604);
  if (key == 'thalab_focus_today_min') return clamp(0, 1440);
  if (key == 'gallery_grid_cols') return clamp(2, 6);
  if (key.startsWith('gallery_')) return clamp(0, 20);
  if (key == 'audio_repeat_mode') return clamp(0, 2);
  if (key == 'rec_quality_idx') return clamp(0, 10);
  if (key == 'tasbih_feel_mode') return clamp(0, 2);
  if (key == 'tasbih_custom_target') return clamp(1, 100000);
  if (key == 'profile_color' || key == 'age_birth_date_ms') return value;
  // باقي الأعداد المسموحة عدّادات/مواضع: لا سالب ولا هائل.
  return clamp(0, 10000000);
}

double _clampRestoredDouble(String key, double value) {
  if (key == 'adhkar_font_size') return value.clamp(19, 31);
  if (key == 'audio_speed' || key == 'video_player_speed') {
    return value.clamp(0.25, 3.0);
  }
  return value;
}

const int _maxStringLength = 8 * 1024 * 1024;
const int _maxListLength = 20000;
const int _maxListItemLength = 100000;

/// تنقية قيمة واحدة لقائمة السماح: نوع صارم وحصر وسقوف حجم.
/// null يعني «تخطَّ هذا المفتاح» (محجوب أو نوع خاطئ أو قيمة
/// مستحيلة) — لا كتابة لنوع يسمّم قراءات getInt/getBool لاحقًا.
Object? _sanitizeEntry(String key, Object? raw) {
  final type = _allowedType(key);
  if (type == null) return null;
  final value = sanitizeAudioBackupValue(key, raw);
  switch (type) {
    case _PrefType.string:
      if (value is! String || value.length > _maxStringLength) return null;
      // صوت قبل الفجر اسم مورد fajr_pre_* فقط؛ أي قيمة أخرى
      // (مسار جهاز من نسخة معدّلة مثلًا) تُصفَّر لا تُزرع.
      if (key == FajrPreAlarmSettings.soundKey &&
          value.isNotEmpty &&
          !FajrPreAlarmSettings.isValidSoundName(value)) {
        return '';
      }
      return value;
    case _PrefType.boolean:
      return value is bool ? value : null;
    case _PrefType.integer:
      if (value is! num || !value.isFinite) return null;
      final v = _clampRestoredInt(key, value.toInt());
      if (key == 'age_birth_date_ms') {
        final now = DateTime.now().millisecondsSinceEpoch;
        final earliest = DateTime(1900).millisecondsSinceEpoch;
        if (v < earliest || v > now) return null;
      }
      return v;
    case _PrefType.double:
      if (value is! num || !value.isFinite) return null;
      var v = _clampRestoredDouble(key, value.toDouble());
      if (_roundedCoordKeys.contains(key)) v = _roundCoord3(v);
      return v;
    case _PrefType.stringList:
      if (value is! List || value.length > _maxListLength) return null;
      final out = <String>[];
      for (final e in value) {
        final item = '$e';
        if (item.length > _maxListItemLength) return null;
        out.add(item);
      }
      return out;
  }
}

/// أزواج إحداثيات الموقع: لا يُقبل نصف زوج ولا قيمة خارج نطاق
/// الأرض؛ نصف موقع مستعاد كان يخلط خط عرض جديدًا بخط طول قديم.
const Map<String, String> _coordPairs = <String, String>{
  'saved_lat': 'saved_lng',
  'saved_lng': 'saved_lat',
  'prayer_lat': 'prayer_lng',
  'prayer_lng': 'prayer_lat',
};

bool _isValidCoord(String key, Object? value) {
  if (value is! num) return false;
  final v = value.toDouble();
  if (!v.isFinite) return false;
  return key.endsWith('_lat') ? v >= -90 && v <= 90 : v >= -180 && v <= 180;
}

/// خطة استيراد كاملة منقّاة قبل أي كتابة: مفاتيح مسموحة فقط،
/// بأنواعها، محصورة القيم، وأزواج موقع سليمة أو لا شيء منها.
Map<String, Object> planRestoreBackupPrefs(Map<dynamic, dynamic> data) {
  final invalidCoordKeys = <String>{
    for (final e in _coordPairs.entries)
      if (data.containsKey(e.key) &&
          (!_isValidCoord(e.key, data[e.key]) ||
              !_isValidCoord(e.value, data[e.value])))
        e.key,
  };
  final plan = <String, Object>{};
  for (final entry in data.entries) {
    final key = '${entry.key}';
    if (invalidCoordKeys.contains(key)) continue;
    final value = _sanitizeEntry(key, entry.value);
    if (value != null) plan[key] = value;
  }
  return plan;
}

/// تطبيق خطة كتابة دفعة واحدة مع تراجع كامل عند أي فشل:
/// تُحفظ القيم السابقة (أو غيابها) قبل أول كتابة، وأي خطأ أو
/// رفض من التخزين يعيد كل ما كُتب كما كان ويرمي. لا حالة نصف
/// مستعادة أبدًا رغم غياب معاملة حقيقية في SharedPreferences.
Future<int> applyPlannedPrefs(
  SharedPreferences prefs,
  Map<String, Object> plan,
) async {
  final previous = <String, Object?>{
    for (final key in plan.keys) key: _copyValue(prefs.get(key)),
  };
  final written = <String>[];
  try {
    for (final entry in plan.entries) {
      final ok = await _writeValue(prefs, entry.key, entry.value);
      if (!ok) {
        throw StateError('backup restore write rejected: ${entry.key}');
      }
      written.add(entry.key);
    }
  } catch (e) {
    ErrorLog.instance.record(
      'backup apply plan failed',
      StackTrace.current,
      kind: 'backup',
      where: 'backup:apply-plan',
      errorType: '${e.runtimeType}',
    );
    for (final key in written.reversed) {
      final old = previous[key];
      try {
        if (old == null) {
          await prefs.remove(key);
        } else {
          await _writeValue(prefs, key, old);
        }
      } catch (e) {
        // تراجع أفضل جهد: لا نخفي فشل الاستيراد الأصلي.
        ErrorLog.instance.record(
          'backup rollback failed',
          StackTrace.current,
          kind: 'backup',
          where: 'backup:rollback',
          errorType: '${e.runtimeType}',
        );
      }
    }
    rethrow;
  }
  return written.length;
}

Object? _copyValue(Object? value) =>
    value is List<String> ? List<String>.of(value) : value;

Future<bool> _writeValue(SharedPreferences prefs, String key, Object value) {
  if (value is String) return prefs.setString(key, value);
  if (value is bool) return prefs.setBool(key, value);
  if (value is int) return prefs.setInt(key, value);
  if (value is double) return prefs.setDouble(key, value);
  if (value is List<String>) return prefs.setStringList(key, value);
  if (value is List) {
    return prefs.setStringList(key, value.map((e) => '$e').toList());
  }
  return Future<bool>.value(false);
}

/// لقطة النسخة: المفاتيح المسموحة فقط من تفضيلات الجهاز،
/// منقّاة بنفس قواعد الاستيراد (إحداثيات مدوّرة، مسارات مجرّدة).
Map<String, dynamic> backupSnapshotPrefs(SharedPreferences prefs) {
  final raw = <String, Object?>{
    for (final key in prefs.getKeys()) key: prefs.get(key),
  };
  // زوج موقع ناقص على الجهاز نفسه لا يخرج نصفًا.
  return planRestoreBackupPrefs(raw);
}

/// استرجاع إعدادات من نسخة: خطة كاملة ثم تطبيق ذرّي بتراجع.
/// يرجّع عدد المفاتيح المطبّقة، أو 0 عند فشل التطبيق (بعد
/// التراجع الكامل) بدل إعلان نجاح جزئي.
Future<int> restoreBackupPrefs(
  SharedPreferences prefs,
  Map<dynamic, dynamic> data,
) async {
  try {
    return await applyPlannedPrefs(prefs, planRestoreBackupPrefs(data));
  } catch (e) {
    ErrorLog.instance.record(
      'backup restore prefs failed',
      StackTrace.current,
      kind: 'backup',
      where: 'backup:restore-prefs',
      errorType: '${e.runtimeType}',
    );
    return 0;
  }
}
