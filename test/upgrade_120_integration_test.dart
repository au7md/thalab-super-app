// تكامل ترقية 1.2.0 بلا فقد بيانات (وردية 2026-12-30، مهمة 7):
// بذرة تفضيلات بصيغة الإصدار المنشور 1.2.0 تُقرأ بقارئات الكود
// الحالي كما هي — مواقيت/أذان، منبّهات، نسخ احتياطي رايح جاي،
// وخزنة تُفتح وتُصدَّر وتُستورد. لا اعتماديات جديدة: اختبارات
// flutter_test العادية، لأن حزمة integration_test غير معلنة في
// dev_dependencies وإضافتها اعتماد جديد يحتاج قرار أحمد.
//
// ما لا يثبته هذا الملف (جهازي، لم يُختبر هنا): تثبيت APK فوق
// نسخة قائمة فعليًا على هاتف، إطلاق الأذان/المنبّه من
// AlarmManager بعد إعادة التشغيل وقبل فك القفل، البصمة
// الحقيقية وKeystore العتاد، ومشاركة ملف النسخة عبر تطبيقات
// أخرى. تلك تحتاج هاتف أحمد وبناءً يأمر به.
import 'dart:convert';
import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/prayer_calc.dart';
import 'package:thalab_app/core/prayer_settings.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/core/vault2_store.dart';
import 'package:thalab_app/features/more/alarm/alarm_models.dart';
import 'package:thalab_app/features/more/alarm/alarm_service.dart';

