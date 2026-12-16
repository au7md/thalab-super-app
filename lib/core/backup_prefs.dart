import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// نسخة احتياطية كاملة لإعدادات التطبيق (البند 10).
///
/// كل قيم SharedPreferences بتتصدّر وتترجع زي ما هي — مواقيت الصلاة،
/// طريقة الحساب والتعديلات، المؤذن لكل صلاة، صوت الأذان، الأذكار، الورد،
/// المظهر، الموقع المحفوظ... — ما عدا أي مفتاح بيمس أسرار أو الخزنة.
/// الخزنة نفسها مشفّرة برقم المستخدم وملفها نصي، فمينفعش تتحفظ هنا.
const List<String> _secretPrefixes = <String>[
  'vault',
  'pin',
  'secret',
  'token',
  'password',
  'passcode',
  'key_',
  'dekbak_',
];

/// مفاتيح الخزنتين صراحةً، عشان الحماية ما تبقاش رهينة صدفة تسمية:
/// كبسولات الخزنة القديمة أسماؤها مش بتبدأ بـvault فكانت بتفلت من
/// مرشّح البادئات وبتتصدّر في النسخة الاحتياطية (وقد تكون نصًا عاديًا
/// قبل أول فتح/ترحيل). قائمة صريحة مقصودة: نمط واسع زي
/// thalab_*_json كان هيستبعد مفاتيح شرعية (العادات والامتحانات).
const Set<String> _vaultContentKeys = <String>{
  // الخزنة القديمة
  'thalab_time_capsules_json',
  'thalab_vault_notes_json',
  'thalab_vault_dek_v1',
  'vault_dek_salt_v1',
  'vault_dek_wrapped_v1',
  'vault_kek_bundle_v1',
  'vault_pin_hash_v2',
  'vault_pin_salt_v2',
  'vault_pin_code',
  'vault_biometric_enabled',
  'vault_fail_count',
  'vault_lock_until_ms',
  'vault_notes_count',
  'vault_capsules_count',
  'vault_screen_secure',
  // الخزنة الجديدة
  'vault2_pin_hash',
  'vault2_pin_salt',
  'vault2_kek_salt',
  'vault2_dek_wrapped',
  'vault2_kek_bundle_v1',
  'vault2_dek_secure',
  'vault2_index_v1',
  'vault2_fail_count',
  'vault2_lock_until_ms',
  'vault2_biometric',
  'vault2_legacy_migrated',
  'vault2_legacy_notes_migrated',
  'vault2_legacy_caps_migrated',
};

