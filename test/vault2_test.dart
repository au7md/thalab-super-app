import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/vault2_crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/core/vault2_store.dart';

void main() {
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
        Vault2Crypto.decryptBytes(
          Uint8List.fromList(blob.sublist(0, 20)),
          k1,
        ),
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
    test('عنصر يُحفظ ويُقرأ بنفس القيم', () {
      const item = Vault2Item(
        id: 'i-1',
        kind: Vault2Kind.note,
        name: 'عنوان',
        folderId: 'f-1',
        addedAtMs: 1700000000000,
        text: 'محتوى',
        tag: 'حسابات',
        pinned: true,
        legacyId: '42',
      );
      final back = Vault2Item.fromJson(
        Map<String, dynamic>.from(jsonDecode(jsonEncode(item.toJson())) as Map),
      );
      expect(back.id, item.id);
      expect(back.kind, Vault2Kind.note);
      expect(back.name, item.name);
      expect(back.folderId, item.folderId);
      expect(back.text, item.text);
      expect(back.tag, item.tag);
      expect(back.pinned, isTrue);
      expect(back.legacyId, '42');
    });

    test('نوع غير معروف يُعامَل كملف', () {
      final item = Vault2Item.fromJson(<String, dynamic>{
        'id': 'x',
        'kind': 'weird',
        'name': 'a',
      });
      expect(item.kind, Vault2Kind.file);
    });

    test('مجلد يُحفظ ويُقرأ', () {
      const folder = Vault2Folder(id: 'f-1', name: 'صور', createdAtMs: 5);
      final back = Vault2Folder.fromJson(
        Map<String, dynamic>.from(
          jsonDecode(jsonEncode(folder.toJson())) as Map,
        ),
      );
      expect(back.id, 'f-1');
      expect(back.name, 'صور');
      expect(back.createdAtMs, 5);
    });

    test('الفهرس كامل يُحفظ ويُقرأ', () {
      final index = Vault2Index(
        folders: const [
          Vault2Folder(id: 'f-1', name: 'ملفات', createdAtMs: 1),
        ],
        items: const [
          Vault2Item(
            id: 'i-1',
            kind: Vault2Kind.photo,
            name: 'صورة.jpg',
            folderId: 'f-1',
            size: 1234,
            addedAtMs: 2,
          ),
        ],
      );
      final parsed = Vault2Index.parse(jsonEncode(index.toJson()));
      expect(parsed.folders.length, 1);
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

  group('ترحيل ملاحظات الخزنة القديمة', () {
    final legacy = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': '10',
        'title': 'بنك',
        'body': 'رقم الحساب 123',
        'tag': 'حسابات',
        'pinned': true,
        'date': '2026/12/1',
      },
      <String, dynamic>{
        'id': '11',
        'title': '',
        'body': 'ملاحظة بلا عنوان',
        'tag': 'شخصي',
      },
    ];

    test('يحوّل الملاحظة كما هي بلا فقد', () {
      final item = itemFromLegacyNote(legacy[0])!;
      expect(item.kind, Vault2Kind.note);
      expect(item.name, 'بنك');
      expect(item.text, 'رقم الحساب 123');
      expect(item.tag, 'حسابات');
      expect(item.pinned, isTrue);
      expect(item.legacyId, '10');
    });

    test('ملاحظة بلا عنوان تأخذ عنواناً افتراضياً', () {
      final item = itemFromLegacyNote(legacy[1])!;
      expect(item.name, 'ملاحظة منقولة');
      expect(item.text, 'ملاحظة بلا عنوان');
    });

    test('ملاحظة بلا معرّف أو فاضية تُتجاهل', () {
      expect(itemFromLegacyNote(<String, dynamic>{'title': 'x'}), isNull);
      expect(
        itemFromLegacyNote(<String, dynamic>{'id': '1', 'title': ' '}),
        isNull,
      );
    });

    test('لا تُنقل نفس الملاحظة مرتين', () {
      final first = pendingLegacyNotes(legacy, const []);
      expect(first.length, 2);
      final second = pendingLegacyNotes(legacy, first);
      expect(second, isEmpty);
      final third = pendingLegacyNotes(legacy, [first.first]);
      expect(third.length, 1);
      expect(third.first.legacyId, '11');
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

    test('كبسولة قديمة تتحول بموعدها ومفتاح مستقل', () {
      final item = itemFromLegacyCapsule(<String, dynamic>{
        'id': '77',
        'title': 'للمستقبل',
        'message': 'افتكر اللحظة دي',
        'unlockAtMs': 1893456000000,
      });
      expect(item, isNotNull);
      expect(item!.kind, Vault2Kind.capsule);
      expect(item.openAtMs, 1893456000000);
      expect(item.legacyId, 'cap:77');
      expect(itemFromLegacyCapsule(<String, dynamic>{}), isNull);
    });

    test('ملاحظة و7كبسولة بنفس الرقم ما يتلخبطوش', () {
      final items = pendingLegacyItems(
        notes: <Map<String, dynamic>>[
          {'id': '55', 'title': 'ملاحظة', 'body': 'أ'},
        ],
        capsules: <Map<String, dynamic>>[
          {'id': '55', 'title': 'كبسولة', 'message': 'ب', 'unlockAtMs': 9},
        ],
        current: const [],
      );
      expect(items.length, 2);
      expect(items.map((i) => i.legacyId).toSet().length, 2);
    });
  });

  group('النقل الكامل إلى الخزنة الموحّدة', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('ينقل ملاحظات وكبسولات ويتحقق من كل عنصر', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('123456'), isTrue);
      final report = await store.migrateLegacy(
        notes: <Map<String, dynamic>>[
          {
            'id': '1',
            'title': 'ملاحظة أولى',
            'body': 'نص أول',
            'tag': 'حسابات'
          },
          {
            'id': '2',
            'title': 'ملاحظة تانية',
            'body': 'نص تاني',
            'pinned': true
          },
        ],
        capsules: <Map<String, dynamic>>[
          {
            'id': '3',
            'title': 'كبسولة',
            'message': 'رسالة للمستقبل',
            'unlockAtMs': 1893456000000,
          },
        ],
      );
      expect(report.ok, isTrue, reason: report.error);
      expect(report.verified, 3);
      expect(report.failed, 0);
      expect(report.notesFound, 2);
      expect(report.capsulesFound, 1);
      expect(store.noteCount, 2);
      expect(store.capsuleCount, 1);
      expect(await store.legacyMigrated(), isTrue);
    });

    test('تشغيل تاني ما يكررش أي عنصر', () async {
      final store = Vault2Store.instance;
      await store.setup('123456');
      final notes = <Map<String, dynamic>>[
        {'id': '1', 'title': 'أ', 'body': 'ب'},
      ];
      final caps = <Map<String, dynamic>>[
        {'id': '2', 'title': 'ج', 'message': 'د', 'unlockAtMs': 9},
      ];
      await store.migrateLegacy(notes: notes, capsules: caps);
      final before = store.items.length;
      final again = await store.migrateLegacy(notes: notes, capsules: caps);
      expect(again.saved, isTrue);
      expect(again.verified, 0);
      expect(store.items.length, before);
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
      expect(prefs.getString(Vault2Store.kKekBundle), isNotNull,
          reason: 'الملح والمغلّف لازم يتكتبوا حزمة ذرية واحدة');
    });

    test('نتائج الإنشاء مكتوبة النوع لكل سبب', () async {
      final store = Vault2Store.instance;
      store.lock();
      expect(await store.setupDetailed('12345'), Vault2SetupResult.invalidPin);
      expect(await store.setupDetailed('111111'), Vault2SetupResult.weakPin);
      expect(await store.setupDetailed('135790'), Vault2SetupResult.success);
      expect(
          await store.setupDetailed('246801'), Vault2SetupResult.alreadyExists);
      expect(
          await store.changePinDetailed('000000'), Vault2SetupResult.weakPin);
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
          prefs.getString(Vault2Store.kIndex), 'v2:existing-encrypted-index');
      expect(
          await store.setupDetailed('135790'), Vault2SetupResult.orphanIndex);
      expect(await store.hasOrphanIndex(), isTrue);
      await store.deleteOrphanIndex();
      expect(await store.hasOrphanIndex(), isFalse);
      expect(await store.setupDetailed('135790'), Vault2SetupResult.success);
    });

    test('مفاتيح الخزنة القديمة ما اتغيّرتش بعد النقل', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'thalab_vault_notes_json': 'OLD_NOTES_BLOB',
        'thalab_time_capsules_json': 'OLD_CAPS_BLOB',
        'vault_dek_wrapped_v1': 'OLD_WRAPPED',
        'vault_pin_hash_v2': 'OLD_PIN_HASH',
        'vault_notes_count': 2,
        'vault_capsules_count': 1,
      });
      final store = Vault2Store.instance;
      await store.setup('123456');
      await store.migrateLegacy(
        notes: <Map<String, dynamic>>[
          {'id': '1', 'title': 'أ', 'body': 'ب'},
          {'id': '2', 'title': 'ج', 'body': 'د'},
        ],
        capsules: <Map<String, dynamic>>[
          {'id': '3', 'title': 'ه', 'message': 'و', 'unlockAtMs': 9},
        ],
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('thalab_vault_notes_json'), 'OLD_NOTES_BLOB');
      expect(prefs.getString('thalab_time_capsules_json'), 'OLD_CAPS_BLOB');
      expect(prefs.getString('vault_dek_wrapped_v1'), 'OLD_WRAPPED');
      expect(prefs.getString('vault_pin_hash_v2'), 'OLD_PIN_HASH');
      expect(prefs.getInt('vault_notes_count'), 2);
      expect(prefs.getInt('vault_capsules_count'), 1);
    });
  });
}
