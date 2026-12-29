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

import '../../core/audio_playback_coordinator.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'audio_channel_hub.dart';
import 'audio_trim_logic.dart';
import 'recording_logic.dart';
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

  /// رابط محتوى MediaStore إن وُجد: بديل فتح الملف لو مساره الخام
  /// غير مقروء (تسجيل عام بعد إعادة تثبيت مثلًا).
  final String fileUri;
  final String initialTitle;

  const AudioTrimmerStudioScreen({
    super.key,
    required this.filePath,
    this.fileUri = '',
    required this.initialTitle,
  });

  @override
  State<AudioTrimmerStudioScreen> createState() =>
      _AudioTrimmerStudioScreenState();
}

class _AudioTrimmerStudioScreenState extends State<AudioTrimmerStudioScreen> {
  static const int _bars = 96;

  final AudioPlayer _player = AudioPlayer();

  /// AUD-07: موقف القاصّ عند إزاحته بمشغّل أحدث، بمرجع
  /// ثابت حتى يلغي إغلاق هذه الشاشة تسجيلها هي وحدها.
  late final Future<void> Function() _coordinatorPauser = _pauseForCoordinator;

  Future<void> _pauseForCoordinator() async {
    if (_player.playing) await _player.pause();
  }

  final ValueNotifier<double> _pos = ValueNotifier<double>(0.0);
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;

  late String _working;
  List<_EditSnapshot> _undo = <_EditSnapshot>[];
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
  Color get _border =>
      _isDark ? ThalabPalette.borderDark : ThalabPalette.borderLight;

