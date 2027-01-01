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

  /// الفيديو مكبّر بإصبعين: الأب يقفل تمرير الصفحات حتى يتحرك
  /// الجزء المكبّر (pan) لا الصفحة التالية، كالصور تمامًا.
  final ValueChanged<bool> onZoomChanged;

  /// ترس الإعدادات صار في الشريط العلوي بجانب قائمة المزيد
  /// (طلب أحمد بعد تجريبي #104): الصفحة النشطة وحدها تسجّل
  /// فاتح ورقة خياراتها عند الأب، وتسحبه عند مغادرتها.
  final void Function(String assetId, VoidCallback? opener)
  onRegisterSettingsOpener;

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
    required this.onZoomChanged,
    required this.onRegisterSettingsOpener,
  });

  @override
  State<_CinematicVideoPage> createState() => _CinematicVideoPageState();
}

class _CinematicVideoPageState extends State<_CinematicVideoPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  VideoPlayerController? _controller;
  bool _isReady = false;
  bool _failed = false;

  /// فشل التهيئة/التشغيل نفسه (غالبًا صيغة غير مدعومة) لا غياب
  /// الملف: رسالته تذكر الصيغة صراحة (GAL-11).
  bool _unsupportedFormat = false;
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

  /// مغادرة التطبيق توقف الفيديو فورًا ولا استئناف عند العودة
  /// إلا بضغطة تشغيل (طلب أحمد)؛ البوابة تسدّ التشغيل التلقائي
  /// في كل مساراته حتى تلك الضغطة.
  final VideoBackgroundPauseGate _lifecycleGate = VideoBackgroundPauseGate();
  bool _completed = false;

  /// تكبير الفيديو بإصبعين وهو يعمل كأنه صورة: تحويل واحد
  /// للتكبير والتحريك، ونقرة مزدوجة أو زر يعيد الحجم الطبيعي.
  final TransformationController _zoomTc = TransformationController();
  late final AnimationController _zoomAnim;
  Animation<Matrix4>? _zoomTween;
  bool _videoZoomed = false;

  /// عدّاد الأصابع الحالية: إيماءة الإصبعين لا تُظهر ولا تخفي
  /// التحكم أبدًا — اللمسة الواحدة وحدها للتبديل.
  int _activePointers = 0;
  DateTime? _lastMultiTouchAt;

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
    _zoomAnim =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addListener(() {
          if (_zoomTween != null) _zoomTc.value = _zoomTween!.value;
        });
    // صفحة تُنشأ والتطبيق أصلًا في الخلفية: لا تشغيل تلقائي
    // عند اكتمال التهيئة ولا عند العودة، بل بضغطة المستخدم.
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null) _lifecycleGate.onLifecycle(lifecycle);
    if (widget.isActivePage) {
      widget.onRegisterSettingsOpener(widget.asset.id, _openSettingsFromTopBar);
    }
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
    // inactive/paused/hidden/detached: إيقاف فوري حتى والتطبيق
    // باقٍ في الذاكرة، وحفظ الموضع. resumed لا تشغّل شيئًا:
    // الاستئناف بضغطة تشغيل من المستخدم فقط (طلب أحمد).
    if (_lifecycleGate.onLifecycle(state)) {
      _controller?.pause();
      _persistPosition();
    }
  }

  /// فاتح ترس الشريط العلوي: لا يفتح إلا وهو الصفحة الحالية.
  void _openSettingsFromTopBar() {
    if (mounted && widget.isActivePage) _showPlayerOptions();
  }

  @override
  void didUpdateWidget(covariant _CinematicVideoPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActivePage != oldWidget.isActivePage ||
        widget.asset.id != oldWidget.asset.id) {
      widget.onRegisterSettingsOpener(
        widget.asset.id,
        widget.isActivePage ? _openSettingsFromTopBar : null,
      );
    }
    if (_controller != null && _isReady) {
      final shouldPlay =
          widget.isActivePage &&
          !widget.suspended &&
          !_userPaused &&
          !_completed &&
          _lifecycleGate.allowsAutoPlay;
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
    // مهلة صريحة (GAL-11): صيغة غير مدعومة قد لا ترمي أبدًا
    // فيدور مؤشر التحميل للأبد؛ عند المهلة/الفشل نتخلص من
    // المتحكم ونعرض رسالة الصيغة مع إعادة المحاولة.
    final init = await initializeVideoWithTimeout(ctrl.initialize);
    if (init.outcome != VideoInitOutcome.ready) {
      debugPrint('video init: ${init.outcome} ${init.error ?? ''}');
      await ctrl.dispose();
      if (mounted) {
        setState(() {
          _failed = true;
          _unsupportedFormat = true;
        });
      }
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
      _unsupportedFormat = false;
    });
    if (widget.isActivePage &&
        !widget.suspended &&
        !_userPaused &&
        _lifecycleGate.allowsAutoPlay) {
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
      _unsupportedFormat = true;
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
    // إعادة المحاولة ضغطة صريحة: نيتها التشغيل بعد الجاهزية.
    _lifecycleGate.onExplicitUserPlay();
    final old = _controller;
    _controller = null;
    _restored = false;
    _completed = false;
    setState(() {
      _failed = false;
      _unsupportedFormat = false;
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
      _lifecycleGate.onExplicitUserPlay();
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
    widget.onRegisterSettingsOpener(widget.asset.id, null);
    WidgetsBinding.instance.removeObserver(this);
    _seekHudTimer?.cancel();
    _pendingTapTimer?.cancel();
    _volumeHudTimer?.cancel();
    if (_reportedPlaying) widget.onPlayingChanged(false);
    _persistPosition();
    _zoomAnim.dispose();
    _zoomTc.dispose();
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
    // تدوير الشاشة يغيّر إطار العرض تحت التكبير: رجوع للحجم
    // الطبيعي حتى لا يضيع الجزء المكبّر خارج الشاشة.
    if (_videoZoomed) _resetZoom();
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

  // ───── تكبير الفيديو بإصبعين (كأنه صورة وهو يعمل) ─────

  void _setVideoZoomed(bool zoomed) {
    if (_videoZoomed == zoomed) return;
    if (mounted) {
      setState(() => _videoZoomed = zoomed);
    } else {
      _videoZoomed = zoomed;
    }
    widget.onZoomChanged(zoomed);
  }

  void _animateZoomTo(Matrix4 target) {
    if (ThalabMotion.reduced(context)) {
      _zoomAnim.stop();
      _zoomTc.value = target;
      return;
    }
    _zoomTween = Matrix4Tween(
      begin: _zoomTc.value,
      end: target,
    ).chain(CurveTween(curve: ThalabMotion.enter)).animate(_zoomAnim);
    _zoomAnim
      ..reset()
      ..forward();
  }

  /// إعادة الحجم الطبيعي: نقرة مزدوجة وهو مكبّر، أو زر الإعادة.
  void _resetZoom() {
    _animateZoomTo(Matrix4.identity());
    _setVideoZoomed(false);
    Haptics.lightImpact();
  }

  void _zoomInAt(Offset point) {
    const scale = 2.2;
    final m = Matrix4.identity()
      ..translateByDouble(
        -point.dx * (scale - 1),
        -point.dy * (scale - 1),
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
    _animateZoomTo(m);
    _setVideoZoomed(true);
    Haptics.lightImpact();
  }

  void _onZoomInteractionStart() {
    // بدء قرص/تحريك يلغي أي لمسة معلّقة: لا إظهار/إخفاء تحكم
    // ولا تشغيل/إيقاف من إيماءة الإصبعين.
    _pendingTapTimer?.cancel();
    _lastTapAt = null;
    _lastTapPosition = null;
  }

  void _onZoomInteractionUpdate() {
    // تفعيل التحريك أثناء القرص نفسه لا بعد انتهائه فقط.
    if (isVideoZoomedScale(_zoomTc.value.getMaxScaleOnAxis()) &&
        !_videoZoomed) {
      _setVideoZoomed(true);
    }
  }

  void _onZoomInteractionEnd() {
    if (isVideoZoomedScale(_zoomTc.value.getMaxScaleOnAxis())) {
      _setVideoZoomed(true);
    } else {
      // قرص انتهى قرب الحجم الطبيعي: رجوع ناعم له وفك قفل الصفحات.
      _animateZoomTo(Matrix4.identity());
      _setVideoZoomed(false);
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    _activePointers++;
    if (_activePointers >= 2) {
      _lastMultiTouchAt = DateTime.now();
      _onZoomInteractionStart();
      // قفل تمرير الصفحات من لحظة الإصبع الثاني حتى لا تسرق
      // الصفحةُ القرصَ قبل أن يبدأ التكبير فعليًا.
      widget.onZoomChanged(true);
    }
  }

  void _onPointerEnd(PointerEvent event) {
    if (_activePointers >= 2) _lastMultiTouchAt = DateTime.now();
    if (_activePointers > 0) _activePointers--;
    if (_activePointers == 0 && !_videoZoomed) {
      widget.onZoomChanged(false);
    }
  }

  /// لمسة بعد إيماءة إصبعين مباشرة ليست لمسة تبديل تحكم.
  bool get _tapSuppressedByPinch {
    if (_activePointers > 1) return true;
    final at = _lastMultiTouchAt;
    return at != null &&
        DateTime.now().difference(at) <= const Duration(milliseconds: 400);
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
    if (widget.isLocked || _videoZoomed || _activePointers > 1) return;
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
    if (widget.isLocked || !_volumeDragActive || _activePointers > 1) return;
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

  // ───── تحكم الفيديو كمحاكاة أحمد v3 ─────

  /// دائرة تحكم واحدة الأسلوب: لمس لا يقل عن 48 طولًا، ودائرة
  /// بصرية أصغر لزرّي ±10 حتى يكبر شريط التقدم ويسهل سحبه.
  Widget _controlCircle({
    required String tooltip,
    required VoidCallback onPressed,
    required Widget child,
    double touchWidth = 48,
    double visualSize = 48,
    bool highlighted = false,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: touchWidth,
          height: 48,
          child: Center(
            child: Material(
              color: Colors.white.withValues(alpha: 0.07),
              shape: CircleBorder(
                side: BorderSide(
                  color: highlighted
                      ? ThalabPalette.accent(context)
                      : Colors.white.withValues(alpha: 0.16),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  widget.onShowChrome();
                  onPressed();
                },
                child: SizedBox(
                  width: visualSize,
                  height: visualSize,
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controlTime(Duration d) {
    return SizedBox(
      width: 40,
      child: Text(
        _fmt(d),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFFD8C8A8),
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  /// شريط واسع بزرّي ±10 صغيرين بصريًا على طرفيه، ثم صف تنقل
  /// واحد: السرعة يسارًا والتدوير يمينًا بجانب السابق/التالي
  /// والتشغيل وسطًا — بلا صف سفلي كبير (طلب أحمد بعد #104؛
  /// ترس الإعدادات انتقل للشريط العلوي بجانب قائمة المزيد).
  /// الاتجاه ثابت LTR في العربي والإنجليزي معًا، والكل يختفي
  /// مع الكروم أثناء التشغيل ويعود بلمسة واحدة.
  Widget _buildVideoControls(VideoPlayerValue val, double maxMs, double posMs) {
    final l10n = AppLocalizations.of(context);
    final compact = MediaQuery.sizeOf(context).height < 500;
    final accent = ThalabPalette.accent(context);
    final playSize = compact ? 54.0 : 68.0;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _controlCircle(
                tooltip: l10n.galleryViewerRewind10,
                touchWidth: 48,
                visualSize: 32,
                onPressed: () => _seekRelative(-10),
                child: const Icon(
                  Icons.replay_10_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              _controlTime(
                _scrubMs == null
                    ? val.position
                    : Duration(milliseconds: _scrubMs!.toInt()),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 5,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 8.5,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 16,
                    ),
                    activeTrackColor: accent,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.white,
                  ),
                  child: Slider(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    value: (_scrubMs ?? posMs).clamp(0.0, maxMs),
                    min: 0,
                    max: maxMs,
                    // قارئ الشاشة يسمع «1:23» لا رقم مللي ثانية.
                    semanticFormatterCallback: (v) =>
                        '${l10n.galleryViewerSeek} ${_fmt(Duration(milliseconds: v.toInt()))}',
                    onChangeStart: (_) => widget.onShowChrome(),
                    onChanged: (v) {
                      widget.onShowChrome();
                      setState(() => _scrubMs = v);
                    },
                    onChangeEnd: (v) {
                      _cumulativeSeek.reset();
                      setState(() => _scrubMs = null);
                      if (v < maxMs - 1000) _completed = false;
                      _controller!.seekTo(Duration(milliseconds: v.toInt()));
                    },
                  ),
                ),
              ),
              _controlTime(val.duration),
              _controlCircle(
                tooltip: l10n.galleryViewerForward10,
                touchWidth: 48,
                visualSize: 32,
                onPressed: () => _seekRelative(10),
                child: const Icon(
                  Icons.forward_10_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 2 : 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _controlCircle(
                tooltip:
                    '${l10n.galleryViewerPlaybackSpeed} ${formatPlaybackSpeed(_playbackSpeed)}',
                visualSize: 44,
                highlighted: _playbackSpeed != 1.0,
                onPressed: _showSpeedSheet,
                child: Text(
                  formatPlaybackSpeed(_playbackSpeed),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(width: compact ? 4 : 10),
              IconButton(
                tooltip: l10n.galleryViewerPrevious,
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                iconSize: 28,
                color: widget.hasPrevious ? Colors.white : Colors.white30,
                icon: const Icon(Icons.skip_previous_rounded),
                onPressed: widget.hasPrevious ? widget.onPrevious : null,
              ),
              SizedBox(width: compact ? 10 : 18),
              Semantics(
                button: true,
                label: val.isPlaying
                    ? l10n.galleryViewerPause
                    : l10n.galleryViewerPlay,
                child: GestureDetector(
                  onTap: _togglePlay,
                  child: Container(
                    width: playSize,
                    height: playSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          accent,
                          ThalabPalette.accentSecondary(context),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.42),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Icon(
                      val.isPlaying
                          ? Icons.pause_rounded
                          : _completed
                          ? Icons.replay_rounded
                          : Icons.play_arrow_rounded,
                      color: ThalabPalette.ink,
                      size: compact ? 30 : 36,
                    ),
                  ),
                ),
              ),
              SizedBox(width: compact ? 10 : 18),
              IconButton(
                tooltip: l10n.commonNext,
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                iconSize: 28,
                color: widget.hasNext ? Colors.white : Colors.white30,
                icon: const Icon(Icons.skip_next_rounded),
                onPressed: widget.hasNext ? widget.onNext : null,
              ),
              SizedBox(width: compact ? 4 : 10),
              _controlCircle(
                tooltip: _isLandscape
                    ? l10n.galleryViewerPortraitView
                    : l10n.galleryViewerRotateScreen,
                visualSize: 44,
                onPressed: _toggleOrientation,
                child: Icon(
                  _isLandscape
                      ? Icons.stay_current_portrait_rounded
                      : Icons.screen_rotation_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ],
          ),
        ],
      ),
    );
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _unsupportedFormat
                    ? l10n.galleryViewerVideoUnsupportedFormat
                    : l10n.galleryViewerVideoPlayFailed,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _retryInit,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.commonRetry),
              style: OutlinedButton.styleFrom(
                foregroundColor: ThalabPalette.accent(context),
                side: BorderSide(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.6),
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
        child: CircularProgressIndicator(color: ThalabPalette.accent(context)),
      );
    }

    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          if (widget.isLocked || _tapSuppressedByPinch) return;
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
            // مكبّر: المزدوج يعيد الحجم الطبيعي من أي موضع. غير
            // مكبّر: الطرفان بحث ±10 والوسط تكبير عند النقطة.
            switch (videoDoubleTapAction(
              zoomed: _videoZoomed,
              dxFraction: details.localPosition.dx / size.width,
            )) {
              case VideoDoubleTapAction.resetZoom:
                _resetZoom();
              case VideoDoubleTapAction.zoomIn:
                _zoomInAt(details.localPosition);
              case VideoDoubleTapAction.seekBack:
                _seekRelative(-10);
              case VideoDoubleTapAction.seekForward:
                _seekRelative(10);
            }
            return;
          }
          _lastTapAt = now;
          _lastTapPosition = details.localPosition;
          _pendingTapTimer?.cancel();
          _pendingTapTimer = Timer(const Duration(milliseconds: 280), () {
            if (!mounted || widget.isLocked || _tapSuppressedByPinch) return;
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
        // وهو مكبّر يملك الإصبعُ تحريكَ الجزء المكبّر، فلا
        // مُعرّف سحب صوت ينازعه؛ يعود فور إعادة الحجم الطبيعي.
        onVerticalDragStart: _videoZoomed ? null : _onVerticalDragStart,
        onVerticalDragUpdate: _videoZoomed ? null : _onVerticalDragUpdate,
        onVerticalDragEnd: _videoZoomed ? null : _onVerticalDragEnd,
        onVerticalDragCancel: _videoZoomed ? null : _onVerticalDragCancel,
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
                Positioned.fill(
                  child: InteractiveViewer(
                    transformationController: _zoomTc,
                    minScale: 1.0,
                    maxScale: 4.0,
                    clipBehavior: Clip.hardEdge,
                    panEnabled: _videoZoomed && !widget.isLocked,
                    scaleEnabled: !widget.isLocked,
                    onInteractionStart: (_) => _onZoomInteractionStart(),
                    onInteractionUpdate: (_) => _onZoomInteractionUpdate(),
                    onInteractionEnd: (_) => _onZoomInteractionEnd(),
                    child: SizedBox.expand(
                      child: FittedBox(
                        fit: _isZoomFill ? BoxFit.cover : BoxFit.contain,
                        child: SizedBox(
                          width: val.size.width == 0 ? 1080 : val.size.width,
                          height: val.size.height == 0 ? 1920 : val.size.height,
                          child: VideoPlayer(_controller!),
                        ),
                      ),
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
                          color: ThalabPalette.accent(context),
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
                                ThalabPalette.accent(context),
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
                        color: ThalabPalette.accent(context),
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
                            colors: [
                              ThalabPalette.accent(context),
                              ThalabPalette.accentSecondary(context),
                            ],
                          ),
                        ),
                        child: Icon(
                          Icons.replay_rounded,
                          color: ThalabPalette.ink,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                if (_videoZoomed && !widget.isLocked)
                  PositionedDirectional(
                    top: MediaQuery.of(context).padding.top + 72,
                    end: 16,
                    child: _controlCircle(
                      tooltip: AppLocalizations.of(context)
                          .galleryViewerResetZoom,
                      onPressed: _resetZoom,
                      child: const Icon(
                        Icons.zoom_out_map_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                  ),
                if (widget.chromeVisible && !widget.isLocked)
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 90 + MediaQuery.of(context).padding.bottom,
                    child: _buildVideoControls(val, maxMs, posMs),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
