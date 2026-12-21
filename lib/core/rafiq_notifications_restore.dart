part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// استعادة إشعارات التركيز و«ذكّرني لاحقًا»، وعدّاد المعلّق.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

extension RafiqNotificationsRestore on RafiqNotificationsService {
  /// تنبيه التركيز (معرّف 3900، حمولة 'pomodoro' — نفس عقد
  /// FocusTimerController): يُعاد فقط إن كانت مرحلة تعمل فعلًا
  /// وموعدها لم يمر. لا يخضع للمفتاح الرئيسي لأن جدولته
  /// الأصلية لا تخضع له (جلسة بدأها المستخدم صراحة).
  Future<void> _restoreFocusEndNotification(SharedPreferences prefs) async {
    final raw = prefs.getString('focus_timer_state_v1');
    if (raw == null || raw.isEmpty) return;
    Map<String, dynamic> state;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      state = Map<String, dynamic>.from(decoded);
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: stored notification state unreadable',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:state-decode',
        errorType: '${e.runtimeType}',
      );
      return;
    }
    final deadlineMs = (state['deadlineMs'] as num?)?.toInt() ?? 0;
    if (state['running'] != true ||
        deadlineMs <= DateTime.now().millisecondsSinceEpoch) {
      return;
    }
    final isWork = state['isWork'] != false;
    final finishSound = state['finishSound'] != false;
    final finishVibration = state['finishVibration'] != false;
    final exact = _exactAlarmsThisSync ?? await canScheduleExactAlarms();
    try {
      await _plugin.zonedSchedule(
        3900,
        isWork ? _l10n.focusWorkDoneTitle : _l10n.focusBreakDoneTitle,
        isWork ? _l10n.focusWorkDoneBody : _l10n.focusBreakDoneBody,
        tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, deadlineMs),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'focus_timer',
            _l10n.focusNotifChannelName,
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.reminder,
            enableVibration: finishVibration,
            vibrationPattern: finishVibration
                ? Int64List.fromList([0, 400, 200, 400])
                : null,
            playSound: finishSound,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: finishSound,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'pomodoro',
      );
    } catch (e) {
      await _logError('restore focus end notification', e);
    }
  }

  /// تذكير «ذكّرني لاحقًا» (3902): يُعاد إن موعده لم يمر،
  /// ويُنظَّف مفتاحاه إن مرّ فلا يتراكما ولا يُبعث تذكير قديم.
  Future<void> _restoreAdhanLaterReminder(SharedPreferences prefs) async {
    final atMs = prefs.getInt('adhan_later_at_ms') ?? 0;
    if (atMs <= DateTime.now().millisecondsSinceEpoch) {
      if (atMs != 0) {
        await prefs.remove('adhan_later_at_ms');
        await prefs.remove('adhan_later_prayer');
      }
      return;
    }
    final key = prefs.getString('adhan_later_prayer') ?? '';
    if (!AdhanSounds.prayerKeys.contains(key)) return;
    await _schedule(
      id: 3902,
      title: _l10n.adhanLaterTitle,
      body: _l10n.adhanLaterBody(PrayerSettings.labelFor(_l10n, key)),
      when: _toTz(DateTime.fromMillisecondsSinceEpoch(atMs)),
      channelId: 'rafiq_prayers_${RafiqNotificationsService._cv}',
      channelName: _l10n.notifChannelPrayersName,
      importance: Importance.high,
      enableVibration: false,
      payloadOverride: 'prayer',
    );
  }

  Future<int> pendingCount() async {
    final list = await _plugin.pendingNotificationRequests();
    return list.length;
  }
}