/// مفاتيح محلية للجهاز لا تدخل النسخة الاحتياطية: سجل الأخطاء وآخر
/// خطأ إشعارات قد يحملان تفاصيل تشغيلية، وآخر مسار صوتي مسار ملف على
/// هذا الجهاز بعينه — لا قيمة له على جهاز آخر ولا معنى لمشاركته في
/// ملف نصي غير مشفّر. استبعادها من الاستيراد أيضًا يمنع نسخة قديمة
/// من الكتابة فوق سجل/مسار الجهاز الحالي.
///
/// «الأدوات الأخيرة» (thalab_recent_tools) من نفس النوع: سجل استعمال
/// عابر يكشف عادات المستخدم في ملف قابل للمشاركة ولا قيمة لاسترجاعه.
/// أما المفضلة (thalab_fav_tools) فتنظيم اختاره المستخدم صراحةً
/// ويدخل النسخة عمدًا ليُسترجع على جهاز جديد — انظر ToolOrganization.
/// من الكتابة فوق سجل/مسار الجهاز الحالي. وعلَم «سألنا عن إذن
/// المنبهات الدقيقة» حالة إذن على هذا الجهاز: استرجاعه على جهاز جديد
/// كان سيكتم طلب الإذن هناك رغم أنه لم يُطلب أبدًا.
///
/// في المقابل إعدادات الأذان نفسها (المؤذن لكل صلاة، التنبيه قبل/بعد،
/// مستوى الصوت، احترام الصامت، مواعيد الأذكار) تدخل النسخة عمدًا:
/// تفضيلات مستخدم لا بيانات جهاز، والصوت غير المنزَّل على الجهاز
/// الجديد يرجع لتنبيه النظام الافتراضي حتى يُستورد من جديد
/// (AdhanSounds.resolvedId).
/// ألبومات المعرض الذكية (gallery_smart_albums_v1) تدخل النسخة
/// عمدًا: قواعدها تنظيم اختاره المستخدم ويعمل على أي جهاز، بلا
/// معرّفات أصول وبلا وسائط وبلا إحداثيات — القرار كاملًا في
/// gallery_smart_albums.dart ومختبَر في backup_prefs_test.
/// وسوم المعرض (gallery_asset_tags_json) قرارها موثّق في
/// gallery_organize.dart: مربوطة بمعرّفات MediaStore خاصة بالجهاز،
/// ونصّها حرّ قد يكون حساسًا، فلا تخرج في نسخة نصية — استعادة على
/// جهاز جديد لا تُرجع الوسوم، وهذا ثمن مقصود ومعلن.
/// مفاتيح أركان رفيق المحذوفة نهائيًا (حفظي/بطاقة آية/تفسير
/// وقارئ/سفر/سجل صلاتي/دفتر دعائي/مناسباتي/إنجازات واقتباس
/// الملف الشخصي): لا تخرج في أي نسخة ولا تُزرع من نسخة قديمة،
/// فالحذف لا يُبعث بالاستيراد. انظر [_removedFeatureKeys].
/// الختمة وعلامات الآيات عادت جزءًا من المصحف نفسه، فمفاتيحها
/// بيانات مستخدم تدخل النسخة وتُسترجع كباقي تقدّم القراءة.
/// الحمولة الحساسة الاختيارية (Mo4 أدويتي + Mo1 مصروفاتي): بيانات
/// حميمة/صحية مستبعدة افتراضيًا قطعًا، ولا تدخل إلا بشرطين معًا —
/// موافقة صريحة بمفتاح في شاشة الركن، ونسخة مشفّرة بكلمة مرور
/// (انظر [sensitiveBackupOptInKeys] ووسيطي snapshot/restore).
/// مفاتيح الموافقة قرارات جهاز لا تسافر أبدًا: الجهاز
/// الجديد يبدأ مستبعدًا حتى يقرر صاحبه من جديد.
/// ترتيب بلاطات «لوحتي» (dashboard_tile_order_v1) يدخل النسخة
/// عمدًا: معرّفات بلاطات بترتيب اختاره المستخدم كالمفضلة، بلا
/// محتوى البلاطات نفسه (يُقرأ من مصادره وقرار كل مصدر حاكم) —
/// القرار كاملًا في dashboard_tiles.dart ومختبَر في dashboard_test.
/// بيانات «ماسح المستندات» الوصفية (scanner_documents_v1: عنوان/
/// وسوم/مفضلة/عدد صفحات واسم ملف أساسي بلا مسار) تدخل النسخة
/// عمدًا والملفات لا — على جهاز جديد يظهر العنوان مع إعلان غياب
/// الملف. القرار كاملًا في document_scanner.dart ومختبَر.
/// عناصر «صندوق الوارد» (share_inbox_v1) النصية/الرابطية تدخل
/// النسخة عمدًا: محتوى اختار المستخدم حفظه صراحة، بلا أسرار
/// (كلمة سر الواي فاي والمخططات الخطرة تُحجب عند الالتقاط أصلًا)
/// وبلا مسارات (اسم صورة أساسي فقط، والصور ملفات لا تدخل).
/// القرار كاملًا في share_inbox.dart ومختبَر.
const Set<String> _deviceLocalKeys = <String>{
  'error_log_v1',
  'notif_last_error',
  'last_audio_path',
  // سجل رموز QR قد يحمل كلمات سر واي فاي وبيانات اتصال بنص عادي:
  // يبقى على الجهاز ولا يدخل ملف نسخة غير مشفّر أبدًا.
  'qr_history_v1',
  'thalab_recent_tools',
  // سجلات سلة المعرض: معرّفات MediaStore وأسماء ملفات خاصة بهذا الجهاز؛
  // على جهاز آخر قد تصطدم المعرّفات بوسائط مختلفة فتصبح الاستعادة من
  // نسخة مستوردة خطرة على ملفات لم تُحذف أصلًا.
  'gallery_trash_records_v1',
  // حالة مؤقت التركيز الجاري: موعد نهائي لحظي على هذا الجهاز؛
  // استعادته من نسخة قديمة/جهاز آخر قد تمنح جلسة لم تحدث.
  // (سجل التركيز اليومي focus_history_v1_json يدخل النسخة عمدًا:
  // بيانات إنجاز المستخدم مثل سجل العادات.)
  'focus_timer_state_v1',
  'exact_alarm_asked_v1',
  // مشاريع GIS: إحداثيات حدود أرض بدقة عالية — بيانات موقع حساسة لا
  // تدخل نسخة نصية غير مشفّرة؛ نقلها المقصود بتصدير CSV/GPX من
  // الأداة نفسها (قرار موثّق في gis_projects.dart ومختبَر).
  'gis_projects_v1',
  // سجل حسابات الزكاة: مبالغ مالية شخصية (صافي المال والمستحق)،
  // لا مكان لها في ملف نسخة نصي غير مشفّر — يبقى على الجهاز فقط.
  // (سعر الذهب المحفوظ zakat_gold_price_24 ليس شخصيًا فيبقى قابلًا
  // للنسخ.) الاستبعاد من الاستيراد أيضًا يمنع نسخة قديمة من الكتابة
  // فوق سجل الجهاز الحالي.
  'zakat_history_v1',
  // سجل قراءة QR: نفس سبب سجل المنشئ (كلمات سر واي فاي ملصوقة).
  'qr_reader_history_v1',
  'gallery_asset_tags_json',
  // أصوات الأذان المستوردة من المستخدم: قرار صريح أنها لا تدخل
  // النسخة الاحتياطية — لا ملفاتها (خارج ما تصدّره النسخة أصلًا)
  // ولا بياناتها الوصفية (أسماء اختارها المستخدم لملفات على هذا
  // الجهاز). اختيار صلاة لصوت مستورد قد يبقى معرّفًا فقط، وعلى
  // جهاز بلا الملف يرجع الأذان للافتراضي حتى يُستورد من جديد
  // (AdhanSounds.resolvedId) — انظر UserAdhanSounds.
  'user_adhan_sounds_v1',
  // «ألبومي الخاص» (G5): قائمتا الإخفاء معرّفات MediaStore خاصة
  // بهذا الجهاز وتكشفان ما أخفاه المستخدم، فمستبعدتان قطعًا من
  // كل نسخة — عادية أو مشفّرة — ولا تُزرعان من نسخة مستوردة.
  // القرار كاملًا في gallery_private_album.dart ومختبَر.
  'gallery_private_ids_v1',
  'gallery_private_album_ids_v1',
  // أعلام مصحف خاصة بهذا الجهاز: تنزيل الصفحات/سؤال التنزيل/
  // تنظيف PNG القديم/دخول ختمة جارٍ. استرجاعها على جهاز جديد
  // كان يدّعي صفحات منزّلة غير موجودة أو يكتم سؤال التنزيل.
  // (تفضيلات القارئ نفسها — إبقاء الشاشة/رقم الصفحة — تسافر.)
  'mushaf_offline_downloaded',
  'mushaf_asked_offline_download',
  'mushaf_legacy_png_cleared',
  'quran_is_khatmah_entry',
};

