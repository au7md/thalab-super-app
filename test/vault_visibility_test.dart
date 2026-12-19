import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/vault_visibility.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    VaultVisibility.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  test('الخزنة ظاهرة افتراضيًا حتى يطلب المستخدم إخفاءها', () async {
    expect(await VaultVisibility.load(), isFalse);
    expect(VaultVisibility.hidden.value, isFalse);
  });

  test('اختيار الإخفاء يُحفظ ويُقرأ بعد إعادة الفتح', () async {
    await VaultVisibility.setHidden(true);
    expect(VaultVisibility.hidden.value, isTrue);

    VaultVisibility.resetForTest();
    expect(await VaultVisibility.load(), isTrue);

    await VaultVisibility.setHidden(false);
    VaultVisibility.resetForTest();
    expect(await VaultVisibility.load(), isFalse);
  });

  test('البطاقة مشروطة بالإعداد والضغط المطوّل يفتح الخزنة', () {
    final more = File(
      'lib/features/more/more_hub_screen.dart',
    ).readAsStringSync();
    expect(more, contains('VaultVisibility.hidden'));
    expect(more, contains('vaultHidden'));
    expect(more, contains('MorePocketCard'));

    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('tab == 3 && VaultVisibility.hidden.value'));
    expect(main, contains('_openScreen(const Vault2Screen())'));

    final settings = File(
      'lib/features/more/system/app_settings_screen.dart',
    ).readAsStringSync();
    expect(settings, contains('settingsVaultHidden'));
    expect(settings, contains('_setVaultHidden'));

    final backup = File('lib/core/backup_prefs.dart').readAsStringSync();
    expect(backup, contains("'vault_hidden_from_more'"));
  });

  test('الترجمة موجودة بالعربية والإنجليزية', () {
    final ar = File('lib/l10n/app_ar.arb').readAsStringSync();
    final en = File('lib/l10n/app_en.arb').readAsStringSync();
    expect(ar, contains('"settingsVaultHidden"'));
    expect(ar, contains('"settingsVaultHiddenSub"'));
    expect(en, contains('"settingsVaultHidden"'));
    expect(en, contains('"settingsVaultHiddenSub"'));
  });
}
