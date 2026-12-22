part of 'music_controller.dart';

/// المعادل وإعداداته — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerEq on MusicController {
  void _hookEqRestore() {
    if (!eqSupported || _eqRestoreHooked) return;
    _eqRestoreHooked = true;
    if (eqSettings.enabled) {
      // التفعيل قبل التنشيط يُحمل في رسالة إنشاء التأثير نفسها.
      unawaited(
        equalizer.setEnabled(true).catchError((Object e) {
          ErrorLog.recordSwallowed(e, where: 'music:eq-enable');
        }),
      );
    }
    unawaited(() async {
      try {
        final params = await equalizer.parameters;
        eqAvailable = params.bands.isNotEmpty;
        final saved = eqSettings.gainsDb;
        if (saved.length == params.bands.length) {
          for (var i = 0; i < params.bands.length; i++) {
            final gain = saved[i].clamp(params.minDecibels, params.maxDecibels);
            await params.bands[i].setGain(gain.toDouble());
          }
        }
        // عدد نطاقات مختلف (جهاز آخر/نسخة مستوردة): لا نطبّق كسبًا على
        // ترددات غير التي ضُبطت عليها؛ يبقى المعادل كما تركه الجهاز
        // حتى يضبطه المستخدم هنا، وتُستبدل المحفوظة عند أول ضبط.
      } catch (e) {
        eqAvailable = false;
        debugPrint('music_controller.dart: equalizer unavailable: $e');
      }
      _notify();
    }());
  }

  Future<void> _saveEqSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(eqPrefsKey, eqSettings.encode());
  }

  Future<void> setEqEnabled(bool enabled) async {
    eqSettings = eqSettings.copyWith(enabled: enabled);
    _notify();
    await _saveEqSettings();
    if (!eqSupported) return;
    try {
      await equalizer.setEnabled(enabled);
    } catch (e) {
      eqAvailable = false;
      debugPrint('music_controller.dart: setEqEnabled failed: $e');
      _notify();
    }
  }

  Future<void> setEqBandGain(
    AndroidEqualizerParameters params,
    int bandIndex,
    double gainDb, {
    bool persist = false,
  }) async {
    if (bandIndex < 0 || bandIndex >= params.bands.length) return;
    final gain = gainDb
        .clamp(params.minDecibels, params.maxDecibels)
        .toDouble();
    try {
      await params.bands[bandIndex].setGain(gain);
    } catch (e) {
      eqAvailable = false;
      debugPrint('music_controller.dart: setEqBandGain failed: $e');
      _notify();
      return;
    }
    final gains = <double>[for (final b in params.bands) b.gain];
    eqSettings = eqSettings.copyWith(gainsDb: gains);
    if (persist) {
      _notify();
      await _saveEqSettings();
    }
  }

  Future<void> applyEqPreset(
    AndroidEqualizerParameters params,
    EqPreset preset,
  ) async {
    final gains = eqPresetGains(
      preset,
      <double>[for (final b in params.bands) b.centerFrequency],
      minDb: params.minDecibels,
      maxDb: params.maxDecibels,
    );
    for (var i = 0; i < params.bands.length; i++) {
      try {
        await params.bands[i].setGain(gains[i]);
      } catch (e) {
        eqAvailable = false;
        debugPrint('music_controller.dart: applyEqPreset failed: $e');
        _notify();
        return;
      }
    }
    eqSettings = eqSettings.copyWith(enabled: true, gainsDb: gains);
    _notify();
    await _saveEqSettings();
    try {
      await equalizer.setEnabled(true);
    } catch (e) {
      ErrorLog.instance.record(
        'music: equalizer enable failed',
        StackTrace.current,
        kind: 'music',
        where: 'music:eq-enable',
        errorType: '${e.runtimeType}',
      );
      eqAvailable = false;
      _notify();
    }
  }

  Future<void> _saveJson(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(value));
  }
}
