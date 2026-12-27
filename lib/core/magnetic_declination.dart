import 'package:flutter/services.dart';

import './error_log.dart';

/// الانحراف المغناطيسي المحلي (magnetic declination) من
/// GeomagneticField الأصلي في أندرويد عبر قناة صغيرة — بلا أي
/// dependency جديد وبلا permission (حساب نموذج مغناطيسي من
/// الإحداثيات والوقت، لا يقرأ حساسًا ولا موقعًا).
///
/// بوصلة الهاتف تقرأ الشمال المغناطيسي واتجاه القبلة محسوب من
/// الشمال الحقيقي؛ الفرق بينهما في مصر نحو ٤٫٥° شرقًا، أي بقدر
/// حدّ محاذاة القبلة كله تقريبًا. القيمة الموجبة شرقية والسالبة
/// غربية، على اصطلاح GeomagneticField نفسه.
class MagneticDeclination {
  MagneticDeclination._();

  static const channelName = 'com.au7md.thalab_app/geomagnetic';
  static const _channel = MethodChannel(channelName);

  /// انحراف الموقع بالدرجات، أو null عند أي فشل (منصة بلا قناة،
  /// إحداثيات خارج النطاق، قيمة غير منتهية) فيبقى المستدعي على
  /// قراءة البوصلة بلا تصحيح بدل أن تنهار الشاشة.
  static Future<double?> declinationDeg(double lat, double lng) async {
    if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) {
      return null;
    }
    try {
      final value = await _channel.invokeMethod<double>('declination', {
        'lat': lat,
        'lng': lng,
      });
      if (value == null || !value.isFinite || value.abs() > 180) {
        return null;
      }
      return value;
    } catch (e) {
      ErrorLog.instance.record(
        'platform: geomagnetic declination channel unavailable',
        StackTrace.current,
        kind: 'platform',
        where: 'platform:geomagnetic-declination',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }
}
