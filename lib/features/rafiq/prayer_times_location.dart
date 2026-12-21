part of 'prayer_times_screen.dart';

// جزء من نفس مكتبة prayer_times_screen.dart، فالدوال دي أعضاء في
// _PrayerTimesScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تحديد الموقع (GPS وأونلاين والمدن الأوفلاين) وحساب المواقيت وملخص الإشعارات.
/// اتقصّ من prayer_times_screen.dart زي ما هو، بلا أي تغيير.

extension _PrayerTimesLocation on _PrayerTimesScreenState {
  Future<void> _initAllData() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    final savedLocName = prefs.getString('saved_loc_name');
    final offset = prefs.getInt('hijri_day_offset') ?? 0;

    if (lat != null && lng != null) {
      _coords = Coordinates(lat, lng);
      _locationLabel = savedLocName ?? _nearestOfflineCity(lat, lng).labelAr;
    }
    _locationSource = parseSavedLocMode(
      prefs.getString('saved_loc_mode'),
      hasSavedCoords: lat != null && lng != null,
    );
    _hijriOffset = offset.clamp(-2, 2);
    _loadNotifSummary(prefs);
    final shortcuts = normalizePrayerWidgetShortcuts(
      prefs.getString(prayerWidgetShortcut1Key),
      prefs.getString(prayerWidgetShortcut2Key),
    );
    _widgetShortcut1 = shortcuts.$1;
    _widgetShortcut2 = shortcuts.$2;
    _widgetStyle = normalizePrayerWidgetStyle(
      prefs.getString(prayerWidgetStyleKey),
    );
    _widgetShowShortcuts = prefs.getBool(prayerWidgetShowShortcutsKey) ?? true;
    _widgetShowDates = prefs.getBool(prayerWidgetShowDatesKey) ?? true;
    _widgetShowAdhkar = prefs.getBool(prayerWidgetShowAdhkarKey) ?? true;

