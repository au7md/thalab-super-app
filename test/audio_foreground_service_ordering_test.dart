import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-01: سباق بدء/إيقاف الخدمة الأمامية كان يترك إشعارًا شبحيًا.
///
/// حرّاس `stop`/`detach` في الـcompanion كانوا يقرأون
/// `running`/`activeMode` — حالة تُحدَّث غير متزامن عند معالجة نية
/// START داخل الخدمة — فيسقطون نية الإيقاف إن وصلت قبل معالجة
/// البدء، ثم تُعالج نية البدء وتبقى الخدمة وإشعارها بعد أن أوقف
/// المستخدم التشغيل أو التسجيل. و`stopSelf()` بلا `startId` كان
/// يقتل الخدمة حتى لو نية بدء أحدث مرتبة بعد نية الإيقاف.
///
/// الإصلاح عقدًا: رغبة تُسجَّل متزامنًا لحظة الأمر قبل إرسال
/// النية، والخدمة تطبق أحدث رغبة عند معالجة كل نية، والإيقاف
/// الذاتي دائمًا بـ`stopSelf(startId)`. منذ AUD-02 الرغبة مجموعة
/// أنماط (`desiredModes`) لا نمط وحيد، فبدء موسيقى أثناء تسجيل
/// يُسجَّل ولا يُسقَط، وبقيت ثوابت الترتيب نفسها.
void main() {
  final source = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/'
    'AudioForegroundService.kt',
  ).readAsStringSync();

  test('لا حارس يسقط الإيقاف أو الفصل بناء على حالة غير متزامنة', () {
    expect(
      source.contains('if (!running || activeMode != mode) return'),
      isFalse,
      reason: 'حارس الحالة غير المتزامنة يسقط إيقافًا وصل قبل معالجة START',
    );
  });

  test('الرغبة تُسجَّل متزامنًا قبل إرسال نية الإيقاف أو الفصل', () {
    expect(source.contains('desiredModes'), isTrue);
    expect(source.contains('synchronized'), isTrue);
    final clearAt = source.indexOf('desiredModes.remove(mode)');
    final sendAt = source.indexOf('ctx.startService');
    expect(clearAt, greaterThanOrEqualTo(0));
    expect(
      sendAt,
      greaterThan(clearAt),
      reason: 'مسح الرغبة بعد إرسال النية يعيد السباق',
    );
  });

  test('بدء نمط أثناء آخر يُسجَّل في المجموعة ولا يُسقَط', () {
    expect(source.contains('desiredModes.add(mode)'), isTrue);
    expect(
      source.contains('desiredMode == MODE_REC) return'),
      isFalse,
      reason: 'إسقاط بدء الموسيقى أثناء التسجيل يتركها بلا حماية بعده',
    );
  });

  test('الإيقاف الذاتي دائمًا برقم البدء فلا يقتل نية أحدث مرتبة', () {
    expect(
      RegExp(r'stopSelf\(\)').hasMatch(source),
      isFalse,
      reason: 'stopSelf() بلا startId يقتل بدءًا أحدث مرتبًا بعد الإيقاف',
    );
    expect(
      'stopSelf(startId)'.allMatches(source).length,
      greaterThanOrEqualTo(3),
    );
  });

  test('معالجة START تطبق رغبة إيقاف أو فصل سبقتها', () {
    expect(source.contains('desiredDetach'), isTrue);
    expect(
      source.contains('if (desired.isNotEmpty())'),
      isTrue,
      reason: 'نية بدء عولجت بعد تسجيل إيقافها كانت تترك إشعارًا شبحيًا',
    );
  });
}
