// M-12 (P3): نسخة احتياطية من إصدار مستقبلي (version فوق 3)
// كانت تُقبل جزئيًا بصمت — الحقول المعروفة تُطبَّق والمجهولة
// تُتجاهل ويُعلن نجاح كامل. يجب رفضها كاملة قبل أي كتابة،
// عادية كانت أو مشفّرة، مع بقاء الإصدار الحالي والأقدم مقبولين.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_crypto.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';

String _payload(Object? version) => jsonEncode({
  'app': 'Thalab Super App',
  if (version != null) 'version': version,
  'profile': {'userName': 'جديد'},
  'quran': {'lastPage': 42},
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('إصدار مستقبلي 4 يُرفض كاملًا ولا يكتب شيئًا', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_name': 'قبل',
      'quran_last_page': 7,
    });
    final hub = ThalabHubService.instance;
    expect(await hub.importBackup(_payload(4)), BackupImportResult.invalidFile);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_name'), 'قبل');
    expect(prefs.getInt('quran_last_page'), 7);
  });

  test('أي إصدار فوق 3 يُرفض، ولو كسريًا', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final hub = ThalabHubService.instance;
    expect(
      await hub.importBackup(_payload(3.5)),
      BackupImportResult.invalidFile,
    );
    expect(
      await hub.importBackup(_payload(99)),
      BackupImportResult.invalidFile,
    );
  });

  test('مشفّرة بحمولة مستقبلية تُرفض بعد الفك ولا تكتب شيئًا', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_name': 'قبل',
    });
    final hub = ThalabHubService.instance;
    final envelope = BackupCrypto.encryptBackupJson(
      _payload(4),
      'كلمة-مرور-طويلة',
      iterations: 1000,
    );
    expect(
      await hub.importBackup(envelope, password: 'كلمة-مرور-طويلة'),
      BackupImportResult.invalidFile,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_name'), 'قبل');
  });

  test('الإصدار الحالي 3 والأقدم وبلا إصدار تبقى مقبولة', () async {
    final hub = ThalabHubService.instance;
    for (final version in <Object?>[3, 2, 1, null]) {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(
        await hub.importBackup(_payload(version)),
        BackupImportResult.success,
        reason: 'version=$version',
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'جديد');
      expect(prefs.getInt('quran_last_page'), 42);
    }
  });
}
