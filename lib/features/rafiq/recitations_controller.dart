// قسم التلاوات: متحكم واحد فوق محرك الصوت الحالي
// (just_audio) ومخزن تنزيلات المصحف نفسه (QuranAudioStore)،
// فلا مشغّل مكرر ولا كاش ثانٍ. تسعة قرّاء: خمسة من
// AlQuran Cloud وأربعة من كتالوج mp3quran الرسمي بعد تحقق
// المصدر وبيان الحقوق المنشور (انظر quran_audio_data).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/arabic_text.dart';
import '../../core/audio_playback_coordinator.dart';
import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';
import '../../core/locale_controller.dart';
import '../../l10n/app_localizations.dart';
import '../music/audio_channel_hub.dart';
import 'recitations_catalog.dart';
import 'quran_screen.dart';

/// عنصر تلاوة واحد: قارئ + سورة. مفتاحه ثابت للحفظ والقوائم.
class RecitationItem {
  final String edition;
  final int surah;
  const RecitationItem(this.edition, this.surah);

  String get key => '$edition|$surah';

  /// قارئ العنصر: جلسات الكتالوج (مجوّد/نوادر/مرتل المنشاوي)
  /// تُبنى من جلستها الموثقة نفسها فلا تسقط على أول قارئ،
  /// ومرتل التسعة من قائمتهم.
  QuranReciter get reciter => recitationReciterForEdition(edition);

  static RecitationItem? fromKey(String key) {
    final parts = key.split('|');
    if (parts.length != 2) return null;
    final surah = int.tryParse(parts[1]);
    if (surah == null || surah < 1 || surah > 114) return null;
    if (!kAllQuranReciters.any((r) => r.edition == parts[0]) &&
        majlisSessionForEdition(parts[0]) == null) {
      return null;
    }
    return RecitationItem(parts[0], surah);
  }

  @override
  bool operator ==(Object other) =>
      other is RecitationItem &&
      other.edition == edition &&
      other.surah == surah;

  @override
  int get hashCode => Object.hash(edition, surah);
}

/// قارئ إصدار تلاوة: جلسة الكتالوج إن وُجدت (باسمها وقاعدة
/// ملفاتها وكود توقيتاتها الرسمي)، وإلا قائمة مرتل التسعة.
QuranReciter recitationReciterForEdition(String edition) {
  final session = majlisSessionForEdition(edition);
  if (session == null) return quranReciterByEdition(edition);
  return QuranReciter(
    session.edition,
    session.reciterAr,
    session.reciterEn,
    mp3QuranCode: majlisTimingsCode(session),
    surahBaseUrl: session.baseUrl,
    photoAsset: switch (session.reciterAr) {
      'محمود خليل الحصري' => 'assets/images/reciters/husary.jpg',
      'عبد الباسط عبد الصمد' => 'assets/images/reciters/abdulbasit.jpg',
      _ => null,
    },
  );
}

/// هل الإصدار جلسة كتالوج (مجوّد/نادر/مرتل المنشاوي)؟
/// جلسات الكتالوج ملف سورة كاملة دائمًا، لا آية بآية.
bool isCatalogSessionEdition(String edition) =>
    majlisSessionForEdition(edition) != null;

/// رابط ملف سورة كاملة من مصدره الموثق: قاعدة جلسة
/// الكتالوج نفسها، وإلا رابط قارئ المرتل.
String recitationSurahAudioUrl(RecitationItem item) {
  final session = majlisSessionForEdition(item.edition);
  if (session != null) {
    return '${session.baseUrl}${item.surah.toString().padLeft(3, '0')}.mp3';
  }
  return quranSurahAudioUrl(item.surah, edition: item.edition);
}

/// اسم التلاوة المعروض لإصدار: أسلوب الجلسة أو المرتل الكامل.
String recitationLabelAr(String edition) =>
    majlisSessionForEdition(edition)?.style ?? 'المصحف المرتل كاملًا';

String recitationLabelEn(String edition) {
  final session = majlisSessionForEdition(edition);
  if (session == null) return 'Complete murattal mushaf';
  if (session.style.contains('مرتل')) return 'Complete murattal mushaf';
  if (session.year != null) return '${session.year} AH recording';
  if (session.surahs.length < 114) {
    return 'Mujawwad recitations · ${session.surahs.length} surahs';
  }
  return 'Mujawwad mushaf';
}

/// موضع استكمال الاستماع المحفوظ.
class RecitationResume {
  final RecitationItem item;
  final int verse;
  final int positionSeconds;
  final bool ayahMode;
  const RecitationResume({
    required this.item,
    required this.verse,
    required this.positionSeconds,
    required this.ayahMode,
  });
}

/// فكّ متسامح لقوائم التلاوات المحفوظة: قائمة واحدة مشوّهة
/// النوع تُتخطى وحدها ولا تُسقط بقية القوائم، والنص الخام
/// يُحجر قبل أي حفظ لاحق يكتب فوقه فلا يضيع الأصل بصمت.
Map<String, List<String>> decodeRecitationPlaylists(String? raw) {
  final out = <String, List<String>>{};
  if (raw == null || raw.isEmpty) return out;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'recitations:playlists-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'recitations: playlists JSON unreadable',
      StackTrace.current,
      kind: 'quran',
      where: 'recitations:playlists-decode',
      errorType: '${e.runtimeType}',
    );
    return out;
  }
  if (decoded is! Map) {
    CorruptJsonQuarantine.preserve(
      where: 'recitations:playlists-decode',
      raw: raw,
    );
    return out;
  }
  var droppedEntry = false;
  for (final entry in decoded.entries) {
    final name = entry.key.toString();
    final value = entry.value;
    final List<Object?> values;
    if (value is List) {
      values = value;
    } else if (value is String) {
      // صيغة قديمة/معدّلة: عنصر واحد نصًا بدل قائمة.
      values = [value];
    } else {
      droppedEntry = true;
      continue;
    }
    final items = <String>[];
    final seen = <String>{};
    for (final v in values) {
      if (v is String && RecitationItem.fromKey(v) != null && seen.add(v)) {
        items.add(v);
      }
    }
    out[name] = items;
  }
  if (droppedEntry) {
    // مدخل سقط بنوع مشوّه: الأصل محجور للاسترداد اليدوي قبل
    // أن يكتب الحفظ التالي فوقه بالقوائم السليمة وحدها.
    CorruptJsonQuarantine.preserve(
      where: 'recitations:playlists-decode',
      raw: raw,
    );
  }
  return out;
}

/// فكّ متسامح لموضع الاستكمال: أرقام نصية/عشرية تُقبل،
/// وموضع غير قابل للفكّ يُحجر خامًا ويرجع null وحده دون
/// إسقاط المفضلة والقوائم والإعدادات معه.
RecitationResume? decodeRecitationResume(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'recitations:resume-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'recitations: resume JSON unreadable',
      StackTrace.current,
      kind: 'quran',
      where: 'recitations:resume-decode',
      errorType: '${e.runtimeType}',
    );
    return null;
  }
  final itemRaw = decoded is Map ? decoded['item'] : null;
  final item = itemRaw is String ? RecitationItem.fromKey(itemRaw) : null;
  if (decoded is! Map || item == null) {
    CorruptJsonQuarantine.preserve(
      where: 'recitations:resume-decode',
      raw: raw,
    );
    return null;
  }
  int tolerantInt(Object? v, int fallback) {
    if (v is num && v.isFinite) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? fallback;
    return fallback;
  }

  final ayahRaw = decoded['ayah'];
  return RecitationResume(
    item: item,
    verse: tolerantInt(
      decoded['verse'],
      1,
    ).clamp(1, quran.getVerseCount(item.surah)),
    positionSeconds: tolerantInt(decoded['pos'], 0).clamp(0, 86400),
    ayahMode: ayahRaw is bool ? ayahRaw : ayahRaw?.toString() != 'false',
  );
}

/// تطبيع بحث عربي/إنجليزي: المرجع الموحّد في arabic_text
/// (همزات وتاء مربوطة وتشكيل) مع إزالة التطويل.
String recitationsNormalize(String s) =>
    normalizeArabic(s).replaceAll('\u0640', '');

/// بحث القرّاء بالاسم عربيًا وإنجليزيًا.
List<QuranReciter> searchReciters(String query) {
  final q = recitationsNormalize(query);
  if (q.isEmpty) return kQuranReciters;
  return kQuranReciters
      .where(
        (r) =>
            recitationsNormalize(r.nameAr).contains(q) ||
            recitationsNormalize(r.nameEn).contains(q),
      )
      .toList();
}

/// بحث السور بالاسم عربيًا وإنجليزيًا أو الرقم.
List<int> searchSurahs(String query) {
  final q = recitationsNormalize(query);
  final all = List<int>.generate(114, (i) => i + 1);
  if (q.isEmpty) return all;
  return all
      .where(
        (s) =>
            recitationsNormalize(quran.getSurahNameArabic(s)).contains(q) ||
            recitationsNormalize(quran.getSurahName(s)).contains(q) ||
            '$s' == q,
      )
      .toList();
}

/// أفعال السماعة/القفل تذهب لمالك جلسة الوسائط وحده.
bool recitationsHandleMediaAction(String? owner) => owner == 'recitations';

/// قرار الأذان أثناء التلاوة: إيقاف مؤقت عند بدئه واستكمال
/// آمن عند انتهائه إن كان الإيقاف بسببه وحده.
enum AdhanPauseDecision { none, pause, resume }

enum CatalogRepeatMode { off, one, all }

AdhanPauseDecision adhanPauseDecision({
  required bool adhanActive,
  required bool playing,
  required bool pausedForAdhan,
}) {
  if (adhanActive && playing) return AdhanPauseDecision.pause;
  if (!adhanActive && pausedForAdhan && !playing) {
    return AdhanPauseDecision.resume;
  }
  return AdhanPauseDecision.none;
}

/// انقطاع صوت الجهاز أثناء التلاوة (أذان/مكالمة/تطبيق آخر):
/// المتحكم مالكه الوحيد يدويًا، فلا استئناف خفي داخل
/// just_audio لا يستطيع المستخدم إلغاءه (AUD-12).
enum RecitationInterruptionKind { pause, duck, unknown }

