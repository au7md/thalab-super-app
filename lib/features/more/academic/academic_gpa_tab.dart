part of 'academic_hub.dart';

/// تبويب حساب المعدل — اتقصّت من academic_hub.dart زي ما هي.

class _GpaCalculatorTab extends StatefulWidget {
  const _GpaCalculatorTab();

  @override
  State<_GpaCalculatorTab> createState() => _GpaCalculatorTabState();
}
class _GpaCalculatorTabState extends State<_GpaCalculatorTab> {
  static const _kCourses = 'thalab_gpa_courses_v2';
  static const _kPrev = 'thalab_gpa_prev_v1';

  List<Map<String, dynamic>> _courses = [
    {'name': '', 'credits': 3, 'grade': 4.0},
    {'name': '', 'credits': 3, 'grade': 3.7},
  ];
  final _prevCreditsCtrl = TextEditingController();
  final _prevGpaCtrl = TextEditingController();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _prevCreditsCtrl.dispose();
    _prevGpaCtrl.dispose();
    super.dispose();
  }

  static String _trimNum(double v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kCourses);
    if (raw != null && raw.isNotEmpty) {
      // محصّن: قيمة مشوّهة لا توقّع التبويب، وساعات خارج 1..6
      // لا تكسر قائمة الاختيار.
      _courses = parseGpaCourses(raw);
    }
    final prev = parsePrevGpa(prefs.getString(_kPrev));
    if (prev != null) {
      _prevCreditsCtrl.text = _trimNum(prev.credits);
      _prevGpaCtrl.text = _trimNum(prev.gpa);
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCourses, jsonEncode(_courses));
    await prefs.setString(
      _kPrev,
      jsonEncode({
        'credits': parseLocalizedNumber(_prevCreditsCtrl.text) ?? 0,
        'gpa': parseLocalizedNumber(_prevGpaCtrl.text) ?? 0,
      }),
    );
  }

  void _change(VoidCallback fn) {
    setState(fn);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final s = semesterGpa(_courses);
    final prevCredits = parseLocalizedNumber(_prevCreditsCtrl.text);
    final prevGpa = parseLocalizedNumber(_prevGpaCtrl.text);
    final cum = cumulativeGpa(
      prevCredits: prevCredits,
      prevGpa: prevGpa,
      semesterCredits: s.credits,
      semesterGpaValue: s.gpa,
    );
    // تنبيه صادق بدل رقم مستحيل: كتب شيئًا في السابق ولا يصلح للحساب.
    final prevInvalid =
        (_prevCreditsCtrl.text.trim().isNotEmpty ||
            _prevGpaCtrl.text.trim().isNotEmpty) &&
        cum == null;
    final primary = Theme.of(context).colorScheme.primary;
    final shown = cum ?? s.gpa;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Text(
                cum == null
                    ? l10n.studentsGpaSemester
                    : l10n.studentsGpaCumulative,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                shown == null ? '—' : shown.toStringAsFixed(2),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.studentsGpaSemesterCredits('${s.credits}') +
                    (cum == null || s.gpa == null
                        ? ''
                        : '  •  ${l10n.studentsGpaSemesterPart(s.gpa!.toStringAsFixed(2))}'),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.studentsGpaPrevTitle,
                style: TextStyle(color: thalabMuted(context), fontSize: 12),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _prevCreditsCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _change(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.studentsGpaPrevCredits,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _prevGpaCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _change(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.studentsGpaPrevValue,
                      ),
                    ),
                  ),
                ],
              ),
              if (prevInvalid) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.studentsGpaPrevInvalid,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < _courses.length; i++) _courseRow(context, i),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: primary,
            side: BorderSide(color: primary),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: () => _change(
            () => _courses.add({'name': '', 'credits': 3, 'grade': 4.0}),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text(
            l10n.studentsGpaAddCourse,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.studentsGpaNote,
          style: TextStyle(color: thalabMuted(context), fontSize: 11.5),
        ),
      ],
    );
  }

  Widget _courseRow(BuildContext context, int i) {
    final l10n = AppLocalizations.of(context);
    final course = _courses[i];
    final grade = (course['grade'] as num).toDouble();
    // تقدير محفوظ خارج السلّم (استيراد) يظهر كخيار إضافي بدل كسر القائمة.
    final gradeItems = [
      ..._gradeScale,
      if (!_gradeScale.any((e) => e.value == grade))
        MapEntry(grade.toStringAsFixed(2), grade),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              key: ValueKey('gpa-course-$i'),
              initialValue: '${course['name'] ?? ''}',
              decoration: InputDecoration(
                labelText: l10n.studentsGpaCourseName,
                hintText: l10n.studentsGpaCourseFallback('${i + 1}'),
                isDense: true,
                border: InputBorder.none,
              ),
              style: const TextStyle(fontWeight: FontWeight.bold),
              onChanged: (v) {
                // بلا setState: إعادة البناء أثناء الكتابة تفقد التركيز.
                course['name'] = v.trim();
                _save();
              },
            ),
          ),
          Semantics(
            label: l10n.studentsGpaCreditsLabel,
            child: DropdownButton<int>(
              value: (course['credits'] as num).toInt().clamp(1, 6),
              items: [1, 2, 3, 4, 5, 6]
                  .map(
                    (cr) => DropdownMenuItem(
                      value: cr,
                      child: Text(l10n.studentsGpaCreditsUnit('$cr')),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) _change(() => course['credits'] = v);
              },
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: l10n.studentsGpaGradeLabel,
            child: DropdownButton<double>(
              value: grade,
              items: gradeItems
                  .map(
                    (e) => DropdownMenuItem(value: e.value, child: Text(e.key)),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) _change(() => course['grade'] = v);
              },
            ),
          ),
          IconButton(
            tooltip: l10n.studentsDeleteSubject,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Colors.redAccent,
              size: 20,
            ),
            onPressed: () => _change(() => _courses.removeAt(i)),
          ),
        ],
      ),
    );
  }
}
