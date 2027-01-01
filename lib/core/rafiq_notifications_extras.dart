part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// أذكار اليوم، تنبيه الكهف الأسبوعي، وإشعار هدف السبحة.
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
  // تنبيه سورة الكهف الأسبوعي (معرّف ثابت 512)
  // ---------------------------------------------------------------------------

  /// جدولة تنبيه الكهف كل جمعة في وقت المستخدم (الافتراضي
  /// ٨ صباحًا) بتكرار أسبوعي حقيقي dayOfWeekAndTime، فلا
  /// ينقطع إن لم يُفتح التطبيق أسابيع. يُستدعى في نهاية
  /// المزامنة الكاملة بعد cancelAll كتذكير الميلاد. وقته
  /// اختيار صريح من المركز فلا تُلغيه ساعات الهدوء،
  /// والضغط يفتح المصحف على أول الكهف (verse:18:1).
  /// الإطفاء يلغي أي جدولة سابقة صراحة.
  Future<void> _scheduleFridayKahfReminder(SharedPreferences prefs) async {
    if (!(prefs.getBool(RafiqNotificationsService.fridayKahfEnabledKey) ??
        true)) {
      await _plugin.cancel(RafiqNotificationsService.fridayKahfNotificationId);
      return;
    }
    final hour =
        (prefs.getInt(RafiqNotificationsService.fridayKahfHourKey) ??
                RafiqNotificationsService.fridayKahfDefaultHour)
            .clamp(0, 23);
    final minute =
        (prefs.getInt(RafiqNotificationsService.fridayKahfMinuteKey) ??
                RafiqNotificationsService.fridayKahfDefaultMinute)
            .clamp(0, 59);
    final first = nextFridayKahfOccurrence(DateTime.now(), hour, minute);
    final userName = await _getUserName();
    await _schedule(
      id: RafiqNotificationsService.fridayKahfNotificationId,
      title: _l10n.notifFridayKahfNotifTitle(userName),
      body: _l10n.notifFridayKahfNotifBody,
      when: _toTz(first),
      channelId: 'rafiq_events_${RafiqNotificationsService._cv}',
      channelName: _l10n.notifChannelEventsName,
      repeat: DateTimeComponents.dayOfWeekAndTime,
      importance: Importance.high,
      payloadOverride: RafiqNotificationsService.fridayKahfPayload,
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
