import 'package:hijri/hijri_calendar.dart';

enum AlarmProfile { general, study, work, late, travel }

enum AlarmRepeat { once, daily, weekdays, custom, interval, date }

enum AlarmChallenge { none, math, typing, memory }

enum AlarmVibration { off, light, strong, pulse }

class FoxAlarm {
  const FoxAlarm({
    required this.id,
    required this.hour,
    required this.minute,
    this.label = '',
    this.enabled = true,
    this.profile = AlarmProfile.general,
    this.repeat = AlarmRepeat.once,
    this.weekdays = const {7, 1, 2, 3, 4},
    this.intervalDays = 2,
    this.anchorDate,
    this.specificDate,
    this.soundId = 'marimba_morning',
    this.gradualVolume = true,
    this.volumePct = 100,
    this.sunrise = true,
    this.vibration = AlarmVibration.pulse,
    this.snoozeMinutes = 5,
    this.snoozeMax = 3,
    this.challenge = AlarmChallenge.none,
    this.wakeConfirmation = false,
    this.skipHolidays = false,
    this.skipNextDate,
  });

  final String id;
  final int hour;
  final int minute;
  final String label;
  final bool enabled;
  final AlarmProfile profile;
  final AlarmRepeat repeat;
  final Set<int> weekdays; // DateTime.weekday: Mon=1..Sun=7
  final int intervalDays;
  final DateTime? anchorDate;
  final DateTime? specificDate;
  final String soundId;
  final bool gradualVolume;
  final int volumePct;
  final bool sunrise;
  final AlarmVibration vibration;
  final int snoozeMinutes;
  final int snoozeMax;
  final AlarmChallenge challenge;
  final bool wakeConfirmation;
  final bool skipHolidays;
  final DateTime? skipNextDate;

  FoxAlarm copyWith({
    String? id,
    int? hour,
    int? minute,
    String? label,
    bool? enabled,
    AlarmProfile? profile,
    AlarmRepeat? repeat,
    Set<int>? weekdays,
    int? intervalDays,
    DateTime? anchorDate,
    DateTime? specificDate,
    String? soundId,
    bool? gradualVolume,
    int? volumePct,
    bool? sunrise,
    AlarmVibration? vibration,
    int? snoozeMinutes,
    int? snoozeMax,
    AlarmChallenge? challenge,
    bool? wakeConfirmation,
    bool? skipHolidays,
    DateTime? skipNextDate,
    bool clearSkipNext = false,
    bool clearAnchor = false,
  }) => FoxAlarm(
    id: id ?? this.id,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    label: label ?? this.label,
    enabled: enabled ?? this.enabled,
    profile: profile ?? this.profile,
    repeat: repeat ?? this.repeat,
    weekdays: weekdays ?? this.weekdays,
    intervalDays: intervalDays ?? this.intervalDays,
    anchorDate: clearAnchor ? null : (anchorDate ?? this.anchorDate),
    specificDate: specificDate ?? this.specificDate,
    soundId: soundId ?? this.soundId,
    gradualVolume: gradualVolume ?? this.gradualVolume,
    volumePct: volumePct ?? this.volumePct,
    sunrise: sunrise ?? this.sunrise,
    vibration: vibration ?? this.vibration,
    snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
    snoozeMax: snoozeMax ?? this.snoozeMax,
    challenge: challenge ?? this.challenge,
    wakeConfirmation: wakeConfirmation ?? this.wakeConfirmation,
    skipHolidays: skipHolidays ?? this.skipHolidays,
    skipNextDate: clearSkipNext ? null : (skipNextDate ?? this.skipNextDate),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'label': label,
    'enabled': enabled,
    'profile': profile.name,
    'repeat': repeat.name,
    'weekdays': weekdays.toList()..sort(),
    'intervalDays': intervalDays,
    'anchorDate': anchorDate?.toIso8601String(),
    'specificDate': specificDate?.toIso8601String(),
    'soundId': soundId,
    'gradualVolume': gradualVolume,
    'volumePct': volumePct,
    'sunrise': sunrise,
    'vibration': vibration.name,
    'snoozeMinutes': snoozeMinutes,
    'snoozeMax': snoozeMax,
    'challenge': challenge.name,
    'wakeConfirmation': wakeConfirmation,
    'skipHolidays': skipHolidays,
    'skipNextDate': skipNextDate?.toIso8601String(),
  };

