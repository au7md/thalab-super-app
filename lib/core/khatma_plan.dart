import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// خطة الختمة والورد اليومي: حسابات نقية + تخزين.
///
/// عدد الصفحات 604 هو ترقيم المصحف المدني المعتمد أصلًا في التطبيق
/// (قارئ المصحف `quran_reader.dart` وشاشة المصحف يتعاملان مع 604 صفحة
/// في كل مكان: التنزيل دون اتصال، حدّ الانتقال لصفحة، ونسبة الإتمام)،
/// فلا رقم جديد مخترع هنا.
///
/// التخزين: مفتاح جديد واحد [KhatmaPlanStore.storageKey] فيه JSON الخطة
/// (الوضع، الهدف، تاريخ البدء، خط الأساس، وسجل الصفحات اليومي).
/// تقدّم الصفحات نفسه يبقى في المفاتيح القديمة كما هو
/// (`quran_completed_pages` و`khatmah_pages_read`) حتى لا ينكسر أي قارئ
/// آخر (بطاقة رفيق، وضع رمضان، النسخ الاحتياطي). وهدف الأيام القديم
/// `khatmah_goal_days` يُقرأ عند الترحيل ويُكتب محدّثًا عند كل حفظ
/// توافقًا مع أي قارئ قديم.
///
/// النسخ الاحتياطي: المفتاح الجديد تقدم مستخدم عادي لا سرّ فيه، واسمه
/// لا يطابق مرشّح الأسرار في `backup_prefs.dart`، فيدخل النسخة
/// الاحتياطية تلقائيًا كسائر تقدم القراءة — وهو المطلوب حتى تنتقل
/// الخطة والسلسلة مع المستخدم لجهاز آخر.

/// إجمالي صفحات المصحف بترقيمه المدني (انظر التعليق أعلى الملف).
const int kMushafTotalPages = 604;

/// طريقة تحديد الورد: بمدة مستهدفة بالأيام، أو بعدد صفحات يوميًا.
enum KhatmaPlanMode { days, pagesPerDay }

/// حالة الإيقاع مقارنة بما كان متوقعًا قبل اليوم.
enum KhatmaPace { ahead, onTrack, behind, notStarted, finished }

class KhatmaPlan {
  final KhatmaPlanMode mode;

  /// المدة المستهدفة بالأيام (وضع [KhatmaPlanMode.days]).
  final int goalDays;

  /// الصفحات اليومية المختارة (وضع [KhatmaPlanMode.pagesPerDay]).
  final int customPagesPerDay;

  /// يوم بدء الخطة الحالية (تاريخ فقط)، أو null إن لم تبدأ بعد —
  /// لا نخترع تاريخ بدء لمستخدم عنده تقدم قديم قبل وجود الخطة.
  final DateTime? startDate;

  /// عدد الصفحات المنجزة لحظة بدء الخطة، حتى لا يُحسب تقدم سابق
  /// للخطة على إيقاعها ولا يبدو المستخدم متأخرًا فور اختيار هدف.
  final int baselinePages;

  /// صفحات أُتمّت في كل يوم: مفتاح `yyyy-MM-dd` وقيمة عدد الصفحات.
  /// يُبنى من إتمام الصفحات في القارئ؛ الأيام قبل وجود الخطة لا سجل
  /// لها ولا تُخترع.
  final Map<String, int> dailyLog;

  const KhatmaPlan({
    this.mode = KhatmaPlanMode.days,
    this.goalDays = 30,
    this.customPagesPerDay = 20,
    this.startDate,
    this.baselinePages = 0,
    this.dailyLog = const {},
  });

  /// خيارات المدة المعروضة (تشمل 7/15/30/60 القديمة وتضيف 90).
  static const List<int> dayOptions = [7, 15, 30, 60, 90];

  /// خيارات الصفحات اليومية المعروضة.
  static const List<int> pagesPerDayOptions = [2, 4, 5, 10, 20];

  /// صفحات الورد اليومي لختمة في [days] يومًا، مقربة لأعلى حتى
  /// تنتهي الختمة داخل المدة لا بعدها.
  static int pagesPerDayForDays(int days) {
    final safeDays = days < 1 ? 1 : days;
    return (kMushafTotalPages / safeDays).ceil();
  }

  /// أيام ختمة كاملة بمعدل [pagesPerDay] صفحة يوميًا.
  static int daysForPagesPerDay(int pagesPerDay) {
    final safe = pagesPerDay < 1 ? 1 : pagesPerDay;
    return (kMushafTotalPages / safe).ceil();
  }

  /// الورد اليومي الفعلي حسب الوضع الحالي.
  int get pagesPerDay => mode == KhatmaPlanMode.days
      ? pagesPerDayForDays(goalDays)
      : (customPagesPerDay < 1 ? 1 : customPagesPerDay);

  /// مدة ختمة كاملة من الصفر بالمعدل الحالي.
  int get totalDays => daysForPagesPerDay(pagesPerDay);

