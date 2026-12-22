import 'dart:convert';
import 'dart:math' as math;

import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';

/// إحصاء الاستماع: منطق نقي (بلا مشغّل ولا تخزين) حتى يُختبر وحده.
///
/// تعريف «استماعة» صادق: لا تُحسب لحظة بدء المقطع كما كان يحدث —
/// تخطّي المقطع بعد ثانية كان يرفع عدّاده ويدخله «آخر ما استمعت
/// إليه». تُحسب مرة واحدة في الجلسة بعد استماع فعلي متراكم يبلغ
/// [playCountThresholdSeconds]: ٣٠ ثانية، أو نصف مدة المقطع إن كان
/// أقصر من دقيقة (مقطع ٢٠ ثانية يُحسب بعد ١٠). التقديم بالبحث
/// (seek) لا يضيف للتراكم، والإيقاف المؤقت يجمّده، وإعادة المقطع
/// (تكرار واحد/إعادة تشغيل بعد انتهائه) جلسة جديدة تُحسب من جديد.
/// وقت الاستماع نفسه يتراكم دائمًا بما سُمع فعلًا، حتى لو لم تبلغ
/// الجلسة عتبة العدّ — فالإجمالي لا يكذب في الاتجاهين.

/// مفتاح التخزين: خريطة JSON من معرّف المقطع إلى
/// `{s: ثواني استماع متراكمة, last: آخر استماعة محسوبة (epoch ms)}`.
/// عدد المرات يبقى في مفتاحه القديم `audio_play_counts` وترتيب
/// الحديثة في `audio_recent_ids` حتى لا نكرّر مصدر الحقيقة.
const String listeningStatsPrefsKey = 'audio_listening_stats_v1';

/// عتبة احتساب الاستماعة بالثواني لمقطع مدته [durationSeconds]
/// (٠ = مدة غير معروفة، كالتسجيلات الداخلية).
double playCountThresholdSeconds(int durationSeconds) {
  if (durationSeconds <= 0) return 30;
  return math.min(30.0, durationSeconds / 2);
}

/// إحصاء مقطع واحد المتراكم عبر الجلسات.
class TrackListeningStat {
  final double listenedSeconds;

  /// آخر مرة بُلغت فيها عتبة العدّ (epoch ms)، أو ٠ إن لم تُبلغ قط.
  final int lastPlayedMs;

  const TrackListeningStat({this.listenedSeconds = 0, this.lastPlayedMs = 0});

  TrackListeningStat copyWith({double? listenedSeconds, int? lastPlayedMs}) =>
      TrackListeningStat(
        listenedSeconds: listenedSeconds ?? this.listenedSeconds,
        lastPlayedMs: lastPlayedMs ?? this.lastPlayedMs,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    // خانة عشرية واحدة تكفي وتُبقي الملف صغيرًا.
    's': (listenedSeconds * 10).round() / 10,
    'last': lastPlayedMs,
  };
}

double _nonNegativeDouble(Object? v) {
  if (v is num && v.isFinite && v > 0) return v.toDouble();
  return 0;
}

int _nonNegativeInt(Object? v) {
  if (v is num && v.isFinite && v > 0) return v.toInt();
  return 0;
}

/// فكّ إحصاءات مخزّنة بتسامح كامل: أي JSON مشوّه (نص ليس خريطة،
/// قيم بأنواع خاطئة، أعداد سالبة/لا نهائية) يُتخطّى مدخله ولا
/// يُسقط قسم الموسيقى — القيمة المشوّهة كانت توقّع التهيئة كلها
/// لأن الفكّ كان يرمي عند أول قيمة ليست رقمًا.
Map<String, TrackListeningStat> decodeListeningStats(String? raw) {
  if (raw == null || raw.isEmpty) return <String, TrackListeningStat>{};
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'music:listening-stats-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'music: listening stats JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:listening-stats-decode',
      errorType: '${e.runtimeType}',
    );
    return <String, TrackListeningStat>{};
  }
  if (decoded is! Map) return <String, TrackListeningStat>{};
  final out = <String, TrackListeningStat>{};
  for (final e in decoded.entries) {
    final id = '${e.key}';
    final v = e.value;
    if (id.isEmpty || v is! Map) continue;
    final stat = TrackListeningStat(
      listenedSeconds: _nonNegativeDouble(v['s']),
      lastPlayedMs: _nonNegativeInt(v['last']),
    );
    if (stat.listenedSeconds > 0 || stat.lastPlayedMs > 0) out[id] = stat;
  }
  return out;
}