  static FoxAlarm? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = '${raw['id'] ?? ''}';
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(id)) return null;
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((e) => e.name == name).firstOrNull ?? fallback;
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final days = <int>{
      for (final d in (raw['weekdays'] as List? ?? const []))
        if (d is num && d.toInt() >= 1 && d.toInt() <= 7) d.toInt(),
    };
    return FoxAlarm(
      id: id,
      hour: ((raw['hour'] as num?)?.toInt() ?? 7).clamp(0, 23),
      minute: ((raw['minute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      label: '${raw['label'] ?? ''}'.trim(),
      enabled: raw['enabled'] != false,
      profile: pick(AlarmProfile.values, raw['profile'], AlarmProfile.general),
      repeat: pick(AlarmRepeat.values, raw['repeat'], AlarmRepeat.once),
      weekdays: days.isEmpty ? const {7, 1, 2, 3, 4} : days,
      intervalDays: ((raw['intervalDays'] as num?)?.toInt() ?? 2).clamp(2, 30),
      anchorDate: date(raw['anchorDate']),
      specificDate: date(raw['specificDate']),
      soundId: switch ('${raw['soundId'] ?? 'marimba_morning'}') {
        // أصوات قديمة محذوفة تُرحَّل للمدمج الجديد.
        'classic_digital' ||
        'twin_bell' ||
        'rapid_beep' ||
        'two_tone' ||
        'heavy_buzzer' => 'marimba_morning',
        final id => id,
      },
      gradualVolume: raw['gradualVolume'] != false,
      volumePct: ((raw['volumePct'] as num?)?.toInt() ?? 100).clamp(10, 100),
      sunrise: raw['sunrise'] != false,
      vibration: pick(
        AlarmVibration.values,
        raw['vibration'],
        AlarmVibration.pulse,
      ),
      snoozeMinutes: ((raw['snoozeMinutes'] as num?)?.toInt() ?? 5).clamp(
        1,
        30,
      ),
      snoozeMax: ((raw['snoozeMax'] as num?)?.toInt() ?? 3).clamp(0, 10),
      challenge: pick(
        AlarmChallenge.values,
        raw['challenge'],
        AlarmChallenge.none,
      ),
      wakeConfirmation: raw['wakeConfirmation'] == true,
      skipHolidays: raw['skipHolidays'] == true,
      skipNextDate: date(raw['skipNextDate']),
    );
  }
}

class AlarmSettings {
  const AlarmSettings({
    this.vacationUntil,
    this.customSkipDates = const {},
    this.bedtimeEnabled = false,
    this.bedtimeHours = 7.5,
    this.skipHolidays = false,
  });
  final DateTime? vacationUntil;
  final Set<String> customSkipDates; // yyyy-mm-dd
  final bool bedtimeEnabled;
  final double bedtimeHours;
  final bool skipHolidays;

  AlarmSettings copyWith({
    DateTime? vacationUntil,
    bool clearVacation = false,
    Set<String>? customSkipDates,
    bool? bedtimeEnabled,
    double? bedtimeHours,
    bool? skipHolidays,
  }) => AlarmSettings(
    vacationUntil: clearVacation ? null : (vacationUntil ?? this.vacationUntil),
    customSkipDates: customSkipDates ?? this.customSkipDates,
    bedtimeEnabled: bedtimeEnabled ?? this.bedtimeEnabled,
    bedtimeHours: bedtimeHours ?? this.bedtimeHours,
    skipHolidays: skipHolidays ?? this.skipHolidays,
  );

  Map<String, Object?> toJson() => {
    'vacationUntil': vacationUntil?.toIso8601String(),
    'customSkipDates': customSkipDates.toList()..sort(),
    'bedtimeEnabled': bedtimeEnabled,
    'bedtimeHours': bedtimeHours,
    'skipHolidays': skipHolidays,
  };

  static AlarmSettings fromJson(Object? raw) {
    if (raw is! Map) return const AlarmSettings();
    return AlarmSettings(
      vacationUntil: raw['vacationUntil'] is String
          ? DateTime.tryParse(raw['vacationUntil'] as String)
          : null,
      customSkipDates: {
        for (final d in (raw['customSkipDates'] as List? ?? const []))
          if (d is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d)) d,
      },
      bedtimeEnabled: raw['bedtimeEnabled'] == true,
      // قديمًا كان عددًا صحيحًا + نصف ساعة عند الحساب.
      bedtimeHours: switch (raw['bedtimeHours']) {
        final int h => (h + 0.5).clamp(6.5, 8.5),
        final num h => h.toDouble().clamp(6.5, 8.5),
        _ => 7.5,
      },
      skipHolidays: raw['skipHolidays'] == true,
    );
  }
}

