import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-11: موضع إشعار الموسيقى لا يُصحَّح دوريًا.
///
/// دفع إشعار الوسائط في الصوتيات كان عند الأحداث فقط (تشغيل/
/// إيقاف/مقطع/مدة)، فأي انحراف بين موضع `PlaybackState` المعلن
/// والموضع الفعلي (تأخر بدء، قفزة، سرعة) يبقى في إشعار الجهاز
/// وقفل الشاشة حتى الحدث التالي. التلاوات تصحح كل 15 ثانية أثناء
/// التشغيل؛ الصوتيات لم تكن تفعل.
///
/// الإصلاح عقدًا: مستمع الموضع يدفع الإشعار دوريًا أثناء التشغيل
/// وحده، وكل دفع (حدثي أو دوري) يختم وقت آخر دفع فلا يفيض الدفع.
void main() {
  final controller = File('lib/features/music/music_controller.dart')
      .readAsStringSync();
  final library = File('lib/features/music/music_controller_library.dart')
      .readAsStringSync();
  final media = File('lib/features/music/music_controller_media.dart')
      .readAsStringSync();

  final positionAt = library.indexOf('player.positionStream.listen');
  final durationAt = library.indexOf('player.durationStream.listen');
  final positionBody = (positionAt < 0 || durationAt <= positionAt)
      ? ''
      : library.substring(positionAt, durationAt);

  test('مستمع الموضع يدفع الإشعار دوريًا أثناء التشغيل وحده', () {
    expect(positionAt, greaterThanOrEqualTo(0));
    expect(
      positionBody.contains('player.playing'),
      isTrue,
      reason: 'موضع موقوف ثابت؛ الدفع الدوري للتشغيل وحده',
    );
    expect(
      positionBody.contains(
        'difference(_lastMediaPush) >= const Duration(seconds: 15)',
      ),
      isTrue,
      reason: 'بلا تصحيح دوري يبقى انحراف موضع الإشعار حتى حدث تالٍ',
    );
    expect(
      positionBody.contains('_pushNotification()'),
      isTrue,
      reason: 'التصحيح الدوري يدفع إشعار الوسائط نفسه بموضعه الحالي',
    );
  });

  test('كل دفع يختم وقت آخر دفع فلا يفيض الدوري بعد الحدثي', () {
    final pushAt = media.indexOf('void _pushNotification()');
    final stampAt = media.indexOf('_lastMediaPush = DateTime.now()');
    final invokeAt = media.indexOf("invoke<bool>('updateMediaNotification'");
    expect(pushAt, greaterThanOrEqualTo(0));
    expect(
      stampAt,
      greaterThan(pushAt),
      reason: 'ختم وقت الدفع داخل _pushNotification نفسها',
    );
    expect(
      stampAt,
      lessThan(invokeAt),
      reason: 'الختم قبل الإرسال حتى لا يلحقه دفع دوري فوري',
    );
  });

  test('وقت آخر دفع يبدأ من الصفر فلا يتأخر أول تصحيح', () {
    expect(
      controller.contains(
        'DateTime _lastMediaPush = DateTime.fromMillisecondsSinceEpoch(0);',
      ),
      isTrue,
    );
  });
}
