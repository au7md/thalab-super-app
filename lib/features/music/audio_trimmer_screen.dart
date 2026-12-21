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

part 'audio_trimmer_painters_part.dart';
part 'audio_trimmer_views_part.dart';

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
}
