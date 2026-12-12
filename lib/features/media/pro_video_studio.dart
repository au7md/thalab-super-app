part of 'media_viewer_screen.dart';

class _ProVideoStudioScreen extends StatefulWidget {
  final File videoFile;
  const _ProVideoStudioScreen({required this.videoFile});

  @override
  State<_ProVideoStudioScreen> createState() => _ProVideoStudioScreenState();
}

class _ProVideoStudioScreenState extends State<_ProVideoStudioScreen> {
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
  double _progress = 0;
  String _exportLabel = '';

  static const List<String> _aspectLabels = [
    'حر',
    'أصلي',
    '1:1',
    '4:3',
    '3:4',
    '16:9',
    '9:16'
  ];
  static const _videoEditChannel =
      MethodChannel('com.au7md.thalab_app/video_edit');

  @override
  void initState() {
    super.initState();
    _videoEditChannel.setMethodCallHandler((call) async {
      if (call.method == 'progress' && mounted) {
        final v = (call.arguments as num).toDouble() / 100.0;
        setState(() => _progress = v.clamp(0.0, 1.0));
      }
    });
    _init();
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
    final secs = (_controller.value.duration.inMilliseconds / 1000.0)
        .clamp(1.0, double.infinity);
    await _controller.play();
    _controller.addListener(() {
      if (!mounted) return;
      final cur = _controller.value.position.inMilliseconds / 1000.0;
      if (_controller.value.isPlaying && cur >= _endSec) {
        _controller.seekTo(Duration(milliseconds: (_startSec * 1000).toInt()));
      }
      setState(() {});
    });
    if (mounted) {
      setState(() {
        _totalSec = secs;
        _endSec = secs;
        _ready = true;
      });
    }
  }

  @override
  void dispose() {
    _videoEditChannel.setMethodCallHandler(null);
    if (_controllerCreated) _controller.dispose();
    super.dispose();
  }

