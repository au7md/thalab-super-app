import 'package:flutter/material.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../productivity/productivity_suite.dart';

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
    return Scaffold(backgroundColor: Colors.transparent, 
      appBar: AppBar(
        title: const Text('ركن الطلاب المتكامل'),
        actions: [
          IconButton(
            tooltip: 'مؤقت المذاكرة (بومودورو)',
            icon: const Icon(Icons.timer_rounded, color: ThalabTheme.foxOrange),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PomodoroProScreen()),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: ThalabTheme.foxOrange,
          unselectedLabelColor: ThalabTheme.mutedSlate,
          indicatorColor: ThalabTheme.foxOrange,
          tabs: const [
            Tab(icon: Icon(Icons.track_changes_rounded), text: 'الأهداف'),
            Tab(icon: Icon(Icons.calendar_view_week_rounded), text: 'المذاكرة'),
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

// =========================================================================
// 1. تبويب الأهداف والمواد الدراسية (مربوط مع بومودورو بالدقائق والساعات)
// =========================================================================
class _StudyGoalsTab extends StatefulWidget {
  const _StudyGoalsTab();

  @override
  State<_StudyGoalsTab> createState() => _StudyGoalsTabState();
}

class _StudyGoalsTabState extends State<_StudyGoalsTab> {
  final _hub = ThalabHubService.instance;

  void _addSubjectDialog() {
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController(text: '10');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة مادة / هدف'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'اسم المادة (مثال: GIS، مساحة مستوية)'),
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
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final target = int.tryParse(targetCtrl.text.trim()) ?? 10;
              if (name.isNotEmpty) {
                await _hub.addSubject(name, target);
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  String _formatMinutes(int totalMin) {
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (h == 0) return '$m د';
    if (m == 0) return '$h س';
    return '$h س $m د';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        return Scaffold(backgroundColor: Colors.transparent, 
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: ThalabTheme.foxOrange,
            foregroundColor: Colors.white,
            onPressed: _addSubjectDialog,
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة مادة'),
          ),
          body: _hub.subjects.isEmpty
              ? const FoxEmptyState(
                  mood: FoxMood.studying,
                  title: 'ابدأ رحلتك الدراسية 📚',
                  subtitle: 'أضف موادك وحدّد ساعات المذاكرة المستهدفة، واربطها بمؤقت بومودورو مباشرة.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: _hub.subjects.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (ctx, i) {
                    final sub = _hub.subjects[i];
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
                                child: Text(name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800, fontSize: 15.5)),
                              ),
                              Text(
                                '${(pct * 100).round()}%',
                                style: const TextStyle(
                                  color: ThalabTheme.foxOrange,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline_rounded,
                                    color: Colors.redAccent, size: 20),
                                onPressed: () => _hub.removeSubject(i),
                              ),
                            ],
                          ),
                          LinearProgressIndicator(
                            value: pct,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(8),
                            backgroundColor: Theme.of(context).dividerColor,
                            color: ThalabTheme.foxOrange,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'تم إنجاز ${_formatMinutes(doneMin)} من $targetHours ساعة',
                                style: TextStyle(color: thalabMuted(context), fontSize: 12),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'إنقاص 30 دقيقة',
                                    icon: const Icon(Icons.remove_circle_outline_rounded,
                                        color: ThalabTheme.mutedSlate, size: 21),
                                    onPressed: () {
                                      Haptics.selectionClick();
                                      _hub.adjustSubjectMinutes(i, -30);
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'إضافة 30 دقيقة',
                                    icon: const Icon(Icons.add_circle_rounded,
                                        color: ThalabTheme.foxOrange, size: 21),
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
                                side: BorderSide(color: ThalabTheme.foxOrange.withOpacity(0.5)),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PomodoroProScreen(initialSubject: name),
                                ),
                              ),
                              icon: const Icon(Icons.play_circle_fill_rounded, size: 18),
                              label: const Text('ابدأ جلسة تركيز لهذه المادة',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

// =========================================================================
// 2. تبويب جدول المذاكرة الأسبوعي
// =========================================================================
class _StudyScheduleTab extends StatefulWidget {
  const _StudyScheduleTab();

  @override
  State<_StudyScheduleTab> createState() => _StudyScheduleTabState();
}

class _StudyScheduleTabState extends State<_StudyScheduleTab> {
  final _hub = ThalabHubService.instance;
  final List<String> _days = [
    'السبت',
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];
  String _selectedDay = 'السبت';
  final TextEditingController _taskCtrl = TextEditingController();

  @override
  void dispose() {
    _taskCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final dayTasks = _hub.schedule[_selectedDay] ?? [];

        return Column(
          children: [
            SizedBox(
              height: 54,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                scrollDirection: Axis.horizontal,
                itemCount: _days.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final d = _days[i];
                  final active = d == _selectedDay;
                  return ChoiceChip(
                    label: Text(d),
                    selected: active,
                    selectedColor: ThalabTheme.foxOrange,
                    labelStyle: TextStyle(
                      color: active ? Colors.white : Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) => setState(() => _selectedDay = d),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _taskCtrl,
                      decoration: InputDecoration(
                        hintText: 'أضف حصة أو مهمة ليوم $_selectedDay...',
                        filled: true,
                        fillColor: Theme.of(context).cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Theme.of(context).dividerColor),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: ThalabTheme.foxOrange),
                    onPressed: () {
                      final t = _taskCtrl.text.trim();
                      if (t.isEmpty) return;
                      _hub.addScheduleTask(_selectedDay, t);
                      _taskCtrl.clear();
                    },
                    icon: const Icon(Icons.add_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: dayTasks.isEmpty
                  ? Center(
                      child: Text('لا توجد مهام مجدولة ليوم $_selectedDay',
                          style: TextStyle(color: thalabMuted(context))),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: dayTasks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.menu_book_rounded,
                                color: ThalabTheme.foxOrange, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(dayTasks[i],
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.redAccent, size: 20),
                              onPressed: () => _hub.removeScheduleTask(_selectedDay, i),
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
// 3. تبويب حاسبة المعدل التراكمي (GPA)
// =========================================================================
class _GpaCalculatorTab extends StatefulWidget {
  const _GpaCalculatorTab();

  @override
  State<_GpaCalculatorTab> createState() => _GpaCalculatorTabState();
}

class _GpaCalculatorTabState extends State<_GpaCalculatorTab> {
  final List<Map<String, dynamic>> _courses = [
    {'name': 'مادة 1', 'credits': 3, 'grade': 4.0},
    {'name': 'مادة 2', 'credits': 3, 'grade': 3.7},
  ];

  static const Map<String, double> _gradeScale = {
    'A+ (4.0)': 4.0,
    'A (3.7)': 3.7,
    'B+ (3.3)': 3.3,
    'B (3.0)': 3.0,
    'C+ (2.7)': 2.7,
    'C (2.3)': 2.3,
    'D (2.0)': 2.0,
    'F (0.0)': 0.0,
  };

  double get _gpa {
    double totalPoints = 0;
    int totalCredits = 0;
    for (final c in _courses) {
      final cr = c['credits'] as int;
      final gr = c['grade'] as double;
      totalPoints += cr * gr;
      totalCredits += cr;
    }
    return totalCredits == 0 ? 0.0 : totalPoints / totalCredits;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              const Text('المعدل التراكمي المتوقع (GPA)',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 6),
              Text(
                _gpa.toStringAsFixed(2),
                style: const TextStyle(
                    color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(_courses.length, (i) {
          final c = _courses[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('مادة ${i + 1}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                DropdownButton<int>(
                  value: c['credits'] as int,
                  items: [1, 2, 3, 4]
                      .map((cr) => DropdownMenuItem(value: cr, child: Text('$cr س')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _courses[i]['credits'] = v);
                  },
                ),
                const SizedBox(width: 10),
                DropdownButton<double>(
                  value: c['grade'] as double,
                  items: _gradeScale.entries
                      .map((e) => DropdownMenuItem(value: e.value, child: Text(e.key)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _courses[i]['grade'] = v);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colors.redAccent, size: 20),
                  onPressed: () => setState(() => _courses.removeAt(i)),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: ThalabTheme.foxOrange,
            side: const BorderSide(color: ThalabTheme.foxOrange),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () => setState(
            () => _courses.add({
              'name': 'مادة ${_courses.length + 1}',
              'credits': 3,
              'grade': 4.0,
            }),
          ),
          icon: const Icon(Icons.add_rounded),
          label: const Text('إضافة مادة جديدة',
              style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
