part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// إنشاء القناة وجدولة الإشعار، وتذكير الميلاد، وإرسال أذان تجريبي.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

extension RafiqNotificationsSchedule on RafiqNotificationsService {
  Future<void> _ensureChannel({
    required String id,
    required String name,
    String? description,
    String? rawSound,
    bool alarmUsage = false,
    Importance importance = Importance.max,
    bool enableVibration = true,
  }) async {
    final channel = AndroidNotificationChannel(
      id,
      name,
      description: description,
      importance: importance,
      playSound: true,
      sound: rawSound == null
          ? null
          : RawResourceAndroidNotificationSound(rawSound),
      audioAttributesUsage: alarmUsage
          ? AudioAttributesUsage.alarm
          : AudioAttributesUsage.notification,
      enableVibration: enableVibration,
    );
    await _android?.createNotificationChannel(channel);
  }

  // ---------------------------------------------------------------------------
  // الجدولة الأساسية
  // ---------------------------------------------------------------------------

  /// يجدول إشعاراً واحداً (لمرة واحدة) أو متكرراً يومياً إذا مُرِّر [repeat].
  Future<bool> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required String channelId,
    required String channelName,
    String? channelDescription,
    String? rawSound,
    bool isAdhan = false,
    DateTimeComponents? repeat,
    Importance importance = Importance.max,
    bool enableVibration = true,
    String? payloadOverride,
  }) async {
    if (!_initialized) return false;
    if (repeat == null && !when.isAfter(tz.TZDateTime.now(tz.local))) {
      return false;
    }

    try {
      await _ensureChannel(
        id: channelId,
        name: channelName,
        description: channelDescription,
        rawSound: rawSound,
        alarmUsage: isAdhan,
        importance: importance,
        enableVibration: enableVibration,
      );

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: importance,
          priority: importance == Importance.max
              ? Priority.max
              : Priority.defaultPriority,
          playSound: true,
          sound: rawSound == null
              ? null
              : RawResourceAndroidNotificationSound(rawSound),
          audioAttributesUsage: isAdhan
              ? AudioAttributesUsage.alarm
              : AudioAttributesUsage.notification,
          enableVibration: enableVibration,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      );

      // داخل مزامنة كاملة تُقرأ الصلاحية مرة واحدة في أولها
      // (_exactAlarmsThisSync) بدل رحلة قناة منصّة لكل إشعار من
      // مئات الإشعارات؛ خارجها تُقرأ مباشرة كما كانت.
      final exact = _exactAlarmsThisSync ?? await canScheduleExactAlarms();
      final mode = exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      await _plugin.zonedSchedule(
        id,
        title,
        body,
        when,
        details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: repeat,
        payload: payloadOverride ?? RafiqNotificationsService.payloadForId(id),
      );
      return true;
    } catch (e) {
      await _logError('schedule id=$id', e);
      return false;
    }
  }

  Future<bool> scheduleRadioProgramReminder({
    required int id,
    required String title,
    required String body,
    required String channelName,
    required int weekday,
    required int hour,
    required int minute,
  }) async {
    if (weekday < 1 ||
        weekday > 7 ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return false;
    }
    await init();
    if (!_initialized) return false;
    final now = DateTime.now();
    final daysAhead = (weekday - now.weekday + 7) % 7;
    var occurrence = DateTime(
      now.year,
      now.month,
      now.day + daysAhead,
      hour,
      minute,
    );
    if (!occurrence.isAfter(now)) {
      occurrence = DateTime(
        now.year,
        now.month,
        now.day + daysAhead + 7,
        hour,
        minute,
      );
    }
    return _schedule(
      id: id,
      title: title,
      body: body,
      when: _toTz(occurrence),
      channelId: 'thalab_radio_program_reminder',
      channelName: channelName,
      channelDescription: channelName,
      repeat: DateTimeComponents.dayOfWeekAndTime,
      importance: Importance.defaultImportance,
      enableVibration: false,
      payloadOverride: 'radio_program:$id',
    );
  }

  Future<void> cancelRadioProgramReminder(int id) async {
    await init();
    if (_initialized) await _plugin.cancel(id);
  }

  Future<void> syncBirthdayReminder() async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(BirthdayReminder.birthKey);
    if (!BirthdayReminder.enabled(prefs) || ms == null) {
      await _plugin.cancel(RafiqNotificationsService.birthdayNotificationId);
      return;
    }
    final birth = DateTime.fromMillisecondsSinceEpoch(ms);
    if (birth.isAfter(DateTime.now()) || birth.year < 1900) {
      await _plugin.cancel(RafiqNotificationsService.birthdayNotificationId);
      return;
    }
    final next = BirthdayReminder.nextOccurrence(
      birth: birth,
      hour: BirthdayReminder.hour(prefs),
      minute: BirthdayReminder.minute(prefs),
      now: DateTime.now(),
    );
    final name = await _getUserName();
    await _schedule(
      id: RafiqNotificationsService.birthdayNotificationId,
      title: _l10n.notifBirthdayTitle(name),
      body: _l10n.notifBirthdayBody(BirthdayReminder.turningAge(birth, next)),
      when: _toTz(next),
      channelId: 'thalab_birthday_${RafiqNotificationsService._cv}',
      channelName: _l10n.notifChannelBirthdayName,
      repeat: DateTimeComponents.dateAndTime,
      importance: Importance.high,
    );
  }

  tz.TZDateTime _toTz(DateTime d) => tz.TZDateTime.from(d, tz.local);

  // ---------------------------------------------------------------------------
  // الاختبارات
  // ---------------------------------------------------------------------------

  Future<void> sendTestScheduledAdhan({
    int delaySeconds = 5,
    String? muezzinId,
  }) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final userName = await _getUserName();
    var selected =
        muezzinId ??
        prefs.getString('prayer_muezzin_dhuhr') ??
        AdhanSounds.defaultMuezzinFor('dhuhr');
    // تجربة الظهر لا تشغّل مؤذن فجر محفوظًا من اختيار قديم.
    if (!MuezzinCatalog.allowedFor(selected, 'dhuhr')) {
      selected = AdhanSounds.defaultMuezzinFor('dhuhr');
    }
    await UserAdhanSounds.load(force: true);
    final muezzin = await AdhanSounds.resolvedId(selected);
    final follow = prefs.getBool('adhan_follow_ringer') ?? true;
    try {
      await RafiqNotificationsService._adhanChannel.invokeMethod(
        'scheduleTest',
        {
          'delaySeconds': delaySeconds,
          'title': _l10n.notifTestAdhanTitle,
          'body': _l10n.notifTestAdhanBody(userName),
          'muezzin': nativeMuezzinArg(selected, muezzin),
          'followRinger': follow,
          // التجربة تفتح شاشة الأذان نفسها (بسماء الظهر) حتى
          // تُحكم الشاشة والقفل على الهاتف قبل أي أذان حقيقي.
          'prayerKey': 'dhuhr',
          'prayerName': _l10n.prayerDhuhr,
          'muezzinName': muezzin == AdhanSounds.defaultId
              ? _l10n.notifMuezzinDefaultName
              : AdhanSounds.nameOf(selected),
        },
      );
    } catch (e) {
      await _logError('scheduleTest', e);
    }
  }

  // ---------------------------------------------------------------------------
  // نظام الأذان الأصلي + التشخيص
  // ---------------------------------------------------------------------------
}