String encodeListeningStats(Map<String, TrackListeningStat> stats) =>
    jsonEncode(<String, dynamic>{
      for (final e in stats.entries) e.key: e.value.toJson(),
    });

/// فكّ عدّادات التشغيل القديمة بنفس التسامح: مدخل مشوّه يُتخطّى
/// وباقي العدّادات تبقى، بدل سقوط التهيئة كلها.
Map<String, int> decodePlayCounts(String? raw) {
  if (raw == null || raw.isEmpty) return <String, int>{};
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'music:listening-counts-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'music: listening counts JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:listening-counts-decode',
      errorType: '${e.runtimeType}',
    );
    return <String, int>{};
  }
  if (decoded is! Map) return <String, int>{};
  final out = <String, int>{};
  for (final e in decoded.entries) {
    final id = '${e.key}';
    final n = _nonNegativeInt(e.value);
    if (id.isNotEmpty && n > 0) out[id] = n;
  }
  return out;
}

/// متتبّع جلسة تشغيل واحدة لمقطع واحد.
///
/// يُغذّى بمواضع المشغّل المتتابعة: الفرق الموجب الصغير بين
/// موضعين أثناء التشغيل هو ما سُمع فعلًا (بسرعة التشغيل الحالية،
/// فـ٢× يستهلك ثانيتين من المقطع في ثانية). القفزات الكبيرة بحثٌ
/// لا استماع فتُستبعد، والرجوع للخلف كذلك، وأثناء الإيقاف لا
/// يتراكم شيء. أقصى فرق مقبول بين نبضتين [maxTickDeltaSeconds]
/// يغطّي أعلى سرعة تشغيل مع هامش لتأخر النبضات.
class PlaySessionTracker {
  static const double maxTickDeltaSeconds = 3;

  String? _trackId;
  int _durationSeconds = 0;
  double _accumulatedSeconds = 0;
  double _drainedSeconds = 0;
  double? _lastPositionSeconds;
  bool _counted = false;

  String? get trackId => _trackId;
  double get accumulatedSeconds => _accumulatedSeconds;
  bool get counted => _counted;
  bool get active => _trackId != null;

  /// بدء جلسة جديدة (مقطع جديد أو إعادة نفس المقطع). يرجع تراكم
  /// الجلسة السابقة غير المُفرَّغ بعد حتى لا يضيع وقت سُمع فعلًا.
  ({String id, double seconds})? begin(String trackId, int durationSeconds) {
    final leftover = end();
    _trackId = trackId;
    _durationSeconds = durationSeconds;
    _accumulatedSeconds = 0;
    _drainedSeconds = 0;
    _lastPositionSeconds = null;
    _counted = false;
    return leftover;
  }

  /// إنهاء الجلسة: يرجع ما تراكم فيها ليُضاف لإجمالي المقطع.
  ({String id, double seconds})? end() {
    final id = _trackId;
    final seconds = _accumulatedSeconds - _drainedSeconds;
    _trackId = null;
    _accumulatedSeconds = 0;
    _drainedSeconds = 0;
    _lastPositionSeconds = null;
    _counted = false;
    if (id == null || seconds <= 0) return null;
    return (id: id, seconds: seconds);
  }

  /// تفريغ ما تراكم حتى الآن دون إنهاء الجلسة أو فقدان حالة
  /// «حُسبت» (عند الإيقاف المؤقت/الاكتمال، حتى لا يضيع وقت سُمع
  /// فعلًا لو أُغلق التطبيق بعدها، ولا تُحسب الاستماعة مرتين).
  ({String id, double seconds})? drain() {
    final id = _trackId;
    // التراكم الكلي يبقى أساس عتبة العدّ: إيقاف مؤقت عند ٢٠ ثانية
    // ثم استكمال ١٠ يكمل الاستماعة، لا يبدأ عدّها من الصفر.
    final seconds = _accumulatedSeconds - _drainedSeconds;
    if (id == null || seconds <= 0) return null;
    _drainedSeconds = _accumulatedSeconds;
    return (id: id, seconds: seconds);
  }

