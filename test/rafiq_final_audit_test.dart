import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_progress.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:thalab_app/core/ui_kit.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/core/adhkar_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('وجهات حمولة الإشعارات', () {
    test('كل عائلة معرفات تصل شاشتها لا رفيقي افتراضيًا', () {
      expect(RafiqNotificationsService.payloadForId(100), 'prayer');
      expect(RafiqNotificationsService.payloadForId(499), 'prayer');
      expect(RafiqNotificationsService.payloadForId(501), 'adhkar:sabah');
      expect(RafiqNotificationsService.payloadForId(507), 'tasbih');
      // الورد اليومي يفتح الختمة لا أول المصحف.
      expect(RafiqNotificationsService.payloadForId(504), 'khatma');
      expect(RafiqNotificationsService.payloadForId(700), 'calendar');
      expect(RafiqNotificationsService.payloadForId(800), 'ramadan');
      expect(RafiqNotificationsService.payloadForId(900), 'adhkar:salah');
      // نطاقات الأدوية/المصروفات المحذوفة: إشعار قديم يقع في
      // الافتراضي الآمن ولا يفتح شاشة محذوفة.
      expect(RafiqNotificationsService.payloadForId(2000), 'notifications');
      expect(RafiqNotificationsService.payloadForId(2599), 'notifications');
      expect(RafiqNotificationsService.payloadForId(2600), 'notifications');
      expect(RafiqNotificationsService.payloadForId(2699), 'notifications');
    });
  });

  group('تقليم المفاتيح المؤرخة', () {
    test('القديم يُحذف والحديث والمستقبلي وغير المطابق يبقى', () async {
      final now = DateTime(2026, 12, 16);
      String d(DateTime x) =>
          '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
      final old = d(now.subtract(const Duration(days: 90)));
      final recent = d(now.subtract(const Duration(days: 10)));
      final future = d(now.add(const Duration(days: 30)));
      SharedPreferences.setMockInitialValues({
        'adhkar_v2_sabah_$old': 3,
        'adhkar_v2_sabah_$recent': 1,
        'adhkar_v2_sabah_$future': 1,
        // تاريخ مستحيل لا يُطبَّع لحذف عشوائي.
        'adhkar_v2_sabah_2026-13-40': 1,
        'tasbih_daily_${old.replaceAll('-', '_')}': 100,
        'rafiqi_steps_$old': '["fajr"]',
        'rafiqi_dhikr_morning_$old': 5,
        'khatma_tasks_v1': jsonEncode({
          'plan1:$old': true,
          'plan1:$recent': false,
        }),
        'tasbih_lifetime': 999,
      });
      final prefs = await SharedPreferences.getInstance();
      final removed = await DatedPrefsPrune.prune(prefs, now: now);
      expect(removed, 5);
      expect(prefs.getInt('adhkar_v2_sabah_$old'), isNull);
      expect(prefs.getInt('adhkar_v2_sabah_$recent'), 1);
      expect(prefs.getInt('adhkar_v2_sabah_$future'), 1);
      expect(prefs.getInt('adhkar_v2_sabah_2026-13-40'), 1);
      expect(prefs.getInt('tasbih_lifetime'), 999);
      final tasks = jsonDecode(prefs.getString('khatma_tasks_v1')!) as Map;
      expect(tasks.keys, ['plan1:$recent']);
    });

    test('JSON تالف لمهام الختمة لا يكسر التقليم', () async {
      SharedPreferences.setMockInitialValues({'khatma_tasks_v1': 'ليس json'});
      final prefs = await SharedPreferences.getInstance();
      expect(await DatedPrefsPrune.prune(prefs), 0);
      expect(prefs.getString('khatma_tasks_v1'), 'ليس json');
    });
  });

  group('مفضلة الأذكار', () {
    test('بلا تكرار بين الأقسام، وأسماء الله تظهر', () {
      // ذكر مشترك بين الصباح والمساء وبعد الصلاة.
      final shared = AdhkarRepository.morningAdhkar.firstWhere(
        (m) =>
            AdhkarRepository.eveningAdhkar.any((e) => e.text == m.text) &&
            AdhkarRepository.afterPrayerAdhkar.any((e) => e.text == m.text),
      );
      final name = AdhkarRepository.namesOfAllah.first;
      final items = favoriteAdhkarItems({
        shared.text.hashCode.toString(),
        '${name.name}\n${name.meaning}'.hashCode.toString(),
      });
      expect(items.where((d) => d.text == shared.text).length, 1);
      expect(
        items.any((d) => d.text == '${name.name}\n${name.meaning}'),
        isTrue,
      );
    });
  });

  group('استرجاع النسخة الاحتياطية', () {
    test('قيم خارج النطاق تُحصر، وأعلام المصحف الجهازية لا تسافر', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs({
          'adhan_volume_pct': 250,
          'hijri_day_offset': 9,
          'calendar_week_start': 3,
          'prayer_offset_fajr': -90,
          'prayer_notif_dhuhr_before': 999,
          'prayer_notif_fajr_before': 15,
          'notif_morning_hour': 25,
          'notif_morning_min': -4,
          'mushaf_offline_downloaded': true,
          'mushaf_asked_offline_download': true,
          'quran_is_khatmah_entry': true,
          'mushaf_keep_awake': true,
        }),
      );
      expect(prefs.getInt('adhan_volume_pct'), 100);
      expect(prefs.getInt('hijri_day_offset'), 2);
      expect(prefs.getInt('calendar_week_start'), DateTime.saturday);
      expect(prefs.getInt('prayer_offset_fajr'), -30);
      expect(prefs.getInt('prayer_notif_dhuhr_before'), 120);
      // قبل الفجر محجوب عن الاسترجاع أصلًا (بلا تنبيه قبل للفجر).
      expect(prefs.getInt('prayer_notif_fajr_before'), isNull);
      expect(prefs.getInt('notif_morning_hour'), 23);
      expect(prefs.getInt('notif_morning_min'), 0);
      expect(prefs.getBool('mushaf_offline_downloaded'), isNull);
      expect(prefs.getBool('mushaf_asked_offline_download'), isNull);
      expect(prefs.getBool('quran_is_khatmah_entry'), isNull);
      // تفضيلات القارئ الحقيقية تسافر كما هي.
      expect(prefs.getBool('mushaf_keep_awake'), isTrue);
    });

    test('زوج موقع ناقص أو خارج النطاق يُرفض كاملًا', () async {
      SharedPreferences.setMockInitialValues({
        'saved_lat': 30.044,
        'saved_lng': 31.236,
      });
      final prefs = await SharedPreferences.getInstance();
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs({'saved_lat': 29.0}),
      );
      expect(prefs.getDouble('saved_lat'), 30.044);
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs({'saved_lat': 999.0, 'saved_lng': 31.0}),
      );
      expect(prefs.getDouble('saved_lat'), 30.044);
      await applyPlannedPrefs(
        prefs,
        planRestoreBackupPrefs({'saved_lat': 29.979, 'saved_lng': 31.134}),
      );
      expect(prefs.getDouble('saved_lat'), 29.979);
    });

    test('إحداثيات الصلاة القديمة تُقرَّب في التصدير كالمحفوظة', () async {
      SharedPreferences.setMockInitialValues({
        'saved_lat': 30.0444196,
        'saved_lng': 31.2357,
        'prayer_lat': 30.0444196,
        'prayer_lng': 31.2357116,
        'mushaf_offline_downloaded': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      expect(snap['saved_lat'], 30.044);
      expect(snap['prayer_lat'], 30.044);
      expect(snap['prayer_lng'], 31.236);
      expect(snap.containsKey('mushaf_offline_downloaded'), isFalse);
    });
  });

  group('أسهم الاتجاه', () {
    testWidgets('تطابق التدوير التلقائي لا انعكاس مزدوج في RTL', (
      tester,
    ) async {
      // أيقونات الشيفرون matchTextDirection: في RTL يقلبها فلاتر
      // بنفسه، فالمساعد يرجع الأيقونة نفسها دائمًا.
      late BuildContext ctx;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(thalabForwardChevron(ctx), Icons.chevron_right_rounded);
      expect(thalabBackChevron(ctx), Icons.chevron_left_rounded);
    });
  });
}
