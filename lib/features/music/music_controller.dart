import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/locale_controller.dart';
import '../../l10n/app_localizations.dart';
import 'audio_channel_hub.dart';
import 'eq_logic.dart';
import 'library_radio.dart';
import 'long_audio_shelf.dart';
import 'listening_stats.dart';
import 'lyrics_logic.dart';
import 'm3u_playlist.dart';
import 'music_models.dart';
import 'playlist_logic.dart';
import 'practice_transcript.dart';

/// العقل المركزي لقسم الموسيقى: مشغّل واحد للتطبيق كله (يكمل التشغيل بين الأقسام)،
/// المكتبة، الطابور، المفضلة، القوائم، المؤقّت، الإحصاءات، واستكمال الاستماع.
class MusicController extends ChangeNotifier {
  /// نصوص رسائل/بيانات المتحكم بلغة الواجهة المحفوظة (بلا BuildContext).
  AppLocalizations get _l10n =>
      lookupAppLocalizations(LocaleController.instance.locale.value);
  MusicController._();
  static final MusicController instance = MusicController._();

  /// المعادل الحقيقي للمنصة (AndroidEqualizer داخل just_audio، بلا حزمة
  /// جديدة): يُركَّب على خط صوت المشغّل منذ إنشائه لأن just_audio لا يقبل
  /// إضافة تأثير بعد الإنشاء، لكنه يبقى مطفأً حتى يفعّله المستخدم،
  /// ونطاقاته/مداه يأتيان من الجهاز نفسه. خارج أندرويد لا يُركَّب أصلًا
  /// وتقول الواجهة بصدق إنه غير متاح بدل منزلقات وهمية.
  final AndroidEqualizer equalizer = AndroidEqualizer();
  late final AudioPlayer player = AudioPlayer(
    audioPipeline: Platform.isAndroid
        ? AudioPipeline(androidAudioEffects: <AndroidAudioEffect>[equalizer])
        : null,
  );
  final AudioChannelHub _hub = AudioChannelHub.instance;

  bool get eqSupported => Platform.isAndroid;

  /// إعدادات المعادل المحفوظة (تفعيل + كسب النطاقات).
  EqSettings eqSettings = const EqSettings();

  /// هل ردّ الجهاز بمعلمات معادل فعلية؟ null = لم تُطلب بعد (المعلمات
  /// لا تصل إلا بعد أول تحميل مقطع)، false = الجهاز/النظام رفضها.
  bool? eqAvailable;
  bool _eqRestoreHooked = false;

  /// كلمات أرفقها المستخدم بنفسه لكل مقطع (انظر lyrics_logic.dart
  /// لقرار النسخة الاحتياطية).
  Map<String, TrackLyrics> lyrics = <String, TrackLyrics>{};

  // حالات عالية التكرار (لا تعيد بناء الشاشة كلها)
  final ValueNotifier<Duration> position =
      ValueNotifier<Duration>(Duration.zero);
  final ValueNotifier<Duration> duration =
      ValueNotifier<Duration>(Duration.zero);
  final ValueNotifier<bool> playing = ValueNotifier<bool>(false);
  final ValueNotifier<int> sleepLeft = ValueNotifier<int>(0);
  final ValueNotifier<String> sleepLabel = ValueNotifier<String>('');

  final StreamController<String> _msgs = StreamController<String>.broadcast();
  Stream<String> get messages => _msgs.stream;
  void _say(String m) => _msgs.add(m);

  bool _inited = false;
  bool _bound = false;

  // ---------------- المكتبة ----------------
  List<ThalabAudioTrack> tracks = <ThalabAudioTrack>[];
  bool isLoading = true;
  bool permissionDenied = false;
  Set<String> favorites = <String>{};
  Map<String, List<String>> playlists = <String, List<String>>{};
  Map<String, String> customTitles = <String, String>{};
  Map<String, int> playCounts = <String, int>{};
  List<String> recentIds = <String>[];

  /// محطات «محطة مكتبتي» المحفوظة: قواعد قابلة لإعادة التوليد
  /// (وضع + خلط) بلا معرّفات مقاطع — انظر library_radio.dart.
  List<LibraryRadioStation> radioStations = <LibraryRadioStation>[];

  /// عناصر «رفّ الصوتيات الطويلة» (Mu2): مواضع وعلامات وسرعات
  /// بمفاتيح اسم/مدة — انظر long_audio_shelf.dart لقرار النسخة.
  List<LongShelfItem> longShelf = <LongShelfItem>[];

  /// مقاطع تدريب A–B (Mu1) وتفريغات يدوية (Mu5) بمفاتيح اسم/مدة
  /// — انظر practice_transcript.dart لقرار النسخة الاحتياطية.
  List<PracticeSegment> practiceSegments = <PracticeSegment>[];
  List<TranscriptDoc> transcripts = <TranscriptDoc>[];

  /// حلقة A–B الجارية؛ null = لا تكرار مقطع. تُطفأ عند تغيّر
  /// المقطع الجاري أو إيقاف المشغّل، فلا تقفز في مقطع آخر.
  final ValueNotifier<PracticeSegment?> activePracticeLoop =
      ValueNotifier<PracticeSegment?>(null);
  bool _practiceSeeking = false;

  /// وقت الاستماع المتراكم وآخر استماعة محسوبة لكل مقطع
  /// (العدّ نفسه في [playCounts] — انظر listening_stats.dart
  /// لتعريف الاستماعة الصادق وعتبتها).
  Map<String, TrackListeningStat> listeningStats =
      <String, TrackListeningStat>{};
  final PlaySessionTracker _session = PlaySessionTracker();
  final Map<String, int> _resume = <String, int>{};

  // ---------------- الطابور والتشغيل ----------------
  List<ThalabAudioTrack> _queue = <ThalabAudioTrack>[];
  List<int> _order = <int>[];
  int _orderPos = -1;
  bool shuffle = false;
  RepeatMode repeat = RepeatMode.off;
  double speed = 1.0;
  bool _completionHandled = false;
  int _lastPersistSec = -1;

  // ---------------- المؤقّت ----------------
  Timer? _sleepTimer;
  bool sleepAtTrackEnd = false;
  double _fadeVol = 1.0;

  ThalabAudioTrack? get current => (_orderPos >= 0 && _orderPos < _order.length)
      ? _queue[_order[_orderPos]]
      : null;
  List<ThalabAudioTrack> get queueInPlayOrder =>
      _order.map((i) => _queue[i]).toList();
  int get currentOrderPos => _orderPos;
  bool get hasQueue => _queue.isNotEmpty;

  String titleOf(ThalabAudioTrack t) => customTitles[t.id] ?? t.title;

  // ===================================================================
  // التهيئة
  // ===================================================================
  Future<void> init() async {
    if (_inited) return;
    _inited = true;
    _hub.init();
    _hub.mediaActions.listen(_onMediaAction);
    _bindPlayer();
    await _loadPrefs();
    await loadLibrary(restoreLast: true);
  }