class AlarmHistoryEvent {
  const AlarmHistoryEvent({
    required this.alarmId,
    required this.atMs,
    required this.action,
    this.snoozeCount = 0,
  });
  final String alarmId;
  final int atMs;
  final String action; // stopped|snoozed|confirmed|missed
  final int snoozeCount;
  Map<String, Object?> toJson() => {
    'alarmId': alarmId,
    'atMs': atMs,
    'action': action,
    'snoozeCount': snoozeCount,
  };
  static AlarmHistoryEvent? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = (raw['atMs'] as num?)?.toInt() ?? 0;
    final action = '${raw['action'] ?? ''}';
    if (at <= 0 ||
        !{'stopped', 'snoozed', 'confirmed', 'missed'}.contains(action)) {
      return null;
    }
    return AlarmHistoryEvent(
      alarmId: '${raw['alarmId'] ?? ''}',
      atMs: at,
      action: action,
      snoozeCount: ((raw['snoozeCount'] as num?)?.toInt() ?? 0).clamp(0, 10),
    );
  }
}

DateTime alarmDateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
String alarmDayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// عطلات مصر: الثابتة ميلاديًا + الهجرية بحساب تقويم أم القرى
/// المتاح في التطبيق. قد تتحرك الرسمية بقرار حكومي/رؤية، لذلك
/// التخطي اختياري لكل منبّه ولا يُفرض أبدًا.
bool isEgyptHoliday(DateTime date) {
  final d = alarmDateOnly(date);
  const fixed = {(1, 7), (1, 25), (4, 25), (5, 1), (6, 30), (7, 23), (10, 6)};
  if (fixed.contains((d.month, d.day))) return true;
  final h = HijriCalendar.fromDate(d);
  // عيد الفطر ١-٣ شوال، عيد الأضحى ١٠-١٣ ذي الحجة، رأس السنة
  // الهجرية، المولد النبوي ١٢ ربيع الأول.
  return (h.hMonth == 10 && h.hDay <= 3) ||
      (h.hMonth == 12 && h.hDay >= 10 && h.hDay <= 13) ||
      (h.hMonth == 1 && h.hDay == 1) ||
      (h.hMonth == 3 && h.hDay == 12);
}

/// فرق أيام تقويمي صرف: طرح منتصفَي ليل محليين عبر انتقال
/// التوقيت الصيفي يعطي ٢٣/٢٥ ساعة فينزاح نمط «كل كذا يوم».
int _calendarDayDiff(DateTime a, DateTime b) => DateTime.utc(
  a.year,
  a.month,
  a.day,
).difference(DateTime.utc(b.year, b.month, b.day)).inDays;

