import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/vault2_credential.dart';

import 'support/lib_source.dart';

/// محاكاة الخزنة المعتمدة: اختيار ٤/٥/٦/نمط/نص بدقة،
/// والخزنة القائمة برقم ٦ تفتح كما هي بلا مسح.
void main() {
  group('Vault2Credential', () {
    test('أطوال الأرقام دقيقة', () {
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pin4, '1234'),
        isTrue,
      );
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pin4, '12345'),
        isFalse,
      );
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pin5, '12345'),
        isTrue,
      );
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pin6, '123456'),
        isTrue,
      );
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pin6, '12345a'),
        isFalse,
      );
    });

    test('النمط ٤ نقاط على الأقل بلا تكرار', () {
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pattern, '0147'),
        isTrue,
      );
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pattern, '014'),
        isFalse,
      );
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pattern, '0114'),
        isFalse,
      );
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.pattern, '0149'),
        isFalse,
      );
    });

    test('النص ٨ أحرف على الأقل', () {
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.text, 'عبارة سرية'),
        isTrue,
      );
      expect(
        Vault2Credential.isValid(Vault2CredentialMethod.text, 'قصيرة'),
        isFalse,
      );
    });

    test('الضعيف مرفوض في كل طريقة', () {
      expect(
        Vault2Credential.isWeak(Vault2CredentialMethod.pin4, '1111'),
        isTrue,
      );
      expect(
        Vault2Credential.isWeak(Vault2CredentialMethod.pattern, '012'),
        isFalse, // غير صالح أصلًا (أقل من ٤)
      );
      expect(
        Vault2Credential.isWeak(Vault2CredentialMethod.pattern, '036'),
        isFalse,
      );
      expect(
        Vault2Credential.isWeak(Vault2CredentialMethod.text, 'aaaaaaaa'),
        isTrue,
      );
      expect(
        Vault2Credential.isWeak(Vault2CredentialMethod.pin6, '123456'),
        isFalse,
      );
    });

    test('غياب الطريقة المحفوظة = خزنة قائمة برقم ٦', () {
      expect(
        Vault2CredentialMethod.fromStorage(null),
        Vault2CredentialMethod.pin6,
      );
      expect(
        Vault2CredentialMethod.fromStorage('غير-معروف'),
        Vault2CredentialMethod.pin6,
      );
      for (final m in Vault2CredentialMethod.values) {
        expect(Vault2CredentialMethod.fromStorage(m.storageValue), m);
      }
    });
  });

  group('عقود المصدر', () {
    String read(String path) => libSource(path);

    test('المخزن يحفظ الطريقة تلميحًا ولا يمس الاشتقاق', () {
      final store = read('lib/core/vault2_store.dart');
      expect(store, contains("kCredMethod = 'vault2_credential_method_v1'"));
      expect(store, contains('Vault2Credential.isValid(method, pin)'));
      expect(
        store,
        contains(
          'prefs.setString(Vault2Store.kCredMethod, method.storageValue)',
        ),
      );
      // الفتح كما كان: أي سر يمر للاشتقاق بلا شرط طول جديد،
      // فخزنة ٦ القائمة تفتح برقمها الحالي.
      expect(
        store,
        isNot(
          contains(
            'Vault2Credential.isValid(method, pin);\n    final prefs = await _prefs;\n    if (_hasAnyBundle',
          ),
        ),
      );
    });

    test('أول فتح اختيار، والقائمة برقم ٦ على شاشة قفلها', () {
      final screen = read('lib/features/more/vault2/vault2_screen.dart');
      expect(screen, contains('_buildMethodChoice(context)'));
      expect(screen, contains('_buildCredentialEntry(context)'));
      expect(screen, contains('return _buildLock(context);'));
      expect(screen, contains('_buildVaultHome(context)'));
    });

    test('شاشة الاختيار والداخل كما المحاكاة', () {
      final setup = read('lib/features/more/vault2/vault2_setup_part.dart');
      for (final m in ['pin4', 'pin5', 'pin6', 'pattern', 'text']) {
        expect(setup, contains('Vault2CredentialMethod.$m'));
      }
      expect(setup, contains('vaultForgotFinalWarn'));
      expect(setup, contains('_bioWanted'));
      final home = read('lib/features/more/vault2/vault2_home_part.dart');
      expect(home, contains('vaultYourDrawers'));
      expect(home, contains('vaultEncryptedOnDevice'));
      expect(home, contains('vaultNextCapsule'));
      expect(home, contains('vaultAddToVault'));
      expect(home, contains('_lockNow'));
      expect(home, contains('_showAddSheet'));
    });

    test('تفاصيل الطريقة منفصلة عن مسار القوة بلا تداخل', () {
      final setup = read('lib/features/more/vault2/vault2_setup_part.dart');
      // القوة مسار ثابت مستقل بفاصل، واسمها سطران ومؤشرها
      // خمس درجات؛ والتفاصيل تأخذ المساحة الباقية وحدها.
      expect(setup, contains('_strengthRail(context, o.\$4, o.\$5'));
      expect(setup, contains("label.replaceFirst(' ', '\\n')"));
      expect(setup, contains('for (var i = 0; i < 5; i++)'));
      expect(setup, contains('width: 1,\n                height: 44'));
      expect(
        setup,
        contains('constraints: const BoxConstraints(minHeight: 72)'),
      );
      // لا قصّ للتفاصيل بسطر واحد، والمعاينة تنكمش داخل
      // مساحتها بدل تجاوزها (٦ نقاط أوسع من ٥٢).
      expect(
        setup,
        contains('maxLines: 2,\n                      softWrap: true'),
      );
      expect(setup, isNot(contains('overflow: TextOverflow.ellipsis')));
      expect(
        setup,
        contains(
          'fit: BoxFit.scaleDown,\n                  child: _methodMini',
        ),
      );
      // الشاشة القصيرة تمرّر بدل ضغط البطاقات فوق بعضها.
      expect(setup, contains('SingleChildScrollView'));
      expect(setup, contains('IntrinsicHeight'));
    });
  });
}
