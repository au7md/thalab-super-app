// «صدقة جارية» في رفيق جنب «رفيقي» (نُقلت من المزيد بقرار
// أحمد 2026-12-23): بذرة خير يومية مصنفة بطابع لوني خفيف
// متنوع كأبواب رفيق، مع بديلين حقيقيين من أفكار أخرى يقدر
// يختار منهما ويُسجَّل اختياره فعلًا، وحفظ البذرة نيةً،
// وتقدم أسبوعي وأثر مصنف بعدّات حقيقية من السجل
// وحده — بلا قائمة سجل تكرر طريق الأسبوع، وبلا صفّي تذكير
// يكرران الوقت. لا جمع تبرعات ولا روابط دفع ولا عدّاد
// «آمين» (حُذف نهائيًا بقراره).
//
// مفاتيح الحفظ: more_sadaqah_* كما هي (نية/استمرارية/إجمالي/
// آخر يوم/تذكير) حفاظًا على بيانات المستخدم، ويُضاف سجل الأثر
// more_sadaqah_done_log (يوم -> رقم الفكرة) وكلها في قائمة سماح
// النسخ الاحتياطي. التذكير اليومي واحد بمعرّف 508 تجدوله خدمة
// إشعارات رفيق (syncSadaqahReminder)؛ الشاشة لا تجدول بنفسها.
//
// آلية الافتراضي: التذكير مفعّل ٨ صباحًا لمن لم يغيّره قط — غياب
// مفتاح more_sadaqah_reminder_enabled يعني «لم يُلمس» فيُقرأ
// مفعّلًا، وغياب الساعة يعني ٨. أي تبديل صريح يكتب المفتاح
// فيُحترم كما هو. أول فتح بلا مفتاح يطلب مزامنة الجدولة فورًا.
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/haptics.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../more/more_corner_design.dart';

/// مفاتيح الحفظ الموحّدة (SharedPreferences).
abstract final class SadaqahPrefs {
  static const intention = 'more_sadaqah_intention';
  static const streakDays = 'more_sadaqah_streak_days';
  static const totalDays = 'more_sadaqah_total_days';
  static const lastDoneDate = 'more_sadaqah_last_done_date';
  static const reminderEnabled = 'more_sadaqah_reminder_enabled';
  static const reminderHour = 'more_sadaqah_reminder_hour';
  static const reminderMinute = 'more_sadaqah_reminder_minute';

  /// سجل الأثر: JSON {yyyy-MM-dd: رقم فكرة اليوم} لأيام الإتمام.
  static const doneLog = 'more_sadaqah_done_log';

  /// اختيار بذرة اليوم قبل الإتمام ويومه، حتى يبقى الاختيار
  /// محفوظًا عند إعادة فتح الشاشة في اليوم نفسه.
  static const selectedIdea = 'more_sadaqah_selected_idea';
  static const selectedDay = 'more_sadaqah_selected_day';
}

/// مفتاح يوم محلي بصيغة yyyy-MM-dd (بلا منطقة زمنية: يوم الجهاز).
String sadaqahDayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

