import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// منع لقطات الشاشة وإخفاء الشاشة في قائمة التطبيقات الأخيرة (FLAG_SECURE)
/// أثناء فتح الخزنة. الإعداد قابل للتغيير من الإعدادات، والافتراضي: مفعّل.
class ScreenSecure {
  ScreenSecure._();
  static const prefKey = 'vault_screen_secure';
  static const _channel = MethodChannel('com.au7md.thalab_app/screen_secure');

  static Future<bool> enabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefKey) ?? true;
  }

  static Future<void> setEnabled(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefKey, v);
  }

  static Future<void> apply(bool on) async {
    try {
      await _channel.invokeMethod<void>('set', on);
    } catch (_) {
      // منصة بلا دعم (اختبارات/آيفون): نتجاهل بهدوء.
    }
  }
}
