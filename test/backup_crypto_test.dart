// material_ui migration is blocked repo-wide (see backup_screen.dart).
// ignore_for_file: deprecated_member_use

// نسخة احتياطية مشفّرة بكلمة مرور: ظرف مميَّز، فك كامل قبل أي
// استعادة، والأسرار مستثناة لأن التشفير يلفّ نفس حمولة التصدير.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_crypto.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/features/more/backup/backup_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

const _password = 'كلمة-سر-قوية-123';
// تكرارات قليلة للاختبارات فقط؛ الإنتاج يستخدم الافتراضي الأعلى.
const _fast = 1000;

String _plainPayload() => jsonEncode({
  'app': 'Thalab Super App',
  'version': 3,
  'profile': {'userName': 'أحمد'},
  'subjects': [
    {'name': 'قراءة'},
  ],
  'prefs': {'user_name': 'أحمد', 'quran_last_page': 42},
});

void main() {
  group('BackupCrypto', () {
    test('دورة كاملة: تشفير ثم فك يعيد نفس الحمولة', () {
      final plain = _plainPayload();
      final envelope = BackupCrypto.encryptBackupJson(
        plain,
        _password,
        iterations: _fast,
      );
      expect(BackupCrypto.isEncryptedBackupJson(envelope), isTrue);
      expect(BackupCrypto.isEncryptedBackupJson(plain), isFalse);
      // الظرف مميَّز بوضوح ولا يسرّب الحمولة
      final decoded = jsonDecode(envelope) as Map<String, dynamic>;
      expect(decoded['format'], 'thalab-encrypted-backup');
      expect(decoded['version'], 1);
      expect(decoded['kdf'], 'PBKDF2-HMAC-SHA256');
      expect(decoded['cipher'], 'AES-256-GCM');
      expect(envelope.contains('أحمد'), isFalse);
      expect(envelope.contains('قراءة'), isFalse);
      expect(BackupCrypto.decryptBackupJson(envelope, _password), plain);
    });

    test('ملح وnonce عشوائيان: تشفيران لنفس النص يختلفان', () {
      final a = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: _fast,
      );
      final b = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: _fast,
      );
      expect(a, isNot(b));
      final da = jsonDecode(a) as Map;
      final db = jsonDecode(b) as Map;
      expect(da['salt'], isNot(db['salt']));
      expect(da['nonce'], isNot(db['nonce']));
    });

    test('كلمة مرور خاطئة: خطأ واضح ولا نص جزئي', () {
      final envelope = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: _fast,
      );
      expect(
        () => BackupCrypto.decryptBackupJson(envelope, 'كلمة-غلط-تمامًا'),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.wrongPasswordOrTampered,
          ),
        ),
      );
    });

    test('عبث بالنص المشفّر يفشل الفك', () {
      final envelope = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: _fast,
      );
      final decoded = jsonDecode(envelope) as Map<String, dynamic>;
      final ct = decoded['ciphertext'] as String;
      // قلب أول حرف base64 لحرف مختلف صالح
      decoded['ciphertext'] =
          (ct.startsWith('A') ? 'B' : 'A') + ct.substring(1);
      expect(
        () => BackupCrypto.decryptBackupJson(jsonEncode(decoded), _password),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.wrongPasswordOrTampered,
          ),
        ),
      );
    });

    test('عبث بالترويسة (تخفيض التكرارات) يفشل الفك لأنها مربوطة AAD', () {
      final envelope = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: 5000,
      );
      final decoded = jsonDecode(envelope) as Map<String, dynamic>;
      decoded['iterations'] = _fast;
      expect(
        () => BackupCrypto.decryptBackupJson(jsonEncode(decoded), _password),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.wrongPasswordOrTampered,
          ),
        ),
      );
    });

    test('نص عادي ليس ظرفًا، وإصدار مجهول غير مدعوم، وبنية ناقصة تالفة', () {
      expect(
        () => BackupCrypto.decryptBackupJson(_plainPayload(), _password),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.notEncrypted,
          ),
        ),
      );
      final envelope = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: _fast,
      );
      final future = jsonDecode(envelope) as Map<String, dynamic>;
      future['version'] = 99;
      expect(
        () => BackupCrypto.decryptBackupJson(jsonEncode(future), _password),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.unsupported,
          ),
        ),
      );
      final broken = jsonDecode(envelope) as Map<String, dynamic>
        ..remove('salt');
      expect(
        () => BackupCrypto.decryptBackupJson(jsonEncode(broken), _password),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.malformed,
          ),
        ),
      );
    });

    test('كلمة مرور قصيرة مرفوضة عند الإنشاء', () {
      expect(
        () => BackupCrypto.encryptBackupJson(
          _plainPayload(),
          'قصيرة',
          iterations: _fast,
        ),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.passwordTooShort,
          ),
        ),
      );
    });

    test(
      'الأسرار مستثناة: الحمولة الملفوفة هي لقطة backup_prefs نفسها',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'user_name': 'أحمد',
          'vault_pin_hash_v2': 'deadbeef-secret',
          'vault2_dek_wrapped': 'wrapped-secret',
          'thalab_time_capsules_json': 'capsule-secret',
          'some_token': 'token-secret',
          'error_log_v1': 'log-secret',
        });
        final prefs = await SharedPreferences.getInstance();
        final payload = jsonEncode({
          'app': 'Thalab Super App',
          'version': 3,
          'prefs': backupSnapshotPrefs(prefs),
        });
        final envelope = BackupCrypto.encryptBackupJson(
          payload,
          _password,
          iterations: _fast,
        );
        for (final secret in [
          'deadbeef-secret',
          'wrapped-secret',
          'capsule-secret',
          'token-secret',
          'log-secret',
          'vault_pin_hash_v2',
        ]) {
          expect(envelope.contains(secret), isFalse, reason: secret);
        }
        final back = jsonDecode(
          BackupCrypto.decryptBackupJson(envelope, _password),
        ) as Map;
        final restoredPrefs = back['prefs'] as Map;
        expect(restoredPrefs['user_name'], 'أحمد');
        expect(restoredPrefs.containsKey('vault_pin_hash_v2'), isFalse);
        expect(restoredPrefs.containsKey('thalab_time_capsules_json'), isFalse);
        expect(restoredPrefs.containsKey('some_token'), isFalse);
      },
    );
  });

  group('استيراد/تصدير عبر الخدمة', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('نسخة عادية قديمة ما زالت تُستورد', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final hub = ThalabHubService.instance;
      final result = await hub.importBackup(_plainPayload());
      expect(result, BackupImportResult.success);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'أحمد');
      expect(prefs.getInt('quran_last_page'), 42);
    });

    test('نسخة مشفّرة تُستورد بكلمة المرور الصحيحة', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final hub = ThalabHubService.instance;
      final envelope = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: _fast,
      );
      final result = await hub.importBackup(envelope, password: _password);
      expect(result, BackupImportResult.success);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'أحمد');
    });

    test('مشفرة بلا كلمة مرور: تطلبها ولا تكتب شيئًا', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_name': 'قبل',
      });
      final hub = ThalabHubService.instance;
      final envelope = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: _fast,
      );
      expect(
        await hub.importBackup(envelope),
        BackupImportResult.passwordRequired,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'قبل');
    });

    test('كلمة خاطئة: لا استعادة جزئية إطلاقًا', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_name': 'قبل',
        'quran_last_page': 7,
      });
      final hub = ThalabHubService.instance;
      final envelope = BackupCrypto.encryptBackupJson(
        _plainPayload(),
        _password,
        iterations: _fast,
      );
      final result = await hub.importBackup(envelope, password: 'غلط-غلط-غلط');
      expect(result, BackupImportResult.wrongPasswordOrTampered);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'قبل');
      expect(prefs.getInt('quran_last_page'), 7);
    });

    test('حقل عتيق فاسد البنية يُتجاهل ولا يُزرع بصمت', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_name': 'قبل',
      });
      final hub = ThalabHubService.instance;
      final bad = jsonEncode({
        'app': 'Thalab Super App',
        'profile': {'userName': 'جديد'},
        'notes': ['ليست خريطة'],
      });
      final envelope = BackupCrypto.encryptBackupJson(
        bad,
        _password,
        iterations: _fast,
      );
      final result = await hub.importBackup(envelope, password: _password);
      // الحقول العتيقة (notes) تُتجاهل ولا تُزرع؛ الباقي الصالح يُطبق.
      expect(result, BackupImportResult.success);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('thalab_vault_notes_json'), isNull);
    });

    test('تصدير مشفّر من الخدمة يلفّ نفس الحمولة ويستبعد الأسرار', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_name': 'أحمد',
        'vault_pin_hash_v2': 'deadbeef-secret',
        'thalab_time_capsules_json': 'capsule-secret',
      });
      final hub = ThalabHubService.instance;
      final envelope = await hub.exportEncryptedBackupJson(_password);
      expect(BackupCrypto.isEncryptedBackupJson(envelope), isTrue);
      expect(envelope.contains('deadbeef-secret'), isFalse);
      expect(envelope.contains('capsule-secret'), isFalse);
      expect(envelope.contains('أحمد'), isFalse);
      final plain = BackupCrypto.decryptBackupJson(envelope, _password);
      final decoded = jsonDecode(plain) as Map<String, dynamic>;
      expect(decoded['app'], 'Thalab Super App');
      expect(decoded['vaultExcluded'], isTrue);
      expect(
        (decoded['prefs'] as Map).containsKey('vault_pin_hash_v2'),
        isFalse,
      );
      expect(
        (decoded['prefs'] as Map).containsKey('thalab_time_capsules_json'),
        isFalse,
      );
    });
  });

  group('واجهة النسخ الاحتياطي', () {
    setUpAll(loadFonts);

    testWidgets('مفتاح التشفير يُظهر حقلي كلمة المرور وتحذير النسيان', (
      t,
    ) async {
      seedPreferences();
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const BackupScreen(),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await t.tap(find.text('إنشاء نسخة جديدة'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('تشفير النسخة بكلمة مرور'), findsOneWidget);
      expect(find.text('كلمة مرور النسخة'), findsOneWidget);

      await t.tap(find.byType(Switch));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('كلمة مرور النسخة'), findsNothing);
      await t.tap(find.byType(Switch));
      await t.pump(const Duration(milliseconds: 300));

      expect(find.text('كلمة مرور النسخة'), findsOneWidget);
      expect(find.text('تأكيد كلمة المرور'), findsOneWidget);
      expect(
        find.textContaining('لو نسيتها فلن يمكن استعادة هذه النسخة أبدًا'),
        findsOneWidget,
      );
      // حقول كلمة المرور مخفية النص افتراضيًا
      final fields = t.widgetList<TextField>(find.byType(TextField)).toList();
      final passwordFields = fields
          .where((f) => f.decoration?.labelText != null)
          .toList();
      expect(passwordFields, hasLength(2));
      expect(passwordFields.every((f) => f.obscureText), isTrue);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