    _calculatePrayerTimes();
    if (lat == null || lng == null) {
      _updateLocationOnline(explicit: false);
    }
  }

  /// ملخص إشعارات كل صلاة كما يعرضه حوار التفاصيل؛ يُقرأ عند
  /// الفتح ويُجدَّد عند الرجوع من مركز الإشعارات حتى لا يعرض
  /// مؤذنًا/تنبيهًا غيّره المستخدم للتو.
  void _loadNotifSummary(SharedPreferences prefs) {
    for (final key in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      // نفس افتراضي مركز الإشعارات: مؤذن الفرض لمن لم يختر
      // (فجر إسلام صبحي، ظهر/عصر/عشاء العفاسي، مغرب القطامي).
      // اختيار محفوظ من مجموعة الفرض الآخر (عام للفجر من
      // منتقي قديم كان يعرض الكل، أو مؤذن فجر لغيره) لا يُعرض
      // هنا أصلًا: الملخص يعرض افتراضي الفرض كما ستجدوله
      // الخدمة، والهجرة تحفظه عند أول فتح للمركز/جدولة.
      // تنبيه النظام والصوت الخاص جائزان لكل فرض ويبقيان.
      final savedMuezzin =
          prefs.getString('prayer_muezzin_$key') ??
          AdhanSounds.defaultMuezzinFor(key);
      _notifMuezzin[key] = MuezzinCatalog.allowedFor(savedMuezzin, key)
          ? savedMuezzin
          : AdhanSounds.defaultMuezzinFor(key);
      // «قبل» افتراضيه 15 دقيقة لمن لم يختر، والمحفوظ محترم.
      // الفجر وحده بلا تنبيه قبل الأذان (قرار سابق؛ منبّه قبل
      // الفجر المنفصل في مركز الإشعارات هو تنبيه ما قبله).
      _notifBefore[key] = key == 'fajr'
          ? 0
          : (prefs.getInt('prayer_notif_${key}_before') ??
                    RafiqNotificationsService.beforePrayerDefaultMins)
                .clamp(0, 120);
      _notifAfter[key] =
          (prefs.getInt('prayer_notif_${key}_after') ??
                  (key == 'fajr' ? 20 : 15))
              .clamp(0, 120);
      _notifOn[key] = prefs.getBool('prayer_notif_${key}_adhan') ?? true;
    }
  }

  Future<void> _openNotificationsHub() async {
    await AppRoutes.push(context, AppRoute.notificationsHub);
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _loadNotifSummary(prefs));
  }

  OfflineCityPreset _nearestOfflineCity(double lat, double lng) {
    OfflineCityPreset best = offlineCityPresets.first;
    double bestDist = double.infinity;
    for (final c in offlineCityPresets) {
      final dLat = c.lat - lat;
      final dLng = c.lng - lng;
      final dist = dLat * dLat + dLng * dLng;
      if (dist < bestDist) {
        bestDist = dist;
        best = c;
      }
    }
    return best;
  }

  void _calculatePrayerTimes() {
    final params = prayerParamsFor(_coords.latitude, _coords.longitude);
    final now = DateTime.now();
    _calcDay = DateTime(now.year, now.month, now.day);
    final date = DateComponents.from(now);
    final pt = PrayerTimes(_coords, date, params);
    // قد تُستدعى بعد انتظار (تحميل/موقع) والشاشة أُغلقت.
    if (mounted) {
      setState(() => _prayerTimes = pt);
    } else {
      _prayerTimes = pt;
    }
  }

  /// طلب إعادة جدولة في الخلفية بعد تغيير فعلي (موقع/طريقة/
  /// تعديل دقائق): الشاشة والورقة تردّان فورًا، والمزامنة
  /// الكاملة مجمّعة فلا تتراكم مع كل نقرة +/-.
  void _syncNotificationsNow() {
    final params = prayerParamsFor(_coords.latitude, _coords.longitude);
    RafiqNotificationsService.instance.requestSyncInBackground(
      lat: _coords.latitude,
      lng: _coords.longitude,
      params: params,
    );
  }

  Future<void> _applyLocation({
    required double lat,
    required double lng,
    required String label,
    required String mode,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('saved_lat', lat);
    await prefs.setDouble('saved_lng', lng);
    await prefs.setString('saved_loc_name', label);
    await prefs.setString('saved_loc_mode', mode);

    if (!mounted) return;
    setState(() {
      _coords = Coordinates(lat, lng);
      _locationLabel = label;
      _locationSource = parseSavedLocMode(mode, hasSavedCoords: true);
    });
    _calculatePrayerTimes();
    _syncNotificationsNow();
  }

  /// محاولة GPS ترجع نتيجتها الدقيقة: الورقة تعرض الخطأ داخلها،
  /// وزر الشاشة يعرض SnackBar. التحذير مرة واحدة يخص المحاولة
  /// التلقائية عند الفتح فقط — نقرة صريحة لا تصمت أبدًا (كانت تصمت
  /// بعد أول تحذير «الخدمة غير مفعّلة»).
  Future<GpsOutcome> _updateLocationOnline({
    bool explicit = true,
    bool fromSheet = false,
  }) async {
    if (_isLoadingLocation) return GpsOutcome.failed;
    setState(() => _isLoadingLocation = true);
    final l10n = AppLocalizations.of(context);

    void warn(String message) {
      if (!mounted || fromSheet) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (explicit || !_PrayerTimesScreenState._locationWarned) {
          _PrayerTimesScreenState._locationWarned = true;
          warn(l10n.locGpsServiceOff);
        }
        return GpsOutcome.serviceDisabled;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        warn(l10n.locGpsDeniedForever);
        return GpsOutcome.permissionDeniedForever;
      }
      if (permission == LocationPermission.denied) {
        warn(l10n.locGpsDenied);
        return GpsOutcome.permissionDenied;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final resolvedName = _nearestOfflineCity(
        pos.latitude,
        pos.longitude,
      ).labelAr;
      await _applyLocation(
        lat: pos.latitude,
        lng: pos.longitude,
        label:
            '$resolvedName (${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)})',
        mode: savedLocModeGps,
      );
      return GpsOutcome.success;
    } catch (e) {
      // فشل تحديد الموقع: مرة واحدة في الجلسة كحد أقصى (قرار أحمد).
      if (!_gpsFailureLogged) {
        _gpsFailureLogged = true;
        ErrorLog.instance.record(
          'prayer times: gps update failed',
          StackTrace.current,
          kind: 'location',
          where: 'prayer:gps-update',
          errorType: '${e.runtimeType}',
        );
      }
      warn(l10n.locGpsFailed);
      return GpsOutcome.failed;
    } finally {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  void _openLocationSelectorSheet() {
    showPrayerLocationSheet(
      context: context,
      currentLabel: _locationLabel,
      cardBg: _cardBg,
      innerBg: _innerBg,
      textColor: _textColor,
      currentSource: _locationSource,
      currentLat: _coords.latitude,
      currentLng: _coords.longitude,
      onUseGps: () => _updateLocationOnline(fromSheet: true),
      onPickCity: (city) => _applyLocation(
        lat: city.lat,
        lng: city.lng,
        label: city.labelAr,
        mode: savedLocModeOffline,
      ),
      onPickSavedPlace: (place) => _applyLocation(
        lat: place.lat,
        lng: place.lng,
        label: place.label,
        mode: savedLocModeOffline,
      ),
    );
  }
}
