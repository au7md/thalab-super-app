part of 'music_controller.dart';

/// المكتبة والتحميل وكلمات الأغاني — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerLibrary on MusicController {
  String titleOf(ThalabAudioTrack t) => customTitles[t.id] ?? t.title;

  Future<void> init() {
    if (_inited) return Future<void>.value();
    return _initFuture ??= () async {
      try {
        _hub.init();
        _hub.mediaActions.listen(_onMediaAction);
        _bindPlayer();
        await _loadPrefs();
        await loadLibrary(restoreLast: true);
        _inited = true;
      } catch (e) {
        ErrorLog.instance.record(
          'music: controller init failed',
          StackTrace.current,
          kind: 'media',
          where: 'music:init',
          errorType: '${e.runtimeType}',
        );
        _initFuture = null;
        rethrow;
      }
    }();
  }

  void _bindPlayer() {
    if (_bound) return;
    _bound = true;
    player.playerStateStream.listen((st) {
      playing.value = st.playing;
      if (st.processingState == ProcessingState.completed) {
        _onCompleted();
      }
      if (!st.playing) {
        _persistPosition();
        _flushSessionSeconds(save: true);
      }
      _pushNotification();
      _notify();
    });
    player.positionStream.listen((p) {
      position.value = p;
      if (_session.onPosition(p, playing: player.playing)) {
        final t = current;
        if (t != null && t.id == _session.trackId) _countPlay(t);
      }
      if (p.inSeconds != _lastPersistSec && p.inSeconds % 5 == 0) {
        _lastPersistSec = p.inSeconds;
        _persistPosition();
      }
    });
    player.durationStream.listen((d) {
      if (d != null) {
        duration.value = d;
        _pushNotification();
      }
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    // قيمة مخزّنة بنوع خاطئ (نسخة مشوّهة/محرّرة يدويًا) ترمي عند
    // القراءة المكتوبة النوع — تُعامل كغيابها ولا تُسقط القسم.
    List<String> stringList(String key) {
      try {
        return prefs.getStringList(key) ?? <String>[];
      } catch (e) {
        ErrorLog.instance.record(
          'music: prefs list read failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:prefs-list',
          errorType: '${e.runtimeType}',
        );
        return <String>[];
      }
    }

    String? stringOrNull(String key) {
      try {
        return prefs.getString(key);
      } catch (e) {
        ErrorLog.instance.record(
          'music: prefs string read failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:prefs-string',
          errorType: '${e.runtimeType}',
        );
        return null;
      }
    }

    favorites = stringList('audio_favorite_ids').toSet();
    recentIds = stringList('audio_recent_ids');
    // إن بدأ المستخدم التشغيل قبل اكتمال التهيئة، وضع التشغيل الذي
    // اختاره بضغطته (خلط/سرعة) لا تدهسه قراءة تفضيلات متأخرة.
    if (_playGen == 0 && current == null) {
      try {
        shuffle = prefs.getBool('audio_shuffle') ?? false;
      } catch (e) {
        ErrorLog.instance.record(
          'music: prefs shuffle read failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:prefs-shuffle',
          errorType: '${e.runtimeType}',
        );
        shuffle = false;
      }
      try {
        repeat = RepeatMode
            .values[(prefs.getInt('audio_repeat_mode') ?? 0).clamp(0, 2)];
      } catch (e) {
        ErrorLog.instance.record(
          'music: prefs repeat read failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:prefs-repeat',
          errorType: '${e.runtimeType}',
        );
        repeat = RepeatMode.off;
      }
      try {
        final rawSpeed = prefs.getDouble('audio_speed') ?? 1.0;
        speed = rawSpeed.isFinite ? rawSpeed.clamp(0.5, 2.5).toDouble() : 1.0;
      } catch (e) {
        ErrorLog.instance.record(
          'music: prefs speed read failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:prefs-speed',
          errorType: '${e.runtimeType}',
        );
        speed = 1.0;
      }
    }

    // فكّ متسامح: قيمة مشوّهة (نسخة معدّلة/قديمة) تُتخطى بدل ما
    // توقّع تهيئة القسم كله بـcast فاشل.
    playlists = decodePlaylists(stringOrNull('audio_custom_playlists'));
    customTitles = decodeIdTitles(stringOrNull('audio_custom_titles'));
    playCounts = decodeIdCounts(stringOrNull('audio_play_counts'));
    _resume
      ..clear()
      ..addAll(decodeIdCounts(stringOrNull('audio_resume_positions')));
    listeningStats = decodeListeningStats(stringOrNull(listeningStatsPrefsKey));
    radioStations = decodeLibraryRadioStations(
      stringOrNull(libraryRadioStationsPrefsKey),
    );
    longShelf = decodeLongShelf(stringOrNull(longShelfPrefsKey));
    lyrics = decodeLyricsStore(stringOrNull(lyricsPrefsKey));
    eqSettings = decodeEqSettings(stringOrNull(eqPrefsKey));
    _hookEqRestore();
  }

  TrackLyrics? lyricsOf(ThalabAudioTrack t) => lyrics[t.id];

  bool hasLyrics(String trackId) => lyrics.containsKey(trackId);

  Future<void> _saveLyrics() async {
    final prefs = await SharedPreferences.getInstance();
    if (lyrics.isEmpty) {
      await prefs.remove(lyricsPrefsKey);
    } else {
      await prefs.setString(lyricsPrefsKey, encodeLyricsStore(lyrics));
    }
  }

  Future<String?> setLyrics(
    ThalabAudioTrack t,
    String text, {
    String sourceName = '',
  }) async {
    final error = validateLyricsText(text);
    if (error != null) return error;
    lyrics[t.id] = TrackLyrics(
      text: text.trim(),
      sourceName: sourceName,
      updatedMs: DateTime.now().millisecondsSinceEpoch,
    );
    _notify();
    await _saveLyrics();
    return null;
  }

  Future<void> removeLyrics(ThalabAudioTrack t) async {
    if (lyrics.remove(t.id) == null) return;
    _notify();
    await _saveLyrics();
  }

  Future<void> loadLibrary({
    bool restoreLast = false,
    bool silent = false,
  }) async {
    if (!silent) {
      isLoading = true;
      _notify();
    }
    var granted = true;
    try {
      final has = await _hub.invoke<bool>('hasAudioPermission');
      if (has == false) {
        granted = await _hub.invoke<bool>('requestAudioPermission') ?? false;
      }
    } catch (e) {
      debugPrint('music_controller.dart: requestAudioPermission failed: $e');
    }
    permissionDenied = !granted;

    final collected = <ThalabAudioTrack>[];
    final seenPaths = <String>{};
    final deviceRecNames = <String>{};

    if (granted) {
      try {
        final raw = await AudioChannelHub.channel.invokeMethod<List<dynamic>>(
          'getDeviceAudios',
        );
        for (final item in raw ?? <dynamic>[]) {
          if (item is! Map) continue;
          final path = item['path']?.toString() ?? '';
          final uri = item['uri']?.toString() ?? '';
          // مقطع بلا مسار خام لكن برابط محتوى صالح يُشغَّل بالرابط؛
          // إسقاطه كان يخفي صوتيات موجودة فعلًا في مكتبة الجهاز.
          final dedupeKey = uri.isNotEmpty ? uri : path;
          if (dedupeKey.isEmpty || !seenPaths.add(dedupeKey)) continue;
          final folder =
              item['folder']?.toString() ?? _l10n.musicFolderAudioFiles;
          final isRec = folder == 'Thalab Recordings';
          if (isRec) deviceRecNames.add(AudioStudioUtils.bookmarkKey(path));
          // الفنان/الألبوم من وسوم الملف نفسه؛ التسجيلات بلا وسوم صادقة.
          final artist = isRec ? '' : sanitizeAudioMeta(item['artist']);
          final album = isRec ? '' : sanitizeAudioMeta(item['album']);
          collected.add(
            ThalabAudioTrack(
              id: item['id']?.toString() ?? path,
              title: cleanAudioTitle(
                item['title']?.toString() ?? _l10n.musicFallbackTrackTitle,
              ),
              subtitle: isRec
                  ? _l10n.musicRecordingsSubtitle
                  : (artist.isEmpty ? folder : artist),
              folder: folder,
              path: path,
              uri: uri,
              durationSeconds: (item['durationSec'] as num?)?.toInt() ?? 0,
              dateAdded: ((item['dateAdded'] as num?)?.toInt() ?? 0) * 1000,
              sourceType: isRec ? 'recording' : 'device',
              sizeBytes: (item['size'] as num?)?.toInt() ?? 0,
              artist: artist,
              album: album,
            ),
          );
        }
      } catch (e) {
        ErrorLog.instance.record(
          'music: library item restore failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:library-restore-item',
          errorType: '${e.runtimeType}',
        );
      }
    }

    try {
      final dir = await getApplicationDocumentsDirectory();
      // تسجيلات قديمة داخل التطبيق فقط (بدون نسخة عامة)
      final recDir = Directory('${dir.path}/voice_recordings');
      if (await recDir.exists()) {
        for (final f in recDir.listSync().whereType<File>()) {
          if (!seenPaths.add(f.path)) continue;
          final key = AudioStudioUtils.bookmarkKey(f.path);
          if (deviceRecNames.contains(key)) continue;
          final st = f.statSync();
          collected.add(
            ThalabAudioTrack(
              id: f.path,
              title: key,
              subtitle: _l10n.musicRecordingsSubtitle,
              folder: 'Thalab Recordings',
              path: f.path,
              durationSeconds: 0,
              dateAdded: st.modified.millisecondsSinceEpoch,
              sourceType: 'recording',
              sizeBytes: st.size,
            ),
          );
        }
      }
      // مقاطع صوت مستخرجة من الفيديو (من المعرض)
      final extDir = Directory('${dir.path}/extracted_audios');
      if (await extDir.exists()) {
        for (final f in extDir.listSync().whereType<File>()) {
          if (!seenPaths.add(f.path)) continue;
          final st = f.statSync();
          collected.add(
            ThalabAudioTrack(
              id: f.path,
              title: AudioStudioUtils.bookmarkKey(f.path),
              subtitle: _l10n.musicExtractedSubtitle,
              folder: 'Thalab Extracted',
              path: f.path,
              durationSeconds: 0,
              dateAdded: st.modified.millisecondsSinceEpoch,
              sourceType: 'extracted',
              sizeBytes: st.size,
            ),
          );
        }
      }
    } catch (e) {
      // فشل مسح مجلد: مكتبة ناقصة في العرض، والمستخدم مش هيعرف.
      ErrorLog.instance.record(
        'music library scan failed',
        StackTrace.current,
        kind: 'media',
        where: 'music:library-scan',
        errorType: '${e.runtimeType}',
      );
    }

    collected.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
    tracks = collected;
    // لا تنظيف تلقائي لإحصاء مقاطع غائبة عن هذه القراءة: غياب مؤقت
    // (بطاقة ذاكرة غير مركّبة/إذن جزئي) ليس حذفًا، ومسح الإحصاء
    // عندها فقدان بيانات. العرض يجمع فوق مكتبة اليوم فقط، والحذف
    // الصريح من التطبيق يطهّر إحصاء المحذوف فورًا.
    isLoading = false;
    _notify();

    if (restoreLast && current == null) {
      await _restoreLastSession();
    }
  }

  Future<void> _restoreLastSession() async {
    // الاستعادة سباق مع أول ضغطة للمستخدم: مسح المكتبة قد ينتهي
    // بعد أن ضغط مقطعًا وبدأ تحميله، فكانت الاستعادة تدهس الطابور
    // والمصدر بمقطع الجلسة السابقة موقوفًا — أول ضغطة «لا تعمل»
    // ولا يبدأ الصوت إلا بضغطة أخرى بعد انتهاء الاستعادة. الجيل
    // هنا يجعل أي تشغيل من المستخدم يُبطل الاستعادة فورًا.
    final genAtStart = _playGen;
    var gen = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_playGen != genAtStart || current != null) return;
      final lastPath = prefs.getString('last_audio_path');
      final lastPos = prefs.getInt('last_audio_pos_ms') ?? 0;
      if (lastPath == null || lastPath.isEmpty || tracks.isEmpty) return;
      final idx = tracks.indexWhere((t) => t.path == lastPath);
      if (idx < 0) return;
      gen = ++_playGen;
      _queue = List<ThalabAudioTrack>.from(tracks);
      _order = List<int>.generate(_queue.length, (i) => i);
      _orderPos = idx;
      _completionHandled = false;
      _sourceLoaded = false;
      _loadingGen = gen;
      _pendingAutoplayGen = 0;
      loadingSource.value = true;
      duration.value = Duration(seconds: _queue[idx].durationSeconds);
      final durMs = _queue[idx].durationSeconds * 1000;
      final resumeAt = (lastPos > 0 && (durMs <= 0 || lastPos < durMs - 10000))
          ? Duration(milliseconds: lastPos)
          : null;
      position.value = resumeAt ?? Duration.zero;
      _beginSession(_queue[idx]);
      _notify();
      await _loadTrackSource(_queue[idx], initialPosition: resumeAt, gen: gen);
      if (gen != _playGen) return;
      _sourceLoaded = true;
      final targetSpeed = speed.clamp(0.5, 2.5).toDouble();
      if (player.speed != targetSpeed) await player.setSpeed(targetSpeed);
      if (gen != _playGen) return;
      // ضغطة تشغيل أثناء تحميل الاستعادة وضعت نيتها في
      // _pendingAutoplayGen (وplayWhenReady)؛ نؤكدها هنا لو فاتتها.
      if (_pendingAutoplayGen == gen && !player.playing) player.play();
      _pushNotification();
    } catch (e) {
      if (gen != 0 && gen == _playGen) _sourceLoaded = false;
      debugPrint('music_controller.dart: restore playback state failed: $e');
    } finally {
      if (gen != 0 && _loadingGen == gen) {
        _loadingGen = 0;
        _pendingAutoplayGen = 0;
        loadingSource.value = false;
        _notify();
      }
    }
  }
}