/// مفاتيح الموسيقى اللي قيمها تحمل معرّفات مقاطع. قرار النسخة:
/// بيانات المستخدم الموسيقية (أسماء القوائم وبنيتها، المفضلة،
/// الأسماء المخصصة، عدّات ووقت الاستماع وآخر استماعة، مواضع
/// الاستكمال) تدخل النسخة الاحتياطية، ومعها معرّفات مكتبة الجهاز
/// الرقمية (MediaStore) — لا تسرّب شيئًا واسترجاع نفس الجهاز
/// يرجّعها كما كانت. لكن معرّف الملفات الداخلية (تسجيلات
/// الثعلب/المستخرج) هو مسارها المطلق على هذا الجهاز: تسرّب بنية
/// مجلدات الجهاز في ملف نصي غير مشفّر، وبلا قيمة على جهاز آخر
/// (نفس منطق استبعاد last_audio_path) — فتُجرَّد المعرّفات
/// الشبيهة بالمسارات من القيم عند التصدير والاستيراد معًا، وتبقى
/// الأسماء وباقي المعرّفات. التجريد عند الاستيراد يمنع نسخة
/// قديمة (قبل القرار) من إعادة زرع مسارات جهاز آخر. الإحصاءات
/// نفسها تبقى على الجهاز ولا تغادره إلا داخل نسخة المستخدم
/// الاحتياطية التي يصدّرها بنفسه.
const Set<String> _audioPlaylistJsonKeys = <String>{'audio_custom_playlists'};
const Set<String> _audioIdMapJsonKeys = <String>{
  'audio_custom_titles',
  'audio_play_counts',
  'audio_resume_positions',
  'audio_listening_stats_v1',
  // كلمات أرفقها المستخدم بنفسه لمقاطعه: تدخل نسخته التي يصدّرها
  // بنفسه (تنظيم اختاره صراحةً مثل العناوين المخصصة)، وتُجرَّد منها
  // معرّفات المسارات كغيرها فكلمات التسجيلات الداخلية لا تغادر الجهاز.
  // إعدادات المعادل (audio_equalizer_v1) تفضيل بلا معرّفات فتدخل كما
  // هي، ولا تُطبّق على جهاز آخر إن اختلف عدد نطاقاته (music_controller).
  'audio_lyrics_v1',
};
const Set<String> _audioIdListKeys = <String>{
  'audio_favorite_ids',
  'audio_recent_ids',
};

