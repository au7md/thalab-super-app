part of 'voice_recorder_screen.dart';

// جزء من مكتبة voice_recorder_screen.dart، فالدوال دي أعضاء في _VoiceRecorderScreenState
// وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// دورة حياة التسجيل: البدء والإيقاف المؤقت والحفظ والتجاهل، ومعاينة
/// المقطع وتسميته وحذفه، وفصول التسجيل — نقل حرفي من
/// voice_recorder_screen.dart بلا أي تغيير سلوك.
extension _VoiceRecorderFlowPart on _VoiceRecorderScreenState {
  // ------------------------------------------------------------------
  // التسجيل
  // ------------------------------------------------------------------
  Future<void> _startRecording() async {
    if (_isRecording || _recBusy) return;
    _recBusy = true;
    try {
      await _startRecordingInner();
    } finally {
      _recBusy = false;
    }
  }

  Future<void> _startRecordingInner() async {
    if (_previewPlaying) await _preview.pause();
    final granted = await _hub.invoke<bool>('ensureRecordPermission') ?? false;
    if (!granted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.recorderMicPermission),
            action: SnackBarAction(
              label: l10n.recorderSettingsAction,
              onPressed: () => RafiqNotificationsService.instance.nativeAction(
                'openAppSettings',
              ),
            ),
          ),
        );
      return;
    }
    final dir = await getApplicationDocumentsDirectory();
    final recDir = Directory('${dir.path}/voice_recordings');
    if (!await recDir.exists()) await recDir.create(recursive: true);
    // الاسم بدقة ثانية، ولاحقة فريدة عند تصادمه مع موجود فعلًا
    // (AUD-22): ملفات المجلد الخاص (بقاء بعد فشل تصدير) وقائمة
    // التسجيلات المعروضة (المصدَّرة حذف ملفها الخاص بعد التصدير
    // فلا يكفي فحص المجلد وحده).
    final taken = <String>{
      for (final r in _recs) ...<String>[
        r.title,
        AudioStudioUtils.bookmarkKey(r.path),
      ],
    };
    await for (final entity in recDir.list()) {
      if (entity is File) taken.add(AudioStudioUtils.bookmarkKey(entity.path));
    }
    final label = uniqueRecordingLabel(DateTime.now(), taken);
    final path = '${recDir.path}/$label.m4a';
    final q = _VoiceRecorderScreenState._qualities[_qualityIdx];

    try {
      final ok =
          await AudioChannelHub.channel.invokeMethod<bool>(
            'startRecord',
            <String, dynamic>{
              'path': path,
              'title': label,
              'bitrate': q.bitrate,
              'sampleRate': q.sampleRate,
            },
          ) ??
          false;
      if (!ok) {
        _toast(l10n.recorderStartFailed(''));
        return;
      }
      if (!mounted) return;
    } on PlatformException catch (e) {
      _toast(l10n.recorderStartFailed(e.message ?? ''));
      return;
    }

    _rec.markStarted(title: label);
    _waveLevel = waveFloorLevel;
    for (var i = 0; i < _waveBars.length; i++) {
      _waveBars[i] = waveFloorLevel;
    }
    _waveTick.value++;
    setState(() {});
    Haptics.mediumImpact();
    _startLiveTickers();
  }

  /// نبضتان منفصلتان لا تعيدان بناء الشاشة:
  /// عدّاد كل 50ms من ساعة الإيقاف مباشرة (لا ينتظر قناة النظام
  /// فلا يتجمد أبدًا)، وسعة حقيقية كل 90ms بلا تداخل نداءات —
  /// getMaxAmplitude يعيد ذروة ما منذ آخر قراءة، فإيقاع ثابت
  /// يعطي أعمدة صادقة عن كل نافذة صوت.
  void _startLiveTickers() {
    _uiTimer?.cancel();
    _ampTimer?.cancel();
    _uiTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || !_isRecording || _isPaused) return;
      _rec.refreshElapsed();
    });
    _ampTimer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      if (!mounted || !_isRecording || _isPaused || _ampInFlight) return;
      _ampInFlight = true;
      AudioChannelHub.channel
          .invokeMethod<int>('getAmplitude')
          .timeout(const Duration(milliseconds: 500))
          .then((raw) {
            if (!mounted || !_isRecording || _isPaused) return;
            _waveLevel = smoothWaveLevel(
              _waveLevel,
              amplitudeToWaveLevel(raw ?? 0),
            );
            pushWaveLevel(_waveBars, _waveLevel);
            _waveTick.value++;
          })
          .catchError((Object e) {
            // فشل قراءة واحدة لا يجمّد الموجة: تنحسر للأرضية
            // بصدق حتى تعود القراءات، والعدّاد لا يتأثر أصلًا.
            if (!mounted || !_isRecording || _isPaused) return;
            _waveLevel = smoothWaveLevel(_waveLevel, waveFloorLevel);
            pushWaveLevel(_waveBars, _waveLevel);
            _waveTick.value++;
            if (kDebugMode) {
              debugPrint('voice_recorder_screen.dart: getAmplitude: $e');
            }
          })
          .whenComplete(() => _ampInFlight = false);
    });
  }

  void _stopLiveTickers({bool resetElapsed = false}) {
    _uiTimer?.cancel();
    _ampTimer?.cancel();
    _uiTimer = null;
    _ampTimer = null;
    // تصفير العدّاد نفسه ملك المتحكم عند انتهاء التسجيل.
  }

  Future<void> _togglePause() async {
    if (!_isRecording || _recBusy) return;
    _recBusy = true;
    try {
      if (_isPaused) {
        final ok = await _hub.invoke<bool>('resumeRecord') ?? false;
        if (!ok) return;
        _rec.markResumed();
        if (mounted) setState(() {});
      } else {
        final ok = await _hub.invoke<bool>('pauseRecord') ?? false;
        if (!ok) return;
        _rec.markPaused();
        if (mounted) setState(() {});
      }
    } finally {
      _recBusy = false;
    }
    Haptics.selectionClick();
  }

  Future<void> _stopAndSave() async {
    if (!_isRecording || _recBusy) return;
    _recBusy = true;
    try {
      await _stopAndSaveInner();
    } finally {
      _recBusy = false;
    }
  }

  Future<void> _stopAndSaveInner() async {
    _stopLiveTickers();
    String saved = '';
    try {
      saved =
          await AudioChannelHub.channel.invokeMethod<String>('stopRecord') ??
          '';
    } catch (e) {
      if (kDebugMode) {
        debugPrint('voice_recorder_screen.dart: stopRecord failed: $e');
      }
    }
    // الحالة والفصول ينهيهما المتحكم (يحفظ الفصول بنفسه).
    await _rec.markStopped(saved);
    if (!mounted) return;
    setState(() {});
    Haptics.mediumImpact();
    // تمييز النتيجة (AUD-22): فشل التصدير يرجع بالمسار الخاص
    // والتسجيل باقٍ في «تسجيلاتي»، فلا يُعلن نجاح Music كاذبًا.
    _toast(switch (recordingSaveOutcome(saved)) {
      RecordingSaveOutcome.exportedToMusic => l10n.recorderSavedToMusic,
      RecordingSaveOutcome.keptInApp => l10n.recorderSavedInAppOnly,
      RecordingSaveOutcome.failed => l10n.recorderSaveFailed,
    });
    await _loadRecordings();
    if (saved.isNotEmpty) {
      try {
        await MusicController.instance.loadLibrary(silent: true);
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'voice_recorder_screen.dart: loadLibrary after stop failed: $e',
          );
        }
      }
    }
  }

  Future<void> _discard() async {
    if (!_isRecording || _recBusy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recorderCancelTitle),
        content: Text(l10n.recorderCancelBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.recorderKeepRecording),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    _stopLiveTickers(resetElapsed: true);
    await _hub.invoke<bool>('cancelRecord');
    _rec.markCancelled();
    if (!mounted) return;
    setState(() {});
  }

  /// حدث إشعار بعد أن طبّقه المتحكم على الحالة (AUD-06):
  /// هنا التنبيه وتحديث القائمة والمؤقتات فقط.
  void _onRecEvent(String action) {
    if (!mounted) return;
    if (action == 'paused' || action == 'resumed') {
      setState(() {});
    } else if (action.startsWith('stopped:')) {
      final path = action.substring('stopped:'.length);
      _stopLiveTickers(resetElapsed: true);
      setState(() {});
      // نفس تمييز نتيجة الحفظ من الشاشة (AUD-22) عند الإيقاف من
      // الإشعار: باقٍ داخل التطبيق لا يُعلن كأنه في Music.
      _toast(switch (recordingSaveOutcome(path)) {
        RecordingSaveOutcome.exportedToMusic => l10n.recorderSavedCheck,
        RecordingSaveOutcome.keptInApp => l10n.recorderSavedInAppOnly,
        RecordingSaveOutcome.failed => l10n.recorderSaveFailed,
      });
      _loadRecordings();
    } else if (action == 'cancelled' || action == 'synced-idle') {
      _stopLiveTickers(resetElapsed: true);
      setState(() {});
    } else if (action == 'synced-recording') {
      _startLiveTickers();
      setState(() {});
    }
  }

  // ------------------------------------------------------------------
  // عمليات على التسجيلات
  // ------------------------------------------------------------------
  /// تحميل معاينة تسجيل: رابط المحتوى أولًا ثم المسار، كما في
  /// مكتبة الصوتيات — تسجيل عام بعد إعادة تثبيت قد لا يُفتح بمساره.
  Future<void> _loadPreview(_Rec r) async {
    Object? lastError;
    final uris = <Uri>[
      if (r.uri.trim().isNotEmpty && Uri.tryParse(r.uri)?.scheme == 'content')
        Uri.parse(r.uri),
      if (r.path.trim().isNotEmpty) Uri.file(r.path),
    ];
    for (final uri in uris) {
      try {
        await _preview.setAudioSource(AudioSource.uri(uri));
        return;
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? StateError('recording has no playable source');
  }

  Future<void> _togglePreview(_Rec r) async {
    if (_isRecording) return;
    try {
      if (_playingId == r.id) {
        if (_previewPlaying) {
          await _preview.pause();
        } else {
          // AUD-07: مطالبة قبل الصوت فتقف الموسيقى والتلاوة.
          final stillActive = await AudioPlaybackCoordinator.instance.claim(
            AudioPlaybackOwner.recorderPreview,
          );
          if (stillActive && mounted && !_previewPlaying) _preview.play();
        }
        return;
      }
      setState(() => _playingId = r.id);
      await _loadPreview(r);
      // AUD-07: المطالبة بعد نجاح التحميل وقبل الصوت، فلا
      // يزيح تحميل فاشل مشغّلًا جاريًا.
      final stillActive = await AudioPlaybackCoordinator.instance.claim(
        AudioPlaybackOwner.recorderPreview,
      );
      if (stillActive && mounted && _playingId == r.id) _preview.play();
    } catch (e) {
      ErrorLog.instance.record(
        'voice recorder: preview play failed',
        StackTrace.current,
        kind: 'media',
        where: 'music:voice-preview',
        errorType: '${e.runtimeType}',
      );
      _toast(l10n.recorderPlayFailed);
      if (mounted) setState(() => _playingId = null);
    }
  }

  Future<void> _openTrimmer(_Rec r) async {
    if (_previewPlaying) await _preview.pause();
    if (!mounted) return;
    await Navigator.push<bool>(
      context,
      ThalabPageRoute<bool>(
        builder: (_) => AudioTrimmerStudioScreen(
          filePath: r.path,
          fileUri: r.uri,
          initialTitle: _titleOf(r),
        ),
      ),
    );
    if (mounted) await _loadRecordings();
    try {
      await MusicController.instance.loadLibrary(silent: true);
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'voice_recorder_screen.dart: loadLibrary after delete failed: $e',
        );
      }
    }
  }

  Future<void> _share(_Rec r) async {
    // مشاركة بمسار فارغ/محذوف كانت ترمي بصمت من share_plus.
    if (r.path.isEmpty || !File(r.path).existsSync()) {
      _toast(l10n.recorderShareFailed);
      return;
    }
    try {
      await Share.shareXFiles([XFile(r.path)], text: _titleOf(r));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('voice_recorder_screen.dart: share failed: $e');
      }
      _toast(l10n.recorderShareFailed);
    }
  }

  Future<void> _rename(_Rec r) async {
    final ctrl = TextEditingController(text: _titleOf(r));
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recorderRenameTitle),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newName == null) return;
    final clean = cleanRecordingName(newName);
    if (clean.isEmpty) {
      _toast(l10n.recorderNameEmpty);
      return;
    }
    final map = Map<String, String>.from(_titles);
    map[r.id] = clean;
    await AudioStudioUtils.saveCustomTitles(map);
    if (mounted) setState(() => _titles = map);
    _toast(l10n.recorderRenamed);
  }

  Future<void> _delete(_Rec r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recorderDeleteTitle),
        content: Text(l10n.musicDeleteTrackBody(_titleOf(r))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (_playingId == r.id) {
      await _preview.stop();
      _playingId = null;
    }
    var done = false;
    if (r.isPrivate) {
      try {
        await File(r.path).delete();
        done = true;
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'voice_recorder_screen.dart: delete recording file failed: $e',
          );
        }
      }
    } else {
      try {
        final removed = await AudioChannelHub.channel
            .invokeMethod<List<dynamic>>('deleteAudios', <String, dynamic>{
              'ids': <String>[r.id],
              'paths': <String>[r.path],
            });
        done =
            removed != null && removed.map((e) => e.toString()).contains(r.id);
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'voice_recorder_screen.dart: delete device recording failed: $e',
          );
        }
      }
    }
    if (done && !r.isPrivate) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final twin = File(
          '${dir.path}/voice_recordings/${r.path.split('/').last}',
        );
        if (await twin.exists()) await twin.delete();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('voice_recorder_screen.dart: twin delete failed: $e');
        }
      }
    }
    if (done) {
      await AudioStudioUtils.removeBookmarks(r.path);
      // عنوان مخصص يتيم لا يبقى لملف محذوف.
      if (_titles.containsKey(r.id)) {
        final map = Map<String, String>.from(_titles)..remove(r.id);
        await AudioStudioUtils.saveCustomTitles(map);
        if (mounted) setState(() => _titles = map);
      }
    }
    _toast(done ? l10n.recorderDeleted : l10n.recorderDeleteFailed);
    await _loadRecordings();
  }

  List<int> _chaptersOf(_Rec r) =>
      _chapters[AudioStudioUtils.bookmarkKey(r.path)] ?? const <int>[];

  String _chapterTime(int sec) =>
      AudioStudioUtils.clock(sec.toDouble(), hundredths: false);

  /// الانتقال لفصل: يحمّل التسجيل في المعاينة إن لم يكن محمّلًا، ثم
  /// يقفز للفصل ويشغّل — الفصول كانت تُحفظ ولا تُستخدم إلا في القاصّ.
  Future<void> _seekToChapter(_Rec r, int sec) async {
    if (_isRecording) return;
    try {
      if (_playingId != r.id) {
        setState(() => _playingId = r.id);
        await _loadPreview(r);
      }
      await _preview.seek(Duration(seconds: sec));
      // AUD-07: قفز الفصل بدء صوت، مطالبة قبله كالتشغيل.
      final stillActive = await AudioPlaybackCoordinator.instance.claim(
        AudioPlaybackOwner.recorderPreview,
      );
      if (stillActive && mounted && _playingId == r.id) _preview.play();
    } catch (e) {
      ErrorLog.instance.record(
        'voice recorder: preview seek failed',
        StackTrace.current,
        kind: 'media',
        where: 'music:voice-preview-seek',
        errorType: '${e.runtimeType}',
      );
      _toast(l10n.recorderPlayFailed);
      if (mounted) setState(() => _playingId = null);
    }
  }

  /// إضافة فصل عند موضع المعاينة الحالي، حتى بعد انتهاء التسجيل بزمن.
  Future<void> _addChapterHere(_Rec r) async {
    final l10n = AppLocalizations.of(context);
    final sec = _prevPos.value.inSeconds;
    final current = _chaptersOf(r);
    final updated = addChapter(current, sec);
    if (updated.length == current.length) {
      _toast(l10n.recorderChapterExists);
      return;
    }
    await AudioStudioUtils.saveBookmarks(r.path, updated);
    if (!mounted) return;
    setState(() {
      _chapters = <String, List<int>>{
        ..._chapters,
        AudioStudioUtils.bookmarkKey(r.path): updated,
      };
    });
    Haptics.selectionClick();
    _toast(l10n.recorderChapterAdded(_chapterTime(sec)));
  }

  Future<void> _confirmDeleteChapter(_Rec r, int sec) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recorderDeleteChapterTitle),
        content: Text(l10n.recorderDeleteChapterBody(_chapterTime(sec))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final updated = removeChapter(_chaptersOf(r), sec);
    await AudioStudioUtils.saveBookmarks(r.path, updated);
    if (!mounted) return;
    setState(() {
      _chapters = <String, List<int>>{
        ..._chapters,
        AudioStudioUtils.bookmarkKey(r.path): updated,
      };
    });
  }

  void _showInfo(_Rec r) {
    final size = formatRecordingBytes(r.sizeBytes);
    final d = DateTime.fromMillisecondsSinceEpoch(r.dateMs);
    String two(int v) => v.toString().padLeft(2, '0');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _titleOf(r),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 14),
              _infoRow(
                l10n.musicInfoDuration,
                AudioStudioUtils.clock(
                  r.durationSec.toDouble(),
                  hundredths: false,
                ),
              ),
              _infoRow(l10n.musicInfoSize, size),
              _infoRow(
                l10n.recorderInfoDate,
                '${d.year}/${two(d.month)}/${two(d.day)} • ${two(d.hour)}:${two(d.minute)}',
              ),
              _infoRow(l10n.musicInfoLocation, r.path),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(
              k,
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
