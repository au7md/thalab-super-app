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

  test('الكتالوج سبعة مرخّصة مدمجة ببصمة وحجم ونسب كامل', () {
    expect(AdhanSounds.all.length, 7);
    final ids = <String>{};
    for (final s in AdhanSounds.all) {
      expect(ids.add(s.id), isTrue, reason: 'معرّف مكرر: ${s.id}');
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(s.sha256), isTrue,
          reason: s.id);
      expect(s.bytes, greaterThan(0), reason: s.id);
      expect(s.author.trim(), isNotEmpty, reason: s.id);
      expect(s.license, contains('CC'), reason: s.id);
      expect(s.licenseUrl, startsWith('https://creativecommons.org/'),
          reason: s.id);
      expect(
          s.sourceUrl.startsWith('https://commons.wikimedia.org/') ||
              s.sourceUrl.startsWith('https://freesound.org/'),
          isTrue,
          reason: s.id);
      expect(AdhanSounds.nameOf(s.id).trim(), isNotEmpty);
      // الملف المدمج على القرص بحجمه المعلن فعلًا.
      final f = File('assets/audio/adhan/${s.id}.mp3');
      expect(f.existsSync(), isTrue, reason: s.id);
      expect(f.lengthSync(), s.bytes, reason: s.id);
    }
    // لا معرّف قديم مزال في الكتالوج أبدًا.
    for (final legacy in AdhanSounds.legacyIds) {
      expect(AdhanSounds.byId(legacy), isNull, reason: legacy);
    }
  });

  test('كل المدمجة متاحة دايماً وبلا مسار محلي (res/raw)', () async {
    expect(AdhanSounds.bundledId, 'aaqib_azeez');
    for (final s in AdhanSounds.all) {
      expect(AdhanSounds.isBundled(s.id), isTrue, reason: s.id);
      expect(await AdhanSounds.isDownloaded(s.id), isTrue, reason: s.id);
      expect(await AdhanSounds.localPath(s.id), isNull, reason: s.id);
      expect(await AdhanSounds.resolvedId(s.id), s.id, reason: s.id);
    }
    expect(await AdhanSounds.downloaded(),
        containsAll(AdhanSounds.all.map((s) => s.id)));
    // مساحة الجهاز: المستورد فقط، فبلا مستورد صفر.
    expect(await AdhanSounds.downloadedBytes(), 0);
  });

  test('أذان فجر مالمو للفجر فقط ولا يُشغَّل لغيره', () async {
    final malmo = AdhanSounds.byId('malmo_fajr')!;
    expect(malmo.fajrOnly, isTrue);
    expect(await AdhanSounds.resolvedForPrayer('malmo_fajr', 'fajr'),
        'malmo_fajr');
    for (final key in ['dhuhr', 'asr', 'maghrib', 'isha']) {
      expect(await AdhanSounds.resolvedForPrayer('malmo_fajr', key),
          AdhanSounds.bundledId,
          reason: key);
    }
    // العامة تعمل لكل الصلوات.
    expect(await AdhanSounds.resolvedForPrayer('beautiful_adhan', 'isha'),
        'beautiful_adhan');
  });

  test('معرّف قديم أو مجهول يرجع للافتراضي بدون استثناء', () async {
    expect(await AdhanSounds.resolvedId('haram'), AdhanSounds.bundledId);
    expect(
        await AdhanSounds.resolvedId('mishary_afasy'), AdhanSounds.bundledId);
    expect(await AdhanSounds.resolvedId('nope'), AdhanSounds.bundledId);
    expect(await AdhanSounds.isDownloaded('haram'), isFalse);
    expect(AdhanSounds.nameOf('nope'), 'nope');
  });

  test('هجرة الاختيار القديم للافتراضي مع إشعار وحذف ملفاته فقط', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_muezzin_fajr': 'fajr_egypt',
      'prayer_muezzin_dhuhr': 'mishary_afasy',
      'prayer_muezzin_asr': 'beautiful_adhan',
      'prayer_muezzin_maghrib': 'default',
      'prayer_muezzin_isha': 'user_123_1',
    });
    // ملفات منزَّلة قديمة + ملف مستورد لا يُمسّ.
    File('${tmp.path}/mishary_afasy.mp3').writeAsBytesSync([1, 2, 3]);
    File('${tmp.path}/hamza_majali.part').writeAsBytesSync([1]);
    File('${tmp.path}/user_123_1.mp3').writeAsBytesSync([1, 2, 3, 4]);

    final migrated = await AdhanSounds.migrateLegacySelections();
    await AdhanSounds.deleteLegacyFiles();
    expect(migrated, 2);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_muezzin_fajr'), AdhanSounds.bundledId);
    expect(prefs.getString('prayer_muezzin_dhuhr'), AdhanSounds.bundledId);
    // المرخّص والافتراضي والمستورد كما هي.
    expect(prefs.getString('prayer_muezzin_asr'), 'beautiful_adhan');
    expect(prefs.getString('prayer_muezzin_maghrib'), 'default');
    expect(prefs.getString('prayer_muezzin_isha'), 'user_123_1');
    expect(prefs.getBool(AdhanSounds.migrationNoticeKey), isTrue);
    expect(File('${tmp.path}/mishary_afasy.mp3').existsSync(), isFalse);
    expect(File('${tmp.path}/hamza_majali.part').existsSync(), isFalse);
    expect(File('${tmp.path}/user_123_1.mp3').existsSync(), isTrue);

    // تكرار الهجرة آمن: صفر، ولا إشعار جديد بعد مسحه.
    await prefs.setBool(AdhanSounds.migrationNoticeKey, false);
    expect(await AdhanSounds.migrateLegacySelections(), 0);
    expect(prefs.getBool(AdhanSounds.migrationNoticeKey), isFalse);
  });

  test('بلا اختيار قديم لا هجرة ولا إشعار', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_muezzin_fajr': 'malmo_fajr',
    });
    expect(await AdhanSounds.migrateLegacySelections(), 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_muezzin_fajr'), 'malmo_fajr');
    expect(prefs.getBool(AdhanSounds.migrationNoticeKey), isNull);
  });

  test('الأسماء المعروضة عربية ومختلفة والافتراضي عاقب عزيز', () {
    final names = AdhanSounds.all.map((s) => AdhanSounds.nameOf(s.id)).toSet();
    expect(names.length, AdhanSounds.all.length);
    expect(AdhanSounds.nameOf(AdhanSounds.bundledId), contains('عاقب'));
    expect(AdhanSounds.nameOf('malmo_fajr'), contains('فجر'));
  });
}