/// عناصر «رفّ الصوتيات الطويلة» (audio_long_shelf_v1) تدخل النسخة
/// عمدًا بلا تنقية: مواضع وعلامات بملاحظات المستخدم وسرعات،
/// بمفاتيح اسم/مدة فقط بلا مسارات جهاز وبلا معرّفات MediaStore —
/// تُحلّ على الجهاز الجديد بمطابقة مكتبته، وملاحظات العلامات نصّ
/// المستخدم تخرج فقط داخل نسخته التي يصدّرها بنفسه (قرار كامل في
/// long_audio_shelf.dart ومختبَر).
/// محطات «محطة مكتبتي» (audio_library_radio_stations_v1) تدخل
/// النسخة عمدًا بلا تنقية: قيمتها قواعد فقط (اسم + وضع + خلط +
/// اسم فنان مختار عند وضع الفنان — اسم من بيانات مكتبة المستخدم
/// نفسها كأسماء قوائمه) بلا معرّفات مقاطع ولا مسارات جهاز،
/// فتُعاد توليدها على جهاز
/// جديد من مكتبته هو — لا شيء يُسرَّب ولا شيء ينكسر.
/// وصفات «قصصي» (gallery_photo_stories_v1) تدخل النسخة عمدًا بلا
/// تنقية: مصدر بالاسم (ألبوم/وسم) ومقطع بالعنوان/المدة وإيقاع،
/// بلا وسائط وبلا معرّفات جهاز وبلا إحداثيات — تُحلّ على الجهاز
/// الجديد بمطابقة مكتبته، وما فُقد يُعلن في الشاشة (قرار كامل في
/// photo_stories.dart ومختبَر). اسم الوسم في الوصفة يخرج داخل
/// نسخة المستخدم وحده، والوسوم نفسها مستبعدة بقرارها السابق.
/// مقاطع «استوديو التدريب» (audio_practice_segments_v1) وتفريغات
/// «مكتب التفريغ اليدوي» (audio_transcripts_v1) تدخل النسخة عمدًا
/// بلا تنقية: تعريفات ونصوص كتبها المستخدم بمفاتيح اسم/مدة فقط
/// بلا مسارات جهاز وبلا معرّفات MediaStore، والصوت نفسه لا يدخل
/// أبدًا (قرار كامل في practice_transcript.dart ومختبَر).
/// سجل «صانع النغمات» (audio_ringtone_history_v1) يدخل عمدًا بلا
/// تنقية: أسماء ونوع ونطاق قصّ ونتيجة، بلا ملفات وبلا مسارات
/// جهاز وبلا معرّفات MediaStore (قرار كامل في ringtone_maker.dart
/// ومختبَر).
bool _isPathLikeId(String id) => id.contains('/');

