import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/recorder_controller.dart';

/// AUD-06: حالة المسجل كانت محبوسة في الشاشة — إيقاف/حفظ من
/// الإشعار بلا شاشة مفتوحة يضيع الحالة والفصول، وشاشة جديدة لا
/// تعرف أن تسجيلًا جاريًا. العقد: مصدر حالة واحد يستمع دائمًا
/// ويزامن من الأصلي.
void main() {
  test('أحداث الإشعار تحدّث الحالة وتحفظ الفصول بلا شاشة', () async {
    final actions = StreamController<String>.broadcast();
    final saved = <String, List<int>>{};
    final c = RecorderController(
      actions: actions.stream,
      saveBookmarks: (path, marks) async => saved[path] = marks,
    );
    c.markStarted(title: 'تسجيل_1');
    c.addBookmark(7);
    expect(c.isRecording, isTrue);
    expect(c.isPaused, isFalse);

    actions.add('paused');
    await pumpEventQueue();
    expect(c.isPaused, isTrue);

    actions.add('resumed');
    await pumpEventQueue();
    expect(c.isPaused, isFalse);

    actions.add('stopped:/music/تسجيل_1.m4a');
    await pumpEventQueue();
    expect(c.isRecording, isFalse);
    expect(c.isPaused, isFalse);
    expect(saved['/music/تسجيل_1.m4a'], <int>[7]);
    expect(c.bookmarksSec, isEmpty);
    await actions.close();
  });

  test('إلغاء من الإشعار يصفّر الحالة والفصول', () async {
    final actions = StreamController<String>.broadcast();
    final c = RecorderController(actions: actions.stream);
    c.markStarted(title: 'تسجيل_2');
    c.addBookmark(3);
    actions.add('cancelled');
    await pumpEventQueue();
    expect(c.isRecording, isFalse);
    expect(c.bookmarksSec, isEmpty);
    expect(c.elapsed.value, Duration.zero);
    await actions.close();
  });

  test('المزامنة من الأصلي تتبنى تسجيلًا جاريًا وتصفّر المنتهي', () async {
    var native = <String, Object?>{
      'recording': true,
      'paused': true,
      'elapsedMs': 65000,
      'title': 'تسجيل_3',
    };
    final c = RecorderController(
      actions: const Stream<String>.empty(),
      invoke: (method, [args]) async =>
          method == 'getRecordState' ? native : null,
    );
    await c.syncFromNative();
    expect(c.isRecording, isTrue);
    expect(c.isPaused, isTrue);
    expect(c.title, 'تسجيل_3');
    expect(c.elapsed.value, const Duration(seconds: 65));

    native = <String, Object?>{'recording': false};
    await c.syncFromNative();
    expect(c.isRecording, isFalse);
    expect(c.elapsed.value, Duration.zero);
  });

  test('عقد: الشاشة لا تملك الحالة ولا تستمع للإشعار مباشرة', () {
    final screen = File('lib/features/music/voice_recorder_screen.dart')
        .readAsStringSync();
    final flow = File('lib/features/music/voice_recorder_flow_part.dart')
        .readAsStringSync();
    final kotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();
    expect(screen, isNot(contains('bool _isRecording')));
    expect(screen, isNot(contains('recActions.listen')));
    expect(flow, isNot(contains('_onRecAction')));
    expect(kotlin, contains('"getRecordState" ->'));
  });
}
