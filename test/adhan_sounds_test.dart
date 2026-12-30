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
    // 14 مؤذنًا + 3 مقاطع قبل الفجر + صوت منبّه الثعلب المدمج.
    expect(mp3Names.where((n) => n.startsWith('fajr_pre_')).length, 3);
    expect(mp3Names.where((n) => n == 'alarm_marimba_morning.mp3').length, 1);
    expect(mp3Names.length, 18);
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
      // المهاجَر يروح لمؤذن فرضه الافتراضي حرفيًا لا لتنبيه النظام:
      // الفجر إسلام صبحي، والظهر والعصر ناصر القطامي.
      expect(
        prefs.getString('prayer_muezzin_fajr'),
        'catalog_fajr_islam_sobhi',
      );
      expect(prefs.getString('prayer_muezzin_dhuhr'), 'catalog_nasser_qatami');
      expect(prefs.getString('prayer_muezzin_asr'), 'catalog_nasser_qatami');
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

  test('بلا اختيار قديم أو غير جائز لا هجرة ولا إشعار', () async {
    // جائز كلٌّ لفرضه: عفاسي الفجر للفجر، ورفعت العام للعصر،
    // وتنبيه النظام صراحة للظهر، والمستورد للعشاء — لا يُمسّ أيٌّ.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_muezzin_fajr': 'catalog_fajr_afasy',
      'prayer_muezzin_dhuhr': 'default',
      'prayer_muezzin_asr': 'catalog_fajr_refaat',
      'prayer_muezzin_isha': 'user_9_1',
    });
    expect(await AdhanSounds.migrateRemovedSelections(), 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_muezzin_fajr'), 'catalog_fajr_afasy');
    expect(prefs.getString('prayer_muezzin_dhuhr'), 'default');
    expect(prefs.getString('prayer_muezzin_asr'), 'catalog_fajr_refaat');
    expect(prefs.getString('prayer_muezzin_isha'), 'user_9_1');
    expect(prefs.getBool(AdhanSounds.migrationNoticeKey), isNull);
  });

  test('افتراضيات حرفية: إسلام صبحي للفجر وقطامي للباقي، قبل 15', () {
    // القائمة الحرفية بقرار أحمد: الفجر إسلام صبحي — فجر،
    // وباقي الصلوات كلها ناصر القطامي.
    expect(AdhanSounds.defaultMuezzinByPrayer, {
      'fajr': 'catalog_fajr_islam_sobhi',
      'dhuhr': 'catalog_nasser_qatami',
      'asr': 'catalog_nasser_qatami',
      'maghrib': 'catalog_nasser_qatami',
      'isha': 'catalog_nasser_qatami',
    });
    final defaults = [
      for (final k in AdhanSounds.prayerKeys) AdhanSounds.defaultMuezzinFor(k),
    ];
    expect(defaults, [
      'catalog_fajr_islam_sobhi',
      'catalog_nasser_qatami',
      'catalog_nasser_qatami',
      'catalog_nasser_qatami',
      'catalog_nasser_qatami',
    ]);
    // مختلفان فقط، ولا واحد منهم تنبيه النظام ولا عبد الباسط.
    expect(defaults.toSet(), hasLength(2));
    expect(defaults, isNot(contains(AdhanSounds.defaultId)));
    expect(defaults, isNot(contains('catalog_abdul_basit')));
    expect(
      defaults.map(AdhanSounds.nameOf).join(' '),
      isNot(contains('عبد الباسط')),
    );
    expect(AdhanSounds.nameOf(defaults[0]), contains('إسلام صبحي'));
    expect(AdhanSounds.nameOf(defaults[1]), contains('القطامي'));
    expect(AdhanSounds.nameOf(defaults[3]), contains('القطامي'));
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
    // تنبيه قبل الأذان افتراضيًا 15 دقيقة لغير الفجر، وأذكار
    // بعد الصلاة افتراضيًا بعد 30 دقيقة لا 5.
    expect(RafiqNotificationsService.beforePrayerDefaultMins, 15);
    expect(RafiqNotificationsService.afterPrayerDefaultMins, 30);
  });
}