/// مفاتيح الحمولة الحساسة الاختيارية ← مفتاح موافقة صاحبها الصريحة.
/// لا تخرج في نسخة عادية أبدًا ولو وافق المستخدم: الموافقة وحدها
/// لا تكفي، بل يلزم أن تكون النسخة مشفّرة (الوسيط في snapshot
/// يمرّره مسار التصدير المشفّر فقط). وعند الاستيراد لا تُقبل إلا
/// من نسخة كانت مشفّرة فعلًا وفُكّت بكلمة مرورها — نسخة عادية
/// تحملها (معدّلة يدويًا مثلًا) تُتجاهل ولا تزرع بيانات حساسة.
const Map<String, String> sensitiveBackupOptInKeys = <String, String>{
  'medications_v1': 'medications_backup_optin',
  'medication_log_v1': 'medications_backup_optin',
  // «مصروفاتي» (Mo1): قيود مالية وعملة وميزانية في حمولة واحدة.
  'expenses_v1': 'expenses_backup_optin',
};

/// مفاتيح قرارات الجهاز التي لا تسافر في أي نسخة (موافقات الحمولة
/// الحساسة): استرجاعها كان سيمنح موافقة لم
/// يعطها صاحب الجهاز الجديد أو يقفل دفترًا فارغًا عليه.
const Set<String> _deviceDecisionKeys = <String>{
  'medications_backup_optin',
  'expenses_backup_optin',
  'expenses_remind_month_end',
};