  String _fmtSec(double s) {
    final mins = (s ~/ 60).toString().padLeft(2, '0');
    final secs = (s.toInt() % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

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
      final nr = _normRatio;
      if (nr == null) {
        _videoCropRect = const Rect.fromLTWH(0, 0, 1, 1);
        return;
      }
      double w, h;
      if (nr >= 1) {
        w = 1;
        h = 1 / nr;
      } else {
        h = 1;
        w = nr;
      }
      _videoCropRect =
          Rect.fromCenter(center: const Offset(0.5, 0.5), width: w, height: h);
    });
  }

  void _rotate(int dir) {
    setState(() {
      _quarter = (_quarter + dir) % 4;
      if (_quarter < 0) _quarter += 4;
      _videoCropRect = const Rect.fromLTWH(0, 0, 1, 1);
    });
    if (_aspectIdx != 0) _applyAspect(_aspectIdx);
  }

  bool get _cropIsFull =>
      _videoCropRect.left <= 0.001 &&
      _videoCropRect.top <= 0.001 &&
      _videoCropRect.right >= 0.999 &&
      _videoCropRect.bottom >= 0.999;

  bool get _hasTrim => _startSec > 0.05 || _endSec < _totalSec - 0.05;
  bool get _hasEdits =>
      _hasTrim || !_cropIsFull || _quarter != 0 || _flipVideoH;

  // ───── التصدير عبر Media3 ─────
  Future<String?> _runNativeTrim({
    required String outputPath,
    required bool audioOnly,
  }) async {
    try {
      final crop = (!audioOnly && !_cropIsFull)
          ? [
              _videoCropRect.left,
              _videoCropRect.top,
              _videoCropRect.right,
              _videoCropRect.bottom
            ]
          : null;
      return await _videoEditChannel.invokeMethod<String>('trim', {
        'input': widget.videoFile.path,
        'output': outputPath,
        'startMs': (_startSec * 1000).round(),
        'endMs': (_endSec * 1000).round(),
        'audioOnly': audioOnly,
        'quarter': audioOnly ? 0 : _quarter,
        'flip': audioOnly ? false : _flipVideoH,
        'crop': crop,
      });
    } on PlatformException catch (e) {
      if (mounted && e.code != 'cancelled') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'تعذّر إتمام العملية')),
        );
      }
      return null;
    }
  }

  void _beginExport(String label) {
    _controller.pause();
    setState(() {
      _exporting = true;
      _progress = 0;
      _exportLabel = label;
    });
  }

  Future<void> _exportVideo() async {
    if (_exporting) return;
    if (!_hasEdits) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا توجد تعديلات لحفظها')),
      );
      return;
    }
    if (_endSec - _startSec < 0.5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('المدة المحددة قصيرة جدًا')),
      );
      return;
    }
    _beginExport('جاري معالجة الفيديو...');
    File? tmpFile;
    try {
      final dir = await getTemporaryDirectory();
      final out =
          '${dir.path}/Thalab_Clip_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final result = await _runNativeTrim(outputPath: out, audioOnly: false);
      if (result == null) return;
      tmpFile = File(result);
      final saved = await PhotoManager.editor.saveVideo(
        tmpFile,
        title: 'Thalab_Clip_${DateTime.now().millisecondsSinceEpoch}.mp4',
        relativePath: 'Movies/Thalab',
      );
      MediaEvents.savedAsset(saved);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('تم حفظ الفيديو المعدّل كنسخة جديدة في ألبوم Thalab ✓')),
        );
        Navigator.pop<AssetEntity?>(context, saved);
      }
    } catch (e) {
      debugPrint('studio export: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذّر حفظ الفيديو: $e')));
      }
    } finally {
      try {
        if (tmpFile != null && await tmpFile.exists()) await tmpFile.delete();
      } catch (_) {}
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportAudio() async {
    if (_exporting) return;
    _beginExport('جاري استخراج الصوت...');
    try {
      final dir = await getApplicationDocumentsDirectory();
      final audioDir = Directory('${dir.path}/extracted_audios');
      if (!await audioDir.exists()) await audioDir.create(recursive: true);
      final out =
          '${audioDir.path}/Thalab_Audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
      // يحترم الجزء المحدد من الفيديو (البداية/النهاية)
      final result = await _runNativeTrim(outputPath: out, audioOnly: true);
      if (result != null) {
        // قسم الموسيقى يقرأ مجلد extracted_audios — لازم يحدّث مكتبته فورًا
        try {
          await MusicController.instance.loadLibrary(silent: true);
        } catch (e) {
          debugPrint('audio extract reload: $e');
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('تم استخراج الصوت وحفظه في قسم الموسيقى ✓')),
          );
        }
      }
    } catch (e) {
      debugPrint('audio extract: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر استخراج الصوت: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _cancelExport() async {
    try {
      await _videoEditChannel.invokeMethod('cancel');
    } catch (_) {}
  }

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('تجاهل التعديلات؟',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        content: const Text('لديك تعديلات غير محفوظة وستضيع لو خرجت الآن.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('متابعة التعديل')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تجاهل',
                style: TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold)),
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
            aspectRatio: _srcAspect, child: VideoPlayer(_controller)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentPosSec = _ready
        ? (_controller.value.position.inMilliseconds / 1000.0)
            .clamp(0.0, _totalSec)
        : 0.0;

    return PopScope(
      canPop: !_hasEdits || _exporting,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF101010),
        appBar: AppBar(
          backgroundColor: const Color(0xFF101010),
          iconTheme: const IconThemeData(color: Colors.white),
          title: const Text('استوديو تحرير الفيديو',
              style: TextStyle(color: Colors.white, fontSize: 16)),
          actions: [
            TextButton.icon(
              onPressed: (_ready && !_exporting) ? _exportVideo : null,
              icon: Icon(Icons.check_rounded, color: ThalabTheme.foxOrange),
              label: Text(
                'حفظ',
                style: TextStyle(
                  color: ThalabTheme.foxOrange,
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
                ? const Center(
                    child: Text('تعذّر فتح هذا الفيديو للتحرير',
                        style: TextStyle(color: Colors.white70)))
                : !_ready
                    ? Center(
                        child: CircularProgressIndicator(
                            color: ThalabTheme.foxOrange))
                    : _buildEditor(currentPosSec),
            if (_exporting) _exportOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _exportOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.78),
        alignment: Alignment.center,
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(24),
            border:
                Border.all(color: ThalabTheme.foxOrange.withValues(alpha: 0.4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FoxMascot(
                  size: 64, mood: FoxMood.listening, showBadge: false),
              const SizedBox(height: 14),
              Text(_exportLabel,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15)),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 8,
                  backgroundColor: Colors.white12,
                  color: ThalabTheme.foxOrange,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                  _progress > 0
                      ? '\u200E${(_progress * 100).round()}%'
                      : 'يتم التحضير...',
                  style: const TextStyle(color: Colors.white60, fontSize: 12)),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _cancelExport,
                child: const Text('إلغاء',
                    style: TextStyle(color: Colors.redAccent)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(double currentPosSec) {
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
                icon: Icon(
                  _controller.value.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                  color: Colors.white,
                  size: 36,
                ),
                onPressed: () {
                  _controller.value.isPlaying
                      ? _controller.pause()
                      : _controller.play();
                },
              ),
              IconButton(
                tooltip: 'إعادة من بداية التحديد',
                icon: const Icon(Icons.replay_rounded,
                    color: Colors.white70, size: 22),
                onPressed: () {
                  _controller.seekTo(
                      Duration(milliseconds: (_startSec * 1000).toInt()));
                  _controller.play();
                },
              ),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
              18, 14, 18, 18 + MediaQuery.of(context).padding.bottom),
          decoration: const BoxDecoration(
            color: Color(0xFF1A1A1A),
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
                    label: 'قص المدة',
                    selected: _studioTab == 0,
                    onTap: () => setState(() => _studioTab = 0),
                  ),
                  _ToolTabBtn(
                    icon: Icons.crop_rounded,
                    label: 'قص الأطراف',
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
    final currentPosSec = (_controller.value.position.inMilliseconds / 1000.0)
        .clamp(0.0, _totalSec);
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _TimeBadge(label: 'البداية', time: _fmtSec(_startSec)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: ThalabTheme.foxOrange.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'المدة: ${_fmtSec(_endSec - _startSec)}',
              style: TextStyle(
                color: ThalabTheme.foxOrange,
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
          ),
          _TimeBadge(label: 'النهاية', time: _fmtSec(_endSec)),
        ],
      ),
      const SizedBox(height: 12),
      _FilmstripTimelineTrimmer(
        totalSeconds: _totalSec,
        startSeconds: _startSec,
        endSeconds: _endSec,
        currentSeconds: currentPosSec,
        onChanged: (newStart, newEnd) {
          setState(() {
            _startSec = newStart;
            _endSec = newEnd;
          });
          _controller.seekTo(Duration(milliseconds: (newStart * 1000).toInt()));
        },
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white24),
            minimumSize: const Size(0, 44),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _exporting ? null : _exportAudio,
          icon: Icon(Icons.audiotrack_rounded,
              color: ThalabTheme.foxOrange, size: 19),
          label: const Text('استخراج الصوت (من الجزء المحدد)'),
        ),
      ),
    ];
  }

  List<Widget> _cropTools() {
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'إعادة الإطار',
            icon: const Icon(Icons.crop_free_rounded, color: Colors.white),
            onPressed: () => setState(() {
              _videoCropRect = const Rect.fromLTWH(0, 0, 1, 1);
              _quarter = 0;
              _flipVideoH = false;
              _aspectIdx = 0;
            }),
          ),
          IconButton(
            tooltip: 'تدوير لليسار',
            icon: const Icon(Icons.rotate_left_rounded, color: Colors.white),
            onPressed: () => _rotate(-1),
          ),
          IconButton(
            tooltip: 'قلب أفقي',
            icon: Icon(Icons.flip_rounded,
                color: _flipVideoH ? ThalabTheme.foxOrange : Colors.white),
            onPressed: () => setState(() => _flipVideoH = !_flipVideoH),
          ),
          IconButton(
            tooltip: 'تدوير لليمين',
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
          itemCount: _aspectLabels.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, idx) {
            final active = _aspectIdx == idx;
            return ChoiceChip(
              label: Text(
                _aspectLabels[idx],
                style: TextStyle(
                  color: active ? Colors.white : Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              selected: active,
              selectedColor: ThalabTheme.foxOrange,
              backgroundColor: const Color(0xFF282828),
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
  final double totalSeconds;
  final double startSeconds;
  final double endSeconds;
  final double currentSeconds;
  final void Function(double start, double end) onChanged;

  const _FilmstripTimelineTrimmer({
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
                  color: const Color(0xFF2A2A2A),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    18,
                    (_) => Container(
                        width: 1.5, height: 22, color: Colors.white12),
                  ),
                ),
              ),
              Positioned(
                left: startX,
                width: (endX - startX + handleW * 2).clamp(handleW * 2, w),
                height: 50,
                child: Container(
                  decoration: BoxDecoration(
                    color: ThalabTheme.foxOrange.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: ThalabTheme.foxOrange, width: 2.5),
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
                      BoxShadow(color: Colors.black54, blurRadius: 3)
                    ],
                  ),
                ),
              ),
              Positioned(
                left: startX,
                width: handleW + 8,
                height: 50,
                child: GestureDetector(
                  onHorizontalDragUpdate: (d) {
                    final deltaSec = (d.delta.dx / usableW) * totalSeconds;
                    final nextStart =
                        (startSeconds + deltaSec).clamp(0.0, endSeconds - 1.0);
                    onChanged(nextStart, endSeconds);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange,
                      borderRadius:
                          BorderRadius.horizontal(left: Radius.circular(10)),
                    ),
                    child: const Icon(Icons.drag_indicator_rounded,
                        color: Colors.white, size: 15),
                  ),
                ),
              ),
              Positioned(
                left: endX + handleW - 8,
                width: handleW + 8,
                height: 50,
                child: GestureDetector(
                  onHorizontalDragUpdate: (d) {
                    final deltaSec = (d.delta.dx / usableW) * totalSeconds;
                    final nextEnd = (endSeconds + deltaSec)
                        .clamp(startSeconds + 1.0, totalSeconds);
                    onChanged(startSeconds, nextEnd);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange,
                      borderRadius:
                          BorderRadius.horizontal(right: Radius.circular(10)),
                    ),
                    child: const Icon(Icons.drag_indicator_rounded,
                        color: Colors.white, size: 15),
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
        Text('$label: ',
            style: const TextStyle(color: Colors.white60, fontSize: 12)),
        Text(time,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13)),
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
    final c = selected ? Colors.white : Colors.white60;
    return InkWell(
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
                )
              : null,
          borderRadius: BorderRadius.circular(18),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: ThalabTheme.foxOrange.withValues(alpha: 0.35),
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
            Text(label,
                style: TextStyle(
                    color: c, fontSize: 11.5, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final String label;
  final String value;
  const _InfoLine({required this.label, required this.value});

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
              style:
                  const TextStyle(color: ThalabTheme.mutedSlate, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
