import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';

/// M-01 (تدقيق 2026-12-27): مفتاح الإشعارات العام القديم بلا
/// واجهة كان يبوّب جدولة الأذان والتذكيرات كلها، ويسافر في
/// النسخ الاحتياطي فيعيد تسميم جهاز سليم. المستقر أن لا مفتاح
/// عامًا في الواجهة، فالبوابة تُزال جذريًا: التفضيلات الفردية
/// وحدها تحكم، والقيمة القديمة false لا توقف شيئًا ولا تسافر.
void main() {
  test('لا بوابة مفتاح عام في أي ملف lib', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.readAsStringSync().contains('notif_master_enabled')) {
        offenders.add(entity.path);
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'مفتاح عام بلا واجهة عاد يبوّب الجدولة: $offenders',
    );
  });

  test('القيمة القديمة false لا تُصدَّر في نسخة جديدة', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'notif_master_enabled': false,
      'notif_daily_dhikr': true,
    });
    final prefs = await SharedPreferences.getInstance();
    expect(isBackupSecretKey('notif_master_enabled'), isTrue);
    final snap = backupSnapshotPrefs(prefs);
    expect(snap.containsKey('notif_master_enabled'), isFalse);
    // التفضيل الفردي يسافر كما هو.
    expect(snap['notif_daily_dhikr'], true);
  });

  test('نسخة قديمة false لا تُزرع ولا تكسر التفضيلات الفردية', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final applied = await applyPlannedPrefs(
      prefs,
      planRestoreBackupPrefs(<String, dynamic>{
        'notif_master_enabled': false,
        'notif_daily_dhikr': false,
        'prayer_notif_fajr_adhan': true,
        'more_sadaqah_reminder_enabled': true,
      }),
    );
    // الثلاثة الفردية تُستعاد، والعام القديم وحده يُسقَط.
    expect(applied, 3);
    expect(prefs.containsKey('notif_master_enabled'), isFalse);
    expect(prefs.getBool('notif_daily_dhikr'), isFalse);
    expect(prefs.getBool('prayer_notif_fajr_adhan'), isTrue);
    expect(prefs.getBool('more_sadaqah_reminder_enabled'), isTrue);
  });
}
