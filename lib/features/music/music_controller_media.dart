part of 'music_controller.dart';

/// إشعارات الوسائط وأفعالها — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerMedia on MusicController {
  void _pushNotification() {
    final t = current;
    if (t == null) return;
    // جلسة وسائط واحدة: تشغيل الصوتيات يملكها (فيقف غيرها)،
    // وإيقافها المؤقت لا يخطف إشعار تلاوة جارية ولا يزاحم
    // سماع آية يملك التشغيل (R-06).
    if (player.playing) {
      _hub.claimMedia('music');
    } else if (_hub.mediaOwner == 'recitations' ||
        _hub.mediaOwner == 'radio' ||
        _hub.mediaOwner == 'verse') {
      return;
    }
    _lastMediaPush = DateTime.now();
    _hub.invoke<bool>('updateMediaNotification', <String, dynamic>{
      'title': titleOf(t),
      'subtitle': t.subtitle.trim().isEmpty ? _l10n.appTitle : t.subtitle,
      'artist': t.artist.trim().isEmpty
          ? (t.subtitle.trim().isEmpty ? _l10n.appTitle : t.subtitle)
          : t.artist,
      'album': t.album,
      'path': t.path,
      'uri': t.uri,
      'isPlaying': player.playing,
      'durationMs': duration.value.inMilliseconds,
      'positionMs': position.value.inMilliseconds,
      'speed': speed,
    });
    // إشعار الوسائط يتبع المقطع والتشغيل لحظيًا.
  }

  void _onMediaAction(Map<String, dynamic> m) {
    // أفعال السماعة/القفل لمالك التشغيل وحده؛ تلاوة أو آية
    // جارية تعني ألا تبدأ الصوتيات فوقها من السماعة (R-06).
    if (!playbackMediaActionAllowed(_hub.mediaOwner, 'music')) return;
    final action = m['action']?.toString() ?? '';
    switch (action) {
      case 'play_pause':
        togglePlay();
        break;
      case 'play':
        if (!player.playing) togglePlay();
        break;
      case 'pause':
        pause();
        break;
      case 'stop':
        stopAndClear();
        break;
      case 'rewind':
        seekRelative(-10);
        break;
      case 'fastForward':
        seekRelative(10);
        break;
      case 'next':
        next();
        break;
      case 'prev':
        // SKIP_TO_PREVIOUS من الويدجت/الجلسة: مقطع سابق فعلي
        // حتى منتصف المقطع، لا إعادة من أوله.
        previous(forceTrack: true);
        break;
      case 'seekTo':
        seek(Duration(milliseconds: (m['positionMs'] as num?)?.toInt() ?? 0));
        break;
    }
  }

  /// إلغاء كل استئناف معلّق بعد انقطاع: نقطة واحدة تمر بها
  /// ضغطة الإيقاف ومؤقّت النوم وبدء آية أو تلاوة، فلا يبقى
  /// استئناف وحده يخرج فوق غيره (R-06).
  void _cancelPendingResume() {
    _resumeAfterInterruption = false;
    _resumeGen++;
  }

  /// بدء غير الصوتيات (تلاوة/آية): تقف ويلغى استئنافها
  /// المعلّق ونية تحميلها المعلّقة، فلا يخرج مقطع يُحمَّل
  /// فوق الصوت الجديد بعد اكتمال تحميله.
  Future<void> _pauseForOtherPlayback() async {
    _cancelPendingResume();
    _pendingAutoplayGen = 0;
    if (player.playing) await player.pause();
  }

  /// ربط انقطاع جلسة الصوت وفصل السماعة وملكية التشغيل مرة
  /// واحدة عند التهيئة: المشغّل لا يعالج الانقطاع وحده.
  Future<void> _hookAudioSession() async {
    if (_interruptionSub != null || _audioSessionHooking) return;
    _audioSessionHooking = true;
    try {
      final session = await AudioSession.instance;
      _interruptionSub ??= session.interruptionEventStream.listen(
        (event) => unawaited(_onInterruption(event)),
      );
      _noisySub ??= session.becomingNoisyEventStream.listen(
        (_) => unawaited(_onBecomingNoisy()),
      );
    } catch (e) {
      // غياب الجلسة (اختبار/منصة أخرى): لا استئناف وهمي
      // يُخترع، والإيقاف اليدوي وملكية التشغيل يعملان كما هما.
      ErrorLog.instance.record(
        'music: audio session unavailable',
        StackTrace.current,
        kind: 'media',
        where: 'music:audio-session',
        errorType: '${e.runtimeType}',
      );
    } finally {
      _audioSessionHooking = false;
    }
  }

  Future<void> _onInterruption(AudioInterruptionEvent event) async {
    final kind = switch (event.type) {
      AudioInterruptionType.pause => PlaybackInterruptionKind.pause,
      AudioInterruptionType.duck => PlaybackInterruptionKind.duck,
      AudioInterruptionType.unknown => PlaybackInterruptionKind.unknown,
    };
    final owner = _hub.mediaOwner;
    final decision = musicInterruptionAction(
      begin: event.begin,
      kind: kind,
      playingOrPending: player.playing || _pendingAutoplayGen != 0,
      resumePending: _resumeAfterInterruption,
      otherOwnsPlayback: owner != null && owner != 'music',
    );
    switch (decision) {
      case MusicInterruptionAction.none:
        return;
      case MusicInterruptionAction.cancelPending:
        _cancelPendingResume();
        _notify();
      case MusicInterruptionAction.pauseNoResume:
        _cancelPendingResume();
        _pendingAutoplayGen = 0;
        if (player.playing) await player.pause();
        _pushNotification();
        _notify();
      case MusicInterruptionAction.pauseResumeLater:
        // العلم يُكتب متزامنًا قبل أي انتظار: انتهاء انقطاع
        // سريع يراه فيستأنف، وإلغاء أثناء الانتظار يبطله.
        _resumeAfterInterruption = true;
        _pendingAutoplayGen = 0;
        if (player.playing) await player.pause();
        _pushNotification();
        _notify();
      case MusicInterruptionAction.resume:
        _resumeAfterInterruption = false;
        final resumeGen = _resumeGen;
        // ملك غيرها التشغيل أثناء الانتظار ولم يصل إلغاؤه
        // بعد: لا استئناف فوق آية أو تلاوة (R-06).
        final ownerNow = _hub.mediaOwner;
        if (resumeGen != _resumeGen ||
            (ownerNow != null && ownerNow != 'music')) {
          return;
        }
        if (current == null) {
          _notify();
          return;
        }
        if (!_sourceLoaded) {
          // الانقطاع كان أثناء تحميل المقطع: نية التشغيل
          // تعود للتحميل الجاري فيبدأ عند جاهزيته لا يضيع.
          if (_loadingGen != 0 && _loadingGen == _playGen) {
            _pendingAutoplayGen = _loadingGen;
          }
          _notify();
          return;
        }
        await player.play();
        _pushNotification();
        _notify();
    }
  }

  /// فصل السماعة: إيقاف بلا استئناف وحده على مكبّر الصوت،
  /// ويلغي أي استئناف معلّق كما كان الافتراضي يوقف فقط.
  Future<void> _onBecomingNoisy() async {
    if (!player.playing && !_resumeAfterInterruption) return;
    _cancelPendingResume();
    _pendingAutoplayGen = 0;
    if (player.playing) await player.pause();
    _pushNotification();
    _notify();
  }
}
