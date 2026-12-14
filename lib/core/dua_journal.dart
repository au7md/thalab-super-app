import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// «دفتر دعائي» (R5): أدعية شخصية يكتبها المستخدم بنفسه، قد ترتبط
/// بآية (مرجع سورة/آية فقط، بلا نسخ نص الآية) أو بذكر موثّق المصدر
/// من مركز الأذكار (وصفه وإسناده فقط، بلا نسخ نص الذكر)، ووسم
/// «استُجيب» بتاريخ يضعه المستخدم. لا أدعية جاهزة جديدة في التطبيق:
/// نص المستخدم موسوم «دعاؤك» ولا يُقدَّم كمحتوى شرعي.
///
/// قرار النسخة الاحتياطية (حساسة): مستبعد افتراضيًا قطعًا من النسخة
/// العادية. لا يدخل إلا بشرطين معًا: موافقة صريحة بمفتاح في الشاشة
/// ([DuaJournalStore.backupOptInKey]) ونسخة مشفّرة بكلمة مرور —
/// التنفيذ في backup_prefs (حمولة حساسة اختيارية) ومختبَر. مفتاح
/// الموافقة نفسه لا يسافر في النسخة: قرار كل جهاز على حدة، فالجهاز
/// الجديد يبدأ مستبعدًا حتى يوافق صاحبه من جديد. مفتاح القفل أيضًا
/// قرار جهاز لا يسافر.
///
/// القفل الاختياري بوابة بصمة/رمز جهاز (local_auth كالخزنة) تمنع
/// فتح الشاشة، وليس تشفيرًا للنص المخزّن — يُقال ذلك صراحة في
/// الشاشة. البيانات على الجهاز فقط (لا نسخ سحابي ولا نقل جهاز:
/// allowBackup=false وقواعد الاستخراج القائمة).
enum DuaLinkKind { verse, adhkar }

class DuaLink {
  final DuaLinkKind kind;

  /// للآية: رقم السورة والآية واسم السورة كما عرضه المصحف.
  final int? surah;
  final int? verse;
  final String surahName;

  /// للذكر الموثّق: وصفه وإسناده من بيانات الأذكار القائمة.
  final String adhkarReference;
  final String adhkarSource;

  const DuaLink.verse({
    required this.surah,
    required this.verse,
    required this.surahName,
  })  : kind = DuaLinkKind.verse,
        adhkarReference = '',
        adhkarSource = '';

  const DuaLink.adhkar({
    required this.adhkarReference,
    required this.adhkarSource,
  })  : kind = DuaLinkKind.adhkar,
        surah = null,
        verse = null,
        surahName = '';

  Map<String, dynamic> toJson() => switch (kind) {
        DuaLinkKind.verse => {
            'k': 'v',
            's': surah,
            'a': verse,
            'n': surahName,
          },
        DuaLinkKind.adhkar => {
            'k': 'd',
            'r': adhkarReference,
            'src': adhkarSource,
          },
      };

  /// رابط مشوّه يُرفض وحده ولا يُسقط الدعاء نفسه: الدعاء نص
  /// المستخدم أولًا، والرابط زينة مرجعية.
  static DuaLink? fromJson(Object? raw) {
    if (raw is! Map) return null;
    switch (raw['k']) {
      case 'v':
        final s = raw['s'], a = raw['a'], n = raw['n'];
        if (s is! int || a is! int || s < 1 || s > 114 || a < 1) {
          return null;
        }
        return DuaLink.verse(
          surah: s,
          verse: a,
          surahName: n is String ? n : '',
        );
      case 'd':
        final r = raw['r'], src = raw['src'];
        // ذكر بلا إسناد موثّق لا يُربط أبدًا (قرار الصدق في التصميم).
        if (r is! String || r.trim().isEmpty) return null;
        if (src is! String || src.trim().isEmpty) return null;
        return DuaLink.adhkar(
          adhkarReference: r.trim(),
          adhkarSource: src.trim(),
        );
      default:
        return null;
    }
  }
}

class DuaEntry {
  final String id;
  final String text;
  final int createdAtMs;
  final int? answeredAtMs;
  final DuaLink? link;

