import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adhan_sounds_test');
    AdhanSounds.testDirOverride = tmp;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UserAdhanSounds.resetCacheForTest();
  });

  tearDown(() async {
    AdhanSounds.testDirOverride = null;
    UserAdhanSounds.resetCacheForTest();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('18 مؤذنًا مدمجًا أوفلاين + تنبيه النظام', () async {
    expect(AdhanSounds.bundledIds.length, 18);
    expect(AdhanSounds.defaultId, 'default');
    expect(await AdhanSounds.isAvailable(AdhanSounds.defaultId), isTrue);
    expect(await AdhanSounds.resolvedId(AdhanSounds.defaultId),
        AdhanSounds.defaultId);
    expect(await AdhanSounds.available(),
        {AdhanSounds.defaultId, ...AdhanSounds.bundledIds});
    for (final id in AdhanSounds.bundledIds) {
      expect(await AdhanSounds.isAvailable(id), isTrue);
      expect(await AdhanSounds.resolvedId(id), id);
    }
    // مساحة الجهاز: المستورد فقط، فبلا مستورد صفر.
    expect(await AdhanSounds.importedBytes(), 0);
    expect(AdhanSounds.nameOf(AdhanSounds.defaultId), 'تنبيه النظام الافتراضي');
    // المدمجون في res/raw فقط، ولا assets صوتية.
    expect(Directory('assets/audio').existsSync(), isFalse);
    final rawDir = Directory('android/app/src/main/res/raw');
    final mp3s = rawDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.mp3'))
        .length;
    expect(mp3s, 18);
  });

  test('معرّف قديم أو مجهول يرجع للافتراضي بدون استثناء', () async {
    // معرّفات اختيارات محفوظة من إصدارات سابقة (مدمجة وأقدم منها).
    for (final old in [
      'old_bundled_1',
      'old_bundled_2',
      'haram',
      'mishary_afasy',
      'nope',
      '',
    ]) {
      expect(await AdhanSounds.resolvedId(old), AdhanSounds.defaultId,
          reason: old);
      expect(await AdhanSounds.isAvailable(old), isFalse, reason: old);
    }
    expect(AdhanSounds.nameOf('nope'), 'nope');
  });

  test('هجرة الاختيار القديم للافتراضي مع إشعار وحذف ملفاته فقط', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_muezzin_fajr': 'old_bundled_1',
      'prayer_muezzin_dhuhr': 'mishary_afasy',
      'prayer_muezzin_asr': 'old_bundled_2',
      'prayer_muezzin_maghrib': 'default',
      'prayer_muezzin_isha': 'user_123_1',
    });
    // ملفات منزَّلة قديمة + ملف مستورد لا يُمسّ.
    File('${tmp.path}/mishary_afasy.mp3').writeAsBytesSync([1, 2, 3]);
    File('${tmp.path}/hamza_majali.part').writeAsBytesSync([1]);
    File('${tmp.path}/user_123_1.mp3').writeAsBytesSync([1, 2, 3, 4]);

    final migrated = await AdhanSounds.migrateRemovedSelections();
    await AdhanSounds.deleteLegacyFiles();
    expect(migrated, 3);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_muezzin_fajr'), AdhanSounds.defaultId);
    expect(prefs.getString('prayer_muezzin_dhuhr'), AdhanSounds.defaultId);
    expect(prefs.getString('prayer_muezzin_asr'), AdhanSounds.defaultId);
    // الافتراضي والمستورد كما هي — المستورد لا يُمسّ أبدًا.
    expect(prefs.getString('prayer_muezzin_maghrib'), 'default');
    expect(prefs.getString('prayer_muezzin_isha'), 'user_123_1');
    expect(prefs.getBool(AdhanSounds.migrationNoticeKey), isTrue);
    expect(File('${tmp.path}/mishary_afasy.mp3').existsSync(), isFalse);
    expect(File('${tmp.path}/hamza_majali.part').existsSync(), isFalse);
    expect(File('${tmp.path}/user_123_1.mp3').existsSync(), isTrue);

    // تكرار الهجرة آمن: صفر، ولا إشعار جديد بعد مسحه.
    await prefs.setBool(AdhanSounds.migrationNoticeKey, false);
    expect(await AdhanSounds.migrateRemovedSelections(), 0);
    expect(prefs.getBool(AdhanSounds.migrationNoticeKey), isFalse);
    expect(prefs.getString('prayer_muezzin_isha'), 'user_123_1');
  });

  test('بلا اختيار قديم لا هجرة ولا إشعار', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_muezzin_fajr': 'default',
      'prayer_muezzin_isha': 'user_9_1',
    });
    expect(await AdhanSounds.migrateRemovedSelections(), 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_muezzin_fajr'), 'default');
    expect(prefs.getString('prayer_muezzin_isha'), 'user_9_1');
    expect(prefs.getBool(AdhanSounds.migrationNoticeKey), isNull);
  });
}