  /// نبضة موضع من المشغّل. ترجع true مرة واحدة فقط: لحظة بلوغ
  /// عتبة احتساب الاستماعة في هذه الجلسة.
  bool onPosition(Duration position, {required bool playing}) {
    if (_trackId == null) return false;
    final pos = position.inMilliseconds / 1000.0;
    final last = _lastPositionSeconds;
    _lastPositionSeconds = pos;
    if (!playing || last == null) return false;
    final delta = pos - last;
    if (delta <= 0 || delta > maxTickDeltaSeconds) return false;
    _accumulatedSeconds += delta;
    if (!_counted &&
        _accumulatedSeconds >= playCountThresholdSeconds(_durationSeconds)) {
      _counted = true;
      return true;
    }
    return false;
  }

  /// عند اكتمال المقطع طبيعيًا: جلسة سمعت أغلب مقطع قصير بلا أن
  /// تبلغ العتبة بسبب نبضات متباعدة تُحسب، أما من قفز لآخر ثوانٍ
  /// فتراكمه صغير ولا يُحسب — الاكتمال وحده ليس استماعًا.
  bool onCompleted() {
    if (_trackId == null || _counted) return false;
    if (_accumulatedSeconds >= playCountThresholdSeconds(_durationSeconds)) {
      _counted = true;
      return true;
    }
    return false;
  }
}

/// ملخّص إجمالي لعرض الإحصاءات.
class ListeningSummary {
  final int totalPlays;
  final double totalListenedSeconds;

  /// مقاطع لها عدّ أو وقت استماع، من مقاطع المكتبة الحالية فقط.
  final int listenedTrackCount;
  final int? lastPlayedMs;

  const ListeningSummary({
    required this.totalPlays,
    required this.totalListenedSeconds,
    required this.listenedTrackCount,
    required this.lastPlayedMs,
  });
}

/// تجميع الملخّص فوق معرّفات المكتبة الحالية فقط: إحصاء مقطع
/// حُذف من الجهاز لا يضخّم الإجماليات المعروضة.
ListeningSummary summarizeListening({
  required Iterable<String> libraryIds,
  required Map<String, int> playCounts,
  required Map<String, TrackListeningStat> stats,
}) {
  var plays = 0;
  var seconds = 0.0;
  var listened = 0;
  int? last;
  for (final id in libraryIds) {
    final p = playCounts[id] ?? 0;
    final s = stats[id];
    plays += p;
    seconds += s?.listenedSeconds ?? 0;
    if (p > 0 || (s?.listenedSeconds ?? 0) > 0) listened++;
    final l = s?.lastPlayedMs ?? 0;
    if (l > 0 && (last == null || l > last)) last = l;
  }
  return ListeningSummary(
    totalPlays: plays,
    totalListenedSeconds: seconds,
    listenedTrackCount: listened,
    lastPlayedMs: last,
  );
}

/// ترتيب الأكثر استماعًا: بالعدّ ثم بوقت الاستماع ثم بالاسم حتى
/// يكون الترتيب ثابتًا لا يرقص بين فتحتين عند التعادل.
List<String> mostPlayedIds({
  required Iterable<String> libraryIds,
  required Map<String, int> playCounts,
  required Map<String, TrackListeningStat> stats,
  required String Function(String id) titleOf,
  int limit = 10,
}) {
  final ids = libraryIds.where((id) => (playCounts[id] ?? 0) > 0).toList();
  ids.sort((a, b) {
    final byPlays = (playCounts[b] ?? 0).compareTo(playCounts[a] ?? 0);
    if (byPlays != 0) return byPlays;
    final bySeconds = (stats[b]?.listenedSeconds ?? 0).compareTo(
      stats[a]?.listenedSeconds ?? 0,
    );
    if (bySeconds != 0) return bySeconds;
    return titleOf(a).compareTo(titleOf(b));
  });
  return ids.take(limit).toList();
}