DateTime? _parseDayKey(String? key) {
  if (key == null) return null;
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// فرق أيام تقويمي بين يومين: يُحسب بـ UTC حتى لا يكسره
/// التوقيت الصيفي (يوم القفزة للأمام ٢٣ ساعة محليًا فيقرأ
/// فرق Duration يومًا كاملًا صفرًا).
int _calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// الاستمرارية الفعلية اليوم: تبقى إن كان آخر إتمام اليوم أو أمس،
/// وتنقطع (صفر) إن مرّ يوم كامل بلا إتمام. الإجمالي لا ينقطع أبدًا.
int sadaqahEffectiveStreak({
  required int storedStreak,
  required String? lastDoneDate,
  required DateTime now,
}) {
  final last = _parseDayKey(lastDoneDate);
  if (last == null || storedStreak <= 0) return 0;
  final gap = _calendarDaysBetween(last, now);
  return (gap == 0 || gap == 1) ? storedStreak : 0;
}

/// استمرارية جديدة عند إتمام اليوم: أمس متصل فيزيد، وغيره يبدأ من ١.
int sadaqahNextStreak({
  required int storedStreak,
  required String? lastDoneDate,
  required DateTime now,
}) {
  final last = _parseDayKey(lastDoneDate);
  if (last != null && _calendarDaysBetween(last, now) == 1) {
    return storedStreak + 1;
  }
  return 1;
}

/// أفكار خير يومية متنوعة تدور بيوم السنة — أفعال صغيرة عامة،
/// بلا ادعاءات دينية وبلا أحاديث وبلا جمع تبرعات.
List<String> sadaqahIdeas(AppLocalizations l10n) => [
  l10n.moreSadaqahIdea1,
  l10n.moreSadaqahIdea2,
  l10n.moreSadaqahIdea3,
  l10n.moreSadaqahIdea4,
  l10n.moreSadaqahIdea5,
  l10n.moreSadaqahIdea6,
  l10n.moreSadaqahIdea7,
  l10n.moreSadaqahIdea8,
  l10n.moreSadaqahIdea9,
  l10n.moreSadaqahIdea10,
  l10n.moreSadaqahIdea11,
  l10n.moreSadaqahIdea12,
  l10n.moreSadaqahIdea13,
  l10n.moreSadaqahIdea14,
  l10n.moreSadaqahIdea15,
  l10n.moreSadaqahIdea16,
  l10n.moreSadaqahIdea17,
  l10n.moreSadaqahIdea18,
  l10n.moreSadaqahIdea19,
  l10n.moreSadaqahIdea20,
  l10n.moreSadaqahIdea21,
  l10n.moreSadaqahIdea22,
  l10n.moreSadaqahIdea23,
  l10n.moreSadaqahIdea24,
  l10n.moreSadaqahIdea25,
  l10n.moreSadaqahIdea26,
  l10n.moreSadaqahIdea27,
  l10n.moreSadaqahIdea28,
  l10n.moreSadaqahIdea29,
  l10n.moreSadaqahIdea30,
  l10n.moreSadaqahIdea31,
  l10n.moreSadaqahIdea32,
  l10n.moreSadaqahIdea33,
  l10n.moreSadaqahIdea34,
  l10n.moreSadaqahIdea35,
  l10n.moreSadaqahIdea36,
  l10n.moreSadaqahIdea37,
  l10n.moreSadaqahIdea38,
  l10n.moreSadaqahIdea39,
  l10n.moreSadaqahIdea40,
  l10n.moreSadaqahIdea41,
  l10n.moreSadaqahIdea42,
  l10n.moreSadaqahIdea43,
  l10n.moreSadaqahIdea44,
  l10n.moreSadaqahIdea45,
  l10n.moreSadaqahIdea46,
  l10n.moreSadaqahIdea47,
  l10n.moreSadaqahIdea48,
  l10n.moreSadaqahIdea49,
  l10n.moreSadaqahIdea50,
  l10n.moreSadaqahIdea51,
  l10n.moreSadaqahIdea52,
  l10n.moreSadaqahIdea53,
  l10n.moreSadaqahIdea54,
  l10n.moreSadaqahIdea55,
  l10n.moreSadaqahIdea56,
  l10n.moreSadaqahIdea57,
  l10n.moreSadaqahIdea58,
  l10n.moreSadaqahIdea59,
  l10n.moreSadaqahIdea60,
  l10n.moreSadaqahIdea61,
  l10n.moreSadaqahIdea62,
  l10n.moreSadaqahIdea63,
  l10n.moreSadaqahIdea64,
  l10n.moreSadaqahIdea65,
  l10n.moreSadaqahIdea66,
  l10n.moreSadaqahIdea67,
  l10n.moreSadaqahIdea68,
  l10n.moreSadaqahIdea69,
  l10n.moreSadaqahIdea70,
  l10n.moreSadaqahIdea71,
  l10n.moreSadaqahIdea72,
  l10n.moreSadaqahIdea73,
  l10n.moreSadaqahIdea74,
  l10n.moreSadaqahIdea75,
  l10n.moreSadaqahIdea76,
  l10n.moreSadaqahIdea77,
  l10n.moreSadaqahIdea78,
  l10n.moreSadaqahIdea79,
  l10n.moreSadaqahIdea80,
  l10n.moreSadaqahIdea81,
  l10n.moreSadaqahIdea82,
  l10n.moreSadaqahIdea83,
  l10n.moreSadaqahIdea84,
];

const int sadaqahIdeaCount = 84;

int sadaqahIdeaIndexOfDay(DateTime day) {
  final dayOfYear = _calendarDaysBetween(DateTime(day.year), day);
  return dayOfYear % sadaqahIdeaCount;
}

String sadaqahIdeaOfDay(AppLocalizations l10n, DateTime day) =>
    sadaqahIdeas(l10n)[sadaqahIdeaIndexOfDay(day)];

/// نوع كل فكرة بترتيبها، برقم ثابت:
/// ٠ غرس، ١ صلة رحم، ٢ مساعدة، ٣ إزالة أذى، ٤ علم نافع،
/// ٥ إطعام وسقي، ٦ كلمة طيبة — محاور الخير المترابطة بباقي
/// رفيق. الرقم يربط الاسم واللون والأيقونة وعدّ الأثر المصنف.
int sadaqahIdeaKind(int index) => switch (index % sadaqahIdeaCount) {
  1 || 12 || 25 || 29 || 36 || 43 || 50 || 56 || 57 || 58 || 59 || 60 => 0,
  2 || 14 || 23 || 30 || 37 || 44 || 51 || 61 || 62 || 63 || 64 || 65 => 1,
  66 || 67 || 3 || 7 || 9 || 18 || 19 || 24 || 31 || 38 || 45 || 52 => 2,
  4 || 21 || 26 || 32 || 39 || 46 || 53 || 68 || 69 || 70 || 71 || 72 => 3,
  5 || 10 || 16 || 17 || 27 || 33 || 40 || 47 || 54 || 73 || 74 || 75 => 4,
  8 || 15 || 20 || 34 || 41 || 48 || 55 || 76 || 77 || 78 || 79 || 80 => 5,
  81 || 82 || 83 => 6,
  _ => 6,
};

String sadaqahKindLabel(AppLocalizations l10n, int kind) => switch (kind) {
  0 => l10n.sadaqahKindPlant,
  1 => l10n.sadaqahKindKinship,
  2 => l10n.sadaqahKindHelp,
  3 => l10n.sadaqahKindHarm,
  4 => l10n.sadaqahKindKnowledge,
  5 => l10n.sadaqahKindFeed,
  _ => l10n.sadaqahKindWord,
};

/// بديلا بذرة اليوم: أول فكرتين تاليتين في الدوران من نوعين
/// مختلفين عن بذرة اليوم وعن بعضهما، فالاختيار متنوع فعلًا
/// لا نسخ من النوع نفسه. الإتمام يسجل رقم الفكرة المختارة.
List<int> sadaqahAlternativeIdeas(DateTime day) {
  final today = sadaqahIdeaIndexOfDay(day);
  final kinds = {sadaqahIdeaKind(today)};
  final alternatives = <int>[];
  for (
    var offset = 1;
    offset < sadaqahIdeaCount && alternatives.length < 2;
    offset++
  ) {
    final index = (today + offset) % sadaqahIdeaCount;
    if (kinds.add(sadaqahIdeaKind(index))) alternatives.add(index);
  }
  return alternatives;
}

/// تطبيع بحث عربي خفيف: تشكيل وتطويل وهمزات وتاء مربوطة
/// وألف مقصورة، حتى يجد «سقي» و«سقيا» الفكرة نفسها.
String sadaqahNormalizeSearch(String text) => text
    .replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp(r'[\u0625\u0623\u0622]'), '\u0627')
    .replaceAll('\u0629', '\u0647')
    .replaceAll('\u0649', '\u064a')
    .toLowerCase()
    .trim();

