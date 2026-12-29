part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// أذكار اليوم، تذكير الصدقة، وإشعار هدف السبحة.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

extension RafiqNotificationsExtras on RafiqNotificationsService {
  /// جدولة أفق تذكير يومي (ADH-09): كل موعد في [occurrences]
  /// إشعار لمرة واحدة بمعرّف خانته، بلا تكرار بلا حد؛ الخطة
  /// (dailyReminderPlan) حسمت كل يوم بفجر يومه قبل الوصول هنا.
  Future<void> scheduleDailyReminder({
    required int slot,
    required String title,
    required String body,
    required List<DateTime> occurrences,
  }) async {
    if (!_initialized) return;
    for (var i = 0; i < occurrences.length; i++) {
      await _schedule(
        id: RafiqNotificationsService.dailyReminderId(slot, i),
        title: title,
        body: body,
        when: _toTz(occurrences[i]),
        channelId: 'rafiq_azkar_${RafiqNotificationsService._cv}',
        channelName: _l10n.notifChannelAzkarName,
        channelDescription: _l10n.notifChannelAzkarDesc,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // تذكير «صدقة جارية» اليومي (معرّف ثابت 508)
  // ---------------------------------------------------------------------------

  /// مزامنة فورية لتذكير الصدقة بعد تبديله أو تغيير وقته من
  /// شاشته، بلا انتظار المزامنة الكاملة. مفتاحه الفردي وحده
  /// يحكمه؛ ساعات الهدوء لا تُلغيه لأنه وقت اختاره المستخدم
  /// صراحة لهذا التذكير وحده.
  Future<void> syncSadaqahReminder() async {
    await init();
    if (!_initialized) return;
    await _configureLocalTimeZone();
    final prefs = await SharedPreferences.getInstance();
    await _plugin.cancel(RafiqNotificationsService.sadaqahReminderId);
    await _scheduleSadaqahReminder(prefs);
  }

  Future<void> _scheduleSadaqahReminder(SharedPreferences prefs) async {
    // الافتراضي مفعّل ٨ صباحًا لمن لم يغيّره: غياب المفتاح يعني
    // «لم يُلمس»، ووجوده false إطفاء صريح يُحترم ولا يُجدول.
    if (!(prefs.getBool('more_sadaqah_reminder_enabled') ?? true)) return;
    final hour = (prefs.getInt('more_sadaqah_reminder_hour') ?? 8).clamp(0, 23);
    final minute = (prefs.getInt('more_sadaqah_reminder_minute') ?? 0).clamp(
      0,
      59,
    );
    final first = nextDailyOccurrence(
      tz.local,
      tz.TZDateTime.now(tz.local),
      hour,
      minute,
    );
    await _schedule(
      id: RafiqNotificationsService.sadaqahReminderId,
      title: _l10n.moreSadaqahTitle,
      body: _l10n.moreSadaqahNotifBody,
      when: first,
      channelId: 'thalab_sadaqah_${RafiqNotificationsService._cv}',
      channelName: _l10n.moreSadaqahChannelName,
      repeat: DateTimeComponents.time,
      importance: Importance.high,
    );
  }

  // ---------------------------------------------------------------------------
  // أدوات مساعدة
  // ---------------------------------------------------------------------------

  /// إشعار بلوغ هدف السبحة اليومي (100) — حدثي لا مجدول، مرة
  /// واحدة في اليوم، ويحترم مفتاح «هدف السبحة» في الإشعارات.
  Future<void> showTasbihGoalReached(int todayCount) async {
    await init();
    if (!_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month}-${now.day}';
    if (!shouldNotifyTasbihGoal(
      enabled: prefs.getBool('notif_tasbih_goal') ?? true,
      todayCount: todayCount,
      notifiedDayKey: prefs.getString('notif_tasbih_goal_day'),
      todayKey: todayKey,
    )) {
      return;
    }
    await prefs.setString('notif_tasbih_goal_day', todayKey);
    final userName = await _getUserName();
    await _ensureChannel(
      id: 'rafiq_azkar_${RafiqNotificationsService._cv}',
      name: _l10n.notifChannelAzkarName,
      description: _l10n.notifChannelAzkarDesc,
    );
    await _plugin.show(
      507,
      _l10n.notifTasbihGoalTitle(userName),
      _l10n.notifTasbihGoalBody('100'),
      NotificationDetails(
        android: AndroidNotificationDetails(
          'rafiq_azkar_${RafiqNotificationsService._cv}',
          _l10n.notifChannelAzkarName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: 'tasbih',
    );
  }

  // ---------------------------------------------------------------------------
  // كبسولات «خزنة الثعلب السرية» (إضافة فقط — شريحة الخزنة 2026-12-17)
  // ---------------------------------------------------------------------------
}
