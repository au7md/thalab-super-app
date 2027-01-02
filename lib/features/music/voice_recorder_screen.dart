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

import '../../core/audio_playback_coordinator.dart';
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
import 'recorder_controller.dart';
import 'recording_chapters.dart';
import 'recording_logic.dart';
import '../../core/error_log.dart';

part 'voice_recorder_flow_part.dart';
part 'voice_recorder_views_part.dart';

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

class _VoiceRecorderScreenState extends State<VoiceRecorderScreen>
    with WidgetsBindingObserver {
  AppLocalizations get l10n => AppLocalizations.of(context);
  static const List<_Quality> _qualities = <_Quality>[
    _Quality('saver', 64000, 44100),
    _Quality('high', 128000, 44100),
    _Quality('excellent', 192000, 48000),
  ];

  final AudioChannelHub _hub = AudioChannelHub.instance;
  final AudioPlayer _preview = AudioPlayer();

  /// AUD-07: موقف المعاينة عند إزاحتها بمشغّل أحدث، بمرجع
  /// ثابت حتى يلغي إغلاق هذه الشاشة تسجيلها هي وحدها.
  late final Future<void> Function() _coordinatorPauser = _pauseForCoordinator;

  Future<void> _pauseForCoordinator() async {
    if (_preview.playing) await _preview.pause();
  }

  StreamSubscription<String>? _recSub;
  StreamSubscription<PlayerState>? _prevStateSub;
  StreamSubscription<Duration>? _prevPosSub;
  final ValueNotifier<Duration> _prevPos = ValueNotifier<Duration>(
    Duration.zero,
  );

  // AUD-06: الحالة والعدّاد والفصول ملك RecorderController
  // (مصدر واحد يستمع للإشعار دائمًا)؛ الشاشة تعرض منه فقط.
  final RecorderController _rec = RecorderController.instance;
  bool get _isRecording => _rec.isRecording;
  bool get _isPaused => _rec.isPaused;
  bool get _recBusy => _rec.busy;
  set _recBusy(bool v) => _rec.busy = v;
  ValueNotifier<Duration> get _elapsed => _rec.elapsed;
  List<int> get _bookmarksSec => _rec.bookmarksSec;

  int _recTab = 0;
  String _recQuery = '';
  String _recSort = 'new';
  int _qualityIdx = 1;
  Timer? _uiTimer;
  Timer? _ampTimer;

  /// الموجة لها مُبلِّغ مستقل تتقدم كلما وصلت سعة حقيقية،
  /// والعدّاد في المتحكم يتحرك من ساعة الإيقاف مباشرة.
  final ValueNotifier<int> _waveTick = ValueNotifier<int>(0);
  bool _ampInFlight = false;
  double _waveLevel = waveFloorLevel;
  final List<double> _waveBars = List<double>.filled(40, waveFloorLevel);

  List<_Rec> _recs = <_Rec>[];
  Map<String, String> _titles = <String, String>{};
  // فصول كل تسجيل بمفتاح اسم ملفه (نفس مفتاح التخزين audio_bookmarks).
  Map<String, List<int>> _chapters = <String, List<int>>{};
  bool _loading = true;
  String? _playingId;
  bool _previewPlaying = false;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _border =>
      _isDark ? ThalabPalette.borderDark : ThalabPalette.borderLight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // AUD-07: التسجيل عند الفتح، والمطالبة عند تشغيل
    // المعاينة وحده فلا يوقف مجرد فتح المسجل تلاوة جارية.
    AudioPlaybackCoordinator.instance.register(
      AudioPlaybackOwner.recorderPreview,
      _coordinatorPauser,
    );
    _hub.init();
    _recSub = _rec.events.listen(_onRecEvent);
    // تسجيل جارٍ من قبل فتح الشاشة يظهر كما هو بعد المزامنة.
    _rec.syncFromNative().then((_) {
      if (!mounted) return;
      if (_isRecording) _startLiveTickers();
      setState(() {});
    });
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // التسجيل نفسه يستمر أصليًا، لكن نبضتي الواجهة (عدّاد
      // 50ms وسعة 90ms عبر القناة) غير مشاهدتين في الخلفية.
      // الاستئناف أدناه يعيدهما ويلحق العدّاد من ساعة الإيقاف.
      _stopLiveTickers();
      return;
    }
    if (state != AppLifecycleState.resumed || !mounted) return;
    // AUD-06: المزامنة من الأصلي أولًا، ثم العدّاد يلحق فورًا
    // أو تنعكس نتيجة الحفظ/الإلغاء أثناء غيابنا في القائمة.
    _rec.syncFromNative().then((_) {
      if (!mounted) return;
      if (_isRecording) {
        _rec.refreshElapsed();
        _startLiveTickers();
        setState(() {});
      } else {
        _loadRecordings();
      }
    });
  }

  @override
  void dispose() {
    AudioPlaybackCoordinator.instance.unregister(
      AudioPlaybackOwner.recorderPreview,
      _coordinatorPauser,
    );
    WidgetsBinding.instance.removeObserver(this);
    _recSub?.cancel();
    _prevStateSub?.cancel();
    _prevPosSub?.cancel();
    _uiTimer?.cancel();
    _ampTimer?.cancel();
    // العدّاد والحالة في المتحكم: إغلاق الشاشة لا يوقفهما.
    _preview.dispose();
    _prevPos.dispose();
    _waveTick.dispose();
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
        await for (final entity in recDir.list()) {
          if (entity is! File) continue;
          final f = entity;
          final key = AudioStudioUtils.bookmarkKey(f.path);
          if (seenNames.contains(key)) continue;
          final st = await f.stat();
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
    // مدة صفر من MediaStore أو ملف خاص قديم لا تعني ملفًا بلا مدة:
    // نقرأها من الملف نفسه حتى لا يظهر التسجيل ناقصًا في القائمة.
    for (var i = 0; i < list.length; i++) {
      final r = list[i];
      if (r.durationSec > 0) continue;
      try {
        final ms = await AudioChannelHub.channel.invokeMethod<int>(
          'getAudioDurationMs',
          <String, dynamic>{'path': r.path, 'uri': r.uri},
        );
        if (ms != null && ms > 0) {
          list[i] = _Rec(
            id: r.id,
            title: r.title,
            path: r.path,
            uri: r.uri,
            durationSec: (ms / 1000).round(),
            dateMs: r.dateMs,
            sizeBytes: r.sizeBytes,
            isPrivate: r.isPrivate,
          );
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('voice_recorder_screen.dart: duration probe failed: $e');
        }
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
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accentReadable(context),
                    ),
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
          _stopLiveTickers(resetElapsed: true);
          await _hub.invoke<bool>('cancelRecord');
          _rec.markCancelled();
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
                  color: ThalabPalette.muted(context),
                  fontSize: 11.5,
                ),
              ),
              if (_recs.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  l10n.recorderSummary(
                    _recs.length,
                    AudioStudioUtils.clock(
                      _recs
                          .fold<int>(0, (sum, r) => sum + r.durationSec)
                          .toDouble(),
                      hundredths: false,
                    ),
                    formatRecordingBytes(
                      _recs.fold<int>(0, (sum, r) => sum + r.sizeBytes),
                    ),
                  ),
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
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
          ? (size.height * bars[i]).clamp(3.0, size.height).toDouble()
          : 6.0;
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
  bool shouldRepaint(covariant _LiveWavePainter old) {
    if (old.active != active ||
        old.color != color ||
        old.idleColor != idleColor ||
        old.bars.length != bars.length) {
      return true;
    }
    for (var i = 0; i < bars.length; i++) {
      if (old.bars[i] != bars[i]) return true;
    }
    return false;
  }
}