enum RecitationInterruptionDecision {
  none,
  pauseAndResumeLater,
  pauseNoResume,
  resume,
  handToAdhanPoll,
  cancelPending,
}

RecitationInterruptionDecision recitationInterruptionDecision({
  required bool begin,
  required RecitationInterruptionKind kind,
  required bool playing,
  required bool pausedForAdhan,
  required bool resumePending,
}) {
  if (kind == RecitationInterruptionKind.duck) {
    // خفض وحده لا يوقف التلاوة (كما كان افتراضي just_audio
    // لاستعمال وسائط لا لعبة) ولا يمس استئنافًا معلّقًا.
    return RecitationInterruptionDecision.none;
  }
  if (begin) {
    if (kind == RecitationInterruptionKind.unknown) {
      // فقدان تركيز دائم: إيقاف بلا استئناف وحده.
      return (playing || pausedForAdhan || resumePending)
          ? RecitationInterruptionDecision.pauseNoResume
          : RecitationInterruptionDecision.none;
    }
    // عابر: يستأنف وحده إن كان الإيقاف بسببه، أو يحجز
    // استئناف أذان معلّقًا حتى ينتهي الانقطاع والأذان معًا.
    // إيقاف يدوي سابق لا يخلق استئنافًا من العدم.
    return (playing || pausedForAdhan)
        ? RecitationInterruptionDecision.pauseAndResumeLater
        : RecitationInterruptionDecision.none;
  }
  if (kind == RecitationInterruptionKind.unknown) {
    return resumePending
        ? RecitationInterruptionDecision.cancelPending
        : RecitationInterruptionDecision.none;
  }
  if (!resumePending || playing) {
    return RecitationInterruptionDecision.none;
  }
  // الأذان ما زال يملك الاستئناف: مسحه الدوري يستأنف عند
  // انتهائه، فلا تشغيل فوقه لمجرد عودة التركيز.
  return pausedForAdhan
      ? RecitationInterruptionDecision.handToAdhanPoll
      : RecitationInterruptionDecision.resume;
}

/// ورد اليوم: سورة ثابتة لكل يوم (الكهف الجمعة)، بلا ادعاء
/// فضل مخصص؛ اختيار استماع يومي هادئ فقط.
int wirdSurahForWeekday(int weekday) => switch (weekday) {
  DateTime.monday => 55, // الرحمن
  DateTime.tuesday => 56, // الواقعة
  DateTime.wednesday => 36, // يس
  DateTime.thursday => 67, // الملك
  DateTime.friday => 18, // الكهف
  DateTime.saturday => 32, // السجدة
  _ => 78, // النبأ (الأحد)
};

class RecitationsController extends ChangeNotifier {
  RecitationsController._() {
    // AUD-07: موقف التلاوة عند إزاحتها بمشغّل آخر.
    AudioPlaybackCoordinator.instance.register(
      AudioPlaybackOwner.recitations,
      _pauseForCoordinator,
    );
  }
  static final RecitationsController instance = RecitationsController._();

  /// مشغّل القسم الواحد: يبقى حيًا بين شاشات القسم والمصغّر،
  /// ويوقف مشغّل الصوتيات عند بدء التلاوة فلا صوتان معًا.
  /// الانقطاع بيد المتحكم وحده (`handleInterruptions: false`)
  /// فإلغاء المستخدم للاستئناف يلغيه فعلًا (AUD-12).
  final AudioPlayer player = AudioPlayer(handleInterruptions: false);

  static const _kFavReciters = 'recitations_fav_reciters';
  static const _kFavItems = 'recitations_fav_items';
  static const _kPlaylists = 'recitations_playlists';
  static const _kResume = 'recitations_resume';
  static const _kCatalogFavorites = 'recitations_catalog_favorites';
  static const _kCatalogHistory = 'recitations_catalog_history';
  static const _kRecitationHistory = 'recitations_history';
  static const _kCatalogRepeat = 'recitations_catalog_repeat';

  bool _loaded = false;
  Future<void>? _loading;

  Set<String> favReciters = <String>{};
  Set<String> favItems = <String>{};
  Set<String> catalogFavorites = <String>{};
  List<String> catalogHistory = <String>[];
  List<String> recitationHistory = <String>[];
  Map<String, List<String>> playlists = <String, List<String>>{};
  RecitationResume? resume;
  AudioCatalogItem? radioCurrent;
  List<AudioCatalogItem> radioQueue = <AudioCatalogItem>[];
  int radioQueueIndex = -1;
  CatalogRepeatMode catalogRepeat = CatalogRepeatMode.off;

  QuranAudioSettings settings = const QuranAudioSettings();
  RecitationItem? current;
  int currentVerse = 1;
  List<RecitationItem> queue = <RecitationItem>[];
  int queueIndex = -1;
  bool shuffle = false;
  bool loadingSource = false;
  String? lastErrorCode;

  /// خيارات مؤقت النوم المعروضة في ورقته (بالدقائق).
  static const List<int> sleepTimerOptions = [5, 10, 15, 30, 45, 60, 90];

  /// المدة المختارة أصلًا (لتمييز الاختيار الحالي في الورقة).
  int sleepTimerMinutes = 0;

  /// الدقائق المتبقية فعليًا (سقف)، تتحدث أثناء العدّ.
  int sleepMinutesLeft = 0;
  Timer? _sleepTimer;
  Timer? _sleepTick;
  DateTime? _sleepDeadline;
  int _gen = 0;

  /// نية آخر ضغطة تشغيل عنصر: ضغطتان متتابعتان تفوز فيهما
  /// الأخيرة، لا الأبطأ في تحميل الإعدادات أو حفظها.
  int _playIntent = 0;

  /// مصدر المشغّل الحالي يطابق العنصر المعروض فعلًا: بدء
  /// أُلغي أو فشل قبل تعيين مصدره لا يُشغَّل فوقه مصدر سابق.
  bool _currentSourceReady = false;
  DateTime _lastResumeSave = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<int?>? _indexSub;
  StreamSubscription<Map<String, dynamic>>? _mediaSub;
  StreamSubscription<String?>? _ownerSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;
  bool _audioSessionHooking = false;

  /// جلسة وسائط الجهاز نفسها التي تستعملها الصوتيات
  /// (MediaSession + إشعار + خدمة أمامية في MainActivity):
  /// التلاوة تملكها أثناء تشغيلها فتصلها أفعال السماعة
  /// والبلوتوث وشاشة القفل وسحب التقدم، بلا جلسة ثانية.
  final AudioChannelHub _hub = AudioChannelHub.instance;
  static const MethodChannel _adhanChannel = MethodChannel(
    'com.au7md.thalab_app/adhan',
  );
  Timer? _adhanTimer;
  bool _pausedForAdhan = false;
  bool get pausedForAdhan => _pausedForAdhan;

  /// استئناف معلّق بعد انقطاع عابر (أذان/مكالمة) تولّاه
  /// المتحكم يدويًا: إلغاؤه بيد المستخدم يمسحه مع علم
  /// الأذان في `_cancelPendingResume` فلا مالك ثانٍ خفي.
  bool _resumeAfterInterruption = false;

  /// جيل الاستئناف المعلّق: إلغاؤه يبطل استئناف انقطاع
  /// ينتظر فحص الأذان، بلا مساس بنية آخر ضغطة تشغيل.
  int _resumeGen = 0;
  DateTime _lastMediaPush = DateTime.fromMillisecondsSinceEpoch(0);

  /// آيات قائمة التشغيل المتتابعة الحالية (وضع آية بآية
  /// بلا تكرار/وقفة): تُحمَّل كلها في ConcatenatingAudioSource
  /// فينتقل المشغّل بينها بلا فجوة تحميل بين آية والتالية.
  List<(int, int)> _playlistVerses = const [];

  /// ملفات محلية في مصدر المشغّل الحالي محمية من إخلاء
  /// الكاش (QuranAudioStore.protect): تنزيل آخر يفرض سقف
  /// 200MB كان قد يخلي ملف السورة/الآية الجاري إن لم يكن
  /// الأحدث. تُستبدل كاملة عند كل تعيين مصدر وتُحرَّر عند
  /// البث الحي والإيقاف النهائي، فلا حماية يتيمة تكدّس.
  final Set<String> _protectedPlaybackPaths = <String>{};

  void _setProtectedPlayback(Iterable<String> paths) {
    final next = paths.toSet();
    for (final old in _protectedPlaybackPaths.difference(next)) {
      QuranAudioStore.unprotect(File(old));
    }
    for (final path in next.difference(_protectedPlaybackPaths)) {
      QuranAudioStore.protect(File(path));
    }
    _protectedPlaybackPaths
      ..clear()
      ..addAll(next);
  }

  /// توقيتات آيات ملف السورة الكاملة الحالي من mp3quran،
  /// فتتزامن الآية المكتوبة مع الصوت. فارغة في آية بآية
  /// (هناك الآية معروفة من عنصر القائمة نفسه).
  List<QuranAyahTiming> _surahTimings = const [];
  int? _verseSyncHold;
  DateTime? _verseSyncHoldUntil;
  String _surahTimingsKey = '';
  bool _handlingComplete = false;

  /// آية بداية الاستماع: حدّ النطاق يُحسب منها فلا ينزلق.
  (int, int)? _rangeAnchor;

  /// مرات تكرار الآية الحالية المتبقية قبل الانتقال.
  int _repeatsLeft = 0;

  bool get isPlaying => player.playing;
  bool get hasCurrent => current != null || radioCurrent != null;
  int _downloadRevision = 0;
  int get downloadRevision => _downloadRevision;
  final Map<String, Future<void>> _downloadsInFlight = <String, Future<void>>{};
  int _activeDownloads = 0;
  Completer<void>? _downloadsIdle;
  bool _cacheMutationPending = false;
  Completer<void>? _cacheMutationDone;

  Future<void> ensureLoaded() {
    if (_loaded) return Future.value();
    return _loading ??= _load();
  }

