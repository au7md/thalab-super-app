part of 'quran_screen.dart';

// بيانات المصحف المحفوظة ولوحة الوضع الفاتح المعتمدة من الفيديو.
//
// المفاتيح القديمة لا تُستبدل: آخر صفحة، مفضلة السور، علامات
// الصفحات، علامات الآيات، صفحات الختمة المنجزة وهدفها تبقى كما
// هي، والمفاتيح الجديدة للأنشطة الأخيرة وخطط الختمة فقط. أي
// قراءة متسامحة مع القيم القديمة حتى لا تضيع بيانات عند التحديث.

const String _kRecentActivitiesKey = 'quran_recent_activities_v1';
const String _kVerseMarksKey = 'quran_verse_marks_json';
const String _kKhatmaPlansKey = 'khatma_plan_v1';

bool _mushafIsDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _mushafBg(BuildContext context) =>
    _mushafIsDark(context) ? ThalabPalette.night : ThalabPalette.ivory;

Color _mushafCard(BuildContext context) =>
    _mushafIsDark(context) ? ThalabPalette.nightCard : ThalabPalette.cardLight;

Color _mushafInk(BuildContext context) =>
    _mushafIsDark(context) ? ThalabPalette.ivory : ThalabPalette.ink;

Color _mushafMuted(BuildContext context) =>
    _mushafIsDark(context) ? ThalabPalette.mutedDark : ThalabPalette.mutedLight;

Color _mushafPeach(BuildContext context) => _mushafIsDark(context)
    ? ThalabPalette.orange.withValues(alpha: 0.20)
    : ThalabPalette.orange.withValues(alpha: 0.16);

Color _mushafTabBg(BuildContext context) => _mushafIsDark(context)
    ? ThalabPalette.nightSoft
    : ThalabPalette.orange.withValues(alpha: 0.10);

/// أرقام الواجهة مشرقية في العربية وغربية في الإنجليزية، كما في
/// تصور الفيديو. يقبل نصًا جاهزًا من الترجمة فيحوّل أرقامه فقط.
String _uiDigits(BuildContext context, Object value) {
  final text = '$value';
  if (Localizations.localeOf(context).languageCode != 'ar') return text;
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  return text.replaceAllMapped(RegExp(r'[0-9]'), (m) {
    return eastern[int.parse(m[0]!)];
  });
}

int? _parsePageInput(String raw) {
  final western = raw.trim().replaceAllMapped(
    RegExp('[٠-٩]'),
    (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
  );
  final page = int.tryParse(western);
  if (page == null || page < 1 || page > 604) return null;
  return page;
}

enum _MushafActivityKind { reading, khatma }

class _RecentActivity {
  final int page;
  final int surah;
  final int verse;
  final _MushafActivityKind kind;
  final String? planId;
  final int updatedAtMs;

  const _RecentActivity({
    required this.page,
    required this.surah,
    required this.verse,
    required this.kind,
    this.planId,
    required this.updatedAtMs,
  });

  String get dedupeKey => '${kind.name}:$surah:${planId ?? ''}';

  Map<String, Object?> toJson() => {
    'p': page,
    's': surah,
    'v': verse,
    'k': kind.name,
    if (planId != null) 'plan': planId,
    't': updatedAtMs,
  };

  static _RecentActivity? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final page = raw['p'];
    final surah = raw['s'];
    final verse = raw['v'];
    if (page is! int || surah is! int || verse is! int) return null;
    if (page < 1 || page > 604 || surah < 1 || surah > 114 || verse < 1) {
      return null;
    }
    return _RecentActivity(
      page: page,
      surah: surah,
      verse: verse,
      kind: raw['k'] == 'khatma'
          ? _MushafActivityKind.khatma
          : _MushafActivityKind.reading,
      planId: raw['plan'] is String ? raw['plan'] as String : null,
      updatedAtMs: raw['t'] is int ? raw['t'] as int : 0,
    );
  }
}

class _VerseMark {
  final int surah;
  final int verse;
  final bool bookmarked;
  final bool highlighted;
  final String note;
  final int updatedAtMs;

