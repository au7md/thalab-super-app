part of 'music_controller.dart';

/// التشغيل والتنقّل والوضع — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerPlayback on MusicController {
  Future<void> playList(
    List<ThalabAudioTrack> list,
    int index, {
    bool forceShuffle = false,
    bool exactOrder = false,
    Duration? startAt,
  }) async {
    if (list.isEmpty) return;
    // ربط المشغّل/القناة فورًا حتى لو جاءت أول ضغطة قبل دخول قسم
    // الصوتيات (ويدجت/إشعار): بلا ربط لا تتحدث حالة playing ولا
    // يُعالج اكتمال المقطع. التهيئة نفسها لا تُنتظر هنا حتى لا
    // تتأخر أول ضغطة بمسح المكتبة، واستعادة آخر جلسة محروسة
    // بالجيل فلا تدهس تشغيل المستخدم.
    unawaited(init().catchError(_onInitFromPlayError));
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
    await playList(
      list,
      math.Random().nextInt(list.length),
      forceShuffle: true,
    );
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
  Future<void> _loadTrackSource(
    ThalabAudioTrack t, {
    Duration? initialPosition,
    required int gen,
  }) async {
    Object? lastError;
    for (final uri in trackLoadUris(t)) {
      try {
        // موضع الاستئناف يصل مع التحميل نفسه بدل seek منفصل بعده:
        // رحلة قناة أقل قبل أول صوت، ولا ومضة من بداية المقطع.
        await player.setAudioSource(
          AudioSource.uri(uri),
          initialPosition: initialPosition,
        );
        return;
      } catch (e) {
        // تحميل تجاوزه تحميل أحدث (أول ضغطة أثناء استعادة
        // الجلسة مثلًا): لا تجربة رابط بديل، وإلا أجهضنا
        // التحميل الأحدث نفسه وتبادل الطرفان الإجهاض حتى
        // تأخر أول صوت بتحميلات زائدة (حكم التجريبي 61).
        if (e is PlayerInterruptedException || gen != _playGen) rethrow;
        lastError = e;
      }
    }
    throw lastError ?? StateError('track has no playable source');
  }

  Future<void> _playOrderPos(
    int pos, {
    bool autoplay = true,
    Duration? startAt,
    int skipBudget = 5,
  }) async {
    if (pos < 0 || pos >= _order.length) return;
    if (autoplay) {
      // بدء صريح أو تالٍ تلقائي: نية قبل أول صوت توقف آية
      // أو تلاوة جارية، ونية أحدث تلغي استئناف انقطاع معلّقًا.
      _cancelPendingResume();
      _hub.announcePlayback('music');
    }
    _orderPos = pos;
    final gen = ++_playGen;
    final t = _queue[_order[pos]];
    _completionHandled = false;
    _sourceLoaded = false;
    _loadingGen = gen;
    _pendingAutoplayGen = autoplay ? gen : 0;
    loadingSource.value = true;
    final resumeAt = startAt ?? _resumePositionFor(t);
    position.value = resumeAt ?? Duration.zero;
    duration.value = Duration(seconds: t.durationSeconds);
    _notify();
    // AUD-07: مطالبة المنسق قبل أول صوت (والتشغيل المبكر
    // نفسه) فتقف التلاوة والقاصّ والمعاينة. إزاحة أثناء
    // المطالبة أو إلغاء النية أثناءها يلغي التشغيل وحده
    // ويكمل التحميل موقوفًا كما في ضغطة أثناء التحميل.
    var wantPlay = autoplay;
    if (autoplay) {
      final stillActive = await AudioPlaybackCoordinator.instance.claim(
        AudioPlaybackOwner.music,
      );
      if (gen != _playGen) return;
      wantPlay = stillActive && _pendingAutoplayGen == gen;
      if (!wantPlay) _pendingAutoplayGen = 0;
    }
    // تشغيل مبكر (playWhenReady): نية التشغيل تُرسل مع التحميل
    // فيتداخل تفعيل جلسة الصوت مع التحضير بدل انتظاره، بشرط
    // ألا تختلف السرعة/الحجم عن المطلوب حتى لا يُسمَع لحظة
    // بسرعة غير مطلوبة؛ عند اختلافهما يبقى المسار بعد الجاهزية.
    final targetSpeed = speed.clamp(0.5, 2.5).toDouble();
    final canEarlyPlay =
        wantPlay && player.speed == targetSpeed && player.volume == _fadeVol;
    try {
      final loadFuture = _loadTrackSource(
        t,
        initialPosition: resumeAt,
        gen: gen,
      );
      if (canEarlyPlay) {
        unawaited(player.play().catchError(_onEarlyPlayError));
      }
      await loadFuture;
      if (gen != _playGen) return;
      _sourceLoaded = true;
      // السرعة/الصوت بالتوازي وفقط عند اختلافهما عن حال المشغّل:
      // كانت ثلاث رحلات متسلسلة (سرعة ثم صوت ثم seek) تؤخر أول
      // صوت بعد اكتمال التحميل نفسه.
      await Future.wait<void>(<Future<void>>[
        if (player.speed != targetSpeed) player.setSpeed(targetSpeed),
        if (player.volume != _fadeVol) player.setVolume(_fadeVol),
      ]);
      if (gen != _playGen) return;
      if (resumeAt != null) {
        _say(_l10n.musicResumeFrom(fmtDurationShort(resumeAt)));
      }
      // نية التشغيل قد تكون أُلغيت بضغطة أثناء التحميل (togglePlay
      // يقلبها بدل إعادة التحميل)؛ عندها يبقى المقطع محمّلًا موقوفًا
      // ولو بدأ التشغيل المبكر فعلًا نوقفه فورًا.
      if (autoplay && _pendingAutoplayGen == gen) {
        if (!player.playing) player.play();
      } else if (autoplay && player.playing) {
        await player.pause();
      }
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
      if (autoplay &&
          _pendingAutoplayGen == gen &&
          skipBudget > 0 &&
          nextPos >= 0 &&
          nextPos != pos) {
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
      } catch (e) {
        ErrorLog.instance.record(
          'music: player stop failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:player-stop',
          errorType: '${e.runtimeType}',
        );
      }
      position.value = Duration.zero;
      playing.value = false;
      _pushNotification();
      _notify();
      final pathExists = t.path.isNotEmpty && await File(t.path).exists();
      _say(switch (classifyTrackLoadFailure(t, pathExists: pathExists)) {
        TrackLoadFailureKind.missing => _l10n.musicPlayFailedMissingTitle(
          titleOf(t),
        ),
        TrackLoadFailureKind.unsupported =>
          _l10n.musicPlayFailedUnsupportedTitle(titleOf(t)),
      });
    } finally {
      // تحميل أحدث (تخطٍّ/تبديل) يملك المؤشر الآن؛ لا نطفئه عنه.
      if (_loadingGen == gen) {
        _loadingGen = 0;
        _pendingAutoplayGen = 0;
        loadingSource.value = false;
        _notify();
      }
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
    if (_loadingGen != 0 && _loadingGen == _playGen) {
      // المقطع الحالي يُحمَّل الآن (أول ضغطة لم يخرج صوتها بعد):
      // نقلب نية التشغيل فقط. قبل كده كانت الضغطة الثانية تعيد
      // _playOrderPos من الصفر فتُبطل التحميل الجاري، وكل ضغطة
      // إضافية تؤجل الصوت أكثر — «لا يعمل أول مرة ويحتاج ضغطات».
      if (_pendingAutoplayGen == _playGen) {
        _pendingAutoplayGen = 0;
        _cancelPendingResume();
        await player.pause();
      } else {
        _cancelPendingResume();
        _hub.announcePlayback('music');
        _pendingAutoplayGen = _playGen;
        // AUD-07: مطالبة قبل playWhenReady، وإزاحة أو ضغطة
        // إلغاء أثناءها (تمسح النية) تمنع التشغيل فوق الأحدث.
        final stillActive = await AudioPlaybackCoordinator.instance.claim(
          AudioPlaybackOwner.music,
        );
        if (stillActive && _pendingAutoplayGen == _playGen) {
          // المصدر الجديد عُيّن فعلًا والتحميل جارٍ: play هنا تضع
          // playWhenReady فيبدأ الصوت لحظة الجاهزية بلا انتظارنا.
          player.play();
        }
      }
      _notify();
      return;
    }
    if (player.playing) {
      _cancelPendingResume();
      await player.pause();
    } else if (!_sourceLoaded) {
      // لا مصدر محمّل (فشل سابق/استعادة فاشلة): إعادة تحميل
      // المقطع الحالي بمحاولاته كاملة بدل play على مصدر فارغ
      // أو سابق لا يطابق المعروض.
      await _playOrderPos(_orderPos);
    } else {
      // AUD-07: استئناف محمّل مطالبة كاملة قبل الصوت.
      final stillActive = await AudioPlaybackCoordinator.instance.claim(
        AudioPlaybackOwner.music,
      );
      if (!stillActive || player.playing) return;
      if (player.processingState == ProcessingState.completed) {
        _completionHandled = false;
        await player.seek(Duration.zero);
        final t = current;
        if (t != null) _beginSession(t);
      }
      _cancelPendingResume();
      _hub.announcePlayback('music');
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
        _cancelPendingResume();
        await player.pause();
        await player.seek(Duration.zero);
        return;
      }
    }
    await _playOrderPos(np);
  }

  /// [forceTrack] لزر الويدجت وجلسة الوسائط: مقطع سابق فعلي
  /// حتى منتصف المقطع، لا إعادة من أوله ولا رجوع وقت. زر
  /// الشاشة يبقى بسلوكه المعتاد (إعادة بعد ٣ ثوانٍ).
  Future<void> previous({bool forceTrack = false}) async {
    if (_order.isEmpty) return;
    if (!forceTrack && position.value.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    var pp = _orderPos - 1;
    if (pp < 0) {
      if (repeat == RepeatMode.all || forceTrack) {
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
        _updateLongShelfItem(
          shelfItem.copyWith(
            positionSeconds: t.durationSeconds,
            lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }
    }
    if (sleepAtTrackEnd) {
      cancelSleep();
      _cancelPendingResume();
      player.pause();
      player.seek(Duration.zero);
      _say(_l10n.musicSleepTrackEndStopped);
      return;
    }
    // AUD-07: اكتمال معلّق وصل بعد إزاحة الموسيقى بمشغّل
    // أحدث لا يرجع بتكرار/التالي فوقه؛ الاستمرار يرث
    // مطالبة الموسيقى وحدها.
    final activeOwner = AudioPlaybackCoordinator.instance.activeOwner;
    if (activeOwner != null && activeOwner != AudioPlaybackOwner.music) {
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

  /// بدء مباشر بلا تحميل مصدر (تشغيل مؤقّت النوم التلقائي):
  /// مطالبة المنسق أولًا كأي بدء (AUD-07).
  Future<void> _claimThenPlay() async {
    final stillActive = await AudioPlaybackCoordinator.instance.claim(
      AudioPlaybackOwner.music,
    );
    if (stillActive && !player.playing) player.play();
  }

  /// إيقاف لبدء غيرها أو بيد المستخدم (وموقف المنسق عند
  /// إزاحة الموسيقى AUD-07): يلغي الاستئناف المعلّق ونية
  /// تحميل معلّقة معًا، فلا يرجع الصوت وحده فوق آية أو
  /// تلاوة أو قاصّ بعد أذان أو مكالمة أو اكتمال تحميل.
  Future<void> pause() async {
    _cancelPendingResume();
    _pendingAutoplayGen = 0;
    if (player.playing) await player.pause();
  }

  Future<void> stopAndClear() async {
    _cancelPendingResume();
    _playGen++;
    _loadingGen = 0;
    _pendingAutoplayGen = 0;
    loadingSource.value = false;
    _sourceLoaded = false;
    _endSession();
    cancelSleep();
    await player.stop();
    _queue = <ThalabAudioTrack>[];
    _order = <int>[];
    _orderPos = -1;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    // بفحص مالك: لا يقتل إشعار تلاوة جارية، ويحرر ملكية الموسيقى.
    await _hub.hideMediaNotification('music');
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('last_audio_path');
    await prefs.remove('last_audio_pos_ms');
    _notify();
  }

  void _onInitFromPlayError(Object e) =>
      ErrorLog.recordSwallowed(e, where: 'music:init-from-play');

  void _onEarlyPlayError(Object e) =>
      ErrorLog.recordSwallowed(e, where: 'music:early-play');
}
