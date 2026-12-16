import 'package:flutter/services.dart';

/// إبقاء الشاشة مستيقظة أثناء عرض شاشة بعينها (القبلة) عبر
/// FLAG_KEEP_SCREEN_ON على الناحية الأصلية — بلا أي حزمة إضافية
/// وبلا إذن WAKE_LOCK. العلم مرتبط بنافذة النشاط، فالمستدعي مسؤول
/// عن إطفائه عند مغادرة الشاشة أو ذهاب التطبيق للخلفية.
class ScreenAwake {
  ScreenAwake._();

  static const channelName = 'com.au7md.thalab_app/screen_awake';
  static const _channel = MethodChannel(channelName);

  static Future<void> apply(bool on) async {
    try {
      await _channel.invokeMethod<void>('set', on);
    } catch (_) {
      // منصة بلا دعم (اختبارات/غير أندرويد): نتجاهل بهدوء.
    }
  }
}