  /// إعادة ضبط حالة التحميل للاختبارات فقط (المتحكم مفرد).
  @visibleForTesting
  void debugResetForTest() {
    _loaded = false;
    _loading = null;
    favReciters = <String>{};
    favItems = <String>{};
    catalogFavorites = <String>{};
    catalogHistory = <String>[];
    recitationHistory = <String>[];
    playlists = <String, List<String>>{};
    resume = null;
    radioCurrent = null;
    radioQueue = <AudioCatalogItem>[];
    radioQueueIndex = -1;
    catalogRepeat = CatalogRepeatMode.off;
    settings = const QuranAudioSettings();
    _sleepTimer?.cancel();
    _sleepTick?.cancel();
    _sleepTimer = null;
    _sleepTick = null;
    _sleepDeadline = null;
    sleepTimerMinutes = 0;
    sleepMinutesLeft = 0;
    _downloadRevision = 0;
  }

  /// مجموعة نصوص من قيمة محفوظة بأي نوع: قائمة تُصفّى لعناصرها
  /// النصية الصالحة، وقيمة غير قائمة تُحجر وتُعامل كغيابها —
  /// مفتاح مشوّه واحد لا يُسقط بقية المحفوظ.
  Set<String> _favSetFromRaw(
    Object? raw, {
    required String where,
    required bool Function(String) valid,
  }) {
    if (raw == null) return <String>{};
    if (raw is! List) {
      CorruptJsonQuarantine.preserve(where: where, raw: raw.toString());
      return <String>{};
    }
    return raw.whereType<String>().where(valid).toSet();
  }

  String? _rawString(SharedPreferences prefs, String key, String where) {
    final raw = prefs.get(key);
    if (raw == null || raw is String) return raw as String?;
    CorruptJsonQuarantine.preserve(where: where, raw: raw.toString());
    return null;
  }

  List<String> _validStringList(
    SharedPreferences prefs,
    String key,
    String where,
    bool Function(String value) valid,
  ) {
    final raw = prefs.get(key);
    if (raw == null) return <String>[];
    if (raw is! List) {
      CorruptJsonQuarantine.preserve(where: where, raw: raw.toString());
      return <String>[];
    }
    return raw.whereType<String>().where(valid).toList();
  }

  /// AUD-07: إزاحة التلاوة بمشغّل أحدث (منسق التشغيل، أو
  /// خطف الموسيقى جلسة الوسائط): صوت واحد في التطبيق،
  /// التلاوة تقف وتحفظ موضعها ولا تخطف الإشعار بإيقافها.
  /// إبطال الجيل والنية حتى لو لم يخرج صوتها بعد (تحميل أو
  /// وقفة آيات) فلا يبدأ بدء معلّق فوق الأحدث بعدها، وإلغاء
  /// استئناف الأذان/الانقطاع المعلّق فلا يرجع فوقه وحده.
  Future<void> _pauseForCoordinator() async {
    _gen++;
    _playIntent++;
    final wasPlaying = player.playing;
    final wasPending = _pausedForAdhan || _resumeAfterInterruption;
    _cancelPendingResume();
    if (wasPlaying || loadingSource) {
      loadingSource = false;
      await player.pause();
      await _saveResumeNow();
      notifyListeners();
    } else if (wasPending) {
      notifyListeners();
    }
  }

