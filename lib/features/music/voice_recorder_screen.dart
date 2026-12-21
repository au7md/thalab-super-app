import 'dart:async';
import 'dart:io';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

import '../../core/transitions.dart';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'audio_channel_hub.dart';
import 'audio_trimmer_screen.dart';
import '../../l10n/app_localizations.dart';
import 'music_controller.dart';
import 'recording_chapters.dart';
import '../../core/error_log.dart';

class _Rec {
  final String id;
  final String title;
  final String path;

  /// رابط محتوى MediaStore للتسجيلات العامة؛ المعاينة تفضّله
  /// على المسار الخام كما في مكتبة الصوتيات.
  final String uri;
  final int durationSec;
  final int dateMs;
  final int sizeBytes;
  final bool isPrivate;
  const _Rec({
    required this.id,
    required this.title,
    required this.path,
    this.uri = '',
    required this.durationSec,
    required this.dateMs,
    required this.sizeBytes,
    required this.isPrivate,
  });
}

class _Quality {
  final String code;
  final int bitrate;
  final int sampleRate;
  const _Quality(this.code, this.bitrate, this.sampleRate);

  String labelFor(AppLocalizations l10n) => switch (code) {
    'saver' => l10n.recorderQualitySaver,
    'high' => l10n.recorderQualityHigh,
    _ => l10n.recorderQualityExcellent,
  };
}

/// استوديو التسجيل: تسجيل بجودة مختارة، علامات مرجعية، إيقاف مؤقت، تحكم من الإشعار،
/// وقائمة تسجيلاتي مع تشغيل وقص ومشاركة وإعادة تسمية وحذف.
class VoiceRecorderScreen extends StatefulWidget {
  const VoiceRecorderScreen({super.key});

  @override
  State<VoiceRecorderScreen> createState() => _VoiceRecorderScreenState();
}

class _VoiceRecorderScreenState extends State<VoiceRecorderScreen> {
  AppLocalizations get l10n => AppLocalizations.of(context);
  static const List<_Quality> _qualities = <_Quality>[
    _Quality('saver', 64000, 44100),
    _Quality('high', 128000, 44100),
    _Quality('excellent', 192000, 48000),
  ];

  final AudioChannelHub _hub = AudioChannelHub.instance;
  final AudioPlayer _preview = AudioPlayer();
  StreamSubscription<String>? _recSub;
  StreamSubscription<PlayerState>? _prevStateSub;
  StreamSubscription<Duration>? _prevPosSub;
  final ValueNotifier<Duration> _prevPos = ValueNotifier<Duration>(
    Duration.zero,
  );

  bool _isRecording = false;
  bool _recBusy = false;
  int _recTab = 0;
  String _recQuery = '';
  String _recSort = 'new';
  bool _isPaused = false;
  int _qualityIdx = 1;
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _uiTimer;
  Timer? _ampTimer;
  final List<double> _waveBars = List<double>.filled(40, 0.12);
  final List<int> _bookmarksSec = <int>[];

  List<_Rec> _recs = <_Rec>[];
  Map<String, String> _titles = <String, String>{};
  // فصول كل تسجيل بمفتاح اسم ملفه (نفس مفتاح التخزين audio_bookmarks).
  Map<String, List<int>> _chapters = <String, List<int>>{};
  bool _loading = true;
  String? _playingId;
  bool _previewPlaying = false;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _border => _isDark ? MusicSunny.borderDark : MusicSunny.borderLight;

  @override
  void initState() {
    super.initState();
    _hub.init();
    _recSub = _hub.recActions.listen(_onRecAction);
    _prevStateSub = _preview.playerStateStream.listen((st) {
      if (!mounted) return;
      setState(() => _previewPlaying = st.playing);
      if (st.processingState == ProcessingState.completed) {
        _preview.pause();
        _preview.seek(Duration.zero);
      }
    });
    _prevPosSub = _preview.positionStream.listen((p) => _prevPos.value = p);
    SharedPreferences.getInstance().then((prefs) {
      final q = prefs.getInt('rec_quality_idx') ?? 1;
      if (mounted) {
        setState(() => _qualityIdx = q.clamp(0, _qualities.length - 1));
      }
    });
    _loadRecordings();
  }

