import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/core/user_gender.dart';

void main() {
  group('UserGender.fromStorage', () {
    test('يقرأ الرمز الثابت', () {
      expect(UserGender.fromStorage('male'), UserGender.male);
      expect(UserGender.fromStorage('female'), UserGender.female);
      // ذكر/أنثى فقط: أي قيمة ثالثة قديمة تعود للافتراضي.
      expect(UserGender.fromStorage('unspecified'), UserGender.male);
    });

    test('يقرأ القيم العربية القديمة', () {
      expect(UserGender.fromStorage('ذكر'), UserGender.male);
      expect(UserGender.fromStorage('أنثى'), UserGender.female);
    });

    test('المجهول والغياب يعودان للافتراضي التاريخي', () {
      expect(UserGender.fromStorage(null), UserGender.male);
      expect(UserGender.fromStorage(''), UserGender.male);
      expect(UserGender.fromStorage('something'), UserGender.male);
    });

    test('needsMigration للقيم العربية فقط', () {
      expect(UserGender.needsMigration('أنثى'), isTrue);
      expect(UserGender.needsMigration('ذكر'), isTrue);
      expect(UserGender.needsMigration('female'), isFalse);
      expect(UserGender.needsMigration(null), isFalse);
    });
  });

  group('ترحيل التخزين والنسخة الاحتياطية', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('قيمة عربية مخزنة تُرحَّل للرمز الثابت عند التحميل', () async {
      SharedPreferences.setMockInitialValues({'user_gender': 'أنثى'});
      final hub = ThalabHubService.instance;
      await hub.init(force: true);
      expect(hub.userGender, UserGender.female);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_gender'), 'female');
    });

    test('استيراد نسخة قديمة بقيمة عربية يُطبَّع للرمز الثابت', () async {
      SharedPreferences.setMockInitialValues({});
      final hub = ThalabHubService.instance;
      final ok = await hub.importBackupJson(
        '{"app":"Thalab Super App","profile":{"userGender":"أنثى"},'
        '"prefs":{"user_gender":"أنثى"}}',
      );
      expect(ok, isTrue);
      expect(hub.userGender, UserGender.female);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_gender'), 'female');
    });

    test('غياب القيمة يعود للافتراضي ذكر/أنثى فقط', () async {
      SharedPreferences.setMockInitialValues({});
      final hub = ThalabHubService.instance;
      await hub.init(force: true);
      expect(hub.userGender, UserGender.male);
    });

    test('تصدير النسخة يكتب الرمز الثابت لا التسمية العربية', () async {
      SharedPreferences.setMockInitialValues({'user_gender': 'female'});
      final hub = ThalabHubService.instance;
      await hub.init(force: true);
      final json = await hub.exportBackupJson();
      expect(json.contains('"userGender": "female"'), isTrue);
      expect(json.contains('"userGender": "أنثى"'), isFalse);
    });
  });
}
