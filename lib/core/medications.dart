import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// «أدويتي» (Mo4): مواعيد أدوية/قياسات يكتبها المستخدم بنفسه،
/// تأكيد «أخذته/تخطيته»، سجل التزام بسيط، وتنبيه عند فوات جرعة.
/// التطبيق يذكّر فقط: لا جرعات مقترحة ولا تفاعلات دوائية ولا
/// تشخيص ولا أي نصيحة طبية — تنبيه ثابت بذلك في الشاشة، وملاحظة
/// الجرعة نص المستخدم الحر لا يفسّره التطبيق أبدًا.
///
/// قرار النسخة الاحتياطية (بيانات صحية حساسة): مستبعدة افتراضيًا
/// قطعًا من النسخة العادية. لا تدخل إلا بشرطين معًا: موافقة صريحة
/// بمفتاح في الشاشة ([MedicationsStore.backupOptInKey]) ونسخة
/// مشفّرة بكلمة مرور — التنفيذ في backup_prefs (حمولة حساسة
/// اختيارية) ومختبَر. مفتاح الموافقة نفسه لا يسافر في النسخة.
/// البيانات على الجهاز فقط (لا نسخ سحابي ولا نقل جهاز).
enum MedicationKind { medication, measurement }

enum MedicationRepeat { daily, weekdays, interval }

enum DoseStatus { taken, skipped }

class Medication {
  final String id;
  final String name;

  /// ملاحظة المستخدم الحرة (مثل «بعد الأكل») — لا تُفسَّر طبيًا.
  final String doseNote;
  final MedicationKind kind;

  /// مواعيد اليوم بدقائق من منتصف الليل، مرتبة وفريدة (1..6).
  final List<int> timesMinutes;
  final MedicationRepeat repeat;

  /// أيام الأسبوع (1=الاثنين .. 7=الأحد كما في DateTime.weekday)
  /// عند [MedicationRepeat.weekdays].
  final Set<int> weekdays;

  /// كل كم يوم عند [MedicationRepeat.interval]، من [startDayKey].
  final int intervalDays;
  final String startDayKey; // yyyy-mm-dd
  final bool active;
  final int createdAtMs;

  const Medication({
    required this.id,
    required this.name,
    this.doseNote = '',
    this.kind = MedicationKind.medication,
    required this.timesMinutes,
    this.repeat = MedicationRepeat.daily,
    this.weekdays = const {},
    this.intervalDays = 2,
    required this.startDayKey,
    this.active = true,
    required this.createdAtMs,
  });

  Medication copyWith({
    String? name,
    String? doseNote,
    MedicationKind? kind,
    List<int>? timesMinutes,
    MedicationRepeat? repeat,
    Set<int>? weekdays,
    int? intervalDays,
    String? startDayKey,
    bool? active,
  }) =>
      Medication(
        id: id,
        name: name ?? this.name,
        doseNote: doseNote ?? this.doseNote,
        kind: kind ?? this.kind,
        timesMinutes: timesMinutes ?? this.timesMinutes,
        repeat: repeat ?? this.repeat,
        weekdays: weekdays ?? this.weekdays,
        intervalDays: intervalDays ?? this.intervalDays,
        startDayKey: startDayKey ?? this.startDayKey,
        active: active ?? this.active,
        createdAtMs: createdAtMs,
      );

  bool occursOn(DateTime day) {
    if (!active) return false;
    final dayOnly = DateTime(day.year, day.month, day.day);
    final start = parseMedicationDayKey(startDayKey);
    if (start != null && dayOnly.isBefore(start)) return false;
    return switch (repeat) {
      MedicationRepeat.daily => true,
      MedicationRepeat.weekdays => weekdays.contains(dayOnly.weekday),
      MedicationRepeat.interval => start == null
          ? false
          : DateTime.utc(dayOnly.year, dayOnly.month, dayOnly.day)
                      .difference(
                          DateTime.utc(start.year, start.month, start.day))
                      .inDays %
                  intervalDays ==
              0,
    };
  }

  Map<String, dynamic> toJson() => {
        'i': id,
        'n': name,
        if (doseNote.isNotEmpty) 'd': doseNote,
        'k': kind.name,
        't': timesMinutes,
        'r': repeat.name,
        if (weekdays.isNotEmpty) 'w': weekdays.toList()..sort(),
        'iv': intervalDays,
        's': startDayKey,
        'a': active,
        'c': createdAtMs,
      };

