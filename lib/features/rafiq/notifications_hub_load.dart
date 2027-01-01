part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تحميل وحفظ إعدادات مركز الإشعارات وحساب المواقيت والخيارات.
/// اتقصّ من notifications_hub_screen.dart زي ما هو، بلا أي تغيير.

extension _NotificationsHubLoad on _NotificationsHubScreenState {
  Future<void> _load() async {
    // هجرة اختيار قديم من التسجيلات المزالة قبل قراءته، وإشعار مرة
    // واحدة يشرح السبب إن حصلت هجرة فعلًا.
    await AdhanSounds.migrateRemovedSelections();
    // حذف ملفات القديم المنزَّلة بلا انتظار: IO قرص لا يعلّق الشاشة.
    unawaited(AdhanSounds.deleteLegacyFiles());
    final prefs = await SharedPreferences.getInstance();
    // اختيار أذكار بعد الصلاة العام القديم يُهاجَر لمفاتيح كل
    // صلاة قبل القراءة، فتعرض البطاقات ما ستجدوله المزامنة.
    await RafiqNotificationsService.migrateAfterPrayerPrefs(prefs);
    if (!_migrationNoticeShown &&
        (prefs.getBool(AdhanSounds.migrationNoticeKey) ?? false)) {
      _migrationNoticeShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.adhanMigrationNoticeTitle),
            content: Text(l10n.adhanMigrationNoticeBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(l10n.adhanMigrationNoticeOk),
              ),
            ],
          ),
        );
        await prefs.setBool(AdhanSounds.migrationNoticeKey, false);
      });
    }
    if (!mounted) return;
    setState(() {
      // لا مفتاح يفعّل الكل في هذه الشاشة (التصميم المعتمد)؛
      // مفتاح الإعدادات العام إن أُوقف يبقى موقوفًا ولا يُفتح هنا.
      _followRinger = prefs.getBool('adhan_follow_ringer') ?? true;
      _mediaChannel = prefs.getBool('adhan_media_channel') ?? false;
      _volumeKeyStop = prefs.getBool('adhan_volume_key_stop') ?? false;
      for (final p in _prayers) {
        final k = p.key;
        _adhan[k] = prefs.getBool('prayer_notif_${k}_adhan') ?? true;
        // الافتراضي مؤذن الفرض لمن لم يختر أبدًا (فجر إسلام
        // صبحي، باقي الصلوات ناصر القطامي)؛ اختيار
        // المستخدم المحفوظ محترم ولو كان تنبيه النظام صراحة،
        // ما دام جائزًا لفرضه. الهجرة في أول _load حوّلت أي
        // اختيار من مجموعة الفرض الآخر لافتراضيه أصلًا، وهذا
        // الحارس يغطي أي قيمة وصلت بعدها (استعادة مثلًا).
        final savedMuezzin =
            prefs.getString('prayer_muezzin_$k') ??
            AdhanSounds.defaultMuezzinFor(k);
        _muezzin[k] = MuezzinCatalog.allowedFor(savedMuezzin, k)
            ? savedMuezzin
            : AdhanSounds.defaultMuezzinFor(k);
        // «قبل» افتراضيه 15 دقيقة لمن لم يختر، والمحفوظ محترم.
        // الفجر وحده بلا تنبيه قبل الأذان (قرار سابق)؛ المحفوظ
        // القديم يُتجاهل، ومنبّه قبل الفجر المنفصل يكفيه.
        _before[k] = k == 'fajr'
            ? 0
            : (prefs.getInt('prayer_notif_${k}_before') ??
                      RafiqNotificationsService.beforePrayerDefaultMins)
                  .clamp(0, 120);
        _after[k] =
            (prefs.getInt('prayer_notif_${k}_after') ?? (k == 'fajr' ? 15 : 0))
                .clamp(0, 120);
        _prayerAdhkar[k] = RafiqNotificationsService.afterPrayerEnabledFor(
          prefs,
          k,
        );
        // الافتراضي 30 دقيقة بعد الأذان لمن لم يغيّرها.
        _prayerAdhkarMins[k] = RafiqNotificationsService.afterPrayerMinsFor(
          prefs,
          k,
        );
      }
      _azkarMorning = prefs.getBool('notif_azkar_morning') ?? true;
      _azkarEvening = prefs.getBool('notif_azkar_evening') ?? true;
      _azkarSleep = prefs.getBool('notif_azkar_sleep') ?? true;
      _azkarWaking = prefs.getBool('notif_azkar_waking') ?? true;
      _wird = prefs.getBool('notif_quran_wird') ?? true;
      _hijriEvents = prefs.getBool('notif_hijri_events') ?? true;
      _fridayKahf =
          prefs.getBool(RafiqNotificationsService.fridayKahfEnabledKey) ?? true;
      _kahfH =
          (prefs.getInt(RafiqNotificationsService.fridayKahfHourKey) ??
                  RafiqNotificationsService.fridayKahfDefaultHour)
              .clamp(0, 23);
      _kahfM =
          (prefs.getInt(RafiqNotificationsService.fridayKahfMinuteKey) ??
                  RafiqNotificationsService.fridayKahfDefaultMinute)
              .clamp(0, 59);
      _wkH = (prefs.getInt('notif_waking_hour') ?? 5).clamp(0, 23);
      _wkM = (prefs.getInt('notif_waking_min') ?? 30).clamp(0, 59);
      _mH = (prefs.getInt('notif_morning_hour') ?? 6).clamp(0, 23);
      _mM = (prefs.getInt('notif_morning_min') ?? 0).clamp(0, 59);
      _eH = (prefs.getInt('notif_evening_hour') ?? 16).clamp(0, 23);
      _eM = (prefs.getInt('notif_evening_min') ?? 30).clamp(0, 59);
      _sH = (prefs.getInt('notif_sleep_hour') ?? 22).clamp(0, 23);
      _sM = (prefs.getInt('notif_sleep_min') ?? 30).clamp(0, 59);
      _wH = (prefs.getInt('notif_wird_hour') ?? 20).clamp(0, 23);
      _wM = (prefs.getInt('notif_wird_min') ?? 0).clamp(0, 59);
      _fajrSpecial = prefs.getBool('notif_fajr_special') ?? false;
      _fajrPre = FajrPreAlarmSettings.load(prefs);
      _dailyDhikr = prefs.getBool('notif_daily_dhikr') ?? false;
      _dhikrH = (prefs.getInt('notif_daily_dhikr_hour') ?? 9).clamp(0, 23);
      _dhikrM = (prefs.getInt('notif_daily_dhikr_min') ?? 0).clamp(0, 59);
      _ramadanNotif = prefs.getBool('notif_ramadan') ?? true;
      _tasbihGoalNotif = prefs.getBool('notif_tasbih_goal') ?? true;
      _quietHours = prefs.getBool('notif_quiet_hours') ?? false;
      _quietH = (prefs.getInt('notif_quiet_hour') ?? 23).clamp(0, 23);
      _quietM = (prefs.getInt('notif_quiet_min') ?? 0).clamp(0, 59);
      // منزلق الصوت ٠..١٠٠: قيمة مستعادة خارجه كانت تكسره.
      _volumePct = (prefs.getInt('adhan_volume_pct') ?? 100).clamp(0, 100);
      _locName = prefs.getString('saved_loc_name');
      _locIsDefault =
          prefs.getDouble('saved_lat') == null &&
          prefs.getDouble('prayer_lat') == null;
    });
    _recalcTimes(prefs);
    // التحقق من قرص الأصوات المستوردة في الخلفية: المعروف من
    // الذاكرة معروض أصلًا، فلا يعلّق فتح الشاشة على IO.
    unawaited(_refreshAvailable());
  }

  void _recalcTimes(SharedPreferences prefs) {
    // نفس سلسلة البدائل في خدمة الجدولة، حتى لا تعرض الشاشة مواقيت
    // موقع بينما الأذان مجدول على موقع آخر.
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final params = prayerParamsFor(lat, lng);
    final now = DateTime.now();
    final pt = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(now),
      params,
    );
    final tomorrow = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(DateTime(now.year, now.month, now.day + 1)),
      params,
    );
    if (mounted) {
      setState(() {
        _pt = pt;
        _ptTomorrow = tomorrow;
      });
    }
  }

  Map<String, DateTime>? _timesMap([PrayerTimes? source]) {
    final pt = source ?? _pt;
    if (pt == null) return null;
    return {
      'fajr': pt.fajr,
      'dhuhr': pt.dhuhr,
      'asr': pt.asr,
      'maghrib': pt.maghrib,
      'isha': pt.isha,
    };
  }

  /// مفتاح الصلاة الجاية (حتى لو أذانها متوقف)، أو null لو مفيش مواقيت.
  String? _nextPrayerKey() {
    final times = _timesMap();
    if (times == null) return null;
    final now = DateTime.now();
    for (final p in _prayers) {
      if (times[p.key]!.isAfter(now)) return p.key;
    }
    return 'fajr';
  }

  String _prayerName(AppLocalizations l10n, String key) => switch (key) {
    'fajr' => l10n.prayerFajr,
    'dhuhr' => l10n.prayerDhuhr,
    'asr' => l10n.prayerAsr,
    'maghrib' => l10n.prayerMaghrib,
    'isha' => l10n.prayerIsha,
    _ => key,
  };

  String _nextAdhanLine(AppLocalizations l10n) {
    final times = _timesMap();
    if (times == null) return l10n.notifActiveCount('$_activePrayers');
    final now = DateTime.now();
    for (final p in _prayers) {
      if (_adhan[p.key] != true) continue;
      final t = times[p.key]!;
      if (t.isAfter(now)) {
        final diff = t.difference(now);
        final h = diff.inHours;
        final m = diff.inMinutes % 60;
        final rel = h > 0
            ? l10n.notifInHoursMinutes('$h', '$m')
            : l10n.notifInMinutes('$m');
        return l10n.notifNextAdhan(
          _prayerName(l10n, p.key),
          _timeLabel(l10n, t.hour, t.minute),
          rel,
        );
      }
    }
    if (_activePrayers == 0) return l10n.notifAllAdhanOff;
    final first = _prayers.firstWhere((p) => _adhan[p.key] == true);
    final tomorrowTimes = _timesMap(_ptTomorrow);
    final t = tomorrowTimes?[first.key];
    if (t == null) return l10n.notifActiveCount('$_activePrayers');
    return l10n.notifNextAdhanTomorrow(
      _prayerName(l10n, first.key),
      _timeLabel(l10n, t.hour, t.minute),
    );
  }

  /// العدّ التنازلي وحده لهيرو المركز (الاسم والوقت في
  /// سطر الهيرو الكبير، فلا تكرار): «بعد س د»، أو غدًا،
  /// أو حالة الإيقاف/العدد عند غياب أذان قادم اليوم.
  String _nextAdhanRelative(AppLocalizations l10n) {
    final times = _timesMap();
    if (times == null) return l10n.notifActiveCount('$_activePrayers');
    final now = DateTime.now();
    for (final p in _prayers) {
      if (_adhan[p.key] != true) continue;
      final t = times[p.key]!;
      if (t.isAfter(now)) {
        final diff = t.difference(now);
        final h = diff.inHours;
        final m = diff.inMinutes % 60;
        return h > 0
            ? l10n.notifInHoursMinutes('$h', '$m')
            : l10n.notifInMinutes('$m');
      }
    }
    if (_activePrayers == 0) return l10n.notifAllAdhanOff;
    final first = _prayers.firstWhere((p) => _adhan[p.key] == true);
    final t = _timesMap(_ptTomorrow)?[first.key];
    if (t == null) return l10n.notifActiveCount('$_activePrayers');
    return l10n.notifNextAdhanTomorrow(
      _prayerName(l10n, first.key),
      _timeLabel(l10n, t.hour, t.minute),
    );
  }

  /// يحفظ قيمة ثم يطلب إعادة جدولة كل التنبيهات في الخلفية
  /// مجمّعة (الحفظ يرجع فورًا)، إلا لو [resync] مقفولة
  /// (مستوى الصوت يقرأه النظام الأصلي لحظة التشغيل، فإعادة جدولة
  /// 30 يومًا عند كل تحريك للمنزلق هدر بلا أثر).
  Future<void> _save(String key, Object value, {bool resync = true}) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is String) {
      await prefs.setString(key, value);
    }
    if (resync) {
      // الحفظ يرجع فورًا: إعادة الجدولة الكاملة في الخلفية
      // مجمّعة، والتشخيص يُعلَّم قديمًا ليُقرأ عند فتح المزيد.
      RafiqNotificationsService.instance.requestResyncFromSavedLocation();
      _diagStale = true;
    }
  }

  int get _activePrayers => _prayers.where((p) => _adhan[p.key] == true).length;

  String _nameOf(String muezzinId) {
    for (final m in RafiqNotificationsService.muezzinOptions) {
      if (m.id == muezzinId) return m.nameFor(AppLocalizations.of(context));
    }
    return AdhanSounds.nameOf(muezzinId);
  }

  String _timeLabel(AppLocalizations l10n, int h, int m) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? l10n.notifAm : l10n.notifPm}';
  }

  Future<void> _refreshAvailable() async {
    final user = await UserAdhanSounds.load(force: true);
    final set = await AdhanSounds.available();
    final storage = await AdhanSounds.importedBytes();
    if (mounted) {
      setState(() {
        _userSounds = user;
        _available = set;
        _soundsStorageBytes = storage;
      });
    }
  }

  /// خيارات المؤذن لصلاة بفصل تام: الفجر مؤذناه فقط (إسلام
  /// صبحي ومشاري العفاسي — فجر) بلا أي عام، وباقي الصلوات
  /// العامون فقط بلا مؤذنَي الفجر، ثم تنبيه النظام وصوت
  /// المستخدم الخاص في كل منتقي كما كانا.
  List<MuezzinOption> _muezzinOptions(AppLocalizations l10n, String prayerKey) {
    final arabic = l10n.localeName.startsWith('ar');
    return [
      for (final e in MuezzinCatalog.bundledForPrayer(prayerKey))
        MuezzinOption(
          e.id,
          nameOverride: e.nameFor(arabic),
          noteOverride: e.countryFor(arabic),
        ),
      ...RafiqNotificationsService.muezzinOptions,
      for (final u in _userSounds)
        MuezzinOption(
          u.id,
          nameOverride: u.name,
          noteOverride: l10n.notifUserSoundOptionNote(
            _formatSize(l10n, u.bytes),
          ),
        ),
    ];
  }

  String _formatSize(AppLocalizations l10n, int bytes) {
    if (bytes >= 1024 * 1024) {
      return l10n.notifSizeMb((bytes / (1024 * 1024)).toStringAsFixed(1));
    }
    if (bytes >= 1024) {
      return l10n.notifSizeKb((bytes / 1024).toStringAsFixed(0));
    }
    return l10n.notifSizeBytes('$bytes');
  }

  String _userSoundError(AppLocalizations l10n, Object e) {
    if (e is Vault2PickerException && e.code == 'too_large') {
      return l10n.notifUserSoundErrTooLarge(
        '${UserAdhanSounds.maxBytes ~/ (1024 * 1024)}',
      );
    }
    if (e is UserAdhanException) {
      return switch (e.error) {
        UserAdhanError.unsupportedType => l10n.notifUserSoundErrUnsupported,
        UserAdhanError.tooLarge => l10n.notifUserSoundErrTooLarge(
          '${UserAdhanSounds.maxBytes ~/ (1024 * 1024)}',
        ),
        UserAdhanError.tooSmall => l10n.notifUserSoundErrTooSmall,
        UserAdhanError.tooMany => l10n.notifUserSoundErrTooMany(
          '${UserAdhanSounds.maxCount}',
        ),
        UserAdhanError.emptyName => l10n.notifUserSoundErrEmptyName,
        UserAdhanError.notFound ||
        UserAdhanError.copyFailed => l10n.notifUserSoundErrFailed,
      };
    }
    return l10n.notifUserSoundErrFailed;
  }
}
