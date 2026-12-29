import 'package:flutter/services.dart';

import './error_log.dart';

/// المساحة الحرة على تخزين التطبيق الداخلي (StatFs في
/// MainActivity)، لبوابة ما قبل التنزيلات الكبيرة. بلا إذن
/// جديد: مساحة مجلد التطبيق نفسه. منصة بلا قناة ترجع null
/// فيُعامل الحال كمجهول لا كصفر.
abstract final class StorageSpace {
  static const _channel = MethodChannel('com.au7md.thalab_app/storage');

  static Future<int?> freeBytes() async {
    try {
      return await _channel.invokeMethod<int>('freeBytes');
    } catch (e) {
      ErrorLog.instance.record(
        'platform: storage channel unavailable',
        StackTrace.current,
        kind: 'platform',
        where: 'platform:storage-space',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }
}