  static Medication? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['i'], name = raw['n'], created = raw['c'];
    if (id is! String || id.isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    if (created is! int || created <= 0) return null;
    final rawTimes = raw['t'];
    if (rawTimes is! List) return null;
    final times = <int>{
      for (final t in rawTimes)
        if (t is int && t >= 0 && t < 24 * 60) t,
    }.toList()
      ..sort();
    if (times.isEmpty || times.length > 6) return null;
    final repeat = MedicationRepeat.values.firstWhere(
      (r) => r.name == raw['r'],
      orElse: () => MedicationRepeat.daily,
    );
    final rawWeekdays = raw['w'];
    final weekdays = <int>{
      if (rawWeekdays is List)
        for (final w in rawWeekdays)
          if (w is int && w >= 1 && w <= 7) w,
    };
    if (repeat == MedicationRepeat.weekdays && weekdays.isEmpty) return null;
    final interval = raw['iv'];
    final startKey = raw['s'];
    if (startKey is! String || parseMedicationDayKey(startKey) == null) {
      return null;
    }
    return Medication(
      id: id,
      name:
          name.trim().length > 80 ? name.trim().substring(0, 80) : name.trim(),
      doseNote: raw['d'] is String ? (raw['d'] as String).trim() : '',
      kind: raw['k'] == MedicationKind.measurement.name
          ? MedicationKind.measurement
          : MedicationKind.medication,
      timesMinutes: times,
      repeat: repeat,
      weekdays: weekdays,
      intervalDays: interval is int ? interval.clamp(1, 90) : 2,
      startDayKey: startKey,
      active: raw['a'] != false,
      createdAtMs: created,
    );
  }
}

String medicationDayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime? parseMedicationDayKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final date = DateTime(y, m, d);
  if (date.year != y || date.month != m || date.day != d) return null;
  return date;
}

/// جرعة واحدة مجدولة في يوم ووقت محددين.
class DoseOccurrence {
  final Medication medication;
  final DateTime at;
  const DoseOccurrence(this.medication, this.at);

  String get logKey => '${medication.id}|${medicationDayKey(at)}|'
      '${at.hour * 60 + at.minute}';
}

/// سجل الالتزام: مفتاح جرعة ← (الحالة، لحظة التأكيد).
class MedicationLog {
  final Map<String, ({DoseStatus status, int atMs})> _entries;
  const MedicationLog._(this._entries);
  static const MedicationLog empty = MedicationLog._({});

  DoseStatus? statusOf(DoseOccurrence dose) => _entries[dose.logKey]?.status;

  MedicationLog withStatus(DoseOccurrence dose, DoseStatus? status, int atMs) {
    final next = Map.of(_entries);
    if (status == null) {
      next.remove(dose.logKey);
    } else {
      next[dose.logKey] = (status: status, atMs: atMs);
    }
    return MedicationLog._(next);
  }

  /// حذف سجل دواء محذوف حتى لا يبقى يتيمًا في التخزين.
  MedicationLog withoutMedication(String medicationId) => MedicationLog._({
        for (final e in _entries.entries)
          if (!e.key.startsWith('$medicationId|')) e.key: e.value,
      });

  String encode() => jsonEncode({
        for (final e in _entries.entries)
          e.key: {'s': e.value.status.name, 'a': e.value.atMs},
      });

  static MedicationLog decode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return empty;
      final entries = <String, ({DoseStatus status, int atMs})>{};
      for (final e in map.entries) {
        final v = e.value;
        if (v is! Map) continue;
        final status = switch (v['s']) {
          'taken' => DoseStatus.taken,
          'skipped' => DoseStatus.skipped,
          _ => null,
        };
        final at = v['a'];
        if (status == null || at is! int) continue;
        entries['${e.key}'] = (status: status, atMs: at);
      }
      // سقف سخي (نحو 5 سنوات بجرعات يومية متعددة): الأحدث تأكيدًا يبقى.
      const cap = 20000;
      if (entries.length > cap) {
        final keys = entries.keys.toList()
          ..sort((a, b) => entries[a]!.atMs.compareTo(entries[b]!.atMs));
        for (final k in keys.take(entries.length - cap)) {
          entries.remove(k);
        }
      }
      return MedicationLog._(entries);
    } catch (_) {
      return empty;
    }
  }
}

class MedicationsStore {
  static const String prefsKey = 'medications_v1';
  static const String logPrefsKey = 'medication_log_v1';
  static const String backupOptInKey = 'medications_backup_optin';

