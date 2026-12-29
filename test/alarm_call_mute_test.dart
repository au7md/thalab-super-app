import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// ADH-12 (P3): المنبّه كان يرن بكامل صوته فوق مكالمة جارية
// (USAGE_ALARM بلا أي فحص مكالمة في AlarmService)، فيطغى على
// المكالمة ويسمعه الطرف الآخر. القرار الأصغر الآمن، على سابقة
// الأذان نفسه: كتم الصوت وحده أثناء المكالمة، وبقاء الاهتزاز
// والإشعار وسقف العشر دقائق كما هي، وعودة الصوت عند مستواه
// المتدرّج الحالي فور انتهاء المكالمة. لا إلغاء للرنين ولا
// تأجيل له، فلا يضيع منبّه.
void main() {
  final src = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/AlarmSystem.kt',
  ).readAsStringSync();
  // خدمة الرنين وحدها: المعاينة الصريحة من المستخدم خارج القرار.
  final service = src.substring(
    src.indexOf('class AlarmService'),
    src.indexOf('object AlarmChannel'),
  );

  test('كشف المكالمة بوضع الصوت نفسه المستعمل في الأذان، بلا permission', () {
    expect(service, contains('AudioManager.MODE_IN_CALL'));
    expect(service, contains('AudioManager.MODE_IN_COMMUNICATION'));
    expect(service, contains('private fun isInCall()'));
    expect(service, contains('private var callMuted = false'));
  });

  test('بدء الرنين أثناء مكالمة يبدأ صامتًا لا يصرخ ثم يُكتم', () {
    final play = service.substring(service.indexOf('private fun play('));
    final muteCheck = play.indexOf('callMuted = isInCall()');
    final firstVolume = play.indexOf('mp.setVolume(initial, initial)');
    expect(muteCheck, greaterThanOrEqualTo(0));
    expect(firstVolume, greaterThan(muteCheck));
    expect(play, contains('if (callMuted) 0f else'));
  });

  test('مراقب دوري يكتم عند بدء مكالمة ويرجّع الصوت عند انتهائها', () {
    expect(service, contains('private val callWatcher'));
    expect(service, contains('handler.postDelayed(this, 1000L)'));
    expect(service, contains('handler.post(callWatcher)'));
    // التدرّج يمرّ بالحجم الفعلي فلا يفكّ كتمَ المكالمة من خلف المراقب.
    final ramp = service.substring(service.indexOf('private fun rampVolume()'));
    expect(ramp, contains('applyVolume()'));
    expect(service, contains('private fun applyVolume()'));
    expect(
      service,
      contains('val v = if (callMuted) 0f else volumeStep / 10f * maxVolume'),
    );
  });

  test('الرنين نفسه لا يُلغى ولا يؤجَّل: اهتزاز وإشعار وسقف باقون', () {
    expect(service, contains('vibrate(e.vibration)'));
    expect(service, contains('AlarmNotifier.ringing(this, e)'));
    expect(
      service,
      contains('handler.postDelayed({ stopRinging(confirmed = false) }'),
    );
    expect(service, contains('10 * 60 * 1000L'));
    // التنظيف يصفّر علم الكتم فلا يتسرّب لرنين تالٍ.
    final cleanup = service.substring(service.indexOf('private fun cleanup('));
    expect(cleanup, contains('callMuted = false'));
  });
}
