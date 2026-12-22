import 'dart:convert';

import '../../../core/corrupt_json_quarantine.dart';
import '../../../core/error_log.dart';

/// منطق نقي لواحة التركيز: سجل الجلسات اليومي، السلاسل، وحساب المؤقت.
///
/// قبل هذه الوحدة كان المحفوظ فقط: عدّاد جلسات إجمالي، دقائق إجمالية،
/// ودقائق اليوم — بلا أي سجل يومي، فلا أسبوع ولا سلسلة ولا أفضل يوم.
/// السجل الجديد (`focus_history_v1_json`) خريطة يوم ← {دقائق، جلسات}،
/// ويبدأ من أول جلسة تُكمل بعد التحديث (مع بذر دقائق اليوم المعروفة).
/// لا يُخترع ماضٍ: الإجماليات القديمة تبقى كما هي ولا تُوزَّع على أيام.
///
/// قرار النسخة الاحتياطية: مفتاح السجل يدخل النسخة (بيانات إنجاز
/// للمستخدم مثل سجل العادات، لا أسرار ولا مسارات جهاز)، أما حالة
/// المؤقت الجاري (`focus_timer_state_v1`) فمحلية للجهاز ومستثناة —
/// موعد نهائي من جهاز/وقت آخر لا معنى له على جهاز جديد وقد يمنح
/// جلسة لم تحدث. الاستثناء في backup_prefs ومختبَر.
class FocusDay {
  final int minutes;
  final int sessions;
  const FocusDay({this.minutes = 0, this.sessions = 0});

  FocusDay plus({int minutes = 0, int sessions = 0}) => FocusDay(
    minutes: this.minutes + minutes,
    sessions: this.sessions + sessions,
  );

  Map<String, int> toJson() => {'m': minutes, 's': sessions};
}

/// مفتاح اليوم المرتب yyyy-MM-dd (نفس صيغة ThalabHubService.dayKey).
String focusDayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final _dayKeyRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

bool _isRealDayKey(String k) {
  if (!_dayKeyRe.hasMatch(k)) return false;
  final y = int.parse(k.substring(0, 4));
  final m = int.parse(k.substring(5, 7));
  final d = int.parse(k.substring(8, 10));
  final dt = DateTime(y, m, d);
  return dt.year == y && dt.month == m && dt.day == d;
}

/// فكّ السجل بأمان: أي تلف يعطي ما صلح منه، لا انهيارًا للشاشة.
/// القيم السالبة تُقصّ لصفر، والمفاتيح غير الحقيقية (2026-02-31) تُرفض.
Map<String, FocusDay> decodeFocusHistory(String? raw) {
  if (raw == null || raw.isEmpty) return {};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return {};
    final out = <String, FocusDay>{};
    for (final e in decoded.entries) {
      final k = '${e.key}';
      if (!_isRealDayKey(k) || e.value is! Map) continue;
      final v = e.value as Map;
      final m = (v['m'] as num?)?.toInt() ?? 0;
      final s = (v['s'] as num?)?.toInt() ?? 0;
      out[k] = FocusDay(minutes: m < 0 ? 0 : m, sessions: s < 0 ? 0 : s);
    }
    return out;
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'focus:stats-decode', raw: raw);
    ErrorLog.instance.record(
      'focus: stats JSON unreadable',
      StackTrace.current,
      kind: 'focus',
      where: 'focus:stats-decode',
      errorType: '${e.runtimeType}',
    );
    return {};
  }
}

String encodeFocusHistory(Map<String, FocusDay> history) =>
    jsonEncode(history.map((k, v) => MapEntry(k, v.toJson())));

/// أقصى عمر للسجل: سنة ويوم. الأقدم يُحذف عند كل تسجيل حتى لا ينمو
/// المفتاح بلا حد (الإجماليات العامة محفوظة في مفاتيحها المنفصلة).
const int focusHistoryMaxDays = 366;

/// تسجيل جلسة في يومها الفعلي وإرجاع خريطة جديدة مقصوصة.
/// التاريخ يُبنى بمكوّنات تقويمية (لا Duration) فلا ينحرف مع DST.
Map<String, FocusDay> recordFocusSession(
  Map<String, FocusDay> history, {
  required DateTime at,
  required int minutes,
  int sessions = 1,
}) {
  final out = Map<String, FocusDay>.from(history);
  final key = focusDayKey(at);
  out[key] = (out[key] ?? const FocusDay()).plus(
    minutes: minutes < 0 ? 0 : minutes,
    sessions: sessions < 0 ? 0 : sessions,
  );
  final cutoff = focusDayKey(
    DateTime(at.year, at.month, at.day - focusHistoryMaxDays),
  );
  out.removeWhere((k, _) => k.compareTo(cutoff) < 0);
  return out;
}