  const DuaEntry({
    required this.id,
    required this.text,
    required this.createdAtMs,
    this.answeredAtMs,
    this.link,
  });

  bool get answered => answeredAtMs != null;

  DuaEntry copyWith({
    String? text,
    int? answeredAtMs,
    bool clearAnswered = false,
    DuaLink? link,
    bool clearLink = false,
  }) =>
      DuaEntry(
        id: id,
        text: text ?? this.text,
        createdAtMs: createdAtMs,
        answeredAtMs:
            clearAnswered ? null : (answeredAtMs ?? this.answeredAtMs),
        link: clearLink ? null : (link ?? this.link),
      );

  Map<String, dynamic> toJson() => {
        'i': id,
        't': text,
        'c': createdAtMs,
        if (answeredAtMs != null) 'a': answeredAtMs,
        if (link != null) 'l': link!.toJson(),
      };

  static const int maxTextLength = 4000;

  static DuaEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['i'], text = raw['t'], created = raw['c'];
    if (id is! String || id.isEmpty) return null;
    if (text is! String || text.trim().isEmpty) return null;
    if (created is! int || created <= 0) return null;
    final answered = raw['a'];
    return DuaEntry(
      id: id,
      text: text.trim().length > maxTextLength
          ? text.trim().substring(0, maxTextLength)
          : text.trim(),
      createdAtMs: created,
      answeredAtMs: answered is int && answered > 0 ? answered : null,
      link: DuaLink.fromJson(raw['l']),
    );
  }
}

class DuaJournalStore {
  static const String prefsKey = 'dua_journal_v1';
  static const String backupOptInKey = 'dua_journal_backup_optin';
  static const String lockEnabledKey = 'dua_journal_lock_enabled';

  /// تذكير لطيف يومي اختياري: دقائق من منتصف الليل، وغيابه = مطفأ.
  /// نص الإشعار عام لا يحمل أي دعاء (شاشة القفل ليست مكانًا له).
  static const String remindMinutesKey = 'dua_journal_remind_minutes';

  static const int maxEntries = 500;

  static List<DuaEntry> decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      final byId = <String, DuaEntry>{};
      for (final entry in list) {
        final dua = DuaEntry.fromJson(entry);
        if (dua != null) byId[dua.id] = dua;
      }
      final entries = byId.values.toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      // سقف سخي ضد نسخة مستوردة منتفخة: الأحدث يبقى.
      return entries.take(maxEntries).toList();
    } catch (_) {
      return [];
    }
  }

  static String encode(List<DuaEntry> entries) =>
      jsonEncode(entries.map((e) => e.toJson()).toList());

  static Future<List<DuaEntry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(List<DuaEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    if (entries.isEmpty) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(prefsKey, encode(entries));
    }
  }

  static Future<List<DuaEntry>> upsert(DuaEntry entry) async {
    final entries = await load();
    final index = entries.indexWhere((e) => e.id == entry.id);
    if (index >= 0) {
      entries[index] = entry;
    } else {
      entries.insert(0, entry);
    }
    await save(entries);
    return entries;
  }

  static Future<List<DuaEntry>> remove(String id) async {
    final entries = await load()
      ..removeWhere((e) => e.id == id);
    await save(entries);
    return entries;
  }
}

/// خطة التذكير اللطيف النقية: موعد يومي واحد خلال [daysAhead] يومًا،
/// فقط إن بقي دعاء واحد على الأقل بلا وسم «استُجيب» — دفتر كله
/// مستجاب لا يحتاج تذكيرًا. ما فات اليوم لا يُجدوَل بأثر رجعي.
List<DateTime> duaReminderPlan({
  required int? remindMinutes,
  required bool hasOpenEntries,
  required DateTime now,
  int daysAhead = 14,
}) {
  if (remindMinutes == null || !hasOpenEntries) return const [];
  if (remindMinutes < 0 || remindMinutes >= 24 * 60) return const [];
  final plan = <DateTime>[];
  for (var offset = 0; offset < daysAhead; offset++) {
    final at = DateTime(
      now.year,
      now.month,
      now.day + offset,
      remindMinutes ~/ 60,
      remindMinutes % 60,
    );
    if (at.isAfter(now)) plan.add(at);
  }
  return plan;
}
