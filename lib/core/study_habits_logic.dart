import 'dart:convert';

import './corrupt_json_quarantine.dart';
import './error_log.dart';

/// منطق نقي لركن الطلاب (قابل للاختبار بلا واجهة).
///
/// كل قراءة من التخزين تمرّ من هنا: قيمة مشوّهة واحدة (نسخة احتياطية
/// معدّلة يدويًا، استيراد من إصدار آخر) كانت توقّع الشاشة كلها بCast
/// فاشل. القاعدة: العنصر التالف يُسقَط وحده، والسليم يبقى.

// ---------------------------------------------------------------------
// تواريخ تقويمية (حائطية): الفرق بالأيام بين تاريخين تقويميين، بلا
// تأثير لتوقيت صيفي/شتوي — نحسب بمكوّنات UTC الصرفة.
// ---------------------------------------------------------------------

/// أيام تقويمية من [from] إلى [to] (موجب إن كان [to] لاحقًا).
int calendarDaysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// أيام متبقية لامتحان بتاريخ ISO، أو null إن كان التاريخ تالفًا
/// (قبلًا: التالف يرجع 0 فيظهر «اليوم» كذبًا).
int? examDaysLeft(String? iso, DateTime now) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  if (d == null) return null;
  return calendarDaysBetween(now, d);
}

// ---------------------------------------------------------------------
// أرقام مكتوبة بيد المستخدم: أرقام عربية (٣٫٥)، فاصلة عشرية (3,5)،
// وفاصل آلاف — double.tryParse وحده يرفضها كلها بصمت.
// ---------------------------------------------------------------------

double? parseLocalizedNumber(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  const easternDigits = '۰۱۲۳۴۵۶۷۸۹';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final ai = arabicDigits.indexOf(ch);
    final ei = easternDigits.indexOf(ch);
    if (ai >= 0) {
      buf.write(ai);
    } else if (ei >= 0) {
      buf.write(ei);
    } else if (ch == '٫' || ch == ',') {
      buf.write('.');
    } else if (ch == '٬' || ch == ' ' || ch == ' ') {
      continue; // فاصل آلاف/مسافة
    } else {
      buf.write(ch);
    }
  }
  s = buf.toString();
  final v = double.tryParse(s);
  if (v == null || !v.isFinite) return null;
  return v;
}

// ---------------------------------------------------------------------
// فكّ JSON محصّن
// ---------------------------------------------------------------------

List<dynamic> _decodeList(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  try {
    final v = jsonDecode(raw);
    return v is List ? v : const [];
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'study:list-decode', raw: raw);
    ErrorLog.instance.record(
      'study: stored list JSON unreadable',
      StackTrace.current,
      kind: 'study',
      where: 'study:list-decode',
      errorType: '${e.runtimeType}',
    );
    return const [];
  }
}

String _str(Object? v) => v is String ? v.trim() : '';

/// امتحانات: اسم غير فارغ وتاريخ صالح فقط، مرتّبة بالأقرب.
List<Map<String, dynamic>> parseExams(String? raw) {
  final out = <Map<String, dynamic>>[];
  for (final e in _decodeList(raw)) {
    if (e is! Map) continue;
    final name = _str(e['name']);
    final date = _str(e['date']);
    if (name.isEmpty || DateTime.tryParse(date) == null) continue;
    out.add({'name': name, 'date': date});
  }
  out.sort((a, b) => '${a['date']}'.compareTo('${b['date']}'));
  return out;
}

/// مواد GPA: ساعات 1..6 وتقدير 0..4؛ الاسم الفارغ يبقى فارغًا
/// والواجهة تعرض بديلًا موطّنًا.
List<Map<String, dynamic>> parseGpaCourses(String? raw) {
  final out = <Map<String, dynamic>>[];
  for (final e in _decodeList(raw)) {
    if (e is! Map) continue;
    final credits = e['credits'];
    final grade = e['grade'];
    if (credits is! num || grade is! num) continue;
    if (!credits.isFinite || !grade.isFinite) continue;
    out.add({
      'name': _str(e['name']),
      'credits': credits.toInt().clamp(1, 6),
      'grade': grade.toDouble().clamp(0.0, 4.0),
    });
  }
  return out;
}