  static int remainingPages(int donePages) =>
      (kMushafTotalPages - donePages).clamp(0, kMushafTotalPages);

  static double progressFraction(int donePages) =>
      (donePages / kMushafTotalPages).clamp(0.0, 1.0).toDouble();

  /// أيام متبقية بالمعدل الحالي إن قُرئ ورد اليوم كاملًا من اليوم.
  int daysLeft(int donePages) {
    final remaining = remainingPages(donePages);
    if (remaining == 0) return 0;
    return (remaining / pagesPerDay).ceil();
  }

  /// تاريخ الإتمام المتوقع إن استمر المعدل من اليوم (ورد اليوم محسوب).
  DateTime? expectedFinishDate(DateTime today, int donePages) {
    final left = daysLeft(donePages);
    if (left == 0) return null;
    return dateOnly(today).add(Duration(days: left - 1));
  }

  /// تاريخ الإتمام المخطط من يوم البدء وخط الأساس، أو null بلا بدء.
  DateTime? get plannedFinishDate {
    final start = startDate;
    if (start == null) return null;
    final remainingAtStart = remainingPages(baselinePages);
    if (remainingAtStart == 0) return dateOnly(start);
    final days = (remainingAtStart / pagesPerDay).ceil();
    return dateOnly(start).add(Duration(days: days - 1));
  }

  /// ما كان متوقعًا إنجازه قبل بداية اليوم حسب الخطة.
  /// null إن لم تبدأ الخطة بعد.
  int? expectedBeforeToday(DateTime today) {
    final start = startDate;
    if (start == null) return null;
    final elapsed = dateOnly(today).difference(dateOnly(start)).inDays;
    if (elapsed <= 0) return baselinePages.clamp(0, kMushafTotalPages);
    return (baselinePages + elapsed * pagesPerDay).clamp(0, kMushafTotalPages);
  }

  /// الفرق بين المنجز والمتوقع قبل اليوم: موجب متقدم، سالب متأخر.
  int? paceDeltaPages(DateTime today, int donePages) {
    final expected = expectedBeforeToday(today);
    if (expected == null) return null;
    return donePages - expected;
  }

  KhatmaPace pace(DateTime today, int donePages) {
    if (remainingPages(donePages) == 0) return KhatmaPace.finished;
    final delta = paceDeltaPages(today, donePages);
    if (delta == null) return KhatmaPace.notStarted;
    if (delta >= pagesPerDay) return KhatmaPace.ahead;
    if (delta >= 0) return KhatmaPace.onTrack;
    return KhatmaPace.behind;
  }

  /// صفحات أُتمّت اليوم حسب السجل.
  int pagesOn(DateTime day) => dailyLog[dateKey(day)] ?? 0;

  /// ما تبقى من ورد اليوم (لا ينقص عن صفر مهما تجاوز المستخدم الهدف).
  int todayRemaining(DateTime today) {
    final left = pagesPerDay - pagesOn(today);
    return left < 0 ? 0 : left;
  }

  /// سلسلة أيام متتالية فيها قراءة، تنتهي اليوم أو أمس — عدم قراءة
  /// اليوم بعدُ لا يكسر سلسلة الأمس.
  int streak(DateTime today) {
    var cursor = dateOnly(today);
    if (pagesOn(cursor) <= 0) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (pagesOn(cursor) <= 0) return 0;
    }
    var count = 0;
    while (pagesOn(cursor) > 0) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// نطاق ورد اليوم: من أول صفحة غير منجزة بطول الورد اليومي،
  /// مقصوصًا عند آخر صفحة. null عند اكتمال الختمة.
  ({int start, int end})? wirdRange(Set<String> completedPages) {
    int? start;
    for (var p = 1; p <= kMushafTotalPages; p++) {
      if (!completedPages.contains('$p')) {
        start = p;
        break;
      }
    }
    if (start == null) return null;
    final end = (start + pagesPerDay - 1).clamp(start, kMushafTotalPages);
    return (start: start, end: end);
  }

  /// خطة جديدة الهدف تبدأ اليوم من التقدم الحالي كخط أساس،
  /// مع الاحتفاظ بسجل الأيام (السلسلة لا تُمسح بتغيير الهدف).
  KhatmaPlan restarted({
    required KhatmaPlanMode mode,
    required int goalDays,
    required int customPagesPerDay,
    required DateTime today,
    required int donePages,
  }) {
    return KhatmaPlan(
      mode: mode,
      goalDays: goalDays,
      customPagesPerDay: customPagesPerDay,
      startDate: dateOnly(today),
      baselinePages: donePages.clamp(0, kMushafTotalPages),
      dailyLog: dailyLog,
    );
  }

