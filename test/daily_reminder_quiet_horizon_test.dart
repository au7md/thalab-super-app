import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';

/// ADH-09 (P3): التذكير اليومي الخاضع لساعات الهدوء كان يُحسم مرة
/// واحدة بفجر يوم المزامنة، ثم يتكرر بلا حد عبر
/// matchDateTimeComponents: لو تأخّر الفجر لاحقًا دخل الموعد الهدوء
/// وظل يرنّ، ولو كان فجر اليوم متأخرًا لم يُجدوَل أصلًا ولم يعد
/// حين يتقدّم الفجر. الإصلاح أفق يومي محدود (14 يومًا كباقي
/// التنبيهات غير الأذانية) يُحسم فيه كل يوم بفجر يومه نفسه.
void main() {
  List<DateTime> plan({
    required DateTime now,
    int hour = 5,
    int minute = 30,
    bool quietEnabled = true,
    required List<int> fajrMinutesByDay,
  }) => dailyReminderPlan(
    now: now,
    hour: hour,
    minute: minute,
    quietEnabled: quietEnabled,
    quietStartHour: 23,
    quietStartMin: 0,
    fajrMinutesByDay: fajrMinutesByDay,
  );

  test('فجر يتأخر عبر الأفق: الموعد يدخل الهدوء فيتوقف في يومه', () {
    // 05:30 بعد فجر 05:00 أول يومين، وداخل الهدوء حين يصير
    // الفجر 06:00؛ القرار القديم بفجر اليوم كان سيكرّره بلا حد.
    final occurrences = plan(
      now: DateTime(2026, 1, 1, 4),
      fajrMinutesByDay: const [300, 300, 360, 360],
    );
    expect(occurrences, [
      DateTime(2026, 1, 1, 5, 30),
      DateTime(2026, 1, 2, 5, 30),
    ]);
  });

  test('فجر اليوم متأخر ثم يتقدم: التذكير يعود بلا إعادة مزامنة', () {
    // القرار القديم كان يلغي الجدولة كلها لأن فجر اليوم 06:00.
    final occurrences = plan(
      now: DateTime(2026, 1, 1, 4),
      fajrMinutesByDay: const [360, 360, 300, 300],
    );
    expect(occurrences, [
      DateTime(2026, 1, 3, 5, 30),
      DateTime(2026, 1, 4, 5, 30),
    ]);
  });

  test('الأفق محدود بطول قائمة الفجر والماضي لا يُجدوَل', () {
    final occurrences = plan(
      now: DateTime(2026, 1, 1, 12),
      hour: 9,
      minute: 0,
      quietEnabled: false,
      fajrMinutesByDay: List.filled(14, 300),
    );
    expect(occurrences, hasLength(13));
    expect(occurrences.first, DateTime(2026, 1, 2, 9));
    expect(occurrences.last, DateTime(2026, 1, 14, 9));
  });

  test('موعد مسائي داخل بدء الهدوء لا يُجدوَل أي يوم', () {
    expect(
      plan(
        now: DateTime(2026, 1, 1, 12),
        hour: 23,
        minute: 30,
        fajrMinutesByDay: const [300, 360, 240],
      ),
      isEmpty,
    );
    expect(
      plan(
        now: DateTime(2026, 1, 1, 12),
        hour: 22,
        minute: 30,
        fajrMinutesByDay: const [300, 360, 240],
      ),
      hasLength(3), // قبل بدء الهدوء كل يوم من الأفق.
    );
  });

  test('معرّفات الأفق فريدة ووجهتها وجهة تذكيرها الأصلي', () {
    const payloads = [
      'adhkar:istiqaz',
      'adhkar:sabah',
      'adhkar:masaa',
      'adhkar:nawm',
      'khatma',
      'notifications',
    ];
    expect(
      payloads,
      hasLength(RafiqNotificationsService.dailyReminderSlotCount),
    );
    final ids = <int>{};
    for (var slot = 0; slot < payloads.length; slot++) {
      for (var day = 0; day < 14; day++) {
        final id = RafiqNotificationsService.dailyReminderId(slot, day);
        expect(ids.add(id), isTrue, reason: 'slot=$slot day=$day id=$id');
        expect(RafiqNotificationsService.payloadForId(id), payloads[slot]);
      }
    }
    // لا تصادم مع نطاقات قائمة: الصلوات/اليومية الثابتة/المناسبات.
    expect(ids.any((id) => id >= 100 && id < 1000), isFalse);
  });

  test('المزامنة تستعمل الخطة ولا تكرار يومي بلا حد للأذكار', () {
    final sync = File('lib/core/rafiq_notifications_sync.dart')
        .readAsStringSync();
    final extras = File('lib/core/rafiq_notifications_extras.dart')
        .readAsStringSync();
    expect(sync, contains('dailyReminderPlan('));
    expect(sync, isNot(contains('dailyQuiet')));
    expect(sync, isNot(contains('notifRafiqiTitle')));
    expect(sync, contains("prefs.remove('notif_rafiqi_daily')"));
    // التكرار الوحيد الباقي في extras هو تنبيه الكهف
    // الأسبوعي، بوقت اختاره المستخدم صراحة.
    expect(
      'DateTimeComponents.dayOfWeekAndTime'.allMatches(extras),
      hasLength(1),
    );
    expect(extras, contains('_scheduleFridayKahfReminder'));
    expect(extras, isNot(contains('syncSadaqahReminder')));
  });
}