  const _VerseMark({
    required this.surah,
    required this.verse,
    this.bookmarked = false,
    this.highlighted = false,
    this.note = '',
    this.updatedAtMs = 0,
  });

  String get key => '$surah:$verse';
  bool get isEmpty => !bookmarked && !highlighted && note.trim().isEmpty;

  _VerseMark copyWith({
    bool? bookmarked,
    bool? highlighted,
    String? note,
    int? updatedAtMs,
  }) {
    return _VerseMark(
      surah: surah,
      verse: verse,
      bookmarked: bookmarked ?? this.bookmarked,
      highlighted: highlighted ?? this.highlighted,
      note: note ?? this.note,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, Object?> toJson() => {
    's': surah,
    'v': verse,
    if (bookmarked) 'b': true,
    if (highlighted) 'h': true,
    if (note.isNotEmpty) 'n': note,
    't': updatedAtMs,
  };

  static _VerseMark? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final surah = raw['s'];
    final verse = raw['v'];
    if (surah is! int || verse is! int) return null;
    if (surah < 1 || surah > 114 || verse < 1) return null;
    if (verse > quran.getVerseCount(surah)) return null;
    return _VerseMark(
      surah: surah,
      verse: verse,
      bookmarked: raw['b'] == true,
      highlighted: raw['h'] == true,
      note: raw['n'] is String ? raw['n'] as String : '',
      updatedAtMs: raw['t'] is int ? raw['t'] as int : 0,
    );
  }
}

class _KhatmaPlan {
  final String id;
  final int number;
  final String mode; // days | pages
  final int goalDays;
  final int pagesPerDay;
  final int startPage;
  final Set<int> completedPages;
  final int createdAtMs;
  final int completedWards;
  final String lastCompletedDate;

  /// اسم اختياري يكتبه المستخدم عند إنشاء الختمة (فارغ للخطط القديمة).
  final String name;

  /// تواريخ إتمام الورد (yyyy-MM-dd) لعرض آخر ٧ أيام والسلسلة بصدق؛
  /// الخطط القديمة تبدأ فارغة ولا تُخترع لها تواريخ.
  final List<String> wardDates;

  const _KhatmaPlan({
    required this.id,
    required this.number,
    required this.mode,
    required this.goalDays,
    required this.pagesPerDay,
    required this.startPage,
    required this.completedPages,
    required this.createdAtMs,
    required this.completedWards,
    required this.lastCompletedDate,
    this.name = '',
    this.wardDates = const [],
  });

  bool get finished => completedPages.length >= 604;
  double get progress => (completedPages.length / 604).clamp(0.0, 1.0);
  int get remainingPages => (604 - completedPages.length).clamp(0, 604);
  int get remainingDays =>
      remainingPages == 0 ? 0 : (remainingPages / pagesPerDay).ceil();

  int get ageDays {
    if (createdAtMs <= 0) return 0;
    final created = DateTime.fromMillisecondsSinceEpoch(createdAtMs);
    final now = DateTime.now();
    final a = DateTime(created.year, created.month, created.day);
    final b = DateTime(now.year, now.month, now.day);
    return b.difference(a).inDays.clamp(0, 100000);
  }

  /// صفحات الختمة بترتيب القراءة بدءًا من صفحة البداية، مع
  /// الالتفاف بعد 604 حتى تكتمل قراءة المصحف كله مرة واحدة.
  List<int> get sequencePages =>
      List<int>.generate(604, (i) => ((startPage - 1 + i) % 604) + 1);

  List<int> get nextWardPages => sequencePages
      .where((page) => !completedPages.contains(page))
      .take(pagesPerDay)
      .toList();

  int get currentPage {
    final ward = nextWardPages;
    return ward.isEmpty ? startPage : ward.first;
  }

