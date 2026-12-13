import 'dart:convert';
import 'dart:math';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../../core/app_routes.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/study_habits_logic.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../focus/pomodoro_screen.dart';

/// ركن الطلاب: أهداف (مواد + امتحانات بعدّ تقويمي)، جدول أسبوعي،
/// حاسبة GPA محفوظة، وبطاقات مراجعة. كل قراءة تخزين محصّنة في
/// study_habits_logic، والنصوص كلها من ARB (عربي/إنجليزي).
class StudentHubScreen extends StatefulWidget {
  const StudentHubScreen({super.key});

  @override
  State<StudentHubScreen> createState() => _StudentHubScreenState();
}

class _StudentHubScreenState extends State<StudentHubScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    ThalabHubService.instance.init();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(l10n.studentsTitle),
        actions: [
          IconButton(
            tooltip: l10n.studentsPomodoroTooltip,
            icon: Icon(Icons.timer_rounded, color: ThalabTheme.foxOrange),
            onPressed: () => AppRoutes.push(context, AppRoute.pomodoro),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: ThalabTheme.foxOrange,
          unselectedLabelColor: ThalabTheme.mutedSlate,
          indicatorColor: ThalabTheme.foxOrange,
          tabs: [
            Tab(
              icon: const Icon(Icons.track_changes_rounded),
              text: l10n.studentsTabGoals,
            ),
            Tab(
              icon: const Icon(Icons.calendar_view_week_rounded),
              text: l10n.studentsTabSchedule,
            ),
            Tab(
              icon: const Icon(Icons.calculate_rounded),
              text: l10n.studentsTabGpa,
            ),
            Tab(
              icon: const Icon(Icons.style_rounded),
              text: l10n.studentsTabCards,
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _StudyGoalsTab(),
          _StudyScheduleTab(),
          _GpaCalculatorTab(),
          _FlashcardsTab(),
        ],
      ),
    );
  }
}

String formatStudyMinutes(AppLocalizations l10n, int totalMin) {
  final h = totalMin ~/ 60;
  final m = totalMin % 60;
  if (h == 0) return l10n.studentsMinutesShort('$m');
  if (m == 0) return l10n.studentsHoursShort('$h');
  return l10n.studentsHoursMinutesShort('$h', '$m');
}

// =========================================================================
// 1. الأهداف: المواد + الامتحانات
// =========================================================================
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
              color: Colors.redAccent,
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
        ? Colors.redAccent
        : days <= 10
        ? Colors.orange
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
                  color: Colors.redAccent,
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
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok == true) _hub.removeSubject(i);
  }
}

// =========================================================================
// 2. الجدول الأسبوعي (يبدأ بالسبت؛ المفاتيح رمزية ثابتة، والمهام ذات
//    الوقت المكتوب أولًا مرتّبة بوقتها)
// =========================================================================
String scheduleDayLabel(AppLocalizations l10n, String code) => switch (code) {
  'sat' => l10n.studentsDaySat,
  'sun' => l10n.studentsDaySun,
  'mon' => l10n.studentsDayMon,
  'tue' => l10n.studentsDayTue,
  'wed' => l10n.studentsDayWed,
  'thu' => l10n.studentsDayThu,
  _ => l10n.studentsDayFri,
};

class _StudyScheduleTab extends StatefulWidget {
  const _StudyScheduleTab();

  @override
  State<_StudyScheduleTab> createState() => _StudyScheduleTabState();
}

class _StudyScheduleTabState extends State<_StudyScheduleTab> {
  final _hub = ThalabHubService.instance;
  String _selectedDay = scheduleDayCodeForWeekday(DateTime.now().weekday);
  final TextEditingController _taskCtrl = TextEditingController();

  @override
  void dispose() {
    _taskCtrl.dispose();
    super.dispose();
  }

