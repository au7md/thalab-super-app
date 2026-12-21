part of 'media_viewer_screen.dart';

/// صفحة الفيديو السينمائية — اتقصّت من media_viewer_screen.dart زي ما هي.
class _CinematicVideoPage extends StatefulWidget {
  final AssetEntity asset;
  final bool isActivePage;

  /// ورقة/حوار/شاشة فوق العارض: الصوت يتوقف حتى تُغلق.
  final bool suspended;
  final bool chromeVisible;
  final bool isLocked;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback onToggleChrome;
  final VoidCallback onShowChrome;
  final ValueChanged<bool> onPlayingChanged;
  final VoidCallback onToggleLock;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _CinematicVideoPage({
    super.key, // <--- تم إضافة هذا السطر هنا لحل المشكلة
    required this.asset,
    required this.isActivePage,
    this.suspended = false,
    required this.chromeVisible,
    required this.isLocked,
    required this.hasPrevious,
    required this.hasNext,
    required this.onToggleChrome,
    required this.onShowChrome,
    required this.onPlayingChanged,
    required this.onToggleLock,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  State<_CinematicVideoPage> createState() => _CinematicVideoPageState();
}

class _CinematicVideoPageState extends State<_CinematicVideoPage>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _isReady = false;
  bool _failed = false;
  bool _isLandscape = false;
  bool _isZoomFill = false;
  double _playbackSpeed = 1.0;
  bool _isLooping = false;

  SystemVolumeState? _deviceVolume;
  double? _volumeDragFractional;
  bool _volumeDragActive = false;
  bool _volumeAtLimitHaptic = false;
  final CumulativeSeek _cumulativeSeek = CumulativeSeek();
  Timer? _seekHudTimer;
  Timer? _pendingTapTimer;
  DateTime? _lastTapAt;
  Offset? _lastTapPosition;
  Timer? _volumeHudTimer;

  /// نيّة إيقاف صريحة من المستخدم: لا استئناف تلقائي بعدها عند
  /// التنقل بين الصفحات أو العودة من الخلفية أو إغلاق ورقة.
  bool _userPaused = false;
  bool _resumeOnForeground = false;
  bool _completed = false;

  /// موضع السحب المحلي: الشريط يتحرك بلا seek لكل نبضة، والبحث
  /// الفعلي عند الإفلات فقط.
  double? _scrubMs;
  bool _showVolumeHud = false;
  String _seekHudText = '';

  // استكمال التشغيل: موضع كل فيديو محفوظ بمفتاح خاص به
  SharedPreferences? _prefs;
  int _lastSavedMs = 0;
  bool _wasPlaying = false;
  bool _reportedPlaying = false;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void didChangeMetrics() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final size = view.physicalSize / view.devicePixelRatio;
    final landscape = size.width > size.height;
    if (mounted && landscape != _isLandscape) {
      setState(() => _isLandscape = landscape);
    }
  }

  Future<void> _bootstrap() async {
    await _loadPrefs();
    if (!mounted) return;
    await _initVideo();
  }

