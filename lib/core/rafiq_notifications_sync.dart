part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// مزامنة كل الإشعارات المجدولة: الطلب، التصريف، والتنفيذ.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

extension RafiqNotificationsSync on RafiqNotificationsService {
  /// مزامنة فورية قابلة للانتظار (زر إعادة الجدولة اليدوي، منح
  /// إذن، استعادة نسخة): تلغي أي طلب خلفي مؤجل وتشغّل الآن،
  /// وإن كانت مزامنة جارية تنتظر إعادة التشغيل التي تغطي هذا
  /// الطلب. الطلبات المتكررة لا تتراكم: أحدث وسائط تفوز.
  Future<void> syncAllScheduledNotifications({
    required double lat,
    required double lng,
    required CalculationParameters params,
  }) {
    _pendingSync = (lat: lat, lng: lng, params: params);
    _syncDirty = true;
    return _startSyncDrain();
  }

  /// طلب مزامنة خلفية بعد تغيير فعلي: يرجع فورًا، ويبدأ بعد
  /// إطار الواجهة الحالي حتى يظهر الحفظ/الإغلاق/التنقل أولًا،
  /// وتندمج الطلبات المتقاربة في مزامنة واحدة (وأثناء جارية،
  /// في إعادة تشغيل واحدة بأحدث الإعدادات).
  void requestSyncInBackground({
    required double lat,
    required double lng,
    required CalculationParameters params,
  }) {
    _pendingSync = (lat: lat, lng: lng, params: params);
    _syncDirty = true;
    if (_syncRunning) return; // إعادة تشغيل واحدة بعد الجارية تكفي
    if (_backgroundSyncScheduled) return;
    _backgroundSyncScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _backgroundSyncScheduled = false;
      unawaited(_startSyncDrain());
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  Future<void> _startSyncDrain() {
    if (_syncRunning) return _syncDone!.future;
    _syncRunning = true;
    final done = Completer<void>();
    _syncDone = done;
    unawaited(_drainSync(done));
    return done.future;
  }

  Future<void> _drainSync(Completer<void> done) async {
    try {
      while (_syncDirty) {
        _syncDirty = false;
        final args = _pendingSync!;
        try {
          await _doSync(args.lat, args.lng, args.params);
        } catch (e) {
          debugPrint('Sync error: $e');
        }
      }
    } finally {
      _syncRunning = false;
      if (!done.isCompleted) done.complete();
    }
  }

  Future<void> _doSync(
    double lat,
    double lng,
    CalculationParameters params,
  ) async {
    _syncHadError = false;
    await init();
    _exactAlarmsThisSync = await canScheduleExactAlarms();
    try {
      await _doSyncBody(lat, lng, params);
    } finally {
      _exactAlarmsThisSync = null;
    }
  }

  Future<void> _doSyncBody(
    double lat,
    double lng,
    CalculationParameters params,
  ) async {
    if (!_initialized) return;
    // المنطقة الزمنية تُقرأ من جديد عند كل مزامنة: init() يضبطها مرة
    // واحدة، فالسفر أو تغيير توقيت الجهاز والتطبيق حيّ كان يترك
    // التذكيرات اليومية على منطقة قديمة حتى إعادة التشغيل.
    await _configureLocalTimeZone();

    // نلغي ما سبق ثم نُعيد الجدولة كاملة بالإعدادات الحالية.
    // الودجات تُحدَّث دائمًا، حتى لو الإشعارات مقفولة.
    await pushWidgetPrayers(lat, lng, params);

    await _plugin.cancelAll();
    await _nativeCancelAll();
    // cancelAll مسح أيضًا إشعارات ليست من هذه المزامنة: كبسولات
    // الجيب وتنبيه انتهاء التركيز. تُعاد جدولتهما فورًا من
    // حالتهما المحفوظة حتى لا يضيعا بصمت حتى فتح الجيب.
    await _restoreForeignNotificationsAfterCancelAll();

    // هجرة اختيارات التسجيلات المزالة لتنبيه النظام الافتراضي قبل
    // قراءة أي اختيار، حتى لا تُجدوَل صلاة بصوت لم يعد موجودًا.
    await AdhanSounds.migrateRemovedSelections();
    await AdhanSounds.deleteLegacyFiles();
    final prefs = await SharedPreferences.getInstance();
    // مفاتيح مؤرخة أقدم من ٦٠ يومًا لا تتراكم بلا حد.
    await DatedPrefsPrune.prune(prefs);
    // لا مفتاح إشعارات عام (M-01): قيمة قديمة عالقة مطفأة بلا
    // واجهة كانت توقف المزامنة كلها صامتًا؛ كل تفضيل فردي
    // (صلاة/ذكر/تذكير) يحكم نفسه في موضعه أدناه.

    // أصوات المستخدم المستوردة: تحميل بياناتها قبل الجدولة حتى
    // يُحسم الاختيار لملفه الحقيقي ويظهر اسمه في نص الإشعار؛
    // اختيار بلا ملف على هذا الجهاز يرجع للافتراضي (resolvedId).
    await UserAdhanSounds.load(force: true);

    final userName = await _getUserName();
    final coords = Coordinates(lat, lng);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // إعدادات رفيق الجديدة (كانت تُحفظ ولا تُستهلك):
    final fajrSpecial = prefs.getBool('notif_fajr_special') ?? false;
    // أذكار بعد الصلاة لكل فرض بمفاتيحه؛ الاختيار العام القديم
    // يُهاجَر إليها مرة واحدة قبل أي قراءة للجدولة.
    await RafiqNotificationsService.migrateAfterPrayerPrefs(prefs);
    final ramadanNotif = prefs.getBool('notif_ramadan') ?? true;
    final hijriOffsetAll = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
    final quietEnabled = prefs.getBool('notif_quiet_hours') ?? false;
    final quietH = (prefs.getInt('notif_quiet_hour') ?? 23).clamp(0, 23);
    final quietM = (prefs.getInt('notif_quiet_min') ?? 0).clamp(0, 59);
    final todayPt = PrayerTimes(coords, DateComponents.from(today), params);
    final fajrMinutes = todayPt.fajr.hour * 60 + todayPt.fajr.minute;
    bool inQuiet(DateTime t) => isInQuietHours(
      t,
      enabled: quietEnabled,
      startHour: quietH,
      startMin: quietM,
      fajrMinutes: fajrMinutes,
    );
    var ramadanId = 800;
    var afterPrayerId = 900;

    // ---- مواقيت الصلاة لعدة أيام ----
    int idCounter = 100;
    final nativeEntries = <Map<String, Object>>[];
    int nativeId = RafiqNotificationsService._nativeIdBase;
    final followRinger = prefs.getBool('adhan_follow_ringer') ?? true;
    final fajrPre = FajrPreAlarmSettings.load(prefs);
    for (
      int dayOffset = 0;
      dayOffset < RafiqNotificationsService._nativeDaysAhead;
      dayOffset++
    ) {
      final date = DateTime(today.year, today.month, today.day + dayOffset);
      final pt = PrayerTimes(coords, DateComponents.from(date), params);

      final prayers = <(String, String, DateTime)>[
        ('fajr', _l10n.prayerFajr, pt.fajr),
        ('dhuhr', _l10n.prayerDhuhr, pt.dhuhr),
        ('asr', _l10n.prayerAsr, pt.asr),
        ('maghrib', _l10n.prayerMaghrib, pt.maghrib),
        ('isha', _l10n.prayerIsha, pt.isha),
      ];

      for (final p in prayers) {
        final key = p.$1;
        final name = p.$2;
        final adhanAt = _toTz(p.$3);

        final adhanEnabled = prefs.getBool('prayer_notif_${key}_adhan') ?? true;
        // نفس القيم الافتراضية المعروضة في شاشة الإشعارات حتى لا
        // يظهر في الواجهة تنبيه لا يُجدول فعلياً: «قبل» افتراضيه
        // 15 دقيقة لمن لم يختر (RafiqNotificationsService.beforePrayerDefaultMins)،
        // والمحفوظ — ولو صفرًا — محترم. الفجر وحده بلا تنبيه
        // قبل الأذان نهائيًا (قرار سابق؛ منبّه قبل الفجر المنفصل
        // يكفيه) مهما كانت القيمة المحفوظة/المستعادة.
        // قيم مستعادة/مستوردة قد تكون خارج النطاق: تُحصر قبل الجدولة.
        final beforeMins = key == 'fajr'
            ? 0
            : (prefs.getInt('prayer_notif_${key}_before') ??
                      RafiqNotificationsService.beforePrayerDefaultMins)
                  .clamp(0, 120);
        final afterMins =
            (prefs.getInt('prayer_notif_${key}_after') ??
                    (key == 'fajr' ? 20 : 15))
                .clamp(0, 120);

        // الافتراضي مؤذن الفرض نفسه لمن لم يختر (فجر إسلام
        // صبحي، ظهر/عصر/عشاء العفاسي، مغرب القطامي)؛ اختيار
        // المستخدم المحفوظ — ولو تنبيه النظام صراحة — محترم
        // ما دام جائزًا لفرضه.
        final defaultMuezzin = AdhanSounds.defaultMuezzinFor(key);
        var muezzinId =
            prefs.getString('prayer_muezzin_$key') ?? defaultMuezzin;
        // فصل تام في الجدولة أيضًا: مؤذن عام لا يُجدوَل للفجر
        // ومؤذن فجر لا يُجدوَل لغيره مهما كان مصدر الاختيار
        // (منتقي قديم/استعادة نسخة)؛ يرجع لافتراضي فرضه.
        if (!MuezzinCatalog.allowedFor(muezzinId, key)) {
          muezzinId = defaultMuezzin;
        }
        // لو الصوت المختار مش متاح على الجهاز، الأذان بيتشغّل بتنبيه
        // النظام الافتراضي — والاسم في نص الإشعار بيتبع اللي هيتشغّل فعلاً.
        final playId = await AdhanSounds.resolvedId(muezzinId);
        // الاسم يتبع ما سيُشغَّل فعلًا: كتالوج بلا ملف مربوط يعني
        // تنبيه النظام، وكتالوج مربوط يعني اسم المؤذن لا اسم الملف.
        final muezzinName = playId == AdhanSounds.defaultId
            ? _l10n.notifMuezzinDefaultName
            : AdhanSounds.nameOf(muezzinId);
        // لا «قوة تنبيه» في التصميم المعتمد v3: أهمية ثابتة عالية
        // لتنبيهات قبل/بعد، واهتزاز فقط مع تنبيه الفجر الخاص.
        const strength = 1;
        const vibrate = false;
        final reminderChannel = prayerReminderChannelId(
          'rafiq_prayers_${RafiqNotificationsService._cv}',
          strength,
          vibrate,
        );

        final beforeAt = adhanAt.subtract(Duration(minutes: beforeMins));
        if (adhanEnabled &&
            beforeMins > 0 &&
            dayOffset < RafiqNotificationsService._daysAhead &&
            !inQuiet(beforeAt)) {
          await _schedule(
            id: idCounter++,
            title: _l10n.notifBeforePrayerTitle(name, userName),
            body: _l10n.notifBeforePrayerBody(beforeMins, name),
            when: _toTz(beforeAt),
            channelId: reminderChannel,
            channelName: _l10n.notifChannelPrayersName,
            importance: importanceForStrength(strength),
            enableVibration: vibrate || strength == 2,
          );
        }

        if (adhanEnabled) {
          final fajrNote = key == 'fajr' ? _l10n.notifFajrNote : '';
          if (adhanAt.isAfter(tz.TZDateTime.now(tz.local))) {
            const effStrength = strength;
            final effVibrate = key == 'fajr' && fajrSpecial;
            nativeEntries.add({
              'id': nativeId++,
              'prayerKey': key,
              'whenMs': adhanAt.millisecondsSinceEpoch,
              'title': _l10n.notifAdhanTitle(name, fajrNote),
              'body': _l10n.notifAdhanBody(userName, muezzinName),
              'muezzin': nativeMuezzinArg(muezzinId, playId),
              'followRinger': followRinger,
              'strength': effStrength,
              'vibrate': effVibrate,
              // شاشة الأذان تعرض ما جُدول فعلًا لا اختيارًا لاحقًا.
              'prayerName': name,
              'muezzinName': muezzinName,
            });
            // تنبيه فجر خاص: تكرار بعد ٥ دقائق مع اهتزاز.
            if (key == 'fajr' && fajrSpecial) {
              nativeEntries.add({
                'id': nativeId++,
                'prayerKey': key,
                'whenMs': adhanAt
                    .add(const Duration(minutes: 5))
                    .millisecondsSinceEpoch,
                'title': _l10n.notifFajrRepeatTitle,
                'body': _l10n.notifAdhanBody(userName, muezzinName),
                'muezzin': nativeMuezzinArg(muezzinId, playId),
                'followRinger': followRinger,
                'strength': strength,
                'vibrate': true,
                'prayerName': name,
                'muezzinName': muezzinName,
              });
            }
          }
        }

        final afterAt = adhanAt.add(Duration(minutes: afterMins));
        if (adhanEnabled &&
            afterMins > 0 &&
            dayOffset < RafiqNotificationsService._daysAhead &&
            !inQuiet(afterAt)) {
          await _schedule(
            id: idCounter++,
            title: _l10n.notifIqamaTitle(name),
            body: _l10n.notifIqamaBody(userName),
            when: _toTz(afterAt),
            channelId: reminderChannel,
            channelName: _l10n.notifChannelPrayersName,
            importance: importanceForStrength(strength),
            enableVibration: vibrate || strength == 2,
          );
        }

        // أذكار بعد الصلاة: تفعيل ودقائق هذا الفرض وحده،
        // والضغطة تفتح قسم «salah» بفرضه نفسه في الحمولة
        // (معرّفات 900–999) حتى يأخذ العدد سياقه — المعوذات
        // ثلاثًا بعد الفجر والمغرب ومرة فيما عداهما.
        final adhkarAt = adhanAt.add(
          Duration(
            minutes: RafiqNotificationsService.afterPrayerMinsFor(prefs, key),
          ),
        );
        // مستقلة عن مفتاح الأذان: لها مفتاحها الخاص في
        // تخصيص الصلاة، فإطفاء الأذان لا يلغيها بصمت.
        if (RafiqNotificationsService.afterPrayerEnabledFor(prefs, key) &&
            dayOffset < RafiqNotificationsService._daysAhead &&
            !inQuiet(adhkarAt)) {
          await _schedule(
            id: afterPrayerId++,
            title: _l10n.notifAfterPrayerTitle(name),
            body: _l10n.notifAfterPrayerBody(userName),
            when: _toTz(adhkarAt),
            channelId: 'rafiq_azkar_${RafiqNotificationsService._cv}',
            channelName: _l10n.notifChannelAzkarName,
            payloadOverride: 'adhkar:salah:$key',
          );
        }
      }

      // منبّه قبل الفجر: مستقل عن تفعيل أذان الفجر نفسه وعن
      // ساعات الهدوء (هو قبل الفجر بطبيعته كالسحور)، ولا
      // يُجدوَل إلا مفعَّلًا وبصوت مختار — قبل وصول أي ملف
      // fajr_pre_* لا صوت يُختار فلا منبّه وهمي.
      for (final at in fajrPreAlarmPlan(
        fajrTimes: [pt.fajr],
        settings: fajrPre,
        now: now,
      )) {
        nativeEntries.add({
          'id': nativeId++,
          'prayerKey': 'fajr_pre',
          'whenMs': at.millisecondsSinceEpoch,
          'title': _l10n.notifFajrPreAlarmTitle,
          'body': _l10n.notifFajrPreAlarmBody(
            userName,
            '${fajrPre.minutesBefore}',
          ),
          'muezzin': fajrPre.sound,
          'followRinger': fajrPre.respectSilent,
          'strength': 1,
          'vibrate': fajrPre.vibrate,
          'repeatCount': fajrPre.repeatCount,
          'volumePct': fajrPre.volumePct,
          'stopLabel': _l10n.notifFajrPreStop,
        });
      }

      // رمضان: سحور/إفطار/تراويح لأيام رمضان داخل نافذة الجدولة.
      if (ramadanNotif && dayOffset < RafiqNotificationsService._daysAhead) {
        final hijri = HijriCalendar.fromDate(
          DateTime(date.year, date.month, date.day + hijriOffsetAll),
        );
        for (final r in ramadanReminderPlan(
          hijriMonth: hijri.hMonth,
          fajr: pt.fajr,
          maghrib: pt.maghrib,
          isha: pt.isha,
          now: now,
          suhoor: prefs.getBool('ramadan_alert_suhoor') ?? true,
          iftar: prefs.getBool('ramadan_alert_iftar') ?? true,
          taraweeh: prefs.getBool('ramadan_alert_taraweeh') ?? true,
        )) {
          // السحور مستثنى من الهدوء كالأذان (تنبيه صيام لا يحتمل الحذف).
          if (r.$1 != 'suhoor' && inQuiet(r.$2)) continue;
          final (title, body) = switch (r.$1) {
            'suhoor' => (
              _l10n.notifRamadanSuhoorTitle(userName),
              _l10n.notifRamadanSuhoorBody,
            ),
            'iftar' => (
              _l10n.notifRamadanIftarTitle(userName),
              _l10n.notifRamadanIftarBody,
            ),
            _ => (
              _l10n.notifRamadanTaraweehTitle(userName),
              _l10n.notifRamadanTaraweehBody,
            ),
          };
          await _schedule(
            id: ramadanId++,
            title: title,
            body: body,
            when: _toTz(r.$2),
            channelId: 'rafiq_events_${RafiqNotificationsService._cv}',
            channelName: _l10n.notifChannelEventsName,
          );
        }
      }
    }

    // الأذان يُجدوَل عبر النظام الأصلي (يحترم وضع الصامت)
    await _nativeSchedule(nativeEntries);

    // ---- التذكيرات اليومية (تتكرر كل يوم عبر matchDateTimeComponents) ----
    // موعد يومي داخل ساعات الهدوء لا يُجدوَل أصلًا.
    bool dailyQuiet(int h, int m) =>
        inQuiet(DateTime(today.year, today.month, today.day, h, m));
    // أذكار الاستيقاظ: تذكير يومي بوقته الخاص (افتراضي ٥:٣٠
    // قبل الصباح)، وضغطته تفتح قسم «istiqaz» مباشرة.
    if ((prefs.getBool('notif_azkar_waking') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_waking_hour') ?? 5,
          prefs.getInt('notif_waking_min') ?? 30,
        )) {
      await scheduleDailyAzkar(
        id: RafiqNotificationsService.wakingAdhkarNotificationId,
        title: _l10n.adhkarCatIstiqazTitle,
        body: _l10n.adhkarCatIstiqazSubtitle,
        hour: prefs.getInt('notif_waking_hour') ?? 5,
        minute: prefs.getInt('notif_waking_min') ?? 30,
      );
    }
    if ((prefs.getBool('notif_azkar_morning') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_morning_hour') ?? 6,
          prefs.getInt('notif_morning_min') ?? 0,
        )) {
      await scheduleDailyAzkar(
        id: 501,
        title: _l10n.notifMorningTitle(userName),
        body: _l10n.notifMorningBody,
        hour: prefs.getInt('notif_morning_hour') ?? 6,
        minute: prefs.getInt('notif_morning_min') ?? 0,
      );
    }
    if ((prefs.getBool('notif_azkar_evening') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_evening_hour') ?? 16,
          prefs.getInt('notif_evening_min') ?? 30,
        )) {
      await scheduleDailyAzkar(
        id: 502,
        title: _l10n.notifEveningTitle(userName),
        body: _l10n.notifEveningBody,
        hour: prefs.getInt('notif_evening_hour') ?? 16,
        minute: prefs.getInt('notif_evening_min') ?? 30,
      );
    }
    if ((prefs.getBool('notif_azkar_sleep') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_sleep_hour') ?? 22,
          prefs.getInt('notif_sleep_min') ?? 30,
        )) {
      await scheduleDailyAzkar(
        id: 503,
        title: _l10n.notifSleepTitle(userName),
        body: _l10n.notifSleepBody,
        hour: prefs.getInt('notif_sleep_hour') ?? 22,
        minute: prefs.getInt('notif_sleep_min') ?? 30,
      );
    }
    if ((prefs.getBool('notif_quran_wird') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_wird_hour') ?? 20,
          prefs.getInt('notif_wird_min') ?? 0,
        )) {
      await scheduleDailyAzkar(
        id: 504,
        title: _l10n.notifWirdTitle(userName),
        body: _l10n.notifWirdBody,
        hour: prefs.getInt('notif_wird_hour') ?? 20,
        minute: prefs.getInt('notif_wird_min') ?? 0,
      );
    }

    if ((prefs.getBool('notif_daily_dhikr') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_daily_dhikr_hour') ?? 9,
          prefs.getInt('notif_daily_dhikr_min') ?? 0,
        )) {
      await scheduleDailyAzkar(
        id: 505,
        title: _l10n.notifDailyDhikrTitle(userName),
        body: _l10n.notifDailyDhikrBody,
        hour: prefs.getInt('notif_daily_dhikr_hour') ?? 9,
        minute: prefs.getInt('notif_daily_dhikr_min') ?? 0,
      );
    }
    if ((prefs.getBool('notif_rafiqi_daily') ?? true) &&
        !dailyQuiet(
          prefs.getInt('notif_rafiqi_hour') ?? 7,
          prefs.getInt('notif_rafiqi_min') ?? 30,
        )) {
      await scheduleDailyAzkar(
        id: 506,
        title: _l10n.notifRafiqiTitle(userName),
        body: _l10n.notifRafiqiBody,
        hour: prefs.getInt('notif_rafiqi_hour') ?? 7,
        minute: prefs.getInt('notif_rafiqi_min') ?? 30,
      );
    }

    // ---- المناسبات الهجرية (تشمل الأيام البيض شهريًا) ----
    if (prefs.getBool('notif_hijri_events') ?? true) {
      final hijriOffset = prefs.getInt('hijri_day_offset') ?? 0;
      var eventId = 700;
      for (final reminder in hijriReminderPlan(now, hijriOffset)) {
        if (inQuiet(reminder.notifyAt)) continue;
        final timing = reminder.startsTomorrow
            ? _l10n.notifHijriTimingTomorrow
            : _l10n.notifHijriTimingToday;
        await _schedule(
          id: eventId++,
          title: _l10n.notifHijriOccasionTitle(reminder.label),
          body: _l10n.notifHijriBody(userName, timing),
          when: _toTz(reminder.notifyAt),
          channelId: 'rafiq_events_${RafiqNotificationsService._cv}',
          channelName: _l10n.notifChannelEventsName,
        );
      }
    }

    // بوابة رمضان: تنبيه قبلها بأسبوع وليلة الرؤية (مفاتيح شاشة
    // الانتظار نفسها)، وصدقة العشر الأواخر ٩ مساءً.
    if (ramadanNotif) {
      var gateId = 850;
      for (final r in ramadanGateReminderPlan(
        now: now,
        hijriOffset: hijriOffsetAll,
        weekBefore: prefs.getBool('ramadan_alert_week') ?? true,
        sightingNight: prefs.getBool('ramadan_alert_sighting') ?? true,
      )) {
        if (inQuiet(r.$2)) continue;
        await _schedule(
          id: gateId++,
          title: r.$1 == 'week'
              ? _l10n.notifRamadanWeekTitle
              : _l10n.notifRamadanSightingTitle,
          body: r.$1 == 'week'
              ? _l10n.notifRamadanWeekBody
              : _l10n.notifRamadanSightingBody,
          when: _toTz(r.$2),
          channelId: 'rafiq_events_${RafiqNotificationsService._cv}',
          channelName: _l10n.notifChannelEventsName,
        );
      }
      var sadaqaId = 860;
      for (final at in ramadanSadaqaReminderPlan(
        now: now,
        hijriOffset: hijriOffsetAll,
        enabled: prefs.getBool('ramadan_sadaqa_reminder') ?? true,
        daysAhead: RafiqNotificationsService._daysAhead,
      )) {
        if (inQuiet(at)) continue;
        await _schedule(
          id: sadaqaId++,
          title: _l10n.notifRamadanSadaqaTitle,
          body: _l10n.notifRamadanSadaqaBody,
          when: _toTz(at),
          channelId: 'rafiq_events_${RafiqNotificationsService._cv}',
          channelName: _l10n.notifChannelEventsName,
        );
      }
    }

    // تذكير «صدقة جارية» اليومي (افتراضي ٨ صباحًا، بوقت المستخدم) في نهاية
    // المزامنة الكاملة: بدأت بـ cancelAll فلا يمسحه مسح الكل،
    // وهو التذكير الوحيد للركن (معرّف 508، مفاتيح more_sadaqah_*).
    await _scheduleSadaqahReminder(prefs);
    // تذكير الميلاد بعد cancelAll كذلك حتى لا يمسحه مسح الكل.
    await syncBirthdayReminder();

    await _clearStaleError(prefs);
  }

  // ---------------------------------------------------------------------------
  // تذكير يومي متكرر — الإصلاح الأهم: matchDateTimeComponents يجعله يتكرر
  // ---------------------------------------------------------------------------
}
