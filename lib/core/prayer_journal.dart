import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// «سجلّ صلاتي» (R1): تسجيل ذاتي هادئ لكل صلاة (في وقتها/متأخرة/
/// قضاء) بضغطة، ومراجعة أسبوعية وسلسلة لطيفة بلا نقاط عقابية ولا
/// جلد ذات. لا أحكام ولا تقييم شرعي في أي مكان: «قضاء» و«متأخرة»
/// وصف المستخدم لنفسه فقط، والسجل لا يعرف إلا ما سجّله هو.
///
/// قرار النسخة الاحتياطية: مفتاح [PrayerJournalStore.prefsKey] يدخل
/// النسخة افتراضيًا (بيانات عادة شخصية اختارها المستخدم، بلا أسرار
/// وبلا إحداثيات — مثل خطة الختمة)، مع مفتاح استبعاد صريح في
/// الشاشة ([PrayerJournalStore.backupExcludedKey]): من فعّله لا
/// يخرج سجله في أي نسخة، ولا تكتب نسخة مستوردة فوق سجله الحالي.
/// التنفيذ في backup_prefs ومختبَر في backup_prefs_test.
enum PrayerMark { onTime, late, makeup }

/// مفاتيح الصلوات الخمس بترتيب اليوم — نفس مفاتيح الإشعارات القائمة.
const List<String> prayerJournalKeys = <String>[
  'fajr',
  'dhuhr',
  'asr',
  'maghrib',
  'isha',
];

String _markCode(PrayerMark mark) => switch (mark) {
      PrayerMark.onTime => 'o',
      PrayerMark.late => 'l',
      PrayerMark.makeup => 'm',
    };

PrayerMark? _markFromCode(Object? code) => switch (code) {
      'o' => PrayerMark.onTime,
      'l' => PrayerMark.late,
      'm' => PrayerMark.makeup,
      _ => null,
    };

/// مفتاح اليوم المدني المحلي `yyyy-mm-dd` — ثابت عبر DST لأن
/// المكوّنات محلية لا لحظة مطلقة.
String prayerJournalDayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime? _parseDayKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final date = DateTime(y, m, d);
  // تاريخ متدحرج (31 فبراير) ليس يومًا حقيقيًا — يُرفض لا يُصحَّح صامتًا.
  if (date.year != y || date.month != m || date.day != d) return null;
  return date;
}

/// سجل كامل: يوم ← صلاة ← علامة. خريطة غير قابلة للتعديل من الخارج.
class PrayerJournal {
  final Map<String, Map<String, PrayerMark>> _days;

  const PrayerJournal._(this._days);

  static const PrayerJournal empty = PrayerJournal._({});

  PrayerMark? markOn(DateTime day, String prayerKey) =>
      _days[prayerJournalDayKey(day)]?[prayerKey];

  int markedCountOn(DateTime day) =>
      _days[prayerJournalDayKey(day)]?.length ?? 0;

  bool isCompleteOn(DateTime day) =>
      markedCountOn(day) >= prayerJournalKeys.length;

  int get totalMarked => _days.values.fold(0, (sum, day) => sum + day.length);

  /// وضع علامة أو مسحها (null) لصلاة في يوم؛ يوم بلا علامات يُحذف
  /// من الخريطة حتى لا يتضخم التخزين بأيام فارغة.
  PrayerJournal withMark(DateTime day, String prayerKey, PrayerMark? mark) {
    if (!prayerJournalKeys.contains(prayerKey)) return this;
    final key = prayerJournalDayKey(day);
    final next = <String, Map<String, PrayerMark>>{
      for (final e in _days.entries) e.key: Map.of(e.value),
    };
    final dayMarks = next.putIfAbsent(key, () => <String, PrayerMark>{});
    if (mark == null) {
      dayMarks.remove(prayerKey);
    } else {
      dayMarks[prayerKey] = mark;
    }
    if (dayMarks.isEmpty) next.remove(key);
    return PrayerJournal._(next);
  }