  Future<void> _load() async {
    var prefsOk = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      prefsOk = true;
      // كل مفتاح يُفكّ مستقلًا بتسامح: تلف واحد لا يمسح الباقي.
      favReciters = _favSetFromRaw(
        prefs.get(_kFavReciters),
        where: 'recitations:fav-reciters-decode',
        valid: (e) => kAllQuranReciters.any((r) => r.edition == e),
      );
      favItems = _favSetFromRaw(
        prefs.get(_kFavItems),
        where: 'recitations:fav-items-decode',
        valid: (k) => RecitationItem.fromKey(k) != null,
      );
      playlists = decodeRecitationPlaylists(
        _rawString(prefs, _kPlaylists, 'recitations:playlists-decode'),
      );
      resume = decodeRecitationResume(
        _rawString(prefs, _kResume, 'recitations:resume-decode'),
      );
      catalogFavorites = _validStringList(
        prefs,
        _kCatalogFavorites,
        'recitations:catalog-favorites-decode',
        (id) => catalogItemById(id) != null,
      ).toSet();
      catalogHistory = _validStringList(
        prefs,
        _kCatalogHistory,
        'recitations:catalog-history-decode',
        (id) => catalogItemById(id) != null,
      );
      recitationHistory = _validStringList(
        prefs,
        _kRecitationHistory,
        'recitations:history-decode',
        (key) => RecitationItem.fromKey(key) != null,
      );
      final savedCatalogRepeat = _rawString(
        prefs,
        _kCatalogRepeat,
        'recitations:catalog-repeat-decode',
      );
      catalogRepeat = CatalogRepeatMode.values.firstWhere(
        (mode) => mode.name == savedCatalogRepeat,
        orElse: () => CatalogRepeatMode.off,
      );
      try {
        settings = await QuranAudioSettings.load();
      } catch (e) {
        // إعدادات مشوّهة النوع: الافتراضي، والمحفوظ الباقي سليم.
        ErrorLog.instance.record(
          'recitations: settings load failed',
          StackTrace.current,
          kind: 'quran',
          where: 'recitations:settings-load',
          errorType: '${e.runtimeType}',
        );
      }
    } catch (e) {
      ErrorLog.instance.record(
        'recitations: load failed',
        StackTrace.current,
        kind: 'quran',
        where: 'recitations:load',
        errorType: '${e.runtimeType}',
      );
    }
    _posSub ??= player.positionStream.listen((position) {
      _syncVerseFromPosition(position);
      _saveResumeThrottled();
    });
    _indexSub ??= player.currentIndexStream.listen((index) {
      if (index == null ||
          index < 0 ||
          index >= _playlistVerses.length ||
          current == null) {
        return;
      }
      final (surah, verse) = _playlistVerses[index];
      if (surah != current!.surah) {
        current = RecitationItem(current!.edition, surah);
        final idx = queue.indexOf(current!);
        if (idx >= 0) queueIndex = idx;
      }
      currentVerse = verse;
      notifyListeners();
      _pushMediaNotification();
      unawaited(_saveResumeNow());
    });
    _stateSub ??= player.playerStateStream.listen((state) {
      notifyListeners();
      _pushMediaNotification();
      _syncAdhanWatch();
      if (state.processingState == ProcessingState.completed) {
        unawaited(_onCompleted());
      }
    });
    _hub.init();
    _mediaSub ??= _hub.mediaActions.listen(_onMediaAction);
    _ownerSub ??= _hub.mediaOwnerChanges.listen((owner) {
      // الصوتيات أو سماع آية خطف جلسة الوسائط: نفس إزاحة
      // المنسق (AUD-07/R-06) حزامًا ثانيًا لو بدأ أيهما
      // بمسار لا يطالب، فلا صوتان معًا ولا استئناف معلّق
      // فوقه ولا رجوع وحده بعد انتهاء الآية.
      if (owner == 'music' || owner == 'verse') {
        unawaited(_pauseForCoordinator());
      }
    });
    _durationSub ??= player.durationStream.listen(
      (_) => _pushMediaNotification(),
    );
    unawaited(_hookAudioSession());
    if (prefsOk) {
      _loaded = true;
    } else {
      // فشل كلي: لا نعلّم التحميل منجزًا، والمحاولة التالية
      // تعيد القراءة بدل الكتابة فوق محفوظ لم يُقرأ أصلًا.
      _loading = null;
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    if (!_loaded) {
      // ذاكرة لم تُحمَّل (أو فشل تحميلها) قد تكون فارغة؛ كتابتها
      // تمسح مفضلة وقوائم محفوظة، فلا كتابة قبل تحميل ناجح.
      ErrorLog.instance.record(
        'recitations: persist skipped before successful load',
        StackTrace.current,
        kind: 'quran',
        where: 'recitations:persist-unloaded',
        errorType: 'StateError',
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kFavReciters, favReciters.toList()..sort());
    await prefs.setStringList(_kFavItems, favItems.toList()..sort());
    await prefs.setStringList(
      _kCatalogFavorites,
      catalogFavorites.toList()..sort(),
    );
    await prefs.setStringList(_kCatalogHistory, catalogHistory);
    await prefs.setStringList(_kRecitationHistory, recitationHistory);
    await prefs.setString(_kCatalogRepeat, catalogRepeat.name);
    await prefs.setString(_kPlaylists, jsonEncode(playlists));
    notifyListeners();
  }

  Future<void> toggleFavReciter(String edition) async {
    await ensureLoaded();
    favReciters.contains(edition)
        ? favReciters.remove(edition)
        : favReciters.add(edition);
    await _persist();
  }

  Future<void> toggleFavItem(RecitationItem item) async {
    await ensureLoaded();
    favItems.contains(item.key)
        ? favItems.remove(item.key)
        : favItems.add(item.key);
    await _persist();
  }

  Future<void> toggleCatalogFavorite(String id) async {
    await ensureLoaded();
    if (catalogItemById(id) == null) return;
    catalogFavorites.contains(id)
        ? catalogFavorites.remove(id)
        : catalogFavorites.add(id);
    await _persist();
  }

  Future<void> setCatalogRepeat(CatalogRepeatMode mode) async {
    await ensureLoaded();
    catalogRepeat = mode;
    await player.setLoopMode(
      mode == CatalogRepeatMode.one ? LoopMode.one : LoopMode.off,
    );
    await _persist();
  }

  Future<void> _recordCatalogHistory(String id) async {
    catalogHistory.remove(id);
    catalogHistory.insert(0, id);
    if (catalogHistory.length > 50) {
      catalogHistory = catalogHistory.take(50).toList();
    }
    await _persist();
  }

  Future<void> _recordRecitationHistory(RecitationItem item) async {
    recitationHistory.remove(item.key);
    recitationHistory.insert(0, item.key);
    if (recitationHistory.length > 50) {
      recitationHistory = recitationHistory.take(50).toList();
    }
    await _persist();
  }

  Future<bool> createPlaylist(String name) async {
    await ensureLoaded();
    final trimmed = name.trim();
    if (!_loaded || trimmed.isEmpty || playlists.containsKey(trimmed)) {
      return false;
    }
    playlists[trimmed] = <String>[];
    await _persist();
    return true;
  }

  Future<void> deletePlaylist(String name) async {
    await ensureLoaded();
    playlists.remove(name);
    await _persist();
  }

  Future<void> toggleInPlaylist(String name, RecitationItem item) async {
    await ensureLoaded();
    final list = playlists[name];
    if (list == null) return;
    list.contains(item.key) ? list.remove(item.key) : list.add(item.key);
    await _persist();
  }

  Future<void> moveInPlaylist(String name, int index, int delta) async {
    await ensureLoaded();
    final list = playlists[name];
    if (list == null) return;
    final target = index + delta;
    if (index < 0 ||
        index >= list.length ||
        target < 0 ||
        target >= list.length) {
      return;
    }
    final moved = list.removeAt(index);
    list.insert(target, moved);
    await _persist();
  }

  List<RecitationItem> playlistItems(String name) =>
      (playlists[name] ?? const [])
          .map(RecitationItem.fromKey)
          .whereType<RecitationItem>()
          .toList();

  Future<void> saveSettings(QuranAudioSettings next) async {
    await ensureLoaded();
    settings = next;
    _resetRepeats();
    await next.save();
    await player.setSpeed(next.speed);
    notifyListeners();
  }

  /// اختيار قارئ الشريط في الرئيسية: يُحفظ ويُستعمل في
  /// تشغيل السور، بلا بدء تشغيل من مجرد الاختيار.
  Future<void> selectReciter(String edition) async {
    await ensureLoaded();
    if (settings.reciterEdition == edition) return;
    settings = settings.copyWith(reciterEdition: edition);
    await settings.save();
    notifyListeners();
  }

  void _resetRepeats() {
    final times = settings.repeatAyahTimes;
    _repeatsLeft = times > 0 ? times - 1 : 0;
  }

  void setShuffle(bool value) {
    shuffle = value;
    notifyListeners();
  }

  /// مؤقت النوم: أي مدة موجبة تعمل فعليًا (الخيارات المعروضة
  /// [sleepTimerOptions])، والصفر أو أقل إيقاف. المتبقي يتناقص
  /// أثناء العدّ حتى لحظة الإيقاف.
  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    _sleepTick?.cancel();
    _sleepTimer = null;
    _sleepTick = null;
    _sleepDeadline = null;
    sleepTimerMinutes = minutes > 0 ? minutes : 0;
    sleepMinutesLeft = sleepTimerMinutes;
    if (minutes > 0) {
      _sleepDeadline = DateTime.now().add(Duration(minutes: minutes));
      _sleepTick = Timer.periodic(const Duration(seconds: 20), (_) {
        final deadline = _sleepDeadline;
        if (deadline == null) return;
        final left = deadline.difference(DateTime.now());
        final shown = left.isNegative
            ? 0
            : (left.inSeconds / 60).ceil().clamp(1, minutes);
        if (shown != sleepMinutesLeft) {
          sleepMinutesLeft = shown;
          notifyListeners();
        }
      });
      _sleepTimer = Timer(Duration(minutes: minutes), () async {
        _sleepTick?.cancel();
        _sleepTick = null;
        _sleepDeadline = null;
        sleepTimerMinutes = 0;
        sleepMinutesLeft = 0;
        // إبطال بدء أو وقفة آيات معلّقة فلا يرجع الصوت بعد المؤقّت.
        _gen++;
        _playIntent++;
        loadingSource = false;
        _cancelPendingResume();
        await player.pause();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  /// وضع آية بآية لعنصر: جلسات الكتالوج ملف سورة كاملة
  /// دائمًا (لا روابط آية موثقة لها في القسم)، ومرتل
  /// التسعة حسب إعداد المستخدم وتوفر ملف السورة.
  bool _usesAyahMode(RecitationItem item) =>
      !isCatalogSessionEdition(item.edition) &&
      (settings.ayahMode || !item.reciter.hasFullSurahFile);

  /// تشغيل عنصر داخل طابور (قائمة/سورة تالية) أو وحده.
  Future<void> playItem(
    RecitationItem item, {
    List<RecitationItem>? inQueue,
    int verse = 1,
    int positionSeconds = 0,
    bool? fullSurah,
  }) async {
    final intent = ++_playIntent;
    // نية بدء صريح قبل أول صوت: سماع آية جارٍ يقف مؤقتًا
    // الآن لا بعد خروج صوت التلاوة (R-06).
    _hub.announcePlayback('recitations');
    await ensureLoaded();
    if (intent != _playIntent) return;
    radioCurrent = null;
    radioQueue = <AudioCatalogItem>[];
    radioQueueIndex = -1;
    if (fullSurah != null) {
      // اختيار صريح من الواجهة: «السورة كاملة» ملف واحد
      // متصل، و«آية بآية» قائمة متتابعة بلا فجوات.
      final isMajlis = kMajlisSessions.any(
        (session) => session.edition == item.edition,
      );
      settings = settings.copyWith(
        ayahMode: !fullSurah,
        reciterEdition: isMajlis ? settings.reciterEdition : item.edition,
      );
      await settings.save();
      if (intent != _playIntent) return;
    }
    queue = inQueue ?? [item];
    queueIndex = queue.indexOf(item);
    if (queueIndex < 0) {
      queue = [item];
      queueIndex = 0;
    }
    _rangeAnchor = (item.surah, verse);
    _resetRepeats();
    _cancelPendingResume();
    await _start(item, verse: verse, positionSeconds: positionSeconds);
  }

  Future<void> playRadio(
    AudioCatalogItem item, {
    List<AudioCatalogItem>? inQueue,
  }) async {
    if (!item.live || !item.streamUrl.startsWith('https://')) return;
    final intent = ++_playIntent;
    _hub.announcePlayback('recitations');
    await ensureLoaded();
    if (intent != _playIntent) return;
    final gen = ++_gen;
    current = null;
    radioCurrent = item;
    // البث الحي بلا آية: تصفير حالة آية السورة السابقة من
    // الجذر حتى لا تظهر في شاشة البث ولا المشغل المصغر.
    currentVerse = 1;
    _verseSyncHold = null;
    _verseSyncHoldUntil = null;
    _rangeAnchor = null;
    queue = <RecitationItem>[];
    queueIndex = -1;
    radioQueue = inQueue ?? [item];
    radioQueueIndex = radioQueue.indexOf(item);
    if (radioQueueIndex < 0) {
      // عنصر خارج طابوره الممرَّر: خطوة/تكرار بمؤشر سالب
      // كانا يقفزان لعنصر غير مقصود. الطابور هو وحده.
      radioQueue = [item];
      radioQueueIndex = 0;
    }
    _setProtectedPlayback(const []);
    loadingSource = true;
    _currentSourceReady = false;
    lastErrorCode = null;
    _playlistVerses = const [];
    _surahTimings = const [];
    _surahTimingsKey = '';
    notifyListeners();
    try {
      await AudioPlaybackCoordinator.instance.claim(
        AudioPlaybackOwner.recitations,
      );
      if (gen != _gen) return;
      await player.setAudioSource(AudioSource.uri(Uri.parse(item.streamUrl)));
      if (gen != _gen) return;
      // بث حي: لا تكرار ولا سرعة، دائمًا طبيعي كما يصل.
      await player.setLoopMode(LoopMode.off);
      await player.setSpeed(1.0);
      if (gen != _gen) return;
      _currentSourceReady = true;
      await _recordCatalogHistory(item.id);
      if (gen != _gen || intent != _playIntent) return;
      await player.play();
    } catch (e) {
      if (gen == _gen) {
        lastErrorCode = 'play_failed';
        ErrorLog.instance.record(
          'recitations: live stream failed',
          StackTrace.current,
          kind: 'recitations',
          where: 'recitations:radio-play',
          errorType: '${e.runtimeType}',
        );
      }
    } finally {
      if (gen == _gen) {
        loadingSource = false;
        notifyListeners();
      }
    }
  }

  /// مزامنة الآية الحالية مع موضع ملف السورة الكاملة
  /// بتوقيتات mp3quran الرسمية لملف القارئ نفسه.
  void _syncVerseFromPosition(Duration position) {
    if (current == null || _surahTimings.isEmpty) return;
    if (_surahTimingsKey != current!.key) return;
    final verse = quranVerseAtPosition(_surahTimings, position);
    if (verse == null) return;
    // بعد قفزة يدوية لآية: مواضع ما قبل القفزة لا تعيد
    // المزامنة لآية أخرى حتى يستقر الموضع داخل الهدف.
    if (_verseSyncHold != null) {
      final expired =
          _verseSyncHoldUntil != null &&
          DateTime.now().isAfter(_verseSyncHoldUntil!);
      if (verse == _verseSyncHold || expired) {
        _verseSyncHold = null;
        _verseSyncHoldUntil = null;
      } else {
        return;
      }
    }
    if (verse == currentVerse) return;
    currentVerse = verse;
    notifyListeners();
    _pushMediaNotification();
  }

  /// جلب توقيتات آيات السورة (كاش ملف أولًا ثم الشبكة)،
  /// بلا تعطيل بدء الصوت: تصل فتتزامن الآية من موضعها.
  /// الكاش مُصدَّر وينتهي (R-08): الجزئي/الفاسد يُحذف
  /// ويُعاد جلبه، والمنتهي الكامل يُعاد جلبه ويبقى احتياطًا
  /// لهذه الجلسة فقط إن فشل التجديد أو جاء جزئيًا.
  Future<void> _loadSurahTimings(RecitationItem item) async {
    final code = item.reciter.mp3QuranCode;
    if (code == null) return;
    final url =
        'https://api.mp3quran.net/v4/recitations/$code'
        '/surahs/${item.surah}/ayah-timings';
    try {
      final dir = await QuranAudioStore.dir();
      final file = File(
        '${dir.path}/${quranTimingsCacheFileName(item.edition, item.surah)}',
      );
      final legacy = File(
        '${dir.path}/'
        '${quranTimingsLegacyCacheFileName(item.edition, item.surah)}',
      );
      try {
        if (await legacy.exists()) await legacy.delete();
      } on FileSystemException {
        // حذف القديم تنظيف لا شرط لعمل التوقيتات الجديدة.
      }
      final maxVerse = quran.getVerseCount(item.surah);
      var cached = const <QuranAyahTiming>[];
      var fresh = false;
      if (await file.exists()) {
        cached = parseQuranAyahTimings(
          await file.readAsString(),
          maxVerse: maxVerse,
        );
        if (cached.isEmpty) {
          try {
            await file.delete();
          } on FileSystemException {
            // سيُكتب فوقه عند أول جلب كامل ناجح.
          }
        } else {
          fresh = quranTimingsCacheFresh(
            (await file.stat()).modified,
            DateTime.now(),
          );
        }
      }
      var timings = fresh ? cached : const <QuranAyahTiming>[];
      if (!fresh) {
        String? text;
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 10);
        try {
          final request = await client
              .getUrl(Uri.parse(url))
              .timeout(const Duration(seconds: 15));
          final response = await request.close().timeout(
            const Duration(seconds: 20),
          );
          if (response.statusCode == 200) {
            final chunks = <int>[];
            var oversized = false;
            await for (final chunk in response.timeout(
              const Duration(seconds: 20),
            )) {
              chunks.addAll(chunk);
              if (chunks.length > 1024 * 1024) {
                oversized = true;
                break;
              }
            }
            if (!oversized) text = utf8.decode(chunks);
          } else {
            await response.drain<void>();
          }
        } catch (e) {
          // فشل التجديد لا يقتل احتياط المنتهي الكامل تحت.
          ErrorLog.instance.record(
            'recitations: ayah timings refresh failed',
            StackTrace.current,
            kind: 'quran',
            where: 'recitations:timings',
            errorType: '${e.runtimeType}',
          );
        } finally {
          client.close(force: true);
        }
        if (text != null) {
          timings = parseQuranAyahTimings(text, maxVerse: maxVerse);
          if (timings.isNotEmpty) {
            final tmp = File('${file.path}.part');
            await tmp.writeAsString(text, flush: true);
            await tmp.rename(file.path);
            // R-09: كتابة التوقيتات نموّ للكاش كتنزيل الصوت،
            // فيُفرض السقف الإجمالي بعدها والجديد محمي؛
            // تعثّر الفرض يُسجَّل ولا يُسقط توقيتات وصلت.
            try {
              await QuranAudioStore.enforceCacheLimit(keepPaths: {file.path});
            } catch (e) {
              ErrorLog.instance.record(
                'recitations: timings cache enforce failed',
                StackTrace.current,
                kind: 'quran',
                where: 'recitations:timings-cache-enforce',
                errorType: '${e.runtimeType}',
              );
            }
          }
        }
        // تجديد فشل أو جاء جزئيًا: المنتهي الكامل يخدم
        // الجلسة، ووقت تعديله لا يتجدد فيُعاد الجلب تاليًا.
        if (timings.isEmpty) timings = cached;
      }
      if (timings.isEmpty || current?.key != item.key) return;
      _surahTimings = timings;
      _surahTimingsKey = item.key;
      _syncVerseFromPosition(player.position);
    } catch (e) {
      ErrorLog.instance.record(
        'recitations: ayah timings load failed',
        StackTrace.current,
        kind: 'quran',
        where: 'recitations:timings',
        errorType: '${e.runtimeType}',
      );
    }
  }

  Future<void> playResume() async {
    await ensureLoaded();
    final r = resume;
    if (r == null) return;
    final isMajlis = kMajlisSessions.any(
      (session) => session.edition == r.item.edition,
    );
    settings = settings.copyWith(
      ayahMode: r.ayahMode,
      reciterEdition: isMajlis ? settings.reciterEdition : r.item.edition,
    );
    await playItem(
      r.item,
      verse: r.verse,
      positionSeconds: r.ayahMode ? 0 : r.positionSeconds,
    );
  }

  Future<void> _start(
    RecitationItem item, {
    int verse = 1,
    int positionSeconds = 0,
  }) async {
    final gen = ++_gen;
    radioCurrent = null;
    _hub.announcePlayback('recitations');
    current = item;
    currentVerse = verse.clamp(1, quran.getVerseCount(item.surah));
    loadingSource = true;
    _currentSourceReady = false;
    lastErrorCode = null;
    notifyListeners();
    try {
      // AUD-07: صوت واحد في التطبيق: مطالبة المنسق توقف
      // الموسيقى والقاصّ والمعاينة قبل أول صوت تلاوة.
      await AudioPlaybackCoordinator.instance.claim(
        AudioPlaybackOwner.recitations,
      );
      if (gen != _gen) return;
      final ayahMode = _usesAyahMode(item);
      if (ayahMode) {
        _surahTimings = const [];
        _surahTimingsKey = '';
        await _startAyah(item, gen);
        if (gen != _gen) return;
      } else {
        _playlistVerses = const [];
        if (_surahTimingsKey != item.key) {
          _surahTimings = const [];
          _surahTimingsKey = '';
        }
        unawaited(_loadSurahTimings(item));
        final file = await QuranAudioStore.fileForSurah(
          item.surah,
          edition: item.edition,
        );
        if (gen != _gen) return;
        final downloaded = await QuranAudioStore.isDownloaded(
          item.surah,
          edition: item.edition,
        );
        if (gen != _gen) return;
        if (downloaded) {
          _setProtectedPlayback([file.path]);
          await player.setFilePath(file.path);
          if (gen != _gen) return;
          unawaited(QuranAudioStore.markUsed(file));
        } else {
          _setProtectedPlayback(const []);
          await player.setUrl(recitationSurahAudioUrl(item));
          if (gen != _gen) return;
        }
        if (positionSeconds > 0) {
          await player.seek(Duration(seconds: positionSeconds));
          if (gen != _gen) return;
        }
      }
      if (gen != _gen) return;
      _currentSourceReady = true;
      await player.setSpeed(settings.speed);
      await player.setLoopMode(
        catalogRepeat == CatalogRepeatMode.one ? LoopMode.one : LoopMode.off,
      );
      if (gen != _gen) return;
      await player.play();
      if (gen != _gen) return;
      await _recordRecitationHistory(item);
      await _saveResumeNow();
    } catch (e) {
      if (gen == _gen) {
        lastErrorCode = e is QuranAudioException ? e.code : 'play_failed';
        ErrorLog.instance.record(
          'recitations: play failed',
          StackTrace.current,
          kind: 'quran',
          where: 'recitations:play',
          errorType: '${e.runtimeType}',
        );
      }
    } finally {
      if (gen == _gen) {
        loadingSource = false;
        notifyListeners();
      }
    }
  }

  /// بدء آية بآية: بلا تكرار آية وبلا وقفة بين الآيات
  /// تُبنى قائمة متتابعة واحدة من الآية الحالية حتى حدّ
  /// النطاق، فيحمّل المشغّل التالية مسبقًا وينتقل بلا قطع.
  /// مع التكرار/الوقفة يبقى التشغيل آيةً آية كما اختار
  /// المستخدم صراحة.
  Future<void> _startAyah(RecitationItem item, int gen) async {
    final gapless =
        settings.repeat != QuranAudioRepeat.ayah && !settings.pauseBetweenAyahs;
    if (!gapless) {
      _playlistVerses = const [];
      final global = quranGlobalAyahNumber(item.surah, currentVerse);
      final file = await QuranAudioStore.fileForAyah(
        global,
        edition: item.edition,
      );
      if (gen != _gen) return;
      final usable =
          await file.exists() &&
          await file.length() >= kQuranAyahAudioMinValidBytes;
      if (gen != _gen) return;
      if (usable) {
        _setProtectedPlayback([file.path]);
        await player.setFilePath(file.path);
        if (gen != _gen) return;
        unawaited(QuranAudioStore.markUsed(file));
      } else {
        _setProtectedPlayback(const []);
        await player.setUrl(
          quranMp3QuranAyahUrl(
                item.surah,
                currentVerse,
                edition: item.edition,
              ) ??
              quranAyahAudioUrl(global, edition: item.edition),
        );
      }
      return;
    }
    final anchor = _rangeAnchor ?? (item.surah, currentVerse);
    final verses = <(int, int)>[(item.surah, currentVerse)];
    var cursor = verses.first;
    while (true) {
      final next = quranAudioNextInRange(
        range: settings.range,
        anchorSurah: anchor.$1,
        anchorVerse: anchor.$2,
        surah: cursor.$1,
        verse: cursor.$2,
      );
      if (next == null) break;
      verses.add(next);
      cursor = next;
    }
    _playlistVerses = verses;
    final sources = <AudioSource>[];
    final localPaths = <String>[];
    for (final (surah, verse) in verses) {
      final global = quranGlobalAyahNumber(surah, verse);
      final file = await QuranAudioStore.fileForAyah(
        global,
        edition: item.edition,
      );
      if (gen != _gen) return;
      final usable =
          await file.exists() &&
          await file.length() >= kQuranAyahAudioMinValidBytes;
      if (gen != _gen) return;
      if (usable) {
        localPaths.add(file.path);
        sources.add(AudioSource.file(file.path));
      } else {
        sources.add(
          AudioSource.uri(
            Uri.parse(
              quranMp3QuranAyahUrl(surah, verse, edition: item.edition) ??
                  quranAyahAudioUrl(global, edition: item.edition),
            ),
          ),
        );
      }
    }
    if (gen != _gen) return;
    _setProtectedPlayback(localPaths);
    await player.setAudioSource(
      ConcatenatingAudioSource(children: sources),
      initialIndex: 0,
      initialPosition: Duration.zero,
    );
  }

  Future<void> togglePlay() async {
    _playIntent++;
    if (radioCurrent != null) {
      if ((_pausedForAdhan || _resumeAfterInterruption) && !player.playing) {
        _cancelPendingResume();
        _pushMediaNotification();
        notifyListeners();
        return;
      }
      if (loadingSource) {
        _gen++;
        loadingSource = false;
        await player.pause();
      } else if (!_currentSourceReady ||
          player.processingState == ProcessingState.completed) {
        await playRadio(radioCurrent!, inQueue: radioQueue);
      } else if (player.playing) {
        await player.pause();
      } else {
        final stillActive = await AudioPlaybackCoordinator.instance.claim(
          AudioPlaybackOwner.recitations,
        );
        if (stillActive && !player.playing) await player.play();
      }
      _pushMediaNotification();
      notifyListeners();
      return;
    }
    if (current == null) {
      await playResume();
      return;
    }
    if ((_pausedForAdhan || _resumeAfterInterruption) && !player.playing) {
      // ضغطة أثناء انتظار انتهاء الأذان/الانقطاع تلغي
      // الاستكمال التلقائي كله وتبقى التلاوة واقفة كما
      // قصد المستخدم؛ لا استئناف خفي بعده (AUD-12).
      _cancelPendingResume();
      _pushMediaNotification();
      notifyListeners();
      return;
    }
    if (loadingSource) {
      // ضغطة أثناء تحميل المصدر تلغي نية التشغيل: إبطال الجيل
      // يوقف البدء المعلّق عند أول فحص بعد انتظاره الحالي،
      // فلا يخرج صوت بعد أن قصد المستخدم الإيقاف.
      _gen++;
      loadingSource = false;
      _playlistVerses = const [];
      _cancelPendingResume();
      await player.pause();
      await _saveResumeNow();
      notifyListeners();
      return;
    }
    if (player.playing) {
      _cancelPendingResume();
      await player.pause();
      await _saveResumeNow();
    } else {
      _cancelPendingResume();
      // نية بدء صريحة توقف الآية أثناء المطالبة لا بعدها
      // (R-06)، واستئناف يدوي مطالبة كاملة (AUD-07)؛
      // إزاحة أثناءها تبطل النية فلا تشغيل فوق الأحدث.
      _hub.announcePlayback('recitations');
      final intent = _playIntent;
      final stillActive = await AudioPlaybackCoordinator.instance.claim(
        AudioPlaybackOwner.recitations,
      );
      if (!stillActive || intent != _playIntent || player.playing) {
        notifyListeners();
        return;
      }
      if (player.processingState == ProcessingState.completed ||
          !_currentSourceReady) {
        await _start(current!, verse: currentVerse);
      } else {
        await player.play();
      }
    }
    notifyListeners();
  }

  Future<void> seekBy(int seconds) async {
    _verseSyncHold = null;
    _verseSyncHoldUntil = null;
    final target = player.position + Duration(seconds: seconds);
    await player.seek(target < Duration.zero ? Duration.zero : target);
    _pushMediaNotification();
  }

  Future<void> seekTo(Duration position) async {
    _verseSyncHold = null;
    _verseSyncHoldUntil = null;
    await player.seek(position);
    _pushMediaNotification();
  }

  /// السابق/التالي: آية بآية داخل السورة ثم عنصر الطابور،
  /// وسورة كاملة تنتقل لعنصر الطابور المجاور.
  Future<void> step(int delta) async {
    _playIntent++;
    if (radioCurrent != null) {
      final nextIndex = radioQueueIndex + delta;
      if (nextIndex < 0 || nextIndex >= radioQueue.length) return;
      await playRadio(radioQueue[nextIndex], inQueue: radioQueue);
      return;
    }
    final item = current;
    if (item == null) return;
    final ayahMode = _usesAyahMode(item);
    if (ayahMode && _playlistVerses.isNotEmpty) {
      if (delta > 0) {
        await player.seekToNext();
      } else {
        await player.seekToPrevious();
      }
      return;
    }
    if (ayahMode) {
      final nextVerse = currentVerse + delta;
      if (nextVerse >= 1 && nextVerse <= quran.getVerseCount(item.surah)) {
        _rangeAnchor = (item.surah, nextVerse);
        _resetRepeats();
        await _start(item, verse: nextVerse);
        return;
      }
    }
    if (!ayahMode && _surahTimings.isNotEmpty) {
      final targetVerse = currentVerse + delta;
      if (targetVerse >= 1 && targetVerse <= quran.getVerseCount(item.surah)) {
        for (final timing in _surahTimings) {
          if (timing.verse == targetVerse) {
            _verseSyncHold = targetVerse;
            _verseSyncHoldUntil = DateTime.now().add(
              const Duration(seconds: 10),
            );
            currentVerse = targetVerse;
            await player.seek(Duration(milliseconds: timing.startMs));
            notifyListeners();
            _pushMediaNotification();
            return;
          }
        }
      }
    }
    var nextIndex = queueIndex + delta;
    if (shuffle && queue.length > 1 && delta > 0) {
      nextIndex =
          (queueIndex + 1 + (DateTime.now().millisecond % (queue.length - 1))) %
          queue.length;
    }
    if (nextIndex < 0 || nextIndex >= queue.length) return;
    queueIndex = nextIndex;
    _rangeAnchor = (queue[queueIndex].surah, 1);
    _resetRepeats();
    await _start(queue[queueIndex]);
  }

  Future<void> _onCompleted() async {
    if (radioCurrent != null) {
      if (catalogRepeat == CatalogRepeatMode.one) {
        await playRadio(radioCurrent!, inQueue: radioQueue);
      } else if (catalogRepeat == CatalogRepeatMode.all &&
          radioQueue.isNotEmpty) {
        final next = (radioQueueIndex + 1) % radioQueue.length;
        await playRadio(radioQueue[next], inQueue: radioQueue);
      }
      return;
    }
    if (_handlingComplete || current == null) return;
    _handlingComplete = true;
    final gen = _gen;
    try {
      // AUD-07: اكتمال معلّق وصل بعد إزاحة التلاوة بمشغّل
      // أحدث لا يرجع بآية/سورة تالية فوقه؛ الاستمرار يرث
      // مطالبة التلاوة وحدها.
      final activeOwner = AudioPlaybackCoordinator.instance.activeOwner;
      if (activeOwner != null &&
          activeOwner != AudioPlaybackOwner.recitations) {
        return;
      }
      final item = current!;
      final ayahMode = _usesAyahMode(item);
      if (settings.repeat == QuranAudioRepeat.ayah &&
          ayahMode &&
          (settings.repeatAyahTimes == 0 || _repeatsLeft > 0)) {
        if (_repeatsLeft > 0) _repeatsLeft--;
        await _start(item, verse: currentVerse);
        return;
      }
      if (ayahMode && _playlistVerses.isNotEmpty) {
        // القائمة المتتابعة أتمّت النطاق كله بلا فجوات؛
        // الباقي تكرار السورة أو عنصر الطابور التالي.
        _playlistVerses = const [];
        if (settings.range != QuranAudioRange.surah &&
            settings.repeat != QuranAudioRepeat.surah) {
          await _saveResumeNow();
          notifyListeners();
          return;
        }
      } else if (ayahMode) {
        final anchor = _rangeAnchor ?? (item.surah, currentVerse);
        final next = quranAudioNextInRange(
          range: settings.range,
          anchorSurah: anchor.$1,
          anchorVerse: anchor.$2,
          surah: item.surah,
          verse: currentVerse,
        );
        if (next != null) {
          if (settings.pauseBetweenAyahs) {
            await Future<void>.delayed(
              Duration(seconds: settings.pauseSeconds),
            );
            // إيقاف صريح أو بدء آخر أو مؤقّت نوم أثناء الوقفة
            // يبطل الجيل: لا تبدأ الآية التالية فوق قصد أحدث.
            if (gen != _gen || current != item) return;
          }
          _resetRepeats();
          final nextItem = next.$1 == item.surah
              ? item
              : RecitationItem(item.edition, next.$1);
          if (next.$1 != item.surah) {
            // عبور حدّ سورة داخل صفحة/جزء: العنصر الحالي يتبع
            // الآية فلا يبقى اسم السورة القديمة في المشغّل.
            final idx = queue.indexOf(nextItem);
            if (idx >= 0) queueIndex = idx;
          }
          await _start(nextItem, verse: next.$2);
          return;
        }
        // حدّ النطاق: آية/صفحة/جزء يقف عند حدّه، أما نطاق
        // السورة فقد أتمّ عنصر الطابور فينتقل للتالي أدناه،
        // وتكرار السورة يعالج قبل الطابور.
        if (settings.range != QuranAudioRange.surah &&
            settings.repeat != QuranAudioRepeat.surah) {
          await _saveResumeNow();
          notifyListeners();
          return;
        }
      }
      if (catalogRepeat == CatalogRepeatMode.one) {
        await _start(item, verse: currentVerse);
        return;
      }
      if (catalogRepeat == CatalogRepeatMode.all && queue.isNotEmpty) {
        final nextIndex = (queueIndex + 1) % queue.length;
        queueIndex = nextIndex;
        await _start(queue[nextIndex]);
        return;
      }
      if (settings.repeat == QuranAudioRepeat.surah) {
        await _start(item);
        return;
      }
      if (queueIndex + 1 < queue.length || shuffle) {
        await step(1);
        return;
      }
      await _saveResumeNow();
      notifyListeners();
    } finally {
      _handlingComplete = false;
    }
  }

  void _saveResumeThrottled() {
    final now = DateTime.now();
    if (now.difference(_lastResumeSave) >= const Duration(seconds: 5)) {
      _lastResumeSave = now;
      unawaited(_saveResumeNow());
    }
    // تصحيح تقدم إشعار الجهاز دوريًا؛ بينهما يستكمل النظام
    // الموضع بسرعة التشغيل المعلنة في PlaybackState.
    if (player.playing &&
        now.difference(_lastMediaPush) >= const Duration(seconds: 15)) {
      _pushMediaNotification();
    }
  }

  // ---- جلسة وسائط الجهاز (إشعار/قفل/سماعة) ----

  void _pushMediaNotification() {
    final radio = radioCurrent;
    if (radio != null) {
      if (player.playing) {
        _hub.claimMedia('recitations');
      } else if (_hub.mediaOwner != 'recitations') {
        return;
      }
      _lastMediaPush = DateTime.now();
      // إشعار الوسائط بلغة الواجهة كفرع التلاوة أسفله، لا عربيًا دائمًا.
      final ar = LocaleController.instance.locale.value.languageCode == 'ar';
      _hub.invoke<bool>('updateMediaNotification', <String, dynamic>{
        'title': ar ? radio.title : radio.titleEn ?? radio.title,
        'subtitle': ar ? '${radio.performer} · بث مباشر' : 'Live radio',
        'artist': ar ? radio.performer : radio.performerEn ?? 'Live radio',
        'album': ar ? radio.source : radio.titleEn ?? radio.source,
        'path': '',
        'uri': '',
        'artAsset': radio.artworkAsset ?? '',
        'isPlaying': player.playing,
        'durationMs': (player.duration ?? Duration.zero).inMilliseconds,
        'positionMs': player.position.inMilliseconds,
        'speed': settings.speed,
      });
      return;
    }
    final item = current;
    if (item == null) return;
    if (player.playing) {
      _hub.claimMedia('recitations');
    } else if (_hub.mediaOwner != 'recitations') {
      return;
    }
    _lastMediaPush = DateTime.now();
    final locale = LocaleController.instance.locale.value;
    final ar = locale.languageCode == 'ar';
    final l10n = lookupAppLocalizations(locale);
    final surah = ar
        ? quran.getSurahNameArabic(item.surah)
        : quran.getSurahName(item.surah);
    final reciter = ar ? item.reciter.nameAr : item.reciter.nameEn;
    final total = quran.getVerseCount(item.surah);
    // AUD-26: بوضع آية بآية مدة/موضع الإشعار لملف الآية الواحدة،
    // فبلا إفصاح يُقرأ شريط التقدّم تقدّمًا للسورة كلها وهو ليس كذلك.
    final ayahMode = _usesAyahMode(item);
    _hub.invoke<bool>('updateMediaNotification', <String, dynamic>{
      'title': surah,
      'subtitle': ayahMode
          ? '$reciter · ${l10n.recitationsNotificationAyahProgress} · '
                '${l10n.recitationsVerseOf('$currentVerse', '$total')}'
          : '$reciter · ${l10n.recitationsVerseOf('$currentVerse', '$total')}',
      'artist': reciter,
      'album': '${l10n.recitationsBrand} · ${l10n.recitationsTitle}',
      'path': '',
      'uri': '',
      'artAsset': item.reciter.photoAsset ?? '',
      'isPlaying': player.playing,
      'durationMs': (player.duration ?? Duration.zero).inMilliseconds,
      'positionMs': player.position.inMilliseconds,
      'speed': settings.speed,
    });
  }

  void _onMediaAction(Map<String, dynamic> m) {
    if (!recitationsHandleMediaAction(_hub.mediaOwner)) return;
    switch (m['action']?.toString() ?? '') {
      case 'play_pause':
        unawaited(togglePlay());
      case 'play':
        if (!player.playing) {
          // تشغيل صريح من القفل/السماعة يلغي الانتظار ويشغّل،
          // لا يُقرأ ضغطة إلغاء استئناف.
          _cancelPendingResume();
          unawaited(togglePlay());
        }
      case 'pause':
        if (player.playing) {
          unawaited(togglePlay());
        } else if (_pausedForAdhan || _resumeAfterInterruption) {
          // إيقاف صريح أثناء الانتظار يلغي الاستئناف وحده.
          _cancelPendingResume();
          _pushMediaNotification();
          notifyListeners();
        }
      case 'stop':
        unawaited(stopMediaSession());
      case 'next':
        unawaited(step(1));
      case 'prev':
        unawaited(step(-1));
      case 'rewind':
        unawaited(seekBy(-10));
      case 'fastForward':
        unawaited(seekBy(10));
      case 'seekTo':
        unawaited(
          seekTo(
            Duration(milliseconds: (m['positionMs'] as num?)?.toInt() ?? 0),
          ),
        );
    }
  }

  /// إيقاف من السماعة/القفل: حفظ الموضع وإخفاء الإشعار
  /// وتحرير الجلسة، والاستكمال يبقى في القسم.
  Future<void> stopMediaSession() async {
    _cancelPendingResume();
    // إبطال بدء أو وقفة آيات معلّقة فلا يرجع الصوت بعد الإيقاف.
    _gen++;
    _playIntent++;
    loadingSource = false;
    _setProtectedPlayback(const []);
    await player.pause();
    await _saveResumeNow();
    // بفحص مالك وتحريره: لا يقتل إشعار موسيقى جارية.
    await _hub.hideMediaNotification('recitations');
    notifyListeners();
  }

  // ---- الأذان أثناء التلاوة ----

  // ---- انقطاع الصوت بيد المتحكم (AUD-12) ----

  /// ربط انقطاع جلسة الصوت وفصل السماعة مرة واحدة: المشغّل
  /// لا يعالجهما وحده، فالاستئناف المعلّق هنا وحده ويُلغى
  /// بضغطة المستخدم فعلًا.
  Future<void> _hookAudioSession() async {
    if (_interruptionSub != null || _audioSessionHooking) return;
    _audioSessionHooking = true;
    try {
      final session = await AudioSession.instance;
      _interruptionSub ??= session.interruptionEventStream.listen(
        (event) => unawaited(_onInterruption(event)),
      );
      _noisySub ??= session.becomingNoisyEventStream.listen(
        (_) => unawaited(_onBecomingNoisy()),
      );
    } catch (e) {
      // غياب الجلسة (اختبار/منصة أخرى): مسح الأذان يبقى
      // مالك استئناف الأذان، ولا استئناف وهمي يُخترع.
      ErrorLog.instance.record(
        'recitations: audio session unavailable',
        StackTrace.current,
        kind: 'recitations',
        where: 'recitations:audio-session',
        errorType: '${e.runtimeType}',
      );
    } finally {
      _audioSessionHooking = false;
    }
  }

  /// إلغاء كل استئناف معلّق (أذان وانقطاع معًا): نقطة واحدة
  /// تمر بها ضغطة المستخدم وإيقاف القفل والمؤقّت والموسيقى،
  /// فلا يبقى مالك ثانٍ يستأنف بعد قصد الإيقاف.
  void _cancelPendingResume() {
    _pausedForAdhan = false;
    _resumeAfterInterruption = false;
    // إبطال استئناف انقطاع ينتظر فحص حالة الأذان الآن.
    _resumeGen++;
    _syncAdhanWatch();
  }

  Future<void> _onInterruption(AudioInterruptionEvent event) async {
    final kind = switch (event.type) {
      AudioInterruptionType.pause => RecitationInterruptionKind.pause,
      AudioInterruptionType.duck => RecitationInterruptionKind.duck,
      AudioInterruptionType.unknown => RecitationInterruptionKind.unknown,
    };
    final decision = recitationInterruptionDecision(
      begin: event.begin,
      kind: kind,
      playing: player.playing,
      pausedForAdhan: _pausedForAdhan,
      resumePending: _resumeAfterInterruption,
    );
    switch (decision) {
      case RecitationInterruptionDecision.none:
        return;
      case RecitationInterruptionDecision.cancelPending:
        _resumeAfterInterruption = false;
        notifyListeners();
      case RecitationInterruptionDecision.pauseNoResume:
        _cancelPendingResume();
        if (player.playing) {
          await player.pause();
          await _saveResumeNow();
        }
        _pushMediaNotification();
        notifyListeners();
      case RecitationInterruptionDecision.pauseAndResumeLater:
        _resumeAfterInterruption = true;
        if (player.playing) {
          await player.pause();
          await _saveResumeNow();
        }
        _pushMediaNotification();
        notifyListeners();
      case RecitationInterruptionDecision.handToAdhanPoll:
        _resumeAfterInterruption = false;
        notifyListeners();
        _syncAdhanWatch();
        unawaited(_checkAdhan());
      case RecitationInterruptionDecision.resume:
        _resumeAfterInterruption = false;
        if (!hasCurrent || _hub.mediaOwner != 'recitations') {
          notifyListeners();
          return;
        }
        final resumeGen = _resumeGen;
        // عودة التركيز والأذان ما زال نشطًا (كُتم ثم عاد
        // تركيزه قبله): الاستئناف ينتقل لمسح الأذان فلا
        // تخرج التلاوة فوق الأذان.
        if (await _adhanActive() == true) {
          if (resumeGen != _resumeGen) return;
          _pausedForAdhan = true;
          _syncAdhanWatch();
          _pushMediaNotification();
          notifyListeners();
          return;
        }
        if (resumeGen != _resumeGen || player.playing) return;
        // AUD-07: استئناف الانقطاع مطالبة؛ إزاحة أثناءها
        // تلغي المعلّق (resumeGen) فلا تشغيل فوق الأحدث.
        await AudioPlaybackCoordinator.instance.claim(
          AudioPlaybackOwner.recitations,
        );
        if (resumeGen != _resumeGen || player.playing) return;
        await player.play();
        _pushMediaNotification();
        notifyListeners();
        _syncAdhanWatch();
    }
  }

  /// فصل السماعة: إيقاف بلا استئناف وحده على مكبّر الصوت،
  /// ويلغي أي استئناف معلّق كما كان الافتراضي يوقف فقط.
  Future<void> _onBecomingNoisy() async {
    if (!player.playing && !_pausedForAdhan && !_resumeAfterInterruption) {
      return;
    }
    _cancelPendingResume();
    if (player.playing) {
      await player.pause();
      await _saveResumeNow();
    }
    _pushMediaNotification();
    notifyListeners();
  }

  void _syncAdhanWatch() {
    final shouldWatch = player.playing || _pausedForAdhan;
    if (shouldWatch && _adhanTimer == null) {
      _adhanTimer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => unawaited(_checkAdhan()),
      );
      unawaited(_checkAdhan());
    } else if (!shouldWatch) {
      _adhanTimer?.cancel();
      _adhanTimer = null;
    }
  }

  /// حالة الأذان من الأصلي، و`null` عند غياب القناة فلا
  /// إيقاف ولا استكمال وهمي.
  Future<bool?> _adhanActive() async {
    try {
      final state = await _adhanChannel.invokeMapMethod<String, dynamic>(
        'state',
      );
      return state?['active'] == true;
    } catch (e) {
      ErrorLog.instance.record(
        'recitations: adhan state unavailable',
        StackTrace.current,
        kind: 'recitations',
        where: 'recitations:adhan-state',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }

  Future<void> _checkAdhan() async {
    final active = await _adhanActive();
    if (active == null) return;
    switch (adhanPauseDecision(
      adhanActive: active,
      playing: player.playing,
      pausedForAdhan: _pausedForAdhan,
    )) {
      case AdhanPauseDecision.pause:
        _pausedForAdhan = true;
        await player.pause();
        await _saveResumeNow();
        _pushMediaNotification();
        notifyListeners();
      case AdhanPauseDecision.resume:
        // انقطاع جارٍ فوق انتظار الأذان (مكالمة): الاستئناف
        // يبقى معلّقًا حتى ينتهي الانقطاع فيسلّم للمسح.
        if (_resumeAfterInterruption) return;
        _pausedForAdhan = false;
        if (hasCurrent && _hub.mediaOwner == 'recitations') {
          // AUD-07: استئناف الأذان مطالبة؛ إزاحة أثناء
          // الانتظار كانت ستلغي المعلّق أصلًا فلا نصل هنا،
          // وإزاحة أثناء المطالبة تمنع التشغيل فوق الأحدث.
          final stillActive = await AudioPlaybackCoordinator.instance.claim(
            AudioPlaybackOwner.recitations,
          );
          if (stillActive && !player.playing) {
            await player.play();
            _pushMediaNotification();
          }
        }
        notifyListeners();
        _syncAdhanWatch();
      case AdhanPauseDecision.none:
        if (!active &&
            (_pausedForAdhan || _resumeAfterInterruption) &&
            player.playing) {
          // المستخدم شغّل بنفسه أثناء الأذان: لا استكمال مكرر.
          _cancelPendingResume();
        }
    }
  }

  Future<void> _saveResumeNow() async {
    final item = current;
    if (item == null) return;
    final ayahMode = _usesAyahMode(item);
    resume = RecitationResume(
      item: item,
      verse: currentVerse,
      positionSeconds: ayahMode ? 0 : player.position.inSeconds,
      ayahMode: ayahMode,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kResume,
        jsonEncode({
          'item': item.key,
          'verse': currentVerse,
          'pos': resume!.positionSeconds,
          'ayah': ayahMode,
        }),
      );
    } catch (e) {
      ErrorLog.instance.record(
        'recitations: resume save failed',
        StackTrace.current,
        kind: 'quran',
        where: 'recitations:resume-save',
        errorType: '${e.runtimeType}',
      );
    }
  }

  // ---- التنزيلات فوق مخزن المصحف نفسه ----

  Future<bool> isDownloaded(RecitationItem item) async {
    if (item.reciter.hasFullSurahFile) {
      return QuranAudioStore.isDownloaded(item.surah, edition: item.edition);
    }
    final cached = await QuranAudioStore.cachedAyahsOfSurah(
      item.surah,
      edition: item.edition,
    );
    return cached.length >= quran.getVerseCount(item.surah);
  }

  Future<void> download(
    RecitationItem item, {
    void Function(double fraction)? onProgress,
  }) {
    final existing = _downloadsInFlight[item.key];
    if (existing != null) return existing;

    final completer = Completer<void>();
    _downloadsInFlight[item.key] = completer.future;
    _downloadItem(item, onProgress: onProgress).then(
      (_) {
        _downloadsInFlight.remove(item.key);
        completer.complete();
      },
      onError: (Object error, StackTrace stackTrace) {
        _downloadsInFlight.remove(item.key);
        completer.completeError(error, stackTrace);
      },
    );
    return completer.future;
  }

  Future<void> _downloadItem(
    RecitationItem item, {
    void Function(double fraction)? onProgress,
  }) async {
    while (_cacheMutationPending) {
      await _cacheMutationDone!.future;
    }
    _activeDownloads++;
    try {
      if (isCatalogSessionEdition(item.edition) &&
          !kAllQuranReciters.any((r) => r.edition == item.edition)) {
        await _downloadCatalogSession(item, onProgress: onProgress);
      } else if (item.reciter.hasFullSurahFile) {
        await QuranAudioStore.downloadSurah(
          item.surah,
          edition: item.edition,
          onProgress: (received, total) =>
              onProgress?.call(total > 0 ? received / total : 0),
        );
      } else {
        final total = quran.getVerseCount(item.surah);
        final cached = await QuranAudioStore.cachedAyahsOfSurah(
          item.surah,
          edition: item.edition,
        );
        var done = cached.length;
        onProgress?.call(total == 0 ? 1 : done / total);
        for (var verse = 1; verse <= total; verse++) {
          final global = quranGlobalAyahNumber(item.surah, verse);
          if (cached.contains(global)) continue;
          await QuranAudioStore.downloadAyah(global, edition: item.edition);
          done++;
          onProgress?.call(done / total);
        }
      }
      _downloadRevision++;
      notifyListeners();
    } finally {
      _activeDownloads--;
      if (_activeDownloads == 0) {
        final idle = _downloadsIdle;
        _downloadsIdle = null;
        if (idle != null && !idle.isCompleted) idle.complete();
      }
    }
  }

  /// تنزيل سورة جلسة كتالوج لا يعرفها مخزن المصحف (مرتل
  /// المنشاوي): نفس قواعد المخزن — ملف مؤقت، اكتمال الحجم
  /// المعلن، حد أدنى، ترويسة MP3، ثم إعادة تسمية وسقف كاش.
  Future<void> _downloadCatalogSession(
    RecitationItem item, {
    void Function(double fraction)? onProgress,
  }) async {
    final file = await QuranAudioStore.fileForSurah(
      item.surah,
      edition: item.edition,
    );
    final part = File('${file.path}.part');
    QuranAudioStore.protect(file);
    QuranAudioStore.protect(part);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      Object? lastError;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          final req = await client
              .getUrl(Uri.parse(recitationSurahAudioUrl(item)))
              .timeout(const Duration(seconds: 20));
          final res = await req.close().timeout(const Duration(seconds: 30));
          if (res.statusCode != 200) {
            lastError = QuranAudioException('http_${res.statusCode}');
            await res.drain<void>();
            continue;
          }
          final total = res.contentLength > 0 ? res.contentLength : 0;
          final sink = part.openWrite();
          var received = 0;
          try {
            await for (final chunk in res.timeout(
              const Duration(seconds: 40),
            )) {
              received += chunk.length;
              if (received > kQuranSurahAudioMaxBytes) {
                throw const QuranAudioException('too_large');
              }
              sink.add(chunk);
              onProgress?.call(total > 0 ? received / total : 0);
            }
          } finally {
            await sink.close();
          }
          if (total > 0 && received != total) {
            throw const QuranAudioException('truncated');
          }
          if (received < kQuranAudioMinValidBytes) {
            throw const QuranAudioException('short_body');
          }
          final raf = await part.open();
          final head = await raf.read(3);
          await raf.close();
          final isMp3 =
              head.length >= 3 &&
              ((head[0] == 0x49 && head[1] == 0x44 && head[2] == 0x33) ||
                  (head[0] == 0xFF && (head[1] & 0xE0) == 0xE0));
          if (!isMp3) throw const QuranAudioException('invalid_mp3');
          if (await file.exists()) await file.delete();
          await part.rename(file.path);
          try {
            await QuranAudioStore.enforceCacheLimit(keepPaths: {file.path});
          } catch (e) {
            ErrorLog.instance.record(
              'recitations: cache enforce after session download failed',
              StackTrace.current,
              kind: 'quran',
              where: 'recitations:cache-enforce',
              errorType: '${e.runtimeType}',
            );
          }
          return;
        } catch (e) {
          lastError = e;
          try {
            if (await part.exists()) await part.delete();
          } on FileSystemException {
            // تنظيف لاحق؛ خطأ التنزيل الأصلي أهم.
          }
        }
      }
      throw lastError is QuranAudioException
          ? lastError
          : const QuranAudioException('download_failed');
    } finally {
      QuranAudioStore.unprotect(file);
      QuranAudioStore.unprotect(part);
      client.close(force: true);
    }
  }