  void _bindPlayer() {
    if (_bound) return;
    _bound = true;
    player.playerStateStream.listen((st) {
      playing.value = st.playing;
      if (st.processingState == ProcessingState.completed) {
        _onCompleted();
      }
      if (!st.playing) {
        _persistPosition();
        _flushSessionSeconds(save: true);
      }
      _pushNotification();
      notifyListeners();
    });
    player.positionStream.listen((p) {
      position.value = p;
      _enforcePracticeLoop(p);
      if (_session.onPosition(p, playing: player.playing)) {
        final t = current;
        if (t != null && t.id == _session.trackId) _countPlay(t);
      }
      if (p.inSeconds != _lastPersistSec && p.inSeconds % 5 == 0) {
        _lastPersistSec = p.inSeconds;
        _persistPosition();
      }
    });
    player.durationStream.listen((d) {
      if (d != null) {
        duration.value = d;
        _pushNotification();
      }
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    // قيمة مخزّنة بنوع خاطئ (نسخة مشوّهة/محرّرة يدويًا) ترمي عند
    // القراءة المكتوبة النوع — تُعامل كغيابها ولا تُسقط القسم.
    List<String> stringList(String key) {
      try {
        return prefs.getStringList(key) ?? <String>[];
      } catch (_) {
        return <String>[];
      }
    }

    favorites = stringList('audio_favorite_ids').toSet();
    recentIds = stringList('audio_recent_ids');
    shuffle = prefs.getBool('audio_shuffle') ?? false;
    repeat =
        RepeatMode.values[(prefs.getInt('audio_repeat_mode') ?? 0).clamp(0, 2)];
    speed = prefs.getDouble('audio_speed') ?? 1.0;

    // فكّ متسامح: قيمة مشوّهة (نسخة معدّلة/قديمة) تُتخطى بدل ما
    // توقّع تهيئة القسم كله بـcast فاشل.
    playlists = decodePlaylists(prefs.getString('audio_custom_playlists'));
    customTitles = decodeIdTitles(prefs.getString('audio_custom_titles'));
    playCounts = decodeIdCounts(prefs.getString('audio_play_counts'));
    _resume
      ..clear()
      ..addAll(decodeIdCounts(prefs.getString('audio_resume_positions')));
    listeningStats =
        decodeListeningStats(prefs.getString(listeningStatsPrefsKey));
    String? stringOrNull(String key) {
      try {
        return prefs.getString(key);
      } catch (_) {
        return null;
      }
    }

    radioStations =
        decodeLibraryRadioStations(stringOrNull(libraryRadioStationsPrefsKey));
    longShelf = decodeLongShelf(stringOrNull(longShelfPrefsKey));
    practiceSegments =
        decodePracticeSegments(stringOrNull(practiceSegmentsPrefsKey));
    transcripts = decodeTranscripts(stringOrNull(transcriptsPrefsKey));
    lyrics = decodeLyricsStore(stringOrNull(lyricsPrefsKey));
    eqSettings = decodeEqSettings(stringOrNull(eqPrefsKey));
    _hookEqRestore();
  }

  // ===================================================================
  // الكلمات (من المستخدم فقط)
  // ===================================================================
  TrackLyrics? lyricsOf(ThalabAudioTrack t) => lyrics[t.id];
  bool hasLyrics(String trackId) => lyrics.containsKey(trackId);

  Future<void> _saveLyrics() async {
    final prefs = await SharedPreferences.getInstance();
    if (lyrics.isEmpty) {
      await prefs.remove(lyricsPrefsKey);
    } else {
      await prefs.setString(lyricsPrefsKey, encodeLyricsStore(lyrics));
    }
  }

  /// يرفق/يستبدل كلمات مقطع. يرجع رمز خطأ validateLyricsText أو null.
  Future<String?> setLyrics(
    ThalabAudioTrack t,
    String text, {
    String sourceName = '',
  }) async {
    final error = validateLyricsText(text);
    if (error != null) return error;
    lyrics[t.id] = TrackLyrics(
      text: text.trim(),
      sourceName: sourceName,
      updatedMs: DateTime.now().millisecondsSinceEpoch,
    );
    notifyListeners();
    await _saveLyrics();
    return null;
  }

  Future<void> removeLyrics(ThalabAudioTrack t) async {
    if (lyrics.remove(t.id) == null) return;
    notifyListeners();
    await _saveLyrics();
  }

  // ===================================================================
  // المعادل الصوتي (حقيقي، من الجهاز)
  // ===================================================================
  /// معلمات الجهاز تصل بعد أول تفعيل للمشغّل (أول تحميل مقطع)؛ نعلّق
  /// استرجاع الإعدادات على وصولها مرة واحدة بدل افتراض نطاقات.
  void _hookEqRestore() {
    if (!eqSupported || _eqRestoreHooked) return;
    _eqRestoreHooked = true;
    if (eqSettings.enabled) {
      // التفعيل قبل التنشيط يُحمل في رسالة إنشاء التأثير نفسها.
      unawaited(equalizer.setEnabled(true).catchError((_) {}));
    }
    unawaited(() async {
      try {
        final params = await equalizer.parameters;
        eqAvailable = params.bands.isNotEmpty;
        final saved = eqSettings.gainsDb;
        if (saved.length == params.bands.length) {
          for (var i = 0; i < params.bands.length; i++) {
            final gain = saved[i].clamp(params.minDecibels, params.maxDecibels);
            await params.bands[i].setGain(gain.toDouble());
          }
        }
        // عدد نطاقات مختلف (جهاز آخر/نسخة مستوردة): لا نطبّق كسبًا على
        // ترددات غير التي ضُبطت عليها؛ يبقى المعادل كما تركه الجهاز
        // حتى يضبطه المستخدم هنا، وتُستبدل المحفوظة عند أول ضبط.
      } catch (e) {
        eqAvailable = false;
        debugPrint('music_controller.dart: equalizer unavailable: $e');
      }
      notifyListeners();
    }());
  }

  Future<void> _saveEqSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(eqPrefsKey, eqSettings.encode());
  }

  Future<void> setEqEnabled(bool enabled) async {
    eqSettings = eqSettings.copyWith(enabled: enabled);
    notifyListeners();
    await _saveEqSettings();
    if (!eqSupported) return;
    try {
      await equalizer.setEnabled(enabled);
    } catch (e) {
      eqAvailable = false;
      debugPrint('music_controller.dart: setEqEnabled failed: $e');
      notifyListeners();
    }
  }

  /// ضبط كسب نطاق حقيقي من نطاقات الجهاز. الحفظ عند انتهاء السحب
  /// (persist) حتى لا نكتب التخزين مع كل بكسل.
  Future<void> setEqBandGain(
    AndroidEqualizerParameters params,
    int bandIndex,
    double gainDb, {
    bool persist = false,
  }) async {
    if (bandIndex < 0 || bandIndex >= params.bands.length) return;
    final gain =
        gainDb.clamp(params.minDecibels, params.maxDecibels).toDouble();
    try {
      await params.bands[bandIndex].setGain(gain);
    } catch (e) {
      eqAvailable = false;
      debugPrint('music_controller.dart: setEqBandGain failed: $e');
      notifyListeners();
      return;
    }
    final gains = <double>[for (final b in params.bands) b.gain];
    eqSettings = eqSettings.copyWith(gainsDb: gains);
    if (persist) {
      notifyListeners();
      await _saveEqSettings();
    }
  }

  /// تطبيق ضبطة جاهزة على نطاقات الجهاز الفعلية (وتفعيل المعادل، فهذا
  /// قصد المستخدم من اختيارها).
  Future<void> applyEqPreset(
    AndroidEqualizerParameters params,
    EqPreset preset,
  ) async {
    final gains = eqPresetGains(
      preset,
      <double>[for (final b in params.bands) b.centerFrequency],
      minDb: params.minDecibels,
      maxDb: params.maxDecibels,
    );
    for (var i = 0; i < params.bands.length; i++) {
      try {
        await params.bands[i].setGain(gains[i]);
      } catch (e) {
        eqAvailable = false;
        debugPrint('music_controller.dart: applyEqPreset failed: $e');
        notifyListeners();
        return;
      }
    }
    eqSettings = eqSettings.copyWith(enabled: true, gainsDb: gains);
    notifyListeners();
    await _saveEqSettings();
    try {
      await equalizer.setEnabled(true);
    } catch (_) {
      eqAvailable = false;
      notifyListeners();
    }
  }

  Future<void> _saveJson(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(value));
  }

