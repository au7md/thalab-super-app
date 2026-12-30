import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/muezzin_catalog.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';

void main() {
  group('كتالوج المؤذنين', () {
    test('مؤذنون لأي صلاة + فجر فقط، و14 مدمجًا، بلا بث مفعّل', () {
      // الكتالوج هو المدمج فقط؛ لا مداخل ميتة بلا تسجيل.
      expect(MuezzinCatalog.all.length, 14);
      expect(MuezzinCatalog.all.every((e) => e.isBundled), isTrue);
      expect(MuezzinCatalog.bundled.length, 14);
      expect(MuezzinCatalog.bundled.where((e) => !e.fajrOnly).length, 12);
      expect(MuezzinCatalog.bundled.where((e) => e.fajrOnly).length, 2);
      final ids = MuezzinCatalog.all.map((e) => e.id).toSet();
      expect(ids.length, MuezzinCatalog.all.length);
      for (final e in MuezzinCatalog.all) {
        expect(e.nameAr, isNotEmpty);
        expect(e.nameEn, isNotEmpty);
        expect(e.countryAr, isNotEmpty);
        // لا بث ولا تنزيل بلا إذن كتابي موثّق.
        expect(e.streamUrl, isNull);
        expect(e.sourceKind, MuezzinSourceKind.userImport);
      }
    });

    test('الفجر مؤذناه فقط حرفيًا والعامون لغيره فقط وallowedFor تام', () {
      // منتقي الفجر: مؤذنا الفجر وحدهما حرفيًا بالمعرّف والاسم،
      // ولا عام واحد معهما (محمد رفعت وحمد الدغريري ومنصور
      // الزهراني عامون لغير الفجر رغم أسماء معرّفاتهم القديمة).
      const fajrIds = ['catalog_fajr_islam_sobhi', 'catalog_fajr_afasy'];
      expect(
        MuezzinCatalog.bundledForPrayer('fajr').map((e) => e.id).toList(),
        fajrIds,
      );
      expect(
        MuezzinCatalog.forPrayer('fajr').map((e) => e.id).toList(),
        fajrIds,
      );
      expect(MuezzinCatalog.fajrOnlyEntries.map((e) => e.nameAr).toList(), [
        'إسلام صبحي — أذان الفجر',
        'مشاري راشد العفاسي — أذان الفجر',
      ]);
      for (final k in ['dhuhr', 'asr', 'maghrib', 'isha']) {
        final list = MuezzinCatalog.bundledForPrayer(k);
        expect(list.length, 12, reason: k);
        expect(list.any((e) => e.fajrOnly), isFalse, reason: k);
        expect(
          MuezzinCatalog.forPrayer(k).map((e) => e.id).toList(),
          list.map((e) => e.id).toList(),
          reason: k,
        );
        for (final id in fajrIds) {
          expect(list.map((e) => e.id), isNot(contains(id)), reason: '$k $id');
        }
        // العامون الثلاثة بأسماء معرّفات فجر قديمة في قائمة غير الفجر.
        expect(
          list.map((e) => e.id),
          containsAll([
            'catalog_fajr_refaat',
            'catalog_fajr_daghreeri',
            'catalog_fajr_mansour_zahrani',
          ]),
          reason: k,
        );
      }
      // allowedFor فصل تام في الاتجاهين لكل مدخل وكل فرض.
      for (final e in MuezzinCatalog.all) {
        expect(
          MuezzinCatalog.allowedFor(e.id, 'fajr'),
          e.fajrOnly,
          reason: '${e.id} fajr',
        );
        for (final k in ['dhuhr', 'asr', 'maghrib', 'isha']) {
          expect(
            MuezzinCatalog.allowedFor(e.id, k),
            !e.fajrOnly,
            reason: '${e.id} $k',
          );
        }
      }
      // تنبيه النظام والصوت المستورد خارج الكتالوج: لكل الصلوات.
      for (final k in AdhanSounds.prayerKeys) {
        expect(MuezzinCatalog.allowedFor('default', k), isTrue, reason: k);
        expect(MuezzinCatalog.allowedFor('user_1_1', k), isTrue, reason: k);
      }
    });
  });

  group('ربط الكتالوج باستيراد المستخدم', () {
    late Directory tmp;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('muezzin_catalog_test');
      AdhanSounds.testDirOverride = tmp;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      UserAdhanSounds.resetCacheForTest();
    });
    tearDown(() async {
      AdhanSounds.testDirOverride = null;
      UserAdhanSounds.resetCacheForTest();
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('مدمج متاح أوفلاين، وغير مدمج بلا ربط يرجع لتنبيه النظام', () async {
      const id = 'catalog_afasy';
      expect(await AdhanSounds.isAvailable(id), isTrue);
      expect(await AdhanSounds.resolvedId(id), id);
      expect(await AdhanSounds.isAvailable('catalog_husary'), isFalse);
      expect(
        await AdhanSounds.resolvedId('catalog_husary'),
        AdhanSounds.defaultId,
      );
      expect(await AdhanSounds.available(), {
        AdhanSounds.defaultId,
        ...AdhanSounds.bundledIds,
      });
      expect(AdhanSounds.nameOf(id), contains('العفاسي'));
      // رفعت صار عامًا: محفوظًا للفجر من منتقي قديم يُهاجَر
      // لافتراضي الفجر، والمزال القديم لافتراضي فرضه، والجائز
      // لفرضه (رفعت نفسه للظهر، والقطامي للمغرب) لا يُمسّ.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prayer_muezzin_fajr', 'catalog_fajr_refaat');
      await prefs.setString('prayer_muezzin_dhuhr', 'catalog_fajr_refaat');
      await prefs.setString('prayer_muezzin_maghrib', 'catalog_nasser_qatami');
      await prefs.setString('prayer_muezzin_isha', 'haram');
      expect(await AdhanSounds.migrateRemovedSelections(), 2);
      expect(
        prefs.getString('prayer_muezzin_fajr'),
        'catalog_fajr_islam_sobhi',
      );
      expect(prefs.getString('prayer_muezzin_dhuhr'), 'catalog_fajr_refaat');
      expect(
        prefs.getString('prayer_muezzin_maghrib'),
        'catalog_nasser_qatami',
      );
      expect(prefs.getString('prayer_muezzin_isha'), 'catalog_nasser_qatami');
    });

    test('استيراد مربوط يُشغَّل فعلًا ويظهر متاحًا', () async {
      final src = File('${tmp.path}/src.mp3');
      await src.writeAsBytes(List.filled(2048, 7));
      final sound = await UserAdhanSounds.importFile(
        sourcePath: src.path,
        originalName: 'afasy.mp3',
        mime: 'audio/mpeg',
        fallbackName: 'صوت',
        catalogId: 'catalog_husary',
      );
      expect(sound.catalogId, 'catalog_husary');
      expect(await AdhanSounds.isAvailable('catalog_husary'), isTrue);
      expect(await AdhanSounds.resolvedId('catalog_husary'), sound.id);
      expect(
        await AdhanSounds.available(),
        containsAll([AdhanSounds.defaultId, sound.id, 'catalog_husary']),
      );
      expect(nativeMuezzinArg('catalog_husary', sound.id), sound.id);
      // حذف الملف المربوط يعيد الكتالوج لتنبيه النظام بلا اختيار معلّق.
      await UserAdhanSounds.delete(sound.id);
      expect(
        await AdhanSounds.resolvedId('catalog_husary'),
        AdhanSounds.defaultId,
      );
    });

    test('اختيار مدخل محذوف يُهاجَر لملفه المربوط أو للافتراضي', () async {
      final src = File('${tmp.path}/husary.mp3');
      await src.writeAsBytes(List.filled(2048, 3));
      final sound = await UserAdhanSounds.importFile(
        sourcePath: src.path,
        originalName: 'husary.mp3',
        mime: 'audio/mpeg',
        fallbackName: 'صوت',
        catalogId: 'catalog_husary',
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prayer_muezzin_dhuhr', 'catalog_husary');
      await prefs.setString('prayer_muezzin_asr', 'catalog_fajr_refaat');
      await prefs.setString('prayer_muezzin_maghrib', 'catalog_nasser_qatami');
      await prefs.setString('prayer_muezzin_isha', 'catalog_tablawi');
      await prefs.setString('prayer_muezzin_fajr', 'catalog_fajr_refaat');
      expect(await AdhanSounds.migrateRemovedSelections(), 3);
      // المربوط بملف موجود ينتقل لملفه؛ غير المربوط لافتراضي
      // فرضه؛ ورفعت العام محفوظًا للفجر لافتراضي الفجر إسلام
      // صبحي، وهو نفسه جائز للعصر فلا يُمسّ هناك، والقطامي
      // جائز للمغرب فلا يُمسّ. الملف المستورد نفسه باقٍ.
      expect(prefs.getString('prayer_muezzin_dhuhr'), sound.id);
      expect(prefs.getString('prayer_muezzin_asr'), 'catalog_fajr_refaat');
      expect(
        prefs.getString('prayer_muezzin_maghrib'),
        'catalog_nasser_qatami',
      );
      expect(prefs.getString('prayer_muezzin_isha'), 'catalog_nasser_qatami');
      expect(
        prefs.getString('prayer_muezzin_fajr'),
        'catalog_fajr_islam_sobhi',
      );
      expect(await UserAdhanSounds.pathIfExists(sound.id), isNotNull);
      expect(await AdhanSounds.migrateRemovedSelections(), 0);
    });

    test('اختيارات جائزة لكل فرض لا تمسها الهجرة أصلًا', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prayer_muezzin_fajr', 'catalog_fajr_afasy');
      await prefs.setString('prayer_muezzin_dhuhr', 'catalog_fajr_refaat');
      await prefs.setString('prayer_muezzin_asr', 'default');
      await prefs.setString('prayer_muezzin_maghrib', 'catalog_nasser_qatami');
      await prefs.setString('prayer_muezzin_isha', 'user_9_1');
      expect(await AdhanSounds.migrateRemovedSelections(), 0);
      expect(prefs.getString('prayer_muezzin_fajr'), 'catalog_fajr_afasy');
      expect(prefs.getString('prayer_muezzin_dhuhr'), 'catalog_fajr_refaat');
      expect(prefs.getString('prayer_muezzin_asr'), 'default');
      expect(
        prefs.getString('prayer_muezzin_maghrib'),
        'catalog_nasser_qatami',
      );
      expect(prefs.getString('prayer_muezzin_isha'), 'user_9_1');
      expect(prefs.getBool(AdhanSounds.migrationNoticeKey), isNull);
    });
  });

  group('استهلاك إعدادات الإشعارات الجديدة', () {
    test('ساعات الهدوء: من البدء حتى الفجر، والأذان خارج الفحص', () {
      bool q(DateTime t, {bool on = true}) => isInQuietHours(
        t,
        enabled: on,
        startHour: 23,
        startMin: 0,
        fajrMinutes: 5 * 60,
      );
      expect(q(DateTime(2026, 1, 1, 23, 30)), isTrue);
      expect(q(DateTime(2026, 1, 2, 4, 0)), isTrue);
      expect(q(DateTime(2026, 1, 2, 5, 0)), isFalse); // الفجر نفسه
      expect(q(DateTime(2026, 1, 2, 12, 0)), isFalse);
      expect(q(DateTime(2026, 1, 1, 23, 30), on: false), isFalse);
    });

    test('قناة القوة/الاهتزاز وأهميتها', () {
      expect(prayerReminderChannelId('x', 0, false), 'x_s0v0');
      expect(prayerReminderChannelId('x', 2, true), 'x_s2v1');
      expect(prayerReminderChannelId('x', 9, false), 'x_s2v0');
      expect(
        importanceForStrength(0).index,
        lessThan(importanceForStrength(2).index),
      );
    });

    test('رمضان: سحور/إفطار/تراويح في رمضان فقط', () {
      final now = DateTime(2026, 2, 18, 0);
      final plan = ramadanReminderPlan(
        hijriMonth: 9,
        fajr: DateTime(2026, 2, 18, 5),
        maghrib: DateTime(2026, 2, 18, 18),
        isha: DateTime(2026, 2, 18, 19, 30),
        now: now,
      );
      expect(plan.map((e) => e.$1), ['suhoor', 'iftar', 'taraweeh']);
      expect(plan.first.$2, DateTime(2026, 2, 18, 4, 30));
      expect(
        ramadanReminderPlan(
          hijriMonth: 8,
          fajr: DateTime(2026, 2, 18, 5),
          maghrib: DateTime(2026, 2, 18, 18),
          isha: DateTime(2026, 2, 18, 19, 30),
          now: now,
        ),
        isEmpty,
      );
    });

    test('هدف السبحة: مرة واحدة يوم بلوغ 100', () {
      expect(
        shouldNotifyTasbihGoal(
          enabled: true,
          todayCount: 100,
          notifiedDayKey: null,
          todayKey: '2026-1-1',
        ),
        isTrue,
      );
      expect(
        shouldNotifyTasbihGoal(
          enabled: true,
          todayCount: 101,
          notifiedDayKey: '2026-1-1',
          todayKey: '2026-1-1',
        ),
        isFalse,
      );
      expect(
        shouldNotifyTasbihGoal(
          enabled: false,
          todayCount: 100,
          notifiedDayKey: null,
          todayKey: '2026-1-1',
        ),
        isFalse,
      );
      expect(
        shouldNotifyTasbihGoal(
          enabled: true,
          todayCount: 99,
          notifiedDayKey: null,
          todayKey: '2026-1-1',
        ),
        isFalse,
      );
    });
  });
}