/// المعدل السابق المحفوظ: (ساعات، معدل) أو null إن تالف/خارج النطاق.
({double credits, double gpa})? parsePrevGpa(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  try {
    final v = jsonDecode(raw);
    if (v is! Map) return null;
    final credits = v['credits'];
    final gpa = v['gpa'];
    if (credits is! num || gpa is! num) return null;
    if (!credits.isFinite || !gpa.isFinite) return null;
    if (credits <= 0 || gpa < 0 || gpa > 4) return null;
    return (credits: credits.toDouble(), gpa: gpa.toDouble());
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'study:gpa-parse', raw: raw);
    ErrorLog.instance.record(
      'study: GPA entry unreadable',
      StackTrace.current,
      kind: 'study',
      where: 'study:gpa-parse',
      errorType: '${e.runtimeType}',
    );
    return null;
  }
}

/// معدل فصل مرجّح بالساعات. بلا مواد: gpa = null (لا «0.00» مضللة).
({double? gpa, int credits}) semesterGpa(List<Map<String, dynamic>> courses) {
  var points = 0.0;
  var credits = 0;
  for (final c in courses) {
    final cr = (c['credits'] as num?)?.toInt() ?? 0;
    final gr = (c['grade'] as num?)?.toDouble() ?? 0;
    if (cr <= 0) continue;
    points += cr * gr;
    credits += cr;
  }
  return (gpa: credits == 0 ? null : points / credits, credits: credits);
}

/// التراكمي المتوقع، أو null إن كانت مدخلات السابق غير صالحة
/// (معدل فوق 4 أو ساعات صفر/سالبة كانت تنتج رقمًا مستحيلًا بصمت).
double? cumulativeGpa({
  required double? prevCredits,
  required double? prevGpa,
  required int semesterCredits,
  required double? semesterGpaValue,
}) {
  if (prevCredits == null || prevGpa == null) return null;
  if (!prevCredits.isFinite || !prevGpa.isFinite) return null;
  if (prevCredits <= 0 || prevGpa < 0 || prevGpa > 4) return null;
  if (semesterCredits <= 0 || semesterGpaValue == null) return prevGpa;
  final total = prevCredits + semesterCredits;
  return (prevCredits * prevGpa + semesterCredits * semesterGpaValue) / total;
}

/// مواد الدراسة: اسم غير فارغ، هدف 1..300 ساعة، دقائق منجزة ≥ 0.
List<Map<String, dynamic>> parseSubjects(String? raw) {
  final out = <Map<String, dynamic>>[];
  for (final e in _decodeList(raw)) {
    if (e is! Map) continue;
    final name = _str(e['name']);
    if (name.isEmpty) continue;
    int numOr(Object? v, int fallback) =>
        v is num && v.isFinite ? v.toInt() : fallback;
    final target = numOr(e['target'], 10);
    final doneHours = numOr(e['done'], 0);
    final doneMinutes = numOr(e['doneMinutes'], doneHours * 60);
    out.add({
      'name': name,
      'target': target.clamp(1, 300),
      'done': doneHours.clamp(0, 100000),
      'doneMinutes': doneMinutes.clamp(0, 1000000),
    });
  }
  return out;
}

// ---------------------------------------------------------------------
// الجدول الأسبوعي: مفاتيح رمزية ثابتة (sat..fri) بدل أسماء عربية
// مخزّنة — نفس فك ارتباط الجنس عن لغة الواجهة. القديم يُرحَّل عند القراءة.
// ---------------------------------------------------------------------

