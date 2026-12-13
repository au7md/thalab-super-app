import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// «حفظي» (R2): خطة حفظ مقاطع من المصحف الحالي بتسميع ذاتي وتكرار
/// متباعد. النص نفسه لا يُخزَّن هنا أبدًا — يُقرأ وقت العرض من مصدر
/// المصحف القائم الموثّق في شاشة التراخيص (حزمة quran)، والمخزَّن
/// فقط مرجع المقطع (سورة/آيات) وتقدّم المراجعة. لا تفسير ولا تجويد
/// ولا تصحيح نطق مُدّعى؛ التقييم تقييم المستخدم لنفسه.
///
/// قرار النسخة الاحتياطية: مفتاح [HifzStore.prefsKey] يدخل النسخة
/// عمدًا (خطة وتقدّم اختارهما المستخدم، بلا نصوص وبلا أسرار وبلا
/// مسارات جهاز — مثل علامات «آياتي» والختمة). تسجيلات التسميع ملفات
/// جهاز في قسم الموسيقى ولا تدخل، كبقية الصوتيات. مختبَر في
/// backup_prefs_test.
enum HifzGrade { again, good, easy }

class HifzItem {
  final int surah;
  final int fromVerse;
  final int toVerse;

  /// صندوق التكرار المتباعد 0..5؛ الفاصل بالأيام من [intervalsDays].
  final int box;

  /// يوم الاستحقاق كرقم يوم مدني (أيام منذ epoch بتوقيت UTC لليوم
  /// المحلي) حتى لا يزحف الموعد مع التوقيت الصيفي.
  final int dueDay;
  final int reviews;
  final int lapses;
  final int createdAtMs;

  const HifzItem({
    required this.surah,
    required this.fromVerse,
    required this.toVerse,
    this.box = 0,
    required this.dueDay,
    this.reviews = 0,
    this.lapses = 0,
    this.createdAtMs = 0,
  });

  static const List<int> intervalsDays = [1, 3, 7, 14, 30, 60];
  static const int maxBox = 5;

  String get id => '$surah:$fromVerse-$toVerse';
  int get verseCount => toVerse - fromVerse + 1;
  bool get isMastered => box >= 4;

  bool isDueOn(int today) => dueDay <= today;

  /// تطبيق تقييم ذاتي: «أعد» يعيد للصندوق صفر وغدًا، «جيد» يقدّم
  /// صندوقًا، «سهل» يقدّم صندوقين — بسقف [maxBox] دائمًا.
  HifzItem graded(HifzGrade grade, int today) {
    final nextBox = switch (grade) {
      HifzGrade.again => 0,
      HifzGrade.good => (box + 1).clamp(0, maxBox),
      HifzGrade.easy => (box + 2).clamp(0, maxBox),
    };
    return HifzItem(
      surah: surah,
      fromVerse: fromVerse,
      toVerse: toVerse,
      box: nextBox,
      dueDay: today + intervalsDays[nextBox],
      reviews: reviews + 1,
      lapses: lapses + (grade == HifzGrade.again ? 1 : 0),
      createdAtMs: createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        's': surah,
        'f': fromVerse,
        't': toVerse,
        'b': box,
        'd': dueDay,
        'r': reviews,
        'l': lapses,
        'c': createdAtMs,
      };

  static HifzItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final s = raw['s'], f = raw['f'], t = raw['t'], d = raw['d'];
    if (s is! int || f is! int || t is! int || d is! int) return null;
    if (s < 1 || s > 114 || f < 1 || t < f) return null;
    int nonNeg(Object? v) => v is int && v > 0 ? v : 0;
    return HifzItem(
      surah: s,
      fromVerse: f,
      toVerse: t,
      box: (raw['b'] is int ? raw['b'] as int : 0).clamp(0, maxBox),
      dueDay: d,
      reviews: nonNeg(raw['r']),
      lapses: nonNeg(raw['l']),
      createdAtMs: nonNeg(raw['c']),
    );
  }
}

/// رقم اليوم المدني المحلي، ثابت عبر DST.
int hifzDayNumber(DateTime date) => DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(1970)).inDays;

/// إخفاء تدريجي لكلمات آية للتسميع الذاتي:
/// 0 النص كاملًا، 1 إخفاء كلمة بعد كلمة، 2 أول كلمة فقط،
/// 3 إخفاء الكل. الكلمة المخفية تصبح نقاطًا بعدد حروفها تقريبًا
/// حتى يبقى إحساس الطول دون كشف أي حرف.
String maskVerseWords(String text, int level) {
  if (level <= 0) return text;
  final words = text.trim().split(RegExp(r'\s+'));
  String hide(String w) => '•' * w.runes.length.clamp(2, 10);
  return switch (level) {
    1 => [
        for (var i = 0; i < words.length; i++)
          i.isOdd ? hide(words[i]) : words[i],
      ].join(' '),
    2 => words.isEmpty
        ? text
        : [words.first, ...words.skip(1).map(hide)].join(' '),
    _ => words.map(hide).join(' '),
  };
}

class HifzStore {
  static const String prefsKey = 'hifz_plan_v1';

  static List<HifzItem> decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      final byId = <String, HifzItem>{};
      for (final entry in list) {
        final item = HifzItem.fromJson(entry);
        if (item != null) byId[item.id] = item;
      }
      return byId.values.toList();
    } catch (_) {
      return [];
    }
  }

  static String encode(List<HifzItem> items) {
    final sorted = [...items]..sort((a, b) {
        final byDue = a.dueDay.compareTo(b.dueDay);
        if (byDue != 0) return byDue;
        final bySurah = a.surah.compareTo(b.surah);
        return bySurah != 0 ? bySurah : a.fromVerse.compareTo(b.fromVerse);
      });
    return jsonEncode(sorted.map((e) => e.toJson()).toList());
  }

  static Future<List<HifzItem>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(List<HifzItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, encode(items));
  }

  /// إضافة مقطع؛ إن وُجد بنفس المرجع لا يُكرَّر ولا يُصفَّر تقدّمه.
  /// ترجع true إن أُضيف فعلًا.
  static Future<bool> add(
    int surah,
    int fromVerse,
    int toVerse, {
    DateTime? now,
  }) async {
    final items = await load();
    final candidate = HifzItem(
      surah: surah,
      fromVerse: fromVerse,
      toVerse: toVerse,
      dueDay: hifzDayNumber(now ?? DateTime.now()),
      createdAtMs: (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
    if (items.any((e) => e.id == candidate.id)) return false;
    await save([...items, candidate]);
    return true;
  }

  static Future<void> replace(HifzItem item) async {
    final items = await load();
    await save([for (final e in items) e.id == item.id ? item : e]);
  }

  static Future<void> remove(String id) async {
    final items = await load();
    await save(items.where((e) => e.id != id).toList());
  }

  static int dueCount(List<HifzItem> items, int today) =>
      items.where((e) => e.isDueOn(today)).length;
}
