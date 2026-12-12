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
}
