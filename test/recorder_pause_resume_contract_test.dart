import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AUD-23: pause/resume بلا مسجل كانا نجاحًا شبحيًا من الإشعار.
///
/// الداخليتان ترجعان false بلا مسجل (وقناة Dart تحترم ذلك)، لكن
/// مستقبل فعل الإشعار كان يبث `paused`/`resumed` بلا شرط معتمدًا
/// على `isRecPaused` وحده: بلا مسجل يُبث `resumed` فيستأنف عدّاد
/// Dart شبحيًا، وفشل pause/resume فعلي يُعلن عكسه. الإصلاح:
/// لا حدث نجاح إلا إذا رجعت الداخلية true.
void main() {
  final kt = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  ).readAsStringSync();

  String receiverBlock() {
    final start = kt.indexOf('"THALAB_REC_PAUSE_RESUME"');
    final end = kt.indexOf('"THALAB_REC_STOP_SAVE"', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    return kt.substring(start, end);
  }

  String internal(String name, String next) {
    final start = kt.indexOf('private fun $name(): Boolean');
    final end = kt.indexOf(next, start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    return kt.substring(start, end);
  }

  test('pause/resume return false with no recorder', () {
    expect(
      internal('pauseRecordingInternal', 'private fun resumeRecordingInternal'),
      contains('if (mediaRecorder == null) return false'),
    );
    expect(
      internal(
        'resumeRecordingInternal',
        'private data class StoppedRecording',
      ),
      contains('if (mediaRecorder == null) return false'),
    );
    // قناة Dart تستلم النتيجة نفسها لا نجاحًا مفترضًا.
    expect(
      kt,
      contains('"pauseRecord" -> result.success(pauseRecordingInternal())'),
    );
    expect(
      kt,
      contains('"resumeRecord" -> result.success(resumeRecordingInternal())'),
    );
  });

  test('notification pause/resume emits success only when it succeeded', () {
    final block = receiverBlock();
    // النتيجة تُمسك وتُشترط قبل بث الحدث.
    expect(block, contains('val ok ='));
    final guardAt = block.indexOf('if (ok)');
    final emitAt = block.indexOf('onRecNotificationAction');
    expect(guardAt, greaterThanOrEqualTo(0));
    expect(emitAt, greaterThan(guardAt));
  });
}