  @override
  void initState() {
    super.initState();
    _working = widget.filePath;
    // AUD-07: التسجيل عند الفتح، والمطالبة عند أول تشغيل
    // وحده فلا يوقف مجرد فتح القاصّ تلاوة جارية.
    AudioPlaybackCoordinator.instance.register(
      AudioPlaybackOwner.trimmer,
      _coordinatorPauser,
    );
    _stateSub = _player.playerStateStream.listen((st) {
      if (!mounted) return;
      if (st.playing != _playing) setState(() => _playing = st.playing);
      if (st.processingState == ProcessingState.completed) {
        _player.seek(_ms(_start));
        // AUD-07: حلقة معلّقة بعد إزاحة القاصّ لا ترجع فوق
        // الأحدث؛ الاستمرار يرث مطالبة القاصّ وحدها.
        final activeOwner = AudioPlaybackCoordinator.instance.activeOwner;
        if (_loop &&
            (activeOwner == null ||
                activeOwner == AudioPlaybackOwner.trimmer)) {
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
    AudioPlaybackCoordinator.instance.unregister(
      AudioPlaybackOwner.trimmer,
      _coordinatorPauser,
    );
    _posSub?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    _pos.dispose();
    for (final f in _tempFiles) {
      try {
        // حذف متزامن داخل dispose: غير المتزامن كان يفلت من
        // try/catch فيصل خطؤه للسجل بلا سياق، وغياب ملف
        // مؤقت حُذف أصلًا حالة متوقعة لا خطأ.
        final file = File(f);
        if (file.existsSync()) file.deleteSync();
      } on PathNotFoundException {
        // حُذف بين الفحص والحذف: لا شيء يُسجَّل.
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
  /// تحميل معاملاتي: حالة الجلسة (_working/_total/_ready) لا
  /// تتغير إلا بعد نجاح فتح الملف ومعرفة مدته ومطابقتها للمتوقع.
  /// فشل ناتج تحرير تالف كان يهدم الجلسة كلها ويعرض شاشة
  /// «تعذر فتح الملف» رغم أن الملف السابق سليم؛ الآن يبقى
  /// المستخدم على ملفه وتحديده ويُبلَّغ أن التعديل وحده فشل.
  /// شاشة الخطأ الكاملة للفتح الأول فقط حين لا جلسة أصلًا.
  Future<bool> _loadWorking(
    String path, {
    double? start,
    double? end,
    double? expectedDurationSec,
  }) async {
    final gen = ++_loadGen;
    final hadSession = _ready;
    final previousWorking = _working;
    final previousPos = _pos.value;
    try {
      await _player.stop();
      Duration? dur;
      try {
        dur = await _player.setFilePath(path);
      } catch (e) {
        ErrorLog.recordSwallowed(e, where: 'trimmer');
        // مسار خام غير مقروء للملف الأصلي: رابط المحتوى بديله.
        if (path != widget.filePath || widget.fileUri.isEmpty) rethrow;
        dur = await _player.setAudioSource(
          AudioSource.uri(Uri.parse(widget.fileUri)),
        );
      }
      if (_speed != 1.0) await _player.setSpeed(_speed);
      // مدة مجهولة = خطأ صريح، لا خط زمني مخترع من 10 ثوانٍ.
      final total = trimTotalFromMs((dur ?? _player.duration)?.inMilliseconds);
      if (total == null) throw StateError('unknown duration');
      if (expectedDurationSec != null &&
          !editedDurationPlausible(
            expectedSec: expectedDurationSec,
            actualSec: total,
          )) {
        throw StateError('edited duration mismatch');
      }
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
            // null فشل حساب: يبقى الخط المستوي المؤقت ولا يُخزَّن
            // حتى تُعاد المحاولة عند إعادة تحميل الملف بدل تجميد
            // الفشل. موجة خافتة أو صامتة ناجحة تُخزَّن وتُعرض كما
            // هي بمقياسها الثابت (AUD-27).
            if (wave == null) return;
            _waveCache[path] = wave;
            if (mounted && gen == _loadGen && _working == path) {
              setState(() => _wave = wave);
            }
          }),
        );
      }
      return true;
    } catch (e) {
      // غياب ملف العمل (حُذف/نُقل، أو مؤقت تحرير نُظّف) حالة
      // متوقعة تعرضها الواجهة أو تحفظ الجلسة، لا خطأ مزعج في
      // السجل. PlayerException لملف موجود تالف يبقى مسجلًا.
      final missingExpected =
          e is PathNotFoundException ||
          (!File(path).existsSync() &&
              (path != widget.filePath || widget.fileUri.isEmpty));
      if (!missingExpected) {
        ErrorLog.instance.record(
          'audio trimmer: load working file failed',
          StackTrace.current,
          kind: 'media',
          where: 'media:audio-trim-load',
          errorType: '${e.runtimeType}',
        );
      }
      if (!mounted) return false;
      if (hadSession) {
        // استعادة المشغّل على ملف الجلسة السابق وموضعه؛ الواجهة
        // والتحديد والعلامات لم تُمس أصلًا.
        try {
          await _player.stop();
          if (previousWorking == widget.filePath && widget.fileUri.isNotEmpty) {
            try {
              await _player.setFilePath(previousWorking);
            } catch (e) {
              ErrorLog.recordSwallowed(e, where: 'trimmer');
              await _player.setAudioSource(
                AudioSource.uri(Uri.parse(widget.fileUri)),
              );
            }
          } else {
            await _player.setFilePath(previousWorking);
          }
          if (_speed != 1.0) await _player.setSpeed(_speed);
          await _player.seek(_ms(previousPos.clamp(0.0, _total).toDouble()));
          _pos.value = previousPos.clamp(0.0, _total).toDouble();
        } catch (e) {
          ErrorLog.recordSwallowed(e, where: 'trimmer');
          // حتى لو فشلت الاستعادة تبقى الجلسة معروضة ببياناتها،
          // والتشغيل التالي سيعيد المحاولة بدل شاشة تالفة.
        }
        return false;
      }
      setState(() {
        _loadError = 'load';
        _ready = false;
      });
      return false;
    }
  }

  /// موجة بارتفاعات مقياس ديسيبل ثابت، أو null عند فشل الحساب.
  Future<List<double>?> _fetchWave(String path) async {
    try {
      final raw = await AudioChannelHub.channel.invokeMethod<List<dynamic>>(
        'getWaveform',
        <String, dynamic>{
          'path': path,
          'uri': path == widget.filePath ? widget.fileUri : '',
          'bars': _bars,
        },
      );
      if (raw != null && raw.length == _bars) {
        // سعة خام من السعة الكاملة إلى ارتفاع بمقياس ثابت، بلا
        // عتبة رفض: الخافت والصامت بيانات صادقة لا فشل (AUD-27).
        return raw.map((e) => trimWaveHeight((e as num).toDouble())).toList();
      }
    } catch (e) {
      debugPrint('audio_trimmer_screen.dart: read waveform peaks failed: $e');
    }
    // فشل صريح: المستدعي يُبقي الخط المستوي المؤقت بدل موجة
    // عشوائية مزيفة توهم المستخدم إنها شكل الصوت الحقيقي.
    return null;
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
    // AUD-07: مطالبة قبل الصوت فتقف الموسيقى والتلاوة
    // والمعاينة؛ إزاحة أو إغلاق أثناءها يمنع التشغيل.
    unawaited(() async {
      final stillActive = await AudioPlaybackCoordinator.instance.claim(
        AudioPlaybackOwner.trimmer,
      );
      if (!stillActive || !mounted || !_ready || _busy || _playing) return;
      final p = _pos.value;
      if (p < _start - 0.01 || p >= _end - 0.05) {
        _player.seek(_ms(_start));
        _pos.value = _start;
      }
      _player.play();
    }());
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

  /// يحذف المؤقتات التي لم تعد مرجعية (مطرودة من سقف التراجع أو
  /// يتيمة بعد تراجع بلا إعادة) فورًا بدل تراكمها حتى الإغلاق.
  void _cleanupUnreferencedTemps() {
    final keep = <String>{
      _working,
      widget.filePath,
      for (final snap in _undo) snap.path,
    };
    for (final f in trimTempFilesToDelete(
      tempFiles: List<String>.from(_tempFiles),
      keepPaths: keep,
    )) {
      _tempFiles.remove(f);
      _waveCache.remove(f);
      try {
        File(f).deleteSync();
      } catch (e) {
        ErrorLog.instance.record(
          'music: trim temp cleanup failed',
          StackTrace.current,
          kind: 'music',
          where: 'music:trim-temp-cleanup',
          errorType: '${e.runtimeType}',
        );
      }
    }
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
    bool ok;
    try {
      ok =
          await AudioChannelHub.channel.invokeMethod<bool>(
            'processAudioEdit',
            <String, dynamic>{
              'srcPath': src,
              'srcUri': src == widget.filePath ? widget.fileUri : '',
              'dstPath': dst,
              'mode': mode,
              'startMs': (startSec * 1000).round(),
              'endMs': (endSec * 1000).round(),
            },
          ) ??
          false;
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'trimmer');
      // ملف ناتج جزئي من محاولة فاشلة لا يبقى ولا يُستخدم.
      _deleteTempQuietly(dst);
      rethrow;
    }
    // نجاح مُدّعى بلا ملف ناتج فعلي لا يُصدَّق؛ وحاوٍ أصغر من
    // ترويسة MP4 وإطارات قليلة ليس تسجيلًا قابلًا للتشغيل.
    final outFile = File(dst);
    if (!ok || !outFile.existsSync() || outFile.lengthSync() <= 512) {
      _deleteTempQuietly(dst);
      return null;
    }
    _tempFiles.add(dst);
    return dst;
  }

  void _deleteTempQuietly(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (e) {
      ErrorLog.instance.record(
        'music: trim output delete failed',
        StackTrace.current,
        kind: 'music',
        where: 'music:trim-output-delete',
        errorType: '${e.runtimeType}',
      );
    }
  }

  /// فحص ناتج تحرير قبل حفظه: مدة حقيقية من النظام تطابق
  /// المتوقع. ملف تالف لا يصل إلى Music أصلًا.
  Future<bool> _editedOutputValid(String path, double expectedSec) async {
    try {
      final ms = await AudioChannelHub.channel.invokeMethod<int>(
        'getAudioDurationMs',
        <String, dynamic>{'path': path, 'uri': ''},
      );
      return editedDurationPlausible(
        expectedSec: expectedSec,
        actualSec: ms == null ? null : ms / 1000.0,
      );
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'trimmer');
      return false;
    }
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
      final expected = expectedEditedDurationSec(
        mode: mode,
        total: _total,
        start: _start,
        end: _end,
      );
      final loaded = await _loadWorking(out, expectedDurationSec: expected);
      if (!loaded) {
        // ناتج تالف يُحذف والجلسة باقية على الملف السابق.
        _tempFiles.remove(out);
        _deleteTempQuietly(out);
        throw Exception('reload failed');
      }
      if (mounted) {
        setState(() {
          _bookmarks = remapBookmarksAfterEdit(
            bookmarks: bookmarksBeforeEdit,
            mode: mode,
            start: startBeforeEdit,
            end: endBeforeEdit,
          );
        });
      }
      _undo = pushTrimUndo(
        _undo,
        _EditSnapshot(
          path: workingBeforeEdit,
          start: startBeforeEdit,
          end: endBeforeEdit,
          bookmarks: bookmarksBeforeEdit,
        ),
      ).stack;
      _cleanupUnreferencedTemps();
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
    } catch (e) {
      ErrorLog.instance.record(
        'audio trimmer: edit failed',
        StackTrace.current,
        kind: 'media',
        where: 'media:audio-trim-edit',
        errorType: '${e.runtimeType}',
      );
      _toast(l10n.trimmerEditFailed);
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
      // الملف العامل قبل التراجع صار يتيمًا (لا إعادة) فيُنظَّف.
      _cleanupUnreferencedTemps();
      Haptics.selectionClick();
    }
    if (mounted) setState(() => _busy = false);
  }

  // ------------------------------------------------------------------
  // الحفظ والخروج
  // ------------------------------------------------------------------
  /// طلب اسم التسجيل الجديد قبل أي حفظ: الحفظ لا يحدث تلقائيًا
  /// باسم مخترع. الاسم المقترح قابل للتعديل، وإلغاء الحوار يعني
  /// لا ملف جديد إطلاقًا والبقاء في المحرر.
  Future<String?> _askRecordingName(String suggested) async {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController(text: suggested);
    ctrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: ctrl.text.length,
    );
    try {
      return await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            final clean = cleanRecordingName(ctrl.text);
            return AlertDialog(
              title: Text(l10n.trimmerNameTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.trimmerNameBody,
                    style: TextStyle(
                      color: ThalabPalette.muted(ctx),
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setDialogState(() {}),
                    onSubmitted: (_) {
                      if (clean.isNotEmpty) Navigator.pop(ctx, clean);
                    },
                    decoration: InputDecoration(
                      hintText: l10n.trimmerNameHint,
                      errorText: clean.isEmpty ? l10n.trimmerNameEmpty : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: ThalabPalette.accent(context),
                    foregroundColor: ThalabPalette.onAccent(context),
                  ),
                  onPressed: clean.isEmpty
                      ? null
                      : () => Navigator.pop(ctx, clean),
                  child: Text(l10n.commonSave),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      // بعد أنيميشن إغلاق الحوار حتى لا يُستخدم المتحكم وهو مُتخلَّص منه.
      Future<void>.delayed(const Duration(milliseconds: 350), ctrl.dispose);
    }
  }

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
                    color: ThalabPalette.muted(ctx),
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

    final willEdit = choice == 'trim';
    if (willEdit) {
      final problem = validateTrim(
        total: _total,
        start: _start,
        end: _end,
        mode: TrimMode.keep,
      );
      if (problem != TrimProblem.none) {
        _toast(_problemText(l10n, problem));
        return;
      }
    }
    final edited = _hasEdits || willEdit;
    // الاسم أولًا: مقترح صادق (نطاق القص فيه) يعدّله المستخدم،
    // ولا يُكتب أي ملف قبل تأكيده.
    final suggested = cleanRecordingName(
      exportTitle(
        base: AudioStudioUtils.safeFileName(widget.initialTitle),
        suffix: edited ? l10n.trimmerTrimmedSuffix : l10n.trimmerCopySuffix,
        extension: 'm4a',
        rangeStart: willEdit ? _start : null,
        rangeEnd: willEdit ? _end : null,
      ),
    );
    final chosenName = await _askRecordingName(suggested);
    if (chosenName == null || chosenName.isEmpty || !mounted) return;

    setState(() {
      _busy = true;
      _busyLabel = l10n.trimmerBusySave;
    });
    try {
      var src = _working;
      if (willEdit) {
        final out = await _runEdit(_working, 'keep', _start, _end);
        if (out == null) throw Exception('edit failed');
        // فحص الناتج قبل الحفظ: تالف لا يصل إلى تسجيلاتي.
        final valid = await _editedOutputValid(out, _end - _start);
        if (!valid) {
          _tempFiles.remove(out);
          _deleteTempQuietly(out);
          throw Exception('edited output invalid');
        }
        src = out;
      } else if (_hasEdits) {
        final valid = await _editedOutputValid(src, _total);
        if (!valid) throw Exception('edited output invalid');
      }
      final outTitle =
          '$chosenName.${exportExtension(sourcePath: src, edited: edited)}';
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
      // الفصول تنتقل للناتج الجديد بمفتاح اسمه الفعلي: التصدير
      // يرجع المسار الحقيقي (النظام قد يضيف (1) عند التصادم)،
      // فالحفظ بالاسم المطلوب يعلّقها بملف آخر. قصّ الحفظ يعيد
      // تخطيطها على النطاق المحفوظ، والحفظ كما هو يبقيها.
      await AudioStudioUtils.saveBookmarks(
        exported,
        willEdit
            ? remapBookmarksAfterEdit(
                bookmarks: _bookmarks,
                mode: 'keep',
                start: _start,
                end: _end,
              )
            : _bookmarks,
      );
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
                    : ThalabPalette.muted(context),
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
