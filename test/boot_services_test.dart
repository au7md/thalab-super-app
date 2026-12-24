import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/boot_services.dart';

/// إقلاع الخدمات: فشل/تعليق تهيئة الإشعارات لا يمنع مزامنة
/// المنبّه ولا محاولة إعادة جدولة الأذان، وفشل أي مهمة لا
/// يُسقط الباقين ولا يرمي للخارج.
void main() {
  test('تهيئة رامية لا تمنع إعادة الجدولة ولا المنبّه', () async {
    final calls = <String>[];
    final errors = <String>[];
    await runBootServices(
      initNotifications: () async {
        calls.add('init');
        throw StateError('init boom');
      },
      resyncAdhan: () async => calls.add('resync'),
      syncAlarm: () async => calls.add('alarm'),
      onError: (label, e, s) => errors.add(label),
    );
    expect(calls, containsAll(<String>['init', 'resync', 'alarm']));
    // إعادة الجدولة بعد محاولة التهيئة، لا بالتوازي معها.
    expect(calls.indexOf('resync'), greaterThan(calls.indexOf('init')));
    expect(errors, ['notifications-init']);
  });

  test('تهيئة معلّقة: المنبّه يزامن فورًا وإعادة الجدولة بعد المهلة', () async {
    final calls = <String>[];
    final errors = <String>[];
    final alarmDone = Completer<void>();
    final boot = runBootServices(
      // لا تكتمل أبدًا: محاكاة تعليق إضافة الإشعارات.
      initNotifications: () => Completer<void>().future,
      resyncAdhan: () async => calls.add('resync'),
      syncAlarm: () async {
        calls.add('alarm');
        alarmDone.complete();
      },
      initTimeout: const Duration(milliseconds: 50),
      onError: (label, e, s) => errors.add(label),
    );
    // المنبّه لا ينتظر مهلة التهيئة أصلًا.
    await alarmDone.future.timeout(const Duration(seconds: 5));
    expect(calls, ['alarm']);
    // وبعد المهلة تُحاوَل إعادة الجدولة ويكتمل الإقلاع بلا رمي.
    await boot.timeout(const Duration(seconds: 5));
    expect(calls, ['alarm', 'resync']);
    expect(errors, ['notifications-init']);
  });

  test('فشل المنبّه لا يمنع الإشعارات، وفشل إعادة الجدولة لا يرمي', () async {
    final calls = <String>[];
    final errors = <String>[];
    await runBootServices(
      initNotifications: () async => calls.add('init'),
      resyncAdhan: () async {
        calls.add('resync');
        throw StateError('resync boom');
      },
      syncAlarm: () async {
        calls.add('alarm');
        throw StateError('alarm boom');
      },
      onError: (label, e, s) => errors.add(label),
    );
    expect(calls, containsAll(<String>['init', 'resync', 'alarm']));
    expect(errors, containsAll(<String>['adhan-resync', 'alarm-sync']));
    expect(errors.length, 2);
  });

  test('المسار السليم: تهيئة ثم إعادة جدولة، والمنبّه معهما', () async {
    final calls = <String>[];
    await runBootServices(
      initNotifications: () async => calls.add('init'),
      resyncAdhan: () async => calls.add('resync'),
      syncAlarm: () async => calls.add('alarm'),
      onError: (label, e, s) => fail('لا خطأ متوقع: $label $e'),
    );
    expect(calls, containsAll(<String>['init', 'resync', 'alarm']));
    expect(calls.indexOf('resync'), greaterThan(calls.indexOf('init')));
  });
}
