import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();

  test('العتاد الاختياري معلن uses-feature غير مطلوب', () {
    // أذونات RECORD_AUDIO وACCESS_FINE_LOCATION تفرض ضمنيًا على
    // المتجر أن الميكروفون وGPS مطلوبان، فيُحجب التطبيق عن أجهزة
    // بدونهما رغم أن التسجيل والموقع الدقيق ركنان اختياريان
    // (الموقع اليدوي بديل قائم، وبقية التطبيق يعمل بلا ميكروفون).
    // البصمة كذلك: الخزنة تفتح بالرمز وحده والبصمة تفعيل صريح.
    for (final feature in [
      'android.hardware.microphone',
      'android.hardware.location.gps',
      'android.hardware.fingerprint',
    ]) {
      expect(
        manifest,
        contains(
          '<uses-feature android:name="$feature" '
          'android:required="false" />',
        ),
        reason: '$feature لازم يُعلن اختياريًا حتى لا يُحجب التطبيق',
      );
    }
  });

  test('لا uses-feature مطلوب يحجب أجهزة بلا عتاد اختياري', () {
    expect(manifest, isNot(contains('android:required="true"')));
  });

  test('supportsRtl صريح على application', () {
    // التطبيق عربي أولًا وRTL فعلي؛ الإعلان الصريح يمنع أي اعتماد
    // على افتراضي يختلف باختلاف targetSdk أو أدوات الدمج.
    final application = RegExp(
      r'<application[^>]*>',
      dotAll: true,
    ).firstMatch(manifest)!.group(0)!;
    expect(application, contains('android:supportsRtl="true"'));
  });
}
