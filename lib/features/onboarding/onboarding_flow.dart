part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// التنقل بين الصفحات، طلب الأذونات، وتطبيق الموقع، وزر «فعّل الكل».
/// اتقصّ من onboarding_screen.dart زي ما هو، بلا أي تغيير.

extension _OnboardingFlow on _OnboardingScreenState {
  Future<void> _go(int p) async {
    final target = OnboardingState.clampPage(p);
    if (ThalabMotion.reduced(context)) {
      _pc.jumpToPage(target);
      return;
    }
    await _pc.animateToPage(
      target,
      duration: const Duration(milliseconds: 420),
      curve: ThalabMotion.enter,
    );
  }

  Future<void> _next() async {
    // الأذونات إجبارية: «التالي» في صفحتها يفعّل الناقص بطلبات
    // النظام بالترتيب الآمن، ولا يتقدم حتى تكتمل فعلًا.
    // شاشة الموقع والاسم: «التالي» يعتمد الطريقة المختارة فعلًا
    // (يدوي بمدينته أو موقعي الحالي بـGPS) قبل الانتقال.
    if (_page == 2 && !_locationAppliedForChosen) {
      final ok = await _applyChosenLocation();
      if (!mounted || !ok) return;
    }
    if (_page == 3 && !_allPermsDone) {
      await _enableAll();
      await _refreshPerms();
      if (!mounted) return;
      if (!_allPermsDone) {
        _toast(AppLocalizations.of(context).onboardingPermsRequired);
        return;
      }
    }
    if (_page < _OnboardingScreenState._pages - 1) {
      FocusScope.of(context).unfocus();
      await _go(_page + 1);
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await OnboardingState.markComplete(
      prefs,
      saveProfile: true,
      name: _name.text,
    );
    _exit();
  }

  /// التخطي لا يتجاوز الأذونات الإجبارية: يقفز إليها مباشرة
  /// ولا يُكمل البداية. الاسم يُحفظ فقط إن لمسه المستخدم وكتبه
  /// فعلًا، فلا يُمسح اسم موجود ولا تضيع كتابته بالتخطي.
  Future<void> _skip() async {
    final name = _name.text.trim();
    if (_nameTouched && name.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(OnboardingState.userNameKey, name);
    }
    if (!mounted) return;
    if (_page < 3) await _go(3);
  }

  void _exit() {
    if (!mounted) return;
    Navigator.pushReplacement(context, fadeScaleRoute(widget.homeBuilder));
  }

  // ---------------- الأذونات ----------------

  Future<void> _askNotif() async {
    await RafiqNotificationsService.instance.requestPermissionsFromUi();
    await _refreshPerms();
  }

  Future<void> _askBattery() async {
    await RafiqNotificationsService.instance.nativeAction(
      'openBatterySettings',
    );
  }

  Future<void> _askAutoStart() async {
    final l10n = AppLocalizations.of(context);
    final svc = RafiqNotificationsService.instance;
    final ok = await svc.nativeAction('openAutoStart');
    if (!ok) {
      _toast(l10n.onboardingAutoStartFallback);
      await svc.nativeAction('openAppSettings');
    }
    if (mounted) setState(() => _autoStartDone = true);
  }

  /// اعتماد موقع في مفاتيح المواقيت نفسها ومزامنة الإشعارات في
  /// الخلفية، فتنعكس المواقيت والقبلة والأذان فورًا بلا كسر.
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
    RafiqNotificationsService.instance.requestSyncInBackground(
      lat: lat,
      lng: lng,
      params: prayerParamsFor(lat, lng),
    );
    if (!mounted) return;
    setState(() {
      _locationApplied = true;
      _appliedMethod = mode == savedLocModeGps
          ? _LocationMethod.gps
          : _LocationMethod.manual;
      _appliedLocationLabel = label;
    });
  }

  Future<bool> _applyManualCity() async {
    await _applyLocation(
      lat: _city.lat,
      lng: _city.lng,
      label: _city.labelAr,
      mode: savedLocModeOffline,
    );
    return true;
  }

  /// تحديد فعلي GPS: إذن النظام ثم موضع حقيقي يُحفظ كالمواقيت.
  /// الرفض آمن ويُشرح، ولا يُجبر المستخدم على الطريقة.
  ///
  /// أول تحديد بعد تثبيت/منح إذن يكون باردًا وقد يتجاوز ١٠ ثوانٍ
  /// بدقة عالية — كانت المهلة القصيرة وحدها تُفشله في البداية ثم
  /// ينجح داخل التطبيق بعد أن سخن GPS من المحاولة نفسها. الآن:
  /// مهلة أطول، وعند انتهائها آخر موضع معروف للنظام، ثم محاولة
  /// بدقة متوسطة أسرع، مع حالة انشغال ظاهرة على الزر.
  Future<bool> _applyGps() async {
    if (_gpsBusy) return false;
    final l10n = AppLocalizations.of(context);
    setState(() => _gpsBusy = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _toast(l10n.locGpsServiceOff);
        return false;
      }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.deniedForever) {
        _toast(l10n.onboardingLocationDeniedForever);
        await _refreshPerms();
        return false;
      }
      if (p == LocationPermission.denied) {
        _toast(l10n.locGpsDenied);
        await _refreshPerms();
        return false;
      }
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 25),
          ),
        );
      } catch (_) {
        // مهلة/تعذر الدقة العالية: آخر موضع معروف أولًا، فإن غاب
        // محاولة بدقة متوسطة تلتقط أسرع في الأماكن المغلقة.
        pos = await Geolocator.getLastKnownPosition();
        pos ??= await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 15),
          ),
        );
      }
      var best = offlineCityPresets.first;
      var bestDist = double.infinity;
      for (final c in offlineCityPresets) {
        final dLat = c.lat - pos.latitude;
        final dLng = c.lng - pos.longitude;
        final dist = dLat * dLat + dLng * dLng;
        if (dist < bestDist) {
          bestDist = dist;
          best = c;
        }
      }
      await _applyLocation(
        lat: pos.latitude,
        lng: pos.longitude,
        label:
            '${best.labelAr} (${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)})',
        mode: savedLocModeGps,
      );
      await _refreshPerms();
      return true;
    } catch (e) {
      debugPrint('onboarding gps: $e');
      _toast(l10n.locGpsFailed);
      return false;
    } finally {
      if (mounted) setState(() => _gpsBusy = false);
    }
  }

  Future<bool> _applyChosenLocation() async {
    if (_locMethod == _LocationMethod.manual) {
      return _applyManualCity();
    }
    return _applyGps();
  }

  /// تفعيل أذونات الدفعة بطلبات نظام حقيقية بالترتيب الآمن:
  /// إشعارات، ثم موقع بطريقته المختارة (ولو وُجد اعتماد قديم
  /// بطريقة أخرى)، ثم استثناء البطارية أخيرًا لأنه يفتح إعدادات
  /// النظام فيخرج المستخدم من الشاشة. التشغيل التلقائي خارج
  /// الدفعة: يبقى خيارًا فرديًا بزره فقط. رفض أيٍّ منها لا يوقف
  /// الباقي ولا يمنع المتابعة.
  Future<void> _enableAll() async {
    if (_enablingAll) return;
    setState(() => _enablingAll = true);
    try {
      if (!_notifOk) await _askNotif();
      if (!_locationAppliedForChosen) await _applyChosenLocation();
      if (!_batteryOk) await _askBattery();
      await _refreshPerms();
    } finally {
      if (mounted) setState(() => _enablingAll = false);
    }
  }

  // ---------------- البناء ----------------
}
