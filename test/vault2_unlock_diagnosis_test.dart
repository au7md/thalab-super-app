import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/vault2_crypto.dart';
import 'package:thalab_app/core/vault2_envelope.dart';
import 'package:thalab_app/core/vault2_keystore.dart';
import 'package:thalab_app/core/vault2_store.dart';

/// تشخيص فتح الخزنة: «رقم غلط» لا تُقال إلا للرقم الغلط فعلًا.
/// فقدان مفتاح الجهاز وتلف الظرف وفهرس لا يُقرأ أسباب مميزة،
/// بلا عدّاد محاولات وبلا فقدان أي بيانات.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.au7md.thalab_app/vault_keystore');
  var unwrapFails = false;

  Uint8List fakeWrap(Uint8List plain) {
    final blob = Uint8List(12 + plain.length + 16);
    blob.setRange(12, 12 + plain.length, plain.reversed);
    return blob;
  }

  void mockKeystore() {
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
  }

  setUp(() async {
    unwrapFails = false;
    mockKeystore();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Vault2Store.instance.wipe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('إنشاء ثم قفل ثم فتح بنفس الرقم ينجح', () async {
    final store = Vault2Store.instance;
    expect(await store.setupDetailed('246801'), Vault2SetupResult.success);
    store.lock();
    expect(
      await store.unlockDetailed('246801'),
      Vault2UnlockResult.success,
    );
    expect(store.unlocked, isTrue);
    expect(store.lastUnlockDiagnostic, 'v3_ok');
  });

  test('رقم غلط فعلًا وحده يُسمى رقمًا غلطًا', () async {
    final store = Vault2Store.instance;
    await store.setupDetailed('246801');
    store.lock();
    expect(
      await store.unlockDetailed('135790'),
      Vault2UnlockResult.wrongPin,
    );
    expect(store.unlocked, isFalse);
  });

  test('فشل مفتاح الجهاز ليس رقمًا غلطًا والبيانات باقية', () async {
    final store = Vault2Store.instance;
    await store.setupDetailed('246801');
    store.lock();
    unwrapFails = true;
    expect(
      await store.unlockDetailed('246801'),
      Vault2UnlockResult.keystoreUnavailable,
    );
    expect(store.lastUnlockDiagnostic, contains('keystore'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
    // عودة المفتاح تعيد الفتح بنفس الرقم بلا أي فقدان.
    unwrapFails = false;
    expect(
      await store.unlockDetailed('246801'),
      Vault2UnlockResult.success,
    );
  });

  test('ظرف تالف سبب مميز لا رقم غلط ولا بناء فوقه', () async {
    final store = Vault2Store.instance;
    await store.setupDetailed('246801');
    store.lock();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(Vault2Store.kKekBundleV3, '{"format":"x"}');
    expect(
      await store.unlockDetailed('246801'),
      Vault2UnlockResult.corruptEnvelope,
    );
    expect(
      await store.setupDetailed('246801'),
      Vault2SetupResult.alreadyExists,
    );
  });

  test('فهرس لا يُفك برقم صحيح: استرداد بلا فقدان الخام', () async {
    final store = Vault2Store.instance;
    await store.setupDetailed('246801');
    store.lock();
    final prefs = await SharedPreferences.getInstance();
    final otherKey = Vault2Crypto.randomBytes(Vault2Crypto.keyLen);
    final rawIndex = Vault2Crypto.encryptText('{"items":[]}', otherKey);
    await prefs.setString(Vault2Store.kIndex, rawIndex);
    expect(
      await store.unlockDetailed('246801'),
      Vault2UnlockResult.indexUnreadable,
    );
    expect(store.unlocked, isTrue);
    expect(store.indexUnreadable, isTrue);
    // حفظ الفهرس محجوب حتى الأرشفة، والخام كما هو.
    expect(await store.saveIndex(), isFalse);
    expect(prefs.getString(Vault2Store.kIndex), rawIndex);
    expect(await store.archiveUnreadableIndex(), isTrue);
    expect(prefs.getString(Vault2Store.kIndexArchive), rawIndex);
    expect(store.indexUnreadable, isFalse);
    expect(await store.saveIndex(), isTrue);
  });

  test('لا خزنة أصلًا نتيجة مميزة', () async {
    expect(
      await Vault2Store.instance.unlockDetailed('246801'),
      Vault2UnlockResult.noVault,
    );
  });

  test('قناة غائبة عند الإنشاء ترجع v1 ولا تكسر الفتح', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    final store = Vault2Store.instance;
    expect(await store.setupDetailed('246801'), Vault2SetupResult.success);
    store.lock();
    expect(
      await store.unlockDetailed('246801'),
      Vault2UnlockResult.success,
    );
    expect(Vault2Envelope.version, 3);
    expect(Vault2Keystore.operationTimeout.inSeconds, 25);
  });

  test('أرقام عربية مشرقية تفتح نفس الخزنة', () async {
    final store = Vault2Store.instance;
    await store.setupDetailed('246801');
    store.lock();
    expect(
      await store.unlockDetailed('٢٤٦٨٠١'),
      Vault2UnlockResult.success,
    );
  });

  test('ظرف غير مختبَر لا يُحسب رقمًا غلطًا', () async {
    final store = Vault2Store.instance;
    await store.setupDetailed('246801');
    store.lock();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(Vault2Store.kKekBundleV3Pending, '{"bad":1}');
    // الرئيسي يفشل بالرقم الغلط، لكن المرحلي غير مختبَر:
    // النتيجة تلف لا رقم غلط، فلا عدّاد محاولات.
    expect(
      await store.unlockDetailed('135790'),
      Vault2UnlockResult.corruptEnvelope,
    );
  });
}
