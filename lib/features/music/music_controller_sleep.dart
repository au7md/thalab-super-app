part of 'music_controller.dart';

/// مؤقّت النوم — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerSleep on MusicController {
  void startSleep(int minutes, String label, {bool autoPlay = false}) {
    cancelSleep(silent: true);
    if (minutes <= 0) {
      _notify();
      return;
    }
    sleepLeft.value = minutes * 60;
    sleepLabel.value = label;
    if (autoPlay && !player.playing && tracks.isNotEmpty) {
      if (current == null) {
        playList(tracks, 0);
      } else {
        player.play();
      }
    }
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      final left = sleepLeft.value - 1;
      sleepLeft.value = left;
      if (left > 0 && left <= 20) {
        _fadeVol = left / 20.0;
        player.setVolume(_fadeVol);
      }
      if (left <= 0) {
        t.cancel();
        _sleepTimer = null;
        sleepLabel.value = '';
        player.pause();
        _fadeVol = 1.0;
        player.setVolume(1.0);
        _say(_l10n.musicSleepTimerDone);
        _notify();
      }
    });
    _say(_l10n.musicSleepTimerActivated(label, minutes));
    _notify();
  }

  void startSleepAtTrackEnd() {
    cancelSleep(silent: true);
    sleepAtTrackEnd = true;
    sleepLabel.value = _l10n.musicUntilTrackEnd;
    _say(_l10n.musicSleepWillStopAtEnd);
    _notify();
  }

  void cancelSleep({bool silent = false}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepAtTrackEnd = false;
    sleepLeft.value = 0;
    sleepLabel.value = '';
    _fadeVol = 1.0;
    player.setVolume(1.0);
    if (!silent) _notify();
  }
}
