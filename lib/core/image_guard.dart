import 'dart:typed_data';

import 'package:image/image.dart' as img;

import './error_log.dart';

/// فحص أبعاد صورة من ترويستها قبل فكّ بكسلاتها: ملف صغير مضغوط
/// قد يعلن أبعادًا عملاقة (قنبلة فك ضغط) فينهار التطبيق عند
/// [img.decodeImage] قبل أن يصل أي فحص لاحق لعدد البكسلات.
/// يعيد false لو تعذّر قراءة الترويسة أو تجاوزت الأبعاد [maxPixels]
/// أو أي بُعد مفرد [maxSide] (صورة شريطية ١×١٠٠ مليون مثلًا).
bool imageWithinPixelBudget(
  Uint8List bytes, {
  required int maxPixels,
  int maxSide = 32768,
}) {
  try {
    final decoder = img.findDecoderForData(bytes);
    if (decoder == null) return false;
    final info = decoder.startDecode(bytes);
    if (info == null) return false;
    final w = info.width;
    final h = info.height;
    if (w <= 0 || h <= 0 || w > maxSide || h > maxSide) return false;
    return w * h <= maxPixels;
  } catch (e) {
    ErrorLog.instance.record(
      'media: image guard decode failed',
      StackTrace.current,
      kind: 'media',
      where: 'media:image-guard-decode',
      errorType: '${e.runtimeType}',
    );
    return false;
  }
}
