import 'dart:async';

import './support/lib_source.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/vault2_crypto.dart';
import 'package:thalab_app/core/vault2_envelope.dart';
import 'package:thalab_app/core/vault2_keystore.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/core/vault2_store.dart';

/// ضمان الفتح بعد تعليق «جارٍ التحقق» على جهاز أحمد رغم مهلات
/// الجولة السابقة: مهلة Dart لا تلغي العمل الأصلي، فالمحاولات
/// كانت تتراكم خلف عملية Keystore بطيئة/عالقة، والهجرة وتنظيف
/// ما بعد الفتح يحبسان رقمًا صحيحًا، ونصف الإنشاء يترك يتيمًا.
///
/// قناة Keystore هنا بديل اختبار فقط؛ سلوك StrongBox/TEE على
/// جهاز حقيقي يبقى حكم هاتف، والعقد النيتف يُفحص نصيًا.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.au7md.thalab_app/vault_keystore');

  var unwrapPepperCalls = 0;
  var busyWrapPepper = false;
  Completer<Object?>? hangFirstWrapPepper;
  Completer<Object?>? hangUnwrapPepper;
  Completer<Object?>? hangWrapDek;

  Uint8List fakeWrap(Uint8List plain) {
    final blob = Uint8List(12 + plain.length + 16);
    blob.setRange(12, 12 + plain.length, plain.reversed);
    return blob;
  }

  String fakeWrapB64(String dataB64) =>
      base64Encode(fakeWrap(base64Decode(dataB64)));

  void mockKeystore() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'wrapPepper':
              if (busyWrapPepper) {
                throw PlatformException(code: 'keystore_busy');
              }
              final hang = hangFirstWrapPepper;
              if (hang != null) {
                hangFirstWrapPepper = null;
                return hang.future;
              }
              return fakeWrapB64(call.arguments['data'] as String);
            case 'unwrapPepper':
              unwrapPepperCalls++;
              final hang = hangUnwrapPepper;
              if (hang != null) return hang.future;
              final blob = base64Decode(call.arguments['data'] as String);
              final body = blob.sublist(12, blob.length - 16);
              return base64Encode(body.reversed.toList());
            case 'wrapDek':
            case 'wrapDekBiometric':
              final hang = hangWrapDek;
              if (hang != null) return hang.future;
              return fakeWrapB64(call.arguments['data'] as String);
            case 'unwrapDekBiometric':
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

  void clearKeystoreMock() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  }

  /// جيب v1 بمحتوى، كما قبل ظرف v3.
  Future<void> buildV1Vault() async {
    final dek = Vault2Crypto.randomBytes(Vault2Crypto.keyLen);
    final salt = Vault2Crypto.newSalt();
    final kek = Vault2Crypto.deriveKey('246801', salt);
    final wrapped = Vault2Crypto.encryptText(Vault2Crypto.bytesToB64(dek), kek);
    final index = Vault2Crypto.encryptText(
      jsonEncode(
        Vault2Index(
          items: [
            Vault2Item(
              id: 'n-1',
              kind: Vault2Kind.note,
              name: 'قبل الهجرة',
              addedAtMs: 1,
              text: 'محتوى باقٍ',
            ),
          ],
        ).toJson(),
      ),
      dek,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      Vault2Store.kKekBundle: jsonEncode(<String, String>{
        'salt': salt,
        'wrapped': wrapped,
      }),
      Vault2Store.kKekSalt: salt,
      Vault2Store.kWrapped: wrapped,
      Vault2Store.kIndex: index,
    });
    Vault2Store.instance.lock();
  }

  setUp(() async {
    unwrapPepperCalls = 0;
    busyWrapPepper = false;
    hangFirstWrapPepper = null;
    hangUnwrapPepper = null;
    hangWrapDek = null;
    mockKeystore();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Vault2Store.instance.wipe();
  });

  tearDown(() {
    Vault2Keystore.operationTimeout = const Duration(seconds: 25);
    Vault2Keystore.biometricTimeout = const Duration(seconds: 90);
    Vault2Store.migrationWaitBudget = const Duration(seconds: 6);
    Vault2Store.maintenanceWaitBudget = const Duration(seconds: 10);
    Vault2Store.cleanupWaitBudget = const Duration(seconds: 2);
    clearKeystoreMock();
  });

  group('قناة لا تتراكم خلف عملية عالقة', () {
    test('بعد المهلة إعادة المحاولة نداء جديد لا انضمام لعالقة', () async {
      final pepper = Vault2Crypto.randomBytes(32);
      final wrapped = fakeWrapB64(base64Encode(pepper));
      hangUnwrapPepper = Completer<Object?>();
      Vault2Keystore.operationTimeout = const Duration(milliseconds: 120);

      await expectLater(
        Vault2Keystore.unwrapPepper(wrapped),
        throwsA(isA<Vault2KeystoreTimeoutException>()),
      );
      expect(unwrapPepperCalls, 1);

      // إعادة المحاولة نداء جديد: الانضمام للعالقة كان يحبس
      // كل محاولة حتى 90 ثانية فلا يصل نداء سليم أبدًا.
      Vault2Keystore.operationTimeout = const Duration(seconds: 5);
      final retry = Vault2Keystore.unwrapPepper(wrapped);
      hangUnwrapPepper!.complete(base64Encode(pepper));
      hangUnwrapPepper = null;
      expect(await retry, equals(pepper));
      expect(unwrapPepperCalls, 2, reason: 'نداء جديد بعد هجر العالقة');
    });

    test('انشغال أصلي صريح مهلة قابلة للمحاولة لا تخفيض v1', () async {
      busyWrapPepper = true;
      await expectLater(
        Vault2Keystore.wrapPepper(Uint8List(32)),
        throwsA(isA<Vault2KeystoreTimeoutException>()),
      );
      final store = Vault2Store.instance;
      expect(await store.setupDetailed('135790'), Vault2SetupResult.timeout);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(Vault2Store.kKekBundle),
        isNull,
        reason: 'انشغال مؤقت لا يُنشئ حزمة PIN وحدها',
      );
      expect(await store.hasPin(), isFalse);
      busyWrapPepper = false;
      expect(await store.setup('135790'), isTrue);
    });

    test('مهلة فك pepper في v3 لا تحبس فتح v1 بنفس الرقم', () async {
      await buildV1Vault();
      // ظرف v3 قائم بجانب v1 (هجرة لم تكتمل) وفك pepperه عالق:
      // كان الاستثناء يخرج فلا يُجرَّب v1 أبدًا ولا يفتح الجيب.
      final pepper = Vault2Crypto.randomBytes(32);
      final bundle = await Vault2Envelope.create(
        pin: '246801',
        dek: Vault2Crypto.randomBytes(Vault2Crypto.keyLen),
        pepper: pepper,
        pepperWrappedB64: fakeWrapB64(base64Encode(pepper)),
        iterations: 1000,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(Vault2Store.kKekBundleV3, bundle.encode());
      hangUnwrapPepper = Completer<Object?>();
      Vault2Keystore.operationTimeout = const Duration(milliseconds: 150);
      final store = Vault2Store.instance;
      expect(await store.unlock('246801'), isTrue);
      expect(store.items.single.text, 'محتوى باقٍ');
      hangUnwrapPepper = null;
    });
  });

  group('نصف الإنشاء يسترد بلا فقد', () {
    test('ظرف بلا فهرس (انقطاع بعد الظرف) يفتح فارغًا بنفس الرقم', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('135790'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(Vault2Store.kIndex);
      store.lock();
      expect(await store.hasPin(), isTrue);
      expect(await store.unlock('135790'), isTrue);
      expect(store.items, isEmpty);
    });

    test('فهرس فارغ يتيم (انقطاع قبل الظرف) لا يحجب إعادة الإنشاء', () async {
      final emptyIndex = Vault2Crypto.encryptText(
        jsonEncode(Vault2Index(items: const <Vault2Item>[]).toJson()),
        Vault2Crypto.randomBytes(Vault2Crypto.keyLen),
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        Vault2Store.kIndex: emptyIndex,
      });
      final store = Vault2Store.instance;
      store.lock();
      expect(await store.hasOrphanIndex(), isFalse);
      expect(await store.setup('135790'), isTrue);
      await store.addNote('ملاحظة', 'نص');
      store.lock();
      expect(await store.unlock('135790'), isTrue);
      expect(store.noteCount, 1);
    });

    test('إنشاء عالق لا يترك يتيمًا ولا ظرفًا، والمحاولة تنجح', () async {
      final store = Vault2Store.instance;
      hangFirstWrapPepper = Completer<Object?>();
      Vault2Keystore.operationTimeout = const Duration(milliseconds: 150);
      expect(await store.setupDetailed('135790'), Vault2SetupResult.timeout);
      expect(await store.hasPin(), isFalse);
      expect(await store.hasOrphanIndex(), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kIndex), isNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNull);

      Vault2Keystore.operationTimeout = const Duration(seconds: 25);
      expect(await store.setup('135790'), isTrue);
      store.lock();
      expect(await store.unlock('135790'), isTrue);
    });
  });

  group('رقم صحيح لا يُحبس خلف عمل خلفي', () {
    test('هجرة v1 عالقة: الفتح بميزانية، والهجرة تتم في الخلفية', () async {
      await buildV1Vault();
      final store = Vault2Store.instance;
      final migrationWrap = Completer<Object?>();
      hangFirstWrapPepper = migrationWrap;
      Vault2Store.migrationWaitBudget = const Duration(milliseconds: 200);
      Vault2Keystore.operationTimeout = const Duration(seconds: 10);

      final watch = Stopwatch()..start();
      expect(await store.unlock('246801'), isTrue);
      watch.stop();
      expect(store.items.single.text, 'محتوى باقٍ');
      expect(
        watch.elapsed,
        lessThan(const Duration(seconds: 5)),
        reason: 'الفتح لا ينتظر هجرة عالقة حتى مهلة القناة',
      );
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundle), isNotNull);

      // تحرير اللف العالق بنتيجة لا تطابق pepper الهجرة: تفشل
      // الهجرة الخلفية بأمان ويبقى v1، والفتح التالي يهاجر.
      migrationWrap.complete(fakeWrapB64(base64Encode(Uint8List(32))));
      await store.debugWaitForMaintenance();
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNotNull);
      store.lock();
      expect(await store.unlock('246801'), isTrue);
      await store.debugWaitForMaintenance();
      expect(store.noteCount, 1);
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNull);
    });

    test('لفّ بصمة عالق بعد الفتح لا يحبس الدخول', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('135790'), isTrue);
      await store.addNote('ملاحظة', 'نص');
      expect(await store.setBiometricEnabled(true), isTrue);
      store.lock();

      hangWrapDek = Completer<Object?>();
      Vault2Store.cleanupWaitBudget = const Duration(milliseconds: 200);
      Vault2Keystore.operationTimeout = const Duration(seconds: 10);
      final watch = Stopwatch()..start();
      expect(await store.unlock('135790'), isTrue);
      watch.stop();
      expect(store.unlocked, isTrue);
      expect(store.noteCount, 1);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      hangWrapDek!.complete(fakeWrapB64(base64Encode(Uint8List(32))));
      hangWrapDek = null;
    });

    test('تغيير رقم يلغي هجرة خلفية فلا يرجع الرقم القديم', () async {
      await buildV1Vault();
      final store = Vault2Store.instance;
      final migrationWrap = Completer<Object?>();
      hangFirstWrapPepper = migrationWrap;
      Vault2Store.migrationWaitBudget = const Duration(milliseconds: 200);
      Vault2Store.maintenanceWaitBudget = const Duration(milliseconds: 200);
      Vault2Keystore.operationTimeout = const Duration(seconds: 10);

      expect(await store.unlock('246801'), isTrue);
      expect(store.noteCount, 1);
      // تغيير الرقم أثناء هجرة عالقة: يلغيها ويكتب ظرفه هو.
      expect(await store.changePin('975310'), isTrue);

      // اكتمال لفّ الهجرة المتأخر لا يروّج ظرف الرقم القديم.
      migrationWrap.complete(fakeWrapB64(base64Encode(Uint8List(32))));
      await store.debugWaitForMaintenance();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNull);
      store.lock();
      expect(await store.unlock('246801'), isFalse);
      expect(await store.unlock('975310'), isTrue);
      expect(store.items.single.text, 'محتوى باقٍ');
    });
  });

  group('اشتقاق قابل للإلغاء فعلًا', () {
    test('مهلة الاشتقاق تقتل العزل والمحاولة التالية سليمة', () async {
      await expectLater(
        Vault2Crypto.deriveKeyAsync(
          '135790',
          Vault2Crypto.newSalt(),
          iterationCount: Vault2Crypto.iterations,
          timeout: const Duration(milliseconds: 1),
        ),
        throwsA(isA<TimeoutException>()),
      );
      final salt = Vault2Crypto.newSalt();
      final asyncKey = await Vault2Crypto.deriveKeyAsync(
        '135790',
        salt,
        iterationCount: 1000,
      );
      expect(
        asyncKey,
        equals(Vault2Crypto.deriveKey('135790', salt, iterationCount: 1000)),
      );
      final crypto = libSource('lib/core/vault2_crypto.dart');
      expect(crypto, contains('kill(priority: Isolate.immediate)'));
    });
  });

  group('عقد نيتف ضد التعليق', () {
    test('لا منفّذ أحادي ولا توليد عند الفك وحارس StrongBox موجود', () {
      final kt = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'VaultKeystoreChannel.kt',
      ).readAsStringSync();
      expect(kt, contains('newCachedThreadPool'));
      expect(kt, isNot(contains('newSingleThreadExecutor')));
      expect(kt, contains('DEVICE_ALIAS_FALLBACK'));
      expect(kt, contains('BIO_ALIAS_FALLBACK'));
      expect(kt, contains('generateWithWatchdog'));
      expect(kt, contains('GEN_TIMEOUT_MS'));
      expect(kt, contains('tryLock(LOCK_WAIT_MS'));
      expect(kt, contains('"keystore_busy"'));
      expect(
        kt,
        isNot(contains('getOrCreateKey')),
        reason: 'الفك والتشخيص لا يولّدان مفتاحًا',
      );
      // حذف المسح يشمل الاسمين الرئيسي والاحتياطي معًا.
      expect(kt, contains('DEVICE_ALIAS, DEVICE_ALIAS_FALLBACK'));
      expect(kt, contains('BIO_ALIAS, BIO_ALIAS_FALLBACK'));
    });
  });
}