bool _matchesDay(FoxAlarm alarm, DateTime day, DateTime startDay) {
  final d = alarmDateOnly(day);
  return switch (alarm.repeat) {
    // «مرة واحدة» موعدها يوم واحد محدد (anchorDate يُثبَّت عند
    // الحفظ): بلا تثبيت كان كل يوم يطابق فيتجدّد المنبّه يوميًا
    // بعد رنينه عند أول مزامنة. بلا مرساة (بيانات قديمة) أول يوم
    // قادم فقط هو الموعد، لا كل يوم.
    AlarmRepeat.once =>
      alarm.anchorDate != null
          ? alarmDateOnly(alarm.anchorDate!) == d
          : d == startDay ||
                _calendarDayDiff(d, startDay) == 1 &&
                    !DateTime(
                      startDay.year,
                      startDay.month,
                      startDay.day,
                      alarm.hour,
                      alarm.minute,
                    ).isAfter(day),
    AlarmRepeat.daily => true,
    AlarmRepeat.weekdays => alarm.weekdays.contains(d.weekday),
    AlarmRepeat.custom => alarm.weekdays.contains(d.weekday),
    AlarmRepeat.interval => () {
      // بلا مرساة كان anchor=d فيطابق كل يوم (يومي متنكّر).
      final anchor = alarmDateOnly(alarm.anchorDate ?? startDay);
      final diff = _calendarDayDiff(d, anchor);
      return diff >= 0 && diff % alarm.intervalDays == 0;
    }(),
    AlarmRepeat.date =>
      alarm.specificDate != null && alarmDateOnly(alarm.specificDate!) == d,
  };
}

/// تثبيت يوم موعد «مرة واحدة» عند الحفظ/التفعيل: اليوم إن لم
/// يمرّ الوقت، وإلا الغد. بعدها لا يزحف الموعد مهما تأخر فتح
/// التطبيق أو أُعيدت المزامنة.
///
/// مرساة قائمة لا تُزحزح أبدًا، حتى لو مرّ موعدها: حفظ أي منبّه
/// آخر أثناء رنين «مرة واحدة» أو غفوته كان يعيد تثبيتها للغد
/// فترنّ كل يوم. إعادة التفعيل الصريحة لمنبّه منتهٍ تمسح
/// المرساة أولًا (مفتاح التفعيل في القائمة) فتُحسب من جديد.
FoxAlarm anchorOnceAlarm(FoxAlarm alarm, {DateTime? now}) {
  if (alarm.repeat != AlarmRepeat.once || !alarm.enabled) return alarm;
  if (alarm.anchorDate != null) return alarm;
  final start = now ?? DateTime.now();
  final today = DateTime(
    start.year,
    start.month,
    start.day,
    alarm.hour,
    alarm.minute,
  );
  final intended = today.isAfter(start)
      ? today
      : DateTime(
          start.year,
          start.month,
          start.day + 1,
          alarm.hour,
          alarm.minute,
        );
  return alarm.copyWith(anchorDate: alarmDateOnly(intended));
}

/// هل انتهى منبّه «مرة واحدة»/بتاريخ ويجب إطفاؤه؟ ينتهي بحدث
/// رنين فعلي من النظام الأصلي (إيقاف/غفوة/فوات/تأكيد) مهما
/// كان يومه، أو بمرور موعده بأكثر من مهلة الرنين المتأخر
/// (١٥ دقيقة: جهاز كان مغلقًا فيرنّ فور إقلاعه). داخل المهلة
/// لا يُطفأ قبل أن يرنّ، وإلا ألغت المزامنة رنينه المتأخر.
bool isOneShotAlarmFinished(
  FoxAlarm alarm, {
  required DateTime now,
  Set<String> finishedIds = const {},
}) {
  if (alarm.repeat != AlarmRepeat.once && alarm.repeat != AlarmRepeat.date) {
    return false;
  }
  if (finishedIds.contains(alarm.id)) return true;
  final intendedDay = alarm.repeat == AlarmRepeat.once
      ? alarm.anchorDate
      : alarm.specificDate;
  if (intendedDay == null) return false;
  final intended = DateTime(
    intendedDay.year,
    intendedDay.month,
    intendedDay.day,
    alarm.hour,
    alarm.minute,
  );
  return intended.isBefore(now.subtract(const Duration(minutes: 15)));
}

