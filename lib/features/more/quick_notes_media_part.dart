part of 'quick_notes_screen.dart';

// وسائط دفتر الثعلب: مخزن ملفات الصور والصوت داخل مجلد التطبيق
// الخاص، قناة الكاميرا والإملاء الأصلية، لوحة الرسم باليد،
// ومسجّل/مشغّل الورقة الصوتية بموجة حقيقية. جزء من مكتبة
// quick_notes_screen.dart حتى يشارك النموذج والألوان نفسها.

/// مجلد وسائط الدفتر وعمليات ملفاته. JSON يحمل الاسم فقط،
/// والمسار الكامل يُبنى هنا كل مرة.
class _NoteMediaStore {
  _NoteMediaStore._();

  static Future<Directory> dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/fox_notebook_media');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<File> fileFor(String name) async {
    final directory = await dir();
    return File('${directory.path}/$name');
  }

  /// نسخ ملف مختار/ملتقط إلى مجلد الدفتر باسم فريد، وإعادة الاسم.
  static Future<String?> importFile(String sourcePath, String prefix) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return null;
      final dot = sourcePath.lastIndexOf('.');
      final ext = dot > 0 && sourcePath.length - dot <= 8
          ? sourcePath.substring(dot).toLowerCase()
          : '.bin';
      final name =
          '${prefix}_${DateTime.now().millisecondsSinceEpoch}_'
          '${math.Random().nextInt(1 << 30)}$ext';
      final dest = await fileFor(name);
      await source.copy(dest.path);
      return name;
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:media-import');
      return null;
    }
  }

  static Future<void> deleteNames(Iterable<String> names) async {
    for (final name in names) {
      try {
        final file = await fileFor(name);
        if (await file.exists()) await file.delete();
      } catch (e) {
        ErrorLog.recordSwallowed(e, where: 'notes:media-delete');
      }
    }
  }

  /// نسخ وسائط ورقة عند عمل نسخة منها حتى لا تتشارك النسختان
  /// الملف نفسه فيحذفه حذف إحداهما من الأخرى.
  static Future<QuickNote> duplicateMedia(QuickNote note) async {
    final images = <String>[];
    for (final name in note.imageNames) {
      final file = await fileFor(name);
      final copied = await importFile(file.path, 'img');
      if (copied != null) images.add(copied);
    }
    String? audio;
    if (note.audioName != null) {
      final file = await fileFor(note.audioName!);
      audio = await importFile(file.path, 'aud');
    }
    return note.copyWith(imageNames: images, audioName: audio);
  }

  static Iterable<String> namesOf(QuickNote note) => [
    ...note.imageNames,
    if (note.audioName != null) note.audioName!,
  ];
}

/// قناة أصلية: كاميرا النظام والإملاء الصوتي (SpeechRecognizer).
class _NoteNative {
  _NoteNative._();

  static const _channel = MethodChannel('com.au7md.thalab_app/notes_media');

  /// مسار صورة ملتقطة في كاش التطبيق، أو null عند الإلغاء/الفشل.
  static Future<String?> takePhoto() async {
    try {
      return await _channel.invokeMethod<String>('camera');
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:camera');
      return null;
    }
  }

  /// إملاء صوتي بلغة الواجهة؛ النص النهائي أو null.
  static Future<String?> dictate(String localeTag) async {
    try {
      return await _channel.invokeMethod<String>('speech', {
        'locale': localeTag,
      });
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:speech');
      return null;
    }
  }
}

/// خلفية ورقة مسطّرة: خطوط أفقية خافتة وهامش جانبي كالدفتر.
class _RuledPaperPainter extends CustomPainter {
  const _RuledPaperPainter({
    required this.lineColor,
    required this.marginColor,
  });

  final Color lineColor;
  final Color marginColor;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    for (var y = 34.0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final margin = Paint()
      ..color = marginColor
      ..strokeWidth = 1.4;
    canvas.drawLine(
      Offset(size.width - 14, 0),
      Offset(size.width - 14, size.height),
      margin,
    );
  }

  @override
  bool shouldRepaint(_RuledPaperPainter old) =>
      old.lineColor != lineColor || old.marginColor != marginColor;
}

