import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // <--- تم إضافة هذا السطر لحل مشكلة ValueListenable
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'audio_channel_hub.dart';

/// لقطة من حالة التحرير للتراجع (Undo).
class _EditSnapshot {
  final String path;
  final double total;
  final double start;
  final double end;
  const _EditSnapshot({
    required this.path,
    required this.total,
    required this.start,
    required this.end,
  });
}

/// استوديو القص والتحرير: موجة صوتية حقيقية، مقابض سحب، ضبط دقيق بالجزء من الثانية،
/// تشغيل بطيء للقص الدقيق، تراجع متعدد، وعلامات التسجيل المرجعية.
class AudioTrimmerStudioScreen extends StatefulWidget {
  final String filePath;
  final String initialTitle;

  const AudioTrimmerStudioScreen({
    super.key,
    required this.filePath,
    required this.initialTitle,
  });

  @override
  State<AudioTrimmerStudioScreen> createState() =>
      _AudioTrimmerStudioScreenState();
}

class _AudioTrimmerStudioScreenState extends State<AudioTrimmerStudioScreen> {
  static const int _bars = 96;
  static const double _minGap = 0.2;

  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<double> _pos = ValueNotifier<double>(0.0);
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;

  late String _working;
  final List<_EditSnapshot> _undo = <_EditSnapshot>[];
  final List<String> _tempFiles = <String>[];

  bool _ready = false;
  bool _busy = false;
  bool _playing = false;
  bool _loop = true;
  String _busyLabel = '';
  String? _loadError;

  double _total = 1.0;
  double _start = 0.0;
  double _end = 1.0;
  double _speed = 1.0;
  List<double> _wave = <double>[];
  List<int> _bookmarks = <int>[];
  String? _drag;

  bool get _hasEdits => _undo.isNotEmpty;
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _border =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;

  @override
  void initState() {
    super.initState();
    _working = widget.filePath;
    _stateSub = _player.playerStateStream.listen((st) {
      if (!mounted) return;
      if (st.playing != _playing) setState(() => _playing = st.playing);
      if (st.processingState == ProcessingState.completed) {
        _player.seek(_ms(_start));
        if (_loop) {
          _player.play();
        } else {
          _player.pause();
        }
      }
    });
    _posSub = _player
        .createPositionStream(
          steps: 800,
          minPeriod: const Duration(milliseconds: 16),
          maxPeriod: const Duration(milliseconds: 50),
        )
        .listen(_onPosition);
    _loadWorking(widget.filePath);
    AudioStudioUtils.loadBookmarks(widget.filePath).then((b) {
      if (mounted) setState(() => _bookmarks = b);
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    _pos.dispose();
    for (final f in _tempFiles) {
      try {
        File(f).delete();
      } catch (_) {}
    }
    super.dispose();
  }

  Duration _ms(double seconds) =>
      Duration(milliseconds: (seconds * 1000).round());

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ------------------------------------------------------------------
  // التحميل والموجة
  // ------------------------------------------------------------------
  Future<void> _loadWorking(String path, {double? start, double? end}) async {
    try {
      await _player.stop();
      final dur = await _player.setFilePath(path);
      await _player.setSpeed(_speed);
      final ms = (dur ?? _player.duration)?.inMilliseconds ?? 10000;
      final total = (ms / 1000.0).clamp(0.5, 86400.0).toDouble();
      final wave = await _fetchWave(path);
      if (!mounted) return;
      setState(() {
        _working = path;
        _total = total;
        _wave = wave;
        _start = (start ?? 0.0).clamp(0.0, total - _minGap).toDouble();
        _end = (end ?? total).clamp(_start + _minGap, total).toDouble();
        _pos.value = _start;
        _ready = true;
        _loadError = null;
      });
      await _player.seek(_ms(_start));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'تعذر فتح هذا الملف الصوتي';
        _ready = false;
      });
    }
  }

