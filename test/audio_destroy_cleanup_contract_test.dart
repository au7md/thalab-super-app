import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-24: إغلاق النشاط كان يترك خدمة أمامية وإشعار وسائط
/// شبحيين.
///
/// `onDestroy` يحرر جلسة الوسائط والمسجل وسبحة الصوت، لكنه لا
/// يوقف `AudioForegroundService` ولا يلغي إشعاري التشغيل
/// والتسجيل: الصوت يقف بإغلاق التطبيق (تأكيد هاتف أحمد
/// 2026-12-28) ويبقى إشعار تشغيل بأزرار ميتة وحماية أمامية
/// بلا مشغل إن بقيت العملية حية بعد النشاط.
///
/// الإصلاح عقدًا: عند إغلاق حقيقي (لا إعادة تهيئة) يوقف
/// النشاط نمطي الخدمة ويلغي الإشعارين قبل تحرير الجلسة.
void main() {
  final source = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  ).readAsStringSync();
  final destroyAt = source.indexOf('override fun onDestroy()');
  final destroyBody = destroyAt < 0 ? '' : source.substring(destroyAt);

  test('إغلاق النشاط يوقف نمطي الخدمة الأمامية', () {
    expect(destroyAt, greaterThanOrEqualTo(0));
    expect(
      destroyBody.contains(
        'AudioForegroundService.stop(this, AudioForegroundService.MODE_PLAY)',
      ),
      isTrue,
      reason: 'حماية تشغيل بلا مشغل بعد إغلاق النشاط',
    );
    expect(
      destroyBody.contains(
        'AudioForegroundService.stop(this, AudioForegroundService.MODE_REC)',
      ),
      isTrue,
      reason: 'حماية تسجيل بلا مسجل بعد إغلاق النشاط',
    );
  });

  test('إغلاق النشاط يلغي إشعاري التشغيل والتسجيل', () {
    expect(
      destroyBody.contains('cancel(9092)'),
      isTrue,
      reason: 'إشعار وسائط شبحي بأزرار ميتة',
    );
    expect(
      destroyBody.contains('cancel(9091)'),
      isTrue,
      reason: 'إشعار تسجيل شبحي بعد إيقاف المسجل',
    );
  });

  test('إعادة التهيئة لا تقتل حماية جارية', () {
    expect(
      destroyBody.contains('isChangingConfigurations'),
      isTrue,
      reason: 'تدوير أو تغيير تهيئة يعيد بناء النشاط والمشغل باقٍ',
    );
  });
}
