/// «قارن وصفِّ» (G2): مقارنة 2–4 صور جنبًا لجنب بتكبير متزامن،
/// وجلسة فرز سريعة (احتفظ/للسلة) لتنظيف جلسة تصوير — يكمل
/// المكررات (المتطابقة) بما هو مختلف لكنه زائد.
///
/// قرار النسخة الاحتياطية: لا شيء يدخل أصلًا — قرارات الجلسة
/// تعيش في الذاكرة فقط ولا تُكتب في أي مفتاح تفضيلات، فلا قرار
/// نسخة يُتخذ ولا معرّفات أصول تغادر الجهاز. الحذف نفسه يمر
/// بسلة نظام أندرويد القائمة حصرًا (قابل للاستعادة) عبر مسار
/// المعرض نفسه، ولا حذف تلقائي ولا «أفضل صورة» مُدّعاة أبدًا:
/// كل قرار قرار المستخدم وحده، وقابل للتراجع قبل التنفيذ.
enum CullDecision { keep, trash }

/// جلسة فرز نقية قابلة للاختبار: قائمة معرّفات بترتيب العرض،
/// قرار لكل صورة، مؤشر الحالي، وتراجع خطوة واحدة متكرر.
class CullSession {
  final List<String> ids;
  final Map<String, CullDecision> decisions;
  final int index;

  const CullSession({
    required this.ids,
    this.decisions = const <String, CullDecision>{},
    this.index = 0,
  });

  bool get isEmpty => ids.isEmpty;
  bool get isDone => index >= ids.length;
  String? get currentId => isDone ? null : ids[index];
  int get decidedCount => decisions.length;
  int get keepCount =>
      decisions.values.where((d) => d == CullDecision.keep).length;
  int get trashCount =>
      decisions.values.where((d) => d == CullDecision.trash).length;

  List<String> get trashIds => <String>[
        for (final id in ids)
          if (decisions[id] == CullDecision.trash) id,
      ];

  /// ما راجعه المستخدم فعلًا: ما مرّ عليه المؤشر في الفرز (قرارًا أو
  /// تخطيًا) وما قرّر فيه من شبكة المقارنة. ما عداه لم يُراجَع بعد،
  /// فيبقى محددًا في المعرض عند الرجوع (جلسة فوق السقف مثلًا).
  List<String> get reviewedIds => <String>[
        for (var i = 0; i < ids.length; i++)
          if (i < index || decisions.containsKey(ids[i])) ids[i],
      ];

  /// قرار على الصورة الحالية والتقدم للتالية. بعد النهاية لا شيء.
  CullSession decide(CullDecision decision) {
    final current = currentId;
    if (current == null) return this;
    return CullSession(
      ids: ids,
      decisions: <String, CullDecision>{...decisions, current: decision},
      index: index + 1,
    );
  }

  /// تخطي بلا قرار: الصورة تبقى كما هي ولا تدخل أي قائمة.
  CullSession skip() => isDone
      ? this
      : CullSession(ids: ids, decisions: decisions, index: index + 1);

  /// تراجع: رجوع صورة واحدة ومسح قرارها إن وجد، حتى بعد النهاية.
  CullSession undo() {
    if (index <= 0) return this;
    final previous = ids[index - 1];
    final next = Map<String, CullDecision>.of(decisions)..remove(previous);
    return CullSession(ids: ids, decisions: next, index: index - 1);
  }

  /// تغيير قرار صورة بعينها (من شبكة المقارنة) بلا تحريك المؤشر.
  CullSession decideId(String id, CullDecision? decision) {
    if (!ids.contains(id)) return this;
    final next = Map<String, CullDecision>.of(decisions);
    if (decision == null) {
      next.remove(id);
    } else {
      next[id] = decision;
    }
    return CullSession(ids: ids, decisions: next, index: index);
  }
}

/// شبكة المقارنة: 2 جنبًا لجنب، 3 (واحدة كبيرة واثنتان)،
/// 4 في مربع. كسور من مساحة العرض حتى تُختبر بلا واجهة.
List<({double x, double y, double w, double h})> compareCells(int count) {
  return switch (count) {
    2 => const [
        (x: 0.0, y: 0.0, w: 0.5, h: 1.0),
        (x: 0.5, y: 0.0, w: 0.5, h: 1.0),
      ],
    3 => const [
        (x: 0.0, y: 0.0, w: 0.5, h: 1.0),
        (x: 0.5, y: 0.0, w: 0.5, h: 0.5),
        (x: 0.5, y: 0.5, w: 0.5, h: 0.5),
      ],
    4 => const [
        (x: 0.0, y: 0.0, w: 0.5, h: 0.5),
        (x: 0.5, y: 0.0, w: 0.5, h: 0.5),
        (x: 0.0, y: 0.5, w: 0.5, h: 0.5),
        (x: 0.5, y: 0.5, w: 0.5, h: 0.5),
      ],
    _ => const [],
  };
}

/// هل يصلح العدد للمقارنة المتزامنة (2–4) أم للفرز فقط؟
bool canCompare(int count) => count >= 2 && count <= 4;

/// نتيجة رجوع شاشة المقارنة للمعرض: ما رُوجع (يُرفع تحديده) وما
/// نُقل للسلة فعلًا. غير المراجَع يبقى محددًا كما كان.
class CullReturn {
  final List<String> reviewedIds;
  final List<String> trashedIds;
  const CullReturn({required this.reviewedIds, this.trashedIds = const []});
}

/// سقف جلسة الفرز: جلسة تصوير واحدة، لا مكتبة كاملة دفعة واحدة
/// حتى يبقى القرار واعيًا صورةً صورة.
const int cullSessionCap = 200;
