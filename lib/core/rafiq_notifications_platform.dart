part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// أذونات الإشعارات والمنبّه الدقيق وحالة النظام.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

extension RafiqNotificationsPlatform on RafiqNotificationsService {
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// هل يسمح النظام بالتنبيهات الدقيقة؟ إذا لا، ستُجدوَل الأذانات بتوقيت تقريبي
  /// وقد تتأخر دقائق — يجب إبلاغ المستخدم بذلك.
  Future<bool> canScheduleExactAlarms() async {
    try {
      return (await _android?.canScheduleExactNotifications()) ?? false;
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: exact alarm check failed',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:exact-alarms-check',
        errorType: '${e.runtimeType}',
      );
      return false;
    }
  }

  /// يفتح شاشة إعداد "المنبهات والتذكيرات" في النظام.
  Future<void> requestExactAlarmPermission() async {
    await _android?.requestExactAlarmsPermission();
  }

  /// يُستدعى من الواجهة بعد أول إطار (وليس من main) لأن طلب الإذن يحتاج Activity.
  /// يعيد true إذا كان الإشعار مسموحاً، ويعيد جدولة كل شيء عند المنح.
  Future<bool> requestPermissionsFromUi() async {
    await init();
    final granted = (await _android?.requestNotificationsPermission()) ?? false;
    if (granted) requestResyncFromSavedLocation();
    return granted;
  }

  /// هل الإشعارات مسموحة فعلاً على مستوى النظام؟
  Future<bool> notificationsEnabled() async {
    try {
      return (await _android?.areNotificationsEnabled()) ?? false;
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: notifications-enabled check failed',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:enabled-check',
        errorType: '${e.runtimeType}',
      );
      return false;
    }
  }
}