  @override
  void dispose() {
    _recSub?.cancel();
    _prevStateSub?.cancel();
    _prevPosSub?.cancel();
    _uiTimer?.cancel();
    _ampTimer?.cancel();
    _stopwatch.stop();
    _preview.dispose();
    _prevPos.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ------------------------------------------------------------------
  // قائمة التسجيلات
  // ------------------------------------------------------------------
  Future<void> _loadRecordings() async {
    final titles = await AudioStudioUtils.loadCustomTitles();
    final chapters = await AudioStudioUtils.loadAllBookmarks();
    final list = <_Rec>[];
    final seenNames = <String>{};
    try {
      var granted = await _hub.invoke<bool>('hasAudioPermission') ?? true;
      if (!granted) {
        granted = await _hub.invoke<bool>('requestAudioPermission') ?? false;
      }
      if (granted) {
        final raw = await AudioChannelHub.channel.invokeMethod<List<dynamic>>(
          'getDeviceAudios',
        );
        for (final item in raw ?? <dynamic>[]) {
          if (item is! Map) continue;
          if (item['folder']?.toString() != 'Thalab Recordings') continue;
          final path = item['path']?.toString() ?? '';
          final uri = item['uri']?.toString() ?? '';
          if (path.isEmpty && uri.isEmpty) continue;
          if (path.isNotEmpty) {
            seenNames.add(AudioStudioUtils.bookmarkKey(path));
          }
          list.add(
            _Rec(
              id: item['id']?.toString() ?? path,
              title:
                  item['title']?.toString() ??
                  AudioStudioUtils.bookmarkKey(path),
              path: path,
              uri: uri,
              durationSec: (item['durationSec'] as num?)?.toInt() ?? 0,
              dateMs: ((item['dateAdded'] as num?)?.toInt() ?? 0) * 1000,
              sizeBytes: (item['size'] as num?)?.toInt() ?? 0,
              isPrivate: false,
            ),
          );
        }
      }
    } catch (e) {
      // فشل إذن/قناة الجهاز لا يختفي صامتًا في التطوير،
      // والقائمة الخاصة أسفل ما زالت تُعرض للمستخدم.
      if (kDebugMode) {
        debugPrint('voice_recorder_screen.dart: device list failed: $e');
      }
    }
    // تسجيلات قديمة محفوظة داخل التطبيق فقط (بدون نسخة في Music)
    try {
      final dir = await getApplicationDocumentsDirectory();
      final recDir = Directory('${dir.path}/voice_recordings');
      if (await recDir.exists()) {
        for (final f in recDir.listSync().whereType<File>()) {
          final key = AudioStudioUtils.bookmarkKey(f.path);
          if (seenNames.contains(key)) continue;
          final st = f.statSync();
          list.add(
            _Rec(
              id: f.path,
              title: key,
              path: f.path,
              durationSec: 0,
              dateMs: st.modified.millisecondsSinceEpoch,
              sizeBytes: st.size,
              isPrivate: true,
            ),
          );
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('voice_recorder_screen.dart: private list failed: $e');
      }
    }
    list.sort((a, b) => b.dateMs.compareTo(a.dateMs));
    if (!mounted) return;
    setState(() {
      _recs = list;
      _titles = titles;
      _chapters = chapters;
      _loading = false;
    });
  }

  String _titleOf(_Rec r) => _titles[r.id] ?? r.title;

  // ------------------------------------------------------------------
  // التسجيل
  // ------------------------------------------------------------------
  Future<void> _startRecording() async {
    if (_isRecording || _recBusy) return;
    _recBusy = true;
    try {
      await _startRecordingInner();
    } finally {
      _recBusy = false;
    }
  }

  Future<void> _startRecordingInner() async {
    if (_previewPlaying) await _preview.pause();
    final granted = await _hub.invoke<bool>('ensureRecordPermission') ?? false;
    if (!granted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.recorderMicPermission),
            action: SnackBarAction(
              label: l10n.recorderSettingsAction,
              onPressed: () => RafiqNotificationsService.instance.nativeAction(
                'openAppSettings',
              ),
            ),
          ),
        );
      return;
    }
    final dir = await getApplicationDocumentsDirectory();
    final recDir = Directory('${dir.path}/voice_recordings');
    if (!await recDir.exists()) await recDir.create(recursive: true);
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    // بادئة اسم الملف على القرص ثابتة عمدًا (مفاتيح الفصول مشتقة من
    // اسم الملف) فلا تتبع لغة الواجهة.
    const filePrefix = 'تسجيل_';
    final label =
        '$filePrefix${n.year}-${two(n.month)}-${two(n.day)}_${two(n.hour)}-${two(n.minute)}-${two(n.second)}';
    final path = '${recDir.path}/$label.m4a';
    final q = _qualities[_qualityIdx];