  /// إخفاء اسم الدواء من نص الإشعار (يظهر على شاشة القفل).
  static const String hideNameKey = 'medications_hide_name_notif';

  static const int maxMedications = 50;

  static List<Medication> decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      final byId = <String, Medication>{};
      for (final entry in list) {
        final med = Medication.fromJson(entry);
        if (med != null) byId[med.id] = med;
      }
      return byId.values.take(maxMedications).toList();
    } catch (_) {
      return [];
    }
  }

  static String encode(List<Medication> meds) =>
      jsonEncode(meds.map((m) => m.toJson()).toList());

  static Future<List<Medication>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(List<Medication> meds) async {
    final prefs = await SharedPreferences.getInstance();
    if (meds.isEmpty) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(prefsKey, encode(meds));
    }
  }

  static Future<MedicationLog> loadLog() async {
    final prefs = await SharedPreferences.getInstance();
    return MedicationLog.decode(prefs.getString(logPrefsKey));
  }

  static Future<void> saveLog(MedicationLog log) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(logPrefsKey, log.encode());
  }
}

/// جرعات يوم واحد مرتبة بالوقت.
List<DoseOccurrence> dosesOn(List<Medication> meds, DateTime day) {
  final doses = <DoseOccurrence>[
    for (final med in meds)
      if (med.occursOn(day))
        for (final minutes in med.timesMinutes)
          DoseOccurrence(
            med,
            DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60),
          ),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return doses;
}

/// ملخص التزام آخر [days] يومًا شاملًا اليوم: الجرعات الماضية فقط
/// تُحسب (القادمة اليوم ليست فائتة)، بلا نسبة نجاح/فشل عقابية —
/// أرقام هادئة: مجدولة/أُخذت/تُخطيت/بلا تأكيد.
({int scheduled, int taken, int skipped, int unconfirmed}) medicationAdherence(
  List<Medication> meds,
  MedicationLog log, {
  required DateTime now,
  int days = 7,
}) {
  var scheduled = 0, taken = 0, skipped = 0, unconfirmed = 0;
  for (var offset = 0; offset < days; offset++) {
    final day = DateTime(now.year, now.month, now.day - offset);
    for (final dose in dosesOn(meds, day)) {
      if (dose.at.isAfter(now)) continue;
      // جرعة قبل إنشاء الدواء لا تُحسب عليه بأثر رجعي.
      if (dose.at.millisecondsSinceEpoch < dose.medication.createdAtMs) {
        continue;
      }
      scheduled++;
      switch (log.statusOf(dose)) {
        case DoseStatus.taken:
          taken++;
        case DoseStatus.skipped:
          skipped++;
        case null:
          unconfirmed++;
      }
    }
  }
  return (
    scheduled: scheduled,
    taken: taken,
    skipped: skipped,
    unconfirmed: unconfirmed,
  );
}

/// خطة تذكيرات نقية: لكل جرعة قادمة بلا تأكيد تذكير في وقتها،
/// وتنبيه فوات بعد [missedAfterMinutes] إن لم تُؤكَّد. التأكيد من
/// الشاشة يعيد المزامنة (cancelAll + جدولة) فيُلغى تنبيه الفوات
/// فعليًا. سقف إجمالي يحمي حدّ منبهات النظام: الأقرب أولًا.
List<({DoseOccurrence dose, DateTime notifyAt, bool missed})>
    medicationReminderPlan(
  List<Medication> meds,
  MedicationLog log, {
  required DateTime now,
  int daysAhead = 14,
  int missedAfterMinutes = 60,
  int cap = 240,
}) {
  final plan = <({DoseOccurrence dose, DateTime notifyAt, bool missed})>[];
  for (var offset = 0; offset < daysAhead; offset++) {
    final day = DateTime(now.year, now.month, now.day + offset);
    for (final dose in dosesOn(meds, day)) {
      if (log.statusOf(dose) != null) continue;
      if (dose.at.isAfter(now)) {
        plan.add((dose: dose, notifyAt: dose.at, missed: false));
      }
      final missedAt = dose.at.add(Duration(minutes: missedAfterMinutes));
      if (missedAt.isAfter(now)) {
        plan.add((dose: dose, notifyAt: missedAt, missed: true));
      }
    }
  }
  plan.sort((a, b) => a.notifyAt.compareTo(b.notifyAt));
  return plan.take(cap).toList();
}
