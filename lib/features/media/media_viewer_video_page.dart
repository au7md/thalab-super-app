part of 'media_viewer_screen.dart';

/// صفحة الفيديو السينمائية — اتقصّت من media_viewer_screen.dart زي ما هي.
class _CinematicVideoPage extends StatefulWidget {
  final AssetEntity asset;
  final bool isActivePage;
  final bool chromeVisible;
  final bool isLocked;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback onToggleChrome;
  final VoidCallback onToggleLock;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpenEditor;

  const _CinematicVideoPage({
    super.key, // <--- تم إضافة هذا السطر هنا لحل المشكلة
    required this.asset,
    required this.isActivePage,
    required this.chromeVisible,
    required this.isLocked,
    required this.hasPrevious,
    required this.hasNext,
    required this.onToggleChrome,
    required this.onToggleLock,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenEditor,
  });

  @override
  State<_CinematicVideoPage> createState() => _CinematicVideoPageState();
}
class _CinematicVideoPageState extends State<_CinematicVideoPage>
    with WidgetsBindingObserver {
  static const MethodChannel _volumeChannel =
      MethodChannel('com.au7md.thalab_app/system_volume');

  VideoPlayerController? _controller;
  bool _isReady = false;
  bool _failed = false;
  bool _isLandscape = false;
  bool _isZoomFill = false;
  double _playbackSpeed = 1.0;
  bool _isLooping = false;

  double _currentVolume = 0.5;
  bool _showVolumeHud = false;
  String _seekHudText = '';

  // استكمال التشغيل: موضع كل فيديو محفوظ بمفتاح خاص به
  SharedPreferences? _prefs;
  int _lastSavedMs = 0;
  bool _wasPlaying = false;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPrefs();
    _initVolume();
    _initVideo();
  }

  Future<void> _loadPrefs() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('video prefs: $e');
    }
  }

  String get _posKey => 'video_pos_${widget.asset.id}';

  Future<SharedPreferences?> _prefsOrLoad() async {
    var prefs = _prefs;
    if (prefs != null) return prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
    } catch (_) {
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
      _persistPosition();
    }
  }

  Future<void> _initVolume() async {
    try {
      final vol = await _volumeChannel.invokeMethod<double>('getVolume');
      if (mounted && vol != null) {
        setState(() => _currentVolume = vol.clamp(0.0, 1.0));
      }
    } catch (e) {
      debugPrint('media_viewer:596: $e');
    }
  }

  @override
  void didUpdateWidget(covariant _CinematicVideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller != null && _isReady) {
      if (!widget.isActivePage && _controller!.value.isPlaying) {
        _controller!.pause();
      } else if (widget.isActivePage && !oldWidget.isActivePage) {
        _controller!.play();
      }
    }
  }

  Future<void> _initVideo() async {
    final file = await widget.asset.file;
    if (file == null || !mounted) return;

    final ctrl = VideoPlayerController.file(file);
    try {
      await ctrl.initialize();
    } catch (e) {
      debugPrint('video init: $e');
      await ctrl.dispose();
      if (mounted) setState(() => _failed = true);
      return;
    }
    ctrl.setLooping(_isLooping);
    await _restorePosition(ctrl);
    if (widget.isActivePage) {
      await ctrl.play();
    }
    ctrl.addListener(() {
      if (mounted) setState(() {});
      final v = ctrl.value;
      if (_wasPlaying && !v.isPlaying) _persistPosition();
      _wasPlaying = v.isPlaying;
      if (v.isPlaying &&
          (v.position.inMilliseconds - _lastSavedMs).abs() >= 3000) {
        _persistPosition();
      }
    });

    if (mounted) {
      setState(() {
        _controller = ctrl;
        _isReady = true;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _persistPosition();
    _controller?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _seekRelative(int seconds) {
    if (_controller == null || !_isReady) return;
    final current = _controller!.value.position;
    final total = _controller!.value.duration;
    final targetMs = (current.inMilliseconds + seconds * 1000)
        .clamp(0, total.inMilliseconds);
    _controller!.seekTo(Duration(milliseconds: targetMs));
    setState(() {
      _seekHudText = AppLocalizations.of(context)
          .galleryViewerSeekSeconds(seconds > 0 ? '+$seconds' : '$seconds');
    });
    Future.delayed(const Duration(milliseconds: 650), () {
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
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (widget.isLocked) return;
    final screenH = MediaQuery.of(context).size.height;
    final delta = -details.delta.dy / (screenH * 0.55);
    final nextVol = (_currentVolume + delta).clamp(0.0, 1.0);
    setState(() {
      _currentVolume = nextVol;
      _showVolumeHud = true;
    });
    try {
      _volumeChannel.invokeMethod('setVolume', {'volume': nextVol});
    } catch (e) {
      debugPrint('media_viewer:685: $e');
    }
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _showVolumeHud = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Center(
        child: Text(
            AppLocalizations.of(context).galleryViewerVideoPlayFailed,
            style: const TextStyle(color: Colors.white70)),
      );
    }
    if (!_isReady || _controller == null) {
      return Center(
        child: CircularProgressIndicator(color: ThalabTheme.foxOrange),
      );
    }

    final val = _controller!.value;
    final maxMs = val.duration.inMilliseconds.toDouble().clamp(1.0, double.infinity);
    final posMs = val.position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!widget.isLocked) widget.onToggleChrome();
      },
      onDoubleTapDown: (details) {
        if (widget.isLocked) return;
        final w = MediaQuery.of(context).size.width;
        if (details.localPosition.dx < w * 0.45) {
          _seekRelative(-10);
        } else {
          _seekRelative(10);
        }
      },
      onVerticalDragUpdate: _onVerticalDragUpdate,
      onVerticalDragEnd: _onVerticalDragEnd,
      child: Stack(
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

          if (_showVolumeHud)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _currentVolume == 0
                        ? Icons.volume_off_rounded
                        : _currentVolume < 0.5
                            ? Icons.volume_down_rounded
                            : Icons.volume_up_rounded,
                    color: ThalabTheme.foxOrange,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 110,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: _currentVolume,
                        minHeight: 6,
                        backgroundColor: Colors.white24,
                        valueColor: AlwaysStoppedAnimation(ThalabTheme.foxOrange),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${(_currentVolume * 100).round()}%',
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
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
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
                      Text(_fmt(val.position),
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2.5,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
                            activeTrackColor: ThalabTheme.foxOrange,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.white,
                          ),
                          child: Slider(
                            value: posMs,
                            min: 0,
                            max: maxMs,
                            // قارئ الشاشة يسمع «1:23» لا رقم مللي ثانية.
                            semanticFormatterCallback: (v) =>
                                '${AppLocalizations.of(context).galleryViewerSeek} ${_fmt(Duration(milliseconds: v.toInt()))}',
                            onChanged: (v) => _controller!.seekTo(Duration(milliseconds: v.toInt())),
                          ),
                        ),
                      ),
                      Text(_fmt(val.duration),
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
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
                        tooltip: AppLocalizations.of(context).galleryViewerPlaybackOptions,
                        icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 22),
                        onPressed: _showPlayerOptions,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: AppLocalizations.of(context).galleryViewerPrevious,
                        iconSize: 26,
                        color: widget.hasPrevious ? Colors.white : Colors.white30,
                        icon: const Icon(Icons.skip_previous_rounded),
                        onPressed: widget.hasPrevious ? widget.onPrevious : null,
                      ),
                      IconButton(
                        tooltip: AppLocalizations.of(context).galleryViewerRewind10,
                        iconSize: 30,
                        color: Colors.white,
                        icon: const Icon(Icons.replay_10_rounded),
                        onPressed: () => _seekRelative(-10),
                      ),
                      Semantics(
                        button: true,
                        label: val.isPlaying
                            ? AppLocalizations.of(context).galleryViewerPause
                            : AppLocalizations.of(context).galleryViewerPlay,
                        child: GestureDetector(
                          onTap: () => val.isPlaying
                              ? _controller!.pause()
                              : _controller!.play(),
                        child: Container(
                          width: 60,
                          height: 60,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              // gradientEnd لا secondary: يبقى onAccent
                              // فوق AA عند طرفي التدرّج معًا.
                              colors: [
                                ThalabTheme.foxOrange,
                                ThemeController.instance.accent.value
                                    .gradientEnd
                              ],
                            ),
                          ),
                          child: Icon(
                              val.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: ThalabTheme.onAccent,
                              size: 36,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: AppLocalizations.of(context).galleryViewerForward10,
                        iconSize: 30,
                        color: Colors.white,
                        icon: const Icon(Icons.forward_10_rounded),
                        onPressed: () => _seekRelative(10),
                      ),
                      IconButton(
                        tooltip: AppLocalizations.of(context).commonNext,
                        iconSize: 26,
                        color: widget.hasNext ? Colors.white : Colors.white30,
                        icon: const Icon(Icons.skip_next_rounded),
                        onPressed: widget.hasNext ? widget.onNext : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _showPlayerOptions() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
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
                Text(l10n.galleryViewerPlaybackOptions,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 14),
                Text(l10n.galleryViewerPlaybackSpeed,
                    style:
                        const TextStyle(color: Colors.white60, fontSize: 12.5)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final sp in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                      ChoiceChip(
                        label: Text('${sp}x',
                            style: TextStyle(
                                color: _playbackSpeed == sp ? ThalabTheme.onAccent : Colors.white70,
                                fontWeight: FontWeight.bold)),
                        selected: _playbackSpeed == sp,
                        selectedColor: ThalabTheme.foxOrange,
                        backgroundColor: const Color(0xFF2B2B2B),
                        showCheckmark: false,
                        onSelected: (_) {
                          setState(() => _playbackSpeed = sp);
                          _controller?.setPlaybackSpeed(sp);
                          setSheet(() {});
                        },
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: ThalabTheme.foxOrange,
                  title: Text(l10n.galleryViewerLoopVideo, style: const TextStyle(color: Colors.white)),
                  value: _isLooping,
                  onChanged: (v) {
                    setState(() => _isLooping = v);
                    _controller?.setLooping(v);
                    setSheet(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: ThalabTheme.foxOrange,
                  title: Text(l10n.galleryViewerFillScreen, style: const TextStyle(color: Colors.white)),
                  value: _isZoomFill,
                  onChanged: (v) {
                    setState(() => _isZoomFill = v);
                    setSheet(() {});
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.lock_outline_rounded, color: Colors.white70),
                  title: Text(l10n.galleryViewerTouchLock, style: const TextStyle(color: Colors.white)),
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
  }
}
