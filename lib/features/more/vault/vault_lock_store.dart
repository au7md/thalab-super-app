import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تخزين أعلام القفل في التخزين الآمن بدل SharedPreferences العادي
/// (منقول من vault_screen.dart — البند 7: تقسيم الملفات الكبيرة).
class VaultLockStore {
  static const _s = FlutterSecureStorage();

  static Future<int> getInt(SharedPreferences prefs, String key) async {
    try {
      final v = await _s.read(key: key).timeout(const Duration(seconds: 3));
      if (v != null) return int.tryParse(v) ?? 0;
    } catch (e) {
      debugPrint('vault_screen.dart: read secure-storage flag failed: $e');
    }
    final old = prefs.getInt(key);
    if (old != null) {
      await setInt(prefs, key, old);
      await prefs.remove(key);
    }
    return old ?? 0;
  }

  static Future<void> setInt(SharedPreferences prefs, String key, int v) async {
    try {
      await _s.write(key: key, value: '$v').timeout(const Duration(seconds: 3));
      await prefs.remove(key);
    } catch (_) {
      await prefs.setInt(key, v); // لا نفقد الحماية إذا تعذّر التخزين الآمن
    }
  }

  static Future<void> clear(SharedPreferences prefs, String key) async {
    try {
      await _s.delete(key: key).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('vault_screen.dart: delete secure-storage flag failed: $e');
    }
    await prefs.remove(key);
  }
}