/// مفاتيح بيانات أركان محذوفة نهائيًا من رفيق (انظر أعلى الملف):
/// تُعامل كأسرار في الاتجاهين حتى لا تخرج في نسخة جديدة ولا
/// تُستورد من نسخة قديمة. البادئات في [_removedFeaturePrefixes].
const Set<String> _removedFeatureKeys = <String>{
  'hifz_plan_v1',
  'hijri_personal_events_v1',
  'prayer_journal_v1',
  'prayer_journal_backup_excluded',
  'prayer_journal_remind_minutes',
  'travel_trips_v1',
  'dua_journal_v1',
  'dua_journal_backup_optin',
  'dua_journal_lock_enabled',
  'dua_journal_remind_minutes',
  'rafiq_reciter_edition',
  'quran_tajweed_coloring',
  'thalab_quran_base_pages',
  'thalab_quran_base_last',
  'thalab_quran_base_date',
  'thalab_last_active_date',
  'user_bio',
  'thalab_streak_days',
};
const List<String> _removedFeaturePrefixes = <String>['verse_card_'];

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
  } catch (_) {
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

/// هل المفتاح ده ممنوع يدخل النسخة الاحتياطية (سرّي أو محلي للجهاز)؟
bool isBackupSecretKey(String key) {
  final k = key.toLowerCase();
  if (_vaultContentKeys.contains(k)) return true;
  if (_deviceLocalKeys.contains(k)) return true;
  if (_deviceDecisionKeys.contains(k)) return true;
  if (_removedFeatureKeys.contains(k)) return true;
  for (final p in _removedFeaturePrefixes) {
    if (k.startsWith(p)) return true;
  }
  // الحمولة الحساسة «سرّية» افتراضيًا: الاستثناء الوحيد مسار
  // snapshot/restore المشفّر بموافقة صريحة، لا هذا الفحص العام.
  if (sensitiveBackupOptInKeys.containsKey(k)) return true;
  for (final p in _secretPrefixes) {
    if (k.startsWith(p) || k.contains('_$p')) return true;
  }
  return false;
}

/// مفاتيح إحداثيات الموقع: تدخل النسخة (حتى يرجع موقع المواقيت على
/// جهاز جديد) لكن مدوّرة لثلاث خانات عشرية (~110م) — إحداثيات GPS
/// الدقيقة عنوان بيت تقريبًا، ولا مكان لها في ملف نصي غير مشفّر،
/// والتدوير لا يغيّر مواقيت الصلاة عمليًا. الأماكن المحفوظة
/// (saved_places_v1) بيانات مستخدم صريحة ومدوّرة أصلًا عند الحفظ،
/// فتدخل النسخة كما هي.
const Set<String> _roundedCoordKeys = <String>{
  'saved_lat',
  'saved_lng',
  // مفاتيح الموقع القديمة ما زالت تُقرأ بديلًا، فتدويرها واجب
  // كالجديدة وإلا سرّبت نسخة قديمة إحداثيات دقيقة.
  'prayer_lat',
  'prayer_lng',
};

double _roundCoord3(double v) => (v * 1000).round() / 1000;

/// يلتقط كل إعدادات التطبيق القابلة للنسخ.
///
/// [includeSensitiveOptIn] لا يمرّره إلا مسار التصدير المشفّر:
/// عندها فقط تدخل مفاتيح الحمولة الحساسة التي وافق صاحبها صراحةً
/// بمفتاح شاشتها. النسخة العادية لا تحملها مهما كانت الموافقة.
Map<String, dynamic> backupSnapshotPrefs(
  SharedPreferences prefs, {
  bool includeSensitiveOptIn = false,
}) {
  final out = <String, dynamic>{};
  for (final key in prefs.getKeys()) {
    final optInKey = sensitiveBackupOptInKeys[key];
    if (optInKey != null) {
      if (!includeSensitiveOptIn || !(prefs.getBool(optInKey) ?? false)) {
        continue;
      }
    } else if (isBackupSecretKey(key)) {
      continue;
    }
    var v = sanitizeAudioBackupValue(key, prefs.get(key));
    if (_roundedCoordKeys.contains(key) && v is double) {
      v = _roundCoord3(v);
    }
    // الأنواع اللي JSON بيعرفها زي ما هي.
    if (v is String || v is bool || v is int || v is double) {
      out[key] = v;
    } else if (v is List<String>) {
      out[key] = v;
    }
  }
  return out;
}

/// حصر قيمة عددية مستعادة في نطاقها المعروف، أو null لتركها.
/// نسخة معدّلة يدويًا/قديمة قد تحمل حجم صوت ١٥٠٪ أو فرق هلال
/// ٩ أيام أو ساعة ٢٥: تُحصر هنا مرة واحدة بدل أن تنفجر في
/// منزلق/جدولة/شبكة تقويم لاحقًا.
int? _clampRestoredInt(String key, int value) {
  int clamp(int lo, int hi) => value.clamp(lo, hi);
  if (key == 'adhan_volume_pct') return clamp(0, 100);
  if (key == 'hijri_day_offset') return clamp(-2, 2);
  if (key == 'calendar_week_start') {
    // سبت (6) أو أحد (7) فقط؛ غيرهما يرجع للسبت الافتراضي.
    return value == DateTime.sunday ? DateTime.sunday : DateTime.saturday;
  }
  if (key.startsWith('prayer_offset_')) return clamp(-30, 30);
  if (key.startsWith('prayer_notif_') &&
      (key.endsWith('_before') || key.endsWith('_after'))) {
    return clamp(0, 120);
  }
  if (key == 'notif_after_prayer_mins') return clamp(0, 120);
  if (key.startsWith('notif_') && key.endsWith('_hour')) {
    return clamp(0, 23);
  }
  if (key.startsWith('notif_') && key.endsWith('_min')) return clamp(0, 59);
  return null;
}

/// أزواج إحداثيات الموقع: لا يُقبل نصف زوج ولا قيمة خارج
/// نطاق الأرض؛ نصف موقع مستعاد كان يخلط خط عرض جديدًا بخط
/// طول قديم فيحسب مواقيت لمدينة لا وجود لها.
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

/// يرجع الإعدادات من النسخة، ويرجّع عدد المفاتيح اللي اتطبّقت.
/// بيرفض أي مفتاح سرّي حتى لو موجود في الملف.
///
/// [allowSensitive] لا يمرّره إلا مسار استيراد نسخة كانت مشفّرة
/// وفُكّت بكلمة مرورها: عندها تُقبل الحمولة الحساسة (وجودها في
/// نسخة مشفّرة يعني صاحبها وافق وقت التصدير)، ولا تُسترجع معها
/// مفاتيح الموافقة نفسها فتبقى النسخ القادمة من هذا الجهاز
/// مستبعدة حتى موافقة جديدة.
Future<int> restoreBackupPrefs(
  SharedPreferences prefs,
  Map<dynamic, dynamic> data, {
  bool allowSensitive = false,
}) async {
  var applied = 0;
  // تحقق أزواج الموقع قبل أي تطبيق: زوج ناقص/فاسد يُترك كله
  // فيبقى موقع الجهاز الحالي كما هو.
  final invalidCoordKeys = <String>{
    for (final e in _coordPairs.entries)
      if (data.containsKey(e.key) &&
          (!_isValidCoord(e.key, data[e.key]) ||
              !_isValidCoord(e.value, data[e.value])))
        e.key,
  };
  for (final entry in data.entries) {
    final key = '${entry.key}';
    if (invalidCoordKeys.contains(key)) continue;
    if (sensitiveBackupOptInKeys.containsKey(key)) {
      if (!allowSensitive) continue;
    } else if (isBackupSecretKey(key)) {
      continue;
    }
    var v = sanitizeAudioBackupValue(key, entry.value);
    if (v is int) {
      v = _clampRestoredInt(key, v) ?? v;
    } else if (v is double && _clampRestoredInt(key, v.round()) != null) {
      // عدد صحيح مكتوب عشريًا في ملف معدّل: يُحصر ويُحفظ صحيحًا
      // كما تقرأه الشاشات (getInt) بدل تجاهله بصمت.
      v = _clampRestoredInt(key, v.round())!;
    }
    try {
      if (v is String) {
        await prefs.setString(key, v);
      } else if (v is bool) {
        await prefs.setBool(key, v);
      } else if (v is int) {
        await prefs.setInt(key, v);
      } else if (v is double) {
        // نسخة قديمة قد تحمل إحداثيات دقيقة — تُدوَّر عند الاستيراد أيضًا.
        await prefs.setDouble(
            key, _roundedCoordKeys.contains(key) ? _roundCoord3(v) : v);
      } else if (v is List) {
        await prefs.setStringList(key, v.map((e) => '$e').toList());
      } else {
        continue;
      }
      applied++;
    } catch (_) {
      // قيمة مش مقبولة: نتخطاها بدل ما الاسترجاع كله يفشل.
    }
  }
  return applied;
}
