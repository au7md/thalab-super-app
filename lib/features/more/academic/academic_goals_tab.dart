part of 'academic_hub.dart';

/// تبويب أهداف الدراسة — اتقصّت من academic_hub.dart زي ما هي.

class _StudyGoalsTab extends StatefulWidget {
  const _StudyGoalsTab();

  @override
  State<_StudyGoalsTab> createState() => _StudyGoalsTabState();
}

class _StudyGoalsTabState extends State<_StudyGoalsTab> {
  final _hub = ThalabHubService.instance;
  List<Map<String, dynamic>> _exams = [];

  @override
  void initState() {
    super.initState();
    _loadExams();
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

  void _addSubjectDialog() {
    final l10n = AppLocalizations.of(context);
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController(text: '10');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.studentsAddSubject),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: l10n.studentsSubjectNameHint,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.studentsTargetHours),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ThalabTheme.foxOrange,
              foregroundColor: ThalabTheme.onAccent,
            ),
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final target =
                  parseLocalizedNumber(targetCtrl.text)?.round() ?? 10;
              if (name.isEmpty) return;
              await _hub.addSubject(name, target);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.commonAdd),
          ),
        ],
      ),
    );
  }

  void _addExamDialog() {
    final l10n = AppLocalizations.of(context);
    final nameCtrl = TextEditingController();
    DateTime? picked;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(l10n.studentsAddExam),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: l10n.studentsExamNameHint,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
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
                    initialDate: now,
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 3),
                  );
                  if (d != null) setD(() => picked = d);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ThalabTheme.foxOrange,
                foregroundColor: ThalabTheme.onAccent,
              ),
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty || picked == null) return;
                setState(() {
                  _exams.add({
                    'name': name,
                    'date': DateTime(
                      picked!.year,
                      picked!.month,
                      picked!.day,
                    ).toIso8601String(),
                  });
                  _exams.sort(
                    (a, b) => '${a['date']}'.compareTo('${b['date']}'),
                  );
                });
                await _saveExams();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(l10n.commonSave),
            ),
          ],
        ),
      ),
    );
  }

  Widget _examsSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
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
            Icon(Icons.event_note_rounded, color: primary, size: 20),
            const SizedBox(width: 6),
            Text(
              l10n.studentsUpcomingExams,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14.5,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _addExamDialog,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.commonAdd),
            ),
          ],
        ),
        if (upcoming.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              l10n.studentsNoExams,
              style: TextStyle(color: thalabMuted(context), fontSize: 12),
            ),
          ),
        for (final e in upcoming) _examRow(context, e, now),
        if (past.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            l10n.studentsPastExams,
            style: TextStyle(
              color: thalabMuted(context),
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          for (final e in past) _examRow(context, e, now),
        ],
      ],
    );
  }

  Widget _examRow(BuildContext context, Map<String, dynamic> e, DateTime now) {
    final l10n = AppLocalizations.of(context);
    final days = examDaysLeft('${e['date']}', now) ?? 0;
    final d = DateTime.tryParse('${e['date']}');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          _daysBadge(context, days),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${e['name']}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (d != null)
                  Text(
                    '${d.year}/${d.month}/${d.day}',
                    style: TextStyle(
                      color: thalabMuted(context),
                      fontSize: 11.5,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.studentsDeleteExam,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: MoreSunny.ember,
              size: 20,
            ),
            onPressed: () async {
              setState(() => _exams.remove(e));
              await _saveExams();
            },
          ),
        ],
      ),
    );
  }

  Widget _daysBadge(BuildContext context, int days) {
    final l10n = AppLocalizations.of(context);
    final color = days < 0
        ? thalabMuted(context)
        : days <= 3
            ? MoreSunny.ember
            : days <= 10
                ? MoreSunny.goldDeep
                : ThalabTheme.foxOrange;
    final label = days == 0
        ? l10n.studentsExamToday
        : days == 1
            ? l10n.studentsExamTomorrow
            : l10n.studentsExamInDays('$days');
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          width: 58,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                days == 0
                    ? l10n.studentsExamToday
                    : days == 1
                        ? l10n.studentsExamTomorrow
                        : '$days',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              if (days > 1)
                Text(
                  l10n.studentsDaysUnit,
                  style: TextStyle(color: color, fontSize: 10),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final subjects = _hub.subjects;
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: ThalabTheme.foxOrange,
            foregroundColor: ThalabTheme.onAccent,
            onPressed: _addSubjectDialog,
            icon: const Icon(Icons.add_rounded),
            label: Text(l10n.studentsAddSubject),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              _examsSection(context),
              const SizedBox(height: 10),
              if (subjects.isEmpty)
                FoxEmptyState(
                  mood: FoxMood.studying,
                  title: l10n.studentsEmptyTitle,
                  subtitle: l10n.studentsEmptySubtitle,
                )
              else
                for (var i = 0; i < subjects.length; i++) ...[
                  _subjectCard(context, i, subjects[i]),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        );
      },
    );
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                  ),
                ),
              ),
              Text(
                '${(pct * 100).round()}%',
                style: TextStyle(
                  color: ThalabTheme.foxOrange,
                  fontWeight: FontWeight.w900,
                ),
              ),
              IconButton(
                tooltip: l10n.studentsDeleteSubject,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: MoreSunny.ember,
                  size: 20,
                ),
                onPressed: () => _confirmRemoveSubject(i, name),
              ),
            ],
          ),
          Semantics(
            label:
                '$name ${(pct * 100).round()}% — ${l10n.studentsDoneOfTarget(formatStudyMinutes(l10n, doneMin), '$targetHours')}',
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 8,
                  backgroundColor: Theme.of(context).dividerColor,
                  color: ThalabTheme.foxOrange,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.studentsDoneOfTarget(
                  formatStudyMinutes(l10n, doneMin),
                  '$targetHours',
                ),
                style: TextStyle(color: thalabMuted(context), fontSize: 12),
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: l10n.studentsMinus30,
                    icon: const Icon(
                      Icons.remove_circle_outline_rounded,
                      color: ThalabTheme.mutedSlate,
                      size: 21,
                    ),
                    onPressed: () {
                      Haptics.selectionClick();
                      _hub.adjustSubjectMinutes(i, -30);
                    },
                  ),
                  IconButton(
                    tooltip: l10n.studentsPlus30,
                    icon: Icon(
                      Icons.add_circle_rounded,
                      color: ThalabTheme.foxOrange,
                      size: 21,
                    ),
                    onPressed: () {
                      Haptics.selectionClick();
                      _hub.adjustSubjectMinutes(i, 30);
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ThalabTheme.foxOrange,
                side: BorderSide(
                  color: ThalabTheme.foxOrange.withValues(alpha: 0.5),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PomodoroProScreen(initialSubject: name),
                ),
              ),
              icon: const Icon(Icons.play_circle_fill_rounded, size: 18),
              label: Text(
                l10n.studentsStartFocus,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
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
      builder: (ctx) => AlertDialog(
        title: Text(l10n.studentsDeleteSubjectTitle),
        content: Text(l10n.studentsDeleteSubjectBody(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: MoreSunny.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok == true) _hub.removeSubject(i);
  }
}
