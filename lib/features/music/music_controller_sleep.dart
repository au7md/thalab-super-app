part of 'music_controller.dart';

/// مؤقّت النوم بموعد نهائي (deadline) لا بعدّ نبضات: المتبقي
/// يُشتق من `_sleepDeadline` عند كل نبضة، فلو تأخرت نبضة أو
/// توقفت مؤقتًا (خلفية، سكون الجهاز، ضغط النظام) لا يمتد
/// المؤقّت — أول نبضة بعد الموعد تُنهيه، والعدّاد المعروض
/// يقفز لقيمته الصحيحة بدل التأخر المتراكم.
extension MusicControllerSleep on MusicController {
  void startSleep(int minutes, String label, {bool autoPlay = false}) {
    cancelSleep(silent: true);
    if (minutes <= 0) {
      _notify();
      return;
    }
    final total = Duration(minutes: minutes);
    _sleepDeadline = DateTime.now().add(total);
    sleepLeft.value = total.inSeconds;
    sleepLabel.value = label;
    if (autoPlay && !player.playing && tracks.isNotEmpty) {
      _cancelPendingResume();
      _hub.announcePlayback('music');
      if (current == null) {
        playList(tracks, 0);
      } else {
        // AUD-07: بدء تلقائي مطالبة كأي بدء يدوي.
        unawaited(_claimThenPlay());
      }
    }
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      final deadline = _sleepDeadline;
      if (deadline == null) {
        t.cancel();
        return;
      }
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        t.cancel();
        _sleepTimer = null;
        _sleepDeadline = null;
        sleepLeft.value = 0;
        sleepLabel.value = '';
        // انتهاء المؤقّت أثناء انتظار استئناف انقطاع يلغيه:
        // لا صوت يرجع وحده بعد موعد النوم.
        _cancelPendingResume();
        _pendingAutoplayGen = 0;
        player.pause();
        _fadeVol = 1.0;
        player.setVolume(1.0);
        _say(_l10n.musicSleepTimerDone);
        _notify();
        return;
      }
      // سقف الثواني: يعرض المدة كاملة عند البدء و١ في آخر ثانية،
      // والإنهاء عند الموعد نفسه لا بعده بثانية.
      sleepLeft.value =
          (remaining.inMilliseconds + 999) ~/ Duration.millisecondsPerSecond;
      if (remaining <= const Duration(seconds: 20)) {
        _fadeVol =
            (remaining.inMilliseconds /
                    const Duration(seconds: 20).inMilliseconds)
                .clamp(0.0, 1.0);
        player.setVolume(_fadeVol);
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
    _sleepDeadline = null;
    sleepAtTrackEnd = false;
    sleepLeft.value = 0;
    sleepLabel.value = '';
    _fadeVol = 1.0;
    player.setVolume(1.0);
    if (!silent) _notify();
  }
}
