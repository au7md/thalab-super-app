import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('setVaultPin ذري', () {
    test('الحزمة تحمل بصمة الرقم والمغلّف معًا', () async {
      SharedPreferences.setMockInitialValues({});
      final hub = ThalabHubService.instance;
      hub.lockVault();
      expect(await hub.setVaultPin('4321', 'salt1', 'hash1'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(ThalabHubService.vaultPinRecord(prefs), ('salt1', 'hash1'));
      hub.lockVault();
      expect(await hub.unlockVault('4321'), isTrue);
      hub.lockVault();
      expect(await hub.unlockVault('0000'), isFalse);
    });
  });

  group('رقم الخزنة القديمة الضعيف', () {
    test('المكرّر بالكامل فقط هو الضعيف', () {
      expect(ThalabHubService.isWeakVaultPin('0000'), isTrue);
      expect(ThalabHubService.isWeakVaultPin('1111'), isTrue);
      expect(ThalabHubService.isWeakVaultPin('9999'), isTrue);
      expect(ThalabHubService.isWeakVaultPin('1234'), isFalse);
      expect(ThalabHubService.isWeakVaultPin('1122'), isFalse);
      expect(ThalabHubService.isWeakVaultPin('000'), isFalse);
      expect(ThalabHubService.isWeakVaultPin('00000'), isFalse);
    });

    test('تعيين رقم ضعيف مرفوض ولا يكتب شيئًا', () async {
      SharedPreferences.setMockInitialValues({});
      final hub = ThalabHubService.instance;
      hub.lockVault();
      expect(await hub.setVaultPin('0000', 'saltW', 'hashW'), isFalse);
      expect(await hub.setVaultPin('7777', 'saltW', 'hashW'), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(ThalabHubService.vaultPinRecord(prefs), isNull);
      expect(prefs.getKeys(), isEmpty);
      expect(hub.vaultUnlocked, isFalse);
    });

    test('تغيير لرقم ضعيف مرفوض والرقم الحالي يفضل شغال', () async {
      SharedPreferences.setMockInitialValues({});
      final hub = ThalabHubService.instance;
      hub.lockVault();
      expect(await hub.setVaultPin('4321', 'salt1', 'hash1'), isTrue);
      expect(await hub.rewrapVault('1111'), isFalse);
      expect(await hub.setVaultPin('2222', 'saltW', 'hashW'), isFalse);
      hub.lockVault();
      expect(await hub.unlockVault('4321'), isTrue);
      // تغيير لرقم غير ضعيف يفضل شغال
      expect(await hub.rewrapVault('5432'), isTrue);
      hub.lockVault();
      expect(await hub.unlockVault('5432'), isTrue);
      hub.lockVault();
    });

    test('رقم ضعيف موجود أصلًا يفضل يفتح الخزنة', () async {
      // محاكاة خزنة أُنشئت قبل الرفض: مسار أول فتح/ترحيل في
      // unlockVault لا يفحص الضعف، فينشئ الحزمة بالرقم الضعيف نفسه.
      SharedPreferences.setMockInitialValues({});
      final hub = ThalabHubService.instance;
      hub.lockVault();
      expect(await hub.unlockVault('0000'), isTrue);
      hub.lockVault();
      expect(await hub.unlockVault('0000'), isTrue);
      hub.lockVault();
      expect(await hub.unlockVault('1111'), isFalse);
    });
  });
}