  /// سلسلة لطيفة: أيام متتالية مكتملة الخمس حتى اليوم؛ يوم اليوم
  /// غير المكتمل بعدُ لا يكسر السلسلة (اليوم لم ينتهِ) فتُحسب حتى
  /// أمس، ولا تُعاقب فجوة قديمة بأكثر من إيقاف العدّ.
  int streakOn(DateTime today) {
    var cursor = DateTime(today.year, today.month, today.day);
    if (!isCompleteOn(cursor)) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    var streak = 0;
    while (isCompleteOn(cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  /// مراجعة آخر [days] يومًا شاملة اليوم: عدّ كل علامة وكل صلاة،
  /// بلا نسبة نجاح/فشل — أرقام هادئة يقرأها المستخدم كما يشاء.
  ({
    int marked,
    int possible,
    Map<PrayerMark, int> byMark,
    Map<String, int> byPrayer,
    int completeDays,
  }) reviewLastDays(DateTime today, {int days = 7}) {
    final byMark = <PrayerMark, int>{for (final m in PrayerMark.values) m: 0};
    final byPrayer = <String, int>{for (final k in prayerJournalKeys) k: 0};
    var marked = 0;
    var completeDays = 0;
    for (var i = 0; i < days; i++) {
      final day = DateTime(today.year, today.month, today.day - i);
      final dayMarks = _days[prayerJournalDayKey(day)];
      if (dayMarks == null) continue;
      if (dayMarks.length >= prayerJournalKeys.length) completeDays++;
      for (final e in dayMarks.entries) {
        marked++;
        byMark[e.value] = (byMark[e.value] ?? 0) + 1;
        byPrayer[e.key] = (byPrayer[e.key] ?? 0) + 1;
      }
    }
    return (
      marked: marked,
      possible: days * prayerJournalKeys.length,
      byMark: byMark,
      byPrayer: byPrayer,
      completeDays: completeDays,
    );
  }

  /// ترميز مضغوط: `{"2026-12-13":{"fajr":"o",...}}` مرتب بالأيام.
  String encode() {
    final keys = _days.keys.toList()..sort();
    return jsonEncode(<String, dynamic>{
      for (final k in keys)
        k: <String, String>{
          for (final p in prayerJournalKeys)
            if (_days[k]![p] != null) p: _markCode(_days[k]![p]!),
        },
    });
  }

  /// فكّ متسامح: يوم/صلاة/علامة مشوّهة تُتخطى وحدها، وسقف أيام
  /// سخي (10 سنوات) يحمي من نسخة مستوردة منتفخة بلا قصّ صامت
  /// لبيانات حقيقية — الأحدث يبقى عند تجاوز السقف.
  static PrayerJournal decode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return empty;
    }
    if (decoded is! Map) return empty;
    final days = <String, Map<String, PrayerMark>>{};
    for (final entry in decoded.entries) {
      final key = '${entry.key}';
      if (_parseDayKey(key) == null || entry.value is! Map) continue;
      final marks = <String, PrayerMark>{};
      for (final p in prayerJournalKeys) {
        final mark = _markFromCode((entry.value as Map)[p]);
        if (mark != null) marks[p] = mark;
      }
      if (marks.isNotEmpty) days[key] = marks;
    }
    const cap = 3660;
    if (days.length > cap) {
      final keys = days.keys.toList()..sort();
      for (final k in keys.take(days.length - cap)) {
        days.remove(k);
      }
    }
    return PrayerJournal._(days);
  }
}

class PrayerJournalStore {
  static const String prefsKey = 'prayer_journal_v1';

  /// مفتاح استبعاد السجل من النسخة الاحتياطية (انظر قرار النسخة أعلى).
  static const String backupExcludedKey = 'prayer_journal_backup_excluded';

  /// تذكير لطيف اختياري بعد الأذان بالدقائق (0 = مطفأ). يُجدوَل على
  /// قناة إشعارات الصلاة القائمة، ويُلغى لصلاة سجّلها المستخدم.
  static const String remindMinutesKey = 'prayer_journal_remind_minutes';
  static const List<int> remindChoices = <int>[0, 15, 30, 60];

  static Future<PrayerJournal> load() async {
    final prefs = await SharedPreferences.getInstance();
    return PrayerJournal.decode(prefs.getString(prefsKey));
  }

  static Future<void> save(PrayerJournal journal) async {
    final prefs = await SharedPreferences.getInstance();
    if (journal.totalMarked == 0) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(prefsKey, journal.encode());
    }
  }

  /// تبديل علامة: نفس العلامة مرة أخرى تمسحها (تصحيح بضغطة واحدة).
  static Future<PrayerJournal> toggle(
    DateTime day,
    String prayerKey,
    PrayerMark mark,
  ) async {
    final journal = await load();
    final next = journal.withMark(
      day,
      prayerKey,
      journal.markOn(day, prayerKey) == mark ? null : mark,
    );
    await save(next);
    return next;
  }
}

/// خطة تذكيرات السجل النقية: لكل صلاة لم تُسجَّل بعدُ في يومها
/// موعد تذكير بعد أذانها بـ[remindMinutes]، خلال الأيام القادمة.
/// ما فات وقته لا يُجدوَل بأثر رجعي، وصلاة مسجّلة لا تُذكَّر أبدًا —
/// التذكير لطيف أو لا يكون. [prayerTimesOf] تعطي أوقات يوم بترتيب
/// [prayerJournalKeys].
List<({String prayerKey, DateTime notifyAt})> prayerJournalReminderPlan({
  required PrayerJournal journal,
  required int remindMinutes,
  required DateTime now,
  required List<DateTime> Function(DateTime day) prayerTimesOf,
  int daysAhead = 14,
}) {
  if (remindMinutes <= 0) return const [];
  final plan = <({String prayerKey, DateTime notifyAt})>[];
  for (var offset = 0; offset < daysAhead; offset++) {
    final day = DateTime(now.year, now.month, now.day + offset);
    final times = prayerTimesOf(day);
    for (var i = 0; i < prayerJournalKeys.length && i < times.length; i++) {
      final key = prayerJournalKeys[i];
      if (journal.markOn(day, key) != null) continue;
      final notifyAt = times[i].add(Duration(minutes: remindMinutes));
      if (notifyAt.isAfter(now)) {
        plan.add((prayerKey: key, notifyAt: notifyAt));
      }
    }
  }
  plan.sort((a, b) => a.notifyAt.compareTo(b.notifyAt));
  return plan;
}