/// حارس منتقي التاريخ: قيمة ماضية/بعيدة من نسخة مستعادة أو
/// منبّه منتهٍ خارج [first, last] كانت تُسقط showDatePicker
/// بتأكيد (assertion) بدل فتحه. تُحصر القيمة داخل النطاق.
DateTime clampAlarmPickerDate(
  DateTime? value, {
  required DateTime first,
  required DateTime last,
  required DateTime fallback,
}) {
  final firstDay = alarmDateOnly(first);
  final lastDay = alarmDateOnly(last);
  var day = alarmDateOnly(value ?? fallback);
  if (day.isBefore(firstDay)) day = firstDay;
  if (day.isAfter(lastDay)) day = lastDay;
  return day;
}

/// مواعيد المنبّه القادمة فعليًا بعد تطبيق الإجازة والتخطي
/// والعطلات. تُولَّد دفعة مستقبلية للنظام الأصلي حتى يرنّ بعد
/// إعادة التشغيل ولو لم يُفتح التطبيق مدة طويلة.
List<DateTime> alarmOccurrences(
  FoxAlarm alarm,
  AlarmSettings settings, {
  DateTime? now,
  int maxCount = 60,
  int horizonDays = 370,
}) {
  if (!alarm.enabled) return const [];
  final start = now ?? DateTime.now();
  final startDay = alarmDateOnly(start);
  final out = <DateTime>[];
  for (
    var offset = 0;
    offset <= horizonDays && out.length < maxCount;
    offset++
  ) {
    // بناء بالمكوّنات لا بإضافة ٢٤ ساعة مطلقة: عشية انتهاء
    // التوقيت الصيفي كانت الإضافة تعود لليوم نفسه ٢٣:٠٠ فيتكرر
    // اليوم ويضيع موعد من الدفعة.
    final day = DateTime(start.year, start.month, start.day + offset);
    if (alarm.repeat == AlarmRepeat.date &&
        alarm.specificDate != null &&
        day.isAfter(alarmDateOnly(alarm.specificDate!))) {
      break;
    }
    if (alarm.repeat == AlarmRepeat.once &&
        alarm.anchorDate != null &&
        day.isAfter(alarmDateOnly(alarm.anchorDate!))) {
      break;
    }
    if (!_matchesDay(alarm, day, startDay)) continue;
    final when = DateTime(
      day.year,
      day.month,
      day.day,
      alarm.hour,
      alarm.minute,
    );
    if (!when.isAfter(start)) continue;
    final repeating =
        alarm.repeat != AlarmRepeat.once && alarm.repeat != AlarmRepeat.date;
    if (repeating &&
        settings.vacationUntil != null &&
        !day.isAfter(alarmDateOnly(settings.vacationUntil!))) {
      continue;
    }
    if (alarm.skipNextDate != null &&
        alarmDateOnly(alarm.skipNextDate!) == day) {
      continue;
    }
    // يوم خاص أضافه المستخدم صراحة في «نظامي» يُتخطّى دائمًا؛
    // مفتاح العطلات للعطلات الرسمية وحدها. قبلها كان اليوم
    // الخاص صامتًا ما لم يُفعَّل مفتاح العطلات لكل منبّه.
    if (settings.customSkipDates.contains(alarmDayKey(day))) continue;
    if ((alarm.skipHolidays || settings.skipHolidays) && isEgyptHoliday(day)) {
      continue;
    }
    out.add(when);
    if (alarm.repeat == AlarmRepeat.once || alarm.repeat == AlarmRepeat.date) {
      break;
    }
  }
  return out;
}

DateTime? nextAlarmOccurrence(
  FoxAlarm alarm,
  AlarmSettings settings, {
  DateTime? now,
}) {
  final list = alarmOccurrences(alarm, settings, now: now, maxCount: 1);
  return list.isEmpty ? null : list.first;
}