  void _addTask() {
    final t = _taskCtrl.text.trim();
    if (t.isEmpty) return;
    _hub.addScheduleTask(_selectedDay, t);
    _taskCtrl.clear();
    Haptics.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final dayTasks = _hub.schedule[_selectedDay] ?? [];
        final selectedLabel = scheduleDayLabel(l10n, _selectedDay);
        return Column(
          children: [
            SizedBox(
              height: 54,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: scheduleDayCodes.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final code = scheduleDayCodes[i];
                  final label = scheduleDayLabel(l10n, code);
                  final active = code == _selectedDay;
                  final count = (_hub.schedule[code] ?? []).length;
                  return ChoiceChip(
                    label: Text(count == 0 ? label : '$label ($count)'),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: ThalabTheme.foxOrange,
                    labelStyle: TextStyle(
                      color: active
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) => setState(() => _selectedDay = code),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _taskCtrl,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addTask(),
                      decoration: InputDecoration(
                        hintText: l10n.studentsScheduleHint(selectedLabel),
                        filled: true,
                        fillColor: Theme.of(context).cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: l10n.studentsAddTask,
                    style: IconButton.styleFrom(backgroundColor: primary),
                    onPressed: _addTask,
                    icon: const Icon(Icons.add_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: dayTasks.isEmpty
                  ? Center(
                      child: FoxEmptyState(
                        mood: FoxMood.idle,
                        title: l10n.studentsNoTasksDay(selectedLabel),
                        subtitle: l10n.studentsNoTasksSubtitle,
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: dayTasks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.menu_book_rounded,
                              color: primary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                dayTasks[i],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.studentsDeleteTask,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.redAccent,
                                size: 20,
                              ),
                              onPressed: () =>
                                  _hub.removeScheduleTask(_selectedDay, i),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

// =========================================================================
// 3. حاسبة GPA: محفوظة، مع المعدل السابق (التراكمي الفعلي)
// =========================================================================
const List<MapEntry<String, double>> _gradeScale = [
  MapEntry('A+ (4.0)', 4.0),
  MapEntry('A (3.7)', 3.7),
  MapEntry('B+ (3.3)', 3.3),
  MapEntry('B (3.0)', 3.0),
  MapEntry('C+ (2.7)', 2.7),
  MapEntry('C (2.3)', 2.3),
  MapEntry('D+ (2.0)', 2.0),
  MapEntry('D (1.7)', 1.7),
  MapEntry('F (0.0)', 0.0),
];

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

// =========================================================================
// 4. بطاقات المراجعة: وجه/ظهر، قلب بالضغط، «أعرفها» محفوظة
// =========================================================================
class _FlashcardsTab extends StatefulWidget {
  const _FlashcardsTab();

  @override
  State<_FlashcardsTab> createState() => _FlashcardsTabState();
}

class _FlashcardsTabState extends State<_FlashcardsTab> {
  static const _kCards = 'thalab_flashcards_json';

  List<Map<String, dynamic>> _cards = [];
  bool _loaded = false;
  bool _studying = false;
  List<int> _order = [];
  int _pos = 0;
  bool _flipped = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final cards = parseFlashcards(prefs.getString(_kCards));
    if (mounted) {
      setState(() {
        _cards = cards;
        _loaded = true;
      });
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCards, jsonEncode(_cards));
  }

  void _addCardDialog() {
    final l10n = AppLocalizations.of(context);
    final frontCtrl = TextEditingController();
    final backCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.studentsCardsAdd),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: frontCtrl,
              decoration: InputDecoration(labelText: l10n.studentsCardsFront),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: backCtrl,
              maxLines: 3,
              decoration: InputDecoration(labelText: l10n.studentsCardsBack),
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
              final front = frontCtrl.text.trim();
              final back = backCtrl.text.trim();
              if (front.isEmpty || back.isEmpty) return;
              setState(
                () =>
                    _cards.add({'front': front, 'back': back, 'known': false}),
              );
              await _save();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.commonAdd),
          ),
        ],
      ),
    );
  }

  void _startStudy({bool shuffle = false}) {
    if (_cards.isEmpty) return;
    final order = List<int>.generate(_cards.length, (i) => i);
    if (shuffle) order.shuffle(Random());
    setState(() {
      _order = order;
      _pos = 0;
      _flipped = false;
      _studying = true;
    });
  }

  void _move(int delta) {
    if (_order.isEmpty) return;
    setState(() {
      _pos = (_pos + delta) % _order.length;
      if (_pos < 0) _pos += _order.length;
      _flipped = false;
    });
  }

  Future<void> _markKnown(bool known) async {
    final idx = _order[_pos];
    setState(() => _cards[idx]['known'] = known);
    await _save();
    _move(1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    if (_studying && _cards.isNotEmpty) return _studyView(context);
    final known = _cards.where((c) => c['known'] == true).length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ThalabTheme.foxOrange,
        foregroundColor: ThalabTheme.onAccent,
        onPressed: _addCardDialog,
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.studentsCardsAdd),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          if (_cards.isEmpty)
            FoxEmptyState(
              mood: FoxMood.studying,
              title: l10n.studentsCardsEmptyTitle,
              subtitle: l10n.studentsCardsEmptySubtitle,
            )
          else ...[
            Text(
              l10n.studentsCardsKnownCount('$known', '${_cards.length}'),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14.5,
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: l10n.studentsCardsKnownCount('$known', '${_cards.length}'),
              child: ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: known / _cards.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: Theme.of(context).dividerColor,
                  color: ThalabTheme.foxOrange,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThalabTheme.foxOrange,
                      foregroundColor: ThalabTheme.onAccent,
                    ),
                    onPressed: () => _startStudy(),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.studentsCardsStudy),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: l10n.studentsCardsShuffle,
                  onPressed: () => _startStudy(shuffle: true),
                  icon: const Icon(Icons.shuffle_rounded),
                ),
                IconButton(
                  tooltip: l10n.studentsCardsResetKnown,
                  onPressed: () async {
                    setState(() {
                      for (final c in _cards) {
                        c['known'] = false;
                      }
                    });
                    await _save();
                  },
                  icon: const Icon(Icons.restart_alt_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < _cards.length; i++) _cardRow(context, i),
          ],
        ],
      ),
    );
  }

  Widget _cardRow(BuildContext context, int i) {
    final l10n = AppLocalizations.of(context);
    final card = _cards[i];
    final known = card['known'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: known ? ThalabTheme.foxOrange : Theme.of(context).dividerColor,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${card['front']}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  '${card['back']}',
                  style: TextStyle(color: thalabMuted(context), fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (known)
            Chip(
              label: Text(
                l10n.studentsCardsKnownBadge,
                style: const TextStyle(fontSize: 11),
              ),
              visualDensity: VisualDensity.compact,
            ),
          IconButton(
            tooltip: l10n.studentsCardsDelete,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Colors.redAccent,
              size: 20,
            ),
            onPressed: () async {
              setState(() => _cards.removeAt(i));
              await _save();
            },
          ),
        ],
      ),
    );
  }

  Widget _studyView(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final card = _cards[_order[_pos]];
    final text = _flipped ? '${card['back']}' : '${card['front']}';
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.commonClose,
                onPressed: () => setState(() => _studying = false),
                icon: const Icon(Icons.close_rounded),
              ),
              Expanded(
                child: Text(
                  l10n.studentsCardsPosition('${_pos + 1}', '${_order.length}'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Semantics(
              button: true,
              label:
                  '$text — ${_flipped ? l10n.studentsCardsShowQuestion : l10n.studentsCardsShowAnswer}',
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () {
                  Haptics.selectionClick();
                  setState(() => _flipped = !_flipped);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: _flipped
                          ? ThalabTheme.foxOrange
                          : Theme.of(context).dividerColor,
                      width: _flipped ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      // تقليل الحركة: ظهور فوري بلا تلاشي/تكبير.
                      duration: ThalabMotion.effective(
                        context,
                        ThalabMotion.navItem,
                      ),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 0.96,
                            end: 1,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: Column(
                        key: ValueKey('$_pos-$_flipped'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: Text(
                              text,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ExcludeSemantics(
                            child: Text(
                              l10n.studentsCardsFlipHint,
                              style: TextStyle(
                                color: thalabMuted(context),
                                fontSize: 12,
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
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton(
                tooltip: l10n.studentsCardsPrev,
                onPressed: () => _move(-1),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _markKnown(false),
                  child: Text(l10n.studentsCardsDontKnow),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThalabTheme.foxOrange,
                    foregroundColor: ThalabTheme.onAccent,
                  ),
                  onPressed: () => _markKnown(true),
                  child: Text(l10n.studentsCardsKnow),
                ),
              ),
              IconButton(
                tooltip: l10n.studentsCardsNext,
                onPressed: () => _move(1),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
