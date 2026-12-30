import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_crypto.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/vault2_crypto.dart';
import 'package:thalab_app/core/vault2_envelope.dart';
import 'package:thalab_app/core/vault2_keystore.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/core/vault2_store.dart';

/// سيناريوهات هجرة الجيب v3 التي لم تغطها اختبارات الظرف الأولى:
/// فقدان Keystore، تغيير البصمة، إعادة التثبيت، الرجوع لإصدار
/// أقدم، النسخ الاحتياطية، وبقايا DEK الصريح القديم.
///
/// قناة Keystore هنا بديل اختبار ذو حالة: كل مفتاح له «جيل»،
/// ورفع الجيل يحاكي فقدان المفتاح/إبطاله على الجهاز (الملفوف
/// القديم يفشل فكّه بخطأ منصة كما في VaultKeystoreChannel).
/// هذا يثبت منطق Dart والاسترداد، ولا يثبت سلوك Keystore نفسه
/// على جهاز حقيقي (StrongBox/TEE/إبطال بصمة فعلي = يدوي).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const keystoreChannel = MethodChannel('com.au7md.thalab_app/vault_keystore');
  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  var deviceGen = 1;
  var bioGen = 1;
  var failWrapPepper = false;
  var hangWrapPepper = false;
  var hangBioUnwrap = false;
  var corruptNextUnwrapPepper = false;
  var bioCancel = false;
  final secure = <String, String>{};

  Uint8List fakeWrap(int gen, Uint8List plain) {
    final blob = Uint8List(12 + plain.length + 16);
    blob[0] = gen;
    blob.setRange(12, 12 + plain.length, plain.reversed);
    return blob;
  }

  Uint8List fakeUnwrap(int gen, Uint8List blob) {
    if (blob.isEmpty || blob[0] != gen) {
      throw PlatformException(code: 'key_invalidated');
    }
    return Uint8List.fromList(
      blob.sublist(12, blob.length - 16).reversed.toList(),
    );
  }

  void mockKeystore() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(keystoreChannel, (call) async {
          switch (call.method) {
            case 'wrapPepper':
              if (hangWrapPepper) return Completer<Object?>().future;
              if (failWrapPepper) {
                throw PlatformException(code: 'keystore_failed');
              }
              return base64Encode(
                fakeWrap(deviceGen, base64Decode(call.arguments['data'])),
              );
            case 'unwrapPepper':
              final plain = fakeUnwrap(
                deviceGen,
                base64Decode(call.arguments['data']),
              );
              if (corruptNextUnwrapPepper) {
                corruptNextUnwrapPepper = false;
                plain[0] ^= 0xFF;
              }
              return base64Encode(plain);
            case 'wrapDek':
            case 'wrapDekBiometric':
              return base64Encode(
                fakeWrap(bioGen, base64Decode(call.arguments['data'])),
              );
            case 'unwrapDekBiometric':
              if (hangBioUnwrap) return Completer<Object?>().future;
              if (bioCancel) return null;
              return base64Encode(
                fakeUnwrap(bioGen, base64Decode(call.arguments['data'])),
              );
            case 'deleteKeys':
              deviceGen++;
              bioGen++;
              return true;
            case 'biometricStatus':
              return 'success';
            case 'deviceKeySecurityLevel':
              return 'trustedEnvironment';
            default:
              return null;
          }
        });
  }

  void mockSecureStorage() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (call) async {
          final key = call.arguments?['key'] as String?;
          switch (call.method) {
            case 'read':
              return secure[key];
            case 'write':
              secure[key!] = call.arguments['value'] as String;
              return null;
            case 'delete':
              secure.remove(key);
              return null;
            case 'deleteAll':
              secure.clear();
              return null;
            case 'containsKey':
              return secure.containsKey(key);
            case 'readAll':
              return Map<String, String>.from(secure);
            default:
              return null;
          }
        });
  }

  void mockPathProvider() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async {
          switch (call.method) {
            case 'getTemporaryDirectory':
            case 'getApplicationSupportDirectory':
            case 'getApplicationDocumentsDirectory':
            case 'getApplicationCacheDirectory':
              return tempDir.path;
            default:
              return null;
          }
        });
  }

  void clearKeystoreMock() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(keystoreChannel, null);
  }

  Future<bool> bioUnlock(Vault2Store store) => store.unlockWithBiometric(
    title: 'الجيب',
    subtitle: 'بصمة',
    negativeButton: 'إلغاء',
  );

  /// جيب v1 كما كان قبل v3، بمحتوى حساب وكبسولة وملاحظة.
  Future<Uint8List> buildV1Vault({
    String pin = '246801',
    bool separatedOnly = false,
    bool corruptBundle = false,
    bool bio = false,
    bool plaintextDek = false,
  }) async {
    final dek = Vault2Crypto.randomBytes(Vault2Crypto.keyLen);
    final salt = Vault2Crypto.newSalt();
    final kek = Vault2Crypto.deriveKey(pin, salt);
    final wrapped = Vault2Crypto.encryptText(Vault2Crypto.bytesToB64(dek), kek);
    final index = Vault2Crypto.encryptText(
      jsonEncode(
        Vault2Index(
          items: [
            Vault2Item(
              id: 'a-1',
              kind: Vault2Kind.account,
              name: 'حساب قديم',
              addedAtMs: 1,
              secretUser: 'user@example.com',
              secretPass: 'سرّ-قديم',
            ),
            Vault2Item(
              id: 'n-1',
              kind: Vault2Kind.note,
              name: 'ملاحظة قديمة',
              addedAtMs: 2,
              text: 'محتوى باقٍ',
            ),
            Vault2Item(
              id: 'c-1',
              kind: Vault2Kind.capsule,
              name: 'كبسولة',
              addedAtMs: 3,
              text: 'رسالة مستقبل',
              openAtMs: 4102444800000,
            ),
          ],
        ).toJson(),
      ),
      dek,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      if (!separatedOnly)
        Vault2Store.kKekBundle: corruptBundle
            ? '{تالف'
            : jsonEncode(<String, String>{'salt': salt, 'wrapped': wrapped}),
      Vault2Store.kKekSalt: salt,
      Vault2Store.kWrapped: wrapped,
      Vault2Store.kIndex: index,
      Vault2Store.kBio: bio,
    });
    if (plaintextDek) {
      secure[Vault2Store.kSecureDek] = Vault2Crypto.bytesToB64(dek);
    }
    Vault2Store.instance.lock();
    return dek;
  }

  setUp(() async {
    deviceGen = 1;
    bioGen = 1;
    failWrapPepper = false;
    hangWrapPepper = false;
    hangBioUnwrap = false;
    corruptNextUnwrapPepper = false;
    bioCancel = false;
    secure.clear();
    tempDir = await Directory.systemTemp.createTemp('thalab_vault_migration_');
    mockKeystore();
    mockSecureStorage();
    mockPathProvider();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Vault2Store.instance.wipe();
  });

  tearDown(() async {
    Vault2Keystore.operationTimeout = const Duration(seconds: 25);
    Vault2Keystore.biometricTimeout = const Duration(seconds: 90);
    clearKeystoreMock();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  group('حفظ البيانات القديمة عند الهجرة', () {
    test('مفاتيح منفصلة فقط (ما قبل الحزمة) تهاجر بكل الأدراج', () async {
      await buildV1Vault(separatedOnly: true);
      final store = Vault2Store.instance;
      final prefs = await SharedPreferences.getInstance();
      final indexBefore = prefs.getString(Vault2Store.kIndex);
      expect(await store.unlock('246801'), isTrue);
      await store.debugWaitForMaintenance();
      expect(store.accountCount, 1);
      expect(store.noteCount, 1);
      expect(store.capsuleCount, 1);
      expect(store.itemById('a-1')!.secretPass, 'سرّ-قديم');
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
      expect(prefs.getString(Vault2Store.kKekSalt), isNull);
      expect(prefs.getString(Vault2Store.kWrapped), isNull);
      expect(
        prefs.getString(Vault2Store.kIndex),
        indexBefore,
        reason: 'الهجرة لا تعيد تشفير الفهرس',
      );
    });

    test('حزمة v1 تالفة ترجع للمفاتيح المنفصلة وتهاجر', () async {
      await buildV1Vault(corruptBundle: true);
      final store = Vault2Store.instance;
      expect(await store.unlock('246801'), isTrue);
      await store.debugWaitForMaintenance();
      expect(store.noteCount, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNull);
    });

    test(
      'فشل لفّ pepper أثناء الهجرة يبقي v1 والفتح، والنجاح التالي يهاجر',
      () async {
        await buildV1Vault();
        final store = Vault2Store.instance;
        failWrapPepper = true;
        expect(
          await store.unlock('246801'),
          isTrue,
          reason: 'فشل الهجرة لا يمنع الفتح',
        );
        var prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(Vault2Store.kKekBundleV3), isNull);
        expect(prefs.getString(Vault2Store.kKekBundle), isNotNull);
        failWrapPepper = false;
        store.lock();
        expect(await store.unlock('246801'), isTrue);
        await store.debugWaitForMaintenance();
        prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
        expect(prefs.getString(Vault2Store.kKekBundle), isNull);
      },
    );

    test('تحقق راجع فاسد يلغي المرحلي ويبقي v1 سليمًا', () async {
      await buildV1Vault();
      final store = Vault2Store.instance;
      corruptNextUnwrapPepper = true;
      expect(await store.unlock('246801'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNull);
      expect(prefs.getString(Vault2Store.kKekBundleV3Pending), isNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNotNull);
      store.lock();
      expect(await store.unlock('246801'), isTrue);
      await store.debugWaitForMaintenance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
    });

    test('Keystore يظهر لاحقًا لجيب v1 احتياطي فيهاجر عند الفتح', () async {
      clearKeystoreMock();
      final store = Vault2Store.instance;
      expect(await store.setup('135790'), isTrue);
      await store.addNote('ملاحظة', 'نص');
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundle), isNotNull);
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNull);
      mockKeystore();
      store.lock();
      expect(await store.unlock('135790'), isTrue);
      await store.debugWaitForMaintenance();
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNull);
      expect(store.noteCount, 1);
    });

    test('مرحلي صالح ورئيسي تالف: يُرقّى المرحلي بلا فقد', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      final prefs = await SharedPreferences.getInstance();
      final good = prefs.getString(Vault2Store.kKekBundleV3)!;
      await prefs.setString(Vault2Store.kKekBundleV3Pending, good);
      await prefs.setString(Vault2Store.kKekBundleV3, '{تالف');
      store.lock();
      expect(await store.unlock('135790'), isTrue);
      expect(store.noteCount, 1);
      expect(prefs.getString(Vault2Store.kKekBundleV3), good);
      expect(prefs.getString(Vault2Store.kKekBundleV3Pending), isNull);
    });

    test(
      'انقطاع تغيير الرقم بعد المرحلي: الرقمان يفتحان حتى يُستعمل أحدهما',
      () async {
        // سلوك موثّق لا مرغوب بالضرورة: المرحلي يُكتب ويُتحقق منه
        // قبل الترقية، فانقطاع بينهما يبقي القديم (رئيسي) والجديد
        // (مرحلي) صالحين، وأول استعمال للجديد يرقّيه ويقتل القديم.
        final store = Vault2Store.instance;
        await store.setup('135790');
        final prefs = await SharedPreferences.getInstance();
        final oldBundle = prefs.getString(Vault2Store.kKekBundleV3)!;
        expect(await store.changePin('975310'), isTrue);
        final newBundle = prefs.getString(Vault2Store.kKekBundleV3)!;
        // محاكاة الانقطاع: رئيسي قديم + مرحلي جديد.
        await prefs.setString(Vault2Store.kKekBundleV3, oldBundle);
        await prefs.setString(Vault2Store.kKekBundleV3Pending, newBundle);
        store.lock();
        expect(await store.unlock('975310'), isTrue);
        expect(prefs.getString(Vault2Store.kKekBundleV3), newBundle);
        store.lock();
        expect(await store.unlock('135790'), isFalse);
        expect(await store.unlock('975310'), isTrue);
      },
    );
  });

  group('بقايا DEK الصريح القديم', () {
    test('بصمة مفعّلة وفتح PIN: يُلفّ ويُحذف الصريح', () async {
      await buildV1Vault(bio: true, plaintextDek: true);
      final store = Vault2Store.instance;
      expect(await store.unlock('246801'), isTrue);
      expect(secure.containsKey(Vault2Store.kSecureDek), isFalse);
      expect(await store.hasBiometricWrapped(), isTrue);
      store.lock();
      expect(await bioUnlock(store), isTrue);
      expect(store.noteCount, 1);
    });

    test('بصمة غير مفعّلة وفتح PIN: يُحذف الصريح ولا يبقى باب خلفي', () async {
      await buildV1Vault(bio: false, plaintextDek: true);
      final store = Vault2Store.instance;
      expect(await store.unlock('246801'), isTrue);
      expect(
        secure.containsKey(Vault2Store.kSecureDek),
        isFalse,
        reason: 'بقاء DEK صريح يلغي حماية v3',
      );
    });

    test('فتح انتقالي بالصريح القديم يهاجره للملفوف ويحذفه', () async {
      await buildV1Vault(bio: true, plaintextDek: true);
      final store = Vault2Store.instance;
      expect(await store.unlockWithStoredKey(), isTrue);
      expect(store.noteCount, 1);
      expect(secure.containsKey(Vault2Store.kSecureDek), isFalse);
      expect(await store.hasBiometricWrapped(), isTrue);
      store.lock();
      expect(await bioUnlock(store), isTrue);
    });

    test('إنشاء جديد فوق بقايا صريح قديم يحذفه', () async {
      secure[Vault2Store.kSecureDek] = Vault2Crypto.bytesToB64(
        Vault2Crypto.randomBytes(32),
      );
      final store = Vault2Store.instance;
      expect(await store.setup('135790'), isTrue);
      expect(secure.containsKey(Vault2Store.kSecureDek), isFalse);
    });
  });

  group('فقدان Keystore', () {
    test(
      'فقدان مفتاح الجهاز: PIN يفشل بلا مساس، والبصمة+تغيير الرقم يسترد',
      () async {
        final store = Vault2Store.instance;
        await store.setup('135790');
        await store.addNote('ملاحظة', 'نص باقٍ');
        expect(await store.setBiometricEnabled(true), isTrue);
        final prefs = await SharedPreferences.getInstance();
        final v3Before = prefs.getString(Vault2Store.kKekBundleV3);
        final indexBefore = prefs.getString(Vault2Store.kIndex);

        deviceGen++; // مفتاح الجهاز ضاع/أُبطل
        store.lock();
        expect(await store.unlock('135790'), isFalse);
        expect(
          prefs.getString(Vault2Store.kKekBundleV3),
          v3Before,
          reason: 'الفشل لا يعدّل الظرف',
        );
        expect(prefs.getString(Vault2Store.kIndex), indexBefore);
        expect(await store.hasPin(), isTrue);
        expect(
          await store.setupDetailed('975310'),
          Vault2SetupResult.alreadyExists,
          reason: 'لا بناء فوق جيب قائم ولو تعذّر فتحه',
        );

        // مفتاح البصمة مستقل: يفتح، وتغيير الرقم يكتب ظرف v3
        // جديدًا بمفتاح جهاز جديد فيعود مسار PIN.
        expect(await bioUnlock(store), isTrue);
        expect(await store.changePin('975310'), isTrue);
        store.lock();
        expect(await store.unlock('975310'), isTrue);
        expect(store.items.single.text, 'نص باقٍ');
      },
    );

    test('فقدان المفتاحين: لا فتح ولا بناء فوق، والبيانات كما هي', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      await store.setBiometricEnabled(true);
      final prefs = await SharedPreferences.getInstance();
      final v3Before = prefs.getString(Vault2Store.kKekBundleV3);
      final indexBefore = prefs.getString(Vault2Store.kIndex);
      deviceGen++;
      bioGen++;
      store.lock();
      expect(await store.unlock('135790'), isFalse);
      expect(await bioUnlock(store), isFalse);
      expect(prefs.getString(Vault2Store.kKekBundleV3), v3Before);
      expect(prefs.getString(Vault2Store.kIndex), indexBefore);
      expect(
        await store.setupDetailed('975310'),
        Vault2SetupResult.alreadyExists,
      );
      // الاسترداد الوحيد هنا: تصدير مشفر مستقل سابق، أو مسح
      // صريح من المستخدم. لا مسار صامت في الكود.
    });

    test('تغيير الرقم بلا Keystore على جيب v3 لا يخفّض لـv1', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      clearKeystoreMock();
      expect(await store.changePin('975310'), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(Vault2Store.kKekBundle),
        isNull,
        reason: 'لا رجوع لحزمة قابلة للتخمين',
      );
      mockKeystore();
      store.lock();
      expect(await store.unlock('975310'), isFalse);
      expect(
        await store.unlock('135790'),
        isTrue,
        reason: 'الرقم القديم يبقى عاملًا',
      );
      expect(store.noteCount, 1);
    });

    test('ظرف v3 معدّل (تكرارات مخفّضة) يرفض الفتح والبناء فوقه', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      final prefs = await SharedPreferences.getInstance();
      final tampered = jsonDecode(
        prefs.getString(Vault2Store.kKekBundleV3)!,
      ) as Map<String, dynamic>;
      tampered['iterations'] = 1000;
      await prefs.setString(Vault2Store.kKekBundleV3, jsonEncode(tampered));
      final indexBefore = prefs.getString(Vault2Store.kIndex);
      store.lock();
      expect(await store.unlock('135790'), isFalse);
      expect(prefs.getString(Vault2Store.kIndex), indexBefore);
      expect(
        await store.setupDetailed('975310'),
        Vault2SetupResult.alreadyExists,
      );
    });
  });

  group('تغيير البصمة', () {
    test('إبطال مفتاح البصمة: PIN يفتح ويعيد اللف، وv3 لا يتغير', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      await store.setBiometricEnabled(true);
      final prefs = await SharedPreferences.getInstance();
      final v3Before = prefs.getString(Vault2Store.kKekBundleV3);
      final wrappedBefore = prefs.getString(Vault2Store.kBioWrapped);

      bioGen++; // بصمة جديدة أبطلت المفتاح
      store.lock();
      expect(await bioUnlock(store), isFalse);
      expect(await store.unlock('135790'), isTrue);
      expect(
        prefs.getString(Vault2Store.kKekBundleV3),
        v3Before,
        reason: 'مسار PIN وpepper لا علاقة له بالبصمة',
      );
      expect(
        prefs.getString(Vault2Store.kBioWrapped),
        isNot(wrappedBefore),
        reason: 'أُعيد اللف بمفتاح البصمة الجديد',
      );
      store.lock();
      expect(await bioUnlock(store), isTrue);
      expect(store.noteCount, 1);
    });

    test('إلغاء موجّه البصمة لا يكسر شيئًا وPIN يفتح', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      await store.setBiometricEnabled(true);
      bioCancel = true;
      store.lock();
      expect(await bioUnlock(store), isFalse);
      expect(await store.unlock('135790'), isTrue);
      bioCancel = false;
      store.lock();
      expect(await bioUnlock(store), isTrue);
    });
  });

  group('إعادة التثبيت والمسح', () {
    test('مسح كامل ثم إنشاء جديد: القديم لا يفتح ولا يبقى محتوى', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('قديمة', 'تختفي');
      await store.setBiometricEnabled(true);
      final prefs = await SharedPreferences.getInstance();
      final oldWrapped = prefs.getString(Vault2Store.kBioWrapped);
      await store.wipe();
      expect(await store.hasPin(), isFalse);
      expect(await store.setup('975310'), isTrue);
      expect(store.noteCount, 0);
      // ملفوف بصمة الجيب القديم لو عاد بأي طريق لا يفتح الجديد.
      await prefs.setString(Vault2Store.kBioWrapped, oldWrapped!);
      await prefs.setBool(Vault2Store.kBio, true);
      store.lock();
      expect(await bioUnlock(store), isFalse);
      expect(await store.unlock('135790'), isFalse);
      expect(await store.unlock('975310'), isTrue);
      expect(store.noteCount, 0);
    });

    test('لا نسخ سحابي ولا نقل جهاز لبيانات الجيب (عقد المنصة)', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:dataExtractionRules'));
      final rules = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      final transfer = rules.substring(rules.indexOf('<device-transfer>'));
      expect(transfer, contains('domain="sharedpref"'));
      expect(transfer, contains('domain="file"'));
    });
  });

  group('الرجوع لإصدار أقدم بعد الهجرة', () {
    test(
      'الإصدار القديم لا يرى مفتاحًا ولا يبني فوق الفهرس، والترقية تعيد الفتح',
      () async {
        final store = Vault2Store.instance;
        await store.setup('135790');
        await store.addNote('ملاحظة', 'نص باقٍ');
        await store.setBiometricEnabled(true);
        final prefs = await SharedPreferences.getInstance();
        final v3 = prefs.getString(Vault2Store.kKekBundleV3)!;
        final indexBefore = prefs.getString(Vault2Store.kIndex);

        // ما يراه إصدار ما قبل v3: لا حزمة v1 ولا DEK صريح،
        // وفهرس موجود. مفاتيح v3/الملفوف مجهولة له فتُحذف من
        // المشهد هنا محاكاةً، ثم تُعاد كما كانت عند الترقية.
        expect(prefs.getString(Vault2Store.kKekBundle), isNull);
        expect(prefs.getString(Vault2Store.kKekSalt), isNull);
        expect(prefs.getString(Vault2Store.kWrapped), isNull);
        expect(secure.containsKey(Vault2Store.kSecureDek), isFalse);
        final bioWrapped = prefs.getString(Vault2Store.kBioWrapped);
        await prefs.remove(Vault2Store.kKekBundleV3);
        await prefs.remove(Vault2Store.kBioWrapped);
        store.lock();
        expect(await store.hasPin(), isFalse);
        expect(await store.hasOrphanIndex(), isTrue);
        expect(
          await store.setupDetailed('975310'),
          Vault2SetupResult.orphanIndex,
          reason: 'حارس الفهرس اليتيم يمنع المسح الصامت',
        );
        expect(prefs.getString(Vault2Store.kIndex), indexBefore);

        // الترقية من جديد: الظرف كما كان، والرقم نفسه يفتح.
        await prefs.setString(Vault2Store.kKekBundleV3, v3);
        await prefs.setString(Vault2Store.kBioWrapped, bioWrapped!);
        expect(await store.unlock('135790'), isTrue);
        expect(store.items.single.text, 'نص باقٍ');
      },
    );
  });

  group('النسخ الاحتياطية', () {
    const vaultKeys = <String>[
      Vault2Store.kKekBundleV3,
      Vault2Store.kKekBundleV3Pending,
      Vault2Store.kBioWrapped,
      Vault2Store.kKekBundle,
      Vault2Store.kKekSalt,
      Vault2Store.kWrapped,
      Vault2Store.kIndex,
      Vault2Store.kBio,
      Vault2Store.kFails,
      Vault2Store.kLockUntil,
      Vault2Store.kCapsuleNotif,
    ];

    test('النسخة العامة لا تخرج أي مفتاح جيب ولا تستورده فوق القائم', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'سرّ لا يسافر');
      await store.setBiometricEnabled(true);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', 'أحمد');

      for (final k in vaultKeys) {
        expect(isBackupAllowedKey(k), isFalse, reason: k);
      }
      final snapshot = backupSnapshotPrefs(prefs);
      expect(snapshot['user_name'], 'أحمد');
      expect(snapshot.keys.where((k) => k.startsWith('vault2_')), isEmpty);

      // نسخة قديمة/معدّلة تحمل مفاتيح جيب: الاستيراد يتجاهلها
      // ولا يمس الظرف ولا الفهرس القائمين.
      final v3Before = prefs.getString(Vault2Store.kKekBundleV3);
      final indexBefore = prefs.getString(Vault2Store.kIndex);
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs(<String, dynamic>{
          Vault2Store.kKekBundleV3: 'مزروع',
          Vault2Store.kIndex: 'مزروع',
          Vault2Store.kBioWrapped: 'مزروع',
          'user_name': 'اسم مستعاد',
        }),
      );
      expect(prefs.getString(Vault2Store.kKekBundleV3), v3Before);
      expect(prefs.getString(Vault2Store.kIndex), indexBefore);
      expect(prefs.getString('user_name'), 'اسم مستعاد');
      store.lock();
      expect(await store.unlock('135790'), isTrue);
      expect(store.noteCount, 1);
    });

    test(
      'تصدير الجيب المستقل: دورة كاملة بلا أسرار ظرف، وغلط كلمة المرور آمن',
      () async {
        final store = Vault2Store.instance;
        await store.setup('135790');
        await store.addNote('ملاحظة', 'محتوى التصدير');
        await store.addAccount(
          title: 'حساب',
          user: 'u@example.com',
          pass: 'كلمة-سرّ',
        );
        final prefs = await SharedPreferences.getInstance();
        final v3 = prefs.getString(Vault2Store.kKekBundleV3)!;

        final exported = await store.exportPocketEncrypted('password-123');
        expect(exported, isNot(contains('محتوى التصدير')));
        expect(exported, isNot(contains('كلمة-سرّ')));
        expect(exported, isNot(contains(v3)));
        expect(exported, isNot(contains('vault2_kek')));
        expect(exported, isNot(contains('135790')));

        final before = store.items.length;
        await expectLater(
          store.importPocketEncrypted(exported, 'password-999'),
          throwsA(anything),
        );
        expect(
          store.items.length,
          before,
          reason: 'استيراد فاشل لا يغيّر الفهرس',
        );

        final imported = await store.importPocketEncrypted(
          exported,
          'password-123',
        );
        expect(imported, 2);
        expect(store.items.length, before + 2);
        final names = store.items.map((i) => i.name).toSet();
        expect(names, containsAll(<String>['ملاحظة', 'حساب']));
        final ids = store.items.map((i) => i.id).toSet();
        expect(
          ids.length,
          store.items.length,
          reason: 'معرّفات جديدة بلا تصادم',
        );
      },
    );

    test('ظرف نسخة عامة لا يُقبل كتصدير جيب ولا العكس صيغةً', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      final general = await BackupCrypto.encryptBackupJsonAsync(
        jsonEncode(<String, dynamic>{
          'format': 'thalab-backup',
          'items': <dynamic>[],
        }),
        'password-123',
      );
      await expectLater(
        store.importPocketEncrypted(general, 'password-123'),
        throwsA(isA<Vault2Exception>()),
      );
      expect(store.items, isEmpty);
    });
  });

  group('قراءة ظرف v3 الصارمة', () {
    Map<String, dynamic> validMap() => <String, dynamic>{
      'format': Vault2Envelope.format,
      'version': Vault2Envelope.version,
      'kdf': Vault2Envelope.kdfName,
      'iterations': Vault2Envelope.defaultIterations,
      'salt': base64Encode(Uint8List(32)),
      'pepperWrapped': base64Encode(Uint8List(12 + 32 + 16)),
      'wrapped': 'v2:${base64Encode(Uint8List(12 + 44 + 16))}',
    };

    test('نسخة أخرى أو تكرارات خارج الحدود أو حقول ناقصة تُرفض', () {
      expect(Vault2Envelope.parse(jsonEncode(validMap())), isNotNull);
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (m) => m['version'] = 2,
        (m) => m['version'] = 4,
        (m) => m['format'] = 'other',
        (m) => m['kdf'] = 'PBKDF2-HMAC-SHA1',
        (m) => m['iterations'] = Vault2Envelope.maxAcceptedIterations + 1,
        (m) => m['iterations'] = '310000',
        (m) => m['salt'] = base64Encode(Uint8List(8)),
        (m) => m['pepperWrapped'] = base64Encode(Uint8List(20)),
        (m) => m['wrapped'] = 'plaintext-dek',
        (m) => m.remove('pepperWrapped'),
        (m) => m.remove('wrapped'),
      ]) {
        final m = validMap();
        mutate(m);
        expect(Vault2Envelope.parse(jsonEncode(m)), isNull);
      }
    });

    test('pepper بطول غلط لا يفتح ولو الرقم صحيح', () async {
      final dek = Vault2Crypto.randomBytes(Vault2Crypto.keyLen);
      final pepper = Vault2Crypto.randomBytes(Vault2Envelope.pepperLen);
      final bundle = await Vault2Envelope.create(
        pin: '135790',
        dek: dek,
        pepper: pepper,
        pepperWrappedB64: base64Encode(Uint8List(12 + 32 + 16)),
        iterations: Vault2Envelope.minAcceptedIterations,
      );
      expect(
        await Vault2Envelope.open(
          pin: '135790',
          bundle: bundle,
          pepper: Uint8List(16),
        ),
        isNull,
      );
      expect(
        await Vault2Envelope.open(
          pin: '135790',
          bundle: bundle,
          pepper: pepper,
        ),
        equals(dek),
      );
    });
  });

  group('تعليق Keystore لا يحبس الفتح ولا يفقد بيانات', () {
    test('هجرة v1 عالقة: الفتح يتم بمحتواه والهجرة للفتح التالي', () async {
      await buildV1Vault();
      final store = Vault2Store.instance;
      Vault2Keystore.operationTimeout = const Duration(milliseconds: 150);
      hangWrapPepper = true;
      expect(
        await store.unlock('246801'),
        isTrue,
        reason: 'رقم صحيح لا يُحبس خلف هجرة عالقة',
      );
      expect(store.noteCount, 1);
      expect(store.itemById('a-1')!.secretPass, 'سرّ-قديم');
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNull);
      expect(
        prefs.getString(Vault2Store.kKekBundle),
        isNotNull,
        reason: 'v1 يبقى عاملًا حتى تنجح الهجرة',
      );

      hangWrapPepper = false;
      store.lock();
      expect(await store.unlock('246801'), isTrue);
      await store.debugWaitForMaintenance();
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(Vault2Store.kKekBundleV3), isNotNull);
      expect(prefs.getString(Vault2Store.kKekBundle), isNull);
      expect(store.noteCount, 1);
    });

    test('موجّه بصمة عالق: مهلة مميزة والرقم يفتح بعده', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      await store.setBiometricEnabled(true);
      store.lock();
      Vault2Keystore.biometricTimeout = const Duration(milliseconds: 150);
      hangBioUnwrap = true;
      await expectLater(
        bioUnlock(store),
        throwsA(isA<Vault2KeystoreTimeoutException>()),
      );
      expect(store.unlocked, isFalse);
      hangBioUnwrap = false;
      expect(
        await store.unlock('135790'),
        isTrue,
        reason: 'مسار الرقم لا يتأثر بتعليق البصمة',
      );
      expect(store.noteCount, 1);
      store.lock();
      expect(await bioUnlock(store), isTrue);
    });

    test('موجّه بصمة عالق لا يحبس فتح الرقم خلفه', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      await store.setBiometricEnabled(true);
      store.lock();
      Vault2Keystore.biometricTimeout = const Duration(milliseconds: 800);
      hangBioUnwrap = true;
      final bioFuture = bioUnlock(store);
      // مستمع المهلة يُربط فورًا حتى لا يصل الخطأ بلا مستمع
      // أثناء انتظار فتح الرقم (اشتقاقه أطول من مهلة البصمة).
      final bioTimeout = expectLater(
        bioFuture,
        throwsA(isA<Vault2KeystoreTimeoutException>()),
      );
      // الرقم يفتح أثناء تعليق الموجّه، لا بعد مهلته.
      expect(await store.unlock('135790'), isTrue);
      expect(store.noteCount, 1);
      await bioTimeout;
      hangBioUnwrap = false;
    });

    test('تغيير رقم عالق: نتيجة مهلة والقديم يبقى عاملًا', () async {
      final store = Vault2Store.instance;
      await store.setup('135790');
      await store.addNote('ملاحظة', 'نص');
      Vault2Keystore.operationTimeout = const Duration(milliseconds: 150);
      hangWrapPepper = true;
      expect(
        await store.changePinDetailed('975310'),
        Vault2SetupResult.timeout,
      );
      hangWrapPepper = false;
      store.lock();
      expect(
        await store.unlock('135790'),
        isTrue,
        reason: 'الرقم القديم لم يمت بمهلة تغيير',
      );
      expect(store.noteCount, 1);
      expect(
        await store.changePin('975310'),
        isTrue,
        reason: 'إعادة المحاولة تنجح',
      );
      store.lock();
      expect(await store.unlock('975310'), isTrue);
    });
  });
}