  /// صفحات ورد اليوم الحالي كقطعة ثابتة من تسلسل القراءة:
  /// القطعة التي فيها أول صفحة غير منجزة، بطول [pagesPerDay]
  /// من بداية التسلسل (آخر قطعة قد تقصر عند نهاية المصحف).
  /// ثابتة لا تتدحرج مع كل صفحة تُنجز، فآخر صفحة فيها هي
  /// آخر صفحة في ورد اليوم فعلًا (ورد ٢١: الصفحات ١–٢١ ثم
  /// ٢٢–٤٢ وهكذا، مع الالتفاف بعد ٦٠٤ بحسب صفحة البداية).
  List<int> get currentWardChunkPages {
    if (pagesPerDay <= 0 || finished) return const [];
    final sequence = sequencePages;
    final firstPending = sequence.indexWhere(
      (page) => !completedPages.contains(page),
    );
    if (firstPending < 0) return const [];
    final chunkStart = (firstPending ~/ pagesPerDay) * pagesPerDay;
    final chunkEnd = (chunkStart + pagesPerDay).clamp(0, sequence.length);
    return sequence.sublist(chunkStart, chunkEnd);
  }

  /// هل [page] هي آخر صفحة في ورد اليوم؟ آخر صفحة في القطعة
  /// الحالية، أو الصفحة الوحيدة الباقية منها لو أُنجزت بغير
  /// ترتيب. الصفحة المنجزة أصلًا أو خارج القطعة ليست أخيرة.
  bool isLastWardPage(int page) {
    final chunk = currentWardChunkPages;
    if (!chunk.contains(page) || completedPages.contains(page)) {
      return false;
    }
    if (page == chunk.last) return true;
    return chunk.where((item) => !completedPages.contains(item)).length == 1;
  }

  /// هل إتمام [page] الآن يُكمل ورد اليوم كله؟ فقط لو هي من
  /// القطعة الحالية وباقي صفحاتها منجزة؛ القفز لآخر صفحة
  /// وحدها لا يدّعي إتمام ورد لم تُقرأ صفحاته.
  bool completesWardWith(int page) {
    final chunk = currentWardChunkPages;
    return chunk.contains(page) &&
        !completedPages.contains(page) &&
        chunk.every((item) => item == page || completedPages.contains(item));
  }

  /// صفحات ورد اليوم التي مرّ بها القارئ حتى [page]: قلب
  /// الصفحات يدويًا بلا صح ثم ضغطة صح قبل نهاية الورد أو
  /// عندها أو بعدها تحسبها كلها مرة واحدة.
  List<int> wardPagesThrough(int page) => mushafKhatmaPagesThrough(
    sequence: sequencePages,
    ward: currentWardChunkPages,
    page: page,
  );

  /// هل [page] قبل ورد اليوم في تسلسل القراءة (لم يصل إليه
  /// بعد)؟ عندها فقط تعيد علامة الصح لبداية الورد.
  bool isBeforeCurrentWard(int page) {
    final chunk = currentWardChunkPages;
    if (chunk.isEmpty) return false;
    final sequence = sequencePages;
    return sequence.indexOf(page) < sequence.indexOf(chunk.first);
  }