/// تصفح كل الأفكار: بحث نصي وتصنيف نوع معًا، بترتيبها
/// الأصلي. نوع سالب يعني الكل.
List<int> sadaqahFilterIdeas(
  AppLocalizations l10n, {
  String query = '',
  int kind = -1,
}) {
  final ideas = sadaqahIdeas(l10n);
  final q = sadaqahNormalizeSearch(query);
  return [
    for (var i = 0; i < ideas.length; i++)
      if ((kind < 0 || sadaqahIdeaKind(i) == kind) &&
          (q.isEmpty ||
              sadaqahNormalizeSearch(ideas[i]).contains(q) ||
              sadaqahNormalizeSearch(sadaqahKindLabel(l10n, sadaqahIdeaKind(i)))
                  .contains(q)))
        i,
  ];
}

/// عدّات الأثر المصنف من سجل الإتمام وحده: نوع -> عدد أيام.
/// لا تقدير ولا أيام قبل وجود السجل تُنسب لنوع لم تُسجل به.
Map<int, int> sadaqahKindCounts(Map<String, int> log) {
  final counts = <int, int>{};
  for (final index in log.values) {
    final kind = sadaqahIdeaKind(index);
    counts[kind] = (counts[kind] ?? 0) + 1;
  }
  return counts;
}

/// قراءة سجل الأثر بأمان: أي تلف يرجع سجلًا فارغًا لا انهيارًا.
Map<String, int> sadaqahParseLog(String? raw) {
  if (raw == null || raw.isEmpty) return {};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return {};
    return {
      for (final e in decoded.entries)
        if (e.key is String && e.value is num)
          e.key as String: (e.value as num).toInt().clamp(
            0,
            sadaqahIdeaCount - 1,
          ),
    };
  } catch (e) {
    ErrorLog.recordSwallowed(e, where: 'sadaqah:done-log-decode');
    return {};
  }
}

/// تقليم السجل لآخر ٣٧٠ يومًا حتى لا ينمو بلا حد.
Map<String, int> sadaqahPruneLog(Map<String, int> log, DateTime now) {
  final cutoff = sadaqahDayKey(DateTime(now.year, now.month, now.day - 370));
  return {
    for (final e in log.entries)
      if (e.key.compareTo(cutoff) >= 0) e.key: e.value,
  };
}

/// أيام الإتمام داخل آخر [days] يومًا (اليوم ضمنها) من السجل،
/// مع آخر يوم محفوظ قديمًا قبل وجود السجل.
int sadaqahDoneInLastDays({
  required Map<String, int> log,
  required String? lastDoneDate,
  required DateTime now,
  required int days,
}) {
  var count = 0;
  for (var i = 0; i < days; i++) {
    final key = sadaqahDayKey(DateTime(now.year, now.month, now.day - i));
    if (log.containsKey(key) || key == lastDoneDate) count++;
  }
  return count;
}

class SadaqahScreen extends StatefulWidget {
  const SadaqahScreen({super.key});

  @override
  State<SadaqahScreen> createState() => _SadaqahScreenState();
}

class _SadaqahScreenState extends State<SadaqahScreen> {
  final _intentionController = TextEditingController();

