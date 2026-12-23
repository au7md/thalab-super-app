part of 'academic_hub.dart';

/// تبويب الأهداف بلغة «لوحة حية»: ملخص فعلي، والامتحانات
/// (القادمة والسابقة) كروت مستقلة بلون قرب موعدها بعدّ تقويمي،
/// وكل مادة كارت مخصص بلونه الخافت وأيقونته ونسبة تقدمه وزر
/// جلسة تركيزها، مع بحث وترتيب وخطوة تعديل قابلة للتخصيص
/// وتعديل/حذف بتراجع، بلا زحمة. مفاتيح التخزين القائمة كما هي
/// (`student_subjects_json` عبر الخدمة، `thalab_exams_json`)،
/// والجديد مفتاحا تفضيل فقط: `students_subject_sort` و
/// `students_adjust_step_min` (يدخلان النسخة الاحتياطية).

/// ألوان المواد المخصصة بالتناوب من لوحة الركن الخافتة.
const _subjectAccents = <Color>[
  ThalabPalette.orange,
  ThalabPalette.gold,
  ThalabPalette.sage,
  ThalabPalette.clay,
  ThalabPalette.peach,
  ThalabPalette.ember,
];

class _StudyGoalsTab extends StatefulWidget {
  const _StudyGoalsTab();

  @override
  State<_StudyGoalsTab> createState() => _StudyGoalsTabState();
}