  _KhatmaPlan copyWith({
    String? mode,
    int? goalDays,
    int? pagesPerDay,
    int? startPage,
    Set<int>? completedPages,
    int? completedWards,
    String? lastCompletedDate,
    String? name,
    List<String>? wardDates,
  }) {
    return _KhatmaPlan(
      id: id,
      number: number,
      mode: mode ?? this.mode,
      goalDays: goalDays ?? this.goalDays,
      pagesPerDay: pagesPerDay ?? this.pagesPerDay,
      startPage: startPage ?? this.startPage,
      completedPages: completedPages ?? this.completedPages,
      createdAtMs: createdAtMs,
      completedWards: completedWards ?? this.completedWards,
      lastCompletedDate: lastCompletedDate ?? this.lastCompletedDate,
      name: name ?? this.name,
      wardDates: wardDates ?? this.wardDates,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'number': number,
    'mode': mode,
    'goalDays': goalDays,
    'pagesPerDay': pagesPerDay,
    'startPage': startPage,
    'completedPages': completedPages.toList()..sort(),
    'createdAtMs': createdAtMs,
    'completedWards': completedWards,
    'lastCompletedDate': lastCompletedDate,
    if (name.isNotEmpty) 'name': name,
    if (wardDates.isNotEmpty) 'wardDates': wardDates,
  };

  static _KhatmaPlan? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int readInt(String key, int fallback) {
      final value = raw[key];
      return value is int ? value : fallback;
    }

    final goalDays = readInt('goalDays', 30).clamp(1, 3650);
    final pagesPerDay = readInt(
      'pagesPerDay',
      (604 / goalDays).ceil(),
    ).clamp(1, 604);
    final completed = <int>{};
    final rawCompleted = raw['completedPages'];
    if (rawCompleted is List) {
      for (final value in rawCompleted) {
        final page = value is int ? value : int.tryParse('$value');
        if (page != null && page >= 1 && page <= 604) completed.add(page);
      }
    }
    final number = readInt('number', 1).clamp(1, 100000);
    return _KhatmaPlan(
      id: raw['id'] is String && (raw['id'] as String).isNotEmpty
          ? raw['id'] as String
          : 'khatma-$number',
      number: number,
      mode: raw['mode'] == 'pages' ? 'pages' : 'days',
      goalDays: goalDays,
      pagesPerDay: pagesPerDay,
      startPage: readInt('startPage', 1).clamp(1, 604),
      completedPages: completed,
      createdAtMs: readInt('createdAtMs', 0),
      completedWards: readInt('completedWards', 0).clamp(0, 100000),
      lastCompletedDate: raw['lastCompletedDate'] is String
          ? raw['lastCompletedDate'] as String
          : '',
      name: raw['name'] is String ? raw['name'] as String : '',
      wardDates: raw['wardDates'] is List
          ? (raw['wardDates'] as List).whereType<String>().toList()
          : const [],
    );
  }
}

abstract final class _MushafStore {
  static List<_RecentActivity> decodeRecent(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final out = <_RecentActivity>[];
      final seen = <String>{};
      for (final item in decoded) {
        final activity = _RecentActivity.fromJson(item);
        if (activity != null && seen.add(activity.dedupeKey)) {
          out.add(activity);
        }
      }
      out.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
      return out.take(5).toList();
    } catch (e) {
      ErrorLog.instance.record(
        'quran: recent pages JSON unreadable',
        StackTrace.current,
        kind: 'quran',
        where: 'quran:recent-decode',
        errorType: '${e.runtimeType}',
      );
      return const [];
    }
  }

  static Future<List<_RecentActivity>> loadRecent(
    SharedPreferences prefs,
  ) async {
    return decodeRecent(prefs.getString(_kRecentActivitiesKey));
  }

  static Future<List<_RecentActivity>> upsertRecent(
    SharedPreferences prefs,
    _RecentActivity activity,
  ) async {
    final current = await loadRecent(prefs);
    final next = <_RecentActivity>[
      activity,
      ...current.where((item) => item.dedupeKey != activity.dedupeKey),
    ].take(5).toList();
    await prefs.setString(
      _kRecentActivitiesKey,
      jsonEncode(next.map((item) => item.toJson()).toList()),
    );
    return next;
  }