const List<String> scheduleDayCodes = [
  'sat',
  'sun',
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
];

const Map<String, String> _legacyDayNames = {
  'السبت': 'sat',
  'الأحد': 'sun',
  'الإثنين': 'mon',
  'الاثنين': 'mon',
  'الثلاثاء': 'tue',
  'الأربعاء': 'wed',
  'الخميس': 'thu',
  'الجمعة': 'fri',
};

/// كود يوم الأسبوع من DateTime.weekday (الاثنين=1 .. الأحد=7).
String scheduleDayCodeForWeekday(int weekday) => switch (weekday) {
  DateTime.saturday => 'sat',
  DateTime.sunday => 'sun',
  DateTime.monday => 'mon',
  DateTime.tuesday => 'tue',
  DateTime.wednesday => 'wed',
  DateTime.thursday => 'thu',
  _ => 'fri',
};

/// وقت مكتوب في أول المهمة («09:00 محاضرة» / «٩:٣٠ ...») بالدقائق،
/// أو null إن لا وقت. للترتيب فقط؛ النص يبقى كما كتبه المستخدم.
int? leadingTaskMinutes(String task) {
  final normalized = task.split('').map((ch) {
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    final i = arabicDigits.indexOf(ch);
    return i >= 0 ? '$i' : ch;
  }).join();
  final m = RegExp(r'^\s*(\d{1,2})[:.](\d{2})\b').firstMatch(normalized);
  if (m == null) return null;
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return null;
  return h * 60 + min;
}

/// ترتيب مهام اليوم: ذات الوقت أولًا بترتيب وقتها، والباقي بترتيبه
/// الأصلي (ترتيب مستقر).
List<String> sortScheduleTasks(List<String> tasks) {
  final indexed = tasks.asMap().entries.toList();
  indexed.sort((a, b) {
    final ta = leadingTaskMinutes(a.value);
    final tb = leadingTaskMinutes(b.value);
    if (ta != null && tb != null && ta != tb) return ta.compareTo(tb);
    if (ta != null && tb == null) return -1;
    if (ta == null && tb != null) return 1;
    return a.key.compareTo(b.key);
  });
  return indexed.map((e) => e.value).toList();
}

/// جدول محصّن مع ترحيل المفاتيح العربية القديمة للرموز.
Map<String, List<String>> parseSchedule(String? raw) {
  final out = <String, List<String>>{};
  if (raw == null || raw.trim().isEmpty) return out;
  try {
    final v = jsonDecode(raw);
    if (v is! Map) return out;
    for (final entry in v.entries) {
      final key = '${entry.key}';
      final code = scheduleDayCodes.contains(key) ? key : _legacyDayNames[key];
      if (code == null || entry.value is! List) continue;
      final tasks = (entry.value as List)
          .whereType<String>()
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList();
      out.putIfAbsent(code, () => []).addAll(tasks);
    }
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'study:tasks-decode', raw: raw);
    ErrorLog.instance.record(
      'study: stored tasks JSON unreadable',
      StackTrace.current,
      kind: 'study',
      where: 'study:tasks-decode',
      errorType: '${e.runtimeType}',
    );
    return out;
  }
  for (final code in out.keys) {
    out[code] = sortScheduleTasks(out[code]!);
  }
  return out;
}

// ---------------------------------------------------------------------
// بطاقات المراجعة (فلاش كاردز)
// ---------------------------------------------------------------------

/// بطاقات: وجه وظهر غير فارغين، وعلامة «أعرفها».
List<Map<String, dynamic>> parseFlashcards(String? raw) {
  final out = <Map<String, dynamic>>[];
  for (final e in _decodeList(raw)) {
    if (e is! Map) continue;
    final front = _str(e['front']);
    final back = _str(e['back']);
    if (front.isEmpty || back.isEmpty) continue;
    out.add({'front': front, 'back': back, 'known': e['known'] == true});
  }
  return out;
}