  Future<void> deleteDownload(RecitationItem item) async {
    await _beginCacheMutation();
    try {
      await QuranAudioStore.deleteSurah(item.surah, edition: item.edition);
      await QuranAudioStore.deleteAyahsOfSurah(
        item.surah,
        edition: item.edition,
      );
      _downloadRevision++;
      notifyListeners();
    } finally {
      _endCacheMutation();
    }
  }

  Future<void> deleteAllDownloads() async {
    await _beginCacheMutation();
    try {
      await QuranAudioStore.deleteAll();
      _downloadRevision++;
      notifyListeners();
    } finally {
      _endCacheMutation();
    }
  }

  Future<void> _beginCacheMutation() async {
    while (_cacheMutationPending) {
      await _cacheMutationDone!.future;
    }
    _cacheMutationPending = true;
    _cacheMutationDone = Completer<void>();
    if (_activeDownloads > 0) {
      _downloadsIdle = Completer<void>();
      await _downloadsIdle!.future;
    }
  }

  void _endCacheMutation() {
    _cacheMutationPending = false;
    final done = _cacheMutationDone;
    _cacheMutationDone = null;
    if (done != null && !done.isCompleted) done.complete();
  }

  Future<List<RecitationItem>> downloadedItems() async {
    final out = <RecitationItem>[];
    try {
      return await _downloadedItems();
    } catch (e) {
      // مسار المستندات غير متاح (اختبار/منصة): لا تنزيلات
      // معروضة بدل انهيار القسم كله.
      ErrorLog.instance.record(
        'recitations: downloaded items unavailable',
        StackTrace.current,
        kind: 'quran',
        where: 'recitations:downloaded-items',
        errorType: '${e.runtimeType}',
      );
      return out;
    }
  }