  static Map<String, _VerseMark> decodeVerseMarks(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return {};
      final out = <String, _VerseMark>{};
      for (final item in decoded) {
        final mark = _VerseMark.fromJson(item);
        if (mark != null && !mark.isEmpty) out[mark.key] = mark;
      }
      return out;
    } catch (e) {
      ErrorLog.instance.record(
        'quran: verse marks JSON unreadable',
        StackTrace.current,
        kind: 'quran',
        where: 'quran:verse-marks-decode',
        errorType: '${e.runtimeType}',
      );
      return {};
    }
  }

  static Future<Map<String, _VerseMark>> loadVerseMarks(
    SharedPreferences prefs,
  ) async {
    return decodeVerseMarks(prefs.getString(_kVerseMarksKey));
  }

  static Future<void> saveVerseMarks(
    SharedPreferences prefs,
    Map<String, _VerseMark> marks,
  ) async {
    final list = marks.values.where((mark) => !mark.isEmpty).toList()
      ..sort((a, b) {
        final bySurah = a.surah.compareTo(b.surah);
        return bySurah != 0 ? bySurah : a.verse.compareTo(b.verse);
      });
    await prefs.setString(
      _kVerseMarksKey,
      jsonEncode(list.map((mark) => mark.toJson()).toList()),
    );
  }

  /// يبدّل علامة الآية فقط، ويحفظ أي تظليل أو ملاحظة قديمة عليها.
  static Future<bool> toggleVerseBookmark(
    SharedPreferences prefs,
    int surah,
    int verse,
  ) async {
    final marks = await loadVerseMarks(prefs);
    final key = '$surah:$verse';
    final current = marks[key] ?? _VerseMark(surah: surah, verse: verse);
    final next = current.copyWith(
      bookmarked: !current.bookmarked,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    if (next.isEmpty) {
      marks.remove(key);
    } else {
      marks[key] = next;
    }
    await saveVerseMarks(prefs, marks);
    return next.bookmarked;
  }

  static Future<List<_KhatmaPlan>> loadKhatmas(SharedPreferences prefs) async {
    final raw = prefs.getString(_kKhatmaPlansKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        final list = decoded is List
            ? decoded
            : decoded is Map && decoded['plans'] is List
            ? decoded['plans'] as List
            : const [];
        final plans = <_KhatmaPlan>[];
        for (final item in list) {
          final plan = _KhatmaPlan.fromJson(item);
          if (plan != null) plans.add(plan);
        }
        if (plans.isNotEmpty) {
          plans.sort((a, b) => a.number.compareTo(b.number));
          return plans;
        }
        // قائمة خطط فارغة صريحة («[]») تعني أن المستخدم حذف آخر
        // ختمة: لا نسقط للختمة القديمة أدناه فتُحيا من جديد.
        if (decoded is List || (decoded is Map && decoded['plans'] is List)) {
          return const [];
        }
      } catch (e) {
        ErrorLog.instance.record(
          'quran: khatma plans JSON unreadable',
          StackTrace.current,
          kind: 'quran',
          where: 'quran:khatma-plans-decode',
          errorType: '${e.runtimeType}',
        );
        // قيمة تالفة لا تُمسح هنا؛ الختمة القديمة أدناه تُعرض
        // في الذاكرة، ولا تُكتب فوقها إلا بفعل صريح من المستخدم.
      }
    }

    final completed = <int>{};
    for (final value in prefs.getStringList('quran_completed_pages') ?? []) {
      final page = int.tryParse(value);
      if (page != null && page >= 1 && page <= 604) completed.add(page);
    }
    final hasLegacy =
        prefs.containsKey('khatmah_goal_days') ||
        prefs.containsKey('quran_completed_pages') ||
        prefs.containsKey('khatmah_pages_read') ||
        (prefs.getBool('quran_is_khatmah_entry') ?? false);
    if (!hasLegacy) return const [];

    final goalDays = (prefs.getInt('khatmah_goal_days') ?? 30).clamp(1, 3650);
    final pagesPerDay = (604 / goalDays).ceil().clamp(1, 604);
    final plan = _KhatmaPlan(
      id: 'khatma-1',
      number: 1,
      mode: 'days',
      goalDays: goalDays,
      pagesPerDay: pagesPerDay,
      startPage: 1,
      completedPages: completed,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      completedWards: completed.length ~/ pagesPerDay,
      lastCompletedDate: '',
    );
    if (raw == null || raw.isEmpty) {
      await saveKhatmas(prefs, [plan], activeId: plan.id);
    }
    return [plan];
  }

  static Future<void> saveKhatmas(
    SharedPreferences prefs,
    List<_KhatmaPlan> plans, {
    String? activeId,
  }) async {
    final sorted = [...plans]..sort((a, b) => a.number.compareTo(b.number));
    if (sorted.isEmpty) {
      // حذف آخر ختمة يمسح المفاتيح القديمة نفسها، لا يصفّرها:
      // وجودها (حتى فارغة/صفرًا) كان يجعل loadKhatmas يعتبرها
      // ختمة قديمة ويُحيي المحذوفة عند أول فتح تالٍ.
      await prefs.remove(_kKhatmaPlansKey);
      await prefs.remove('khatmah_goal_days');
      await prefs.remove('quran_completed_pages');
      await prefs.remove('khatmah_pages_read');
      await prefs.remove('quran_is_khatmah_entry');
      return;
    }
    await prefs.setString(
      _kKhatmaPlansKey,
      jsonEncode(sorted.map((plan) => plan.toJson()).toList()),
    );
    final active = sorted.firstWhere(
      (plan) => plan.id == activeId,
      orElse: () => sorted.firstWhere(
        (plan) => !plan.finished,
        orElse: () => sorted.last,
      ),
    );
    // مزامنة المفاتيح القديمة التي تقرأها الرئيسية والنسخ القديمة.
    await prefs.setInt('khatmah_goal_days', active.goalDays);
    await prefs.setStringList(
      'quran_completed_pages',
      active.completedPages.map((page) => '$page').toList()..sort(),
    );
    await prefs.setInt('khatmah_pages_read', active.completedPages.length);
  }
}