  /// نسخة بسجل محدّث بعد إتمام/إلغاء صفحة اليوم.
  /// الإلغاء ينقص من سجل اليوم فقط ولا يصنع قيمًا سالبة،
  /// والسجل يُقصّ عند آخر 366 يومًا حتى لا ينمو بلا حد.
  KhatmaPlan withRecordedDelta(DateTime day, int delta) {
    final key = dateKey(day);
    final next = Map<String, int>.from(dailyLog);
    final value = (next[key] ?? 0) + delta;
    if (value <= 0) {
      next.remove(key);
    } else {
      next[key] = value;
    }
    final cutoff = dateKey(dateOnly(day).subtract(const Duration(days: 366)));
    next.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    return KhatmaPlan(
      mode: mode,
      goalDays: goalDays,
      customPagesPerDay: customPagesPerDay,
      startDate: startDate,
      baselinePages: baselinePages,
      dailyLog: next,
    );
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'mode': mode.name,
        'goalDays': goalDays,
        'customPagesPerDay': customPagesPerDay,
        'startDate': startDate == null ? null : dateKey(startDate!),
        'baselinePages': baselinePages,
        'dailyLog': dailyLog,
      };

  String encode() => jsonEncode(toJson());

  /// فكّ متسامح: أي قيمة فاسدة ترجع للافتراضي بدل كسر الشاشة،
  /// لأن مصدرها قد يكون نسخة احتياطية معدّلة يدويًا.
  static KhatmaPlan decode(String? raw, {int legacyGoalDays = 30}) {
    final fallback = KhatmaPlan(
      goalDays: legacyGoalDays < 1 ? 30 : legacyGoalDays,
    );
    if (raw == null || raw.isEmpty) return fallback;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return fallback;
      int intOf(Object? v, int dflt) => v is num ? v.toInt() : dflt;
      final log = <String, int>{};
      final rawLog = map['dailyLog'];
      if (rawLog is Map) {
        for (final e in rawLog.entries) {
          final k = '${e.key}';
          final v = e.value;
          if (parseDateKey(k) != null && v is num && v > 0) {
            log[k] = v.toInt();
          }
        }
      }
      final startRaw = map['startDate'];
      return KhatmaPlan(
        mode: map['mode'] == KhatmaPlanMode.pagesPerDay.name
            ? KhatmaPlanMode.pagesPerDay
            : KhatmaPlanMode.days,
        goalDays: intOf(map['goalDays'], fallback.goalDays).clamp(1, 3650),
        customPagesPerDay:
            intOf(map['customPagesPerDay'], 20).clamp(1, kMushafTotalPages),
        startDate: startRaw is String ? parseDateKey(startRaw) : null,
        baselinePages:
            intOf(map['baselinePages'], 0).clamp(0, kMushafTotalPages),
        dailyLog: log,
      );
    } catch (_) {
      return fallback;
    }
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime? parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    final date = DateTime(y, m, d);
    // DateTime يلفّ القيم الخارجة عن النطاق (شهر 13 يصبح يناير التالي)؛
    // نرفض أي مفتاح لا يطابق نفسه بعد البناء.
    if (date.year != y || date.month != m || date.day != d) return null;
    return date;
  }
}

/// قراءة/حفظ الخطة في SharedPreferences.
abstract final class KhatmaPlanStore {
  /// المفتاح الجديد الوحيد لهذه الوحدة (يدخل النسخ الاحتياطي،
  /// انظر التعليق أعلى الملف).
  static const String storageKey = 'khatma_plan_v1';

  /// هدف الأيام القديم قبل وجود الخطة؛ يُقرأ للترحيل ويُبقى محدّثًا.
  static const String legacyGoalDaysKey = 'khatmah_goal_days';

  static KhatmaPlan load(SharedPreferences prefs) {
    return KhatmaPlan.decode(
      prefs.getString(storageKey),
      legacyGoalDays: prefs.getInt(legacyGoalDaysKey) ?? 30,
    );
  }

  static Future<void> save(SharedPreferences prefs, KhatmaPlan plan) async {
    await prefs.setString(storageKey, plan.encode());
    // توافق خلفي: أي قارئ قديم لهدف الأيام يرى مدة الخطة الحالية.
    await prefs.setInt(legacyGoalDaysKey, plan.totalDays);
  }

  /// تسجيل إتمام (+1) أو إلغاء إتمام (-1) صفحة في سجل اليوم.
  /// أول صفحة تُتمّ بلا خطة بادئة تبدأ الخطة من اليوم وخط أساسها
  /// التقدم قبل هذه الصفحة، حتى يعمل الإيقاع من أول استخدام.
  static Future<KhatmaPlan> recordPageDelta(
    SharedPreferences prefs, {
    required int delta,
    required int donePagesBefore,
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now();
    var plan = load(prefs);
    if (plan.startDate == null && delta > 0) {
      plan = plan.restarted(
        mode: plan.mode,
        goalDays: plan.goalDays,
        customPagesPerDay: plan.customPagesPerDay,
        today: today,
        donePages: donePagesBefore,
      );
    }
    plan = plan.withRecordedDelta(today, delta);
    await save(prefs, plan);
    return plan;
  }
}