/// آخر [days] يوم تنتهي اليوم (آخر عنصر = اليوم)، بأيام تقويمية
/// آمنة من DST: DateTime(y, m, d-i) يطبّع الشهر/السنة ولا يقفز ساعة.
List<MapEntry<DateTime, FocusDay>> focusLastDays(
  Map<String, FocusDay> history,
  DateTime today,
  int days,
) {
  return [
    for (var i = days - 1; i >= 0; i--)
      () {
        final d = DateTime(today.year, today.month, today.day - i);
        return MapEntry(d, history[focusDayKey(d)] ?? const FocusDay());
      }(),
  ];
}

int focusMinutesLastDays(
  Map<String, FocusDay> history,
  DateTime today,
  int days,
) => focusLastDays(
  history,
  today,
  days,
).fold(0, (sum, e) => sum + e.value.minutes);

int focusSessionsLastDays(
  Map<String, FocusDay> history,
  DateTime today,
  int days,
) => focusLastDays(
  history,
  today,
  days,
).fold(0, (sum, e) => sum + e.value.sessions);

int focusBestDayMinutes(Map<String, FocusDay> history) =>
    history.values.fold(0, (best, d) => d.minutes > best ? d.minutes : best);

/// سلسلة التركيز الحالية: أيام متتالية فيها تركيز، تنتهي اليوم أو
/// أمس (اليوم لم ينتهِ بعد فلا يكسر السلسلة قبل أول جلسة فيه).
int focusCurrentStreak(Map<String, FocusDay> history, DateTime today) {
  bool active(DateTime d) => (history[focusDayKey(d)]?.minutes ?? 0) > 0;
  var cursor = DateTime(today.year, today.month, today.day);
  if (!active(cursor)) {
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    if (!active(cursor)) return 0;
  }
  var streak = 0;
  while (active(cursor)) {
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

/// أطول سلسلة في السجل المحفوظ كله.
int focusLongestStreak(Map<String, FocusDay> history) {
  final keys =
      history.entries
          .where((e) => e.value.minutes > 0)
          .map((e) => e.key)
          .toList()
        ..sort();
  var best = 0;
  var run = 0;
  DateTime? prev;
  for (final k in keys) {
    final d = DateTime(
      int.parse(k.substring(0, 4)),
      int.parse(k.substring(5, 7)),
      int.parse(k.substring(8, 10)),
    );
    final expectedNext = prev == null
        ? null
        : DateTime(prev.year, prev.month, prev.day + 1);
    run = (expectedNext != null && d == expectedNext) ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}

// --- حساب المؤقت بالموعد النهائي (لا بإنقاص عدّاد) ---

/// الثواني المتبقية حتى [deadlineMs]: تقريب لأعلى حتى يعرض المؤقت
/// 25:00 في أول ثانية و00:01 في آخر ثانية، ويكتمل عند الصفر تمامًا
/// (العدّاد القديم كان يعرض 00:00 ثانية كاملة فيطول 25:01).
/// الخلفية/تعليق النظام لا يغيّران النتيجة: الموعد ثابت والفرق يُحسب.
int focusRemainingSeconds(int deadlineMs, int nowMs) {
  final diffMs = deadlineMs - nowMs;
  if (diffMs <= 0) return 0;
  return (diffMs + 999) ~/ 1000;
}

/// دقائق كاملة منقضية من جلسة (لإنهاء مبكر صادق: لا تُحسب دقيقة لم تكتمل).
int focusElapsedWholeMinutes(int totalSeconds, int remainingSeconds) {
  final elapsed = totalSeconds - remainingSeconds;
  if (elapsed <= 0) return 0;
  return elapsed ~/ 60;
}

/// هل الإنهاء المبكر يستحق إكمال عادة التركيز؟ نصف الجلسة على الأقل،
/// حتى لا تُزرع العادة بدقيقة واحدة.
bool focusEarlyFinishCountsForHabit(int totalSeconds, int remainingSeconds) =>
    totalSeconds > 0 && (totalSeconds - remainingSeconds) * 2 >= totalSeconds;

/// استراحة طويلة بعد كل 4 جلسات عمل في الجولة (بومودورو الكلاسيكي).
/// القيمتان افتراضيتان فقط: المستخدم يقدر يخصّص طول الاستراحة
/// الطويلة وعدد جلسات الدورة من داخل الواحة، والحساب يمرّرهما.
const int focusSessionsPerCycle = 4;
const int focusLongBreakMinutes = 15;

int focusBreakMinutes({
  required int sessionsThisRun,
  required int breakMin,
  int longBreakMin = focusLongBreakMinutes,
  int sessionsPerCycle = focusSessionsPerCycle,
}) {
  final cycle = sessionsPerCycle.clamp(1, 12);
  return (sessionsThisRun > 0 && sessionsThisRun % cycle == 0)
      ? longBreakMin.clamp(1, 240)
      : breakMin;
}

/// هل الجلسة القادمة بعد هذا العدد تستحق الاستراحة الطويلة؟
bool focusIsLongBreakAfter(int sessionsThisRun, int sessionsPerCycle) {
  final cycle = sessionsPerCycle.clamp(1, 12);
  return sessionsThisRun > 0 && sessionsThisRun % cycle == 0;
}

// --- إحصاءات إضافية من السجل اليومي الفعلي (لا اختراع ماضٍ) ---

/// أيام فيها تركيز فعلي ضمن آخر [days] يوم.
int focusActiveDaysLastDays(
  Map<String, FocusDay> history,
  DateTime today,
  int days,
) => focusLastDays(
  history,
  today,
  days,
).where((e) => e.value.minutes > 0).length;

/// متوسط دقائق اليوم النشط ضمن آخر [days] يوم، أو null إن لا
/// يوم نشط (لا «0» مضللة).
double? focusAveragePerActiveDayLastDays(
  Map<String, FocusDay> history,
  DateTime today,
  int days,
) {
  final active = focusActiveDaysLastDays(history, today, days);
  if (active == 0) return null;
  return focusMinutesLastDays(history, today, days) / active;
}

/// أيام حققت هدف اليوم ضمن آخر [days] يوم.
int focusGoalHitDaysLastDays(
  Map<String, FocusDay> history,
  DateTime today,
  int days,
  int goalMinutes,
) {
  if (goalMinutes <= 0) return 0;
  return focusLastDays(
    history,
    today,
    days,
  ).where((e) => e.value.minutes >= goalMinutes).length;
}

/// فرق دقائق آخر 7 أيام عن الـ7 التي قبلها (موجب = تحسّن).
/// الأيام قبل بدء السجل صفر صادق، والواجهة تسمّي المقارنة كما هي.
int focusWeekDeltaMinutes(Map<String, FocusDay> history, DateTime today) {
  final thisWeek = focusMinutesLastDays(history, today, 7);
  final prevEnd = DateTime(today.year, today.month, today.day - 7);
  final prevWeek = focusMinutesLastDays(history, prevEnd, 7);
  return thisWeek - prevWeek;
}

/// متوسط طول الجلسة من الإجماليين المحفوظين، أو null بلا جلسات.
double? focusAverageSessionMinutes(int totalMinutes, int totalSessions) {
  if (totalSessions <= 0 || totalMinutes < 0) return null;
  return totalMinutes / totalSessions;
}

/// قرار استعادة مؤقت محفوظ بعد إغلاق التطبيق.
enum FocusRestoreAction {
  /// لا حالة صالحة.
  none,

  /// كان يعمل وما زال في وقته: أكمل من الموعد النهائي.
  resumeRunning,

  /// كان متوقفًا مؤقتًا: اعرض المتبقي كما هو.
  resumePaused,

  /// انتهت جلسة عمل أثناء الإغلاق: تُحسب مرة واحدة ثم استراحة متوقفة.
  completeWork,

  /// انتهت استراحة أثناء الإغلاق: عودة لعمل متوقف، بلا حساب.
  completeBreak,
}

FocusRestoreAction focusRestoreAction({
  required bool hasState,
  required bool running,
  required bool isWork,
  required int deadlineMs,
  required int nowMs,
}) {
  if (!hasState) return FocusRestoreAction.none;
  if (!running) return FocusRestoreAction.resumePaused;
  if (focusRemainingSeconds(deadlineMs, nowMs) > 0) {
    return FocusRestoreAction.resumeRunning;
  }
  return isWork
      ? FocusRestoreAction.completeWork
      : FocusRestoreAction.completeBreak;
}
