import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import './error_log.dart';

/// منع لقطات الشاشة وإخفاء الشاشة في قائمة التطبيقات الأخيرة (FLAG_SECURE)
/// أثناء فتح الخزنة. الإعداد قابل للتغيير من الإعدادات، والافتراضي: مفعّل.
class ScreenSecure {
  ScreenSecure._();
  static const prefKey = 'vault_screen_secure';
  static const _channel = MethodChannel('com.au7md.thalab_app/screen_secure');

  /// حالة العلم المطبّقة فعلًا على النافذة (M-07): تنقلب متزامنًا
  /// لحظة الأمر قبل نداء القناة، فلا يكرر الحارس نفس الأمر،
  /// ويعرف dispose هل يوجد علم يلغيه أصلًا — بما فيه تفعيل
  /// المستخدم من داخل الخزنة بعد إطفاء افتراضي.
  static bool _applied = false;
  static bool get applied => _applied;

  static Future<bool> enabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefKey) ?? true;
  }

  static Future<void> setEnabled(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefKey, v);
  }

  static Future<void> apply(bool on) async {
    if (_applied == on) return;
    _applied = on;
    try {
      await _channel.invokeMethod<void>('set', on);
    } catch (e) {
      ErrorLog.instance.record(
        'platform: screen secure channel unavailable',
        StackTrace.current,
        kind: 'platform',
        where: 'platform:screen-secure',
        errorType: '${e.runtimeType}',
      );
      // منصة بلا دعم (اختبارات/آيفون): نتجاهل بهدوء.
    }
  }
}
