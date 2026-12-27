import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-02: نمط وحيد للخدمة الأمامية كان يقتل حماية الطرف الآخر.
///
/// `activeMode` الوحيد وحرّاسه: بدء تسجيل أثناء موسيقى يخطف
/// الإشعار والنوع، فإيقاف التسجيل يوقف الخدمة كلها والموسيقى
/// الجارية بلا حماية ولا إشعار أمامي؛ وبدء موسيقى أثناء تسجيل
/// كان يُسقَط أصلًا فلا حماية لها بعد انتهاء التسجيل.
///
/// الإصلاح عقدًا: مجموعة أنماط مرغوبة تُسجَّل متزامنًا، ونوع
/// خدمة مركب من المجموعة كلها، وإنهاء نمط يبقي حماية الباقي
/// ويعيد إعلانها بنوعه وحده.
void main() {
  final source = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/'
    'AudioForegroundService.kt',
  ).readAsStringSync();
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  test('الأنماط مجموعة مرغوبة لا نمط وحيد', () {
    expect(source.contains('desiredModes'), isTrue);
    expect(
      source.contains('var activeMode:'),
      isFalse,
      reason: 'نمط مطبق وحيد لا يمثل تشغيلًا وتسجيلًا معًا',
    );
    expect(
      source.contains('desiredMode == MODE_REC) return'),
      isFalse,
      reason: 'إسقاط بدء الموسيقى أثناء التسجيل يتركها بلا حماية بعده',
    );
  });

  test('نوع الخدمة مركب من المجموعة ويُعلن في المانيفست', () {
    expect(
      source.contains('TYPE_MEDIA_PLAYBACK or TYPE_MICROPHONE'),
      isTrue,
      reason: 'تشغيل وتسجيل معًا يحتاجان النوعين معًا',
    );
    expect(manifest.contains('mediaPlayback|microphone'), isTrue);
  });

  test('إنهاء نمط يبقي حماية الباقي بدل إيقاف الخدمة كلها', () {
    expect(
      source.contains('if (desired.isNotEmpty())'),
      isTrue,
      reason: 'إيقاف التسجيل كان يقتل حماية موسيقى جارية',
    );
  });

  test('إنهاء نمط يُسجَّل في المجموعة قبل إرسال نيته', () {
    final removeAt = source.indexOf('desiredModes.remove(mode)');
    final sendAt = source.indexOf('ctx.startService');
    expect(removeAt, greaterThanOrEqualTo(0));
    expect(
      sendAt,
      greaterThan(removeAt),
      reason: 'تسجيل الإنهاء بعد إرسال النية يعيد سباق AUD-01',
    );
  });

  test('الإيقاف الذاتي برقم البدء ولا يحدث وباقٍ مرغوب', () {
    expect(RegExp(r'stopSelf\(\)').hasMatch(source), isFalse);
    expect(
      'stopSelf(startId)'.allMatches(source).length,
      greaterThanOrEqualTo(3),
    );
  });
}
