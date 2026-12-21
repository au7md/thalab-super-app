// منطق نقي إضافي لركن الطلاب (قابل للاختبار بلا واجهة).
//
// لا يغيّر أي مفتاح تخزين ولا شكل بيانات قائم: يقرأ نفس خرائط
// المواد/المواد الدراسية/البطاقات/الجدول كما هي محفوظة، ويحسب
// فوقها فقط (ترتيب/تصفية/هدف معدل/إضافة جماعية).

/// ترتيب المواد: 0 كما أُضيفت، 1 الأقل تقدمًا أولًا، 2 بالاسم.
/// يُرجع فهارس أصلية حتى تبقى عمليات التعديل/الحذف على المادة
/// الصحيحة مهما كان الترتيب المعروض. الترتيب مستقر عند التعادل.
List<int> sortSubjectIndexes(List<Map<String, dynamic>> subjects, int mode) {
  final indexes = List<int>.generate(subjects.length, (i) => i);
  double ratio(int i) {
    final targetMin =
        (((subjects[i]['target'] as num?)?.toInt() ?? 10).clamp(1, 300)) * 60;
    final done = ((subjects[i]['doneMinutes'] as num?)?.toInt() ?? 0).clamp(
      0,
      targetMin,
    );
    return targetMin == 0 ? 0 : done / targetMin;
  }

  indexes.sort((a, b) {
    final c = switch (mode) {
      1 => ratio(a).compareTo(ratio(b)),
      2 => '${subjects[a]['name'] ?? ''}'.toLowerCase().compareTo(
        '${subjects[b]['name'] ?? ''}'.toLowerCase(),
      ),
      _ => 0,
    };
    return c != 0 ? c : a.compareTo(b);
  });
  return indexes;
}

/// هل الاسم مكرر بين المواد (تجاهل حالة الأحرف والمسافات)؟
/// الربط بجلسات التركيز بالاسم، فالتكرار يجعل الرصيد غامضًا.
bool subjectNameTaken(
  List<Map<String, dynamic>> subjects,
  String name, {
  int exceptIndex = -1,
}) {
  final wanted = name.trim().toLowerCase();
  if (wanted.isEmpty) return false;
  for (var i = 0; i < subjects.length; i++) {
    if (i == exceptIndex) continue;
    if ('${subjects[i]['name'] ?? ''}'.trim().toLowerCase() == wanted) {
      return true;
    }
  }
  return false;
}

/// إجمالي مهام الأسبوع وعدد الأيام التي فيها مهام فعلًا.
({int tasks, int days}) weekTaskTotals(Map<String, List<String>> schedule) {
  var tasks = 0;
  var days = 0;
  for (final entry in schedule.entries) {
    if (entry.value.isEmpty) continue;
    days++;
    tasks += entry.value.length;
  }
  return (tasks: tasks, days: days);
}

/// نقاط الفصل المرجّحة (مجموع الساعات × التقدير).
double gpaTotalPoints(List<Map<String, dynamic>> courses) {
  var points = 0.0;
  for (final c in courses) {
    final cr = (c['credits'] as num?)?.toDouble() ?? 0;
    final gr = (c['grade'] as num?)?.toDouble() ?? 0;
    if (cr > 0) points += cr * gr;
  }
  return points;
}

/// معدل الفصل المطلوب للوصول لهدف تراكمي، أو null إن المدخلات
/// لا تصلح للحساب (ساعات سابقة ≤ 0، معدل/هدف خارج 0..4، أو لا
/// ساعات فصل). القيمة قد تتجاوز 4 أو تنزل عن 0 عمدًا: الواجهة
/// تعرضها بصدق كـ«محقق أصلًا» أو «غير ممكن هذا الفصل».
double? requiredSemesterGpa({
  required double? prevCredits,
  required double? prevGpa,
  required int semesterCredits,
  required double? target,
}) {
  if (prevCredits == null || prevGpa == null || target == null) return null;
  if (!prevCredits.isFinite || !prevGpa.isFinite || !target.isFinite) {
    return null;
  }
  if (prevCredits <= 0 || semesterCredits <= 0) return null;
  if (prevGpa < 0 || prevGpa > 4 || target < 0 || target > 4) return null;
  final total = prevCredits + semesterCredits;
  return (target * total - prevGpa * prevCredits) / semesterCredits;
}

/// تصفية البطاقات: بحث في الوجه/الظهر + مرشّح (0 الكل،
/// 1 المحفوظة، 2 غير المحفوظة). يُرجع فهارس أصلية.
List<int> filterFlashcardIndexes(
  List<Map<String, dynamic>> cards, {
  String query = '',
  int filter = 0,
}) {
  final q = query.trim().toLowerCase();
  return [
    for (var i = 0; i < cards.length; i++)
      if ((filter == 0 ||
              (filter == 1 && cards[i]['known'] == true) ||
              (filter == 2 && cards[i]['known'] != true)) &&
          (q.isEmpty ||
              '${cards[i]['front'] ?? ''}'.toLowerCase().contains(q) ||
              '${cards[i]['back'] ?? ''}'.toLowerCase().contains(q)))
        i,
  ];
}

/// إضافة جماعية: سطر لكل بطاقة «السؤال | الجواب» (أو تاب).
/// الأسطر الناقصة تُتخطى، والمكرر حرفيًا داخل النص نفسه مرة
/// واحدة. الشكل المحفوظ نفسه {front, back, known} بلا تغيير.
List<Map<String, dynamic>> parseBulkFlashcards(String text) {
  final out = <Map<String, dynamic>>[];
  final seen = <String>{};
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final sep = trimmed.contains('|')
        ? trimmed.indexOf('|')
        : trimmed.indexOf('\t');
    if (sep <= 0) continue;
    final front = trimmed.substring(0, sep).trim();
    final back = trimmed.substring(sep + 1).trim();
    if (front.isEmpty || back.isEmpty) continue;
    if (!seen.add('$front\u0000$back')) continue;
    out.add({'front': front, 'back': back, 'known': false});
  }
  return out;
}