    try {
      final ok =
          await AudioChannelHub.channel.invokeMethod<bool>(
            'startRecord',
            <String, dynamic>{
              'path': path,
              'title': label,
              'bitrate': q.bitrate,
              'sampleRate': q.sampleRate,
            },
          ) ??
          false;
      if (!ok) {
        _toast(l10n.recorderStartFailed(''));
        return;
      }
      if (!mounted) return;
    } on PlatformException catch (e) {
      _toast(l10n.recorderStartFailed(e.message ?? ''));
      return;
    }

    _stopwatch
      ..reset()
      ..start();
    for (var i = 0; i < _waveBars.length; i++) {
      _waveBars[i] = 0.12;
    }
    setState(() {
      _isRecording = true;
      _isPaused = false;
      _bookmarksSec.clear();
    });
    Haptics.mediumImpact();

    // مؤقّت واحد 150ms للوقت والموجة معًا: كان مؤقّتان (100 و110)
    // يعيدان بناء الشاشة ~19 مرة/ثانية. أعشار الثانية ما زالت
    // تتحرك بسلاسة والموجة تتقدم بنفس الإيقاع تقريبًا.
    _uiTimer?.cancel();
    _ampTimer?.cancel();
    _ampTimer = null;
    _uiTimer = Timer.periodic(const Duration(milliseconds: 150), (_) async {
      if (!mounted || !_isRecording || _isPaused) return;
      var amp = 0.2;
      try {
        amp =
            await AudioChannelHub.channel.invokeMethod<double>(
              'getAmplitude',
            ) ??
            0.2;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('voice_recorder_screen.dart: getAmplitude failed: $e');
        }
      }
      if (mounted && _isRecording && !_isPaused) {
        setState(() {
          _waveBars.removeAt(0);
          _waveBars.add(amp.clamp(0.1, 1.0).toDouble());
        });
      }
    });
  }

  Future<void> _togglePause() async {
    if (!_isRecording || _recBusy) return;
    _recBusy = true;
    try {
      if (_isPaused) {
        final ok = await _hub.invoke<bool>('resumeRecord') ?? false;
        if (!ok) return;
        _stopwatch.start();
        if (mounted) setState(() => _isPaused = false);
      } else {
        final ok = await _hub.invoke<bool>('pauseRecord') ?? false;
        if (!ok) return;
        _stopwatch.stop();
        if (mounted) setState(() => _isPaused = true);
      }
    } finally {
      _recBusy = false;
    }
    Haptics.selectionClick();
  }

  Future<void> _stopAndSave() async {
    if (!_isRecording || _recBusy) return;
    _recBusy = true;
    try {
      await _stopAndSaveInner();
    } finally {
      _recBusy = false;
    }
  }

  Future<void> _stopAndSaveInner() async {
    _uiTimer?.cancel();
    _ampTimer?.cancel();
    _stopwatch.stop();
    final marks = List<int>.from(_bookmarksSec);
    String saved = '';
    try {
      saved =
          await AudioChannelHub.channel.invokeMethod<String>('stopRecord') ??
          '';
    } catch (e) {
      if (kDebugMode) {
        debugPrint('voice_recorder_screen.dart: stopRecord failed: $e');
      }
    }
    _stopwatch.reset();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _isPaused = false;
    });
    Haptics.mediumImpact();
    if (saved.isNotEmpty) {
      await AudioStudioUtils.saveBookmarks(saved, marks);
      _toast(l10n.recorderSavedToMusic);
    } else {
      _toast(l10n.recorderSaveFailed);
    }
    await _loadRecordings();
    if (saved.isNotEmpty) {
      try {
        await MusicController.instance.loadLibrary(silent: true);
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'voice_recorder_screen.dart: loadLibrary after stop failed: $e',
          );
        }
      }
    }
  }

  Future<void> _discard() async {
    if (!_isRecording || _recBusy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recorderCancelTitle),
        content: Text(l10n.recorderCancelBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.recorderKeepRecording),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    _uiTimer?.cancel();
    _ampTimer?.cancel();
    _stopwatch
      ..stop()
      ..reset();
    await _hub.invoke<bool>('cancelRecord');
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _isPaused = false;
      _bookmarksSec.clear();
    });
  }

  void _onRecAction(String action) {
    if (!mounted) return;
    if (action == 'paused') {
      _stopwatch.stop();
      setState(() => _isPaused = true);
    } else if (action == 'resumed') {
      _stopwatch.start();
      setState(() => _isPaused = false);
    } else if (action.startsWith('stopped:')) {
      final path = action.substring('stopped:'.length);
      _uiTimer?.cancel();
      _ampTimer?.cancel();
      _stopwatch
        ..stop()
        ..reset();
      final marks = List<int>.from(_bookmarksSec);
      setState(() {
        _isRecording = false;
        _isPaused = false;
      });
      if (path.isNotEmpty) {
        AudioStudioUtils.saveBookmarks(path, marks);
        _toast(l10n.recorderSavedCheck);
      } else {
        _toast(l10n.recorderSaveFailed);
      }
      _loadRecordings();
    } else if (action == 'cancelled') {
      _uiTimer?.cancel();
      _ampTimer?.cancel();
      _stopwatch
        ..stop()
        ..reset();
      setState(() {
        _isRecording = false;
        _isPaused = false;
        _bookmarksSec.clear();
      });
    }
  }

  String _fmtStopwatch() {
    final ms = _stopwatch.elapsedMilliseconds;
    final totalSec = ms ~/ 1000;
    final h = totalSec ~/ 3600;
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    final tenths = (ms % 1000) ~/ 100;
    return h > 0 ? '$h:$m:$s.$tenths' : '$m:$s.$tenths';
  }

  // ------------------------------------------------------------------
  // عمليات على التسجيلات
  // ------------------------------------------------------------------
  /// تحميل معاينة تسجيل: رابط المحتوى أولًا ثم المسار، كما في
  /// مكتبة الصوتيات — تسجيل عام بعد إعادة تثبيت قد لا يُفتح بمساره.
  Future<void> _loadPreview(_Rec r) async {
    Object? lastError;
    final uris = <Uri>[
      if (r.uri.trim().isNotEmpty && Uri.tryParse(r.uri)?.scheme == 'content')
        Uri.parse(r.uri),
      if (r.path.trim().isNotEmpty) Uri.file(r.path),
    ];
    for (final uri in uris) {
      try {
        await _preview.setAudioSource(AudioSource.uri(uri));
        return;
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? StateError('recording has no playable source');
  }

  Future<void> _togglePreview(_Rec r) async {
    if (_isRecording) return;
    try {
      if (_playingId == r.id) {
        if (_previewPlaying) {
          await _preview.pause();
        } else {
          _preview.play();
        }
        return;
      }
      setState(() => _playingId = r.id);
      await _loadPreview(r);
      _preview.play();
    } catch (e) {
      ErrorLog.instance.record(
        'voice recorder: preview play failed',
        StackTrace.current,
        kind: 'media',
        where: 'music:voice-preview',
        errorType: '${e.runtimeType}',
      );
      _toast(l10n.recorderPlayFailed);
      if (mounted) setState(() => _playingId = null);
    }
  }

  Future<void> _openTrimmer(_Rec r) async {
    if (_previewPlaying) await _preview.pause();
    if (!mounted) return;
    await Navigator.push<bool>(
      context,
      ThalabPageRoute<bool>(
        builder: (_) => AudioTrimmerStudioScreen(
          filePath: r.path,
          initialTitle: _titleOf(r),
        ),
      ),
    );
    if (mounted) await _loadRecordings();
    try {
      await MusicController.instance.loadLibrary(silent: true);
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'voice_recorder_screen.dart: loadLibrary after delete failed: $e',
        );
      }
    }
  }

  Future<void> _rename(_Rec r) async {
    final ctrl = TextEditingController(text: _titleOf(r));
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recorderRenameTitle),
        content: TextField(controller: ctrl, autofocus: true),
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
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newName == null || newName.isEmpty) return;
    final map = Map<String, String>.from(_titles);
    map[r.id] = newName;
    await AudioStudioUtils.saveCustomTitles(map);
    if (mounted) setState(() => _titles = map);
  }

  Future<void> _delete(_Rec r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recorderDeleteTitle),
        content: Text(l10n.musicDeleteTrackBody(_titleOf(r))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (_playingId == r.id) {
      await _preview.stop();
      _playingId = null;
    }
    var done = false;
    if (r.isPrivate) {
      try {
        await File(r.path).delete();
        done = true;
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'voice_recorder_screen.dart: delete recording file failed: $e',
          );
        }
      }
    } else {
      try {
        final removed = await AudioChannelHub.channel
            .invokeMethod<List<dynamic>>('deleteAudios', <String, dynamic>{
              'ids': <String>[r.id],
              'paths': <String>[r.path],
            });
        done =
            removed != null && removed.map((e) => e.toString()).contains(r.id);
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'voice_recorder_screen.dart: delete device recording failed: $e',
          );
        }
      }
    }
    if (done && !r.isPrivate) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final twin = File(
          '${dir.path}/voice_recordings/${r.path.split('/').last}',
        );
        if (await twin.exists()) await twin.delete();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('voice_recorder_screen.dart: twin delete failed: $e');
        }
      }
    }
    if (done) await AudioStudioUtils.removeBookmarks(r.path);
    _toast(done ? l10n.recorderDeleted : l10n.recorderDeleteFailed);
    await _loadRecordings();
  }

  List<int> _chaptersOf(_Rec r) =>
      _chapters[AudioStudioUtils.bookmarkKey(r.path)] ?? const <int>[];

  String _chapterTime(int sec) =>
      AudioStudioUtils.clock(sec.toDouble(), hundredths: false);

  /// الانتقال لفصل: يحمّل التسجيل في المعاينة إن لم يكن محمّلًا، ثم
  /// يقفز للفصل ويشغّل — الفصول كانت تُحفظ ولا تُستخدم إلا في القاصّ.
  Future<void> _seekToChapter(_Rec r, int sec) async {
    if (_isRecording) return;
    try {
      if (_playingId != r.id) {
        setState(() => _playingId = r.id);
        await _loadPreview(r);
      }
      await _preview.seek(Duration(seconds: sec));
      _preview.play();
    } catch (e) {
      ErrorLog.instance.record(
        'voice recorder: preview seek failed',
        StackTrace.current,
        kind: 'media',
        where: 'music:voice-preview-seek',
        errorType: '${e.runtimeType}',
      );
      _toast(l10n.recorderPlayFailed);
      if (mounted) setState(() => _playingId = null);
    }
  }

  /// إضافة فصل عند موضع المعاينة الحالي، حتى بعد انتهاء التسجيل بزمن.
  Future<void> _addChapterHere(_Rec r) async {
    final l10n = AppLocalizations.of(context);
    final sec = _prevPos.value.inSeconds;
    final current = _chaptersOf(r);
    final updated = addChapter(current, sec);
    if (updated.length == current.length) {
      _toast(l10n.recorderChapterExists);
      return;
    }
    await AudioStudioUtils.saveBookmarks(r.path, updated);
    if (!mounted) return;
    setState(() {
      _chapters = <String, List<int>>{
        ..._chapters,
        AudioStudioUtils.bookmarkKey(r.path): updated,
      };
    });
    Haptics.selectionClick();
    _toast(l10n.recorderChapterAdded(_chapterTime(sec)));
  }

  Future<void> _confirmDeleteChapter(_Rec r, int sec) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recorderDeleteChapterTitle),
        content: Text(l10n.recorderDeleteChapterBody(_chapterTime(sec))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final updated = removeChapter(_chaptersOf(r), sec);
    await AudioStudioUtils.saveBookmarks(r.path, updated);
    if (!mounted) return;
    setState(() {
      _chapters = <String, List<int>>{
        ..._chapters,
        AudioStudioUtils.bookmarkKey(r.path): updated,
      };
    });
  }

  void _showInfo(_Rec r) {
    final size = r.sizeBytes >= 1024 * 1024
        ? '${(r.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '${(r.sizeBytes / 1024).toStringAsFixed(0)} KB';
    final d = DateTime.fromMillisecondsSinceEpoch(r.dateMs);
    String two(int v) => v.toString().padLeft(2, '0');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _titleOf(r),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 14),
              _infoRow(
                l10n.musicInfoDuration,
                AudioStudioUtils.clock(
                  r.durationSec.toDouble(),
                  hundredths: false,
                ),
              ),
              _infoRow(l10n.musicInfoSize, size),
              _infoRow(
                l10n.recorderInfoDate,
                '${d.year}/${two(d.month)}/${two(d.day)} • ${two(d.hour)}:${two(d.minute)}',
              ),
              _infoRow(l10n.musicInfoLocation, r.path),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(
              k,
              style: TextStyle(color: MusicSunny.muted(context), fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // الواجهة
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isRecording,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final choice = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.recorderInProgressTitle),
            content: Text(l10n.recorderSaveBeforeExit),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'stay'),
                child: Text(l10n.recorderContinue),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'discard'),
                child: Text(
                  l10n.commonDelete,
                  style: TextStyle(
                    color: ThalabPalette.readable(context, MusicSunny.ember),
                  ),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                ),
                onPressed: () => Navigator.pop(ctx, 'save'),
                child: Text(l10n.recorderSaveAndExit),
              ),
            ],
          ),
        );
        if (choice == 'save') {
          await _stopAndSave();
          nav.pop();
        } else if (choice == 'discard') {
          _uiTimer?.cancel();
          _ampTimer?.cancel();
          _stopwatch
            ..stop()
            ..reset();
          await _hub.invoke<bool>('cancelRecord');
          nav.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(l10n.recorderStudioTitle)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
          children: [
            SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  icon: const Icon(Icons.mic_rounded),
                  label: Text(l10n.recorderStartRecording),
                ),
                ButtonSegment(
                  value: 1,
                  icon: const Icon(Icons.folder_special_rounded),
                  label: Text(l10n.recorderMyRecordings(_recs.length)),
                ),
              ],
              selected: {_recTab},
              onSelectionChanged: (v) => setState(() => _recTab = v.first),
            ),
            const SizedBox(height: 14),
            if (_recTab == 0) _buildRecorderCard(),
            if (_recTab == 1) ...[
              TextField(
                onChanged: (v) =>
                    setState(() => _recQuery = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: l10n.commonSearch,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final e in [
                    ('new', l10n.musicSortNewest),
                    ('old', l10n.musicSortOldest),
                    ('name', l10n.musicSortName),
                    ('long', l10n.musicSortLongest),
                  ])
                    ChoiceChip(
                      label: Text(e.$2),
                      selected: _recSort == e.$1,
                      onSelected: (_) => setState(() => _recSort = e.$1),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            if (_recTab == 1) ...[
              Row(
                children: [
                  Icon(
                    Icons.folder_special_rounded,
                    size: 19,
                    color: ThalabPalette.accent(context),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    l10n.recorderMyRecordings(_recs.length),
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                l10n.recorderAutoSaveNote,
                style: TextStyle(
                  color: MusicSunny.muted(context),
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 10),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.all(30),
                  child: ThalabLoading(label: l10n.recorderLoading),
                )
              else if (_recs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: FoxEmptyState(
                    mood: FoxMood.listening,
                    title: l10n.recorderEmpty,
                    subtitle: l10n.recorderAutoSaveNote,
                  ),
                )
              else
                ..._visibleRecs().map(_buildRecTile),
            ],
          ],
        ),
      ),
    );
  }

  List<_Rec> _visibleRecs() {
    final list = _recs
        .where(
          (r) =>
              _recQuery.isEmpty ||
              _titleOf(r).toLowerCase().contains(_recQuery),
        )
        .toList();
    switch (_recSort) {
      case 'old':
        list.sort((a, b) => a.dateMs.compareTo(b.dateMs));
        break;
      case 'name':
        list.sort((a, b) => _titleOf(a).compareTo(_titleOf(b)));
        break;
      case 'long':
        list.sort((a, b) => b.durationSec.compareTo(a.durationSec));
        break;
      default:
        list.sort((a, b) => b.dateMs.compareTo(a.dateMs));
    }
    return list;
  }

  Widget _buildRecorderCard() {
    final accent = _isRecording
        ? MusicSunny.ember
        : ThalabPalette.accent(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _border, width: 1.5),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _isRecording
                  ? (_isPaused
                        ? l10n.recorderPausedBadge
                        : l10n.recorderRecordingBadge)
                  : l10n.recorderReadyBadge,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _fmtStopwatch(),
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              fontSize: 46,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 56,
            width: double.infinity,
            child: CustomPaint(
              painter: _LiveWavePainter(
                bars: List<double>.from(_waveBars),
                active: _isRecording && !_isPaused,
                color: accent,
                idleColor: _border,
              ),
            ),
          ),
          if (!_isRecording) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: List<Widget>.generate(_qualities.length, (i) {
                final sel = i == _qualityIdx;
                final preset = ThemeController.instance.accent.value;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(
                      '${_qualities[i].labelFor(AppLocalizations.of(context))} • ${_qualities[i].bitrate ~/ 1000}k • ${(_qualities[i].bitrate * 60 / 8 / 1000000).toStringAsFixed(2)} MB/min',
                      style: TextStyle(
                        fontSize: ThalabType.captionLg,
                        fontWeight: FontWeight.w800,
                        color: sel ? preset.onAccent : null,
                      ),
                    ),
                    selected: sel,
                    selectedColor: preset.primary,
                    showCheckmark: false,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) async {
                      setState(() => _qualityIdx = i);
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setInt('rec_quality_idx', i);
                    },
                  ),
                );
              }),
            ),
          ],
          if (_bookmarksSec.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _bookmarksSec
                  .map(
                    (s) => Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        Icons.flag_rounded,
                        size: 14,
                        color: ThalabPalette.accent(context),
                      ),
                      label: Text(
                        AudioStudioUtils.clock(s.toDouble(), hundredths: false),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              if (_isRecording)
                IconButton(
                  tooltip: l10n.recorderCancelDeleteTooltip,
                  iconSize: 28,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: ThalabPalette.readable(context, MusicSunny.ember),
                  ),
                  onPressed: _discard,
                ),
              if (_isRecording)
                IconButton(
                  tooltip: _isPaused
                      ? l10n.recorderResumeTooltip
                      : l10n.recorderPauseTooltip,
                  iconSize: 40,
                  icon: Icon(
                    _isPaused
                        ? Icons.play_circle_filled_rounded
                        : Icons.pause_circle_filled_rounded,
                  ),
                  onPressed: _togglePause,
                ),
              PressableScale(
                semanticLabel: _isRecording
                    ? l10n.recorderStopAndSave
                    : l10n.recorderStartRecording,
                onTap: _isRecording ? _stopAndSave : _startRecording,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.35),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    _isRecording ? Icons.check_rounded : Icons.mic_rounded,
                    color: ThemeController.instance.accent.value.onAccent,
                    size: 38,
                  ),
                ),
              ),
              if (_isRecording)
                IconButton(
                  tooltip: l10n.recorderBookmarkTooltip,
                  iconSize: 28,
                  icon: Icon(
                    Icons.flag_rounded,
                    color: ThalabPalette.accent(context),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    final sec = _stopwatch.elapsed.inSeconds;
                    if (_bookmarksSec.length >= 200 ||
                        _bookmarksSec.contains(sec)) {
                      _toast(
                        AppLocalizations.of(context).recorderChapterExists,
                      );
                      return;
                    }
                    setState(() {
                      _bookmarksSec
                        ..add(sec)
                        ..sort();
                    });
                  },
                ),
            ],
          ),
          if (_isRecording)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                l10n.recorderBackgroundNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: MusicSunny.muted(context),
                  fontSize: 11.5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecTile(_Rec r) {
    final isThis = _playingId == r.id;
    final playing = isThis && _previewPlaying;
    final d = DateTime.fromMillisecondsSinceEpoch(r.dateMs);
    String two(int v) => v.toString().padLeft(2, '0');
    final meta =
        '${d.year}/${two(d.month)}/${two(d.day)} • ${two(d.hour)}:${two(d.minute)}'
        '${r.durationSec > 0 ? ' • ${AudioStudioUtils.clock(r.durationSec.toDouble(), hundredths: false)}' : ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
      decoration: BoxDecoration(
        color: isThis
            ? ThalabPalette.accent(context).withValues(alpha: 0.08)
            : _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isThis ? ThalabPalette.accent(context) : _border,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.recorderPreviewPlayPause,
                iconSize: 38,
                icon: Icon(
                  playing
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                  color: ThalabPalette.accent(context),
                ),
                onPressed: () => _togglePreview(r),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titleOf(r),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      style: TextStyle(
                        color: MusicSunny.muted(context),
                        fontSize: ThalabType.captionLg,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.trimmerTitle,
                icon: Icon(
                  Icons.content_cut_rounded,
                  color: ThalabPalette.accentIcon(context),
                  size: 21,
                ),
                onPressed: () => _openTrimmer(r),
              ),
              PopupMenuButton<String>(
                tooltip: l10n.musicMoreOptions,
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: MusicSunny.muted(context),
                ),
                onSelected: (v) {
                  if (v == 'share') Share.shareXFiles([XFile(r.path)]);
                  if (v == 'rename') _rename(r);
                  if (v == 'info') _showInfo(r);
                  if (v == 'delete') _delete(r);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'share', child: Text(l10n.commonShare)),
                  PopupMenuItem(
                    value: 'rename',
                    child: Text(l10n.musicTrackRename),
                  ),
                  PopupMenuItem(
                    value: 'info',
                    child: Text(l10n.recorderDetailsAction),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      l10n.commonDelete,
                      style: TextStyle(
                        color: ThalabPalette.readable(
                          context,
                          MusicSunny.ember,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (isThis)
            ValueListenableBuilder<Duration>(
              valueListenable: _prevPos,
              builder: (context, pos, _) {
                final total = _preview.duration ?? Duration.zero;
                final maxMs = total.inMilliseconds <= 0
                    ? 1.0
                    : total.inMilliseconds.toDouble();
                final cur = pos.inMilliseconds
                    .toDouble()
                    .clamp(0.0, maxMs)
                    .toDouble();
                return Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      Text(
                        AudioStudioUtils.clock(cur / 1000, hundredths: false),
                        style: const TextStyle(fontSize: 11),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                          ),
                          child: Slider(
                            value: cur,
                            min: 0,
                            max: maxMs,
                            activeColor: ThalabPalette.accent(context),
                            onChanged: (v) => _preview.seek(
                              Duration(milliseconds: v.round()),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        AudioStudioUtils.clock(maxMs / 1000, hundredths: false),
                        style: const TextStyle(fontSize: 11),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                );
              },
            ),
          if (_chaptersOf(r).isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
              child: ValueListenableBuilder<Duration>(
                valueListenable: _prevPos,
                builder: (context, pos, _) {
                  final chapters = _chaptersOf(r);
                  final activeIdx = isThis
                      ? chapterIndexAt(chapters, pos.inSeconds)
                      : -1;
                  final l10n = AppLocalizations.of(context);
                  return Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      for (var i = 0; i < chapters.length; i++)
                        Semantics(
                          button: true,
                          label: l10n.recorderChapterAt(
                            _chapterTime(chapters[i]),
                          ),
                          hint: l10n.recorderChapterDeleteHint,
                          onTap: () => _seekToChapter(r, chapters[i]),
                          onLongPress: () =>
                              _confirmDeleteChapter(r, chapters[i]),
                          child: ExcludeSemantics(
                            child: GestureDetector(
                              onTap: () => _seekToChapter(r, chapters[i]),
                              onLongPress: () =>
                                  _confirmDeleteChapter(r, chapters[i]),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: ThalabTouch.min,
                                  minWidth: ThalabTouch.min,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: i == activeIdx
                                      ? ThemeController
                                            .instance
                                            .accent
                                            .value
                                            .primary
                                      : _cardBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: _border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.flag_rounded,
                                      size: 16,
                                      color: i == activeIdx
                                          ? ThemeController
                                                .instance
                                                .accent
                                                .value
                                                .onAccent
                                          : MusicSunny.readable(
                                              context,
                                              ThalabPalette.accent(context),
                                            ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _chapterTime(chapters[i]),
                                      textDirection: TextDirection.ltr,
                                      style: TextStyle(
                                        fontSize: ThalabType.captionLg,
                                        fontWeight: FontWeight.w800,
                                        color: i == activeIdx
                                            ? ThemeController
                                                  .instance
                                                  .accent
                                                  .value
                                                  .onAccent
                                            : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          if (isThis)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.recorderChapterAt(''),
                    onPressed: _chaptersOf(r).isEmpty
                        ? null
                        : () {
                            final t = previousChapterSec(
                              _chaptersOf(r),
                              _prevPos.value.inSeconds,
                            );
                            if (t != null) _seekToChapter(r, t);
                          },
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                  IconButton(
                    tooltip: l10n.recorderChapterAt(''),
                    onPressed: _chaptersOf(r).isEmpty
                        ? null
                        : () {
                            final t = nextChapterSec(
                              _chaptersOf(r),
                              _prevPos.value.inSeconds,
                            );
                            if (t != null) _seekToChapter(r, t);
                          },
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, ThalabTouch.min),
                    ),
                    onPressed: () => _addChapterHere(r),
                    icon: Icon(
                      Icons.flag_rounded,
                      size: 18,
                      color: MusicSunny.readable(
                        context,
                        ThalabPalette.accent(context),
                      ),
                    ),
                    label: Text(
                      AppLocalizations.of(context).recorderAddChapterHere,
                      style: TextStyle(
                        fontSize: ThalabType.body,
                        fontWeight: FontWeight.w800,
                        color: MusicSunny.readable(
                          context,
                          ThalabPalette.accent(context),
                        ),
                      ),
                    ),
                  ),
                  if (_chaptersOf(r).isNotEmpty)
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).recorderChaptersHint,
                        style: TextStyle(
                          color: MusicSunny.muted(context),
                          fontSize: ThalabType.captionLg,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LiveWavePainter extends CustomPainter {
  final List<double> bars;
  final bool active;
  final Color color;
  final Color idleColor;

  const _LiveWavePainter({
    required this.bars,
    required this.active,
    required this.color,
    required this.idleColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty || size.width <= 0) return;
    final slot = size.width / bars.length;
    final w = slot * 0.55;
    final paint = Paint()..color = active ? color : idleColor;
    for (var i = 0; i < bars.length; i++) {
      final h = active
          ? (size.height * bars[i]).clamp(6.0, size.height).toDouble()
          : 8.0;
      final cx = (i + 0.5) * slot;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, size.height / 2),
            width: w,
            height: h,
          ),
          const Radius.circular(3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiveWavePainter old) => true;
}
