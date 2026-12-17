part of 'academic_hub.dart';

/// تبويب جدول الدراسة — اتقصّت من academic_hub.dart زي ما هي.

class _StudyScheduleTab extends StatefulWidget {
  const _StudyScheduleTab();

  @override
  State<_StudyScheduleTab> createState() => _StudyScheduleTabState();
}

class _StudyScheduleTabState extends State<_StudyScheduleTab> {
  final _hub = ThalabHubService.instance;

  /// مهام اليوم المُنجزة (نفس مفتاح ويدجت ركن الطلاب): إنجاز
  /// يوم بعينه لا يحذف المهمة الأسبوعية المتكررة.
  Set<String> _doneToday = {};

  String get _doneKey {
    final n = DateTime.now();
    return 'student_tasks_done_${n.year}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }

  bool get _isToday =>
      _selectedDay == scheduleDayCodeForWeekday(DateTime.now().weekday);

  Future<void> _loadDone() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _doneToday = (prefs.getStringList(_doneKey) ?? const []).toSet(),
    );
  }

  Future<void> _toggleDone(String task) async {
    final next = {..._doneToday};
    if (!next.remove(task)) next.add(task);
    setState(() => _doneToday = next);
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_doneKey, next.toList()..sort());
  }

  String _selectedDay = scheduleDayCodeForWeekday(DateTime.now().weekday);
  final TextEditingController _taskCtrl = TextEditingController();

  @override
  void dispose() {
    _taskCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadDone();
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
                            if (_isToday)
                              IconButton(
                                tooltip: _doneToday.contains(dayTasks[i])
                                    ? l10n.studentsMarkTaskUndone
                                    : l10n.studentsMarkTaskDone,
                                icon: Icon(
                                  _doneToday.contains(dayTasks[i])
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  color: primary,
                                  size: 22,
                                ),
                                onPressed: () => _toggleDone(dayTasks[i]),
                              )
                            else
                              Icon(
                                Icons.menu_book_rounded,
                                color: primary,
                                size: 20,
                              ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                dayTasks[i],
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  decoration: _isToday &&
                                          _doneToday.contains(dayTasks[i])
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.studentsDeleteTask,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: MoreSunny.ember,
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
