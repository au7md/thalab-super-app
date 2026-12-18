import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// اهتزاز موحّد يحترم مفتاح «الاهتزاز التفاعلي» في الإعدادات.
///
/// المفتاح يُقرأ حيًا من التخزين عند كل اهتزاز (لا نسخة مخزّنة
/// في الذاكرة قد تتقادم بعد استعادة نسخة احتياطية أو تبديل من
/// شاشة أخرى)، فما يعد به المفتاح هو ما يحدث فعلًا: مفعّل يعني
/// اهتزازًا عند الضغط والتنقل والتبديل، ومطفأ يعني صمتًا تامًا
/// من هذا المسار. (للتسبيح وضع اهتزازه الخاص داخل رفيق.)
class Haptics {
  Haptics._();

  static const String prefKey = 'settings_haptic';

  static Future<bool> _on() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefKey) ?? true;
  }

  /// حفظ قرار المستخدم فورًا حتى يقرأه الاهتزاز التالي مباشرة.
  static Future<void> setEnabled(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefKey, v);
  }

  static Future<void> lightImpact() async {
    if (await _on()) await HapticFeedback.lightImpact();
  }

  static Future<void> mediumImpact() async {
    if (await _on()) await HapticFeedback.mediumImpact();
  }

  static Future<void> heavyImpact() async {
    if (await _on()) await HapticFeedback.heavyImpact();
  }

  static Future<void> selectionClick() async {
    if (await _on()) await HapticFeedback.selectionClick();
  }
}
