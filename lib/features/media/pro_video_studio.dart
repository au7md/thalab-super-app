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
  bool _resumeOnForeground = false;
  DateTime _lastTrimSeek = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _trimSeekTimer;
  bool _cancelRequested = false;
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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (_controllerCreated) {
        _resumeOnForeground =
            _controller.value.isPlaying && !_userPaused && !_exporting;
        _controller.pause();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_resumeOnForeground && _controllerCreated && !_exporting) {
        _controller.play();
      }
      _resumeOnForeground = false;
    }
  }

  Future<void> _retryInit() async {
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
      setState(() {});
    });
    setState(() {
      _totalSec = secs;
      _endSec = secs;
      _ready = true;
    });
    // التشغيل بعد الإسناد والجاهزية فقط.
    if (!_userPaused) await _controller.play();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _trimSeekTimer?.cancel();
    if (_exporting) {
      // لا نترك تصديرًا يتيمًا يكمل ويحفظ بعد إغلاق الشاشة.
      _videoEditChannel.invokeMethod('cancel').catchError((_) => null);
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
    try {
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
      final path = await _videoEditChannel.invokeMethod<String>('trim', {
        'input': widget.videoFile.path,
        'output': outputPath,
        'startMs': (range.start * 1000).round(),
        'endMs': (range.end * 1000).round(),
        'audioOnly': audioOnly,
        'quarter': audioOnly ? 0 : _quarter,
        'flip': audioOnly ? false : _flipVideoH,
        'crop': crop,
      });
      return (path: path, cancelled: false);
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') return (path: null, cancelled: true);
      debugPrint('studio native trim: ${e.code} ${e.message}');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.videoStudioExportFailed)));
      }
      return (path: null, cancelled: false);
    } catch (e) {
      debugPrint('studio native trim: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.videoStudioExportFailed)));
      }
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
      final existing = dir
          .listSync()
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
      if (mounted) setState(() => _exporting = false);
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
      final existing = audioDir
          .listSync()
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
    if (_cancelRequested) return;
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
        backgroundColor: GallerySunny.night,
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
              style: const TextStyle(
                color: GallerySunny.ember,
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
    final currentPosSec = _ready
        ? (_controller.value.position.inMilliseconds / 1000.0).clamp(
            0.0,
            _totalSec,
          )
        : 0.0;

    return PopScope(
      // أثناء التصدير الرجوع ممنوع: الإلغاء من طبقة التصدير فقط،
      // حتى لا يظن المستخدم أنه ألغى بينما الحفظ يكمل خلفه.
      canPop: !_exporting && !_hasEdits,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _exporting) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: GallerySunny.night,
        appBar: AppBar(
          backgroundColor: GallerySunny.night,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text(
            l10n.videoStudioTitle,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          actions: [
            TextButton.icon(
              onPressed: (_ready && !_exporting) ? _exportVideo : null,
              icon: Icon(Icons.check_rounded, color: GallerySunny.orange),
              label: Text(
                l10n.commonSave,
                style: TextStyle(
                  color: GallerySunny.orange,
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
                            foregroundColor: GallerySunny.orange,
                            side: BorderSide(
                              color: GallerySunny.orange.withValues(alpha: 0.6),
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
                      color: GallerySunny.orange,
                    ),
                  )
                : _buildEditor(currentPosSec),
            if (_ready && _controllerCreated && _controller.value.isBuffering)
              Center(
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
                      color: GallerySunny.orange,
                    ),
                  ),
                ),
              ),
            if (_exporting) _exportOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _exportOverlay() {
    final l10n = AppLocalizations.of(context);
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.78),
        alignment: Alignment.center,
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: GallerySunny.night,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: GallerySunny.orange.withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FoxMascot(
                size: 64,
                mood: FoxMood.listening,
                showBadge: false,
              ),
              const SizedBox(height: 14),
              Text(
                _exportLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  semanticsLabel: l10n.videoStudioExportProgress,
                  semanticsValue: _progress > 0
                      ? '${(_progress * 100).round()}%'
                      : null,
                  value: _progress > 0 ? _progress : null,
                  minHeight: 8,
                  backgroundColor: Colors.white12,
                  color: GallerySunny.orange,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _progress > 0
                    ? '\u200E${(_progress * 100).round()}%'
                    : l10n.videoStudioPreparing,
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _cancelRequested ? null : _cancelExport,
                child: Text(
                  l10n.commonCancel,
                  style: const TextStyle(color: GallerySunny.ember),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(double currentPosSec) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
            child: Center(
              child: AspectRatio(
                aspectRatio: _frameAspect,
                child: _studioTab == 1
                    ? _InteractiveCropFrame(
                        normalizedRect: _videoCropRect,
                        lockedAspectRatio: _normRatio,
                        onRectChanged: (r) =>
                            setState(() => _videoCropRect = r),
                        child: ClipRect(child: _videoContent()),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRect(child: _videoContent()),
                          if (!_cropIsFull)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: LayoutBuilder(
                                  builder: (_, c) => CustomPaint(
                                    painter: _CropMaskPainter(
                                      cropRect: Rect.fromLTRB(
                                        _videoCropRect.left * c.maxWidth,
                                        _videoCropRect.top * c.maxHeight,
                                        _videoCropRect.right * c.maxWidth,
                                        _videoCropRect.bottom * c.maxHeight,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '\u200E${_fmtSec(currentPosSec)} \u200E/ \u200E${_fmtSec(_totalSec)}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              IconButton(
                tooltip: _controller.value.isPlaying
                    ? l10n.videoStudioPause
                    : l10n.videoStudioPlay,
                icon: Icon(
                  _controller.value.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                  color: Colors.white,
                  size: 36,
                ),
                onPressed: () {
                  if (_controller.value.isPlaying) {
                    _userPaused = true;
                    _controller.pause();
                  } else {
                    _userPaused = false;
                    _controller.play();
                  }
                },
              ),
              IconButton(
                tooltip: l10n.videoStudioRestartSelection,
                icon: const Icon(
                  Icons.replay_rounded,
                  color: Colors.white70,
                  size: 22,
                ),
                onPressed: () {
                  _userPaused = false;
                  _controller.seekTo(
                    Duration(milliseconds: (_startSec * 1000).toInt()),
                  );
                  _controller.play();
                },
              ),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            18 + MediaQuery.of(context).padding.bottom,
          ),
          decoration: const BoxDecoration(
            color: GallerySunny.night,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_studioTab == 0) ..._trimTools() else ..._cropTools(),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ToolTabBtn(
                    icon: Icons.content_cut_rounded,
                    label: l10n.videoStudioTrimTab,
                    selected: _studioTab == 0,
                    onTap: () => setState(() => _studioTab = 0),
                  ),
                  _ToolTabBtn(
                    icon: Icons.crop_rounded,
                    label: l10n.videoStudioCropTab,
                    selected: _studioTab == 1,
                    onTap: () => setState(() => _studioTab = 1),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _trimTools() {
    final l10n = AppLocalizations.of(context);
    final currentPosSec = (_controller.value.position.inMilliseconds / 1000.0)
        .clamp(0.0, _totalSec);
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _TimeBadge(label: l10n.videoStudioStart, time: _fmtSec(_startSec)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: GallerySunny.orange.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              l10n.videoStudioDuration(_fmtSec(_endSec - _startSec)),
              style: TextStyle(
                color: GallerySunny.orange,
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
          ),
          _TimeBadge(label: l10n.videoStudioEnd, time: _fmtSec(_endSec)),
        ],
      ),
      const SizedBox(height: 12),
      _FilmstripTimelineTrimmer(
        startHandleLabel: l10n.videoStudioTrimStartHandle,
        endHandleLabel: l10n.videoStudioTrimEndHandle,
        totalSeconds: _totalSec,
        startSeconds: _startSec,
        endSeconds: _endSec,
        currentSeconds: currentPosSec,
        onChanged: (newStart, newEnd, {bool endHandle = false}) {
          setState(() {
            _startSec = newStart;
            _endSec = newEnd;
          });
          // مقبض النهاية يعاين إطار النهاية (مع إيقاف حتى لا يقفز
          // التكرار للبداية)، ومقبض البداية يعاين البداية. البحث
          // مخنوق 120ms مع بحث أخير مضمون عند توقف السحب.
          if (endHandle && _controller.value.isPlaying) {
            _userPaused = true;
            _controller.pause();
          }
          final target = endHandle
              ? (newEnd - 0.05).clamp(newStart, _totalSec)
              : newStart;
          void seek() {
            _lastTrimSeek = DateTime.now();
            if (mounted && _controllerCreated) {
              _controller.seekTo(
                Duration(milliseconds: (target * 1000).round()),
              );
            }
          }

          _trimSeekTimer?.cancel();
          if (DateTime.now().difference(_lastTrimSeek) >=
              const Duration(milliseconds: 120)) {
            seek();
          } else {
            _trimSeekTimer = Timer(const Duration(milliseconds: 130), seek);
          }
        },
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white24),
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _exporting ? null : _exportAudio,
          icon: Icon(
            Icons.audiotrack_rounded,
            color: GallerySunny.orange,
            size: 19,
          ),
          label: Text(l10n.videoStudioExtractAudio),
        ),
      ),
    ];
  }

  List<Widget> _cropTools() {
    final l10n = AppLocalizations.of(context);
    final aspectLabels = [
      l10n.videoStudioAspectFree,
      l10n.videoStudioAspectOriginal,
      '1:1',
      '4:3',
      '3:4',
      '16:9',
      '9:16',
    ];
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: l10n.videoStudioResetFrame,
            icon: const Icon(Icons.crop_free_rounded, color: Colors.white),
            onPressed: () => setState(() {
              _videoCropRect = const Rect.fromLTWH(0, 0, 1, 1);
              _quarter = 0;
              _flipVideoH = false;
              _aspectIdx = 0;
            }),
          ),
          IconButton(
            tooltip: l10n.videoStudioRotateLeft,
            icon: const Icon(Icons.rotate_left_rounded, color: Colors.white),
            onPressed: () => _rotate(-1),
          ),
          Semantics(
            toggled: _flipVideoH,
            child: IconButton(
              tooltip: l10n.videoStudioFlipHorizontal,
              icon: Icon(
                Icons.flip_rounded,
                color: _flipVideoH ? GallerySunny.orange : Colors.white,
              ),
              onPressed: _toggleFlip,
            ),
          ),
          IconButton(
            tooltip: l10n.videoStudioRotateRight,
            icon: const Icon(Icons.rotate_right_rounded, color: Colors.white),
            onPressed: () => _rotate(1),
          ),
        ],
      ),
      const SizedBox(height: 6),
      SizedBox(
        height: 38,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: aspectLabels.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, idx) {
            final active = _aspectIdx == idx;
            return ChoiceChip(
              label: Text(
                aspectLabels[idx],
                style: TextStyle(
                  color: active ? Colors.white : Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              selected: active,
              selectedColor: GallerySunny.orange,
              backgroundColor: GallerySunny.nightCard,
              showCheckmark: false,
              onSelected: (_) => _applyAspect(idx),
            );
          },
        ),
      ),
    ];
  }
}

class _FilmstripTimelineTrimmer extends StatelessWidget {
  final String startHandleLabel;
  final String endHandleLabel;
  final double totalSeconds;
  final double startSeconds;
  final double endSeconds;
  final double currentSeconds;
  final void Function(double start, double end, {bool endHandle}) onChanged;

  const _FilmstripTimelineTrimmer({
    required this.startHandleLabel,
    required this.endHandleLabel,
    required this.totalSeconds,
    required this.startSeconds,
    required this.endSeconds,
    required this.currentSeconds,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        const handleW = 18.0;
        final usableW = (w - handleW * 2).clamp(1.0, double.infinity);

        final startX = (startSeconds / totalSeconds) * usableW;
        final endX = (endSeconds / totalSeconds) * usableW;
        final playheadX = handleW + (currentSeconds / totalSeconds) * usableW;

        return SizedBox(
          height: 54,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(horizontal: handleW),
                height: 46,
                decoration: BoxDecoration(
                  color: GallerySunny.nightCard,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    18,
                    (_) => Container(
                      width: 1.5,
                      height: 22,
                      color: Colors.white12,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: startX,
                width: (endX - startX + handleW * 2).clamp(handleW * 2, w),
                height: 50,
                child: Container(
                  decoration: BoxDecoration(
                    color: GallerySunny.orange.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: GallerySunny.orange, width: 2.5),
                  ),
                ),
              ),
              Positioned(
                left: playheadX.clamp(handleW, w - handleW),
                child: Container(
                  width: 2.5,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 3),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: startX,
                width: handleW + 8,
                height: 50,
                child: Semantics(
                  slider: true,
                  label: startHandleLabel,
                  value: VideoStudioLogic.formatClock(startSeconds),
                  increasedValue: VideoStudioLogic.formatClock(
                    startSeconds + 1,
                  ),
                  decreasedValue: VideoStudioLogic.formatClock(
                    startSeconds - 1,
                  ),
                  onIncrease: () {
                    final r = VideoStudioLogic.dragTrimStart(
                      start: startSeconds,
                      end: endSeconds,
                      total: totalSeconds,
                      deltaSeconds: 1,
                    );
                    onChanged(r.start, r.end);
                  },
                  onDecrease: () {
                    final r = VideoStudioLogic.dragTrimStart(
                      start: startSeconds,
                      end: endSeconds,
                      total: totalSeconds,
                      deltaSeconds: -1,
                    );
                    onChanged(r.start, r.end, endHandle: true);
                  },
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) {
                      final deltaSec = (d.delta.dx / usableW) * totalSeconds;
                      final r = VideoStudioLogic.dragTrimStart(
                        start: startSeconds,
                        end: endSeconds,
                        total: totalSeconds,
                        deltaSeconds: deltaSec,
                      );
                      onChanged(r.start, r.end);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: GallerySunny.orange,
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(10),
                        ),
                      ),
                      child: const Icon(
                        Icons.drag_indicator_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: endX + handleW - 8,
                width: handleW + 8,
                height: 50,
                child: Semantics(
                  slider: true,
                  label: endHandleLabel,
                  value: VideoStudioLogic.formatClock(endSeconds),
                  increasedValue: VideoStudioLogic.formatClock(endSeconds + 1),
                  decreasedValue: VideoStudioLogic.formatClock(endSeconds - 1),
                  onIncrease: () {
                    final r = VideoStudioLogic.dragTrimEnd(
                      start: startSeconds,
                      end: endSeconds,
                      total: totalSeconds,
                      deltaSeconds: 1,
                    );
                    onChanged(r.start, r.end, endHandle: true);
                  },
                  onDecrease: () {
                    final r = VideoStudioLogic.dragTrimEnd(
                      start: startSeconds,
                      end: endSeconds,
                      total: totalSeconds,
                      deltaSeconds: -1,
                    );
                    onChanged(r.start, r.end, endHandle: true);
                  },
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) {
                      final deltaSec = (d.delta.dx / usableW) * totalSeconds;
                      final r = VideoStudioLogic.dragTrimEnd(
                        start: startSeconds,
                        end: endSeconds,
                        total: totalSeconds,
                        deltaSeconds: deltaSec,
                      );
                      onChanged(r.start, r.end, endHandle: true);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: GallerySunny.orange,
                        borderRadius: BorderRadius.horizontal(
                          right: Radius.circular(10),
                        ),
                      ),
                      child: const Icon(
                        Icons.drag_indicator_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TimeBadge extends StatelessWidget {
  final String label;
  final String time;
  const _TimeBadge({required this.label, required this.time});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        Text(
          time,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _ToolTabBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ToolTabBtn({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = selected ? GallerySunny.ink : Colors.white70;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: () {
          Haptics.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: ThalabMotion.effective(context, ThalabMotion.navItem),
          curve: ThalabMotion.micro,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    colors: [GallerySunny.orange, GallerySunny.peach],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: GallerySunny.orange.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: c, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: c,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final String label;
  final String value;

  /// زر نسخ اختياري (لالاسم والمسار) بتسمية موطّنة من المستدعي.
  final String? copyLabel;
  final VoidCallback? onCopy;
  const _InfoLine({
    required this.label,
    required this.value,
    this.copyLabel,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: GallerySunny.mutedDark,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: copyLabel,
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: onCopy,
            ),
        ],
      ),
    );
  }
}