  Future<List<double>> _fetchWave(String path) async {
    try {
      final raw = await AudioChannelHub.channel.invokeMethod<List<dynamic>>(
        'getWaveform',
        <String, dynamic>{'path': path, 'bars': _bars},
      );
      if (raw != null && raw.length == _bars) {
        final list = raw.map((e) => (e as num).toDouble()).toList();
        if (list.any((v) => v > 0.05)) return list;
      }
    } catch (e) {
      debugPrint('audio_trimmer_screen.dart: read waveform peaks failed: $e');
    }
    final rng = math.Random(path.hashCode);
    return List<double>.generate(_bars, (_) => 0.2 + rng.nextDouble() * 0.8);
  }

  // ------------------------------------------------------------------
  // التشغيل
  // ------------------------------------------------------------------
  void _onPosition(Duration d) {
    final s = d.inMilliseconds / 1000.0;
    _pos.value = s.clamp(0.0, _total).toDouble();
    if (!_playing || !_ready) return;
    if (s >= _end - 0.03) {
      _player.seek(_ms(_start));
      if (!_loop) _player.pause();
    }
  }

  void _togglePlay() {
    if (!_ready || _busy) return;
    if (_playing) {
      _player.pause();
      return;
    }
    final p = _pos.value;
    if (p < _start - 0.01 || p >= _end - 0.05) {
      _player.seek(_ms(_start));
      _pos.value = _start;
    }
    _player.play();
  }

  void _seekTo(double sec) {
    final t = sec.clamp(0.0, _total).toDouble();
    _pos.value = t;
    _player.seek(_ms(t));
  }

  void _cycleSpeed() {
    const speeds = <double>[1.0, 0.75, 0.5, 1.5];
    final i = speeds.indexOf(_speed);
    final next = speeds[(i + 1) % speeds.length];
    setState(() => _speed = next);
    _player.setSpeed(next);
  }

  // ------------------------------------------------------------------
  // المقابض والتحديد
  // ------------------------------------------------------------------
  void _setStart(double v) {
    setState(() => _start = v.clamp(0.0, _end - _minGap).toDouble());
    if (_pos.value < _start) _seekTo(_start);
  }

  void _setEnd(double v) {
    setState(() => _end = v.clamp(_start + _minGap, _total).toDouble());
    if (_pos.value > _end) _seekTo(_start);
  }

  void _onPanStart(DragStartDetails d, double w) {
    final x = d.localPosition.dx;
    final sx = _start / _total * w;
    final ex = _end / _total * w;
    final ds = (x - sx).abs();
    final de = (x - ex).abs();
    if (ds <= 30 && ds <= de) {
      _drag = 'start';
    } else if (de <= 30) {
      _drag = 'end';
    } else {
      _drag = 'seek';
    }
  }

  void _onPanUpdate(DragUpdateDetails d, double w) {
    if (w <= 0) return;
    final t = (d.localPosition.dx / w).clamp(0.0, 1.0) * _total;
    if (_drag == 'start') {
      _setStart(t);
    } else if (_drag == 'end') {
      _setEnd(t);
    } else if (_drag == 'seek') {
      _seekTo(t);
    }
  }

  void _onPanEnd() {
    final mode = _drag;
    _drag = null;
    if (mode == 'start') {
      _seekTo(_start);
    } else if (mode == 'end') {
      _seekTo(math.max(_start, _end - 1.2));
    }
  }

  void _resetSelection() {
    setState(() {
      _start = 0.0;
      _end = _total;
    });
    _seekTo(0.0);
  }

  // ------------------------------------------------------------------
  // التعديلات
  // ------------------------------------------------------------------
  Future<String?> _runEdit(
      String src, String mode, double startSec, double endSec) async {
    final tmp = await getTemporaryDirectory();
    final dst =
        '${tmp.path}/thalab_edit_${DateTime.now().millisecondsSinceEpoch}.m4a';
    final ok = await AudioChannelHub.channel.invokeMethod<bool>(
          'processAudioEdit',
          <String, dynamic>{
            'srcPath': src,
            'dstPath': dst,
            'mode': mode,
            'startMs': (startSec * 1000).round(),
            'endMs': (endSec * 1000).round(),
          },
        ) ??
        false;
    if (!ok) return null;
    _tempFiles.add(dst);
    return dst;
  }

