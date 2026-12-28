import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/vault2_store.dart';

/// M-03: تأخير المحاولات كان واجهة فقط — المخزن نفسه لا يفرض
/// القفل ولا يسجّل الفشل، والتحقق من الرقم الحالي عند تغييره
/// كان بلا تسجيل فشل إطلاقًا. الفرض داخل المخزن: كل مسار فتح
/// بالرقم (فتح عادي أو تحقق حالي) يُحسب ويُحجب أثناء القفل.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.au7md.thalab_app/vault_keystore');
  var unwrapFails = false;

  Uint8List fakeWrap(Uint8List plain) {
    final blob = Uint8List(12 + plain.length + 16);
    blob.setRange(12, 12 + plain.length, plain.reversed);
    return blob;
  }

  setUp(() async {
    unwrapFails = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'wrapPepper':
            case 'wrapDek':
            case 'wrapDekBiometric':
              return base64Encode(
                fakeWrap(base64Decode(call.arguments['data'] as String)),
              );
            case 'unwrapPepper':
              if (unwrapFails) {
                throw PlatformException(code: 'keystore_failed');
              }
              final blob = base64Decode(call.arguments['data'] as String);
              final body = blob.sublist(12, blob.length - 16);
              return base64Encode(body.reversed.toList());
            case 'biometricStatus':
              return 'success';
            case 'deleteKeys':
              return true;
            default:
              return null;
          }
        });
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Vault2Store.instance.wipe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('المخزن يسجّل الفشل بنفسه والنجاح يصفّر العداد', () async {
    final store = Vault2Store.instance;
    expect(await store.setupDetailed('246801'), Vault2SetupResult.success);
    store.lock();
    // unlock() هو مسار التحقق من الرقم الحالي عند تغييره أيضًا:
    // كان بلا أي تسجيل فشل قبل M-03.
    expect(await store.unlock('135790'), isFalse);
    expect(await store.unlock('135790'), isFalse);
    expect(await store.failCount(), 2);
    expect(await store.lockUntil(), isNull);
    expect(await store.unlock('246801'), isTrue);
    expect(await store.failCount(), 0);
  });

  test('بعد الحد الأقصى يُحجب حتى الرقم الصحيح حتى ينتهي القفل', () async {
    final store = Vault2Store.instance;
    expect(await store.setupDetailed('246801'), Vault2SetupResult.success);
    store.lock();
    for (var i = 0; i < Vault2Store.maxFails; i++) {
      expect(await store.unlockDetailed('135790'), Vault2UnlockResult.wrongPin);
    }
    expect(await store.failCount(), Vault2Store.maxFails);
    expect(await store.lockUntil(), isNotNull);
    // الرقم الصحيح نفسه لا يُختبر أثناء القفل، والمحجوب لا يُحسب فشلًا.
    final blocked = await store.unlockDetailed('246801');
    expect(blocked.name, 'lockedOut');
    expect(store.unlocked, isFalse);
    expect(await store.failCount(), Vault2Store.maxFails);
    // انتهاء القفل يعيد الفتح بالرقم الصحيح ويصفّر العداد.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      Vault2Store.kLockUntil,
      DateTime.now()
          .subtract(const Duration(seconds: 1))
          .millisecondsSinceEpoch,
    );
    expect(await store.unlockDetailed('246801'), Vault2UnlockResult.success);
    expect(await store.failCount(), 0);
    expect(await store.lockUntil(), isNull);
  });

  test('فشل غير الرقم الغلط لا يُحسب محاولة', () async {
    final store = Vault2Store.instance;
    expect(await store.setupDetailed('246801'), Vault2SetupResult.success);
    store.lock();
    unwrapFails = true;
    expect(
      await store.unlockDetailed('135790'),
      Vault2UnlockResult.keystoreUnavailable,
    );
    expect(await store.failCount(), 0);
  });

  test('عقد التوصيل: الواجهة لا تسجّل فشلًا بنفسها', () {
    final lock = File('lib/features/more/vault2/vault2_lock_part.dart')
        .readAsStringSync();
    expect(lock.contains('registerFail'), isFalse);
    expect(lock.contains('Vault2UnlockResult.lockedOut'), isTrue);
    final unlock = File('lib/core/vault2_store_unlock.dart').readAsStringSync();
    expect(unlock.contains('lockedOut'), isTrue);
  });
}
