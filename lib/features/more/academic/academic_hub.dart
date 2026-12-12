import 'dart:convert';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../../core/app_routes.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../focus/pomodoro_screen.dart';

/// ركن الطلاب: الأهداف (مواد + امتحانات بعدّ تنازلي)، جدول، وحاسبة GPA محفوظة.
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
    _tabController = TabController(length: 3, vsync: this);
    ThalabHubService.instance.init();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('ركن الطلاب المتكامل'),
        actions: [
          IconButton(
            tooltip: 'مؤقت المذاكرة (بومودورو)',
            icon: Icon(Icons.timer_rounded, color: ThalabTheme.foxOrange),
            onPressed: () => AppRoutes.push(context, AppRoute.pomodoro),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: ThalabTheme.foxOrange,
          unselectedLabelColor: ThalabTheme.mutedSlate,
          indicatorColor: ThalabTheme.foxOrange,
          tabs: const [
            Tab(icon: Icon(Icons.track_changes_rounded), text: 'الأهداف'),
            Tab(icon: Icon(Icons.calendar_view_week_rounded), text: 'الجدول'),
            Tab(icon: Icon(Icons.calculate_rounded), text: 'حاسبة GPA'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _StudyGoalsTab(),
          _StudyScheduleTab(),
          _GpaCalculatorTab(),
        ],
      ),
    );
  }
}