/// رسم خطوط الورقة على أي مساحة (معاينة البطاقة ولوحة الرسم).
class _StrokesPainter extends CustomPainter {
  const _StrokesPainter({required this.strokes, required this.paperColor});

  final List<QuickNoteStroke> strokes;
  final Color paperColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(Offset.zero & size, Paint());
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final paint = Paint()
        ..color = stroke.erase ? paperColor : Color(stroke.colorValue)
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path();
      final first = stroke.points.first;
      path.moveTo(first.dx * size.width, first.dy * size.height);
      if (stroke.points.length == 1) {
        path.lineTo(first.dx * size.width + 0.1, first.dy * size.height);
      }
      for (final point in stroke.points.skip(1)) {
        path.lineTo(point.dx * size.width, point.dy * size.height);
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StrokesPainter old) =>
      old.strokes != strokes || old.paperColor != paperColor;
}

/// موجة صوتية من مستويات محفوظة أو حية.
class _WavePainter extends CustomPainter {
  const _WavePainter({required this.levels, required this.color});

  final List<double> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (levels.isEmpty) return;
    final barWidth = size.width / (levels.length * 2 - 1);
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2, barWidth);
    for (var i = 0; i < levels.length; i++) {
      final x = i * barWidth * 2 + barWidth / 2;
      final h = math.max(3.0, levels[i].clamp(0.04, 1) * size.height);
      canvas.drawLine(
        Offset(x, (size.height - h) / 2),
        Offset(x, (size.height + h) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.levels != levels || old.color != color;
}

String _audioClock(int ms) {
  final total = (ms / 1000).round();
  final m = (total ~/ 60).toString();
  final s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// لوحة رسم كاملة: ألوان وقلم وفرشة وممحاة وتراجع وإعادة وحفظ.
/// تعيد الخطوط الجديدة أو null عند الخروج بلا حفظ.
class _DrawingScreen extends StatefulWidget {
  const _DrawingScreen({required this.initial});

  final List<QuickNoteStroke> initial;

  @override
  State<_DrawingScreen> createState() => _DrawingScreenState();
}

class _DrawingScreenState extends State<_DrawingScreen> {
  static const _palette = <Color>[
    Color(0xFF2B2118),
    Color(0xFFB5442C),
    Color(0xFFD9A514),
    Color(0xFF4A9A5C),
    Color(0xFF2C6E9B),
    Color(0xFF5B4396),
    Color(0xFFC2517A),
  ];

  late List<QuickNoteStroke> _strokes;
  final _redo = <QuickNoteStroke>[];
  List<Offset> _current = const [];
  Color _color = _palette.first;
  double _width = 3;
  bool _erase = false;
  bool _brush = false;

  @override
  void initState() {
    super.initState();
    _strokes = [...widget.initial];
  }

  int get _pointCount =>
      _strokes.fold(0, (sum, stroke) => sum + stroke.points.length);

  void _addPoint(Offset local, Size size) {
    if (_pointCount + _current.length >= quickNotesMaxStrokePoints) return;
    final point = Offset(
      (local.dx / size.width).clamp(0, 1),
      (local.dy / size.height).clamp(0, 1),
    );
    setState(() => _current = [..._current, point]);
  }

  void _endStroke() {
    if (_current.isEmpty) return;
    if (_strokes.length < quickNotesMaxStrokes) {
      _strokes = [
        ..._strokes,
        QuickNoteStroke(
          colorValue: _color.toARGB32(),
          width: _erase ? 22 : (_brush ? _width * 3.2 : _width),
          points: _current,
          erase: _erase,
        ),
      ];
      _redo.clear();
    }
    setState(() => _current = const []);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = ThalabPalette.isDark(context);
    final paper = dark ? const Color(0xFF241D16) : const Color(0xFFFFFBF2);
    final preview = [
      ..._strokes,
      if (_current.isNotEmpty)
        QuickNoteStroke(
          colorValue: _color.toARGB32(),
          width: _erase ? 22 : (_brush ? _width * 3.2 : _width),
          points: _current,
          erase: _erase,
        ),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => Navigator.maybePop(context),
                ),
                Expanded(
                  child: Text(
                    l10n.moreNotesKindDrawing,
                    style: TextStyle(
                      fontSize: ThalabType.title,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.moreNotesUndo,
                  icon: const Icon(Icons.undo_rounded),
                  onPressed: _strokes.isEmpty
                      ? null
                      : () => setState(() {
                          _redo.add(_strokes.last);
                          _strokes = _strokes.sublist(0, _strokes.length - 1);
                        }),
                ),
                IconButton(
                  tooltip: l10n.moreNotesRedo,
                  icon: const Icon(Icons.redo_rounded),
                  onPressed: _redo.isEmpty
                      ? null
                      : () => setState(() {
                          _strokes = [..._strokes, _redo.removeLast()];
                        }),
                ),
                IconButton(
                  tooltip: l10n.moreNotesClearDrawing,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: _strokes.isEmpty
                      ? null
                      : () => setState(() {
                          _redo.addAll(_strokes.reversed);
                          _strokes = const [];
                        }),
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 10),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (d) => _addPoint(d.localPosition, size),
                      onPanUpdate: (d) => _addPoint(d.localPosition, size),
                      onPanEnd: (_) => _endStroke(),
                      onPanCancel: _endStroke,
                      child: Container(
                        decoration: BoxDecoration(
                          color: paper,
                          borderRadius: BorderRadius.circular(ThalabRadius.lg),
                          border: Border.all(
                            color: ThalabPalette.border(context),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(ThalabRadius.lg),
                          child: CustomPaint(
                            painter: _StrokesPainter(
                              strokes: preview,
                              paperColor: paper,
                            ),
                            size: size,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final color in _palette)
                    Semantics(
                      button: true,
                      selected: !_erase && _color == color,
                      label: l10n.moreNotesColor,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() {
                          _color = color;
                          _erase = false;
                        }),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color,
                            border: Border.all(
                              color: !_erase && _color == color
                                  ? ThalabPalette.readable(
                                      context,
                                      MoreCornerColors.notes,
                                    )
                                  : Colors.transparent,
                              width: 2.6,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 14),
              child: Row(
                children: [
                  _drawTool(
                    icon: Icons.edit_rounded,
                    label: l10n.moreNotesPen,
                    selected: !_erase && !_brush,
                    onTap: () => setState(() {
                      _erase = false;
                      _brush = false;
                    }),
                  ),
                  _drawTool(
                    icon: Icons.brush_rounded,
                    label: l10n.moreNotesBrush,
                    selected: !_erase && _brush,
                    onTap: () => setState(() {
                      _erase = false;
                      _brush = true;
                    }),
                  ),
                  _drawTool(
                    icon: Icons.auto_fix_off_rounded,
                    label: l10n.moreNotesEraser,
                    selected: _erase,
                    onTap: () => setState(() => _erase = true),
                  ),
                  Expanded(
                    child: Slider(
                      value: _width,
                      min: 1.5,
                      max: 8,
                      divisions: 13,
                      onChanged: (v) => setState(() => _width = v),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, _strokes),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(l10n.commonSave),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawTool({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final readable = ThalabPalette.readable(context, MoreCornerColors.notes);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ChoiceChip(
        avatar: Icon(icon, size: 17),
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: readable.withValues(alpha: 0.22),
        side: BorderSide(
          color: selected ? readable : ThalabPalette.border(context),
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}

/// قسم الصوت داخل المحرر: تسجيل بموجة حية وعدّاد وإيقاف مؤقت،
/// تشغيل التسجيل المحفوظ، وإملاء يضيف الكلام المكتوب.
class _NoteAudioSection extends StatefulWidget {
  const _NoteAudioSection({
    required this.note,
    required this.onChanged,
    required this.onDictated,
  });

  final QuickNote note;
  final ValueChanged<QuickNote> onChanged;
  final ValueChanged<String> onDictated;

  @override
  State<_NoteAudioSection> createState() => _NoteAudioSectionState();
}

class _NoteAudioSectionState extends State<_NoteAudioSection> {
  final _player = AudioPlayer();
  Timer? _timer;
  Timer? _ampTimer;
  final _stopwatch = Stopwatch();
  bool _recording = false;
  bool _paused = false;
  bool _busy = false;
  bool _playing = false;
  bool _dictating = false;
  double _level = waveFloorLevel;
  List<double> _liveWave = const [];
  String? _recordName;

  @override
  void dispose() {
    _timer?.cancel();
    _ampTimer?.cancel();
    if (_recording) {
      AudioChannelHub.instance.invoke<bool>('cancelRecord');
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_busy || _recording) return;
    _busy = true;
    try {
      AudioChannelHub.instance.init();
      final granted =
          await AudioChannelHub.instance.invoke<bool>(
            'ensureRecordPermission',
          ) ??
          false;
      if (!mounted) return;
      if (!granted) {
        _toast(AppLocalizations.of(context).recorderMicPermission);
        return;
      }
      final name =
          'aud_${DateTime.now().millisecondsSinceEpoch}_'
          '${math.Random().nextInt(1 << 30)}.m4a';
      final file = await _NoteMediaStore.fileFor(name);
      if (!mounted) return;
      final ok =
          await AudioChannelHub.channel.invokeMethod<bool>('startRecord', {
            'path': file.path,
            'title': AppLocalizations.of(context).moreNotesKindAudio,
            'bitrate': 96000,
            'sampleRate': 44100,
          }) ??
          false;
      if (!mounted) return;
      if (!ok) {
        _toast(AppLocalizations.of(context).moreNotesAudioFailed);
        return;
      }
      _recordName = name;
      _stopwatch
        ..reset()
        ..start();
      setState(() {
        _recording = true;
        _paused = false;
        _liveWave = const [];
      });
      _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (mounted && _recording && !_paused) setState(() {});
      });
      _ampTimer = Timer.periodic(const Duration(milliseconds: 140), (_) async {
        if (!_recording || _paused) return;
        final raw =
            await AudioChannelHub.instance.invoke<int>('getAmplitude') ?? 0;
        if (!mounted || !_recording) return;
        _level = smoothWaveLevel(_level, amplitudeToWaveLevel(raw));
        setState(() {
          _liveWave = [..._liveWave, _level];
          if (_liveWave.length > 90) {
            _liveWave = _liveWave.sublist(_liveWave.length - 90);
          }
        });
      });
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:audio-start');
      if (mounted) _toast(AppLocalizations.of(context).moreNotesAudioFailed);
    } finally {
      _busy = false;
    }
  }

  Future<void> _togglePause() async {
    if (!_recording || _busy) return;
    _busy = true;
    try {
      final ok =
          await AudioChannelHub.instance.invoke<bool>(
            _paused ? 'resumeRecord' : 'pauseRecord',
          ) ??
          false;
      if (!ok || !mounted) return;
      if (_paused) {
        _stopwatch.start();
      } else {
        _stopwatch.stop();
      }
      setState(() => _paused = !_paused);
    } finally {
      _busy = false;
    }
  }

  Future<void> _stop() async {
    if (!_recording || _busy) return;
    _busy = true;
    try {
      _stopwatch.stop();
      final durationMs = _stopwatch.elapsedMilliseconds;
      final saved = await AudioChannelHub.channel.invokeMethod<String>(
        'stopRecordLocal',
      );
      _timer?.cancel();
      _ampTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _recording = false;
        _paused = false;
      });
      if (saved == null || saved.isEmpty || _recordName == null) {
        _toast(AppLocalizations.of(context).moreNotesAudioFailed);
        return;
      }
      final old = widget.note.audioName;
      widget.onChanged(
        widget.note.copyWith(
          kind: QuickNoteKind.audio,
          audioName: _recordName,
          audioDurationMs: durationMs,
          audioWave: _downsample(_liveWave),
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      if (old != null && old != _recordName) {
        await _NoteMediaStore.deleteNames([old]);
      }
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:audio-stop');
      if (mounted) {
        setState(() {
          _recording = false;
          _paused = false;
        });
        _toast(AppLocalizations.of(context).moreNotesAudioFailed);
      }
    } finally {
      _busy = false;
    }
  }

  List<double> _downsample(List<double> wave) {
    if (wave.length <= 48) return wave;
    final step = wave.length / 48;
    return [
      for (var i = 0; i < 48; i++)
        wave
            .sublist((i * step).floor(), ((i + 1) * step).ceil())
            .reduce(math.max),
    ];
  }

  Future<void> _togglePlay() async {
    final name = widget.note.audioName;
    if (name == null || _busy) return;
    _busy = true;
    try {
      if (_playing) {
        await _player.pause();
        if (mounted) setState(() => _playing = false);
        return;
      }
      final file = await _NoteMediaStore.fileFor(name);
      if (!await file.exists()) {
        if (mounted) _toast(AppLocalizations.of(context).moreNotesAudioFailed);
        return;
      }
      await _player.setFilePath(file.path);
      if (mounted) setState(() => _playing = true);
      await _player.play();
      if (mounted) setState(() => _playing = false);
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:audio-play');
      if (mounted) setState(() => _playing = false);
    } finally {
      _busy = false;
    }
  }

  Future<void> _dictate() async {
    if (_dictating || _recording) return;
    AudioChannelHub.instance.init();
    final granted =
        await AudioChannelHub.instance.invoke<bool>('ensureRecordPermission') ??
        false;
    if (!mounted) return;
    if (!granted) {
      _toast(AppLocalizations.of(context).recorderMicPermission);
      return;
    }
    setState(() => _dictating = true);
    final locale = Localizations.localeOf(context);
    final tag = locale.languageCode == 'ar' ? 'ar-EG' : 'en-US';
    final text = await _NoteNative.dictate(tag);
    if (!mounted) return;
    setState(() => _dictating = false);
    if (text == null || text.trim().isEmpty) {
      _toast(AppLocalizations.of(context).moreNotesDictateFailed);
      return;
    }
    widget.onDictated(text.trim());
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final note = widget.note;
    final readable = ThalabPalette.readable(context, MoreCornerColors.notes);
    final wave = _recording
        ? _liveWave
        : (note.audioWave.isEmpty
              ? const [0.3, 0.55, 0.4, 0.7, 0.45, 0.6, 0.35]
              : note.audioWave);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: ThalabPalette.card(context).withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(ThalabRadius.lg),
        border: Border.all(color: ThalabPalette.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _recording
                    ? Icons.fiber_manual_record_rounded
                    : Icons.graphic_eq_rounded,
                color: _recording ? const Color(0xFFB5442C) : readable,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _recording
                      ? (_paused
                            ? l10n.moreNotesRecordingPaused
                            : l10n.moreNotesRecording)
                      : (note.audioName == null
                            ? l10n.moreNotesKindAudio
                            : l10n.moreNotesAudioSaved),
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
              Text(
                _audioClock(
                  _recording
                      ? _stopwatch.elapsedMilliseconds
                      : note.audioDurationMs,
                ),
                style: TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.bold,
                  color: ThalabPalette.muted(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 42,
            width: double.infinity,
            child: CustomPaint(
              painter: _WavePainter(levels: wave, color: readable),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!_recording && note.audioName != null)
                FilledButton.icon(
                  onPressed: _togglePlay,
                  icon: Icon(
                    _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    _playing ? l10n.moreNotesPause : l10n.moreNotesPlay,
                  ),
                ),
              if (!_recording)
                FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.mic_rounded),
                  label: Text(
                    note.audioName == null
                        ? l10n.moreNotesRecord
                        : l10n.moreNotesReRecord,
                  ),
                ),
              if (_recording) ...[
                OutlinedButton.icon(
                  onPressed: _togglePause,
                  icon: Icon(
                    _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  ),
                  label: Text(
                    _paused ? l10n.moreNotesResume : l10n.moreNotesPause,
                  ),
                ),
                FilledButton.icon(
                  onPressed: _stop,
                  icon: const Icon(Icons.stop_rounded),
                  label: Text(l10n.moreNotesStopSave),
                ),
              ],
              OutlinedButton.icon(
                onPressed: _dictating || _recording ? null : _dictate,
                icon: Icon(
                  _dictating
                      ? Icons.hourglass_top_rounded
                      : Icons.record_voice_over_rounded,
                ),
                label: Text(l10n.moreNotesDictate),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