/// بذرة «جهاز عليه 1.2.0 المنشورة»: مفاتيح وقيم بصيغها القائمة.
Map<String, Object> seed120() {
  final alarm = const FoxAlarm(
    id: 'fajr-work',
    hour: 5,
    minute: 30,
    label: 'شغل',
    repeat: AlarmRepeat.custom,
    weekdays: {7, 1, 2, 3, 4},
  );
  return <String, Object>{
    'user_name': 'أحمد',
    'app_locale': 'ar',
    'app_theme_mode': 'dark',
    // مواقيت وأذان: طريقة ومذهب وإزاحات ومؤذن وتنبيهات.
    'prayer_method': 'egyptian',
    'prayer_asr_madhab': 'hanafi',
    'prayer_offset_fajr': 2,
    'prayer_offset_maghrib': -1,
    'prayer_muezzin_fajr': 'fajr_islam_sobhi',
    'prayer_muezzin_dhuhr': 'nasser_alqatami',
    'prayer_notif_dhuhr_before': 15,
    'saved_lat': 30.0444,
    'saved_lng': 31.2357,
    'saved_loc_name': 'القاهرة',
    // مصحف وختمة.
    'quran_last_page': 287,
    'quran_bookmarks': <String>['2:255'],
    // منبّه الثعلب بصيغة alarm_alarms_v1 القائمة.
    AlarmService.alarmsKey: jsonEncode([alarm.toJson()]),
    // أسرار/مفاتيح لا يجوز أن تسافر في النسخة العادية أبدًا.
    'vault2_dek_wrapped': 'SECRET-DO-NOT-EXPORT',
    'notif_master_enabled': false,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ترقية 1.2.0: قراءة بيانات قائمة بلا فقد', () {
    setUp(() => SharedPreferences.setMockInitialValues(seed120()));

    test('إعدادات المواقيت والأذان تُقرأ كما حُفظت وتغيّر الحساب', () async {
      await PrayerSettings.load();
      expect(PrayerSettings.methodOverride, 'egyptian');
      expect(PrayerSettings.asrMadhab, 'hanafi');
      expect(PrayerSettings.fajrOffset, 2);
      expect(PrayerSettings.maghribOffset, -1);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('prayer_muezzin_fajr'), 'fajr_islam_sobhi');
      expect(prefs.getInt('prayer_notif_dhuhr_before'), 15);

      // الحساب بالإعدادات المستعادة: ستة مواقيت مرتبة، والعصر
      // الحنفي بعد الشافعي في اليوم نفسه.
      final day = DateTime(2026, 12, 30);
      PrayerTimes at(String madhab) {
        PrayerSettings.asrMadhab = madhab;
        return PrayerTimes(
          Coordinates(30.0444, 31.2357),
          DateComponents.from(day),
          prayerParamsFor(30.0444, 31.2357),
        );
      }

      final hanafi = at('hanafi');
      final ordered = [
        hanafi.fajr,
        hanafi.sunrise,
        hanafi.dhuhr,
        hanafi.asr,
        hanafi.maghrib,
        hanafi.isha,
      ];
      for (var i = 1; i < ordered.length; i++) {
        expect(ordered[i].isAfter(ordered[i - 1]), isTrue);
      }
      expect(hanafi.asr.isAfter(at('shafi').asr), isTrue);
    });

    test('المنبّه المحفوظ يُقرأ بموعد قادم صحيح', () async {
      final bundle = await AlarmService.load();
      expect(bundle.alarms, hasLength(1));
      final alarm = bundle.alarms.single;
      expect(alarm.label, 'شغل');
      expect(alarm.hour, 5);
      expect(alarm.minute, 30);
      // الأربعاء 2026-12-30 قبل الموعد: الموعد اليوم نفسه.
      expect(
        nextAlarmOccurrence(alarm, now: DateTime(2026, 12, 30, 1)),
        DateTime(2026, 12, 30, 5, 30),
      );
    });

    test('النسخة الاحتياطية رايح جاي بلا فقد وبلا أسرار خزنة', () async {
      final hub = ThalabHubService.instance;
      final exported = await hub.exportBackupJson();
      expect(exported, isNot(contains('SECRET-DO-NOT-EXPORT')));
      expect(exported, isNot(contains('vault2_dek_wrapped')));
      expect(exported, isNot(contains('notif_master_enabled')));

      // جهاز جديد فارغ: الاستيراد يعيد القيم نفسها.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(await hub.importBackupJson(exported), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'أحمد');
      expect(prefs.getString('prayer_method'), 'egyptian');
      expect(prefs.getInt('prayer_offset_fajr'), 2);
      expect(prefs.getInt('quran_last_page'), 287);
      expect(prefs.getString('saved_loc_name'), 'القاهرة');
      final bundle = await AlarmService.load();
      expect(bundle.alarms.single.label, 'شغل');
      // المفاتيح المحجوبة لا تُزرع من النسخة.
      expect(prefs.getString('vault2_dek_wrapped'), isNull);
      expect(prefs.getBool('notif_master_enabled'), isNull);
    });

    test('لقطة النسخة تحترم قائمة السماح على بذرة 1.2.0', () async {
      final prefs = await SharedPreferences.getInstance();
      final snapshot = backupSnapshotPrefs(prefs);
      expect(snapshot['prayer_muezzin_fajr'], 'fajr_islam_sobhi');
      expect(snapshot.containsKey('vault2_dek_wrapped'), isFalse);
      expect(snapshot.containsKey('notif_master_enabled'), isFalse);
    });
  });

  group('تكامل الخزنة: إعداد وفتح وتصدير واستيراد', () {
    const keystoreChannel = MethodChannel(
      'com.au7md.thalab_app/vault_keystore',
    );
    const secureChannel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    final secure = <String, String>{};
    late Directory tempDir;

    Uint8List fakeWrap(Uint8List plain) {
      final blob = Uint8List(12 + plain.length + 16);
      blob.setRange(12, 12 + plain.length, plain.reversed);
      return blob;
    }

    Uint8List fakeUnwrap(Uint8List blob) => Uint8List.fromList(
      blob.sublist(12, blob.length - 16).reversed.toList(),
    );

    setUp(() async {
      secure.clear();
      tempDir = await Directory.systemTemp.createTemp('thalab_task7_vault_');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(keystoreChannel, (call) async {
        switch (call.method) {
          case 'wrapPepper':
          case 'wrapDek':
          case 'wrapDekBiometric':
            return base64Encode(
              fakeWrap(base64Decode(call.arguments['data'] as String)),
            );
          case 'unwrapPepper':
          case 'unwrapDekBiometric':
            return base64Encode(
              fakeUnwrap(base64Decode(call.arguments['data'] as String)),
            );
          case 'deleteKeys':
            return true;
          case 'biometricStatus':
            return 'success';
          case 'deviceKeySecurityLevel':
            return 'trustedEnvironment';
          default:
            return null;
        }
      });
      messenger.setMockMethodCallHandler(secureChannel, (call) async {
        final key = call.arguments?['key'] as String?;
        switch (call.method) {
          case 'read':
            return secure[key];
          case 'write':
            secure[key!] = call.arguments['value'] as String;
            return null;
          case 'delete':
            secure.remove(key);
            return null;
          case 'deleteAll':
            secure.clear();
            return null;
          case 'containsKey':
            return secure.containsKey(key);
          case 'readAll':
            return Map<String, String>.from(secure);
          default:
            return null;
        }
      });
      messenger.setMockMethodCallHandler(pathChannel, (call) async {
        switch (call.method) {
          case 'getTemporaryDirectory':
          case 'getApplicationSupportDirectory':
          case 'getApplicationDocumentsDirectory':
          case 'getApplicationCacheDirectory':
            return tempDir.path;
          default:
            return null;
        }
      });
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await Vault2Store.instance.wipe();
    });

    tearDown(() async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(keystoreChannel, null);
      messenger.setMockMethodCallHandler(secureChannel, null);
      messenger.setMockMethodCallHandler(pathChannel, null);
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('بيانات الخزنة تبقى بعد قفل وفتح وتصدير واستيراد', () async {
      final store = Vault2Store.instance;
      expect(await store.setup('123456'), isTrue);
      await store.addAccount(title: 'بنك', user: 'u1', pass: 'p1');
      await store.addNote('ملاحظة', 'نص باقٍ');
      store.lock();
      expect(store.items, isEmpty);
      expect(await store.unlock('000000'), isFalse);
      expect(await store.unlock('123456'), isTrue);
      expect(store.accountCount, 1);
      expect(store.noteCount, 1);

      final envelope = await store.exportPocketEncrypted('password-123');
      await store.wipe();
      expect(await store.setup('654321'), isTrue);
      // الاستيراد يرجع عدد العناصر المستوردة.
      expect(await store.importPocketEncrypted(envelope, 'password-123'), 2);
      expect(store.accountCount, 1);
      expect(
        store.items.firstWhere((i) => i.kind.name == 'account').secretPass,
        'p1',
      );
    });
  });
}
