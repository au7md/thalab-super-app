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
const Set<String> _deviceLocalKeys = <String>{
  'error_log_v1',
  'notif_last_error',
  'last_audio_path',
  // سجل رموز QR قد يحمل كلمات سر واي فاي وبيانات اتصال بنص عادي:
  // يبقى على الجهاز ولا يدخل ملف نسخة غير مشفّر أبدًا.
  'qr_history_v1',
  'thalab_recent_tools',
};

/// هل المفتاح ده ممنوع يدخل النسخة الاحتياطية (سرّي أو محلي للجهاز)؟
bool isBackupSecretKey(String key) {
  final k = key.toLowerCase();
  if (_vaultContentKeys.contains(k)) return true;
  if (_deviceLocalKeys.contains(k)) return true;
  for (final p in _secretPrefixes) {
    if (k.startsWith(p) || k.contains('_$p')) return true;
  }
  return false;
}

/// يلتقط كل إعدادات التطبيق القابلة للنسخ.
Map<String, dynamic> backupSnapshotPrefs(SharedPreferences prefs) {
  final out = <String, dynamic>{};
  for (final key in prefs.getKeys()) {
    if (isBackupSecretKey(key)) continue;
    final v = prefs.get(key);
    // الأنواع اللي JSON بيعرفها زي ما هي.
    if (v is String || v is bool || v is int || v is double) {
      out[key] = v;
    } else if (v is List<String>) {
      out[key] = v;
    }
  }
  return out;
}

/// يرجع الإعدادات من النسخة، ويرجّع عدد المفاتيح اللي اتطبّقت.
/// بيرفض أي مفتاح سرّي حتى لو موجود في الملف.
Future<int> restoreBackupPrefs(
    SharedPreferences prefs, Map<dynamic, dynamic> data) async {
  var applied = 0;
  for (final entry in data.entries) {
    final key = '${entry.key}';
    if (isBackupSecretKey(key)) continue;
    final v = entry.value;
    try {
      if (v is String) {
        await prefs.setString(key, v);
      } else if (v is bool) {
        await prefs.setBool(key, v);
      } else if (v is int) {
        await prefs.setInt(key, v);
      } else if (v is double) {
        await prefs.setDouble(key, v);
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
