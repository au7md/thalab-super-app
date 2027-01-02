part of 'media_viewer_screen.dart';

class _ProVideoStudioScreen extends StatefulWidget {
  final File videoFile;
  const _ProVideoStudioScreen({required this.videoFile});

  @override
  State<_ProVideoStudioScreen> createState() => _ProVideoStudioScreenState();
}

class _ProVideoStudioScreenState extends State<_ProVideoStudioScreen>
    with WidgetsBindingObserver {
  late VideoPlayerController _controller;
  bool _controllerCreated = false;
  bool _ready = false;
  bool _initFailed = false;
  int _studioTab = 0;
  double _startSec = 0.0;
  double _endSec = 10.0;
  double _totalSec = 10.0;

  Rect _videoCropRect = const Rect.fromLTWH(0, 0, 1, 1);
  int _aspectIdx = 0;
  int _quarter = 0; // تدوير 90° مع عقارب الساعة (0..3)
  bool _flipVideoH = false;

  bool _exporting = false;
  bool _userPaused = false;

  /// معاينة الاستوديو كمشغل المعرض: مغادرة التطبيق توقفها
  /// فورًا ولا استئناف عند العودة إلا بضغطة تشغيل.
  final VideoBackgroundPauseGate _lifecycleGate = VideoBackgroundPauseGate();
  DateTime _lastTrimSeek = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _trimSeekTimer;
  bool _cancelRequested = false;
  // مرحلة الحفظ الفعلي بعد المعالجة: الإلغاء فيها لا يمنع شيئًا،
  // فيُعطّل زرّه بدل وهم المستخدم أنه ألغى ثم يُحفظ الفيديو.
  bool _saving = false;
  bool _loopSeeking = false;
  double _progress = 0;
  String _exportLabel = '';

  static const _videoEditChannel = MethodChannel(
    'com.au7md.thalab_app/video_edit',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null) _lifecycleGate.onLifecycle(lifecycle);
    _videoEditChannel.setMethodCallHandler((call) async {
      if (call.method == 'progress' && mounted && call.arguments is num) {
        setState(
          () => _progress = VideoStudioLogic.monotonicProgress(
            _progress,
            call.arguments as num,
          ),
        );
      }
    });
    _init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive/paused/hidden/detached: إيقاف فوري للمعاينة،
    // وresumed لا تستأنفها؛ التشغيل بضغطة المستخدم فقط.
    if (_lifecycleGate.onLifecycle(state) && _controllerCreated) {
      _controller.pause();
    }
  }

  Future<void> _retryInit() async {
    _lifecycleGate.onExplicitUserPlay();
    if (_controllerCreated) {
      await _controller.dispose();
      _controllerCreated = false;
    }
    if (!mounted) return;
    setState(() {
      _initFailed = false;
      _ready = false;
    });
    await _init();
  }

  Future<void> _init() async {
    try {
      _controller = VideoPlayerController.file(widget.videoFile);
      _controllerCreated = true;
      await _controller.initialize();
    } catch (e) {
      debugPrint('studio init: $e');
      if (mounted) setState(() => _initFailed = true);
      return;
    }
    if (!mounted) {
      // يتيم: أُغلق الاستوديو أثناء التهيئة فلا تشغيل ولا تسريب.
      await _controller.dispose();
      _controllerCreated = false;
      return;
    }
    final secs = _controller.value.duration.inMilliseconds / 1000.0;
    if (!secs.isFinite || secs <= 0) {
      // مدة غير معروفة: لا نخترع مدة وهمية يقصّ على أساسها المستخدم.
      debugPrint('studio init: unknown duration');
      if (mounted) setState(() => _initFailed = true);
      return;
    }
    _controller.addListener(() {
      if (!mounted) return;
      final cur = _controller.value.position.inMilliseconds / 1000.0;
      if (cur < _endSec) _loopSeeking = false;
      // حارس ضد تكرار seek في كل نبضة حتى يهبط الموضع فعلًا.
      if (_controller.value.isPlaying && cur >= _endSec && !_loopSeeking) {
        _loopSeeking = true;
        _controller.seekTo(Duration(milliseconds: (_startSec * 1000).round()));
      }
      // لا setState هنا: نبضة الموضع كل 100ms كانت تعيد بناء
      // الشاشة كلها، والمعروض منها (ساعة/أيقونة/رأس تشغيل/دوّارة
      // تخزين) معزول بـValueListenableBuilder على المتحكم (GEN-18).
    });
    setState(() {
      _totalSec = secs;
      _endSec = secs;
      _ready = true;
    });
    // التشغيل بعد الإسناد والجاهزية فقط، ولا تشغيل تلقائي إن
    // اكتملت التهيئة والتطبيق في الخلفية أو بعد عودته منها.
    if (!_userPaused && _lifecycleGate.allowsAutoPlay) {
      await _controller.play();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _trimSeekTimer?.cancel();
    if (_exporting) {
      // لا نترك تصديرًا يتيمًا يكمل ويحفظ بعد إغلاق الشاشة.
      _videoEditChannel.invokeMethod('cancel').catchError((Object e) {
        ErrorLog.recordSwallowed(e, where: 'media:video-export-cancel');
        return null;
      });
    }
    _videoEditChannel.setMethodCallHandler(null);
    if (_controllerCreated) _controller.dispose();
    super.dispose();
  }

  String _fmtSec(double s) => VideoStudioLogic.formatClock(s);

  // ───── هندسة الإطار ─────
  double get _srcAspect {
    final a = _controller.value.aspectRatio;
    return a == 0 ? 16 / 9 : a;
  }

  /// نسبة الإطار بعد التدوير (عرض/ارتفاع)
  double get _frameAspect => _quarter.isOdd ? 1 / _srcAspect : _srcAspect;

  /// النسبة المطلوبة بالبكسل الحقيقي (null = حر)
  double? get _pxRatio {
    switch (_aspectIdx) {
      case 1:
        return _frameAspect;
      case 2:
        return 1.0;
      case 3:
        return 4 / 3;
      case 4:
        return 3 / 4;
      case 5:
        return 16 / 9;
      case 6:
        return 9 / 16;
      default:
        return null;
    }
  }

  /// النسبة بالإحداثيات المقيسة (0..1) التي يعمل بها إطار القص
  double? get _normRatio {
    final r = _pxRatio;
    return r == null ? null : r / _frameAspect;
  }

  void _applyAspect(int idx) {
    setState(() {
      _aspectIdx = idx;
      // «حر» يبقي إطار المستخدم كما هو لا يعيده للكامل.
      if (idx != 0) {
        final r = VideoStudioLogic.centeredCropRect(_normRatio);
        _videoCropRect = Rect.fromLTRB(r.left, r.top, r.right, r.bottom);
      }
    });
  }

  void _rotate(int dir) {
    // القص يتحوّل مع التدوير بدل أن يُمسح: المنطقة المرئية نفسها
    // تدور مع المحتوى (CW: (x,y)->(1-y,x) ، CCW: (x,y)->(y,1-x)).
    final wasFull = _cropIsFull;
    setState(() {
      _quarter = (_quarter + dir) % 4;
      if (_quarter < 0) _quarter += 4;
      final r = _videoCropRect;
      _videoCropRect = dir > 0
          ? Rect.fromLTRB(1 - r.bottom, r.left, 1 - r.top, r.right)
          : Rect.fromLTRB(r.top, 1 - r.right, r.bottom, 1 - r.left);
      // نسبة مقيدة ثابتة (16:9 مثلًا) لا تعود مطابقة بعد دوران
      // المنطقة: ننتقل لـ«حر» بدل إعادة تمركز تمسح قص المستخدم.
      if (!wasFull && _aspectIdx != 0 && _aspectIdx != 1) _aspectIdx = 0;
    });
    if (wasFull && _aspectIdx != 0) _applyAspect(_aspectIdx);
  }

  void _toggleFlip() {
    setState(() {
      _flipVideoH = !_flipVideoH;
      final r = _videoCropRect;
      _videoCropRect = Rect.fromLTRB(1 - r.right, r.top, 1 - r.left, r.bottom);
    });
  }

  bool get _cropIsFull => VideoStudioLogic.isFullCrop(
    left: _videoCropRect.left,
    top: _videoCropRect.top,
    right: _videoCropRect.right,
    bottom: _videoCropRect.bottom,
  );

  bool get _hasTrim => _startSec > 0.05 || _endSec < _totalSec - 0.05;
  bool get _hasEdits =>
      _hasTrim || !_cropIsFull || _quarter != 0 || _flipVideoH;

  // ───── التصدير عبر Media3 ─────
  /// نتيجة التصدير الـ native: مسار عند النجاح، و[cancelled] تميّز
  /// إلغاء المستخدم عن الفشل حتى تكون الرسالة صادقة في الحالتين.
  Future<({String? path, bool cancelled})> _runNativeTrim({
    required String outputPath,
    required bool audioOnly,
  }) async {
    final l10n = AppLocalizations.of(context);
    final range = VideoStudioLogic.normalizeTrim(
      start: _startSec,
      end: _endSec,
      total: _totalSec,
    );
    final crop = (!audioOnly && !_cropIsFull)
        ? [
            _videoCropRect.left,
            _videoCropRect.top,
            _videoCropRect.right,
            _videoCropRect.bottom,
          ]
        : null;
    final clipSeconds = range.end - range.start;
    // GAL-14: تقدير حجم الناتج يذهب للـ native ليفحصه ضد المساحة
    // الحرة قبل البدء؛ حجم مصدر غير مقروء يُقدَّر من المدة.
    var sourceBytes = 0;
    try {
      sourceBytes = await widget.videoFile.length();
    } catch (e) {
      debugPrint('studio source size: $e');
    }
    final requiredBytes = VideoStudioLogic.requiredExportBytes(
      sourceBytes: sourceBytes,
      clipSeconds: clipSeconds,
      totalSeconds: _totalSec,
      audioOnly: audioOnly,
    );
    Future<({String? path, bool cancelled})> invoke() async {
      try {
        final path = await _videoEditChannel.invokeMethod<String>('trim', {
          'input': widget.videoFile.path,
          'output': outputPath,
          'startMs': (range.start * 1000).round(),
          'endMs': (range.end * 1000).round(),
          'audioOnly': audioOnly,
          'quarter': audioOnly ? 0 : _quarter,
          'flip': audioOnly ? false : _flipVideoH,
          'crop': crop,
          'requiredBytes': requiredBytes,
        });
        return (path: path, cancelled: false);
      } on PlatformException catch (e) {
        if (e.code == 'cancelled') return (path: null, cancelled: true);
        debugPrint('studio native trim: ${e.code} ${e.message}');
        _showSnack(
          e.code == 'no_space'
              ? l10n.videoStudioNoSpace
              : l10n.videoStudioExportFailed,
        );
        return (path: null, cancelled: false);
      } catch (e) {
        debugPrint('studio native trim: $e');
        _showSnack(l10n.videoStudioExportFailed);
        return (path: null, cancelled: false);
      }
    }

    try {
      // GAL-14: مهلة متناسبة مع المقطع؛ Transformer معلّق لا يترك
      // طبقة المعالجة للأبد. الاستدعاء الداخلي يبتلع نتيجته المتأخرة
      // (إلغاء ما بعد المهلة) فلا خطأ غير مُعالج.
      return await invoke().timeout(
        VideoStudioLogic.exportTimeout(
          clipSeconds: clipSeconds,
          audioOnly: audioOnly,
        ),
      );
    } on TimeoutException {
      try {
        await _videoEditChannel.invokeMethod('cancel');
      } catch (e) {
        ErrorLog.instance.record(
          'media: video timeout cancel failed',
          StackTrace.current,
          kind: 'media',
          where: 'media:video-export-timeout-cancel',
          errorType: '${e.runtimeType}',
        );
      }
      _showSnack(l10n.videoStudioExportTimeout);
      return (path: null, cancelled: false);
    }
  }

  bool _validTrimOrWarn() {
    final ok = VideoStudioLogic.isExportableTrim(
      start: _startSec,
      end: _endSec,
      total: _totalSec,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).videoStudioTooShort),
        ),
      );
    }
    return ok;
  }

  /// ملف ناتج حقيقي؟ مسار يرجع من الـ native لا يكفي وحده.
  Future<bool> _isRealOutput(String? path) async {
    if (path == null) return false;
    try {
      final f = File(path);
      return await f.exists() && await f.length() > 0;
    } catch (e) {
      ErrorLog.instance.record(
        'media: video source check failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:video-source-check',
        errorType: '${e.runtimeType}',
      );
      return false;
    }
  }

  Future<void> _deleteQuietly(File? f) async {
    try {
      if (f != null && await f.exists()) await f.delete();
    } catch (e) {
      ErrorLog.instance.record(
        'media: video temp delete failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:video-temp-delete',
        errorType: '${e.runtimeType}',
      );
    }
  }

  void _beginExport(String label) {
    _controller.pause();
    setState(() {
      _exporting = true;
      _cancelRequested = false;
      _saving = false;
      _progress = 0;
      _exportLabel = label;
    });
  }

  void _showSnack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _exportVideo() async {
    if (_exporting) return;
    final l10n = AppLocalizations.of(context);
    if (!_hasEdits) {
      _showSnack(l10n.videoStudioNoEdits);
      return;
    }
    if (!_validTrimOrWarn()) return;
    _beginExport(l10n.videoStudioProcessing);
    File? tmpFile;
    try {
      final dir = await getTemporaryDirectory();
      // اسم واحد للملف المؤقت وللعنوان المحفوظ، بلا تصادم مع ملف قائم.
      final existing = await dir
          .list()
          .map((e) => e.path.split(Platform.pathSeparator).last)
          .toSet();
      final name = VideoStudioLogic.exportFileName(
        prefix: 'Thalab_Clip',
        extension: 'mp4',
        at: DateTime.now(),
        taken: existing,
      );
      final result = await _runNativeTrim(
        outputPath: '${dir.path}/$name',
        audioOnly: false,
      );
      if (result.path != null) tmpFile = File(result.path!);
      if (result.cancelled || _cancelRequested) {
        // إلغاء أثناء المعالجة: لا حفظ حتى لو رجع مسار جاهز.
        _showSnack(l10n.videoStudioExportCancelled);
        return;
      }
      if (!await _isRealOutput(result.path)) {
        if (result.path != null) _showSnack(l10n.videoStudioSaveFailed);
        return;
      }
      if (_cancelRequested) {
        _showSnack(l10n.videoStudioExportCancelled);
        return;
      }
      // فحص أخير فوق، ومن هنا الحفظ جارٍ فعلًا: تعطيل الإلغاء
      // حتى لا يُضغط بلا أثر ثم يظهر «تم الحفظ» رغم الضغطة.
      if (mounted) setState(() => _saving = true);
      final saved = await PhotoManager.editor.saveVideo(
        tmpFile!,
        title: name,
        relativePath: 'Movies/Thalab',
      );
      MediaEvents.savedAsset(saved);
      if (mounted) {
        _showSnack(l10n.videoStudioSaved);
        Navigator.pop<AssetEntity?>(context, saved);
      }
    } catch (e) {
      debugPrint('studio export: $e');
      _showSnack(l10n.videoStudioSaveFailed);
    } finally {
      await _deleteQuietly(tmpFile);
      if (mounted) {
        setState(() {
          _exporting = false;
          _saving = false;
        });
      }
    }
  }

  Future<void> _exportAudio() async {
    if (_exporting) return;
    final l10n = AppLocalizations.of(context);
    if (!_validTrimOrWarn()) return;
    _beginExport(l10n.videoStudioExtractingAudio);
    File? outFile;
    var keepOutput = false;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final audioDir = Directory('${dir.path}/extracted_audios');
      if (!await audioDir.exists()) await audioDir.create(recursive: true);
      final existing = await audioDir
          .list()
          .map((e) => e.path.split(Platform.pathSeparator).last)
          .toSet();
      final name = VideoStudioLogic.exportFileName(
        prefix: 'Thalab_Audio',
        extension: 'm4a',
        at: DateTime.now(),
        taken: existing,
      );
      outFile = File('${audioDir.path}/$name');
      // يحترم الجزء المحدد من الفيديو (البداية/النهاية)
      final result = await _runNativeTrim(
        outputPath: outFile.path,
        audioOnly: true,
      );
      if (result.cancelled || _cancelRequested) {
        _showSnack(l10n.videoStudioExportCancelled);
        return;
      }
      if (!await _isRealOutput(result.path)) {
        if (result.path != null) _showSnack(l10n.videoStudioAudioFailed);
        return;
      }
      if (_cancelRequested) {
        _showSnack(l10n.videoStudioExportCancelled);
        return;
      }
      keepOutput = true;
      // قسم الموسيقى يقرأ مجلد extracted_audios — لازم يحدّث مكتبته فورًا
      try {
        await MusicController.instance.loadLibrary(silent: true);
      } catch (e) {
        debugPrint('audio extract reload: $e');
      }
      _showSnack(l10n.videoStudioAudioSaved);
    } catch (e) {
      debugPrint('audio extract: $e');
      _showSnack(l10n.videoStudioAudioFailed);
    } finally {
      // ملف جزئي من إلغاء/فشل لا يبقى في مكتبة الموسيقى كمسار تالف.
      if (!keepOutput) await _deleteQuietly(outFile);
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _cancelExport() async {
    if (_cancelRequested || _saving) return;
    setState(() => _cancelRequested = true);
    try {
      await _videoEditChannel.invokeMethod('cancel');
    } catch (e) {
      ErrorLog.instance.record(
        'media: video cancel channel failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:video-cancel',
        errorType: '${e.runtimeType}',
      );
    }
  }

  Future<bool> _confirmDiscard() async {
    // أثناء التصدير لا حوار تجاهل أصلًا: الإلغاء من طبقة التصدير فقط.
    if (_exporting) return false;
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ThalabPalette.night,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.videoStudioDiscardTitle,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Text(
          l10n.videoStudioDiscardBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.videoStudioKeepEditing),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.videoStudioDiscard,
              style: TextStyle(
                color: ThalabPalette.accentReadable(context),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // ───── المعاينة: قلب ثم تدوير (نفس ترتيب التصدير) ─────
  Widget _videoContent() {
    return RotatedBox(
      quarterTurns: _quarter,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(_flipVideoH ? -1.0 : 1.0, 1.0, 1.0),
        child: AspectRatio(
          aspectRatio: _srcAspect,
          child: VideoPlayer(_controller),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return PopScope(
      // أثناء التصدير الرجوع ممنوع: الإلغاء من طبقة التصدير فقط،
      // حتى لا يظن المستخدم أنه ألغى بينما الحفظ يكمل خلفه.
      canPop: !_exporting && !_hasEdits,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _exporting) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: ThalabPalette.night,
        appBar: AppBar(
          backgroundColor: ThalabPalette.night,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text(
            l10n.videoStudioTitle,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          actions: [
            TextButton.icon(
              onPressed: (_ready && !_exporting) ? _exportVideo : null,
              icon: Icon(
                Icons.check_rounded,
                color: ThalabPalette.accent(context),
              ),
              label: Text(
                l10n.commonSave,
                style: TextStyle(
                  color: ThalabPalette.accent(context),
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
        body: Stack(
          children: [
            _initFailed
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.videocam_off_outlined,
                          color: Colors.white38,
                          size: 52,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.videoStudioOpenFailed,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _retryInit,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(l10n.commonRetry),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ThalabPalette.accent(context),
                            side: BorderSide(
                              color: ThalabPalette.accent(context)
                                  .withValues(alpha: 0.6),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : !_ready
                ? Center(
                    child: CircularProgressIndicator(
                      color: ThalabPalette.accent(context),
                    ),
                  )
                : _buildEditor(),
            if (_ready && _controllerCreated)
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: _controller,
                builder: (context, value, _) => value.isBuffering
                    ? Center(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.62),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white12),
                          ),
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: ThalabPalette.accent(context),
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            if (_exporting) _exportOverlay(),
          ],
        ),
      ),
    );
  }
}
