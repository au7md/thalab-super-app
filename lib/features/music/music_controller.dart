import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/audio_playback_coordinator.dart';
import '../../core/locale_controller.dart';
import '../../core/playback_speed.dart';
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
import '../../core/error_log.dart';

part 'music_controller_eq.dart';
part 'music_controller_library.dart';
part 'music_controller_playback.dart';
part 'music_controller_queue.dart';
part 'music_controller_playlists.dart';
part 'music_controller_longshelf.dart';
part 'music_controller_tracks.dart';
part 'music_controller_sleep.dart';
part 'music_controller_stats.dart';
part 'music_controller_media.dart';

/// العقل المركزي لقسم الموسيقى: مشغّل واحد للتطبيق كله (يكمل التشغيل بين الأقسام)،
/// المكتبة، الطابور، المفضلة، القوائم، المؤقّت، الإحصاءات، واستكمال الاستماع.
class MusicController extends ChangeNotifier {
  /// غلاف حول notifyListeners عشان أجزاء الملف (extension) تقدر تبلّغ التغيير.
  void _notify() => notifyListeners();

  /// نصوص رسائل/بيانات المتحكم بلغة الواجهة المحفوظة (بلا BuildContext).
  AppLocalizations get _l10n =>
      lookupAppLocalizations(LocaleController.instance.locale.value);
  MusicController._() {
    // AUD-07: موقف الموسيقى عند إزاحتها بمشغّل آخر —
    // pause() يلغي نية التحميل المعلّقة ويوقف مؤقتًا.
    AudioPlaybackCoordinator.instance.register(AudioPlaybackOwner.music, pause);
  }
  static final MusicController instance = MusicController._();

  /// المعادل الحقيقي للمنصة (AndroidEqualizer داخل just_audio، بلا حزمة
  /// جديدة): يُركَّب على خط صوت المشغّل منذ إنشائه لأن just_audio لا يقبل
  /// إضافة تأثير بعد الإنشاء، لكنه يبقى مطفأً حتى يفعّله المستخدم،
  /// ونطاقاته/مداه يأتيان من الجهاز نفسه. خارج أندرويد لا يُركَّب أصلًا
  /// وتقول الواجهة بصدق إنه غير متاح بدل منزلقات وهمية.
  final AndroidEqualizer equalizer = AndroidEqualizer();

