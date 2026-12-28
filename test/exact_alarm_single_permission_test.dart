import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقد GEN-24 (P2 من التدقيق الليلي 2026-12-27): إذن exact واحد.
///
/// الخلل: المانيفست كان يعلن `SCHEDULE_EXACT_ALARM` و
/// `USE_EXACT_ALARM` معًا. الثاني يُمنح تلقائيًا من أندرويد 13
/// لتطبيقات المنبّه ولا يستطيع المستخدم سحبه، فالأول زائد تمامًا
/// هناك؛ وحذف الثاني بدلًا منه كان سيكسر الدقة على أندرويد 13+
/// لأن الأول مرفوض افتراضيًا للتثبيتات الجديدة حتى يمنحه
/// المستخدم يدويًا من الإعدادات. الباقي إذن `USE_EXACT_ALARM`
/// وحده، والجدولة لا تنكسر:
/// - الأذان والمنبّه الأساسيان `setAlarmClock` أصلًا، لا يحتاجان
///   إذن exact على أي إصدار.
/// - المسارات الثانوية الدقيقة (تجديد الأذان، تحديث الويدجت،
///   تنبيهات قبل/بعد والأذكار) تبقى دقيقة بـ`USE_EXACT_ALARM`
///   من أندرويد 13، وحرة قبل أندرويد 12، وعلى 12/12L وحدها
///   تسقط للبديل غير الدقيق القائم أصلًا (هامش التجديد أسبوع).
/// - لا مسار طلب ميت: زر/طلب «السماح بالمنبهات الدقيقة» كان
///   يفتح شاشة منح `SCHEDULE_EXACT_ALARM`؛ بلا إعلانه لا تستطيع
///   الشاشة منح شيء، فحُذف الطلب وبقي صف الحالة إخباريًا.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();
  final adhanKotlin = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
  ).readAsStringSync();
  final alarmKotlin = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/AlarmSystem.kt',
  ).readAsStringSync();
  final widgetKotlin = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/ThalabWidgetUpdater.kt',
  ).readAsStringSync();
  final platform = File('lib/core/rafiq_notifications_platform.dart')
      .readAsStringSync();
  final schedule = File('lib/core/rafiq_notifications_schedule.dart')
      .readAsStringSync();
  final status = File('lib/features/rafiq/notifications_hub_status.dart')
      .readAsStringSync();
  final rafiqLogic = File('lib/features/rafiq/rafiq_tab_logic.dart')
      .readAsStringSync();

  test('المانيفست يعلن إذن exact واحدًا فقط: USE_EXACT_ALARM', () {
    expect(manifest, contains('android.permission.USE_EXACT_ALARM'));
    expect(manifest, isNot(contains('SCHEDULE_EXACT_ALARM')));
    final exactDecls = RegExp(
      r'android\.permission\.(USE|SCHEDULE)_EXACT_ALARM',
    ).allMatches(manifest).length;
    expect(exactDecls, 1);
  });

  test('الأذان والمنبّه الأساسيان setAlarmClock بلا حاجة لإذن exact', () {
    expect(adhanKotlin, contains('am.setAlarmClock('));
    expect(alarmKotlin, contains('am.setAlarmClock('));
    // البديل المتدرج عند فشل setAlarmClock باقٍ كما هو.
    expect(adhanKotlin, contains('am.setExactAndAllowWhileIdle('));
    expect(alarmKotlin, contains('am.setExactAndAllowWhileIdle('));
    expect(adhanKotlin, contains('am.setAndAllowWhileIdle('));
    expect(alarmKotlin, contains('am.setAndAllowWhileIdle('));
  });

  test('المسارات الثانوية الدقيقة محروسة بفحص القدرة وبديل غير دقيق', () {
    // تجديد الأذان (ADH-01) وتحديث الويدجت: exact عند القدرة،
    // وغير دقيق عند منعها، بلا رمي يقطع السلسلة.
    expect(adhanKotlin, contains('am.canScheduleExactAlarms()'));
    expect(widgetKotlin, contains('am.canScheduleExactAlarms()'));
    expect(widgetKotlin, contains('am.setExactAndAllowWhileIdle('));
    expect(widgetKotlin, contains('am.setAndAllowWhileIdle('));
    // تنبيهات Dart: وضع دقيق أو تقريبي بحسب القدرة الفعلية.
    expect(platform, contains('canScheduleExactNotifications()'));
    expect(schedule, contains('AndroidScheduleMode.exactAllowWhileIdle'));
    expect(schedule, contains('AndroidScheduleMode.inexactAllowWhileIdle'));
  });

  test('لا مسار طلب ميت لشاشة منح إذن غير معلن', () {
    expect(adhanKotlin, isNot(contains('ACTION_REQUEST_SCHEDULE_EXACT_ALARM')));
    expect(adhanKotlin, isNot(contains('openExactAlarm')));
    expect(platform, isNot(contains('requestExactAlarmPermission')));
    expect(status, isNot(contains('openExactAlarmSettings')));
    expect(status, isNot(contains('notifExactButton')));
    expect(rafiqLogic, isNot(contains('requestExactAlarmPermission')));
    expect(rafiqLogic, isNot(contains('exact_alarm_asked_v1')));
    // صف الحالة الإخباري باقٍ: يعرض الدقة أو احتمال التأخير.
    expect(status, contains('notifExactTitle'));
    expect(status, contains('notifExactOff'));
  });
}