/// مفضلة السور القديمة قد تحمل رقمًا أو اسمًا عربيًا؛ الاثنان يُقرآن.
Set<int> _resolveFavoriteSurahs(Set<String> raw) {
  final out = <int>{};
  for (final value in raw) {
    final number = int.tryParse(value.trim());
    if (number != null && number >= 1 && number <= 114) {
      out.add(number);
      continue;
    }
    for (var surah = 1; surah <= 114; surah++) {
      if (quran.getSurahNameArabic(surah) == value.trim()) {
        out.add(surah);
        break;
      }
    }
  }
  return out;
}

class _MushafCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool showDot;

  const _MushafCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: ThalabTouch.min,
      height: ThalabTouch.min,
      child: Center(
        child: Tooltip(
          message: tooltip,
          child: Material(
            color: _mushafCard(context),
            shape: const CircleBorder(),
            elevation: 1.5,
            shadowColor: ThalabPalette.ember.withValues(alpha: 0.16),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox(
                // زر مرئي ٣٨ كما في المحاكاة، ومساحة لمس ٤٨ حوله.
                width: 36,
                height: 36,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(icon, size: 18, color: _mushafInk(context)),
                    if (showDot)
                      PositionedDirectional(
                        top: 7,
                        start: 7,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: ThalabPalette.orange,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HexBadge extends StatelessWidget {
  final String text;

  const _HexBadge({required this.text});

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: const _HexClipper(),
      child: Container(
        width: 42,
        height: 42,
        color: _mushafPeach(context),
        alignment: Alignment.center,
        child: Text(
          text,
          style: TextStyle(
            color: _mushafIsDark(context)
                ? ThalabPalette.peach
                : ThalabPalette.ember,
            fontWeight: FontWeight.w900,
            fontSize: text.length > 2 ? 12.5 : 15,
          ),
        ),
      ),
    );
  }
}

class _HexClipper extends CustomClipper<Path> {
  const _HexClipper();

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(size.width * 0.25, 0)
      ..lineTo(size.width * 0.75, 0)
      ..lineTo(size.width, size.height * 0.5)
      ..lineTo(size.width * 0.75, size.height)
      ..lineTo(size.width * 0.25, size.height)
      ..lineTo(0, size.height * 0.5)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _MushafCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;

  const _MushafCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(18),
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _mushafCard(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: ThalabPalette.ember.withValues(
              alpha: _mushafIsDark(context) ? 0.10 : 0.055,
            ),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        onLongPress: onLongPress,
        child: content,
      ),
    );
  }
}

Widget _mushafSectionTitle(BuildContext context, String text) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
    child: Text(
      text,
      style: TextStyle(
        color: _mushafInk(context),
        fontSize: 16,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

Widget _mushafDots(BuildContext context, int count, int index) {
  if (count <= 1) return const SizedBox(height: 8);
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: ThalabMotion.effective(
              context,
              const Duration(milliseconds: 220),
            ),
            width: i == index ? 18 : 7,
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: i == index
                  ? ThalabPalette.orange
                  : ThalabPalette.orange.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
      ],
    ),
  );
}
