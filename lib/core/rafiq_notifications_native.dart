part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// قناة الأذان الأصلية: الإلغاء والجدولة والحالة والتشخيص.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

extension RafiqNotificationsNative on RafiqNotificationsService {
  Future<void> _nativeCancelAll() async {
    try {
      await RafiqNotificationsService._adhanChannel.invokeMethod('cancelAll');
    } catch (e) {
      await _logError('native cancelAll', e);
    }
  }

  Future<void> _nativeSchedule(List<Map<String, Object>> entries) async {
    try {
      await RafiqNotificationsService._adhanChannel.invokeMethod('schedule', {
        'entries': entries,
      });
    } catch (e) {
      await _logError('native schedule', e);
    }
  }

  /// يستدعي أمراً أصلياً ويعيد نجاحه (فتح إعدادات، تشغيل، إيقاف...).
  Future<bool> nativeAction(String method, [Map<String, Object?>? args]) async {
    try {
      final r = await RafiqNotificationsService._adhanChannel
          .invokeMethod<bool>(method, args);
      return r ?? false;
    } catch (e) {
      await _logError('native $method', e);
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // شاشة الأذان: حالة/كتم/إيقاف/تذكير لاحق عبر القناة نفسها
  // ---------------------------------------------------------------------------

  /// لقطة الأذان الجاري من الخدمة الأصلية (active/prayerKey/
  /// startedMs/durationMs/userMuted/waitingSilent/focusMuted/
  /// ringer...). خريطة فارغة عند غياب القناة (اختبار/منصة أخرى)
  /// فتعتمد الشاشة عدّادها المحلي بلا انكسار.
  Future<Map<String, dynamic>> adhanState() async {
    try {
      final r = await RafiqNotificationsService._adhanChannel
          .invokeMapMethod<String, dynamic>('state');
      return r ?? const {};
    } catch (e) {
      ErrorLog.instance.record(
        'notifications: adhan channel state failed',
        StackTrace.current,
        kind: 'notifications',
        where: 'notifications:adhan-state',
        errorType: '${e.runtimeType}',
      );
      return const {};
    }
  }

  /// كتم/إلغاء كتم الأذان الجاري؛ null = لا أذان جارٍ الآن.
  Future<bool?> toggleAdhanMute() async {
    try {
      return await RafiqNotificationsService._adhanChannel.invokeMethod<bool>(
        'toggleMute',
      );
    } catch (e) {
      await _logError('toggleMute', e);
      return null;
    }
  }

  /// إيقاف الأذان الجاري فورًا (نفس مسار زر إيقاف الإشعار).
  Future<bool> stopAdhan() => nativeAction('stop');

  /// إعادة تشغيل أذان صلاة الآن من شاشتها بعد إيقاف/انتهاء:
  /// نفس المؤذن المختار/الافتراضي واحترام الصامت المحفوظين.
  Future<bool> replayAdhan(String prayerKey) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    var selected =
        prefs.getString('prayer_muezzin_$prayerKey') ??
        AdhanSounds.defaultMuezzinFor(prayerKey);
    // إعادة التشغيل بنفس فصل المجموعتين: عام محفوظ للفجر أو
    // مؤذن فجر لغيره يرجع لافتراضي فرضه لا يُشغَّل كما هو.
    if (!MuezzinCatalog.allowedFor(selected, prayerKey)) {
      selected = AdhanSounds.defaultMuezzinFor(prayerKey);
    }
    await UserAdhanSounds.load(force: true);
    final resolved = await AdhanSounds.resolvedId(selected);
    final name = PrayerSettings.labelFor(_l10n, prayerKey);
    return nativeAction('playNow', {
      'title': _l10n.notifAdhanTitle(
        name,
        prayerKey == 'fajr' ? _l10n.notifFajrNote : '',
      ),
      'body': _l10n.notifAdhanBody(
        await _getUserName(),
        resolved == AdhanSounds.defaultId
            ? _l10n.notifMuezzinDefaultName
            : AdhanSounds.nameOf(selected),
      ),
      'muezzin': nativeMuezzinArg(selected, resolved),
      'followRinger': prefs.getBool('adhan_follow_ringer') ?? true,
      'prayerKey': prayerKey,
      'prayerName': name,
      'muezzinName': resolved == AdhanSounds.defaultId
          ? _l10n.notifMuezzinDefaultName
          : AdhanSounds.nameOf(selected),
    });
  }

  /// «ذكّرني لاحقًا» من شاشة الأذان: إشعار بعد 10 دقائق يفتح
  /// المواقيت. معرّف ثابت 3902 (خارج نطاقات المزامنة فلا تمسحه
  /// إعادة جدولة لاحقة إلا cancelAll الكلي الذي يعيد بناء كل شيء؛
  /// ضغطة ثانية تستبدل التذكير نفسه لا تكدّس تذكيرات).
  /// يحترم الصامت/عدم الإزعاج كأي إشعار عادي.
  Future<bool> scheduleAdhanLaterReminder(String prayerKey) async {
    await init();
    if (!_initialized) return false;
    final name = PrayerSettings.labelFor(_l10n, prayerKey);
    final at = DateTime.now().add(const Duration(minutes: 10));
    // يُحفظ الموعد حتى تستعيده المزامنة الكاملة بعد cancelAll
    // (تغيير إعداد خلال الدقائق العشر كان يمسح التذكير بصمت).
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('adhan_later_at_ms', at.millisecondsSinceEpoch);
    await prefs.setString('adhan_later_prayer', prayerKey);
    await _schedule(
      id: 3902,
      title: _l10n.adhanLaterTitle,
      body: _l10n.adhanLaterBody(name),
      when: _toTz(at),
      channelId: 'rafiq_prayers_${RafiqNotificationsService._cv}',
      channelName: _l10n.notifChannelPrayersName,
      importance: Importance.high,
      enableVibration: false,
      payloadOverride: 'prayer',
    );
    return true;
  }

  /// أصوات «قبل الفجر» الموجودة فعلًا في موارد raw لهذا البناء
  /// (أسماء `fajr_pre_*`)، تُقرأ ديناميكيًا من النظام الأصلي:
  /// ملف يرفعه مالك التطبيق في الريبو يظهر وحده في البناء
  /// التالي بلا تعديل كود، وغياب أي ملف = قائمة فارغة صادقة.
  Future<List<String>> listFajrPreSounds() async {
    try {
      final raw = await RafiqNotificationsService._adhanChannel
          .invokeListMethod<String>('listFajrPreSounds');
      final out =
          (raw ?? const <String>[])
              .where(FajrPreAlarmSettings.isValidSoundName)
              .toSet()
              .toList()
            ..sort(FajrPreAlarmSettings.compareForDisplay);
      return out;
    } catch (e) {
      await _logError('listFajrPreSounds', e);
      return const [];
    }
  }

  Future<Map<String, dynamic>> diagnostics() async {
    final userSounds = await UserAdhanSounds.load(force: true);
    final ids = <String>{...userSounds.map((u) => u.id)};

    Map<String, dynamic> native = {};
    String nativeError = '';
    try {
      final r = await RafiqNotificationsService._adhanChannel
          .invokeMapMethod<String, dynamic>('diagnostics', {
            'muezzinIds': ids.toList(),
          });
      native = r ?? {};
    } catch (e) {
      nativeError = '$e';
    }

    int pending = -1;
    try {
      pending = await pendingCount();
    } catch (e) {
      await _logError('pendingCount', e);
    }

    return {
      ...native,
      'nativeError': nativeError,
      'pluginNotificationsEnabled': await notificationsEnabled(),
      'pluginExactAllowed': await canScheduleExactAlarms(),
      'pluginPending': pending,
      'lastError': await lastError(),
      'initFailed': initFailed,
    };
  }

  // ---------------------------------------------------------------------------
  // المزامنة الكاملة — مجمّعة: جارية واحدة + إعادة تشغيل واحدة كحد أقصى
  // ---------------------------------------------------------------------------
}
