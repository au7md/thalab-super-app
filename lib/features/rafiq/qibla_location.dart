part of 'qibla_screen.dart';

// جزء من نفس مكتبة qibla_screen.dart، فالدوال دي أعضاء في
// _QiblaScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تحميل الإحداثيات وتحديث الموقع.
/// اتقصّ من qibla_screen.dart زي ما هو، بلا أي تغيير.

extension _QiblaLocation on _QiblaScreenState {
  Future<void> _loadCoordinates() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    final locName = prefs.getString('saved_loc_name');
    if (!mounted) return;
    setState(() {
      _vibrateOnArrive = prefs.getBool('qibla_vibrate_on_arrive') ?? true;
      _useMiles = prefs.getBool('qibla_use_miles') ?? false;
      _keepAwake = prefs.getBool('qibla_keep_awake') ?? true;
      _lastCalibrationMs = prefs.getInt('qibla_last_calibration_ms');
      _gpsAccuracyM = prefs.getDouble('qibla_gps_accuracy_m');
      if (lat != null && lng != null) {
        _lat = lat;
        _lng = lng;
        _locationLabel =
            locName ?? AppLocalizations.of(context).qiblaSavedLocation;
      }
    });
    // الإحداثيات المحفوظة قد تختلف عن الافتراضية: الانحراف للمكان.
    _refreshDeclination();
    // الإعداد المحفوظ قد يقفل اليقظة؛ الافتراضي منوّرة في القبلة فقط.
    if (!_keepAwake) ScreenAwake.apply(false);
    if (lat == null || lng == null) _refreshLocation();
  }

  Future<void> _refreshLocation() async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).qiblaEnableGps),
            ),
          );
        }
        return;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        // حالة رفض صريحة في الشاشة مع بديل اختيار مدينة يدويًا.
        if (mounted) setState(() => _permissionDenied = true);
        if (mounted) {
          final l10n = AppLocalizations.of(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                perm == LocationPermission.deniedForever
                    ? l10n.locGpsDeniedForever
                    : l10n.locGpsDenied,
              ),
            ),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('saved_lat', pos.latitude);
      await prefs.setDouble('saved_lng', pos.longitude);
      final coordsText =
          '${pos.latitude.toStringAsFixed(2)}, ${pos.longitude.toStringAsFixed(2)}';
      // التسمية المحفوظة عربية قانونية دائمًا مهما كانت لغة
      // الواجهة، والعرض يترجمها (resolveLocationLabel).
      await prefs.setString(
        'saved_loc_name',
        lookupAppLocalizations(const Locale('ar'))
            .qiblaCurrentLocation(coordsText),
      );
      await prefs.setString('saved_loc_mode', savedLocModeGps);
      await prefs.setDouble('qibla_gps_accuracy_m', pos.accuracy);
      RafiqNotificationsService.instance.requestResyncFromSavedLocation();

      if (mounted) {
        setState(() {
          _permissionDenied = false;
          _gpsAccuracyM = pos.accuracy;
          _lat = pos.latitude;
          _lng = pos.longitude;
          _locationLabel = lookupAppLocalizations(const Locale('ar'))
              .qiblaCurrentLocation(coordsText);
        });
        _refreshDeclination();
      }
    } catch (e) {
      debugPrint('qibla_screen: read compass sensor failed: $e');
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }
}