  Future<void> _apply(String mode) async {
    if (_busy || !_ready) return;
    final sel = _end - _start;
    if (mode == 'keep' && sel >= _total - 0.05) {
      _toast('التحديد يغطي الملف كله — حرّك المقبضين أولاً');
      return;
    }
    if (mode == 'cut' && sel >= _total - 0.3) {
      _toast('لا يمكن حذف الملف بالكامل');
      return;
    }
    setState(() {
      _busy = true;
      _busyLabel =
          mode == 'keep' ? 'جاري قص الأطراف…' : 'جاري حذف الجزء المحدد…';
    });
    try {
      await _player.stop();
      final out = await _runEdit(_working, mode, _start, _end);
      if (out == null) throw Exception('edit failed');
      _undo.add(_EditSnapshot(
          path: _working, total: _total, start: _start, end: _end));
      await _loadWorking(out);
      Haptics.mediumImpact();
      _toast(mode == 'keep'
          ? 'تم قص الأطراف — اضغط حفظ عند الانتهاء'
          : 'تم حذف الجزء المحدد — اضغط حفظ عند الانتهاء');
    } on PlatformException catch (e) {
      _toast('تعذر تنفيذ التعديل: ${e.message ?? 'خطأ غير معروف'}');
      await _loadWorking(_working, start: _start, end: _end);
    } catch (_) {
      _toast('تعذر تنفيذ التعديل على هذا الملف');
      await _loadWorking(_working, start: _start, end: _end);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undoLast() async {
    if (_busy || _undo.isEmpty) return;
    final snap = _undo.removeLast();
    setState(() => _busy = true);
    _busyLabel = 'جاري التراجع…';
    await _loadWorking(snap.path, start: snap.start, end: snap.end);
    if (mounted) setState(() => _busy = false);
    Haptics.selectionClick();
  }

  // ------------------------------------------------------------------
  // الحفظ والخروج
  // ------------------------------------------------------------------
  Future<void> _save() async {
    if (_busy || !_ready) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final partial = _start > 0.05 || _end < _total - 0.05;
    var choice = 'asis';
    if (partial) {
      final picked = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: _cardBg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('عندك جزء محدد لم يُقص بعد',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'المحدد: ${AudioStudioUtils.clock(_end - _start)} من ${AudioStudioUtils.clock(_total)}',
                  style: TextStyle(color: thalabMuted(ctx), fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.content_cut_rounded,
                      color: ThalabTheme.foxOrange),
                  title: const Text('احفظ الجزء المحدد فقط'),
                  subtitle: const Text('قص الأطراف ثم الحفظ'),
                  onTap: () => Navigator.pop(ctx, 'trim'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.audio_file_rounded,
                      color: ThalabTheme.foxOrange),
                  title: const Text('احفظ الملف كما هو'),
                  subtitle: const Text('تجاهل التحديد الحالي'),
                  onTap: () => Navigator.pop(ctx, 'asis'),
                ),
              ],
            ),
          ),
        ),
      );
      if (picked == null || !mounted) return;
      choice = picked;
    }

    setState(() {
      _busy = true;
      _busyLabel = 'جاري الحفظ…';
    });
    try {
      var src = _working;
      var edited = _hasEdits;
      if (choice == 'trim') {
        final out = await _runEdit(_working, 'keep', _start, _end);
        if (out == null) throw Exception('edit failed');
        src = out;
        edited = true;
      }
      final base = AudioStudioUtils.safeFileName(widget.initialTitle);
      final outTitle = '$base - ${edited ? 'مقصوص' : 'نسخة'}';
      final exported = await AudioChannelHub.channel.invokeMethod<String>(
            'exportToMusicFolder',
            <String, dynamic>{
              'srcPath': src,
              'title': outTitle,
              'subFolder': 'Thalab Recordings',
            },
          ) ??
          '';
      if (exported.isEmpty) throw Exception('export failed');
      messenger.showSnackBar(
        const SnackBar(content: Text('تم الحفظ في Music/Thalab Recordings ✓')),
      );
      nav.pop(true);
    } catch (_) {
      _toast('تعذر حفظ الملف، حاول مرة أخرى');
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تجاهل التعديلات؟'),
        content: const Text('عندك تعديلات لم تُحفظ بعد، وستضيع لو خرجت الآن.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('أكمل التحرير'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تجاهل وخروج'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // ------------------------------------------------------------------
  // الواجهة
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasEdits,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final discard = await _confirmDiscard();
        if (discard) nav.pop();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'إغلاق',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: const Text('قص وتحرير'),
          actions: [
            IconButton(
              tooltip: 'تراجع',
              icon: Icon(
                Icons.undo_rounded,
                color: _hasEdits ? ThalabTheme.foxOrange : thalabMuted(context),
              ),
              onPressed: _hasEdits ? _undoLast : null,
            ),
            TextButton(
              onPressed: (_busy || !_ready) ? null : _save,
              child: Text(
                'حفظ',
                style: TextStyle(
                  color: ThalabTheme.foxOrange,
                  fontWeight: FontWeight.w900,
                  fontSize: 15.5,
                ),
              ),
            ),
          ],
        ),
        body: _loadError != null
            ? Center(
                child: Text(_loadError!,
                    style: TextStyle(color: thalabMuted(context))))
            : !_ready
                ? Center(
                    child:
                        CircularProgressIndicator(color: ThalabTheme.foxOrange))
                : Stack(
                    children: [
                      _buildContent(context),
                      if (_busy) _buildBusyOverlay(),
                    ],
                  ),
      ),
    );
  }

  Widget _buildBusyOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.35),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: ThalabTheme.foxOrange),
              const SizedBox(height: 14),
              Text(_busyLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final selLen = _end - _start;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        Row(
          children: [
            Icon(Icons.graphic_eq_rounded,
                color: ThalabTheme.foxOrange, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.initialTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
            ),
            if (_hasEdits)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: ThalabTheme.foxOrange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'تعديلات: ${_undo.length}',
                  style: TextStyle(
                    color: ThalabTheme.foxOrange,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
                child: _TimeBox(
                    label: 'البداية',
                    time: AudioStudioUtils.clock(_start),
                    cardBg: _cardBg,
                    borderColor: _border)),
            const SizedBox(width: 8),
            Expanded(
              child: _TimeBox(
                label: 'المحدد',
                time: AudioStudioUtils.clock(selLen),
                cardBg: ThalabTheme.foxOrange.withValues(alpha: 0.12),
                borderColor: ThalabTheme.foxOrange,
                highlight: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
                child: _TimeBox(
                    label: 'النهاية',
                    time: AudioStudioUtils.clock(_end),
                    cardBg: _cardBg,
                    borderColor: _border)),
          ],
        ),
        const SizedBox(height: 14),
        _buildWaveform(),
        const SizedBox(height: 16),
        Center(
          child: ValueListenableBuilder<double>(
            valueListenable: _pos,
            builder: (context, v, _) => Text(
              AudioStudioUtils.clock(v),
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2),
            ),
          ),
        ),
        Center(
          child: Text(
            'إجمالي المدة: ${AudioStudioUtils.clock(_total)}',
            style: TextStyle(color: thalabMuted(context), fontSize: 12.5),
          ),
        ),
        const SizedBox(height: 14),
        _buildTransport(),
        const SizedBox(height: 14),
        _buildFineTune(),
        if (_bookmarks.isNotEmpty && !_hasEdits) ...[
          const SizedBox(height: 14),
          _buildBookmarks(),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                icon: Icons.content_cut_rounded,
                label: 'قص الأطراف',
                hint: 'احتفظ بالمحدد فقط',
                color: ThalabTheme.foxOrange,
                onTap: () => _apply('keep'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionButton(
                icon: Icons.delete_sweep_rounded,
                label: 'حذف المحدد',
                hint: 'ألصق الباقي ببعضه',
                color: Colors.redAccent,
                onTap: () => _apply('cut'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWaveform() {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              if (w > 0) {
                _seekTo((d.localPosition.dx / w).clamp(0.0, 1.0) * _total);
              }
            },
            onPanStart: (d) => _onPanStart(d, w),
            onPanUpdate: (d) => _onPanUpdate(d, w),
            onPanEnd: (_) => _onPanEnd(),
            onPanCancel: _onPanEnd,
            child: Container(
              height: 200,
              decoration: BoxDecoration(
                color:
                    _isDark ? const Color(0xFF14181E) : ThalabTheme.darkSlate,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: _border, width: 1.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: CustomPaint(
                  size: Size(w, 200),
                  painter: _WavePainter(
                    wave: _wave,
                    total: _total,
                    start: _start,
                    end: _end,
                    bookmarks: _hasEdits ? const <int>[] : _bookmarks,
                    playhead: _pos,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTransport() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: _loop
                ? 'التكرار داخل التحديد: مفعّل'
                : 'التكرار داخل التحديد: متوقف',
            icon: Icon(
              Icons.repeat_rounded,
              color: _loop ? ThalabTheme.foxOrange : thalabMuted(context),
            ),
            onPressed: () => setState(() => _loop = !_loop),
          ),
          IconButton(
            tooltip: 'رجوع 3 ثوانٍ',
            icon: const Icon(Icons.replay_5_rounded, size: 28),
            onPressed: () => _seekTo(_pos.value - 3),
          ),
          GestureDetector(
            onTap: _togglePlay,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.redAccent.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(
                _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 36,
              ),
            ),
          ),
          IconButton(
            tooltip: 'تقدّم 3 ثوانٍ',
            icon: const Icon(Icons.forward_5_rounded, size: 28),
            onPressed: () => _seekTo(_pos.value + 3),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _cycleSpeed,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: _speed == 1.0 ? _border : ThalabTheme.foxOrange),
              ),
              child: Text(
                '${_speed}x',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  color: _speed == 1.0 ? null : ThalabTheme.foxOrange,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFineTune() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 18, color: ThalabTheme.foxOrange),
              const SizedBox(width: 6),
              const Expanded(
                child: Text('ضبط دقيق',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
              ),
              TextButton.icon(
                onPressed: _resetSelection,
                icon: const Icon(Icons.restore_rounded, size: 18),
                label: const Text('تحديد الكل'),
              ),
            ],
          ),
          _nudgeRow(
            'البداية',
            onMinus: () => _setStart(_start - 0.1),
            onPlus: () => _setStart(_start + 0.1),
            onHere: () => _setStart(_pos.value),
          ),
          const SizedBox(height: 8),
          _nudgeRow(
            'النهاية',
            onMinus: () => _setEnd(_end - 0.1),
            onPlus: () => _setEnd(_end + 0.1),
            onHere: () => _setEnd(_pos.value),
          ),
        ],
      ),
    );
  }

  Widget _nudgeRow(
    String label, {
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    required VoidCallback onHere,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 58,
          child: Text(label,
              style: TextStyle(color: thalabMuted(context), fontSize: 12.5)),
        ),
        _miniButton('−0.1', onMinus),
        const SizedBox(width: 6),
        _miniButton('+0.1', onPlus),
        const Spacer(),
        _miniButton('عند المؤشر', onHere, accent: true),
      ],
    );
  }

  Widget _miniButton(String text, VoidCallback onTap, {bool accent = false}) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: accent
              ? ThalabTheme.foxOrange.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent ? ThalabTheme.foxOrange : _border),
        ),
        child: Text(
          text,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: accent ? ThalabTheme.foxOrange : null,
          ),
        ),
      ),
    );
  }

  Widget _buildBookmarks() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_rounded, size: 18, color: ThalabTheme.foxOrange),
              SizedBox(width: 6),
              Text('علامات التسجيل',
                  style:
                      TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'اضغط على علامة للانتقال إليها، وإضغط مطولاً لتجعلها بداية التحديد.',
            style: TextStyle(color: thalabMuted(context), fontSize: 11.5),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _bookmarks.map((s) {
              return GestureDetector(
                onTap: () {
                  Haptics.selectionClick();
                  _seekTo(s.toDouble());
                },
                onLongPress: () {
                  Haptics.mediumImpact();
                  _setStart(s.toDouble());
                  _seekTo(s.toDouble());
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: ThalabTheme.foxOrange.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.flag_rounded,
                          size: 14, color: ThalabTheme.foxOrange),
                      const SizedBox(width: 5),
                      Text(
                        AudioStudioUtils.clock(s.toDouble(), hundredths: false),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// رسّام الموجة: أعمدة + تظليل التحديد + المقابض + المؤشر + العلامات.
class _WavePainter extends CustomPainter {
  final List<double> wave;
  final double total;
  final double start;
  final double end;
  final List<int> bookmarks;
  final ValueListenable<double> playhead;

  _WavePainter({
    required this.wave,
    required this.total,
    required this.start,
    required this.end,
    required this.bookmarks,
    required this.playhead,
  }) : super(repaint: playhead);

  @override
  void paint(Canvas canvas, Size size) {
    if (wave.isEmpty || total <= 0 || size.width <= 0) return;
    final w = size.width;
    final h = size.height;
    final n = wave.length;
    final slot = w / n;
    final barW = math.max(2.0, slot * 0.58);
    final midY = h / 2;
    final maxBar = h * 0.66;

    final sx = start / total * w;
    final ex = end / total * w;

    // تظليل التحديد
    canvas.drawRect(
      Rect.fromLTRB(sx, 0, ex, h),
      Paint()..color = ThalabTheme.foxOrange.withValues(alpha: 0.10),
    );

    final inPaint = Paint()..color = ThalabTheme.foxOrange;
    final outPaint = Paint()..color = Colors.white24;
    for (var i = 0; i < n; i++) {
      final cx = (i + 0.5) * slot;
      final t = (i + 0.5) / n * total;
      final inside = t >= start && t <= end;
      final bh = math.max(5.0, wave[i] * maxBar);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, midY), width: barW, height: bh),
        const Radius.circular(3),
      );
      canvas.drawRRect(r, inside ? inPaint : outPaint);
    }

    // العلامات المرجعية
    final flagPaint = Paint()..color = const Color(0xFFFFC857);
    for (final s in bookmarks) {
      final x = s / total * w;
      if (x < 0 || x > w) continue;
      canvas.drawLine(
          Offset(x, 0),
          Offset(x, 18),
          Paint()
            ..color = const Color(0xFFFFC857)
            ..strokeWidth = 1.5);
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 10, 4.5)
        ..lineTo(x, 9)
        ..close();
      canvas.drawPath(path, flagPaint);
    }

    // المقابض
    final linePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3;
    canvas.drawLine(Offset(sx, 0), Offset(sx, h), linePaint);
    canvas.drawLine(Offset(ex, 0), Offset(ex, h), linePaint);
    final knobFill = Paint()..color = Colors.white;
    final knobRing = Paint()
      ..color = ThalabTheme.foxOrange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawCircle(Offset(sx, 16), 9, knobFill);
    canvas.drawCircle(Offset(sx, 16), 9, knobRing);
    canvas.drawCircle(Offset(ex, h - 16), 9, knobFill);
    canvas.drawCircle(Offset(ex, h - 16), 9, knobRing);

    // المؤشر
    final px = (playhead.value / total).clamp(0.0, 1.0) * w;
    canvas.drawLine(
      Offset(px, 0),
      Offset(px, h),
      Paint()
        ..color = Colors.redAccent
        ..strokeWidth = 2.5,
    );
    canvas.drawCircle(Offset(px, h / 2), 4, Paint()..color = Colors.redAccent);
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) {
    return old.wave != wave ||
        old.total != total ||
        old.start != start ||
        old.end != end ||
        old.bookmarks != bookmarks;
  }
}

class _TimeBox extends StatelessWidget {
  final String label;
  final String time;
  final Color cardBg;
  final Color borderColor;
  final bool highlight;

  const _TimeBox({
    required this.label,
    required this.time,
    required this.cardBg,
    required this.borderColor,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: highlight ? 1.5 : 1),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: highlight ? ThalabTheme.foxOrange : thalabMuted(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            time,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: highlight ? ThalabTheme.foxOrange : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.hint,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.7)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 5),
            Text(label,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w900, fontSize: 13.5)),
            const SizedBox(height: 2),
            Text(hint,
                style: TextStyle(color: thalabMuted(context), fontSize: 10.5)),
          ],
        ),
      ),
    );
  }
}