  /// الانقطاع بيد المتحكم وحده (`handleInterruptions: false`
  /// كما التلاوات AUD-12): الافتراضي يستأنف وحده بعد أذان أو
  /// مكالمة ولو بدأ سماع آية أو تلاوة أثناء الانتظار، وإيقاف
  /// المشغّل وهو موقوف أصلًا لا يمسح ذلك الاستئناف الخفي
  /// (R-06). المتحكم يستمع بنفسه ويستأنف فقط إن لم يملك
  /// غيره التشغيل.
  late final AudioPlayer player = AudioPlayer(
    handleInterruptions: false,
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
  final ValueNotifier<Duration> position = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<Duration> duration = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<bool> playing = ValueNotifier<bool>(false);

  /// مصدر المقطع الحالي ما زال يُحمَّل (أول ضغطة/تبديل مقطع): الواجهة
  /// تعرض مؤشر تحميل بدل زر تشغيل صامت يوحي أن الضغطة لم تصل،
  /// فيضغط المستخدم ثانية وثالثة.
  final ValueNotifier<bool> loadingSource = ValueNotifier<bool>(false);
  final ValueNotifier<int> sleepLeft = ValueNotifier<int>(0);
  final ValueNotifier<String> sleepLabel = ValueNotifier<String>('');

  final StreamController<String> _msgs = StreamController<String>.broadcast();
  Stream<String> get messages => _msgs.stream;
  void _say(String m) => _msgs.add(m);

  bool _inited = false;
  Future<void>? _initFuture;
  int _playGen = 0;
  bool _bound = false;

  /// استئناف معلّق بعد انقطاع عابر تولّاه المتحكم يدويًا:
  /// إلغاؤه (إيقاف صريح/مؤقّت نوم/بدء آية أو تلاوة) يمسحه
  /// من نقطة واحدة فلا مالك ثانٍ خفي يستأنف فوق غيره.
  bool _resumeAfterInterruption = false;
  int _resumeGen = 0;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;
  bool _audioSessionHooking = false;

  // ---------------- المكتبة ----------------
  List<ThalabAudioTrack> tracks = <ThalabAudioTrack>[];
  bool isLoading = true;

  /// جيل تحميل المكتبة: تحميلان متزامنان (استئناف + تحديث
  /// يدوي مثلًا) يفوز فيهما الأحدث، ونتيجة الأبطأ الأقدم
  /// تُهمل بدل أن تكتب فوق مكتبة أحدث منها.
  int _libraryLoadGen = 0;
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

  /// هل في المشغّل مصدر محمّل فعلًا للمقطع الحالي؟ بعد فشل تحميل
  /// نهائي يُفرَّغ المصدر حتى لا يستأنف زر التشغيل مقطعًا سابقًا
  /// بينما الواجهة والإشعار على مقطع آخر.
  bool _sourceLoaded = false;

  /// جيل التحميل الجاري حاليًا (0 = لا تحميل). ضغطة تشغيل أثناء
  /// تحميل المقطع الحالي لا تعيد التحميل من الصفر — كانت كل ضغطة
  /// إضافية أثناء أول تحميل تُبطل التحميل السابق وتبدأ غيره، فلا
  /// يعمل الصوت إلا بعد أن يتوقف المستخدم عن الضغط.
  int _loadingGen = 0;

  /// جيل نية التشغيل التلقائي المعلّقة أثناء التحميل (0 = لا نية):
  /// ضغطة أثناء التحميل تقلب النية (إلغاء/تفعيل) بدل إعادة التحميل.
  int _pendingAutoplayGen = 0;
  int _lastPersistSec = -1;

  /// آخر دفع لإشعار الوسائط؛ التصحيح الدوري لموضعه أثناء
  /// التشغيل يقاس منه (AUD-11) كما في التلاوات.
  DateTime _lastMediaPush = DateTime.fromMillisecondsSinceEpoch(0);

  // ---------------- المؤقّت ----------------
  Timer? _sleepTimer;
  DateTime? _sleepDeadline;
  bool sleepAtTrackEnd = false;
  double _fadeVol = 1.0;

  ThalabAudioTrack? get current => (_orderPos >= 0 && _orderPos < _order.length)
      ? _queue[_order[_orderPos]]
      : null;
  List<ThalabAudioTrack> get queueInPlayOrder =>
      _order.map((i) => _queue[i]).toList();
  int get currentOrderPos => _orderPos;

  // ===================================================================
  // التهيئة
  // ===================================================================

  // ===================================================================
  // الكلمات (من المستخدم فقط)
  // ===================================================================

  /// يرفق/يستبدل كلمات مقطع. يرجع رمز خطأ validateLyricsText أو null.

  // ===================================================================
  // المعادل الصوتي (حقيقي، من الجهاز)
  // ===================================================================
  /// معلمات الجهاز تصل بعد أول تفعيل للمشغّل (أول تحميل مقطع)؛ نعلّق
  /// استرجاع الإعدادات على وصولها مرة واحدة بدل افتراض نطاقات.

  /// ضبط كسب نطاق حقيقي من نطاقات الجهاز. الحفظ عند انتهاء السحب
  /// (persist) حتى لا نكتب التخزين مع كل بكسل.

  /// تطبيق ضبطة جاهزة على نطاقات الجهاز الفعلية (وتفعيل المعادل، فهذا
  /// قصد المستخدم من اختيارها).

  // ===================================================================
  // المكتبة
  // ===================================================================

  // ===================================================================
  // التشغيل والطابور
  // ===================================================================
  /// [exactOrder]: تشغيل القائمة بالترتيب المعروض نفسه (طابور
  /// «محطة مكتبتي» المولّد) — يُطفئ خلط المشغّل ويحفظ ذلك صراحة
  /// حتى لا يعيد المشغّل خلط طابور رآه المستخدم مرتبًا، فيكذب
  /// العرض. خلط المحطة نفسه يحدث عند التوليد قبل العرض.

  // ---- التحكم في الطابور ----

  /// [newIdx] arrives already adjusted for the removed item, the way
  /// ReorderableListView.onReorderItem passes it.

  // ===================================================================
  // المفضلة والقوائم والأسماء
  // ===================================================================

  /// نقل مقطع داخل قائمته (‎-1 لأعلى، ‎+1 لأسفل) — متاح لقارئ الشاشة.

  /// مقاطع القائمة غير الموجودة في المكتبة الحالية (حُذفت من خارج
  /// التطبيق). تبقى محفوظة حتى يطلب المستخدم التنظيف صراحةً.

  List<M3uTrackRef> get _m3uLibrary => tracks
      .map(
        (t) => M3uTrackRef(
          id: t.id,
          path: t.path,
          title: titleOf(t),
          artist: t.artist,
          durationSeconds: t.durationSeconds,
        ),
      )
      .toList();

  /// تصدير قائمة بصيغة M3U: مسارات هذا الجهاز كما هي (قد لا تُحلّ
  /// على جهاز آخر — الواجهة تُفصح عن ذلك)، والمقاطع غير المتاحة
  /// تُعدّ متخطّاة في النتيجة بدل إخفائها.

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

  // ===================================================================
  // رفّ الصوتيات الطويلة (Mu2)
  // ===================================================================

  /// إضافة مقطع للرف؛ false إن كان عليه أصلًا أو بلغ السقف —
  /// لا تصفير لموضع عنصر موجود بإعادة إضافته.

  /// تشغيل عنصر رف من موضعه (أو من علامة/البداية) بسرعته هو:
  /// السرعة تُضبط قبل التشغيل وتُحفظ كسرعة المشغّل الحالية حتى
  /// لا يكذب مؤشر السرعة في المشغّل الكامل.

  /// علامة عند موضع التشغيل الحالي لعنصر الرف الجاري؛ null إن لم
  /// يكن هذا العنصر هو الجاري — لا علامة بموضع مخترع.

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

  // ===================================================================
  // الحذف والتصدير
  // ===================================================================
  /// يرجع عدد المقاطع المحذوفة فعلاً.

  // ===================================================================
  // المؤقّت (النوم/الاسترخاء)
  // ===================================================================

  bool get sleepActive => sleepLeft.value > 0 || sleepAtTrackEnd;

  // ===================================================================
  // إحصاءات واستكمال وإشعار
  // ===================================================================
  /// بلوغ عتبة الاستماع الفعلي في جلسة: هنا فقط تُحسب الاستماعة
  /// ويدخل المقطع «آخر ما استمعت إليه» ويُختم وقت آخر استماعة.

  /// تفريغ تراكم الجلسة الجارية إلى إجمالي المقطع دون إنهائها
  /// (عند الإيقاف المؤقت/الاكتمال) حتى لا يضيع وقت سُمع فعلًا
  /// لو أُغلق التطبيق بعدها.

  // ---- واجهة الإحصاءات للعرض ----
  ListeningSummary get listeningSummary => summarizeListening(
    libraryIds: tracks.map((t) => t.id),
    playCounts: playCounts,
    stats: listeningStats,
  );

  /// مسح كل إحصاءات الاستماع (عدّات ووقت وحديثة) بطلب صريح —
  /// بيانات على الجهاز يملكها المستخدم وحده.

  // إحصاءات المكتبة
  int get totalSeconds => tracks.fold<int>(0, (a, t) => a + t.durationSeconds);
}
