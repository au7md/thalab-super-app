import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'hijri_dates.dart';

/// «تقويمي الهجري الشخصي» (R4): مناسبات المستخدم بالتاريخ الهجري
/// تتكرر سنويًا (ميلاد/زواج/ذكرى) فوق تقويم أم القرى القائم، لا
/// بديلًا عنه. لا نصوص فضل للمناسبات الشخصية، واختلاف رؤية الهلال
/// يُنبَّه إليه في الشاشة كما في شاشة التقويم الحالية، ويُحترم تعديل
/// فرق الهلال اليدوي نفسه (`hijri_day_offset`).
///
/// قرار النسخة الاحتياطية: مفتاح [HijriPersonalStore.prefsKey] يدخل
/// النسخة عمدًا (مناسبات اختارها المستخدم بلا أسرار وبلا إحداثيات —
/// مثل خطة الختمة وعلامات «آياتي»). مختبَر في backup_prefs_test.
class PersonalHijriEvent {
  final String id;
  final String title;
  final int month; // 1..12 هجري
  final int day; // 1..30 هجري
  final int? originYear; // سنة المناسبة الأصلية لحساب «يكمل كذا سنة»
  final int remindDaysBefore; // 0 أو 1 أو 7

  const PersonalHijriEvent({
    required this.id,
    required this.title,
    required this.month,
    required this.day,
    this.originYear,
    this.remindDaysBefore = 1,
  });

  Map<String, dynamic> toJson() => {
    'i': id,
    't': title,
    'm': month,
    'd': day,
    if (originYear != null) 'y': originYear,
    'r': remindDaysBefore,
  };

  static PersonalHijriEvent? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['i'], title = raw['t'];
    final m = raw['m'], d = raw['d'];
    if (id is! String || id.isEmpty) return null;
    if (title is! String || title.trim().isEmpty) return null;
    if (m is! int || d is! int || m < 1 || m > 12 || d < 1 || d > 30) {
      return null;
    }
    final y = raw['y'];
    final r = raw['r'];
    return PersonalHijriEvent(
      id: id,
      title: title.trim(),
      month: m,
      day: d,
      originYear: y is int && y >= HijriDates.minHijriYear ? y : null,
      remindDaysBefore: r == 0 || r == 7 ? r as int : 1,
    );
  }
}

/// أقرب وقوع قادم (أو اليوم) لمناسبة شخصية.
///
/// يوم 30 في شهر من 29 يومًا هذه السنة: تقع المناسبة في آخر يوم من
/// الشهر (29) ويُعلَّم ذلك بـ[clamped] لتقوله الواجهة صراحة بدل
/// التدحرج الصامت لشهر آخر أو اختفاء المناسبة سنة كاملة.
({DateTime gregorian, int hijriYear, int daysUntil, bool clamped})?
nextPersonalOccurrence(
  PersonalHijriEvent event, {
  required DateTime today,
  required int offsetDays,
}) {
  final todayOnly = DateTime(today.year, today.month, today.day);
  final adjusted = todayOnly.add(Duration(days: offsetDays));
  final todayH = HijriDates.gregorianToHijri(adjusted);
  if (todayH == null) return null;
  for (var year = todayH.year; year <= todayH.year + 2; year++) {
    final length = HijriDates.daysInMonth(year, event.month);
    if (length == null) return null;
    final effectiveDay = event.day.clamp(1, length);
    final raw = HijriDates.hijriToGregorian(year, event.month, effectiveDay);
    if (raw == null) return null;
    final gregorian = raw.subtract(Duration(days: offsetDays));
    if (!gregorian.isBefore(todayOnly)) {
      return (
        gregorian: gregorian,
        hijriYear: year,
        daysUntil: DateTime.utc(gregorian.year, gregorian.month, gregorian.day)
            .difference(
              DateTime.utc(todayOnly.year, todayOnly.month, todayOnly.day),
            )
            .inDays,
        clamped: effectiveDay != event.day,
      );
    }
  }
  return null;
}

class HijriPersonalStore {
  static const String prefsKey = 'hijri_personal_events_v1';

  static List<PersonalHijriEvent> decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      final byId = <String, PersonalHijriEvent>{};
      for (final entry in list) {
        final event = PersonalHijriEvent.fromJson(entry);
        if (event != null) byId[event.id] = event;
      }
      return byId.values.toList();
    } catch (_) {
      return [];
    }
  }

  static String encode(List<PersonalHijriEvent> events) =>
      jsonEncode(events.map((e) => e.toJson()).toList());

  static Future<List<PersonalHijriEvent>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(List<PersonalHijriEvent> events) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, encode(events));
  }

  static Future<void> upsert(PersonalHijriEvent event) async {
    final events = await load();
    final index = events.indexWhere((e) => e.id == event.id);
    if (index >= 0) {
      events[index] = event;
    } else {
      events.add(event);
    }
    await save(events);
  }

  static Future<void> remove(String id) async {
    final events = await load();
    await save(events.where((e) => e.id != id).toList());
  }
}

/// خطة تذكيرات المناسبات الشخصية خلال 60 يومًا، نقية وقابلة للاختبار،
/// تُدمج في جدولة المناسبات الهجرية القائمة (نفس القناة ونفس مفتاح
/// الإيقاف `notif_hijri_events`). التذكير صباحًا قبل المناسبة بعدد
/// الأيام الذي اختاره المستخدم؛ ما فات وقته لا يُجدوَل بأثر رجعي.
List<({String label, DateTime notifyAt, int daysBefore})>
personalHijriReminderPlan(
  List<PersonalHijriEvent> events,
  DateTime now,
  int offsetDays,
) {
  final plan = <({String label, DateTime notifyAt, int daysBefore})>[];
  for (final event in events) {
    final next = nextPersonalOccurrence(
      event,
      today: now,
      offsetDays: offsetDays,
    );
    if (next == null) continue;
    final notifyAt = DateTime(
      next.gregorian.year,
      next.gregorian.month,
      next.gregorian.day - event.remindDaysBefore,
      8,
    );
    if (notifyAt.isAfter(now) && notifyAt.difference(now).inDays <= 60) {
      plan.add((
        label: event.title,
        notifyAt: notifyAt,
        daysBefore: event.remindDaysBefore,
      ));
    }
  }
  plan.sort((a, b) => a.notifyAt.compareTo(b.notifyAt));
  return plan;
}
