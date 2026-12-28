import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/vault2_store.dart';

/// M-06 (P2 من التدقيق الليلي): ملف مشاركة الخزنة المفكوك كان
/// يبقى في الكاش بعد قتل التطبيق أثناء/بعد المشاركة — الكنس
/// كان عند القفل وإغلاق الشاشة وقبل تصدير جديد فقط، فلا init
/// يكنس بقايا جلسة مقتولة ولا انتهاء المشاركة نفسها يكنس.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('vault2_m06_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async {
          return tempDir.path;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  String read(String path) => File(path).readAsStringSync();

  String slice(String src, String from, String to) {
    final start = src.indexOf(from);
    expect(start, isNonNegative, reason: 'missing $from');
    final end = src.indexOf(to, start);
    expect(end, isNonNegative, reason: 'missing $to after $from');
    return src.substring(start, end);
  }

  test('الكنس يمسح مجلد التصدير المفكوك كله من الكاش', () async {
    final dir = Directory('${tempDir.path}/thalab_vault2_export');
    await dir.create(recursive: true);
    final stale = File('${dir.path}/secret.pdf');
    await stale.writeAsString('decrypted-bytes');
    await Vault2Store.instance.clearExportTemp();
    expect(await stale.exists(), isFalse);
    expect(await dir.exists(), isFalse);
  });

  test('تهيئة الخزنة تكنس بقايا جلسة مقتولة قبل أي مشاركة جديدة', () {
    final lockPart = read('lib/features/more/vault2/vault2_lock_part.dart');
    final init = slice(lockPart, 'Future<void> _init()', '_startTicker');
    expect(
      init,
      contains('clearExportTemp'),
      reason: '_init must sweep a killed session\'s decrypted export',
    );
    // الكنس قبل كنس المنتقي البطيء حتى لا يسبقه فتح ومشاركة جديدة.
    expect(
      init.indexOf('clearExportTemp'),
      lessThan(init.indexOf('sweepStale')),
    );
  });

  test('مشاركة ملف/صورة تكنس النسخة المفكوكة بعد انتهائها', () {
    final actions = read('lib/features/more/vault2/vault2_actions_part.dart');
    final share = slice(
      actions,
      'Future<void> _shareItem',
      'Future<void> _confirmDelete',
    );
    final shareCall = share.indexOf('Share.shareXFiles');
    final sweep = share.indexOf('clearExportTemp');
    expect(shareCall, isNonNegative);
    expect(
      sweep,
      greaterThan(shareCall),
      reason: 'sweep must run after the share sheet finishes',
    );
    expect(share, contains('finally'));
  });

  test('تصدير الظرف المشفر يكنس ملفه المؤقت بعد المشاركة', () {
    final lockPart = read('lib/features/more/vault2/vault2_lock_part.dart');
    final flow = slice(
      lockPart,
      'Future<void> _exportFlow()',
      'Future<void> _importFlow()',
    );
    final shareCall = flow.indexOf('Share.shareXFiles');
    final sweep = flow.indexOf('clearExportTemp');
    expect(shareCall, isNonNegative);
    expect(
      sweep,
      greaterThan(shareCall),
      reason: 'sweep must run after the share sheet finishes',
    );
  });
}