String formatStudyMinutes(int totalMin) {
  final h = totalMin ~/ 60;
  final m = totalMin % 60;
  if (h == 0) return '$m د';
  if (m == 0) return '$h س';
  return '$h س $m د';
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
    final raw = prefs.getString('thalab_exams_json');
    if (raw != null && raw.isNotEmpty && mounted) {
      setState(() {
        _exams = List<Map<String, dynamic>>.from(
          (jsonDecode(raw) as List).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
      });
    }
  }

  Future<void> _saveExams() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('thalab_exams_json', jsonEncode(_exams));
  }

  int _daysLeft(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return (DateTime(d.year, d.month, d.day).difference(today).inHours / 24).round();
  }

  void _addSubjectDialog() {
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController(text: '10');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة مادة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'اسم المادة (مثال: GIS، مساحة مستوية)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الساعات المستهدفة'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ThalabTheme.foxOrange,
              foregroundColor: ThalabTheme.onAccent,
            ),
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final target = int.tryParse(targetCtrl.text.trim()) ?? 10;
              if (name.isEmpty) return;
              await _hub.addSubject(name, target);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  void _addExamDialog() {
    final nameCtrl = TextEditingController();
    DateTime? picked;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('إضافة امتحان'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم المادة / الامتحان',
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text(
                  picked == null
                      ? 'اختر التاريخ'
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
              child: const Text('إلغاء'),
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
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _examsSection(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final upcoming = _exams
        .where((e) => _daysLeft('${e['date']}') >= 0)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.event_note_rounded, color: primary, size: 20),
            const SizedBox(width: 6),
            const Text(
              'الامتحانات القادمة',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _addExamDialog,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('إضافة'),
            ),
          ],
        ),
        if (upcoming.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'لا توجد امتحانات مسجلة',
              style: TextStyle(color: thalabMuted(context), fontSize: 12),
            ),
          ),
        for (final e in _exams)
          if (_daysLeft('${e['date']}') >= 0)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Row(
                children: [
                  _daysBadge(_daysLeft('${e['date']}')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${e['name']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'حذف الامتحان',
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
            ),
      ],
    );
  }

  Widget _daysBadge(int days) {
    final color = days <= 3
        ? Colors.redAccent
        : days <= 10
        ? Colors.orange
        : ThalabTheme.foxOrange;
    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            days == 0 ? 'اليوم' : '$days',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          if (days != 0)
            Text('يوم', style: TextStyle(color: color, fontSize: 10)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            label: const Text('إضافة مادة'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              _examsSection(context),
              const SizedBox(height: 10),
              if (subjects.isEmpty)
                const FoxEmptyState(
                  mood: FoxMood.studying,
                  title: 'ابدأ رحلتك الدراسية 📚',
                  subtitle: 'أضف موادك وحدّد ساعات المذاكرة المستهدفة، واربطها بمؤقت بومودورو مباشرة.',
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
    final name = sub['name'] as String;
    final targetHours = (sub['target'] as int).clamp(1, 300);
    final targetMin = targetHours * 60;
    final doneMin = ((sub['doneMinutes'] as int?) ?? 0).clamp(0, targetMin);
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
                tooltip: 'حذف المادة',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                  size: 20,
                ),
                onPressed: () => _confirmRemoveSubject(i, name),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: Theme.of(context).dividerColor,
              color: ThalabTheme.foxOrange,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'تم ${formatStudyMinutes(doneMin)} من $targetHours ساعة',
                style: TextStyle(color: thalabMuted(context), fontSize: 12),
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'إنقاص 30 دقيقة',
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
                    tooltip: 'إضافة 30 دقيقة',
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
                side: BorderSide(color: ThalabTheme.foxOrange.withValues(alpha: 0.5)),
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
              label: const Text(
                'ابدأ جلسة تركيز لهذه المادة',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRemoveSubject(int i, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المادة؟'),
        content: Text('سيُحذف تقدم «$name» نهائياً.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) _hub.removeSubject(i);
  }
}

// =========================================================================
// 2. الجدول الأسبوعي (الأسبوع يبدأ بالسبت، والمهام تُرتَّب بالوقت المكتوب)
// =========================================================================
class _StudyScheduleTab extends StatefulWidget {
  const _StudyScheduleTab();

  @override
  State<_StudyScheduleTab> createState() => _StudyScheduleTabState();
}

class _StudyScheduleTabState extends State<_StudyScheduleTab> {
  final _hub = ThalabHubService.instance;
  static const _days = [
    'السبت',
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];
  String _selectedDay = _todayArabicDay();
  final TextEditingController _taskCtrl = TextEditingController();

  static String _todayArabicDay() {
    // Dart: Monday=1 ... Sunday=7 → نحوّل لترتيب الأسبوع (السبت أولاً)
    const map = {
      6: 'السبت',
      7: 'الأحد',
      1: 'الإثنين',
      2: 'الثلاثاء',
      3: 'الأربعاء',
      4: 'الخميس',
      5: 'الجمعة',
    };
    return map[DateTime.now().weekday] ?? 'السبت';
  }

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
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final dayTasks = _hub.schedule[_selectedDay] ?? [];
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
                itemCount: _days.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final d = _days[i];
                  final active = d == _selectedDay;
                  final count = (_hub.schedule[d] ?? []).length;
                  return ChoiceChip(
                    label: Text(count == 0 ? d : '$d ($count)'),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: ThalabTheme.foxOrange,
                    labelStyle: TextStyle(
                      color: active
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) => setState(() => _selectedDay = d),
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
                        hintText: 'أضف حصة أو مهمة ليوم $_selectedDay...',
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
                    tooltip: 'إضافة المهمة',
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
                        title: 'لا توجد مهام ليوم $_selectedDay',
                        subtitle: 'أضف حصصك ومهامك واتابعها يوماً بيوم.',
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
                              tooltip: 'حذف المهمة',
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

  final List<Map<String, dynamic>> _courses = [
    {'name': 'مادة 1', 'credits': 3, 'grade': 4.0},
    {'name': 'مادة 2', 'credits': 3, 'grade': 3.7},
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

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kCourses);
    final prev = prefs.getString(_kPrev);
    if (raw != null && raw.isNotEmpty) {
      final list = (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .map(
            (c) => {
              'name': c['name'],
              'credits': (c['credits'] as num).toInt(),
              'grade': (c['grade'] as num).toDouble(),
            },
          )
          .toList();
      _courses
        ..clear()
        ..addAll(list);
    }
    if (prev != null && prev.isNotEmpty) {
      final p = Map<String, dynamic>.from(jsonDecode(prev) as Map);
      _prevCreditsCtrl.text = '${p['credits'] ?? ''}';
      _prevGpaCtrl.text = '${p['gpa'] ?? ''}';
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCourses, jsonEncode(_courses));
    await prefs.setString(
      _kPrev,
      jsonEncode({
        'credits': double.tryParse(_prevCreditsCtrl.text.trim()) ?? 0,
        'gpa': double.tryParse(_prevGpaCtrl.text.trim()) ?? 0,
      }),
    );
  }

  void _change(VoidCallback fn) {
    setState(fn);
    _save();
  }

  ({double semester, int credits}) get _semester {
    double points = 0;
    int credits = 0;
    for (final c in _courses) {
      final cr = c['credits'] as int;
      points += cr * (c['grade'] as double);
      credits += cr;
    }
    return (semester: credits == 0 ? 0.0 : points / credits, credits: credits);
  }

  double? get _cumulative {
    final prevCr = double.tryParse(_prevCreditsCtrl.text.trim());
    final prevGpa = double.tryParse(_prevGpaCtrl.text.trim());
    final s = _semester;
    if (prevCr == null || prevGpa == null || prevCr <= 0) return null;
    final totalCr = prevCr + s.credits;
    if (totalCr == 0) return null;
    return (prevCr * prevGpa + s.credits * s.semester) / totalCr;
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final s = _semester;
    final cum = _cumulative;
    final primary = Theme.of(context).colorScheme.primary;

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
                    ? 'معدل هذا الفصل (GPA)'
                    : 'المعدل التراكمي المتوقع',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                (cum ?? s.semester).toStringAsFixed(2),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${s.credits} ساعة في هذا الفصل'
                '${cum == null ? '' : '  •  فصل: ${s.semester.toStringAsFixed(2)}'}',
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
                'المعدل السابق (اختياري، لحساب التراكمي)',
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
                      decoration: const InputDecoration(
                        labelText: 'الساعات المكتسبة سابقاً',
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
                      decoration: const InputDecoration(
                        labelText: 'معدلك السابق',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < _courses.length; i++)
          Container(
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
                  child: Text(
                    'مادة ${i + 1}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DropdownButton<int>(
                  value: _courses[i]['credits'] as int,
                  items: [1, 2, 3, 4, 5]
                      .map(
                        (cr) =>
                            DropdownMenuItem(value: cr, child: Text('$cr س')),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _change(() => _courses[i]['credits'] = v);
                  },
                ),
                const SizedBox(width: 8),
                DropdownButton<double>(
                  value: _gradeScale.any((e) => e.value == _courses[i]['grade'])
                      ? _courses[i]['grade'] as double
                      : 0.0,
                  items: _gradeScale
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.value,
                          child: Text(e.key),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _change(() => _courses[i]['grade'] = v);
                  },
                ),
                IconButton(
                  tooltip: 'حذف المادة',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  onPressed: () => _change(() => _courses.removeAt(i)),
                ),
              ],
            ),
          ),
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
            () => _courses.add({
              'name': 'مادة ${_courses.length + 1}',
              'credits': 3,
              'grade': 4.0,
            }),
          ),
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'إضافة مادة',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        Text(
          'المعدل يُحفظ تلقائياً. التراكمي = (المعدل السابق × ساعاته + معدل الفصل × ساعاته) ÷ إجمالي الساعات.',
        ),
      ],
    );
  }
}
