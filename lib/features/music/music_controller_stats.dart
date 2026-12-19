part of 'music_controller.dart';

/// إحصاء الاستماع وحفظ الموضع — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerStats on MusicController {
  void _countPlay(ThalabAudioTrack t) {
    playCounts[t.id] = (playCounts[t.id] ?? 0) + 1;
    recentIds = recentPush(recentIds, t.id);
    final prev = listeningStats[t.id] ?? const TrackListeningStat();
    listeningStats[t.id] = prev.copyWith(
      lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
    );
    _saveJson('audio_play_counts', playCounts);
    _saveListeningStats();
    SharedPreferences.getInstance().then(
      (p) => p.setStringList('audio_recent_ids', recentIds),
    );
    _notify();
  }

  void _beginSession(ThalabAudioTrack t) {
    final leftover = _session.begin(t.id, t.durationSeconds);
    if (leftover != null) _addListenedSeconds(leftover.id, leftover.seconds);
  }

  void _endSession() {
    final done = _session.end();
    if (done != null) _addListenedSeconds(done.id, done.seconds);
    _saveListeningStats();
  }

  void _flushSessionSeconds({bool save = false}) {
    final drained = _session.drain();
    if (drained == null) return;
    _addListenedSeconds(drained.id, drained.seconds);
    if (save) _saveListeningStats();
  }

  void _addListenedSeconds(String id, double seconds) {
    if (seconds <= 0) return;
    final prev = listeningStats[id] ?? const TrackListeningStat();
    listeningStats[id] = prev.copyWith(
      listenedSeconds: prev.listenedSeconds + seconds,
    );
  }

  Future<void> _saveListeningStats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      listeningStatsPrefsKey,
      encodeListeningStats(listeningStats),
    );
  }

  double listenedSecondsOf(ThalabAudioTrack t) =>
      listeningStats[t.id]?.listenedSeconds ?? 0;

  int? lastPlayedMsOf(ThalabAudioTrack t) {
    final ms = listeningStats[t.id]?.lastPlayedMs ?? 0;
    return ms > 0 ? ms : null;
  }

  Future<void> clearListeningStats() async {
    // جلسة جارية تبدأ من الصفر بعد المسح حتى لا يعيد تفريغها
    // زرع وقت ما قبل المسح.
    final cur = current;
    if (cur != null && _session.active) {
      _session.begin(cur.id, cur.durationSeconds);
    }
    playCounts = <String, int>{};
    recentIds = <String>[];
    listeningStats = <String, TrackListeningStat>{};
    _notify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('audio_play_counts');
    await prefs.remove('audio_recent_ids');
    await prefs.remove(listeningStatsPrefsKey);
  }

  Future<void> _persistSession(ThalabAudioTrack t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_audio_path', t.path);
  }

  Future<void> _persistPosition() async {
    final t = current;
    if (t == null) return;
    final ms = position.value.inMilliseconds;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_audio_path', t.path);
    await prefs.setInt('last_audio_pos_ms', ms);
    if (t.durationSeconds >= 480 && ms > 0) {
      _resume[t.id] = ms;
      await prefs.setString('audio_resume_positions', jsonEncode(_resume));
    }
    // موضع عنصر الرف يتبع التشغيل نفسه أينما بدأ (من الرف أو من
    // المكتبة)، فلا يكذب «استكمل من» بعد جلسة خارج الرف.
    final shelfItem = longShelfItemForTrack(t);
    if (shelfItem != null && ms > 0) {
      _updateLongShelfItem(
        shelfItem.copyWith(
          positionSeconds: ms ~/ 1000,
          lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }
}
