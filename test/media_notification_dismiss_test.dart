import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-09: إشعار الوسائط الموقوف قابل للمسح بلا deleteIntent،
/// فمسحه يترك جلسة نشطة وملكية معلّقة بلا إشعار؛ ورؤيته عامة
/// دائمًا فتظهر العناوين على قفل الشاشة رغم إعداد المستخدم.
void main() {
  final kt = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  ).readAsStringSync();

  String showMedia() {
    final start = kt.indexOf('private fun showMediaNotification');
    final end = kt.indexOf('private fun pauseRecordingInternal', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    return kt.substring(start, end);
  }

  test('paused media notification dismissal stops the session owner', () {
    final show = showMedia();
    // deleteIntent على الإشعار نفسه بنية مسح مخصصة.
    expect(show, contains('setDeleteIntent'));
    expect(show, contains('THALAB_MEDIA_DISMISSED'));
    // المستقبل مسجّل لها ويحوّلها لفعل stop الموجود أصلًا، فيصل
    // مالك الجلسة وحده (موسيقى: stopAndClear، تلاوة: حفظ الموضع
    // وإخفاء الإشعار وتحرير الملكية).
    expect(kt, contains('addAction("THALAB_MEDIA_DISMISSED")'));
    expect(
      kt,
      contains(
        '"THALAB_MEDIA_DISMISSED" -> '
        'studioChannel?.invokeMethod("onMediaAction", "stop")',
      ),
    );
  });

  test('media notification respects the lockscreen setting', () {
    final show = showMedia();
    // PRIVATE: إعداد قفل الشاشة عند المستخدم يحسم إظهار المحتوى
    // أو إخفاءه؛ PUBLIC كانت تفرض العنوان والغلاف دائمًا.
    expect(show, contains('setVisibility(Notification.VISIBILITY_PRIVATE)'));
    expect(show, isNot(contains('VISIBILITY_PUBLIC')));
  });
}