  /// إعدادات المشغل (سرعة/تكرار/ملء) محفوظة وتُستعاد لكل فيديو.
  /// صوت الجهاز لا يُحفظ هنا إطلاقًا: هو صوت الجهاز نفسه.
  Future<void> _loadPrefs() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final prefs = _prefs!;
      _playbackSpeed = (prefs.getDouble('video_player_speed') ?? 1.0).clamp(
        0.25,
        3.0,
      );
      _isLooping = prefs.getBool('video_player_loop') ?? false;
      _isZoomFill = prefs.getBool('video_player_fill') ?? false;
      // حذف كسب المشغل القديم حتى لا يعود بأي مسار.
      await prefs.remove('video_player_volume');
    } catch (e) {
      debugPrint('video prefs: $e');
    }
  }

  Future<void> _persistSettings() async {
    try {
      final prefs = await _prefsOrLoad();
      if (prefs == null) return;
      await prefs.setDouble('video_player_speed', _playbackSpeed);
      await prefs.setBool('video_player_loop', _isLooping);
      await prefs.setBool('video_player_fill', _isZoomFill);
    } catch (e) {
      debugPrint('video settings save: $e');
    }
  }

  String get _posKey => 'video_pos_${widget.asset.id}';

  Future<SharedPreferences?> _prefsOrLoad() async {
    var prefs = _prefs;
    if (prefs != null) return prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
    } catch (e) {
      ErrorLog.instance.record(
        'media: prefs unavailable in video page',
        StackTrace.current,
        kind: 'media',
        where: 'media:video-prefs',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
    return prefs;
  }

  /// يحفظ موضع التشغيل الحالي (أو يمسحه عند الوصول لآخر الفيديو).
  Future<void> _persistPosition({bool clear = false}) async {
    final c = _controller;
    if (c == null || !_isReady) return;
    final prefs = await _prefsOrLoad();
    if (prefs == null) return;
    try {
      if (clear) {
        await prefs.remove(_posKey);
        _lastSavedMs = 0;
        return;
      }
      final pos = c.value.position.inMilliseconds;
      final total = c.value.duration.inMilliseconds;
      if (pos <= 0) return;
      if (total > 0 && pos >= total - 1500) {
        await prefs.remove(_posKey);
        _lastSavedMs = 0;
        return;
      }
      await prefs.setInt(_posKey, pos);
      _lastSavedMs = pos;
    } catch (e) {
      debugPrint('video pos save: $e');
    }
  }

  /// يرجّع الفيديو للموضع اللي اتقفل عليه، ولو خلص أو كان في أوله مايعملش حاجة.
  Future<void> _restorePosition(VideoPlayerController c) async {
    if (_restored) return;
    _restored = true;
    final prefs = await _prefsOrLoad();
    if (prefs == null) return;
    final saved = prefs.getInt(_posKey) ?? 0;
    if (saved < 3000) return;
    final total = c.value.duration.inMilliseconds;
    if (total > 0 && saved >= total - 3000) {
      await prefs.remove(_posKey);
      return;
    }
    try {
      await c.seekTo(Duration(milliseconds: saved));
      _lastSavedMs = saved;
    } catch (e) {
      debugPrint('video pos restore: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // إيقاف فعلي في الخلفية لا حفظ موضع فقط، مع تذكّر إن كان
      // يعمل بنيّة المستخدم لاستئنافه عند العودة.
      final c = _controller;
      _resumeOnForeground = c != null && c.value.isPlaying && !_userPaused;
      c?.pause();
      _persistPosition();
    } else if (state == AppLifecycleState.resumed) {
      if (_resumeOnForeground &&
          widget.isActivePage &&
          !widget.suspended &&
          !_userPaused &&
          !_completed) {
        _controller?.play();
      }
      _resumeOnForeground = false;
    }
  }

  @override
  void didUpdateWidget(covariant _CinematicVideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller != null && _isReady) {
      final shouldPlay =
          widget.isActivePage &&
          !widget.suspended &&
          !_userPaused &&
          !_completed;
      if (!shouldPlay && _controller!.value.isPlaying) {
        _controller!.pause();
      } else if (shouldPlay && !_controller!.value.isPlaying) {
        _controller!.play();
      }
    }
  }

  Future<void> _initVideo() async {
    File? file;
    try {
      file = await widget.asset.originFile ?? await widget.asset.file;
    } catch (e) {
      debugPrint('video file: $e');
    }
    if (!mounted) return;
    if (file == null) {
      // لا دوّار للأبد: حالة فشل صريحة مع إعادة محاولة.
      setState(() => _failed = true);
      return;
    }
    final ctrl = VideoPlayerController.file(file);
    try {
      await ctrl.initialize();
    } catch (e) {
      debugPrint('video init: $e');
      await ctrl.dispose();
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) {
      // يتيم: الصفحة أُغلقت أثناء التهيئة، لا تشغيل ولا تسريب.
      await ctrl.dispose();
      return;
    }
    // الإسناد والمستمع قبل أي تشغيل حتى لا يعمل متحكم غير مُسند.
    _controller = ctrl;
    ctrl.addListener(_onControllerTick);
    await ctrl.setLooping(_isLooping);
    await ctrl.setPlaybackSpeed(_playbackSpeed);
    // كسب المشغل كامل دائمًا؛ التحكم الحقيقي في صوت الجهاز.
    await ctrl.setVolume(1.0);
    _deviceVolume = await SystemVolume.getState();
    await _restorePosition(ctrl);
    if (!mounted) return;
    setState(() {
      _isReady = true;
      _failed = false;
    });
    if (widget.isActivePage && !widget.suspended && !_userPaused) {
      await ctrl.play();
    }
  }

  void _onControllerTick() {
    final ctrl = _controller;
    if (ctrl == null || !mounted) return;
    final v = ctrl.value;
    final total = v.duration.inMilliseconds;
    final done =
        total > 0 &&
        v.position.inMilliseconds >= total - 300 &&
        !v.isPlaying &&
        !_isLooping;
    if (done && !_completed) {
      _completed = true;
      _persistPosition(clear: true);
    } else if (!done &&
        _completed &&
        v.position.inMilliseconds < total - 1000) {
      _completed = false;
    }
    if (v.hasError && !_failed) {
      _failed = true;
      setState(() {});
    }
    // لا setState مع كل نبضة: شريط التقدم والتشغيل يستمعان للمتحكم
    // مباشرة، وهنا آثار جانبية وانتقالات حالة فقط.
    if (done || (!done && _completed == false && v.isPlaying)) {
      // اكتمال/استئناف يغيّران زر الإعادة المركزي.
      if (mounted) setState(() {});
    }
    if (_reportedPlaying != v.isPlaying) {
      _reportedPlaying = v.isPlaying;
      widget.onPlayingChanged(v.isPlaying);
    }
    if (_wasPlaying && !v.isPlaying) _persistPosition();
    _wasPlaying = v.isPlaying;
    if (v.isPlaying &&
        (v.position.inMilliseconds - _lastSavedMs).abs() >= 3000) {
      _persistPosition();
    }
  }

  Future<void> _retryInit() async {
    final old = _controller;
    _controller = null;
    _restored = false;
    _completed = false;
    setState(() {
      _failed = false;
      _isReady = false;
    });
    await old?.dispose();
    if (mounted) await _initVideo();
  }

  /// تشغيل/إيقاف بنيّة صريحة؛ بعد الاكتمال يعيد من الصفر.
  Future<void> _togglePlay() async {
    final c = _controller;
    if (c == null || !_isReady) return;
    widget.onShowChrome();
    if (c.value.isPlaying) {
      _userPaused = true;
      await c.pause();
    } else {
      _userPaused = false;
      if (_completed ||
          (c.value.duration.inMilliseconds > 0 &&
              c.value.position.inMilliseconds >=
                  c.value.duration.inMilliseconds - 300)) {
        _completed = false;
        await c.seekTo(Duration.zero);
      }
      await c.play();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _seekHudTimer?.cancel();
    _pendingTapTimer?.cancel();
    _volumeHudTimer?.cancel();
    if (_reportedPlaying) widget.onPlayingChanged(false);
    _persistPosition();
    _controller?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) => formatVideoClock(d);

  void _seekRelative(int seconds) {
    if (_controller == null || !_isReady) return;
    widget.onShowChrome();
    final result = _cumulativeSeek.tap(
      seconds: seconds,
      positionMs: _controller!.value.position.inMilliseconds,
      durationMs: _controller!.value.duration.inMilliseconds,
      now: DateTime.now(),
    );
    if (result.targetMs < _controller!.value.duration.inMilliseconds - 1000) {
      _completed = false;
    }
    _controller!.seekTo(Duration(milliseconds: result.targetMs));
    final total = result.totalSeconds;
    setState(() {
      _seekHudText = AppLocalizations.of(context)
          .galleryViewerSeekSeconds(total > 0 ? '+$total' : '$total');
    });
    _seekHudTimer?.cancel();
    _seekHudTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _seekHudText = '');
    });
  }

  void _toggleOrientation() {
    setState(() => _isLandscape = !_isLandscape);
    if (_isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
  }

  Future<void> _ensureDeviceVolume() async {
    _deviceVolume ??= await SystemVolume.getState();
  }

  void _showVolumeHudBriefly() {
    _volumeHudTimer?.cancel();
    if (!_showVolumeHud && mounted) setState(() => _showVolumeHud = true);
    _volumeHudTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _showVolumeHud = false);
    });
  }

  Future<void> _setDeviceVolumeIndex(int index) async {
    final current = _deviceVolume;
    if (current == null) return;
    final target = index.clamp(0, current.maxIndex).toInt();
    if (target == current.index) {
      _showVolumeHudBriefly();
      return;
    }
    // عرض متفائل بالفهرس المطلوب ثم تصحيح بالفعلي الراجع من النظام.
    setState(() => _deviceVolume = current.copyWith(index: target));
    _showVolumeHudBriefly();
    final actual = await SystemVolume.setIndex(target);
    if (!mounted) return;
    if (actual != null) {
      setState(() => _deviceVolume = actual);
    }
    if ((target == 0 || target == current.maxIndex) && !_volumeAtLimitHaptic) {
      _volumeAtLimitHaptic = true;
      Haptics.selectionClick();
    } else if (target > 0 && target < current.maxIndex) {
      _volumeAtLimitHaptic = false;
    }
  }

  void _onVerticalDragStart(DragStartDetails details) {
    if (widget.isLocked) return;
    final w = MediaQuery.of(context).size.width;
    // جانب الصوت هو يمين الشاشة فعليًا كما في المحاكاة، لا بداية RTL.
    if (details.localPosition.dx < w * 0.55) return;
    _volumeDragActive = true;
    _ensureDeviceVolume().then((_) {
      if (!mounted) return;
      _volumeDragFractional = _deviceVolume?.index.toDouble();
      _showVolumeHudBriefly();
    });
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (widget.isLocked || !_volumeDragActive) return;
    final volume = _deviceVolume;
    if (volume == null) {
      _ensureDeviceVolume();
      return;
    }
    _volumeDragFractional ??= volume.index.toDouble();
    final screenH = MediaQuery.of(context).size.height;
    // سحب بطول 55% من الشاشة يغطي مدى صوت الجهاز كاملًا.
    _volumeDragFractional =
        (_volumeDragFractional! -
                details.delta.dy / (screenH * 0.55) * volume.maxIndex)
            .clamp(0.0, volume.maxIndex.toDouble())
            .toDouble();
    final target = systemVolumeIndexForDrag(
      fractionalIndex: _volumeDragFractional!,
      maxIndex: volume.maxIndex,
    );
    if (target != volume.index) _setDeviceVolumeIndex(target);
    _showVolumeHudBriefly();
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    _volumeDragActive = false;
    _volumeDragFractional = null;
    _showVolumeHudBriefly();
  }

  void _onVerticalDragCancel() {
    _volumeDragActive = false;
    _volumeDragFractional = null;
    _volumeHudTimer?.cancel();
    if (mounted) setState(() => _showVolumeHud = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      final l10n = AppLocalizations.of(context);
      return Center(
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
              l10n.galleryViewerVideoPlayFailed,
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
      );
    }
    if (!_isReady || _controller == null) {
      return Center(
        child: CircularProgressIndicator(color: GallerySunny.orange),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        if (widget.isLocked) return;
        final size = MediaQuery.of(context).size;
        final now = DateTime.now();
        final lastAt = _lastTapAt;
        final lastPos = _lastTapPosition;
        final isDouble =
            lastAt != null &&
            lastPos != null &&
            now.difference(lastAt) <= const Duration(milliseconds: 320) &&
            (details.localPosition - lastPos).distance < size.width * 0.35;
        if (isDouble) {
          _pendingTapTimer?.cancel();
          _lastTapAt = null;
          _lastTapPosition = null;
          // منطقة وسطى ميتة للمزدوج حتى لا يتصارع مع التشغيل المركزي.
          if (details.localPosition.dx < size.width * 0.4) {
            _seekRelative(-10);
          } else if (details.localPosition.dx > size.width * 0.6) {
            _seekRelative(10);
          }
          return;
        }
        _lastTapAt = now;
        _lastTapPosition = details.localPosition;
        _pendingTapTimer?.cancel();
        _pendingTapTimer = Timer(const Duration(milliseconds: 280), () {
          if (!mounted || widget.isLocked) return;
          if (!widget.chromeVisible) {
            widget.onShowChrome();
            return;
          }
          final centerZone =
              details.localPosition.dx > size.width * 0.35 &&
              details.localPosition.dx < size.width * 0.65 &&
              details.localPosition.dy > size.height * 0.28 &&
              details.localPosition.dy < size.height * 0.72;
          if (centerZone) {
            _togglePlay();
          } else {
            widget.onToggleChrome();
          }
        });
      },
      onVerticalDragStart: _onVerticalDragStart,
      onVerticalDragUpdate: _onVerticalDragUpdate,
      onVerticalDragEnd: _onVerticalDragEnd,
      onVerticalDragCancel: _onVerticalDragCancel,
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: _controller!,
        builder: (context, val, _) {
          final maxMs = val.duration.inMilliseconds.toDouble().clamp(
            1.0,
            double.infinity,
          );
          final posMs = val.position.inMilliseconds.toDouble().clamp(
            0.0,
            maxMs,
          );
          return Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: FittedBox(
                  fit: _isZoomFill ? BoxFit.cover : BoxFit.contain,
                  child: SizedBox(
                    width: val.size.width == 0 ? 1080 : val.size.width,
                    height: val.size.height == 0 ? 1920 : val.size.height,
                    child: VideoPlayer(_controller!),
                  ),
                ),
              ),
              if (widget.chromeVisible && !widget.isLocked)
                IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.45),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.78),
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
              if (_showVolumeHud && _deviceVolume != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _deviceVolume!.isMuted
                            ? Icons.volume_off_rounded
                            : _deviceVolume!.fraction < 0.5
                            ? Icons.volume_down_rounded
                            : Icons.volume_up_rounded,
                        color: GallerySunny.orange,
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: 110,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _deviceVolume!.fraction,
                            minHeight: 6,
                            backgroundColor: Colors.white24,
                            valueColor: AlwaysStoppedAnimation(
                              GallerySunny.orange,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _deviceVolume!.isMuted
                            ? AppLocalizations.of(context).galleryViewerMuted
                            : '${AppLocalizations.of(context).galleryViewerDeviceVolume} ${_deviceVolume!.index}/${_deviceVolume!.maxIndex}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_seekHudText.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    _seekHudText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (val.isBuffering)
                Container(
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
              if (_completed && !val.isPlaying && !val.isBuffering)
                Semantics(
                  button: true,
                  label: AppLocalizations.of(context).galleryViewerPlay,
                  child: GestureDetector(
                    onTap: _togglePlay,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [GallerySunny.orange, GallerySunny.peach],
                        ),
                      ),
                      child: Icon(
                        Icons.replay_rounded,
                        color: GallerySunny.ink,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              if (widget.chromeVisible && !widget.isLocked)
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 96 + MediaQuery.of(context).padding.bottom,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            _fmt(
                              _scrubMs == null
                                  ? val.position
                                  : Duration(milliseconds: _scrubMs!.toInt()),
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 2.5,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6.5,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 15,
                                ),
                                activeTrackColor: GallerySunny.orange,
                                inactiveTrackColor: Colors.white24,
                                thumbColor: Colors.white,
                              ),
                              child: Slider(
                                value: (_scrubMs ?? posMs).clamp(0.0, maxMs),
                                min: 0,
                                max: maxMs,
                                // قارئ الشاشة يسمع «1:23» لا رقم مللي ثانية.
                                semanticFormatterCallback: (v) =>
                                    '${AppLocalizations.of(context).galleryViewerSeek} ${_fmt(Duration(milliseconds: v.toInt()))}',
                                onChangeStart: (_) => widget.onShowChrome(),
                                onChanged: (v) => setState(() => _scrubMs = v),
                                onChangeEnd: (v) {
                                  _cumulativeSeek.reset();
                                  setState(() => _scrubMs = null);
                                  if (v < maxMs - 1000) _completed = false;
                                  _controller!.seekTo(
                                    Duration(milliseconds: v.toInt()),
                                  );
                                },
                              ),
                            ),
                          ),
                          Text(
                            _fmt(val.duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 2),
                          IconButton(
                            tooltip: _isLandscape
                                ? AppLocalizations.of(context)
                                      .galleryViewerPortraitView
                                : AppLocalizations.of(context)
                                      .galleryViewerRotateScreen,
                            icon: Icon(
                              _isLandscape
                                  ? Icons.stay_current_portrait_rounded
                                  : Icons.screen_rotation_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                            onPressed: _toggleOrientation,
                          ),
                          IconButton(
                            tooltip: AppLocalizations.of(context)
                                .galleryViewerPlaybackOptions,
                            icon: const Icon(
                              Icons.tune_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                            onPressed: _showPlayerOptions,
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: AppLocalizations.of(context)
                                .galleryViewerPrevious,
                            iconSize: 26,
                            color: widget.hasPrevious
                                ? Colors.white
                                : Colors.white30,
                            icon: const Icon(Icons.skip_previous_rounded),
                            onPressed: widget.hasPrevious
                                ? widget.onPrevious
                                : null,
                          ),
                          IconButton(
                            tooltip: AppLocalizations.of(context)
                                .galleryViewerRewind10,
                            iconSize: 30,
                            color: Colors.white,
                            icon: const Icon(Icons.replay_10_rounded),
                            onPressed: () => _seekRelative(-10),
                          ),
                          Semantics(
                            button: true,
                            label: val.isPlaying
                                ? AppLocalizations.of(context)
                                      .galleryViewerPause
                                : AppLocalizations.of(context)
                                      .galleryViewerPlay,
                            child: GestureDetector(
                              onTap: _togglePlay,
                              child: Container(
                                width: 60,
                                height: 60,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    // gradientEnd لا secondary: يبقى onAccent
                                    // فوق AA عند طرفي التدرّج معًا.
                                    colors: [
                                      GallerySunny.orange,
                                      GallerySunny.peach,
                                    ],
                                  ),
                                ),
                                child: Icon(
                                  val.isPlaying
                                      ? Icons.pause_rounded
                                      : _completed
                                      ? Icons.replay_rounded
                                      : Icons.play_arrow_rounded,
                                  color: GallerySunny.ink,
                                  size: 36,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: AppLocalizations.of(context)
                                .galleryViewerForward10,
                            iconSize: 30,
                            color: Colors.white,
                            icon: const Icon(Icons.forward_10_rounded),
                            onPressed: () => _seekRelative(10),
                          ),
                          IconButton(
                            tooltip: AppLocalizations.of(context).commonNext,
                            iconSize: 26,
                            color: widget.hasNext
                                ? Colors.white
                                : Colors.white30,
                            icon: const Icon(Icons.skip_next_rounded),
                            onPressed: widget.hasNext ? widget.onNext : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showPlayerOptions() async {
    final l10n = AppLocalizations.of(context);
    // قد تكون القائمة علّقت التشغيل قبل طلب الخيارات؛ النية ما زالت
    // تشغيلًا ما لم يوقف المستخدم صراحة أو اكتمل الفيديو.
    final wasPlaying =
        (_controller?.value.isPlaying ?? false) ||
        (widget.suspended && !_userPaused && !_completed);
    await _ensureDeviceVolume();
    await _controller?.pause();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: GallerySunny.night,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          // بالارتفاع الكامل المقيّد + تمرير: كل الخيارات تفضل متاحة في الوضع الأفقي
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.82,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.galleryViewerPlaybackOptions,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_deviceVolume != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.galleryViewerDeviceVolume,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _deviceVolume!.isMuted
                                    ? l10n.galleryViewerMuted
                                    : '${_deviceVolume!.index}/${_deviceVolume!.maxIndex} — ${l10n.galleryViewerDeviceVolumeSub}',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          _deviceVolume!.isMuted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          color: GallerySunny.orange,
                        ),
                      ],
                    ),
                    Slider(
                      value: _deviceVolume!.index.toDouble(),
                      min: 0,
                      max: _deviceVolume!.maxIndex.toDouble(),
                      divisions: _deviceVolume!.maxIndex,
                      activeColor: GallerySunny.orange,
                      inactiveColor: Colors.white24,
                      semanticFormatterCallback: (v) =>
                          '${l10n.galleryViewerDeviceVolume} ${v.round()}/${_deviceVolume!.maxIndex}',
                      onChanged: (v) async {
                        await _setDeviceVolumeIndex(v.round());
                        setSheet(() {});
                      },
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    l10n.galleryViewerPlaybackSpeed,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final sp in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                        ChoiceChip(
                          label: Text(
                            '${sp}x',
                            style: TextStyle(
                              color: _playbackSpeed == sp
                                  ? GallerySunny.ink
                                  : Colors.white70,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          selected: _playbackSpeed == sp,
                          selectedColor: GallerySunny.orange,
                          backgroundColor: GallerySunny.nightCard,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _playbackSpeed = sp);
                            _controller?.setPlaybackSpeed(sp);
                            _persistSettings();
                            setSheet(() {});
                          },
                        ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: GallerySunny.orange,
                    title: Text(
                      l10n.galleryViewerLoopVideo,
                      style: const TextStyle(color: Colors.white),
                    ),
                    value: _isLooping,
                    onChanged: (v) {
                      setState(() => _isLooping = v);
                      if (v) _completed = false;
                      _controller?.setLooping(v);
                      _persistSettings();
                      setSheet(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: GallerySunny.orange,
                    title: Text(
                      l10n.galleryViewerFillScreen,
                      style: const TextStyle(color: Colors.white),
                    ),
                    value: _isZoomFill,
                    onChanged: (v) {
                      setState(() => _isZoomFill = v);
                      _persistSettings();
                      setSheet(() {});
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.lock_outline_rounded,
                      color: Colors.white70,
                    ),
                    title: Text(
                      l10n.galleryViewerTouchLock,
                      style: const TextStyle(color: Colors.white),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      widget.onToggleLock();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted &&
        wasPlaying &&
        !_userPaused &&
        !_completed &&
        widget.isActivePage &&
        !widget.suspended) {
      await _controller?.play();
    }
  }
}