  // ===================================================================
  // المكتبة
  // ===================================================================
  Future<void> loadLibrary(
      {bool restoreLast = false, bool silent = false}) async {
    if (!silent) {
      isLoading = true;
      notifyListeners();
    }
    var granted = true;
    try {
      final has = await _hub.invoke<bool>('hasAudioPermission');
      if (has == false) {
        granted = await _hub.invoke<bool>('requestAudioPermission') ?? false;
      }
    } catch (e) {
      debugPrint('music_controller.dart: requestAudioPermission failed: $e');
    }
    permissionDenied = !granted;

    final collected = <ThalabAudioTrack>[];
    final seenPaths = <String>{};
    final deviceRecNames = <String>{};

    if (granted) {
      try {
        final raw = await AudioChannelHub.channel
            .invokeMethod<List<dynamic>>('getDeviceAudios');
        for (final item in raw ?? <dynamic>[]) {
          if (item is! Map) continue;
          final path = item['path']?.toString() ?? '';
          if (path.isEmpty || !seenPaths.add(path)) continue;
          final folder =
              item['folder']?.toString() ?? _l10n.musicFolderAudioFiles;
          final isRec = folder == 'Thalab Recordings';
          if (isRec) deviceRecNames.add(AudioStudioUtils.bookmarkKey(path));
          // الفنان/الألبوم من وسوم الملف نفسه؛ التسجيلات بلا وسوم صادقة.
          final artist = isRec ? '' : sanitizeAudioMeta(item['artist']);
          final album = isRec ? '' : sanitizeAudioMeta(item['album']);
          collected.add(ThalabAudioTrack(
            id: item['id']?.toString() ?? path,
            title: cleanAudioTitle(
                item['title']?.toString() ?? _l10n.musicFallbackTrackTitle),
            subtitle: isRec
                ? _l10n.musicRecordingsSubtitle
                : (artist.isEmpty ? folder : artist),
            folder: folder,
            path: path,
            durationSeconds: (item['durationSec'] as num?)?.toInt() ?? 0,
            dateAdded: ((item['dateAdded'] as num?)?.toInt() ?? 0) * 1000,
            sourceType: isRec ? 'recording' : 'device',
            sizeBytes: (item['size'] as num?)?.toInt() ?? 0,
            artist: artist,
            album: album,
          ));
        }
      } catch (_) {}
    }

    try {
      final dir = await getApplicationDocumentsDirectory();
      // تسجيلات قديمة داخل التطبيق فقط (بدون نسخة عامة)
      final recDir = Directory('${dir.path}/voice_recordings');
      if (await recDir.exists()) {
        for (final f in recDir.listSync().whereType<File>()) {
          if (!seenPaths.add(f.path)) continue;
          final key = AudioStudioUtils.bookmarkKey(f.path);
          if (deviceRecNames.contains(key)) continue;
          final st = f.statSync();
          collected.add(ThalabAudioTrack(
            id: f.path,
            title: key,
            subtitle: _l10n.musicRecordingsSubtitle,
            folder: 'Thalab Recordings',
            path: f.path,
            durationSeconds: 0,
            dateAdded: st.modified.millisecondsSinceEpoch,
            sourceType: 'recording',
            sizeBytes: st.size,
          ));
        }
      }
      // مقاطع صوت مستخرجة من الفيديو (من المعرض)
      final extDir = Directory('${dir.path}/extracted_audios');
      if (await extDir.exists()) {
        for (final f in extDir.listSync().whereType<File>()) {
          if (!seenPaths.add(f.path)) continue;
          final st = f.statSync();
          collected.add(ThalabAudioTrack(
            id: f.path,
            title: AudioStudioUtils.bookmarkKey(f.path),
            subtitle: _l10n.musicExtractedSubtitle,
            folder: 'Thalab Extracted',
            path: f.path,
            durationSeconds: 0,
            dateAdded: st.modified.millisecondsSinceEpoch,
            sourceType: 'extracted',
            sizeBytes: st.size,
          ));
        }
      }
    } catch (_) {}

    collected.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
    tracks = collected;
    // لا تنظيف تلقائي لإحصاء مقاطع غائبة عن هذه القراءة: غياب مؤقت
    // (بطاقة ذاكرة غير مركّبة/إذن جزئي) ليس حذفًا، ومسح الإحصاء
    // عندها فقدان بيانات. العرض يجمع فوق مكتبة اليوم فقط، والحذف
    // الصريح من التطبيق يطهّر إحصاء المحذوف فورًا.
    isLoading = false;
    notifyListeners();

    if (restoreLast && current == null) {
      await _restoreLastSession();
    }
  }