class _StudyGoalsTabState extends State<_StudyGoalsTab>
    with AutomaticKeepAliveClientMixin {
  final _hub = ThalabHubService.instance;
  List<Map<String, dynamic>> _exams = [];
  String _query = '';
  int _sortMode = 0;
  int _stepMin = 30;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadExams();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _sortMode = (prefs.getInt('students_subject_sort') ?? 0).clamp(0, 2);
      final step = prefs.getInt('students_adjust_step_min') ?? 30;
      _stepMin = const [15, 30, 60].contains(step) ? step : 30;
    });
  }

  Future<void> _setSortMode(int mode) async {
    setState(() => _sortMode = mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('students_subject_sort', mode);
  }

  Future<void> _setStep(int step) async {
    setState(() => _stepMin = step);
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('students_adjust_step_min', step);
  }

  Future<void> _loadExams() async {
    final prefs = await SharedPreferences.getInstance();
    // محصّن: تاريخ/اسم تالف يُسقَط وحده بدل إيقاع التبويب أو ظهور
    // امتحان وهمي «اليوم».
    final exams = parseExams(prefs.getString('thalab_exams_json'));
    if (mounted) setState(() => _exams = exams);
  }

  Future<void> _saveExams() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('thalab_exams_json', jsonEncode(_exams));
  }

  /// حفظ المواد بعد تعديل مباشر (نفس مفتاح الخدمة وشكلها)،
  /// ثم إعادة قراءة الخدمة حتى تنعكس على باقي الشاشات.
  Future<void> _persistSubjects() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('student_subjects_json', jsonEncode(_hub.subjects));
    await _hub.refresh();
  }

  void _snack(String message, {VoidCallback? onUndo}) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: onUndo == null
              ? null
              : SnackBarAction(label: l10n.studentsUndo, onPressed: onUndo),
        ),
      );
  }

  void _subjectDialog({int? editIndex}) {
    final l10n = AppLocalizations.of(context);
    final editing = editIndex != null;
    final current = editing ? _hub.subjects[editIndex] : null;
    final nameCtrl = TextEditingController(text: '${current?['name'] ?? ''}');
    final targetCtrl = TextEditingController(
      text: '${(current?['target'] as num?)?.toInt() ?? 10}',
    );
    showDialog(
      context: context,
      builder: (ctx) => _cornerDialog(
        ctx,
        title: editing ? l10n.studentsEditSubject : l10n.studentsAddSubject,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: _cornerFieldDecoration(
                ctx,
                accent: MoreCornerColors.students,
                labelText: l10n.studentsSubjectNameHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              decoration: _cornerFieldDecoration(
                ctx,
                accent: MoreCornerColors.students,
                labelText: l10n.studentsTargetHours,
              ),
            ),
          ],
        ),
        actions: [
          _cornerCancelButton(
            ctx,
            label: l10n.commonCancel,
            onPressed: () => Navigator.pop(ctx),
          ),
          _cornerConfirmButton(
            accent: MoreCornerColors.students,
            label: editing ? l10n.commonSave : l10n.commonAdd,
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final target =
                  (parseLocalizedNumber(targetCtrl.text)?.round() ?? 10).clamp(
                    1,
                    300,
                  );
              if (name.isEmpty) return;
              // الربط بجلسات التركيز بالاسم: التكرار يلخبط الرصيد.
              if (subjectNameTaken(
                _hub.subjects,
                name,
                exceptIndex: editIndex ?? -1,
              )) {
                _snack(l10n.studentsSubjectExists);
                return;
              }
              if (editing) {
                _hub.subjects[editIndex]['name'] = name;
                _hub.subjects[editIndex]['target'] = target;
                await _persistSubjects();
              } else {
                await _hub.addSubject(name, target);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _examDialog({Map<String, dynamic>? editing}) {
    final l10n = AppLocalizations.of(context);
    final nameCtrl = TextEditingController(text: '${editing?['name'] ?? ''}');
    DateTime? picked = editing == null
        ? null
        : DateTime.tryParse('${editing['date']}');
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => _cornerDialog(
          ctx,
          title: editing == null ? l10n.studentsAddExam : l10n.studentsEditExam,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: _cornerFieldDecoration(
                  ctx,
                  accent: ThalabPalette.accentReadable(context),
                  labelText: l10n.studentsExamNameHint,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ThalabPalette.readable(
                      ctx,
                      ThalabPalette.accentReadable(context),
                    ),
                    side: BorderSide(
                      color: ThalabPalette.accentReadable(context)
                          .withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ThalabRadius.md),
                    ),
                  ),
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: Text(
                    picked == null
                        ? l10n.studentsPickDate
                        : '${picked!.year}/${picked!.month}/${picked!.day}',
                  ),
                  onPressed: () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: picked ?? now,
                      firstDate: DateTime(now.year - 1),
                      lastDate: DateTime(now.year + 3),
                    );
                    if (d != null) setD(() => picked = d);
                  },
                ),
              ),
            ],
          ),
          actions: [
            _cornerCancelButton(
              ctx,
              label: l10n.commonCancel,
              onPressed: () => Navigator.pop(ctx),
            ),
            _cornerConfirmButton(
              accent: ThalabPalette.accentSecondary(context),
              label: l10n.commonSave,
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty || picked == null) return;
                setState(() {
                  final entry = {
                    'name': name,
                    'date': DateTime(
                      picked!.year,
                      picked!.month,
                      picked!.day,
                    ).toIso8601String(),
                  };
                  if (editing == null) {
                    _exams.add(entry);
                  } else {
                    editing
                      ..['name'] = entry['name']
                      ..['date'] = entry['date'];
                  }
                  _exams.sort(
                    (a, b) => '${a['date']}'.compareTo('${b['date']}'),
                  );
                });
                await _saveExams();
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  String _examWhenLabel(AppLocalizations l10n, int days) => days == 0
      ? l10n.studentsExamToday
      : days == 1
      ? l10n.studentsExamTomorrow
      : l10n.studentsExamInDays('$days');

  Widget _summaryCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subjects = _hub.subjects;
    final totalTarget = _hub.totalStudyTargetMinutes;
    final totalDone = _hub.totalStudyDoneMinutes.clamp(0, totalTarget);
    final pct = _hub.studyProgress;
    final now = DateTime.now();
    Map<String, dynamic>? nearest;
    int? nearestDays;
    for (final e in _exams) {
      final d = examDaysLeft('${e['date']}', now);
      if (d != null && d >= 0 && (nearestDays == null || d < nearestDays)) {
        nearest = e;
        nearestDays = d;
      }
    }
    return _cornerPanel(
      context,
      accent: MoreCornerColors.students,
      emphasized: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.insights_rounded,
                accent: MoreCornerColors.students,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.studentsSummarySubjects('${subjects.length}'),
                  style: TextStyle(
                    fontWeight: ThalabType.heavy,
                    fontSize: ThalabType.title,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
              ),
              Text(
                '${(pct * 100).round()}%',
                style: TextStyle(
                  color: ThalabPalette.readable(
                    context,
                    MoreCornerColors.students,
                  ),
                  fontWeight: ThalabType.heavy,
                  fontSize: ThalabType.title,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            label: l10n.studentsSummaryProgress(
              formatStudyMinutes(l10n, totalDone),
              formatStudyMinutes(l10n, totalTarget),
            ),
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(ThalabRadius.pill),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 9,
                  backgroundColor: ThalabPalette.border(context),
                  color: MoreCornerColors.students,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.studentsSummaryProgress(
              formatStudyMinutes(l10n, totalDone),
              formatStudyMinutes(l10n, totalTarget),
            ),
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.bodySm,
              fontWeight: ThalabType.semibold,
            ),
          ),
          if (nearest != null && nearestDays != null) ...[
            const SizedBox(height: 4),
            Text(
              l10n.studentsNearestExam(
                '${nearest['name']}',
                _examWhenLabel(l10n, nearestDays),
              ),
              style: TextStyle(
                fontSize: ThalabType.bodySm,
                fontWeight: ThalabType.heavy,
                color: ThalabPalette.text(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _examsSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final upcoming = _exams
        .where((e) => (examDaysLeft('${e['date']}', now) ?? -1) >= 0)
        .toList();
    // السابقة كانت تختفي للأبد بلا حذف ممكن؛ تظهر الآن بقسمها.
    final past = _exams
        .where((e) => (examDaysLeft('${e['date']}', now) ?? 0) < 0)
        .toList()
        .reversed
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MoreCornerIcon(
              icon: Icons.event_note_rounded,
              accent: ThalabPalette.accentReadable(context),
              size: 42,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                l10n.studentsUpcomingExams,
                style: TextStyle(
                  fontWeight: ThalabType.heavy,
                  fontSize: ThalabType.title,
                  color: ThalabPalette.text(context),
                ),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: ThalabPalette.readable(
                  context,
                  ThalabPalette.accentReadable(context),
                ),
                textStyle: const TextStyle(fontWeight: ThalabType.heavy),
              ),
              onPressed: () => _examDialog(),
              icon: const Icon(Icons.add_rounded, size: 19),
              label: Text(l10n.commonAdd),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (upcoming.isEmpty)
          _cornerPanel(
            context,
            accent: ThalabPalette.accentReadable(context),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  size: 20,
                  color: ThalabPalette.muted(context),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.studentsNoExams,
                    style: TextStyle(
                      color: ThalabPalette.muted(context),
                      fontSize: ThalabType.body,
                      fontWeight: ThalabType.medium,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (final e in upcoming) ...[_examRow(context, e, now), moreCornerGap],
        if (past.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            l10n.studentsPastExams,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontWeight: ThalabType.bold,
              fontSize: ThalabType.body,
            ),
          ),
          const SizedBox(height: 10),
          for (final e in past) ...[_examRow(context, e, now), moreCornerGap],
        ],
      ],
    );
  }

  Color _examAccent(int days) => days < 0
      ? ThalabPalette.accentClay(context)
      : days <= 3
      ? ThalabPalette.accentReadable(context)
      : days <= 10
      ? ThalabPalette.gold
      : ThalabPalette.accent(context);

  Widget _examRow(BuildContext context, Map<String, dynamic> e, DateTime now) {
    final l10n = AppLocalizations.of(context);
    final days = examDaysLeft('${e['date']}', now) ?? 0;
    final d = DateTime.tryParse('${e['date']}');
    final accent = _examAccent(days);
    return _cornerPanel(
      context,
      accent: accent,
      emphasized: days >= 0 && days <= 3,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
      child: Row(
        children: [
          _daysBadge(context, days),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${e['name']}',
                  style: TextStyle(
                    fontWeight: ThalabType.bold,
                    fontSize: ThalabType.bodyLg,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
                if (d != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${d.year}/${d.month}/${d.day}',
                    style: TextStyle(
                      color: ThalabPalette.muted(context),
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.medium,
                    ),
                  ),
                ],
              ],
            ),
          ),
          _cornerIconButton(
            context,
            icon: Icons.edit_outlined,
            accent: accent,
            tooltip: l10n.studentsEditExam,
            onPressed: () => _examDialog(editing: e),
          ),
          const SizedBox(width: 6),
          _cornerIconButton(
            context,
            icon: Icons.delete_outline_rounded,
            accent: ThalabPalette.accentReadable(context),
            tooltip: l10n.studentsDeleteExam,
            onPressed: () async {
              final removed = Map<String, dynamic>.from(e);
              setState(() => _exams.remove(e));
              await _saveExams();
              if (!mounted) return;
              _snack(
                l10n.studentsExamDeleted,
                onUndo: () async {
                  setState(() {
                    _exams.add(removed);
                    _exams.sort(
                      (a, b) => '${a['date']}'.compareTo('${b['date']}'),
                    );
                  });
                  await _saveExams();
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _daysBadge(BuildContext context, int days) {
    final l10n = AppLocalizations.of(context);
    final accent = _examAccent(days);
    final color = days < 0
        ? ThalabPalette.muted(context)
        : ThalabPalette.readable(context, accent);
    final label = days < 0
        ? '${l10n.studentsPastExams}: ${-days} ${l10n.studentsDaysUnit}'
        : _examWhenLabel(l10n, days);
    final dark = ThalabPalette.isDark(context);
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          width: 60,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: dark ? 0.24 : 0.14),
            borderRadius: BorderRadius.circular(ThalabRadius.md),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  days == 0
                      ? l10n.studentsExamToday
                      : days == 1
                      ? l10n.studentsExamTomorrow
                      : '${days.abs()}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: TextStyle(
                    color: color,
                    fontWeight: ThalabType.heavy,
                    fontSize: 16,
                    height: 1.25,
                  ),
                ),
              ),
              if (days > 1 || days < -1)
                Text(
                  l10n.studentsDaysUnit,
                  style: TextStyle(
                    color: color,
                    fontSize: ThalabType.caption,
                    fontWeight: ThalabType.semibold,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controlsRow(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: MoreCornerColors.students,
      backgroundColor: ThalabPalette.card(context),
      side: BorderSide(color: ThalabPalette.border(context)),
      labelStyle: TextStyle(
        fontSize: ThalabType.bodySm,
        fontWeight: ThalabType.bold,
        color: selected ? ThalabPalette.ink : ThalabPalette.text(context),
      ),
      visualDensity: VisualDensity.compact,
      onSelected: (_) => onTap(),
    );
    Widget label(String text) => Text(
      text,
      style: TextStyle(
        fontSize: ThalabType.bodySm,
        fontWeight: ThalabType.heavy,
        color: ThalabPalette.muted(context),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration:
              _cornerFieldDecoration(
                context,
                accent: MoreCornerColors.students,
                hintText: l10n.studentsSearchSubjects,
              ).copyWith(
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: ThalabPalette.muted(context),
                ),
              ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            label(l10n.studentsSortLabel),
            chip(
              l10n.studentsSortOriginal,
              _sortMode == 0,
              () => _setSortMode(0),
            ),
            chip(
              l10n.studentsSortProgress,
              _sortMode == 1,
              () => _setSortMode(1),
            ),
            chip(l10n.studentsSortName, _sortMode == 2, () => _setSortMode(2)),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            label(l10n.studentsAdjustStep),
            for (final step in const [15, 30, 60])
              chip(
                l10n.studentsMinutesShort('$step'),
                _stepMin == step,
                () => _setStep(step),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final subjects = _hub.subjects;
        final q = _query.trim().toLowerCase();
        final visible = sortSubjectIndexes(subjects, _sortMode)
            .where(
              (i) =>
                  q.isEmpty ||
                  '${subjects[i]['name'] ?? ''}'.toLowerCase().contains(q),
            )
            .toList();
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: _cornerAddFab(
            accent: MoreCornerColors.students,
            label: l10n.studentsAddSubject,
            onPressed: () => _subjectDialog(),
          ),
          body: ListView.builder(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 96),
            // عناصر كدوال بناء: بطاقات المواد بتتكوّن لما تظهر بدل
            // ما كل مواد المستخدم تتبني مرة واحدة مع الأقسام الثابتة.
            itemCount: _itemCount(visible, subjects),
            itemBuilder: (context, index) =>
                _buildItem(context, index, l10n, visible, subjects),
          ),
        );
      },
    );
  }

  /// عدد عناصر الشاشة: أقسام ثابتة + بطاقات المواد المرئية.
  int _itemCount(List<int> visible, List<Map<String, dynamic>> subjects) {
    const header = 3; // الملخص + الفاصل + الامتحانات
    const title = 1; // عنوان «الأهداف»
    if (subjects.isEmpty) return header + title + 1;
    const controls = 2; // صف الترتيب + الفاصل
    final empty = visible.isEmpty ? 1 : 0;
    return header + title + controls + empty + visible.length * 2;
  }

  Widget _buildItem(
    BuildContext context,
    int index,
    AppLocalizations l10n,
    List<int> visible,
    List<Map<String, dynamic>> subjects,
  ) {
    if (index == 0) return _summaryCard(context);
    if (index == 1) return const SizedBox(height: 14);
    if (index == 2) return _examsSection(context);
    if (index == 3) {
      return MoreCornerSectionTitle(
        title: l10n.studentsTabGoals,
        icon: Icons.track_changes_rounded,
      );
    }
    if (subjects.isEmpty) {
      return _cornerPanel(
        context,
        accent: MoreCornerColors.students,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: FoxEmptyState(
          mood: FoxMood.studying,
          title: l10n.studentsEmptyTitle,
          subtitle: l10n.studentsEmptySubtitle,
        ),
      );
    }
    if (index == 4) return _controlsRow(context);
    if (index == 5) return const SizedBox(height: 12);
    var at = index - 6;
    if (visible.isEmpty) {
      if (at == 0) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            l10n.studentsNoSearchResults,
            textAlign: TextAlign.center,
            style: TextStyle(color: ThalabPalette.muted(context)),
          ),
        );
      }
      at -= 1;
    }
    final subjectPos = at ~/ 2;
    if (subjectPos >= visible.length) return const SizedBox.shrink();
    final i = visible[subjectPos];
    if (at.isEven) return _subjectCard(context, i, subjects[i]);
    return moreCornerGap;
  }

  Widget _subjectCard(BuildContext context, int i, Map<String, dynamic> sub) {
    final l10n = AppLocalizations.of(context);
    final name = '${sub['name'] ?? ''}';
    final targetHours = ((sub['target'] as num?)?.toInt() ?? 10).clamp(1, 300);
    final targetMin = targetHours * 60;
    final doneMin = ((sub['doneMinutes'] as num?)?.toInt() ?? 0).clamp(
      0,
      targetMin,
    );
    final pct = (doneMin / targetMin).clamp(0.0, 1.0);
    final complete = doneMin >= targetMin;
    final accent = _subjectAccents[i % _subjectAccents.length];
    final readable = ThalabPalette.readable(context, accent);
    final dark = ThalabPalette.isDark(context);

    return _cornerPanel(
      context,
      accent: accent,
      emphasized: complete,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 15, 12, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MoreCornerIcon(
                icon: Icons.menu_book_rounded,
                accent: accent,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    fontWeight: ThalabType.bold,
                    fontSize: ThalabType.bodyLg,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: dark ? 0.24 : 0.14),
                  borderRadius: BorderRadius.circular(ThalabRadius.pill),
                ),
                child: Text(
                  '${(pct * 100).round()}%',
                  style: TextStyle(
                    color: readable,
                    fontWeight: ThalabType.heavy,
                    fontSize: ThalabType.body,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _cornerIconButton(
                context,
                icon: Icons.edit_outlined,
                accent: accent,
                tooltip: l10n.studentsEditSubject,
                onPressed: () => _subjectDialog(editIndex: i),
              ),
              const SizedBox(width: 6),
              _cornerIconButton(
                context,
                icon: Icons.delete_outline_rounded,
                accent: ThalabPalette.accentReadable(context),
                tooltip: l10n.studentsDeleteSubject,
                onPressed: () => _confirmRemoveSubject(i, name),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            label:
                '$name ${(pct * 100).round()}% — ${l10n.studentsDoneOfTarget(formatStudyMinutes(l10n, doneMin), '$targetHours')}',
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(ThalabRadius.pill),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 9,
                  backgroundColor: ThalabPalette.border(context),
                  color: accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  complete
                      ? l10n.studentsSubjectDoneBadge
                      : '${l10n.studentsDoneOfTarget(formatStudyMinutes(l10n, doneMin), '$targetHours')} • ${l10n.studentsRemainingOfTarget(formatStudyMinutes(l10n, targetMin - doneMin))}',
                  style: TextStyle(
                    color: complete ? readable : ThalabPalette.muted(context),
                    fontSize: ThalabType.bodySm,
                    fontWeight: complete ? ThalabType.heavy : ThalabType.medium,
                    height: ThalabType.captionLineHeight,
                  ),
                ),
              ),
              _cornerIconButton(
                context,
                icon: Icons.remove_rounded,
                accent: accent,
                tooltip: l10n.studentsAdjustMinus('$_stepMin'),
                onPressed: () {
                  Haptics.selectionClick();
                  _hub.adjustSubjectMinutes(i, -_stepMin);
                },
              ),
              const SizedBox(width: 6),
              _cornerIconButton(
                context,
                icon: Icons.add_rounded,
                accent: accent,
                tooltip: l10n.studentsAdjustPlus('$_stepMin'),
                onPressed: () {
                  Haptics.selectionClick();
                  _hub.adjustSubjectMinutes(i, _stepMin);
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: readable,
                backgroundColor: accent.withValues(alpha: dark ? 0.16 : 0.09),
                side: BorderSide(color: accent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                ),
                textStyle: const TextStyle(
                  fontWeight: ThalabType.heavy,
                  fontSize: ThalabType.body,
                ),
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PomodoroProScreen(initialSubject: name),
                ),
              ),
              icon: const Icon(Icons.play_circle_fill_rounded, size: 19),
              label: Text(l10n.studentsStartFocus),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRemoveSubject(int i, String name) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _cornerDialog(
        ctx,
        title: l10n.studentsDeleteSubjectTitle,
        content: Text(l10n.studentsDeleteSubjectBody(name)),
        actions: [
          _cornerCancelButton(
            ctx,
            label: l10n.commonCancel,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: ThalabPalette.readable(
                ctx,
                ThalabPalette.accentReadable(context),
              ),
              textStyle: const TextStyle(fontWeight: ThalabType.heavy),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok == true) _hub.removeSubject(i);
  }
}
