import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/vault2_crypto.dart';
import 'package:thalab_app/core/vault2_envelope.dart';
import 'package:thalab_app/core/vault2_keystore.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/core/vault2_store.dart';

import 'support/lib_source.dart';

/// اختبارات عقد ظرف v3 وهجرته: مقاومة تخمين PIN دون اتصال
/// بسرّ جهاز داخل Keystore، بلا فقد وبلا كسر فتح قائم.
///
/// قناة Keystore هنا بديل اختبار فقط (عكس بايتات): يثبت منطق
/// Dart والهجرة والحذف، ولا يثبت سلوك Keystore/البصمة على جهاز.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.au7md.thalab_app/vault_keystore');

  Uint8List fakeWrap(Uint8List plain) =>
      Uint8List.fromList(plain.reversed.toList());

  void mockKeystore() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'wrapPepper':
            case 'wrapDek':
            case 'wrapDekBiometric':
              final plain = base64Decode(call.arguments['data'] as String);
              // محاكاة iv|ct|tag بطول مقبول لقراءة الظرف الصارمة.
              final blob = Uint8List(12 + plain.length + 16)
                ..setRange(12, 12 + plain.length, fakeWrap(plain));
              return base64Encode(blob);
            case 'unwrapPepper':
              final blob = base64Decode(call.arguments['data'] as String);
              final body = blob.sublist(12, blob.length - 16);
              return base64Encode(fakeWrap(body));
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

  /// قناة لا تردّ أبدًا (Keystore عالق/موجّه لم يُجب): قبل
  /// الإصلاح كان هذا يعلّق «جارٍ التحقق» بلا نهاية.
  void hangKeystore() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) => Completer<Object?>().future,
        );
  }

  group('Vault2Envelope v3', () {
    final dek = Vault2Crypto.randomBytes(Vault2Crypto.keyLen);
    final pepper = Vault2Crypto.randomBytes(Vault2Envelope.pepperLen);
    final pepperWrapped = base64Encode(Uint8List(12 + 32 + 16));

    test('الرقم الصحيح مع pepper الصحيح يفك نفس DEK', () async {
      final bundle = await Vault2Envelope.create(
        pin: '135790',
        dek: dek,
        pepper: pepper,
        pepperWrappedB64: pepperWrapped,
        iterations: Vault2Envelope.minAcceptedIterations,
      );
      final parsed = Vault2Envelope.parse(bundle.encode());
      expect(parsed, isNotNull);
      final opened = await Vault2Envelope.open(
        pin: '135790',
        bundle: parsed!,
        pepper: pepper,
      );
      expect(opened, equals(dek));
    });

    test('رقم غلط أو pepper غلط لا يفك: لا تخمين بلا سرّ الجهاز', () async {
      final bundle = await Vault2Envelope.create(
        pin: '135790',
        dek: dek,
        pepper: pepper,
        pepperWrappedB64: pepperWrapped,
        iterations: Vault2Envelope.minAcceptedIterations,
      );
      expect(
        await Vault2Envelope.open(
          pin: '135791',
          bundle: bundle,
          pepper: pepper,
        ),
        isNull,
      );
      final wrongPepper = Vault2Crypto.randomBytes(Vault2Envelope.pepperLen);
      expect(
        await Vault2Envelope.open(
          pin: '135790',
          bundle: bundle,
          pepper: wrongPepper,
        ),
        isNull,
      );
    });

    test('تخفيض التكرارات أو تبديل pepperWrapped يكسر AAD', () async {
      final bundle = await Vault2Envelope.create(
        pin: '135790',
        dek: dek,
        pepper: pepper,
        pepperWrappedB64: pepperWrapped,
        iterations: Vault2Envelope.minAcceptedIterations,
      );
      final lowered = Vault2Envelope(
        iterations: bundle.iterations,
        saltB64: bundle.saltB64,
        pepperWrappedB64: base64Encode(Uint8List(12 + 32 + 16)..[20] = 9),
        wrapped: bundle.wrapped,
      );
      expect(
        await Vault2Envelope.open(
          pin: '135790',
          bundle: lowered,
          pepper: pepper,
        ),
        isNull,
      );
    });

    test(
      'التحقق الراجع بمفتاح اللف مكافئ لإعادة الفتح بلا PBKDF2 ثانٍ',
      () async {
        final (bundle, wrapKey) = await Vault2Envelope.createWithWrapKey(
          pin: '135790',
          dek: dek,
          pepper: pepper,
          pepperWrappedB64: pepperWrapped,
          iterations: Vault2Envelope.minAcceptedIterations,
        );
        final readBack = Vault2Envelope.parse(bundle.encode())!;
        expect(
          Vault2Envelope.openWithWrapKey(bundle: readBack, wrapKey: wrapKey),
          equals(dek),
        );
        // تعديل الترويسة المقروءة راجعًا يكسر AAD فيفشل التحقق.
        final tampered = Vault2Envelope(
          iterations: readBack.iterations,
          saltB64: readBack.saltB64,
          pepperWrappedB64: base64Encode(Uint8List(12 + 32 + 16)..[20] = 9),
          wrapped: readBack.wrapped,
        );
        expect(
          Vault2Envelope.openWithWrapKey(bundle: tampered, wrapKey: wrapKey),
          isNull,
        );
        // والفتح الكامل بالرقم ما زال يصل لنفس DEK.
        expect(
          await Vault2Envelope.open(
            pin: '135790',
            bundle: readBack,
            pepper: pepper,
          ),
          equals(dek),
        );
      },
    );

    test('اشتقاق عالق له مهلة ولا ينتظر بلا نهاية', () async {
      await expectLater(
        Vault2Crypto.deriveKeyAsync(
          '135790',
          Vault2Crypto.newSalt(),
          iterationCount: Vault2Crypto.iterations,
          timeout: const Duration(milliseconds: 1),
        ),
        throwsA(isA<TimeoutException>()),
      );
    });

    test('قراءة صارمة ترفض التالف وخارج الحدود', () {
      expect(Vault2Envelope.parse(null), isNull);
      expect(Vault2Envelope.parse(''), isNull);
      expect(Vault2Envelope.parse('{ليس JSON'), isNull);
      expect(
        Vault2Envelope.parse(
          jsonEncode(<String, dynamic>{
            'format': Vault2Envelope.format,
            'version': 3,
            'kdf': Vault2Envelope.kdfName,
            'iterations': 1000,
            'salt': base64Encode(Uint8List(32)),
            'pepperWrapped': pepperWrapped,
            'wrapped': 'v2:AAAA',
          }),
        ),
        isNull,
        reason: 'تكرارات دون الحد الأدنى مرفوضة',
      );
    });
  });

  group('هجرة الجيب القائم عند أول فتح ناجح', () {
    setUp(() async {
      mockKeystore();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await Vault2Store.instance.wipe();
    });

    tearDown(clearKeystoreMock);

    test('إنشاء جديد يكتب v3 فقط بلا حزمة v1 قابلة للتخمين', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('135790'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNull);
      expect(prefs.getString(Vault2Store.kKekSalt), isNull);
      expect(prefs.getString(Vault2Store.kWrapped), isNull);
      expect(prefs.getString(Vault2Store.kKekBundleV3Pending), isNull);
      await store.addNote('ملاحظة', 'نص');
      store.lock();
      expect(await store.unlock('135791'), isFalse);
      expect(await store.unlock('135790'), isTrue);
      expect(store.noteCount, 1);
    });

    test('جيب v1 قائم يفتح بنفس الرقم ويهاجر بلا فقد محتوى', () async {
      // بناء جيب v1 كما كان قبل v3: DEK ملفوف بـPIN وحده.
      final dek = Vault2Crypto.randomBytes(Vault2Crypto.keyLen);
      final salt = Vault2Crypto.newSalt();
      final kek = Vault2Crypto.deriveKey('246801', salt);
      final wrapped = Vault2Crypto.encryptText(
        Vault2Crypto.bytesToB64(dek),
        kek,
      );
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
      final store = Vault2Store.instance;
      store.lock();
      expect(await store.hasPin(), isTrue);
      expect(await store.unlock('246801'), isTrue);
      await store.debugWaitForMaintenance();
      expect(store.items.single.text, 'محتوى باقٍ');

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(Vault2Store.kKekBundleV3),
        isNotNull,
        reason: 'الهجرة عند أول فتح ناجح',
      );
      expect(
        prefs.getString(Vault2Store.kKekBundle),
        isNull,
        reason: 'بقاء v1 يبقي باب التخمين مفتوحًا',
      );
      expect(prefs.getString(Vault2Store.kWrapped), isNull);
      expect(
        prefs.getString(Vault2Store.kIndex),
        index,
        reason: 'الفهرس لا يُعاد تشفيره في الهجرة',
      );

      store.lock();
      expect(await store.unlock('246802'), isFalse);
      expect(await store.unlock('246801'), isTrue);
      expect(store.items.single.name, 'قبل الهجرة');
    });

    test('تغيير الرقم على v3 لا يرجع لـv1 والقديم يموت', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      expect(await store.changePin('975310'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundle), isNull);
      store.lock();
      expect(await store.unlock('135790'), isFalse);
      expect(await store.unlock('975310'), isTrue);
      expect(store.noteCount, 1);
    });

    test('لفّ البصمة بموجّه يحفظ ملفوفًا فقط لا DEK صريحًا', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      // كما الواجهة فعلًا: نصوص موجّه كاملة تعني قناة
      // wrapDekBiometric لا اللفّ الصامت wrapDek.
      expect(
        await store.setBiometricEnabled(
          true,
          promptTitle: 'خزنة الثعلب السرية',
          promptSubtitle: 'افتح الخزنة',
          promptNegativeButton: 'إلغاء',
        ),
        isTrue,
      );
      expect(await store.hasBiometricWrapped(), isTrue);
      final prefs = await SharedPreferences.getInstance();
      final wrapped = prefs.getString(Vault2Store.kBioWrapped);
      expect(wrapped, isNotNull);
      expect(wrapped!.length, greaterThan(40));
    });

    test('المسح يحذف v3 والمرحلي وملفوف البصمة', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.setBiometricEnabled(true);
      await store.wipe();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNull);
      expect(prefs.getString(Vault2Store.kKekBundleV3Pending), isNull);
      expect(prefs.getString(Vault2Store.kBioWrapped), isNull);
      expect(await store.hasPin(), isFalse);
    });
  });

  group('بلا Keystore لا ينكسر الفتح', () {
    setUp(() async {
      clearKeystoreMock();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await Vault2Store.instance.wipe();
    });

    test('إنشاء وفتح v1 احتياطيًا حيث لا قناة', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('135790'), isTrue);
      await store.addNote('ملاحظة', 'نص');
      store.lock();
      expect(await store.unlock('135790'), isTrue);
      expect(store.noteCount, 1);
    });
  });

  group('قناة لا تردّ: مهلة ورسالة وعودة لمحاولة ناجحة', () {
    setUp(() async {
      mockKeystore();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await Vault2Store.instance.wipe();
      Vault2Keystore.operationTimeout = const Duration(milliseconds: 150);
      Vault2Keystore.biometricTimeout = const Duration(milliseconds: 150);
    });

    tearDown(() {
      Vault2Keystore.inFlightJoinWindow = const Duration(seconds: 90);
      Vault2Keystore.operationTimeout = const Duration(seconds: 25);
      Vault2Keystore.biometricTimeout = const Duration(seconds: 90);
      clearKeystoreMock();
    });

    test('لف/فك عالق يرمي مهلة مميزة، والحذف أفضل جهد بلا تعليق', () async {
      hangKeystore();
      await expectLater(
        Vault2Keystore.wrapPepper(Uint8List(32)),
        throwsA(isA<Vault2KeystoreTimeoutException>()),
      );
      await expectLater(
        Vault2Keystore.unwrapPepper(base64Encode(Uint8List(60))),
        throwsA(isA<Vault2KeystoreTimeoutException>()),
      );
      expect(await Vault2Keystore.deleteKeys(), isFalse);
      expect(await Vault2Keystore.deviceKeySecurityLevel(), isNull);
    });

    test('إنشاء عالق: نتيجة مهلة، لا v1 أضعف ولا نصف جيب، ثم ينجح', () async {
      final store = Vault2Store.instance;
      hangKeystore();
      expect(await store.setupDetailed('135790'), Vault2SetupResult.timeout);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(Vault2Store.kKekBundle),
        isNull,
        reason: 'مهلة Keystore لا تُخفّض الحماية لحزمة v1',
      );
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNull);
      expect(prefs.getString(Vault2Store.kKekBundleV3Pending), isNull);
      expect(
        prefs.getString(Vault2Store.kIndex),
        isNull,
        reason: 'لا فهرس يتيم يحجب إعادة الإنشاء',
      );
      expect(await store.hasPin(), isFalse);
      expect(store.unlocked, isFalse);

      mockKeystore();
      expect(
        await store.setup('135790'),
        isTrue,
        reason: 'المحاولة التالية بنفس الرقم تنجح',
      );
      await store.addNote('ملاحظة', 'نص');
      store.lock();
      expect(await store.unlock('135790'), isTrue);
      expect(store.noteCount, 1);
    });

    test('فتح عالق: مهلة لا رقم غلط، البيانات كما هي، ثم يفتح', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('135790'), isTrue);
      await store.addNote('ملاحظة', 'نص باقٍ');
      final prefs = await SharedPreferences.getInstance();
      final v3Before = prefs.getString(Vault2Store.kKekBundleV3);
      final indexBefore = prefs.getString(Vault2Store.kIndex);
      store.lock();

      hangKeystore();
      expect(await store.unlockDetailed('135790'), Vault2UnlockResult.timeout);
      expect(await store.failCount(), 0);
      expect(prefs.getString(Vault2Store.kKekBundleV3), v3Before);
      expect(prefs.getString(Vault2Store.kIndex), indexBefore);
      expect(store.unlocked, isFalse);

      // ردّ القناة الأول ضائع نهائيًا في البديل: بعد نافذة
      // الانضمام تُهجر العملية المعلّقة ويبدأ نداء جديد.
      Vault2Keystore.inFlightJoinWindow = const Duration(milliseconds: 50);
      await Future<void>.delayed(const Duration(milliseconds: 70));
      mockKeystore();
      expect(await store.unlock('135790'), isTrue);
      expect(store.items.single.text, 'نص باقٍ');
    });

    test('عقد نيتف: Keystore خلفي بلا نقطة تعليق واحدة والرد مرة واحدة', () {
      final kt = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'VaultKeystoreChannel.kt',
      ).readAsStringSync();
      expect(kt, contains('newCachedThreadPool'));
      expect(kt, contains('DEVICE_ALIAS_FALLBACK'));
      expect(kt, contains('generateWithWatchdog'));
      expect(kt, contains('keystore_busy'));
      expect(kt, isNot(contains('getOrCreateKey')));
      expect(kt, contains('Looper.getMainLooper()'));
      expect(kt, contains('promptInFlight'));
      expect(kt, contains('isFinishing'));
      final main = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'MainActivity.kt',
      ).readAsStringSync();
      expect(
        main,
        contains('VaultKeystoreChannel.register(flutterEngine, this)'),
      );
      expect(main, contains('FlutterFragmentActivity'));
    });
  });
}
