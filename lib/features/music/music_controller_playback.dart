part of 'music_controller.dart';

/// التشغيل والتنقّل والوضع — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerPlayback on MusicController {
  Future<void> playList(List<ThalabAudioTrack> list, int index,
      {bool forceShuffle = false,
      bool exactOrder = false,
      Duration? startAt}) async {
    if (list.isEmpty) return;
    final i = index.clamp(0, list.length - 1);
    _queue = List<ThalabAudioTrack>.from(list);
    if (exactOrder && shuffle) {
      shuffle = false;
      _savePlayModePrefs();
    }
    if (forceShuffle && !shuffle) {
      shuffle = true;
      _savePlayModePrefs();
    }
    if (shuffle && !exactOrder) {
      _buildShuffle(i);
    } else {
      _order = List<int>.generate(_queue.length, (k) => k);
      _orderPos = i;
    }
    await _playOrderPos(_orderPos, startAt: startAt);
  }

  Future<void> playShuffled(List<ThalabAudioTrack> list) async {
    if (list.isEmpty) return;
    await playList(list, math.Random().nextInt(list.length),
        forceShuffle: true);
  }

  void _buildShuffle(int firstQueueIndex) {
    final rest = <int>[];
    for (var i = 0; i < _queue.length; i++) {
      if (i != firstQueueIndex) rest.add(i);
    }
    rest.shuffle();
    _order = <int>[firstQueueIndex, ...rest];
    _orderPos = 0;
  }

  /// تحميل مصدر مقطع بمحاولات مرتبة: رابط محتوى MediaStore ثم
  /// المسار الخام (انظر trackLoadUris). الاعتماد على المسار وحده
  /// كان يفشل لمقاطع مدرجة في المكتبة بمدة وعنوان لكن نظام
  /// التخزين المقيّد يمنع فتح مسارها مباشرة، بينما مقاطع يملكها
  /// التطبيق تعمل وتظهر في الإشعارات.
  Future<void> _loadTrackSource(ThalabAudioTrack t) async {
    Object? lastError;
    for (final uri in trackLoadUris(t)) {
      try {
        await player.setAudioSource(AudioSource.uri(uri));
        return;
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? StateError('track has no playable source');
  }

  Future<void> _playOrderPos(int pos,
      {bool autoplay = true, Duration? startAt, int skipBudget = 5}) async {
    if (pos < 0 || pos >= _order.length) return;
    _orderPos = pos;
    final gen = ++_playGen;
    final t = _queue[_order[pos]];
    _completionHandled = false;
    position.value = Duration.zero;
    duration.value = Duration(seconds: t.durationSeconds);
    _notify();
    try {
      await _loadTrackSource(t);
      if (gen != _playGen) return;
      _sourceLoaded = true;
      await player.setSpeed(speed.clamp(0.5, 2.5).toDouble());
      if (gen != _playGen) return;
      await player.setVolume(_fadeVol);
      final resumeAt = startAt ?? _resumePositionFor(t);
      if (resumeAt != null) {
        await player.seek(resumeAt);
        if (gen != _playGen) return;
        _say(_l10n.musicResumeFrom(fmtDurationShort(resumeAt)));
      }
      if (autoplay) player.play();
      _beginSession(t);
      _persistSession(t);
      _pushNotification();
    } catch (e) {
      if (gen != _playGen) return;
      debugPrint('music_controller: load failed for ${t.id}: $e');
      // مقطع تالف/مفقود لا يوقف الصوتيات كلها: نتخطاه للتالي في
      // الطابور بحدّ محاولات، مع إعلان صريح باسم المتخطّى.
      final nextPos = pos + 1 < _order.length
          ? pos + 1
          : (repeat == RepeatMode.all ? 0 : -1);
      if (autoplay && skipBudget > 0 && nextPos >= 0 && nextPos != pos) {
        _say(_l10n.musicPlaySkippedToNext(titleOf(t)));
        await _playOrderPos(nextPos, skipBudget: skipBudget - 1);
        return;
      }
      // فشل نهائي: نفرّغ المصدر السابق حتى لا يكمل مقطع قديم
      // العزف بينما الواجهة على المقطع الفاشل، ونحدّث الإشعار
      // لحالة موقوفة على المقطع نفسه بدل بقاء السابق فيه.
      _sourceLoaded = false;
      try {
        await player.stop();
      } catch (_) {}
      position.value = Duration.zero;
      playing.value = false;
      _pushNotification();
      _notify();
      final pathExists = t.path.isNotEmpty && await File(t.path).exists();
      _say(switch (classifyTrackLoadFailure(t, pathExists: pathExists)) {
        TrackLoadFailureKind.missing =>
          _l10n.musicPlayFailedMissingTitle(titleOf(t)),
        TrackLoadFailureKind.unsupported =>
          _l10n.musicPlayFailedUnsupportedTitle(titleOf(t)),
      });
    }
  }

  Duration? _resumePositionFor(ThalabAudioTrack t) {
    final ms = _resume[t.id];
    if (ms == null || t.durationSeconds < 480) return null;
    if (ms < 5000 || ms > (t.durationSeconds * 1000) - 10000) return null;
    return Duration(milliseconds: ms);
  }

  Future<void> togglePlay() async {
    if (current == null) {
      if (tracks.isNotEmpty) await playList(tracks, 0);
      return;
    }
    if (player.playing) {
      await player.pause();
    } else if (!_sourceLoaded) {
      // لا مصدر محمّل (فشل سابق/استعادة فاشلة): إعادة تحميل
      // المقطع الحالي بمحاولاته كاملة بدل play على مصدر فارغ
      // أو سابق لا يطابق المعروض.
      await _playOrderPos(_orderPos);
    } else {
      if (player.processingState == ProcessingState.completed) {
        _completionHandled = false;
        await player.seek(Duration.zero);
        final t = current;
        if (t != null) _beginSession(t);
      }
      player.play();
    }
  }

  Future<void> next({bool auto = false}) async {
    if (_order.isEmpty) return;
    var np = _orderPos + 1;
    if (np >= _order.length) {
      if (repeat == RepeatMode.all || !auto) {
        if (shuffle) {
          _buildShuffle(_order.isEmpty ? 0 : _order[_orderPos]);
          // نبدأ من عنصر مختلف عن الحالي قدر الإمكان
          if (_order.length > 1) {
            final first = _order.removeAt(0);
            _order.add(first);
          }
        }
        np = 0;
      } else {
        await player.pause();
        await player.seek(Duration.zero);
        return;
      }
    }
    await _playOrderPos(np);
  }

  Future<void> previous() async {
    if (_order.isEmpty) return;
    if (position.value.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    var pp = _orderPos - 1;
    if (pp < 0) {
      if (repeat == RepeatMode.all) {
        pp = _order.length - 1;
      } else {
        await seek(Duration.zero);
        return;
      }
    }
    await _playOrderPos(pp);
  }

  Future<void> seek(Duration d) async {
    var target = d < Duration.zero ? Duration.zero : d;
    final total = duration.value;
    if (total > Duration.zero && target > total) target = total;
    if (total == Duration.zero || target < total - const Duration(seconds: 1)) {
      _completionHandled = false;
    }
    await player.seek(target);
    position.value = target;
    _pushNotification();
  }

  Future<void> seekRelative(int seconds) async {
    final total = duration.value;
    var target = position.value + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (total > Duration.zero && target > total) target = total;
    await seek(target);
  }

  void _onCompleted() {
    if (_completionHandled) return;
    _completionHandled = true;
    final t = current;
    if (t != null && _session.trackId == t.id && _session.onCompleted()) {
      _countPlay(t);
    }
    _flushSessionSeconds(save: true);
    if (t != null) {
      _resume.remove(t.id);
      _saveJson('audio_resume_positions', _resume);
      // إنهاء عنصر رف يعلّمه منتهيًا بموضعه الأخير لا يصفّره:
      // «من البداية» قرار صريح في الرف، لا أثر جانبي للإنهاء.
      final shelfItem = longShelfItemForTrack(t);
      if (shelfItem != null && repeat != RepeatMode.one) {
        _updateLongShelfItem(shelfItem.copyWith(
          positionSeconds: t.durationSeconds,
          lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    }
    if (sleepAtTrackEnd) {
      cancelSleep();
      player.pause();
      player.seek(Duration.zero);
      _say(_l10n.musicSleepTrackEndStopped);
      return;
    }
    if (repeat == RepeatMode.one) {
      _completionHandled = false;
      // إعادة المقطع جلسة جديدة: تُحسب من جديد بعد عتبتها
      // (كانت الإعادة لا تُحسب أبدًا رغم سماعها كاملة).
      if (t != null) _beginSession(t);
      player.seek(Duration.zero);
      player.play();
      return;
    }
    next(auto: true);
  }

  Future<void> toggleShuffle() async {
    shuffle = !shuffle;
    if (_queue.isNotEmpty && _orderPos >= 0) {
      final curQ = _order[_orderPos];
      if (shuffle) {
        _buildShuffle(curQ);
      } else {
        _order = List<int>.generate(_queue.length, (i) => i);
        _orderPos = curQ;
      }
    }
    _savePlayModePrefs();
    _notify();
  }

  void cycleRepeat() {
    repeat = RepeatMode.values[(repeat.index + 1) % 3];
    _savePlayModePrefs();
    _notify();
  }

  Future<void> setSpeed(double s) async {
    speed = s.isFinite ? s.clamp(0.5, 2.5).toDouble() : 1.0;
    await player.setSpeed(speed);
    _pushNotification();
    _savePlayModePrefs();
    _notify();
  }

  Future<void> _savePlayModePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('audio_shuffle', shuffle);
    await prefs.setInt('audio_repeat_mode', repeat.index);
    await prefs.setDouble('audio_speed', speed);
  }

  Future<void> pause() async {
    if (player.playing) await player.pause();
  }

  Future<void> stopAndClear() async {
    _playGen++;
    _sourceLoaded = false;
    _endSession();
    cancelSleep();
    await player.stop();
    _queue = <ThalabAudioTrack>[];
    _order = <int>[];
    _orderPos = -1;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    await _hub.invoke<bool>('hideMediaNotification');
    WidgetSnapshotService.pushMusicState();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('last_audio_path');
    await prefs.remove('last_audio_pos_ms');
    _notify();
  }
}