  bool _loaded = false;
  String _savedIntention = '';
  int _streak = 0;
  int _total = 0;
  String? _lastDoneDate;
  Map<String, int> _log = {};
  bool _reminderEnabled = true;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 8, minute: 0);
  bool _busy = false;

  /// فكرة اليوم المختارة من البذرة وبديليها قبل الإتمام؛
  /// غيابها يعني بذرة اليوم الافتراضية. بعد الإتمام يُقرأ
  /// الاختيار من السجل نفسه فلا يضيع بإعادة فتح الشاشة.
  int? _selectedIdea;
  String _browseQuery = '';
  int _browseKind = -1;

  bool get _doneToday => _lastDoneDate == sadaqahDayKey(DateTime.now());

  int get _shownIdea {
    final now = DateTime.now();
    if (_doneToday) {
      return _log[sadaqahDayKey(now)] ?? sadaqahIdeaIndexOfDay(now);
    }
    return _selectedIdea ?? sadaqahIdeaIndexOfDay(now);
  }

  int get _effectiveStreak => sadaqahEffectiveStreak(
    storedStreak: _streak,
    lastDoneDate: _lastDoneDate,
    now: DateTime.now(),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _intentionController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedIntention = prefs.getString(SadaqahPrefs.intention) ?? '';
      _intentionController.text = _savedIntention;
      _streak = prefs.getInt(SadaqahPrefs.streakDays) ?? 0;
      _total = prefs.getInt(SadaqahPrefs.totalDays) ?? 0;
      _lastDoneDate = prefs.getString(SadaqahPrefs.lastDoneDate);
      _log = sadaqahParseLog(prefs.getString(SadaqahPrefs.doneLog));
      if (prefs.getString(SadaqahPrefs.selectedDay) ==
          sadaqahDayKey(DateTime.now())) {
        final saved = prefs.getInt(SadaqahPrefs.selectedIdea);
        if (saved != null && saved >= 0 && saved < sadaqahIdeaCount) {
          _selectedIdea = saved;
        }
      }
      // غياب المفتاح = لم يغيّره المستخدم: مفعّل افتراضيًا ٨ صباحًا.
      // وجوده (ولو false) قرار صريح يُحترم حرفيًا.
      _reminderEnabled = prefs.getBool(SadaqahPrefs.reminderEnabled) ?? true;
      _reminderTime = TimeOfDay(
        hour: (prefs.getInt(SadaqahPrefs.reminderHour) ?? 8).clamp(0, 23),
        minute: (prefs.getInt(SadaqahPrefs.reminderMinute) ?? 0).clamp(0, 59),
      );
      _loaded = true;
    });
    // أول مرة بلا قرار محفوظ: جدولة فعلية الآن لا انتظار مزامنة
    // كاملة قد تتأخر. القرار الصريح (مفعّل/مطفأ) مجدول أصلًا
    // عند تبديله، فلا إعادة جدولة عند كل فتح.
    if (!prefs.containsKey(SadaqahPrefs.reminderEnabled)) {
      await RafiqNotificationsService.instance.syncSadaqahReminder();
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveIntention(String value) async {
    final trimmed = value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SadaqahPrefs.intention, trimmed);
    if (!mounted) return;
    setState(() => _savedIntention = trimmed);
    _snack(AppLocalizations.of(context).moreSadaqahIntentionSaved);
  }

  /// اختيار فكرة لبذرة اليوم وحفظه ليومه، من البدائل أو
  /// من تصفح كل الصدقات، فيبقى عند إعادة الفتح.
  Future<void> _selectIdea(int index) async {
    Haptics.selectionClick();
    setState(() => _selectedIdea = index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(SadaqahPrefs.selectedIdea, index);
    await prefs.setString(
      SadaqahPrefs.selectedDay,
      sadaqahDayKey(DateTime.now()),
    );
  }

  Future<void> _toggleTodayDone() async {
    if (_busy) return;
    _busy = true;
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    if (_doneToday) {
      // تراجع: الاستمرارية تنقص وآخر إتمام يرجع لأمس (أو لا شيء
      // إن كانت سلسلة اليوم بداية جديدة)، والإجمالي ينقص يومًا.
      final streak = (_streak - 1).clamp(0, 1 << 30);
      final total = (_total - 1).clamp(0, 1 << 30);
      final last = streak > 0
          ? sadaqahDayKey(DateTime(now.year, now.month, now.day - 1))
          : null;
      await prefs.setInt(SadaqahPrefs.streakDays, streak);
      await prefs.setInt(SadaqahPrefs.totalDays, total);
      final log = {..._log}..remove(sadaqahDayKey(now));
      await prefs.setString(SadaqahPrefs.doneLog, jsonEncode(log));
      if (last == null) {
        await prefs.remove(SadaqahPrefs.lastDoneDate);
      } else {
        await prefs.setString(SadaqahPrefs.lastDoneDate, last);
      }
      if (mounted) {
        setState(() {
          _streak = streak;
          _total = total;
          _lastDoneDate = last;
          _log = log;
          _selectedIdea = null;
        });
      }
    } else {
      final streak = sadaqahNextStreak(
        storedStreak: _streak,
        lastDoneDate: _lastDoneDate,
        now: now,
      );
      final total = _total + 1;
      final last = sadaqahDayKey(now);
      await prefs.setInt(SadaqahPrefs.streakDays, streak);
      await prefs.setInt(SadaqahPrefs.totalDays, total);
      await prefs.setString(SadaqahPrefs.lastDoneDate, last);
      // يُسجل ما اختاره فعلًا من البذرة وبديليها، لا افتراضي
      // اليوم إن كان قد بدّله.
      final log = sadaqahPruneLog({..._log, last: _shownIdea}, now);
      await prefs.setString(SadaqahPrefs.doneLog, jsonEncode(log));
      if (mounted) {
        setState(() {
          _streak = streak;
          _total = total;
          _lastDoneDate = last;
          _log = log;
        });
        _snack(AppLocalizations.of(context).moreSadaqahDoneSnack(_streak));
      }
    }
    _busy = false;
  }

  /// تبديل التذكير: الحفظ هنا والجدولة في خدمة الإشعارات وحدها
  /// (معرّف 508 وحمولة 'sadaqah')، فلا جدولة ذاتية في الشاشة.
  Future<void> _setReminderEnabled(bool enabled) async {
    if (_busy) return;
    _busy = true;
    final prefs = await SharedPreferences.getInstance();
    if (enabled) {
      final service = RafiqNotificationsService.instance;
      final granted = await service.requestPermissionsFromUi();
      if (!granted && !await service.notificationsEnabled()) {
        _busy = false;
        if (mounted) {
          _snack(AppLocalizations.of(context).moreSadaqahReminderNoPermission);
        }
        return;
      }
    }
    await prefs.setBool(SadaqahPrefs.reminderEnabled, enabled);
    if (mounted) setState(() => _reminderEnabled = enabled);
    await RafiqNotificationsService.instance.syncSadaqahReminder();
    _busy = false;
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked == null || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(SadaqahPrefs.reminderHour, picked.hour);
    await prefs.setInt(SadaqahPrefs.reminderMinute, picked.minute);
    if (!mounted) return;
    setState(() => _reminderTime = picked);
    if (_reminderEnabled) {
      await RafiqNotificationsService.instance.syncSadaqahReminder();
    }
  }

  String _timeLabel() {
    final material = MaterialLocalizations.of(context);
    return material.formatTimeOfDay(_reminderTime);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.moreSadaqahTitle,
      subtitle: l10n.moreSadaqahSubtitle,
      children: [
        if (!_loaded)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          // فعل اليوم أولًا، ثم تقدمه وأثره، فالتذكير آخرًا:
          // كل معلومة تظهر مرة واحدة في مكانها.
          _ideaCard(l10n),
          moreCornerGap,
          _summaryCard(l10n),
          moreCornerGap,
          _intentionCard(l10n),
          moreCornerGap,
          _impactCard(l10n),
          moreCornerGap,
          _reminderCard(l10n),
          moreCornerGap,
          _browseCard(l10n),
        ],
      ],
    );
  }

  /// ملخص مضغوط: استمرارية وإجمالي وتقدم آخر سبعة أيام
  /// (عدّ حقيقي من السجل وآخر يوم محفوظ) في بطاقة واحدة،
  /// بلا مشهد كبير يأكل الشاشة.
  Widget _summaryCard(AppLocalizations l10n) {
    final streak = _effectiveStreak;
    final now = DateTime.now();
    final narrow = MaterialLocalizations.of(context).narrowWeekdays;
    final weekDone = sadaqahDoneInLastDays(
      log: _log,
      lastDoneDate: _lastDoneDate,
      now: now,
      days: 7,
    );
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: ThalabPalette.sage,
        emphasized: true,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.eco_rounded,
                accent: ThalabPalette.sage,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.moreSadaqahStreakDays(streak),
                      style: TextStyle(
                        fontSize: ThalabType.headline,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(context),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.moreSadaqahTotalDays(_total),
                      style: TextStyle(
                        fontSize: ThalabType.bodySm,
                        fontWeight: ThalabType.medium,
                        color: ThalabPalette.muted(context),
                        height: ThalabType.captionLineHeight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.sadaqahWeekPath,
                  style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.muted(context),
                  ),
                ),
              ),
              Text(
                '$weekDone/7',
                style: TextStyle(
                  fontSize: ThalabType.bodySm,
                  fontWeight: ThalabType.heavy,
                  color: ThalabPalette.readable(context, ThalabPalette.sage),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: weekDone / 7,
              minHeight: 7,
              backgroundColor: ThalabPalette.border(context),
              valueColor: AlwaysStoppedAnimation<Color>(
                ThalabPalette.readable(context, ThalabPalette.sage),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 6; i >= 0; i--) ...[
                if (i < 6) const SizedBox(width: 6),
                Expanded(child: _weekDay(narrow, now, i)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _weekDay(List<String> narrow, DateTime now, int daysAgo) {
    final day = DateTime(now.year, now.month, now.day - daysAgo);
    final key = sadaqahDayKey(day);
    final done = _log.containsKey(key) || key == _lastDoneDate;
    final isToday = daysAgo == 0;
    final accent = ThalabPalette.readable(context, ThalabPalette.sage);
    return Column(
      children: [
        Container(
          height: 34,
          decoration: BoxDecoration(
            color: done
                ? accent.withValues(
                    alpha: ThalabPalette.isDark(context) ? 0.32 : 0.18,
                  )
                : ThalabPalette.background(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isToday ? accent : ThalabPalette.border(context),
              width: isToday ? 1.6 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: done
              ? Icon(Icons.check_rounded, size: 17, color: accent)
              : Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: ThalabType.semibold,
                    color: ThalabPalette.muted(context),
                  ),
                ),
        ),
        const SizedBox(height: 4),
        Text(
          narrow[day.weekday % 7],
          maxLines: 1,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isToday ? ThalabType.heavy : ThalabType.medium,
            color: isToday ? accent : ThalabPalette.muted(context),
          ),
        ),
      ],
    );
  }

  /// لون خفيف لكل نوع خير، من لوحة رفيق نفسها: البطاقة
  /// والشارة والزر يتلونون بنوع بذرة اليوم بلا صخب.
  Color _kindColor(int kind) => switch (kind) {
    0 => ThalabPalette.sage,
    1 => ThalabPalette.clay,
    2 => ThalabPalette.orange,
    3 => ThalabPalette.ink,
    4 => ThalabPalette.gold,
    5 => ThalabPalette.goldDeep,
    _ => ThalabPalette.peach,
  };

  IconData _kindIcon(int kind) => switch (kind) {
    0 => Icons.eco_rounded,
    1 => Icons.family_restroom_rounded,
    2 => Icons.handshake_rounded,
    3 => Icons.cleaning_services_rounded,
    4 => Icons.menu_book_rounded,
    5 => Icons.restaurant_rounded,
    _ => Icons.favorite_rounded,
  };

  /// بذرة اليوم بلون نوعها، وبديلان من نوعين آخرين يقدر
  /// يبدّل بينهما قبل الإتمام فيُسجل اختياره، وحفظها نيةً
  /// بضغطة. زر الإتمام الوحيد في الشاشة. بعد الإتمام تظهر
  /// الفكرة المسجلة فعلًا وزر التراجع، بلا بدائل.
  Widget _ideaCard(AppLocalizations l10n) {
    final done = _doneToday;
    final shown = _shownIdea;
    final kind = sadaqahIdeaKind(shown);
    final accent = _kindColor(kind);
    final readable = ThalabPalette.readable(context, accent);
    final now = DateTime.now();
    final options = done
        ? const <int>[]
        : [
            for (final index in {
              sadaqahIdeaIndexOfDay(now),
              ...sadaqahAlternativeIdeas(now),
            })
              if (index != shown) index,
          ];
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: accent,
        emphasized: true,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MoreCornerIcon(icon: _kindIcon(kind), accent: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.sadaqahSeedTitle,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.commonSave,
                onPressed: () {
                  Haptics.selectionClick();
                  final idea = sadaqahIdeas(l10n)[shown];
                  _intentionController.text = idea;
                  _saveIntention(idea);
                },
                icon: Icon(
                  _savedIntention == sadaqahIdeas(l10n)[shown]
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: readable,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(
                alpha: ThalabPalette.isDark(context) ? 0.24 : 0.13,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              sadaqahKindLabel(l10n, kind),
              style: TextStyle(
                fontSize: ThalabType.bodySm,
                fontWeight: ThalabType.heavy,
                color: readable,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            sadaqahIdeas(l10n)[shown],
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.medium,
              color: ThalabPalette.text(context),
              height: ThalabType.bodyLineHeight,
            ),
          ),
          for (final option in options) ...[
            const SizedBox(height: 8),
            _alternativeRow(l10n, option),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _toggleTodayDone,
              style: FilledButton.styleFrom(
                backgroundColor: readable,
                foregroundColor: ThalabPalette.isDark(context)
                    ? ThalabPalette.ink
                    : ThalabPalette.ivory,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                ),
                textStyle: const TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.heavy,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    done ? Icons.check_circle_rounded : Icons.favorite_rounded,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      done
                          ? l10n.moreSadaqahDoneUndo
                          : l10n.moreSadaqahDoneButton,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// بديل بذرة مضغوط بلون نوعه: ضغطته تجعله بذرة اليوم
  /// المعروضة، والإتمام بعده يسجله هو.
  Widget _alternativeRow(AppLocalizations l10n, int index) {
    final kind = sadaqahIdeaKind(index);
    final accent = _kindColor(kind);
    final readable = ThalabPalette.readable(context, accent);
    return PressableScale(
      semanticLabel:
          '${sadaqahKindLabel(l10n, kind)}${l10n.commonSemanticSeparator}'
          '${sadaqahIdeas(l10n)[index]}',
      onTap: () => _selectIdea(index),
      child: Container(
        constraints: const BoxConstraints(minHeight: ThalabTouch.min),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: accent.withValues(
            alpha: ThalabPalette.isDark(context) ? 0.14 : 0.08,
          ),
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          border: Border.all(color: ThalabPalette.border(context)),
        ),
        child: Row(
          children: [
            Icon(_kindIcon(kind), size: 20, color: readable),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sadaqahKindLabel(l10n, kind),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: ThalabType.heavy,
                      color: readable,
                    ),
                  ),
                  Text(
                    sadaqahIdeas(l10n)[index],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.semibold,
                      color: ThalabPalette.text(context),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.swap_horiz_rounded,
              size: 18,
              color: ThalabPalette.muted(context),
            ),
          ],
        ),
      ),
    );
  }

  /// تصفح كل الصدقات الأربع والثمانين: بحث وتصنيف بأنواع
  /// الخير السبعة، وضغطة أي فكرة تجعلها بذرة اليوم وتحفظها.
  Widget _browseCard(AppLocalizations l10n) {
    final results = sadaqahFilterIdeas(
      l10n,
      query: _browseQuery,
      kind: _browseKind,
    );
    final ideas = sadaqahIdeas(l10n);
    return Container(
      decoration: moreCornerCardDecoration(context, accent: ThalabPalette.sage),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.volunteer_activism_rounded,
                accent: ThalabPalette.sage,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.sadaqahBrowseTitle,
                      style: TextStyle(
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                    Text(
                      '${l10n.sadaqahBrowseSubtitle} • ${results.length}',
                      style: TextStyle(
                        fontSize: ThalabType.bodySm,
                        fontWeight: ThalabType.medium,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('sadaqah_browse_search'),
            onChanged: (value) => setState(() => _browseQuery = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: l10n.sadaqahBrowseSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: ThalabPalette.background(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(color: ThalabPalette.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(color: ThalabPalette.border(context)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final kind in [-1, 0, 1, 2, 3, 4, 5, 6]) ...[
                  if (kind > -1) const SizedBox(width: 7),
                  ChoiceChip(
                    key: Key('sadaqah_browse_kind_$kind'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    selectedColor: ThalabPalette.sage,
                    checkmarkColor: ThalabTheme.onAccent,
                    labelStyle: TextStyle(
                      color: _browseKind == kind
                          ? ThalabTheme.onAccent
                          : ThalabPalette.text(context),
                      fontWeight: ThalabType.heavy,
                    ),
                    label: Text(
                      kind < 0
                          ? l10n.sadaqahBrowseAll
                          : sadaqahKindLabel(l10n, kind),
                    ),
                    selected: _browseKind == kind,
                    onSelected: (_) => setState(() => _browseKind = kind),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (results.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                l10n.sadaqahBrowseEmpty,
                style: TextStyle(color: ThalabPalette.muted(context)),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 430),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: results.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final index = results[i];
                  final kind = sadaqahIdeaKind(index);
                  final chosen = index == _shownIdea && !_doneToday;
                  return _browseRow(l10n, index, kind, ideas[index], chosen);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _browseRow(
    AppLocalizations l10n,
    int index,
    int kind,
    String idea,
    bool chosen,
  ) {
    final accent = _kindColor(kind);
    final readable = ThalabPalette.readable(context, accent);
    return PressableScale(
      key: Key('sadaqah_browse_idea_$index'),
      semanticLabel:
          '${sadaqahKindLabel(l10n, kind)}${l10n.commonSemanticSeparator}$idea',
      onTap: _doneToday
          ? null
          : () async {
              await _selectIdea(index);
              _snack(l10n.sadaqahBrowseChosen);
            },
      child: Container(
        constraints: const BoxConstraints(minHeight: ThalabTouch.min),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: accent.withValues(
            alpha: ThalabPalette.isDark(context) ? 0.16 : 0.08,
          ),
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          border: Border.all(
            color: chosen ? readable : ThalabPalette.border(context),
            width: chosen ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(_kindIcon(kind), size: 20, color: readable),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sadaqahKindLabel(l10n, kind),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: ThalabType.heavy,
                      color: readable,
                    ),
                  ),
                  Text(
                    idea,
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.semibold,
                      color: ThalabPalette.text(context),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            if (chosen) Icon(Icons.check_circle_rounded, color: readable),
          ],
        ),
      ),
    );
  }

  Widget _intentionCard(AppLocalizations l10n) {
    // الاقتراحات تدور بترتيبها كل يوم فلا تبدأ بالوجه نفسه
    // دائمًا، وكلها أفعال حقيقية تحفظ نيةً بضغطة.
    final all = [
      l10n.moreSadaqahSuggestion1,
      l10n.moreSadaqahSuggestion2,
      l10n.moreSadaqahSuggestion3,
      l10n.moreSadaqahSuggestion4,
      l10n.moreSadaqahSuggestion5,
      l10n.moreSadaqahSuggestion6,
    ];
    final shift = sadaqahIdeaIndexOfDay(DateTime.now()) % all.length;
    final suggestions = [...all.sublist(shift), ...all.sublist(0, shift)];
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: ThalabPalette.accentSecondary(context),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MoreCornerIcon(
                icon: Icons.edit_note_rounded,
                accent: ThalabPalette.accentSecondary(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.moreSadaqahIntentionTitle,
                      style: TextStyle(
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(context),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.moreSadaqahIntentionSubtitle,
                      style: TextStyle(
                        fontSize: ThalabType.bodySm,
                        fontWeight: ThalabType.medium,
                        color: ThalabPalette.muted(context),
                        height: ThalabType.captionLineHeight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _intentionController,
            maxLines: 2,
            maxLength: 280,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onSubmitted: _saveIntention,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              color: ThalabPalette.text(context),
              height: ThalabType.bodyLineHeight,
            ),
            decoration: InputDecoration(
              hintText: l10n.moreSadaqahIntentionHint,
              hintStyle: TextStyle(color: ThalabPalette.muted(context)),
              filled: true,
              fillColor: ThalabPalette.background(context),
              counterText: '',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(color: ThalabPalette.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(color: ThalabPalette.border(context)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accentSecondary(context),
                  ),
                  width: 1.6,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.moreSadaqahSuggestionsTitle,
            style: TextStyle(
              fontSize: ThalabType.bodySm,
              fontWeight: ThalabType.heavy,
              color: ThalabPalette.muted(context),
            ),
          ),
          const SizedBox(height: 7),
          // الاقتراحات صفوف منظمة كاملة العرض بعلامة اختيار،
          // لا شرائح مزدحمة تتكسر بلا نظام.
          for (final s in suggestions) ...[
            PressableScale(
              semanticLabel: s,
              selected: s == _savedIntention,
              onTap: () {
                Haptics.selectionClick();
                _intentionController.text = s;
                _saveIntention(s);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: ThalabTouch.min),
                padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
                decoration: BoxDecoration(
                  color: ThalabPalette.accentSecondary(context).withValues(
                    alpha: ThalabPalette.isDark(context) ? 0.18 : 0.09,
                  ),
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                  border: Border.all(
                    color: s == _savedIntention
                        ? ThalabPalette.readable(
                            context,
                            ThalabPalette.accentSecondary(context),
                          )
                        : ThalabPalette.border(context),
                    width: s == _savedIntention ? 1.8 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      s == _savedIntention
                          ? Icons.check_circle_rounded
                          : Icons.favorite_border_rounded,
                      size: 19,
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accentSecondary(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s,
                        style: TextStyle(
                          fontSize: ThalabType.bodySm,
                          fontWeight: ThalabType.semibold,
                          color: ThalabPalette.text(context),
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _saveIntention(_intentionController.text),
              icon: Icon(
                _savedIntention.isNotEmpty &&
                        _intentionController.text.trim() == _savedIntention
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_added_rounded,
              ),
              label: Text(l10n.commonSave),
              style: OutlinedButton.styleFrom(
                foregroundColor: ThalabPalette.readable(
                  context,
                  ThalabPalette.accentSecondary(context),
                ),
                side: BorderSide(
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accentSecondary(context),
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                ),
                textStyle: const TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.heavy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// أثر مصنف بعدّات حقيقية من السجل وحده: كل نوع زرعه
  /// وعدد أيامه وشريط نسبته لأكثر نوع، ومداومة آخر ٣٠ يومًا
  /// هنا مرة واحدة. لا قائمة آخر أيام تكرر طريق الأسبوع.
  Widget _impactCard(AppLocalizations l10n) {
    final counts = sadaqahKindCounts(_log);
    final kinds = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final maxCount = kinds.isEmpty ? 0 : counts[kinds.first]!;
    final adherence =
        (sadaqahDoneInLastDays(
                  log: _log,
                  lastDoneDate: _lastDoneDate,
                  now: DateTime.now(),
                  days: 30,
                ) *
                100 /
                30)
            .round();
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: ThalabPalette.sageDeep,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.history_rounded,
                accent: ThalabPalette.sageDeep,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.sadaqahLogTitle,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
              if (kinds.isNotEmpty)
                Text(
                  l10n.sadaqahKindsPlanted(kinds.length),
                  style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.sageDeep,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (kinds.isEmpty)
            Text(
              l10n.sadaqahLogEmpty,
              style: TextStyle(
                fontSize: ThalabType.bodySm,
                fontWeight: ThalabType.medium,
                color: ThalabPalette.muted(context),
                height: ThalabType.bodyLineHeight,
              ),
            )
          else
            for (var i = 0; i < kinds.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    _kindIcon(kinds[i]),
                    size: 18,
                    color: ThalabPalette.readable(
                      context,
                      _kindColor(kinds[i]),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      sadaqahKindLabel(l10n, kinds[i]),
                      style: TextStyle(
                        fontSize: ThalabType.bodySm,
                        fontWeight: ThalabType.semibold,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                  ),
                  Text(
                    '${counts[kinds[i]]}',
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.readable(
                        context,
                        _kindColor(kinds[i]),
                      ),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: maxCount == 0 ? 0 : counts[kinds[i]]! / maxCount,
                  minHeight: 6,
                  backgroundColor: ThalabPalette.border(context),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    ThalabPalette.readable(context, _kindColor(kinds[i])),
                  ),
                ),
              ),
            ],
          if (_total > 0) ...[
            const SizedBox(height: 12),
            Text(
              l10n.sadaqahAdherence(adherence),
              style: TextStyle(
                fontSize: ThalabType.bodySm,
                fontWeight: ThalabType.semibold,
                color: ThalabPalette.muted(context),
                height: ThalabType.captionLineHeight,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// التذكير في بطاقة واحدة: مفتاحه ووقته معًا، بلا عنوان
  /// قسم وصفّين يكرران الوقت نفسه.
  Widget _reminderCard(AppLocalizations l10n) {
    final readable = ThalabPalette.readable(
      context,
      ThalabPalette.accentClay(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: ThalabPalette.accentClay(context),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MoreCornerIcon(
                    icon: Icons.notifications_active_rounded,
                    accent: ThalabPalette.accentClay(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.moreSadaqahReminderDaily,
                          style: TextStyle(
                            fontSize: ThalabType.bodyLg,
                            fontWeight: ThalabType.heavy,
                            color: ThalabPalette.text(context),
                            height: 1.4,
                          ),
                        ),
                        if (!_reminderEnabled)
                          Text(
                            l10n.moreSadaqahReminderOptional,
                            style: TextStyle(
                              fontSize: ThalabType.bodySm,
                              fontWeight: ThalabType.medium,
                              color: ThalabPalette.muted(context),
                              height: ThalabType.captionLineHeight,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _reminderEnabled,
                    onChanged: _setReminderEnabled,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _pickReminderTime,
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(
                    '${l10n.moreSadaqahReminderTime}'
                    '${l10n.commonSemanticSeparator}${_timeLabel()}',
                    textAlign: TextAlign.center,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: readable,
                    side: BorderSide(color: readable),
                    minimumSize: const Size(0, ThalabTouch.min),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ThalabRadius.md),
                    ),
                    textStyle: const TextStyle(
                      fontSize: ThalabType.bodyLg,
                      fontWeight: ThalabType.heavy,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.moreSadaqahNote,
          style: TextStyle(
            fontSize: ThalabType.bodySm,
            fontWeight: ThalabType.medium,
            color: ThalabPalette.muted(context),
            height: ThalabType.bodyLineHeight,
          ),
        ),
      ],
    );
  }
}
