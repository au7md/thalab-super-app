import 'package:flutter/services.dart';

/// نسخ سر إلى الحافظة بعلم EXTRA_IS_SENSITIVE (أندرويد 13+)
/// عبر قناة أصلية صغيرة: معاينة الحافظة في النظام لا تعرض
/// السر نفسه. حافظة Flutter العادية لا تحمل العلم.
///
/// طرف أصلي أقدم بلا القناة: رجوع للنسخ العادي بدل فشل
/// النسخ نفسه، فالمسح المؤقّت عند المستدعي يبقى الحماية.
abstract final class SensitiveClipboard {
  static const MethodChannel _channel = MethodChannel(
    'com.au7md.thalab_app/sensitive_clipboard',
  );

  static Future<void> copy(String text) async {
    try {
      await _channel.invokeMethod<void>('copy', {'text': text});
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: text));
    } on PlatformException {
      await Clipboard.setData(ClipboardData(text: text));
    }
  }
}