  Future<List<RecitationItem>> _downloadedItems() async {
    final out = <RecitationItem>[];
    for (final reciter in kAllQuranReciters) {
      final surahs = await QuranAudioStore.downloadedSurahs(
        edition: reciter.edition,
      );
      out.addAll(surahs.map((s) => RecitationItem(reciter.edition, s)));
      if (!reciter.hasFullSurahFile) {
        for (var s = 1; s <= 114; s++) {
          final cached = await QuranAudioStore.cachedAyahsOfSurah(
            s,
            edition: reciter.edition,
          );
          if (cached.length >= quran.getVerseCount(s)) {
            out.add(RecitationItem(reciter.edition, s));
          }
        }
      }
    }
    for (final session in kMajlisSessions) {
      if (kAllQuranReciters.any((r) => r.edition == session.edition)) {
        continue;
      }
      final surahs = await QuranAudioStore.downloadedSurahs(
        edition: session.edition,
      );
      out.addAll(surahs.map((s) => RecitationItem(session.edition, s)));
    }
    out.sort((a, b) => a.surah.compareTo(b.surah));
    return out;
  }

  Future<int> totalDownloadBytes() => QuranAudioStore.totalBytes();

  /// ملف محلي موجود؟ لعرض حالة صادقة بلا ادعاء.
  Future<bool> hasLocalFile(RecitationItem item) async {
    final File file = await QuranAudioStore.fileForSurah(
      item.surah,
      edition: item.edition,
    );
    return file.exists();
  }
}