  Future<void> _restoreLastSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastPath = prefs.getString('last_audio_path');
      final lastPos = prefs.getInt('last_audio_pos_ms') ?? 0;
      if (lastPath == null || lastPath.isEmpty || tracks.isEmpty) return;
      final idx = tracks.indexWhere((t) => t.path == lastPath);
      if (idx < 0) return;
      _queue = List<ThalabAudioTrack>.from(tracks);
      _order = List<int>.generate(_queue.length, (i) => i);
      _orderPos = idx;
      _completionHandled = false;
      _beginSession(_queue[idx]);
      notifyListeners();
      await player.setFilePath(_queue[idx].path);
      await player.setSpeed(speed);
      if (lastPos > 0) await player.seek(Duration(milliseconds: lastPos));
    } catch (e) {
      debugPrint('music_controller.dart: restore playback state failed: $e');
    }
  }

  // ===================================================================
  // التشغيل والطابور
  // ===================================================================
  /// [exactOrder]: تشغيل القائمة بالترتيب المعروض نفسه (طابور
  /// «محطة مكتبتي» المولّد) — يُطفئ خلط المشغّل ويحفظ ذلك صراحة
  /// حتى لا يعيد المشغّل خلط طابور رآه المستخدم مرتبًا، فيكذب
  /// العرض. خلط المحطة نفسه يحدث عند التوليد قبل العرض.
  Future<void> playList(List<ThalabAudioTrack> list, int index,
      {bool forceShuffle = false,
      bool exactOrder = false,
      Duration? startAt}) async {
    if (list.isEmpty) return;
    final i = index.clamp(0, list.length - 1);
    _queue = List<ThalabAudioTrack>.from(list);
    if (exactOrder && shuffle) {
      shuffle = false;
      _savePlayModePrefs();
    }
    if (forceShuffle && !shuffle) {
      shuffle = true;
      _savePlayModePrefs();
    }
    if (shuffle && !exactOrder) {
      _buildShuffle(i);
    } else {
      _order = List<int>.generate(_queue.length, (k) => k);
      _orderPos = i;
    }
    await _playOrderPos(_orderPos, startAt: startAt);
  }

  Future<void> playShuffled(List<ThalabAudioTrack> list) async {
    if (list.isEmpty) return;
    await playList(list, math.Random().nextInt(list.length),
        forceShuffle: true);
  }

  void _buildShuffle(int firstQueueIndex) {
    final rest = <int>[];
    for (var i = 0; i < _queue.length; i++) {
      if (i != firstQueueIndex) rest.add(i);
    }
    rest.shuffle();
    _order = <int>[firstQueueIndex, ...rest];
    _orderPos = 0;
  }

  Future<void> _playOrderPos(int pos,
      {bool autoplay = true, Duration? startAt}) async {
    if (pos < 0 || pos >= _order.length) return;
    _orderPos = pos;
    final t = _queue[_order[pos]];
    _completionHandled = false;
    position.value = Duration.zero;
    duration.value = Duration(seconds: t.durationSeconds);
    notifyListeners();
    try {
      await player.setFilePath(t.path);
      await player.setSpeed(speed);
      await player.setVolume(_fadeVol);
      final resumeAt = startAt ?? _resumePositionFor(t);
      if (resumeAt != null) {
        await player.seek(resumeAt);
        _say(_l10n.musicResumeFrom(fmtDurationShort(resumeAt)));
      }
      if (autoplay) player.play();
      _beginSession(t);
      _persistSession(t);
    } catch (_) {
      _say(_l10n.musicPlayFailedTitle(titleOf(t)));
    }
  }

  Duration? _resumePositionFor(ThalabAudioTrack t) {
    final ms = _resume[t.id];
    if (ms == null || t.durationSeconds < 480) return null;
    if (ms < 5000 || ms > (t.durationSeconds * 1000) - 10000) return null;
    return Duration(milliseconds: ms);
  }

  Future<void> togglePlay() async {
    if (current == null) {
      if (tracks.isNotEmpty) await playList(tracks, 0);
      return;
    }
    if (player.playing) {
      await player.pause();
    } else {
      if (player.processingState == ProcessingState.completed) {
        await player.seek(Duration.zero);
        final t = current;
        if (t != null) _beginSession(t);
      }
      player.play();
    }
  }

  Future<void> next({bool auto = false}) async {
    if (_order.isEmpty) return;
    var np = _orderPos + 1;
    if (np >= _order.length) {
      if (repeat == RepeatMode.all || !auto) {
        if (shuffle) {
          _buildShuffle(_order.isEmpty ? 0 : _order[_orderPos]);
          // نبدأ من عنصر مختلف عن الحالي قدر الإمكان
          if (_order.length > 1) {
            final first = _order.removeAt(0);
            _order.add(first);
          }
        }
        np = 0;
      } else {
        await player.pause();
        await player.seek(Duration.zero);
        return;
      }
    }
    await _playOrderPos(np);
  }

  Future<void> previous() async {
    if (_order.isEmpty) return;
    if (position.value.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    var pp = _orderPos - 1;
    if (pp < 0) {
      if (repeat == RepeatMode.all) {
        pp = _order.length - 1;
      } else {
        await seek(Duration.zero);
        return;
      }
    }
    await _playOrderPos(pp);
  }

  Future<void> seek(Duration d) async {
    await player.seek(d);
    position.value = d;
    _pushNotification();
  }

  Future<void> seekRelative(int seconds) async {
    final total = duration.value;
    var target = position.value + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (total > Duration.zero && target > total) target = total;
    await seek(target);
  }

  void _onCompleted() {
    if (_completionHandled) return;
    _completionHandled = true;
    final t = current;
    if (t != null && _session.trackId == t.id && _session.onCompleted()) {
      _countPlay(t);
    }
    _flushSessionSeconds(save: true);
    if (t != null) {
      _resume.remove(t.id);
      _saveJson('audio_resume_positions', _resume);
      // إنهاء عنصر رف يعلّمه منتهيًا بموضعه الأخير لا يصفّره:
      // «من البداية» قرار صريح في الرف، لا أثر جانبي للإنهاء.
      final shelfItem = longShelfItemForTrack(t);
      if (shelfItem != null && repeat != RepeatMode.one) {
        _updateLongShelfItem(shelfItem.copyWith(
          positionSeconds: t.durationSeconds,
          lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    }
    if (sleepAtTrackEnd) {
      cancelSleep();
      player.pause();
      player.seek(Duration.zero);
      _say(_l10n.musicSleepTrackEndStopped);
      return;
    }
    if (repeat == RepeatMode.one) {
      _completionHandled = false;
      // إعادة المقطع جلسة جديدة: تُحسب من جديد بعد عتبتها
      // (كانت الإعادة لا تُحسب أبدًا رغم سماعها كاملة).
      if (t != null) _beginSession(t);
      player.seek(Duration.zero);
      player.play();
      return;
    }
    next(auto: true);
  }

  Future<void> toggleShuffle() async {
    shuffle = !shuffle;
    if (_queue.isNotEmpty && _orderPos >= 0) {
      final curQ = _order[_orderPos];
      if (shuffle) {
        _buildShuffle(curQ);
      } else {
        _order = List<int>.generate(_queue.length, (i) => i);
        _orderPos = curQ;
      }
    }
    _savePlayModePrefs();
    notifyListeners();
  }

  void cycleRepeat() {
    repeat = RepeatMode.values[(repeat.index + 1) % 3];
    _savePlayModePrefs();
    notifyListeners();
  }

  Future<void> setSpeed(double s) async {
    speed = s;
    await player.setSpeed(s);
    _savePlayModePrefs();
    notifyListeners();
  }

  Future<void> _savePlayModePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('audio_shuffle', shuffle);
    await prefs.setInt('audio_repeat_mode', repeat.index);
    await prefs.setDouble('audio_speed', speed);
  }

  Future<void> pause() async {
    if (player.playing) await player.pause();
  }

  Future<void> stopAndClear() async {
    activePracticeLoop.value = null;
    _endSession();
    cancelSleep();
    await player.stop();
    _queue = <ThalabAudioTrack>[];
    _order = <int>[];
    _orderPos = -1;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    await _hub.invoke<bool>('hideMediaNotification');
    notifyListeners();
  }

  // ---- التحكم في الطابور ----
  void playNext(ThalabAudioTrack t) {
    if (_queue.isEmpty || _orderPos < 0) {
      playList(<ThalabAudioTrack>[t], 0);
      return;
    }
    final qi = _queue.length;
    _queue.add(t);
    _order.insert(_orderPos + 1, qi);
    _say(_l10n.musicWillPlayNext);
    notifyListeners();
  }

  void addToQueue(ThalabAudioTrack t) {
    if (_queue.isEmpty || _orderPos < 0) {
      playList(<ThalabAudioTrack>[t], 0);
      return;
    }
    final qi = _queue.length;
    _queue.add(t);
    _order.add(qi);
    _say(_l10n.musicAddedToQueueEnd);
    notifyListeners();
  }

  void removeFromQueueAt(int orderIdx) {
    if (orderIdx < 0 || orderIdx >= _order.length || orderIdx == _orderPos) {
      return;
    }
    final qIdx = _order[orderIdx];
    _queue.removeAt(qIdx);
    _order.removeAt(orderIdx);
    for (var i = 0; i < _order.length; i++) {
      if (_order[i] > qIdx) _order[i] = _order[i] - 1;
    }
    if (orderIdx < _orderPos) _orderPos--;
    notifyListeners();
  }

  /// [newIdx] arrives already adjusted for the removed item, the way
  /// ReorderableListView.onReorderItem passes it.
  void moveInQueue(int oldIdx, int newIdx) {
    if (_orderPos < 0) return;
    final curQ = _order[_orderPos];
    final v = _order.removeAt(oldIdx);
    _order.insert(newIdx, v);
    _orderPos = _order.indexOf(curQ);
    notifyListeners();
  }

  void clearQueueExceptCurrent() {
    final t = current;
    if (t == null) return;
    _queue = <ThalabAudioTrack>[t];
    _order = <int>[0];
    _orderPos = 0;
    notifyListeners();
  }

  Future<void> jumpToOrderPos(int pos) => _playOrderPos(pos);

  void _purgeFromQueue(Set<String> ids) {
    final keep = <ThalabAudioTrack>[];
    final map = <int, int>{};
    for (var i = 0; i < _queue.length; i++) {
      if (!ids.contains(_queue[i].id)) {
        map[i] = keep.length;
        keep.add(_queue[i]);
      }
    }
    final newOrder = <int>[];
    var newPos = -1;
    for (var o = 0; o < _order.length; o++) {
      final m = map[_order[o]];
      if (m != null) {
        if (o == _orderPos) newPos = newOrder.length;
        newOrder.add(m);
      }
    }
    _queue = keep;
    _order = newOrder;
    _orderPos = newPos;
  }

  // ===================================================================
  // المفضلة والقوائم والأسماء
  // ===================================================================
  Future<void> toggleFavorite(String id) async {
    if (!favorites.remove(id)) favorites.add(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('audio_favorite_ids', favorites.toList());
  }

  Future<void> setFavorites(Iterable<String> ids, bool value) async {
    if (value) {
      favorites.addAll(ids);
    } else {
      favorites.removeAll(ids);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('audio_favorite_ids', favorites.toList());
  }

  Future<bool> createPlaylist(String name) async {
    if (!playlistCreate(playlists, name)) return false;
    notifyListeners();
    await _saveJson('audio_custom_playlists', playlists);
    return true;
  }

  Future<bool> renamePlaylist(String oldName, String newName) async {
    if (!playlistRename(playlists, oldName, newName)) return false;
    notifyListeners();
    await _saveJson('audio_custom_playlists', playlists);
    return true;
  }

  Future<void> deletePlaylist(String name) async {
    playlists.remove(name);
    notifyListeners();
    await _saveJson('audio_custom_playlists', playlists);
  }

  Future<void> addToPlaylist(String name, Iterable<String> ids) async {
    playlistAdd(playlists, name, ids);
    notifyListeners();
    await _saveJson('audio_custom_playlists', playlists);
  }

  Future<void> removeFromPlaylist(String name, String id) async {
    playlists[name]?.remove(id);
    notifyListeners();
    await _saveJson('audio_custom_playlists', playlists);
  }

  /// نقل مقطع داخل قائمته (‎-1 لأعلى، ‎+1 لأسفل) — متاح لقارئ الشاشة.
  Future<bool> moveInPlaylist(String name, String id, int delta) async {
    if (!playlistMove(playlists, name, id, delta)) return false;
    notifyListeners();
    await _saveJson('audio_custom_playlists', playlists);
    return true;
  }

  /// مقاطع القائمة غير الموجودة في المكتبة الحالية (حُذفت من خارج
  /// التطبيق). تبقى محفوظة حتى يطلب المستخدم التنظيف صراحةً.
  int playlistUnavailable(String name) => playlistUnavailableCount(
      playlists[name] ?? const <String>[], tracks.map((t) => t.id).toSet());

  Future<int> prunePlaylist(String name) async {
    final removed =
        playlistPrune(playlists, name, tracks.map((t) => t.id).toSet());
    if (removed > 0) {
      notifyListeners();
      await _saveJson('audio_custom_playlists', playlists);
    }
    return removed;
  }

  List<ThalabAudioTrack> playlistTracks(String name) {
    final byId = <String, ThalabAudioTrack>{for (final t in tracks) t.id: t};
    return (playlists[name] ?? <String>[])
        .map((id) => byId[id])
        .whereType<ThalabAudioTrack>()
        .toList();
  }

  List<M3uTrackRef> get _m3uLibrary => tracks
      .map((t) => M3uTrackRef(
            id: t.id,
            path: t.path,
            title: titleOf(t),
            artist: t.artist,
            durationSeconds: t.durationSeconds,
          ))
      .toList();

  /// تصدير قائمة بصيغة M3U: مسارات هذا الجهاز كما هي (قد لا تُحلّ
  /// على جهاز آخر — الواجهة تُفصح عن ذلك)، والمقاطع غير المتاحة
  /// تُعدّ متخطّاة في النتيجة بدل إخفائها.
  M3uExportResult exportPlaylistM3u(String name) => buildM3uExport(
        playlistName: name,
        ids: playlists[name] ?? const <String>[],
        library: _m3uLibrary,
      );

  /// استيراد محتوى M3U كقائمة جديدة: يطابق بمكتبة الجهاز الحالية
  /// ويرجع نتيجة التحليل والمطابقة كاملة لتُعرض للمستخدم — لا
  /// إسقاط صامت. بلا أي مطابقة لا تُنشأ قائمة فارغة، واسم مكرر
  /// يُفرَّد برقم ويُبلَّغ الاسم الفعلي في النتيجة.
  Future<({String? playlistName, M3uParseResult parsed, M3uMatchResult match})>
      importM3uPlaylist({
    required String desiredName,
    required String fallbackName,
    required String content,
  }) async {
    final parsed = parseM3u(content);
    final match = matchM3uEntries(parsed.entries, _m3uLibrary);
    final created = applyM3uImport(
      playlists,
      desiredName: desiredName,
      fallbackName: fallbackName,
      match: match,
    );
    if (created != null) {
      notifyListeners();
      await _saveJson('audio_custom_playlists', playlists);
    }
    return (playlistName: created, parsed: parsed, match: match);
  }

  /// حفظ محطة مكتبة كقاعدة؛ false إن كان الاسم مستخدمًا أو بلغ
  /// السقف. القاعدة وحدها تُحفظ — الطابور يُعاد توليده كل مرة.
  Future<bool> saveRadioStation(LibraryRadioStation station) async {
    final name = station.name.trim();
    if (name.isEmpty ||
        (station.mode == LibraryRadioMode.artist &&
            station.param.trim().isEmpty) ||
        radioStations.length >= libraryRadioStationsCap ||
        radioStations.any((s) => s.name == name)) {
      return false;
    }
    radioStations = <LibraryRadioStation>[
      ...radioStations,
      LibraryRadioStation(
          name: name,
          mode: station.mode,
          shuffle: station.shuffle,
          param: station.mode == LibraryRadioMode.artist
              ? station.param.trim()
              : ''),
    ];
    notifyListeners();
    await _saveRadioStations();
    return true;
  }

  Future<void> deleteRadioStation(String name) async {
    radioStations = radioStations.where((s) => s.name != name).toList();
    notifyListeners();
    await _saveRadioStations();
  }

  Future<void> _saveRadioStations() async {
    final prefs = await SharedPreferences.getInstance();
    if (radioStations.isEmpty) {
      await prefs.remove(libraryRadioStationsPrefsKey);
    } else {
      await prefs.setString(libraryRadioStationsPrefsKey,
          encodeLibraryRadioStations(radioStations));
    }
  }

  // ===================================================================
  // رفّ الصوتيات الطويلة (Mu2)
  // ===================================================================
  LongShelfItem? longShelfItemForTrack(ThalabAudioTrack track) {
    final key = longShelfKeyOf(titleOf(track), track.durationSeconds);
    for (final item in longShelf) {
      if (item.key == key) return item;
    }
    return null;
  }

  bool isOnLongShelf(ThalabAudioTrack track) =>
      longShelfItemForTrack(track) != null;

  /// إضافة مقطع للرف؛ false إن كان عليه أصلًا أو بلغ السقف —
  /// لا تصفير لموضع عنصر موجود بإعادة إضافته.
  Future<bool> addToLongShelf(ThalabAudioTrack track) async {
    if (isOnLongShelf(track) || longShelf.length >= longShelfCap) {
      return false;
    }
    longShelf = <LongShelfItem>[
      ...longShelf,
      LongShelfItem.fromTrack(
        track,
        displayTitle: titleOf(track),
        nowMs: DateTime.now().millisecondsSinceEpoch,
      ),
    ];
    notifyListeners();
    await _saveLongShelf();
    return true;
  }

  Future<void> removeFromLongShelf(String key) async {
    longShelf = longShelf.where((item) => item.key != key).toList();
    notifyListeners();
    await _saveLongShelf();
  }

  void _updateLongShelfItem(LongShelfItem updated) {
    longShelf = <LongShelfItem>[
      for (final item in longShelf) item.key == updated.key ? updated : item,
    ];
    notifyListeners();
    _saveLongShelf();
  }

  Future<void> _saveLongShelf() async {
    final prefs = await SharedPreferences.getInstance();
    if (longShelf.isEmpty) {
      await prefs.remove(longShelfPrefsKey);
    } else {
      await prefs.setString(longShelfPrefsKey, encodeLongShelf(longShelf));
    }
  }

  /// تشغيل عنصر رف من موضعه (أو من علامة/البداية) بسرعته هو:
  /// السرعة تُضبط قبل التشغيل وتُحفظ كسرعة المشغّل الحالية حتى
  /// لا يكذب مؤشر السرعة في المشغّل الكامل.
  Future<bool> playLongShelfItem(
    LongShelfItem item, {
    int? fromSeconds,
  }) async {
    final track = resolveLongShelfTrack(item, tracks, titleOf: titleOf);
    if (track == null) return false;
    await setSpeed(item.speed);
    final start = fromSeconds ?? item.positionSeconds;
    await playList(
      <ThalabAudioTrack>[track],
      0,
      exactOrder: true,
      startAt: start > 0 ? Duration(seconds: start) : Duration.zero,
    );
    return true;
  }

  Future<void> setLongShelfSpeed(LongShelfItem item, double speed) async {
    _updateLongShelfItem(item.copyWith(speed: speed));
    // العنصر الجاري تشغيله تتغير سرعته فورًا لا عند التشغيل القادم.
    final playing = current;
    if (playing != null && longShelfItemForTrack(playing)?.key == item.key) {
      await setSpeed(speed);
    }
  }

  /// علامة عند موضع التشغيل الحالي لعنصر الرف الجاري؛ null إن لم
  /// يكن هذا العنصر هو الجاري — لا علامة بموضع مخترع.
  Future<LongShelfBookmark?> addLongShelfBookmarkHere(
    LongShelfItem item,
    String note,
  ) async {
    final playing = current;
    if (playing == null || longShelfItemForTrack(playing)?.key != item.key) {
      return null;
    }
    final seconds = position.value.inSeconds;
    final updated = item.withBookmark(seconds, note);
    _updateLongShelfItem(updated);
    for (final bookmark in updated.bookmarks) {
      if (bookmark.positionSeconds == seconds) return bookmark;
    }
    return null;
  }

  Future<void> deleteLongShelfBookmark(
    LongShelfItem item,
    int positionSeconds,
  ) async {
    _updateLongShelfItem(item.withoutBookmark(positionSeconds));
  }

  // ===================================================================
  // استوديو التدريب (Mu1) ومكتب التفريغ اليدوي (Mu5)
  // ===================================================================
  Future<void> _savePracticeSegments() async {
    final prefs = await SharedPreferences.getInstance();
    if (practiceSegments.isEmpty) {
      await prefs.remove(practiceSegmentsPrefsKey);
    } else {
      await prefs.setString(
          practiceSegmentsPrefsKey, encodePracticeSegments(practiceSegments));
    }
  }

  Future<void> _saveTranscripts() async {
    final prefs = await SharedPreferences.getInstance();
    if (transcripts.isEmpty) {
      await prefs.remove(transcriptsPrefsKey);
    } else {
      await prefs.setString(
          transcriptsPrefsKey, encodeTranscripts(transcripts));
    }
  }

  /// حفظ مقطع تدريب (الأحدث أولًا)؛ false إن النطاق غير صالح.
  Future<bool> savePracticeSegment(PracticeSegment segment) async {
    if (!segment.isValid) return false;
    practiceSegments = upsertPracticeSegment(practiceSegments, segment);
    notifyListeners();
    await _savePracticeSegments();
    return true;
  }

  Future<void> deletePracticeSegment(String id) async {
    if (activePracticeLoop.value?.id == id) activePracticeLoop.value = null;
    practiceSegments = practiceSegments.where((s) => s.id != id).toList();
    notifyListeners();
    await _savePracticeSegments();
  }

  /// مقاطع تدريب مقطع صوتي بعينه بمفتاح الاسم/المدة.
  List<PracticeSegment> practiceSegmentsFor(ThalabAudioTrack track) {
    final key = practiceTrackKeyOf(titleOf(track), track.durationSeconds);
    return practiceSegments.where((s) => s.trackKey == key).toList();
  }

  /// تفعيل/إطفاء حلقة A–B للمقطع الجاري نفسه؛ تفعيلها على مقطع
  /// غير الجاري لا يحدث صامتًا (يُشغَّل أولًا بـ[playPracticeSegment]).
  void setPracticeLoop(PracticeSegment? segment) {
    if (segment != null) {
      final playing = current;
      if (playing == null ||
          practiceTrackKeyOf(titleOf(playing), playing.durationSeconds) !=
              segment.trackKey) {
        return;
      }
    }
    activePracticeLoop.value = segment;
    notifyListeners();
  }

  void _enforcePracticeLoop(Duration p) {
    final loop = activePracticeLoop.value;
    if (loop == null || _practiceSeeking || !player.playing) return;
    final playing = current;
    if (playing == null ||
        practiceTrackKeyOf(titleOf(playing), playing.durationSeconds) !=
            loop.trackKey) {
      activePracticeLoop.value = null;
      return;
    }
    if (!loop.shouldLoopBack(p.inSeconds)) return;
    _practiceSeeking = true;
    unawaited(player
        .seek(Duration(seconds: loop.startSeconds))
        .catchError((_) {})
        .whenComplete(() => _practiceSeeking = false));
  }

  /// تشغيل مقطع تدريب محفوظ: حلّ ملفه على هذا الجهاز، سرعته،
  /// البدء من A وتفعيل الحلقة. false إن الملف غير موجود هنا.
  Future<bool> playPracticeSegment(PracticeSegment segment) async {
    final track = resolvePracticeTrack(segment, tracks, titleOf);
    if (track == null) return false;
    await setSpeed(segment.speed);
    await playList(
      <ThalabAudioTrack>[track],
      0,
      exactOrder: true,
      startAt: Duration(seconds: segment.startSeconds),
    );
    activePracticeLoop.value = segment;
    notifyListeners();
    return true;
  }

  /// تفريغ مقطع صوتي إن وُجد، وإلا وثيقة فارغة بمفتاحه للبدء.
  TranscriptDoc transcriptFor(ThalabAudioTrack track) {
    final key = practiceTrackKeyOf(titleOf(track), track.durationSeconds);
    for (final doc in transcripts) {
      if (doc.trackKey == key) return doc;
    }
    return TranscriptDoc(
      trackKey: key,
      trackTitle: titleOf(track),
      durationSeconds: track.durationSeconds,
    );
  }

  Future<void> saveTranscript(TranscriptDoc doc) async {
    transcripts = upsertTranscript(transcripts, doc);
    notifyListeners();
    await _saveTranscripts();
  }

  /// تحويل أسطر التفريغ لبطاقات مراجعة ركن الطلاب؛ يرجع عدد
  /// المضاف فعلًا (المكرر لا يُضاف ثانية).
  Future<int> transcriptToFlashcards(
    TranscriptDoc doc, {
    required String Function(TranscriptLine line) frontOf,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    String? existing;
    try {
      existing = prefs.getString(flashcardsPrefsKey);
    } catch (_) {
      existing = null;
    }
    final merged = mergeTranscriptFlashcards(existing, doc, frontOf: frontOf);
    if (merged.added > 0) {
      await prefs.setString(flashcardsPrefsKey, merged.encoded);
    }
    return merged.added;
  }

  List<ThalabAudioTrack> get favoriteTracks =>
      tracks.where((t) => favorites.contains(t.id)).toList();

  List<ThalabAudioTrack> get recentTracks {
    final byId = <String, ThalabAudioTrack>{for (final t in tracks) t.id: t};
    return recentIds
        .map((id) => byId[id])
        .whereType<ThalabAudioTrack>()
        .toList();
  }

  List<ThalabAudioTrack> get topTracks {
    final byId = <String, ThalabAudioTrack>{for (final t in tracks) t.id: t};
    return mostPlayedIds(
      libraryIds: byId.keys,
      playCounts: playCounts,
      stats: listeningStats,
      titleOf: (id) => titleOf(byId[id]!),
      limit: 50,
    ).map((id) => byId[id]!).toList();
  }

  /// قائمة ذكية: أحدث ما أُضيف للمكتبة (حتى 50).
  List<ThalabAudioTrack> get recentlyAddedTracks {
    final list = List<ThalabAudioTrack>.from(tracks)
      ..sort((a, b) {
        final byDate = b.dateAdded.compareTo(a.dateAdded);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    return list.take(50).toList();
  }

  Future<void> renameTrack(ThalabAudioTrack t, String newName) async {
    final n = newName.trim();
    if (n.isEmpty) return;
    customTitles[t.id] = n;
    notifyListeners();
    await AudioStudioUtils.saveCustomTitles(customTitles);
  }

  Future<void> resetTitle(ThalabAudioTrack t) async {
    customTitles.remove(t.id);
    notifyListeners();
    await AudioStudioUtils.saveCustomTitles(customTitles);
  }

  // ===================================================================
  // الحذف والتصدير
  // ===================================================================
  /// يرجع عدد المقاطع المحذوفة فعلاً.
  Future<int> deleteTracks(List<ThalabAudioTrack> list) async {
    if (list.isEmpty) return 0;
    final deletedIds = <String>{};
    final deviceIds = <String>[];
    final devicePaths = <String>[];
    final cur = current;

    for (final t in list) {
      if (t.isFileOnly) {
        try {
          final f = File(t.path);
          if (await f.exists()) await f.delete();
          deletedIds.add(t.id);
        } catch (e) {
          debugPrint('music_controller.dart: delete recording file failed: $e');
        }
      } else {
        deviceIds.add(t.id);
        devicePaths.add(t.path);
      }
    }
    if (deviceIds.isNotEmpty) {
      try {
        // العقد: قائمة المحذوف فعلًا — الدفعة المختلطة قد تنجح جزئيًا.
        final removed = await AudioChannelHub.channel
            .invokeMethod<List<dynamic>>('deleteAudios', <String, dynamic>{
          'ids': deviceIds,
          'paths': devicePaths,
        });
        if (removed != null) {
          deletedIds.addAll(removed.map((e) => e.toString()));
        }
      } catch (e) {
        debugPrint('music_controller.dart: delete device recording failed: $e');
      }
    }
    if (deletedIds.isEmpty) return 0;

    if (cur != null && deletedIds.contains(cur.id)) {
      await player.stop();
      await _hub.invoke<bool>('hideMediaNotification');
    }
    _purgeFromQueue(deletedIds);
    if (cur != null && deletedIds.contains(cur.id)) _endSession();
    favorites.removeAll(deletedIds);
    for (final id in deletedIds) {
      playCounts.remove(id);
      listeningStats.remove(id);
    }
    recentIds.removeWhere(deletedIds.contains);
    for (final l in playlists.values) {
      l.removeWhere(deletedIds.contains);
    }
    // لا يتامى في بقية الخرائط أيضًا (كانت بتتراكم للأبد).
    recentIds.removeWhere(deletedIds.contains);
    playCounts.removeWhere((id, _) => deletedIds.contains(id));
    customTitles.removeWhere((id, _) => deletedIds.contains(id));
    _resume.removeWhere((id, _) => deletedIds.contains(id));
    // كلمات مقطع محذوف يتيمة بلا مقطع: تُحذف معه لا تبقى للأبد.
    final hadLyrics = lyrics.length;
    lyrics.removeWhere((id, _) => deletedIds.contains(id));
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('audio_favorite_ids', favorites.toList());
    await prefs.setStringList('audio_recent_ids', recentIds);
    await _saveJson('audio_custom_playlists', playlists);
    await _saveJson('audio_play_counts', playCounts);
    await _saveJson('audio_custom_titles', customTitles);
    await _saveJson('audio_resume_positions', _resume);
    if (lyrics.length != hadLyrics) await _saveLyrics();
    await _saveListeningStats();
    await loadLibrary(silent: true);
    return deletedIds.length;
  }

  Future<int> exportToMusicFolder(List<ThalabAudioTrack> list) async {
    var n = 0;
    for (final t in list) {
      try {
        final out = await AudioChannelHub.channel
                .invokeMethod<String>('exportToMusicFolder', <String, dynamic>{
              'srcPath': t.path,
              'title': AudioStudioUtils.safeFileName(titleOf(t)),
              'subFolder': 'Thalab Recordings',
            }) ??
            '';
        if (out.isNotEmpty) n++;
      } catch (_) {}
    }
    if (n > 0) await loadLibrary(silent: true);
    return n;
  }

  // ===================================================================
  // المؤقّت (النوم/التركيز)
  // ===================================================================
  void startSleep(int minutes, String label, {bool autoPlay = false}) {
    cancelSleep(silent: true);
    if (minutes <= 0) {
      notifyListeners();
      return;
    }
    sleepLeft.value = minutes * 60;
    sleepLabel.value = label;
    if (autoPlay && !player.playing && tracks.isNotEmpty) {
      if (current == null) {
        playList(tracks, 0);
      } else {
        player.play();
      }
    }
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      final left = sleepLeft.value - 1;
      sleepLeft.value = left;
      if (left > 0 && left <= 20) {
        _fadeVol = left / 20.0;
        player.setVolume(_fadeVol);
      }
      if (left <= 0) {
        t.cancel();
        _sleepTimer = null;
        sleepLabel.value = '';
        player.pause();
        _fadeVol = 1.0;
        player.setVolume(1.0);
        _say(_l10n.musicSleepTimerDone);
        notifyListeners();
      }
    });
    _say(_l10n.musicSleepTimerActivated(label, minutes));
    notifyListeners();
  }

  void startSleepAtTrackEnd() {
    cancelSleep(silent: true);
    sleepAtTrackEnd = true;
    sleepLabel.value = _l10n.musicUntilTrackEnd;
    _say(_l10n.musicSleepWillStopAtEnd);
    notifyListeners();
  }

  void cancelSleep({bool silent = false}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepAtTrackEnd = false;
    sleepLeft.value = 0;
    sleepLabel.value = '';
    _fadeVol = 1.0;
    player.setVolume(1.0);
    if (!silent) notifyListeners();
  }

  bool get sleepActive => sleepLeft.value > 0 || sleepAtTrackEnd;

  // ===================================================================
  // إحصاءات واستكمال وإشعار
  // ===================================================================
  /// بلوغ عتبة الاستماع الفعلي في جلسة: هنا فقط تُحسب الاستماعة
  /// ويدخل المقطع «آخر ما استمعت إليه» ويُختم وقت آخر استماعة.
  void _countPlay(ThalabAudioTrack t) {
    playCounts[t.id] = (playCounts[t.id] ?? 0) + 1;
    recentIds = recentPush(recentIds, t.id);
    final prev = listeningStats[t.id] ?? const TrackListeningStat();
    listeningStats[t.id] = prev.copyWith(
      lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
    );
    _saveJson('audio_play_counts', playCounts);
    _saveListeningStats();
    SharedPreferences.getInstance()
        .then((p) => p.setStringList('audio_recent_ids', recentIds));
    notifyListeners();
  }

  void _beginSession(ThalabAudioTrack t) {
    final leftover = _session.begin(t.id, t.durationSeconds);
    if (leftover != null) _addListenedSeconds(leftover.id, leftover.seconds);
  }

  void _endSession() {
    final done = _session.end();
    if (done != null) _addListenedSeconds(done.id, done.seconds);
    _saveListeningStats();
  }

  /// تفريغ تراكم الجلسة الجارية إلى إجمالي المقطع دون إنهائها
  /// (عند الإيقاف المؤقت/الاكتمال) حتى لا يضيع وقت سُمع فعلًا
  /// لو أُغلق التطبيق بعدها.
  void _flushSessionSeconds({bool save = false}) {
    final drained = _session.drain();
    if (drained == null) return;
    _addListenedSeconds(drained.id, drained.seconds);
    if (save) _saveListeningStats();
  }

  void _addListenedSeconds(String id, double seconds) {
    if (seconds <= 0) return;
    final prev = listeningStats[id] ?? const TrackListeningStat();
    listeningStats[id] =
        prev.copyWith(listenedSeconds: prev.listenedSeconds + seconds);
  }

  Future<void> _saveListeningStats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        listeningStatsPrefsKey, encodeListeningStats(listeningStats));
  }

  // ---- واجهة الإحصاءات للعرض ----
  ListeningSummary get listeningSummary => summarizeListening(
        libraryIds: tracks.map((t) => t.id),
        playCounts: playCounts,
        stats: listeningStats,
      );

  double listenedSecondsOf(ThalabAudioTrack t) =>
      listeningStats[t.id]?.listenedSeconds ?? 0;

  int? lastPlayedMsOf(ThalabAudioTrack t) {
    final ms = listeningStats[t.id]?.lastPlayedMs ?? 0;
    return ms > 0 ? ms : null;
  }

  /// مسح كل إحصاءات الاستماع (عدّات ووقت وحديثة) بطلب صريح —
  /// بيانات على الجهاز يملكها المستخدم وحده.
  Future<void> clearListeningStats() async {
    // جلسة جارية تبدأ من الصفر بعد المسح حتى لا يعيد تفريغها
    // زرع وقت ما قبل المسح.
    final cur = current;
    if (cur != null && _session.active) {
      _session.begin(cur.id, cur.durationSeconds);
    }
    playCounts = <String, int>{};
    recentIds = <String>[];
    listeningStats = <String, TrackListeningStat>{};
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('audio_play_counts');
    await prefs.remove('audio_recent_ids');
    await prefs.remove(listeningStatsPrefsKey);
  }

  Future<void> _persistSession(ThalabAudioTrack t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_audio_path', t.path);
  }

  Future<void> _persistPosition() async {
    final t = current;
    if (t == null) return;
    final ms = position.value.inMilliseconds;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_audio_path', t.path);
    await prefs.setInt('last_audio_pos_ms', ms);
    if (t.durationSeconds >= 480 && ms > 0) {
      _resume[t.id] = ms;
      await prefs.setString('audio_resume_positions', jsonEncode(_resume));
    }
    // موضع عنصر الرف يتبع التشغيل نفسه أينما بدأ (من الرف أو من
    // المكتبة)، فلا يكذب «استكمل من» بعد جلسة خارج الرف.
    final shelfItem = longShelfItemForTrack(t);
    if (shelfItem != null && ms > 0) {
      _updateLongShelfItem(shelfItem.copyWith(
        positionSeconds: ms ~/ 1000,
        lastPlayedMs: DateTime.now().millisecondsSinceEpoch,
      ));
    }
  }

  void _pushNotification() {
    final t = current;
    if (t == null) return;
    _hub.invoke<bool>('updateMediaNotification', <String, dynamic>{
      'title': titleOf(t),
      'subtitle': t.subtitle.trim().isEmpty ? _l10n.appTitle : t.subtitle,
      'isPlaying': player.playing,
      'durationMs': duration.value.inMilliseconds,
      'positionMs': position.value.inMilliseconds,
    });
  }

  void _onMediaAction(Map<String, dynamic> m) {
    final action = m['action']?.toString() ?? '';
    switch (action) {
      case 'play_pause':
        togglePlay();
        break;
      case 'next':
        next();
        break;
      case 'prev':
        previous();
        break;
      case 'seekTo':
        seek(Duration(milliseconds: (m['positionMs'] as num?)?.toInt() ?? 0));
        break;
    }
  }

  // إحصاءات المكتبة
  int get totalSeconds => tracks.fold<int>(0, (a, t) => a + t.durationSeconds);
}
