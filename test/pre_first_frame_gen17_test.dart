import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/boot_services.dart';

/// GEN-17: انتظار ما قبل أول إطار. كان سقف التحميلات (2ث)
/// ثم سقف حمولة الفتح (700ms) بالتتابع = حتى 2.7ث شاشة
/// بيضاء في أسوأ حال. الحمولة مستقلة عن الإعدادات، فتعمل
/// معها بالتوازي، والسقوف أقصر: أسوأ حال 1ث، والمسار
/// السليم لا ينتظر إلا أبطأ مهمة فعلية.
void main() {
  test('السقوف الافتراضية: أسوأ انتظار قبل أول إطار ثانية واحدة', () {
    expect(
      preFirstFrameLoadTimeout,
      lessThanOrEqualTo(const Duration(seconds: 1)),
    );
    expect(
      preFirstFramePayloadTimeout,
      lessThanOrEqualTo(preFirstFrameLoadTimeout),
    );
  });

  test('الحمولة تُجلب بالتوازي مع التحميلات لا بعدها', () async {
    final loadGate = Completer<void>();
    var payloadStarted = false;
    final done = runPreFirstFrame(
      loads: {'theme': () => loadGate.future},
      fetchPayload: () async {
        payloadStarted = true;
        return 'adhan:maghrib:1';
      },
    );
    // الحمولة بدأت رغم أن التحميل لم يكتمل بعد: لا تتابع.
    await Future<void>.delayed(Duration.zero);
    expect(payloadStarted, isTrue);
    loadGate.complete();
    expect(await done, 'adhan:maghrib:1');
  });

  test('تحميل معلّق لا يحجب الحمولة ولا يتجاوز سقفه', () async {
    final errors = <String>[];
    final sw = Stopwatch()..start();
    final payload = await runPreFirstFrame(
      loads: {'theme': () => Completer<void>().future},
      fetchPayload: () async => 'prayer',
      loadTimeout: const Duration(milliseconds: 60),
      payloadTimeout: const Duration(milliseconds: 60),
      onError: (label, e, s) => errors.add(label),
    );
    sw.stop();
    expect(payload, 'prayer');
    expect(errors, ['theme']);
    // سقف واحد لا مجموع سقفين متتابعين بهامش سخي للجدولة.
    expect(sw.elapsedMilliseconds, lessThan(500));
  });

  test('حمولة معلّقة أو رامية لا تحجب التحميلات ولا ترمي', () async {
    final errors = <String>[];
    var loaded = false;
    final payload = await runPreFirstFrame(
      loads: {'locale': () async => loaded = true},
      fetchPayload: () => Completer<String?>().future,
      loadTimeout: const Duration(milliseconds: 60),
      payloadTimeout: const Duration(milliseconds: 60),
      onError: (label, e, s) => errors.add(label),
    );
    expect(payload, isNull);
    expect(loaded, isTrue);
    expect(errors, ['initial-payload']);

    final payload2 = await runPreFirstFrame(
      loads: const {},
      fetchPayload: () async => throw StateError('channel boom'),
      onError: (label, e, s) => errors.add(label),
    );
    expect(payload2, isNull);
    expect(errors, ['initial-payload', 'initial-payload']);
  });

  test('فشل تحميل لا يمنع باقي التحميلات ولا الحمولة', () async {
    final calls = <String>[];
    final errors = <String>[];
    final payload = await runPreFirstFrame(
      loads: {
        'prayer': () async {
          calls.add('prayer');
          throw StateError('prefs boom');
        },
        'theme': () async => calls.add('theme'),
      },
      fetchPayload: () async => 'alarm:1',
      onError: (label, e, s) => errors.add(label),
    );
    expect(calls, containsAll(<String>['prayer', 'theme']));
    expect(payload, 'alarm:1');
    expect(errors, ['prayer']);
  });
}
