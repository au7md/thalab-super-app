import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/muezzin_catalog.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';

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

  test('14 مؤذنًا مدمجًا أوفلاين + تنبيه النظام', () async {
    expect(AdhanSounds.bundledIds.length, 14);
    expect(AdhanSounds.defaultId, 'default');
    expect(await AdhanSounds.isAvailable(AdhanSounds.defaultId), isTrue);
    expect(
      await AdhanSounds.resolvedId(AdhanSounds.defaultId),
      AdhanSounds.defaultId,
    );
    expect(await AdhanSounds.available(), {
      AdhanSounds.defaultId,
      ...AdhanSounds.bundledIds,
    });
    for (final id in AdhanSounds.bundledIds) {
      expect(await AdhanSounds.isAvailable(id), isTrue);
      expect(await AdhanSounds.resolvedId(id), id);
    }
    // مساحة الجهاز: المستورد فقط، فبلا مستورد صفر.
    expect(await AdhanSounds.importedBytes(), 0);
    expect(AdhanSounds.nameOf(AdhanSounds.defaultId), 'تنبيه النظام الافتراضي');
    // المؤذنون المدمجون في res/raw فقط؛ أصل الصوت الوحيد في
    // assets هو نقرة السبحة المولّدة داخل المشروع.
    expect(File('assets/audio/tasbih_click.wav').existsSync(), isTrue);
    expect(Directory('assets/audio/adhan').existsSync(), isFalse);
    final rawDir = Directory('android/app/src/main/res/raw');
    final mp3Names = rawDir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n.endsWith('.mp3'))
        .toList();
    // 14 مؤذنًا + 3 مقاطع قبل الفجر (fajr_pre_*) رفعها أحمد.
    expect(mp3Names.where((n) => n.startsWith('fajr_pre_')).length, 3);
    expect(mp3Names.length, 17);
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
      expect(
        await AdhanSounds.resolvedId(old),
        AdhanSounds.defaultId,
        reason: old,
      );
      expect(await AdhanSounds.isAvailable(old), isFalse, reason: old);
    }
    expect(AdhanSounds.nameOf('nope'), 'nope');
  });

  test(
    'هجرة الاختيار القديم لمؤذن الفرض الافتراضي مع إشعار وحذف ملفاته فقط',
    () async {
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
      // المهاجَر يروح لمؤذن فرضه الافتراضي لا لتنبيه النظام.
      expect(
        prefs.getString('prayer_muezzin_fajr'),
        AdhanSounds.defaultMuezzinFor('fajr'),
      );
      expect(
        prefs.getString('prayer_muezzin_dhuhr'),
        AdhanSounds.defaultMuezzinFor('dhuhr'),
      );
      expect(
        prefs.getString('prayer_muezzin_asr'),
        AdhanSounds.defaultMuezzinFor('asr'),
      );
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
    },
  );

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

  test('افتراضي كل فرض مؤذن: الفجر إسلام صبحي والباقي مختلفون عامون', () {
    expect(AdhanSounds.defaultMuezzinFor('fajr'), 'catalog_fajr_islam_sobhi');
    expect(
      AdhanSounds.nameOf(AdhanSounds.defaultMuezzinFor('fajr')),
      contains('إسلام صبحي'),
    );
    final defaults = [
      for (final k in AdhanSounds.prayerKeys) AdhanSounds.defaultMuezzinFor(k),
    ];
    // خمسة مختلفون، ولا واحد منهم تنبيه النظام.
    expect(defaults.toSet(), hasLength(5));
    expect(defaults, isNot(contains(AdhanSounds.defaultId)));
    // كلهم مدمجون أوفلاين ومسموحون لفرضهم؛ غير الفجر من العامين.
    for (final k in AdhanSounds.prayerKeys) {
      final id = AdhanSounds.defaultMuezzinFor(k);
      expect(AdhanSounds.isBundledId(id), isTrue, reason: '$k $id');
      expect(MuezzinCatalog.allowedFor(id, k), isTrue, reason: '$k $id');
      if (k != 'fajr') {
        expect(MuezzinCatalog.byId(id)!.fajrOnly, isFalse, reason: '$k $id');
      }
    }
    expect(AdhanSounds.defaultMuezzinFor('unknown'), AdhanSounds.defaultId);
    // أذكار بعد الصلاة افتراضيًا بعد 30 دقيقة لا 5.
    expect(RafiqNotificationsService.afterPrayerDefaultMins, 30);
  });
}
