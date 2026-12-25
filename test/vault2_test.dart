import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/error_log.dart';
import 'package:thalab_app/core/vault2_crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/core/vault2_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const keystoreChannel = MethodChannel('com.au7md.thalab_app/vault_keystore');
  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final secure = <String, String>{};
  late Directory tempDir;

  Uint8List fakeWrap(Uint8List plain) {
    final blob = Uint8List(12 + plain.length + 16);
    blob.setRange(12, 12 + plain.length, plain.reversed);
    return blob;
  }

  Uint8List fakeUnwrap(Uint8List blob) =>
      Uint8List.fromList(blob.sublist(12, blob.length - 16).reversed.toList());

  void mockPlatformChannels() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(keystoreChannel, (call) async {
      switch (call.method) {
        case 'wrapPepper':
        case 'wrapDek':
        case 'wrapDekBiometric':
          return base64Encode(
            fakeWrap(base64Decode(call.arguments['data'] as String)),
          );
        case 'unwrapPepper':
        case 'unwrapDekBiometric':
          return base64Encode(
            fakeUnwrap(base64Decode(call.arguments['data'] as String)),
          );
        case 'deleteKeys':
          return true;
        case 'biometricStatus':
          return 'success';
        case 'deviceKeySecurityLevel':
          return 'trustedEnvironment';
        default:
          return null;
      }
    });
    messenger.setMockMethodCallHandler(secureChannel, (call) async {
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
    messenger.setMockMethodCallHandler(pathChannel, (call) async {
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

  void clearPlatformChannels() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(keystoreChannel, null);
    messenger.setMockMethodCallHandler(secureChannel, null);
    messenger.setMockMethodCallHandler(pathChannel, null);
  }

  group('Vault2Crypto نص', () {
    test('يشفّر ويفك نفس النص', () {
      final key = Vault2Crypto.deriveKey('123456', Vault2Crypto.newSalt());
      const plain = 'ملاحظة سرية: 1234 abc';
      final blob = Vault2Crypto.encryptText(plain, key);
      expect(Vault2Crypto.isEncrypted(blob), isTrue);
      expect(Vault2Crypto.decryptText(blob, key), plain);
    });

    test('المفتاح الغلط لا يفك', () {
      final salt = Vault2Crypto.newSalt();
      final k1 = Vault2Crypto.deriveKey('123456', salt);
      final k2 = Vault2Crypto.deriveKey('654321', salt);
      final blob = Vault2Crypto.encryptText('سر', k1);
      expect(Vault2Crypto.decryptText(blob, k2), isNull);
    });

    test('التلاعب في المحتوى يُكتشف', () {
      final key = Vault2Crypto.deriveKey('123456', Vault2Crypto.newSalt());
      final blob = Vault2Crypto.encryptText('سر', key);
      final raw = base64Decode(blob.substring(Vault2Crypto.prefix.length));
      raw[raw.length - 1] = raw[raw.length - 1] ^ 0xFF;
      final tampered = '${Vault2Crypto.prefix}${base64Encode(raw)}';
      expect(Vault2Crypto.decryptText(tampered, key), isNull);
    });

    test('نص غير مشفّر أو تالف يُرجع null', () {
      final key = Vault2Crypto.deriveKey('123456', Vault2Crypto.newSalt());
      expect(Vault2Crypto.decryptText('hello', key), isNull);
      expect(Vault2Crypto.decryptText('v2:###', key), isNull);
      expect(Vault2Crypto.isEncrypted('v1:abc'), isFalse);
    });
  });

  group('Vault2Crypto بايتات', () {
    test('ملف 200 كيلو يشفّر ويفك بنفس البايتات', () {
      final key = Vault2Crypto.deriveKey('123456', Vault2Crypto.newSalt());
      final data = Uint8List.fromList(
        List<int>.generate(200000, (i) => i % 256),
      );
      final blob = Vault2Crypto.encryptBytes(data, key);
      expect(blob.length, greaterThan(data.length));
      final back = Vault2Crypto.decryptBytes(blob, key);
      expect(back, isNotNull);
      expect(back!.length, data.length);
      for (var i = 0; i < data.length; i += 997) {
        expect(back[i], data[i]);
      }
    });

    test('مفتاح غلط أو محتوى مبتور لا يفك', () {
      final salt = Vault2Crypto.newSalt();
      final k1 = Vault2Crypto.deriveKey('123456', salt);
      final k2 = Vault2Crypto.deriveKey('111112', salt);
      final blob = Vault2Crypto.encryptBytes(
        Uint8List.fromList([1, 2, 3, 4, 5]),
        k1,
      );
      expect(Vault2Crypto.decryptBytes(blob, k2), isNull);
      expect(
        Vault2Crypto.decryptBytes(Uint8List.fromList(blob.sublist(0, 20)), k1),
        isNull,
      );
      expect(Vault2Crypto.decryptBytes(Uint8List(4), k1), isNull);
    });
  });

  group('اشتقاق المفتاح', () {
    test('نفس الرقم ونفس الملح = نفس المفتاح', () {
      final salt = Vault2Crypto.newSalt();
      final a = Vault2Crypto.deriveKey('123456', salt);
      final b = Vault2Crypto.deriveKey('123456', salt);
      expect(a.length, Vault2Crypto.keyLen);
      expect(a, equals(b));
    });

    test('ملح مختلف = مفتاح مختلف', () {
      final a = Vault2Crypto.deriveKey('123456', Vault2Crypto.newSalt());
      final b = Vault2Crypto.deriveKey('123456', Vault2Crypto.newSalt());
      expect(a, isNot(equals(b)));
    });
  });

  group('قواعد الرقم السري', () {
    test('يقبل 6 أرقام فقط', () {
      expect(Vault2Pin.isValid('123456'), isTrue);
      expect(Vault2Pin.isValid('000000'), isTrue);
      expect(Vault2Pin.isValid('12345'), isFalse);
      expect(Vault2Pin.isValid('1234567'), isFalse);
      expect(Vault2Pin.isValid('12345a'), isFalse);
      expect(Vault2Pin.isValid(''), isFalse);
    });

    test('يرصد الأرقام المكرّرة', () {
      expect(Vault2Pin.isWeak('000000'), isTrue);
      expect(Vault2Pin.isWeak('999999'), isTrue);
      expect(Vault2Pin.isWeak('123456'), isFalse);
    });
  });

  group('الموديلات', () {
    test('حساب سري يُحفظ ويُقرأ بمستخدمه وكلمة سره وانتهائه', () {
      const item = Vault2Item(
        id: 'a-1',
        kind: Vault2Kind.account,
        name: 'بنك',
        addedAtMs: 1700000000000,
        text: 'ملاحظة',
        pinned: true,
        secretUser: 'ahmed.bank',
        secretPass: 's3cret',
        expiresAtMs: 1893456000000,
      );
      final back = Vault2Item.fromJson(
        Map<String, dynamic>.from(jsonDecode(jsonEncode(item.toJson())) as Map),
      );
      expect(back.kind, Vault2Kind.account);
      expect(back.secretUser, 'ahmed.bank');
      expect(back.secretPass, 's3cret');
      expect(back.expiresAtMs, 1893456000000);
      expect(back.isExpiredAt(1893456000000), isTrue);
      expect(back.isExpiredAt(1000), isFalse);
    });

    test('نوع غير معروف يُعامَل كملف', () {
      final item = Vault2Item.fromJson(<String, dynamic>{
        'id': 'x',
        'kind': 'weird',
        'name': 'a',
      });
      expect(item.kind, Vault2Kind.file);
    });

    test('الفهرس يُحفظ ويُقرأ، ومجلدات فهرس قديم تُتجاهل بلا فقد عناصر', () {
      final parsed = Vault2Index.parse(
        jsonEncode(<String, dynamic>{
          'version': 1,
          'folders': [
            {'id': 'f-1', 'name': 'ملفات', 'createdAtMs': 1},
          ],
          'items': [
            {
              'id': 'i-1',
              'kind': 'photo',
              'name': 'صورة.jpg',
              'folderId': 'f-1',
              'size': 1234,
              'addedAtMs': 2,
            },
          ],
        }),
      );
      expect(parsed.items.length, 1);
      expect(parsed.items.first.kind, Vault2Kind.photo);
      expect(parsed.items.first.size, 1234);
    });

    test('نص تالف أو فارغ = فهرس فارغ بلا استثناء', () {
      expect(Vault2Index.parse(null).items, isEmpty);
      expect(Vault2Index.parse('').items, isEmpty);
      expect(Vault2Index.parse('{ليس JSON').items, isEmpty);
      expect(Vault2Index.parse('[]').items, isEmpty);
    });
  });

  group('كبسولة الزمن', () {
    test('الموعد يُحفظ ويُقرأ كما هو', () {
      final item = Vault2Item(
        id: 'c1',
        kind: Vault2Kind.capsule,
        name: 'رسالة',
        addedAtMs: 1000,
        text: 'نص',
        openAtMs: 1893456000000,
      );
      final back = Vault2Item.fromJson(item.toJson());
      expect(back.kind, Vault2Kind.capsule);
      expect(back.openAtMs, 1893456000000);
      expect(back.text, 'نص');
    });
  });

  group('خزنة الثعلب السرية', () {
    setUp(() async {
      secure.clear();
      tempDir = await Directory.systemTemp.createTemp('thalab_vault2_test_');
      mockPlatformChannels();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await Vault2Store.instance.wipe();
    });

    tearDown(() async {
      clearPlatformChannels();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test(
      'فشل التحقق بعد الكتابة بيتسجل في سجل الأخطاء ويرمي زي ما هو',
      () async {
        final store = Vault2Store.instance;
        expect(await store.setup('123456'), isTrue);
        await ErrorLog.instance.clear();
        Vault2Store.debugWriteHook = (file, bytes) async {
          // بايتات مش صالحة: فك التحقق هيرمي، فالموضع هيتسجل.
          await file.writeAsBytes(Uint8List(64));
        };
        try {
          await expectLater(
            store.importBytes(
              bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
              name: 'x.bin',
            ),
            throwsA(isA<Vault2Exception>()),
          );
        } finally {
          Vault2Store.debugWriteHook = null;
        }
        // التسجيل بيتم في طابور غير متزامن؛ نستناه يقفل قبل القراءة.
        await pumpEventQueue();
        final items = await ErrorLog.instance.entries();
        final logged = items
            .where((e) => e['w'] == 'vault2:write-verify-failed')
            .toList();
        expect(logged, hasLength(1), reason: 'التسجيل بيحصل عند الفشل');
        expect(logged.single['x'], isNotEmpty, reason: 'نوع الخطأ متسجل');
        expect(store.fileCount, 0, reason: 'مفيش عنصر اتضاف بعد الفشل');
      },
    );

    test('حساب وملاحظة وكبسولة في أدراجها بعدّادات صادقة', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('123456'), isTrue);
      await store.addAccount(title: 'بنك', user: 'ahmed.bank', pass: 's3cret');
      await store.addNote('ملاحظة', 'نص');
      await store.addCapsule(
        'للمستقبل',
        'رسالة',
        openAtMs: DateTime.now()
            .add(const Duration(days: 30))
            .millisecondsSinceEpoch,
      );
      expect(store.accountCount, 1);
      expect(store.noteCount, 1);
      expect(store.capsuleCount, 1);
      expect(store.filesDrawerCount, 0);
      store.lock();
      expect(store.items, isEmpty);
      expect(await store.unlock('123456'), isTrue);
      expect(store.items.length, 3);
      expect(
        store.items.firstWhere((i) => i.kind == Vault2Kind.account).secretPass,
        's3cret',
      );
    });

    test('المنتهي ذاتيًا يُحذف عند أول فتح بعد موعده', () async {
      final store = Vault2Store.instance;
      await store.setup('123456');
      await store.addNote(
        'مؤقتة',
        'تختفي',
        expiresAtMs: DateTime.now()
            .subtract(const Duration(hours: 1))
            .millisecondsSinceEpoch,
      );
      await store.addNote('باقية', 'تبقى');
      store.lock();
      expect(await store.unlock('123456'), isTrue);
      expect(store.noteCount, 1);
      expect(store.items.single.name, 'باقية');
    });

    test('تصدير مشفر مستقل يُستورد في جيب جديد، وكلمة غلط تُرفض', () async {
      final store = Vault2Store.instance;
      await store.setup('123456');
      await store.addAccount(title: 'بنك', user: 'u', pass: 'p');
      await store.addNote('ملاحظة', 'نص');
      final envelope = await store.exportPocketEncrypted('password-123');
      expect(envelope.contains('s3cret'), isFalse);
      expect(envelope.contains('ملاحظة'), isFalse);
      await store.wipe();
      expect(await store.hasPin(), isFalse);
      await store.setup('654321');
      await expectLater(
        store.importPocketEncrypted(envelope, 'wrong-password'),
        throwsA(anything),
      );
      expect(store.items, isEmpty);
      final count = await store.importPocketEncrypted(envelope, 'password-123');
      expect(count, 2);
      expect(store.accountCount, 1);
      expect(store.noteCount, 1);
    });

    test('رقم ضعيف مكرّر مرفوض في الإنشاء والتغيير', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('000000'), isFalse);
      expect(await store.setup('135790'), isTrue);
      expect(await store.changePin('111111'), isFalse);
      expect(await store.changePin('246801'), isTrue);
      store.lock();
      expect(await store.unlock('135790'), isFalse);
      expect(await store.unlock('246801'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(Vault2Store.kKekBundleV3),
        isNotNull,
        reason: 'الملح والمغلّف لازم يتكتبوا حزمة ذرية واحدة',
      );
    });

    test('نتائج الإنشاء مكتوبة النوع لكل سبب', () async {
      final store = Vault2Store.instance;
      expect(await store.setupDetailed('12345'), Vault2SetupResult.invalidPin);
      expect(await store.setupDetailed('111111'), Vault2SetupResult.weakPin);
      expect(await store.setupDetailed('135790'), Vault2SetupResult.success);
      expect(
        await store.setupDetailed('246801'),
        Vault2SetupResult.alreadyExists,
      );
      expect(
        await store.changePinDetailed('000000'),
        Vault2SetupResult.weakPin,
      );
    });

    test('إنشاء فوق فهرس موجود بلا مفتاح مرفوض', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        Vault2Store.kIndex: 'v2:existing-encrypted-index',
      });
      final store = Vault2Store.instance;
      store.lock();
      expect(await store.setup('135790'), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(Vault2Store.kIndex),
        'v2:existing-encrypted-index',
      );
      expect(
        await store.setupDetailed('135790'),
        Vault2SetupResult.orphanIndex,
      );
      expect(await store.hasOrphanIndex(), isTrue);
      await store.deleteOrphanIndex();
      expect(await store.hasOrphanIndex(), isFalse);
      expect(await store.setupDetailed('135790'), Vault2SetupResult.success);
    });

    test(
      'تطهير بقايا القديمة يحذف مفاتيحها بلا قراءة، والمسح يصفّر الكل',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'thalab_vault_notes_json': 'OLD_NOTES_BLOB',
          'thalab_time_capsules_json': 'OLD_CAPS_BLOB',
          'vault_dek_wrapped_v1': 'OLD_WRAPPED',
          'vault_pin_hash_v2': 'OLD_PIN_HASH',
          'vault_notes_count': 2,
          'vault_capsules_count': 1,
          'vault2_legacy_migrated': true,
        });
        await Vault2Store.purgeOldVaultRemnants();
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('thalab_vault_notes_json'), isNull);
        expect(prefs.getString('thalab_time_capsules_json'), isNull);
        expect(prefs.getString('vault_dek_wrapped_v1'), isNull);
        expect(prefs.getString('vault_pin_hash_v2'), isNull);
        expect(prefs.getInt('vault_notes_count'), isNull);
        final store = Vault2Store.instance;
        await store.setup('123456');
        await store.addNote('ملاحظة', 'نص');
        await store.wipe();
        expect(await store.hasPin(), isFalse);
        expect(prefs.getString(Vault2Store.kIndex), isNull);
        expect(prefs.getString(Vault2Store.kKekBundleV3), isNull);
        expect(prefs.getBool('vault2_legacy_migrated'), isNull);
        expect(store.items, isEmpty);
        expect(store.unlocked, isFalse);
      },
    );
  });
}
