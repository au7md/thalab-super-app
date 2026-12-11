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

/// هل المفتاح ده سرّي (وممنوع يدخل النسخة الاحتياطية)؟
bool isBackupSecretKey(String key) {
  final k = key.toLowerCase();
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
