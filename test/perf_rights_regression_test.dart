import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_progress.dart';
import 'package:thalab_app/core/mushaf_page_integrity.dart';
import 'package:thalab_app/core/vault2_crypto.dart';

/// Regression لحزمة الأداء/الأمان (بوابة ما قبل الإصدار):
/// تشفير جيب في compute، مفاتيح أذكار ثابتة مع هجرة،
/// وبصمة صفحات مصحف ببيان SHA256SUMS.
void main() {
  group('Vault2Crypto compute', () {
    final key = Uint8List.fromList(List<int>.generate(32, (i) => i));

    test('كبير: async يفك ما شفّره المتزامن والعكس (نفس الصيغة)', () async {
      final plain = Uint8List.fromList(
        List<int>.generate(
          Vault2Crypto.isolateThresholdBytes + 12345,
          (i) => i % 251,
        ),
      );
      final syncBlob = Vault2Crypto.encryptBytes(plain, key);
      expect(await Vault2Crypto.decryptBytesAsync(syncBlob, key), plain);

      final asyncBlob = await Vault2Crypto.encryptBytesAsync(plain, key);
      expect(asyncBlob.length, plain.length + Vault2Crypto.nonceLen + 16);
      expect(Vault2Crypto.decryptBytes(asyncBlob, key), plain);
    });

    test('صغير: async تحت العتبة يعمل ومفتاح خاطئ يعيد null', () async {
      final plain = Uint8List.fromList([1, 2, 3, 4, 5]);
      final blob = await Vault2Crypto.encryptBytesAsync(plain, key);
      expect(await Vault2Crypto.decryptBytesAsync(blob, key), plain);
      final wrong = Uint8List.fromList(List<int>.filled(32, 9));
      expect(await Vault2Crypto.decryptBytesAsync(blob, wrong), isNull);
    });
  });

  group('مفاتيح أذكار ثابتة', () {
    test('حتمية: نفس النص نفس المفتاح وبصيغة d1- سداسية', () {
      const text = 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ';
      expect(
        AdhkarProgress.stableDhikrKey(text),
        AdhkarProgress.stableDhikrKey(text),
      );
      expect(
        AdhkarProgress.stableDhikrKey(text),
        matches(RegExp(r'^d1-[0-9a-f]{16}$')),
      );
      // قيمة مرجعية محسوبة يدويًا من FNV-1a 64 فوق UTF-8:
      // تثبّت الخوارزمية ضد أي تغيير صامت يكسر المفضلة المحفوظة.
      expect(AdhkarProgress.stableDhikrKey(''), 'd1-cbf29ce484222325');
      expect(AdhkarProgress.stableDhikrKey('a'), 'd1-af63dc4c8601ec8c');
    });

    test('نصان مختلفان مفتاحان مختلفان والمسافات الطرفية لا تفرّق', () {
      expect(
        AdhkarProgress.stableDhikrKey('أستغفر الله'),
        isNot(AdhkarProgress.stableDhikrKey('أستغفر الله العظيم')),
      );
      expect(
        AdhkarProgress.stableDhikrKey('  ذكر  '),
        AdhkarProgress.stableDhikrKey('ذكر'),
      );
    });

    test('هجرة: قديم معروف يتحول، ثابت يبقى، غير معروف لا يُحذف', () async {
      const known = 'لَا إِلَهَ إِلَّا اللَّهُ';
      SharedPreferences.setMockInitialValues({
        AdhkarProgress.favoritesPrefsKey: [
          AdhkarProgress.legacyDhikrKey(known),
          'd1-0123456789abcdef',
          '999999999', // مفتاح قديم لنص لم يعد معروفًا
        ],
      });
      final prefs = await SharedPreferences.getInstance();
      final migrated = await AdhkarProgress.migrateFavoriteKeys(
        prefs,
        knownTexts: [known],
      );
      expect(migrated, [
        AdhkarProgress.stableDhikrKey(known),
        'd1-0123456789abcdef',
        '999999999',
      ]);
      expect(prefs.getStringList(AdhkarProgress.favoritesPrefsKey), migrated);
      expect(AdhkarProgress.isFavoriteKey(migrated.toSet(), known), isTrue);
    });

    test('صيغة السالب الخاطئة d1-- تُصلح ولا تضيع المفضلة', () async {
      // ما كتبته الصيغة الخاطئة لنص فارغ: مقدار القيمة الموقّعة.
      expect(
        AdhkarProgress.normalizeStableKey('d1--340d631b7bdddcdb'),
        'd1-cbf29ce484222325',
      );
      expect(
        AdhkarProgress.normalizeStableKey('d1-cbf29ce484222325'),
        'd1-cbf29ce484222325',
      );
      expect(AdhkarProgress.normalizeStableKey('999999999'), '999999999');
      SharedPreferences.setMockInitialValues({
        AdhkarProgress.favoritesPrefsKey: ['d1--340d631b7bdddcdb'],
      });
      final prefs = await SharedPreferences.getInstance();
      final migrated = await AdhkarProgress.migrateFavoriteKeys(
        prefs,
        knownTexts: const [''],
      );
      expect(migrated, ['d1-cbf29ce484222325']);
      expect(AdhkarProgress.isFavoriteKey(migrated.toSet(), ''), isTrue);
    });

    test('هجرة بلا تغيير لا تكتب ولا تفقد شيئًا', () async {
      const key = 'd1-aaaaaaaaaaaaaaaa';
      SharedPreferences.setMockInitialValues({
        AdhkarProgress.favoritesPrefsKey: [key],
      });
      final prefs = await SharedPreferences.getInstance();
      final migrated = await AdhkarProgress.migrateFavoriteKeys(
        prefs,
        knownTexts: const ['ذكر آخر'],
      );
      expect(migrated, [key]);
    });
  });

  group('بصمة صفحات المصحف', () {
    String manifestText({int pages = 604, String? corruptLine}) {
      final lines = [
        for (var p = 1; p <= pages; p++)
          '${MushafPageIntegrity.sha256Hex([p])}  '
              'page_${p.toString().padLeft(3, '0')}.webp',
      ];
      if (corruptLine != null) lines[10] = corruptLine;
      return lines.join('\n');
    }

    test('بيان كامل يُفك وصفحة مطابقة تمر ومخالفة تُرفض', () {
      final manifest = MushafPageIntegrity.parseManifest(manifestText());
      expect(manifest, isNotNull);
      expect(manifest!.length, 604);
      expect(MushafPageIntegrity.matchesManifest(manifest, 7, [7]), isTrue);
      expect(MushafPageIntegrity.matchesManifest(manifest, 7, [8]), isFalse);
      expect(MushafPageIntegrity.matchesManifest(manifest, 605, [1]), isFalse);
    });

    test('بيان ناقص أو سطر فاسد أو مكرر يعيد null (لا اعتماد جزئي)', () {
      expect(
        MushafPageIntegrity.parseManifest(manifestText(pages: 603)),
        isNull,
      );
      expect(
        MushafPageIntegrity.parseManifest(
          manifestText(corruptLine: 'ليس بصمة'),
        ),
        isNull,
      );
      final dup =
          '${manifestText()}\n'
          '${MushafPageIntegrity.sha256Hex([1])}  page_001.webp';
      expect(MushafPageIntegrity.parseManifest(dup), isNull);
      expect(MushafPageIntegrity.parseManifest(''), isNull);
    });

    test('BOM وCRLF وحروف كبيرة وعلامة ثنائي تُقبل، وسطر زائد يُرفض', () {
      final lines = [
        for (var p = 1; p <= 604; p++)
          '${MushafPageIntegrity.sha256Hex([p]).toUpperCase()} *'
              'page_${p.toString().padLeft(3, '0')}.webp',
      ];
      final manifest = MushafPageIntegrity.parseManifest(
        '\uFEFF${lines.join('\r\n')}\r\n',
      );
      expect(manifest, isNotNull);
      expect(MushafPageIntegrity.matchesManifest(manifest!, 7, [7]), isTrue);
      expect(
        MushafPageIntegrity.parseManifest(
          '${manifestText()}\n${MushafPageIntegrity.sha256Hex([1])}  '
          'extra.txt',
        ),
        isNull,
      );
    });

    test('sha256Hex قيمة مرجعية معروفة', () {
      // SHA-256("") المعروفة.
      expect(
        MushafPageIntegrity.sha256Hex(const []),
        'e3b0c44298fc1c149afbf4c8996fb924'
        '27ae41e4649b934ca495991b7852b855',
      );
    });
  });
}
