import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/vault2_crypto.dart';
import 'package:thalab_app/core/vault2_envelope.dart';

/// سرعة الفتح وظهور البصمة: اشتقاق أصلي بنفس الخوارزمية
/// والتكرارات (لا تخفيض أمان)، وموجّه لا يحبسه تطهير ولا
/// انشغال لحظي ولا غياب بصمة مسجّلة صامت.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.au7md.thalab_app/vault_keystore');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  // ملح ثابت 0..15 ومتجه PBKDF2-HMAC-SHA256 معروف مستقل
  // (حُسب خارج التطبيق): الرقم 135790.
  const saltB64 = 'AAECAwQFBgcICQoLDA0ODw==';
  const vector1000 =
      'cec46b703ff70f0f14a4abe01112580a0ad9852fc3c390adc6763934c9df52f6';
  const vector310k =
      'b13ed3290a226057c0633aaf8291afd2129abbe8a087edcdab06875c4a475dd1';

  String hex(List<int> b) =>
      b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  group('اشتقاق أصلي بلا تخفيض أمان', () {
    test('ناتج Dart يطابق المتجه المعروف عند 1000 و310k', () {
      expect(
        hex(Vault2Crypto.deriveKey('135790', saltB64, iterationCount: 1000)),
        vector1000,
      );
      expect(Vault2Envelope.defaultIterations, 310000);
      expect(
        hex(
          Vault2Crypto.deriveKey(
            '135790',
            saltB64,
            iterationCount: Vault2Envelope.defaultIterations,
          ),
        ),
        vector310k,
      );
    });

    test('deriveKeyAsync يستعمل الأصلي بنفس الوسائط', () async {
      Map<dynamic, dynamic>? seen;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'derivePinKey') {
          seen = call.arguments as Map<dynamic, dynamic>;
          return base64Encode(
            Vault2Crypto.deriveKey(
              '135790',
              saltB64,
              iterationCount: 1000,
            ),
          );
        }
        return null;
      });
      final key = await Vault2Crypto.deriveKeyAsync(
        '135790',
        saltB64,
        iterationCount: 1000,
      );
      expect(hex(key), vector1000);
      expect(seen?['pin'], '135790');
      expect(seen?['salt'], saltB64);
      expect(seen?['iterations'], 1000);
    });

    test('غياب الأصلي يرجع لعزل Dart بنفس الناتج', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      final key = await Vault2Crypto.deriveKeyAsync(
        '135790',
        saltB64,
        iterationCount: 1000,
      );
      expect(hex(key), vector1000);
    });

    test('خطأ قناة الأصلي يرجع لعزل Dart ولا يكسر الفتح', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'keystore_failed');
      });
      final key = await Vault2Crypto.deriveKeyAsync(
        '135790',
        saltB64,
        iterationCount: 1000,
      );
      expect(hex(key), vector1000);
    });

    test('عقد Kotlin: PBKDF2 أصلي 256 بت وحدود صارمة', () {
      final kt = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'VaultKeystoreChannel.kt',
      ).readAsStringSync();
      expect(kt, contains('"derivePinKey"'));
      expect(kt, contains('PBKDF2WithHmacSHA256'));
      expect(
        kt,
        contains('PBEKeySpec(pin.toCharArray(), salt, iterations, 256)'),
      );
      expect(kt, contains('iterations in 1..1000000'));
      expect(kt, contains('spec.clearPassword()'));
    });
  });

  group('ظهور البصمة', () {
    test('عقد Kotlin: فحص تسجيل وحارس موجّه عالق ونشاط حديث', () {
      final kt = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'VaultKeystoreChannel.kt',
      ).readAsStringSync();
      expect(kt, contains('"biometricStatus"'));
      expect(kt, contains('canAuthenticate'));
      expect(kt, contains('BIOMETRIC_STRONG'));
      expect(kt, contains('none_enrolled'));
      expect(kt, contains('biometric_unavailable'));
      expect(kt, contains('PROMPT_STALE_MS'));
      expect(kt, contains('activityRef = activity'));
      // لا تخفيض لضعيفة: المفتاح والموجّه قويان فقط.
      expect(kt, isNot(contains('BIOMETRIC_WEAK')));
    });

    test('التهيئة: البصمة قبل التطهير الخلفي لا بعده', () {
      final lock = File(
        'lib/features/more/vault2/vault2_lock_part.dart',
      ).readAsStringSync();
      final init = lock.substring(
        lock.indexOf('Future<void> _init()'),
        lock.indexOf('void _startTicker()'),
      );
      // التطهير خلفي غير منتظَر، وقراءة الحالة والموجّه لا
      // يقفزان فوقه باستثناء.
      expect(init, contains('unawaited(() async {'));
      expect(init.indexOf('hasPin()'), lessThan(init.indexOf('_biometric()')));
      expect(init, contains('addPostFrameCallback'));
      // إعادة محاولة الانشغال موجودة ومحدودة.
      expect(lock, contains('attempt < 2'));
      expect(lock, contains('_biometric(attempt: attempt + 1)'));
    });

    test('التفعيل يرفض بلا بصمة مسجلة ولا ترفضه حالة غامضة', () {
      final store = File('lib/core/vault2_store.dart').readAsStringSync();
      expect(store, contains('Vault2Keystore.biometricStatus()'));
      // رفض قاطع فقط: لا مسجّلة/لا عتاد. «unavailable» الغامضة
      // كانت ترفض تفعيل أحمد السليم، واللفّ القوي هو الحكم.
      expect(store, contains("status == 'none_enrolled'"));
      expect(store, contains("status == 'no_hardware'"));
      expect(store, isNot(contains("status != 'success'")));
      // انشغال لحظي عند اللفّ: إعادة محدودة لا فشل فوري.
      expect(store, contains('attempt < 3'));
      final kt = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'VaultKeystoreChannel.kt',
      ).readAsStringSync();
      expect(kt, contains('activity.applicationContext'));
      expect(kt, contains('security_update_required'));
      // مفتاح بصمة مُبطَل: حذف اسمه وحده وإعادة توليد بنفس القوة.
      expect(kt, contains('freshWrap'));
      // اشتراط المصادقة للتشفير نفسه ليس مفتاحًا تالفًا: حارس
      // صريح يرمي الخطأ قبل freshWrap فلا يُحذف مفتاح سليم
      // ولا ملفوف قائم بسببه، وisStaleKey لا يشمله أصلًا؛
      // والتفعيل يلفّ بموجّه مربوط بالتشفير.
      expect(kt, contains('"wrapDekBiometric"'));
      expect(
        kt,
        contains('if (first.error is UserNotAuthenticatedException)'),
      );
      expect(
        kt.indexOf('first.error is UserNotAuthenticatedException'),
        lessThan(
          kt.indexOf('if (isStaleKey(first.error)) return freshWrap(alias)'),
        ),
      );
      final staleKey = kt.substring(
        kt.indexOf('fun isStaleKey'),
        kt.indexOf('val (alias, key) = bioKeyForWrap()'),
      );
      expect(staleKey, contains('KeyPermanentlyInvalidatedException'));
      expect(staleKey, isNot(contains('UserNotAuthenticatedException')));
      final keystore = File('lib/core/vault2_keystore.dart').readAsStringSync();
      expect(keystore, contains("'wrapDekBiometric'"));
      expect(store, contains('promptTitle: promptTitle'));
      final lock = File(
        'lib/features/more/vault2/vault2_lock_part.dart',
      ).readAsStringSync();
      expect(lock, contains('promptTitle: l10n.vaultTitle'));
      expect(kt, isNot(contains('BIOMETRIC_WEAK')));
    });
  });
}
