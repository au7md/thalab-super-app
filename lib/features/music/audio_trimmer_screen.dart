import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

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
import '../../core/motion.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'audio_channel_hub.dart';
import 'audio_trim_logic.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';

/// لقطة من حالة التحرير للتراجع (Undo).
class _EditSnapshot {
  final String path;
  final double start;
  final double end;
  final List<int> bookmarks;
  const _EditSnapshot({
    required this.path,
    required this.start,
    required this.end,
    required this.bookmarks,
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
  int _tempCounter = 0;

  /// جيل تحميل الملف العامل: موجة ملف سابق لا تصل متأخرة فتدهس
  /// موجة الملف الحالي بعد تحرير/تراجع سريع.
  int _loadGen = 0;

  /// موجات محسوبة بمسار الملف: التراجع/إعادة التحميل لنفس الملف
  /// لا يعيدان فك الترميز من الصفر.
  final Map<String, List<double>> _waveCache = <String, List<double>>{};

  bool get _hasEdits => _undo.isNotEmpty;
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _border => _isDark ? MusicSunny.borderDark : MusicSunny.borderLight;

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
          // 33ms تكفي لمؤشر وساعة سلسين وتخفف إعادة رسم الموجة
          // للنصف تقريبًا عن 16ms.
          minPeriod: const Duration(milliseconds: 33),
          maxPeriod: const Duration(milliseconds: 50),
        )
        .listen(_onPosition);
    // بلا start/end: التحديد الابتدائي هو الملف كله. تمرير القيم
    // الافتراضية (0..1 ثانية) كان يلصق المقبضين معًا عند أول
    // ثانية يسارًا بدل مقبض عند كل طرف.
    _loadWorking(_working);
    AudioStudioUtils.loadBookmarks(widget.filePath).then((b) {
      if (!mounted) return;
      setState(
        () => _bookmarks = _ready ? b.where((s) => s <= _total).toList() : b,
      );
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
      } catch (e) {
        ErrorLog.instance.record(
          'music: trim temp delete failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:trim-temp-delete',
          errorType: '${e.runtimeType}',
        );
      }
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
  Future<bool> _loadWorking(String path, {double? start, double? end}) async {
    final gen = ++_loadGen;
    try {
      await _player.stop();
      final dur = await _player.setFilePath(path);
      if (_speed != 1.0) await _player.setSpeed(_speed);
      // مدة مجهولة = خطأ صريح، لا خط زمني مخترع من 10 ثوانٍ.
      final total = trimTotalFromMs((dur ?? _player.duration)?.inMilliseconds);
      if (total == null) throw StateError('unknown duration');
      if (!mounted) return false;
      // الجاهزية لا تنتظر الموجة: حسابها فكّ ترميز عند 96 موضعًا
      // وكان يعلّق فتح المحرر وكل تحرير/تراجع خلف ستارة «جارٍ…»
      // رغم أن القص نفسه نسخ مضغوط سريع. الشاشة تفتح فورًا بموجة
      // مستوية صادقة ومقبضين عند الطرفين، والموجة الحقيقية تصل
      // في الخلفية (أو فورًا من الذاكرة المؤقتة لنفس الملف).
      setState(() {
        _working = path;
        _total = total;
        _wave = _waveCache[path] ?? List<double>.filled(_bars, 0.12);
        _end = clampTrimEnd(end ?? total, total: total, start: start ?? 0.0);
        _start = clampTrimStart(start ?? 0.0, total: total, end: _end);
        _bookmarks = _bookmarks.where((b) => b <= total).toList();
        _pos.value = _start;
        _ready = true;
        _loadError = null;
      });
      if (_start > 0) await _player.seek(_ms(_start));
      if (!_waveCache.containsKey(path)) {
        unawaited(
          _fetchWave(path).then((wave) {
            // موجة مستوية = فشل حساب: لا تُخزَّن حتى تُعاد المحاولة
            // عند إعادة تحميل الملف بدل تجميد الفشل.
            if (wave.any((v) => v > 0.13)) _waveCache[path] = wave;
            if (mounted && gen == _loadGen && _working == path) {
              setState(() => _wave = wave);
            }
          }),
        );
      }
      return true;
    } catch (e) {
      ErrorLog.instance.record(
        'audio trimmer: load working file failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:audio-trim-load',
        errorType: '${e.runtimeType}',
      );
      if (!mounted) return false;
      setState(() {
        _loadError = 'load';
        _ready = false;
      });
      return false;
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
    // بديل صادق: خط مستوٍ بدل موجة عشوائية مزيفة توهم المستخدم
    // إنها شكل الصوت الحقيقي.
    return List<double>.filled(_bars, 0.12);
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
  /// [seek] false أثناء السحب/الانزلاق: التحديد يتحرك فورًا بلا
  /// seek لكل بكسل — عاصفة seeks على المشغّل كانت تؤخر المعالجة
  /// وتجعل المقبض يزحف خلف الإصبع. التنقّل الفعلي عند الإفلات.
  void _setStart(double v, {bool seek = true}) {
    setState(() => _start = clampTrimStart(v, total: _total, end: _end));
    if (seek && _pos.value < _start) _seekTo(_start);
  }

  void _setEnd(double v, {bool seek = true}) {
    setState(() => _end = clampTrimEnd(v, total: _total, start: _start));
    if (seek && _pos.value > _end) _seekTo(_start);
  }

  void _onPanStart(DragStartDetails d, double w) {
    _drag =
        nearestTrimHandle(
          x: d.localPosition.dx,
          startX: trimWaveX(_start, total: _total, width: w),
          endX: trimWaveX(_end, total: _total, width: w),
        ) ??
        'seek';
    setState(() {});
  }

  void _onPanUpdate(DragUpdateDetails d, double w) {
    if (w <= 0) return;
    final t = trimWaveSeconds(d.localPosition.dx, total: _total, width: w);
    if (_drag == 'start') {
      _setStart(t, seek: false);
    } else if (_drag == 'end') {
      _setEnd(t, seek: false);
    } else if (_drag == 'seek') {
      // مؤشر بصري فقط أثناء السحب؛ seek واحد عند الإفلات.
      _pos.value = t.clamp(0.0, _total).toDouble();
    }
  }

  void _onPanEnd() {
    final mode = _drag;
    _drag = null;
    if (mounted) setState(() {});
    if (mode == 'start') {
      _seekTo(_start);
    } else if (mode == 'end') {
      _seekTo(math.max(_start, _end - 1.2));
    } else if (mode == 'seek') {
      _seekTo(_pos.value);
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
    String src,
    String mode,
    double startSec,
    double endSec,
  ) async {
    final tmp = await getTemporaryDirectory();
    _tempCounter++;
    final dst =
        '${tmp.path}/thalab_edit_${DateTime.now().microsecondsSinceEpoch}_$_tempCounter.m4a';
    final ok =
        await AudioChannelHub.channel.invokeMethod<bool>(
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
    // نجاح مُدّعى بلا ملف ناتج فعلي لا يُصدَّق.
    final outFile = File(dst);
    if (!ok || !outFile.existsSync() || outFile.lengthSync() == 0) {
      try {
        if (outFile.existsSync()) outFile.deleteSync();
      } catch (e) {
        ErrorLog.instance.record(
          'music: trim output delete failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:trim-output-delete',
          errorType: '${e.runtimeType}',
        );
      }
      return null;
    }
    _tempFiles.add(dst);
    return dst;
  }

  String _problemText(AppLocalizations l10n, TrimProblem problem) =>
      switch (problem) {
        TrimProblem.keepWholeFile => l10n.trimmerKeepWhole,
        TrimProblem.remainderTooShort => l10n.trimmerCutWhole,
        TrimProblem.selectionTooShort => l10n.trimmerSelectionTooShort,
        _ => l10n.trimmerInvalidRange,
      };

  Future<void> _apply(String mode) async {
    if (_busy || !_ready) return;
    final l10n = AppLocalizations.of(context);
    final problem = validateTrim(
      total: _total,
      start: _start,
      end: _end,
      mode: mode == 'keep' ? TrimMode.keep : TrimMode.cut,
    );
    if (problem != TrimProblem.none) {
      _toast(_problemText(l10n, problem));
      return;
    }
    setState(() {
      _busy = true;
      _busyLabel = mode == 'keep' ? l10n.trimmerBusyKeep : l10n.trimmerBusyCut;
    });
    final workingBeforeEdit = _working;
    final startBeforeEdit = _start;
    final endBeforeEdit = _end;
    final bookmarksBeforeEdit = List<int>.from(_bookmarks);
    try {
      await _player.stop();
      final out = await _runEdit(_working, mode, _start, _end);
      if (out == null) throw Exception('edit failed');
      final loaded = await _loadWorking(out);
      if (!loaded) throw Exception('reload failed');
      _undo.add(
        _EditSnapshot(
          path: workingBeforeEdit,
          start: startBeforeEdit,
          end: endBeforeEdit,
          bookmarks: bookmarksBeforeEdit,
        ),
      );
      Haptics.mediumImpact();
      _toast(mode == 'keep' ? l10n.trimmerKeepDone : l10n.trimmerCutDone);
    } on PlatformException catch (e) {
      final detail = (e.message ?? '').trim();
      // سبب معروف من النظام يُترجم؛ غيره يُعرض كما هو بدل إخفائه.
      _toast(
        detail.contains('غير AAC')
            ? l10n.trimmerCutUnsupported
            : detail.isEmpty
            ? l10n.trimmerEditFailed
            : l10n.trimmerEditFailedDetail(detail),
      );
      await _loadWorking(_working, start: _start, end: _end);
    } catch (e) {
      ErrorLog.instance.record(
        'audio trimmer: edit failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:audio-trim-edit',
        errorType: '${e.runtimeType}',
      );
      _toast(l10n.trimmerEditFailed);
      await _loadWorking(_working, start: _start, end: _end);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undoLast() async {
    if (_busy || _undo.isEmpty) return;
    final snap = _undo.last;
    setState(() {
      _busy = true;
      _busyLabel = AppLocalizations.of(context).trimmerBusyUndo;
    });
    final loaded = await _loadWorking(
      snap.path,
      start: snap.start,
      end: snap.end,
    );
    if (loaded && mounted) {
      setState(() {
        _undo.removeLast();
        _bookmarks = List<int>.from(snap.bookmarks);
      });
      Haptics.selectionClick();
    }
    if (mounted) setState(() => _busy = false);
  }

  // ------------------------------------------------------------------
  // الحفظ والخروج
  // ------------------------------------------------------------------
  Future<void> _save() async {
    if (_busy || !_ready) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final partial = isPartialSelection(total: _total, start: _start, end: _end);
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
                Text(
                  l10n.trimmerSaveSheetTitle,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.trimmerSaveSheetBody(
                    AudioStudioUtils.clock(_end - _start),
                    AudioStudioUtils.clock(_total),
                  ),
                  style: TextStyle(
                    color: MusicSunny.muted(ctx),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.content_cut_rounded,
                    color: ThalabPalette.accent(context),
                  ),
                  title: Text(l10n.trimmerSaveSelectedOnly),
                  subtitle: Text(l10n.trimmerSaveSelectedOnlySub),
                  onTap: () => Navigator.pop(ctx, 'trim'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.audio_file_rounded,
                    color: ThalabPalette.accent(context),
                  ),
                  title: Text(l10n.trimmerSaveAsIs),
                  subtitle: Text(l10n.trimmerSaveAsIsSub),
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
      _busyLabel = l10n.trimmerBusySave;
    });
    try {
      var src = _working;
      var edited = _hasEdits;
      double? rangeStart;
      double? rangeEnd;
      if (choice == 'trim') {
        final problem = validateTrim(
          total: _total,
          start: _start,
          end: _end,
          mode: TrimMode.keep,
        );
        if (problem != TrimProblem.none) {
          _toast(_problemText(l10n, problem));
          if (mounted) setState(() => _busy = false);
          return;
        }
        final out = await _runEdit(_working, 'keep', _start, _end);
        if (out == null) throw Exception('edit failed');
        src = out;
        edited = true;
        rangeStart = _start;
        rangeEnd = _end;
      }
      // اسم صادق: نطاق القص في الاسم، وامتداد يطابق المحتوى فعلًا.
      final outTitle = exportTitle(
        base: AudioStudioUtils.safeFileName(widget.initialTitle),
        suffix: edited ? l10n.trimmerTrimmedSuffix : l10n.trimmerCopySuffix,
        extension: exportExtension(sourcePath: src, edited: edited),
        rangeStart: rangeStart,
        rangeEnd: rangeEnd,
      );
      final exported =
          await AudioChannelHub.channel.invokeMethod<String>(
            'exportToMusicFolder',
            <String, dynamic>{
              'srcPath': src,
              'title': outTitle,
              'subFolder': 'Thalab Recordings',
            },
          ) ??
          '';
      if (exported.isEmpty) throw Exception('export failed');
      messenger.showSnackBar(SnackBar(content: Text(l10n.trimmerSaved)));
      nav.pop(true);
    } catch (e) {
      ErrorLog.instance.record(
        'audio trim export failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:audio-trim-export',
        errorType: '${e.runtimeType}',
      );
      _toast(l10n.trimmerSaveFailed);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.trimmerDiscardTitle),
        content: Text(l10n.trimmerDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.trimmerKeepEditing),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.trimmerDiscardExit),
          ),
        ],
      ),
    );
    return ok == true;
  }

  bool get _hasUnsaved =>
      _hasEdits ||
      (_ready && isPartialSelection(total: _total, start: _start, end: _end));

  // ------------------------------------------------------------------
  // الواجهة
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy && !_hasUnsaved,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _busy) return;
        final nav = Navigator.of(context);
        final discard = await _confirmDiscard();
        if (discard) nav.pop();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: IconButton(
            tooltip: l10n.commonClose,
            icon: const Icon(Icons.close_rounded),
            onPressed: _busy ? null : () => Navigator.maybePop(context),
          ),
          title: Text(l10n.trimmerTitle),
          actions: [
            IconButton(
              tooltip: l10n.trimmerUndo,
              icon: Icon(
                Icons.undo_rounded,
                color: _hasEdits
                    ? ThalabPalette.accent(context)
                    : MusicSunny.muted(context),
              ),
              onPressed: (_hasEdits && !_busy) ? _undoLast : null,
            ),
            TextButton(
              onPressed: (_busy || !_ready) ? null : _save,
              child: Text(
                l10n.commonSave,
                style: TextStyle(
                  color: ThalabPalette.accent(context),
                  fontWeight: FontWeight.w900,
                  fontSize: 15.5,
                ),
              ),
            ),
          ],
        ),
        body: _loadError != null
            ? _buildLoadError(l10n)
            : !_ready
            ? Center(
                child: CircularProgressIndicator(
                  color: ThalabPalette.accent(context),
                ),
              )
            : Stack(
                children: [
                  _buildContent(context),
                  if (_busy) _buildBusyOverlay(),
                ],
              ),
      ),
    );
  }

  Widget _buildLoadError(AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: FadeSlideIn(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.audio_file_rounded,
                size: 44,
                color: MusicSunny.muted(context),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.trimmerLoadError,
                textAlign: TextAlign.center,
                style: TextStyle(color: MusicSunny.muted(context), height: 1.5),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  setState(() => _loadError = null);
                  // قبل أول تحميل ناجح _total ما زالت القيمة
                  // الافتراضية: تحديد كامل لا 0..1 ثانية ملتصقة.
                  if (_total > 1) {
                    _loadWorking(_working, start: _start, end: _end);
                  } else {
                    _loadWorking(_working);
                  }
                },
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l10n.trimmerRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBusyOverlay() {
    return Positioned.fill(
      child: Container(
        color: MusicSunny.ink.withValues(alpha: 0.35),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Semantics(
            liveRegion: true,
            label: _busyLabel,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: ThalabPalette.accent(context)),
                const SizedBox(height: 14),
                ExcludeSemantics(
                  child: Text(
                    _busyLabel,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selLen = _end - _start;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        Row(
          children: [
            Icon(
              Icons.graphic_eq_rounded,
              color: ThalabPalette.accentIcon(context),
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.initialTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
            ),
            if (_hasEdits)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  l10n.trimmerEditsCount('${_undo.length}'),
                  style: TextStyle(
                    color: ThalabPalette.accent(context),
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
                label: l10n.trimmerStart,
                time: AudioStudioUtils.clock(_start),
                cardBg: _cardBg,
                borderColor: _border,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TimeBox(
                label: l10n.trimmerSelected,
                time: AudioStudioUtils.clock(selLen),
                cardBg: ThalabPalette.accent(context).withValues(alpha: 0.12),
                borderColor: ThalabPalette.accent(context),
                highlight: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TimeBox(
                label: l10n.trimmerEnd,
                time: AudioStudioUtils.clock(_end),
                cardBg: _cardBg,
                borderColor: _border,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FadeSlideIn(child: _buildWaveform(l10n)),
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
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),
        Center(
          child: Text(
            l10n.trimmerTotalDuration(AudioStudioUtils.clock(_total)),
            style: TextStyle(color: MusicSunny.muted(context), fontSize: 12.5),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(delay: ThalabMotion.stagger, child: _buildTransport(l10n)),
        const SizedBox(height: 12),
        // كارتا التحرير فوق «ضبط دقيق» بطلب أحمد: الفعل الرئيسي
        // قبل الضبط التفصيلي، وبقياس أصغر قليلًا.
        FadeSlideIn(
          delay: ThalabMotion.stagger * 2,
          child: Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.content_cut_rounded,
                  label: l10n.trimmerKeep,
                  hint: l10n.trimmerKeepHint,
                  color: ThalabPalette.accent(context),
                  onTap: () => _apply('keep'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.delete_sweep_rounded,
                  label: l10n.trimmerCut,
                  hint: l10n.trimmerCutHint,
                  color: ThalabPalette.readable(context, MusicSunny.ember),
                  onTap: () => _apply('cut'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          delay: ThalabMotion.stagger * 3,
          child: _buildFineTune(l10n),
        ),
        if (_bookmarks.isNotEmpty && !_hasEdits) ...[
          const SizedBox(height: 14),
          _buildBookmarks(l10n),
        ],
      ],
    );
  }

  Widget _buildWaveform(AppLocalizations l10n) {
    return Semantics(
      container: true,
      label: l10n.trimmerWaveformLabel(
        AudioStudioUtils.clock(_start),
        AudioStudioUtils.clock(_end),
        AudioStudioUtils.clock(_end - _start),
      ),
      hint: l10n.trimmerWaveformHint,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                if (w > 0) {
                  _seekTo(
                    trimWaveSeconds(
                      d.localPosition.dx,
                      total: _total,
                      width: w,
                    ),
                  );
                }
              },
              onPanStart: (d) => _onPanStart(d, w),
              onPanUpdate: (d) => _onPanUpdate(d, w),
              onPanEnd: (_) => _onPanEnd(),
              onPanCancel: _onPanEnd,
              child: Container(
                height: 200,
                decoration: BoxDecoration(
                  color: _isDark ? MusicSunny.night : MusicSunny.ink,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: _border, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(25),
                  // نبضات المؤشر تعيد رسم الموجة فقط لا الشاشة كلها.
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size(w, 200),
                      painter: _WavePainter(
                        wave: _wave,
                        total: _total,
                        start: _start,
                        end: _end,
                        bookmarks: _bookmarks,
                        playhead: _pos,
                        accentColor: ThalabPalette.accent(context),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTransport(AppLocalizations l10n) {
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
            tooltip: _loop ? l10n.trimmerLoopOn : l10n.trimmerLoopOff,
            icon: Icon(
              Icons.repeat_rounded,
              color: _loop
                  ? ThalabPalette.accent(context)
                  : MusicSunny.muted(context),
            ),
            onPressed: () => setState(() => _loop = !_loop),
          ),
          IconButton(
            tooltip: l10n.trimmerBack3,
            icon: const Icon(Icons.rotate_left_rounded, size: 28),
            onPressed: () => _seekTo(_pos.value - 3),
          ),
          PressableScale(
            semanticLabel: _playing ? l10n.trimmerPause : l10n.trimmerPlay,
            onTap: _togglePlay,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: ThalabPalette.readable(context, MusicSunny.ember),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: MusicSunny.ember.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(
                _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: MusicSunny.ivory,
                size: 36,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.trimmerForward3,
            icon: const Icon(Icons.rotate_right_rounded, size: 28),
            onPressed: () => _seekTo(_pos.value + 3),
          ),
          Semantics(
            button: true,
            label: l10n.trimmerSpeed('${_speed}x'),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _cycleSpeed,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _speed == 1.0
                        ? _border
                        : ThalabPalette.accent(context),
                  ),
                ),
                child: Text(
                  '${_speed}x',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: _speed == 1.0 ? null : ThalabPalette.accent(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFineTune(AppLocalizations l10n) {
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
              Icon(
                Icons.tune_rounded,
                size: 18,
                color: ThalabPalette.accent(context),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.trimmerFineTune,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _resetSelection,
                icon: const Icon(Icons.restore_rounded, size: 18),
                label: Text(l10n.trimmerSelectAll),
              ),
            ],
          ),
          // منزلقات حقيقية: قارئ الشاشة يضبطها كعنصر قابل للتعديل
          // ويعلن الوقت، بدل مقابض سحب لا يراها.
          _trimSlider(
            label: l10n.trimmerStartSlider,
            value: _start,
            min: 0,
            max: (_end - trimMinSelectionSec).clamp(0.0, _total).toDouble(),
            onChanged: (v) => _setStart(v, seek: false),
            onChangeEnd: (_) => _seekTo(_start),
          ),
          _nudgeRow(
            l10n.trimmerStart,
            l10n: l10n,
            onMinus: () => _setStart(_start - 0.1),
            onPlus: () => _setStart(_start + 0.1),
            onHere: () => _setStart(_pos.value),
          ),
          const SizedBox(height: 8),
          _trimSlider(
            label: l10n.trimmerEndSlider,
            value: _end,
            min: (_start + trimMinSelectionSec).clamp(0.0, _total).toDouble(),
            max: _total,
            onChanged: (v) => _setEnd(v, seek: false),
            onChangeEnd: (_) => _seekTo(math.max(_start, _end - 1.2)),
          ),
          _nudgeRow(
            l10n.trimmerEnd,
            l10n: l10n,
            onMinus: () => _setEnd(_end - 0.1),
            onPlus: () => _setEnd(_end + 0.1),
            onHere: () => _setEnd(_pos.value),
          ),
        ],
      ),
    );
  }

  Widget _trimSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
  }) {
    final safeMax = max > min ? max : min + trimMinSelectionSec;
    return Slider(
      value: value.clamp(min, safeMax).toDouble(),
      min: min,
      max: safeMax,
      // خطوات 0.1 ثانية للملفات القصيرة؛ الطويلة انزلاق حر حتى لا
      // تصبح كل خطوة دلالية قفزة ضخمة أو عدد الخطوات عبثيًا.
      divisions: _total <= 600 ? ((_total * 10).round()).clamp(1, 6000) : null,
      label: AudioStudioUtils.clock(value),
      semanticFormatterCallback: (v) => '$label ${AudioStudioUtils.clock(v)}',
      activeColor: ThalabPalette.accent(context),
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
    );
  }

  Widget _nudgeRow(
    String label, {
    required AppLocalizations l10n,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    required VoidCallback onHere,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 58,
          child: Text(
            label,
            style: TextStyle(color: MusicSunny.muted(context), fontSize: 12.5),
          ),
        ),
        _miniButton('−0.1', onMinus),
        const SizedBox(width: 6),
        _miniButton('+0.1', onPlus),
        const Spacer(),
        _miniButton(l10n.trimmerAtPlayhead, onHere, accent: true),
      ],
    );
  }

  Widget _miniButton(String text, VoidCallback onTap, {bool accent = false}) {
    return Semantics(
      button: true,
      label: text,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Haptics.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: accent
                ? ThalabPalette.accent(context).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: accent ? ThalabPalette.accent(context) : _border,
            ),
          ),
          child: ExcludeSemantics(
            child: Text(
              text,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: accent ? ThalabPalette.accent(context) : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBookmarks(AppLocalizations l10n) {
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
              Icon(
                Icons.flag_rounded,
                size: 18,
                color: ThalabPalette.accent(context),
              ),
              const SizedBox(width: 6),
              Text(
                l10n.trimmerBookmarks,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.trimmerBookmarksHint,
            style: TextStyle(color: MusicSunny.muted(context), fontSize: 11.5),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _bookmarks.map((s) {
              return Semantics(
                button: true,
                label: l10n.trimmerBookmarkLabel(
                  AudioStudioUtils.clock(s.toDouble(), hundredths: false),
                ),
                hint: l10n.trimmerBookmarksHint,
                onTap: () {
                  Haptics.selectionClick();
                  _seekTo(s.toDouble());
                },
                onLongPress: () {
                  Haptics.mediumImpact();
                  _setStart(s.toDouble());
                  _seekTo(s.toDouble());
                },
                child: GestureDetector(
                  excludeFromSemantics: true,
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: ThalabPalette.accent(context)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ThalabPalette.accent(context)
                            .withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.flag_rounded,
                          size: 14,
                          color: ThalabPalette.accent(context),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          AudioStudioUtils.clock(
                            s.toDouble(),
                            hundredths: false,
                          ),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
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

  /// لون الثيم المختار للتحديد والأعمدة والمقابض.
  final Color accentColor;

  _WavePainter({
    required this.wave,
    required this.total,
    required this.start,
    required this.end,
    required this.bookmarks,
    required this.playhead,
    required this.accentColor,
  }) : super(repaint: playhead);

  /// الجزء الثابت (أعمدة/تحديد/مقابض/علامات) يُسجَّل مرة ويُعاد
  /// رسمه كصورة مع كل نبضة مؤشر، بدل إعادة رسم 96 عمودًا عشرات
  /// المرات في الثانية أثناء التشغيل. يتجدد فقط عند تغيّر مدخلاته.
  static ui.Picture? _cachedStatic;
  static Object? _cachedKey;

  @override
  void paint(Canvas canvas, Size size) {
    if (wave.isEmpty || total <= 0 || size.width <= 0) return;
    final key = (
      size,
      identityHashCode(wave),
      wave.length,
      total,
      start,
      end,
      identityHashCode(bookmarks),
      bookmarks.length,
      accentColor,
    );
    if (_cachedStatic == null || _cachedKey != key) {
      final recorder = ui.PictureRecorder();
      _paintStatic(Canvas(recorder), size);
      _cachedStatic?.dispose();
      _cachedStatic = recorder.endRecording();
      _cachedKey = key;
    }
    canvas.drawPicture(_cachedStatic!);
    // المؤشر وحده يتحرك كل نبضة.
    final px = trimWaveX(playhead.value, total: total, width: size.width);
    canvas.drawLine(
      Offset(px, 0),
      Offset(px, size.height),
      Paint()
        ..color = MusicSunny.ember
        ..strokeWidth = 2.5,
    );
    canvas.drawCircle(
      Offset(px, size.height / 2),
      4,
      Paint()..color = MusicSunny.ember,
    );
  }

  void _paintStatic(Canvas canvas, Size size) {
    if (wave.isEmpty || total <= 0 || size.width <= 0) return;
    final w = size.width;
    final h = size.height;
    final n = wave.length;
    final plotW = math.max(1.0, w - trimWaveInset * 2);
    final slot = plotW / n;
    final barW = math.max(2.0, slot * 0.58);
    final midY = h / 2;
    final maxBar = h * 0.66;

    final sx = trimWaveX(start, total: total, width: w);
    final ex = trimWaveX(end, total: total, width: w);

    // تظليل التحديد
    canvas.drawRect(
      Rect.fromLTRB(sx, 0, ex, h),
      Paint()..color = accentColor.withValues(alpha: 0.10),
    );

    final inPaint = Paint()..color = accentColor;
    final outPaint = Paint()..color = Colors.white24;
    for (var i = 0; i < n; i++) {
      final cx = trimWaveInset + (i + 0.5) * slot;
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
    final flagPaint = Paint()..color = MusicSunny.gold;
    for (final s in bookmarks) {
      final x = trimWaveX(s.toDouble(), total: total, width: w);
      if (x < 0 || x > w) continue;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, 18),
        Paint()
          ..color = MusicSunny.gold
          ..strokeWidth = 1.5,
      );
      final flagDir = x > w - trimWaveInset - 12 ? -1.0 : 1.0;
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 10 * flagDir, 4.5)
        ..lineTo(x, 9)
        ..close();
      canvas.drawPath(path, flagPaint);
    }

    // المقابض
    final linePaint = Paint()
      ..color = MusicSunny.ivory
      ..strokeWidth = 3;
    canvas.drawLine(Offset(sx, 0), Offset(sx, h), linePaint);
    canvas.drawLine(Offset(ex, 0), Offset(ex, h), linePaint);
    final knobFill = Paint()..color = MusicSunny.ivory;
    final knobRing = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawCircle(Offset(sx, 16), 9, knobFill);
    canvas.drawCircle(Offset(sx, 16), 9, knobRing);
    canvas.drawCircle(Offset(ex, h - 16), 9, knobFill);
    canvas.drawCircle(Offset(ex, h - 16), 9, knobRing);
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
              color: highlight
                  ? ThalabPalette.accent(context)
                  : MusicSunny.muted(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            time,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: highlight ? ThalabPalette.accent(context) : null,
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
        // أصغر قليلًا: حشوة وأيقونة وخط أنحف مع بقاء هدف لمس مريح.
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.7)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              hint,
              style: TextStyle(color: MusicSunny.muted(context), fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}
