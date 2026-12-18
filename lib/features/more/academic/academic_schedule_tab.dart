part of 'academic_hub.dart';

/// تبويب الجدول بلغة «لوحة حية»: أيام الأسبوع السبعة كاملة في
/// كارت واحد بلا تمرير ولا قص، ونظرة أسبوع وتقدم اليوم الفعليان،
/// وحقل إضافة واضح بوقت اختياري (بادئة HH:mm القائمة للترتيب)،
/// وكل مهمة كارت مستقل مخصص بلونه وحالة إنجازها، مع تعديل
/// ونسخ يوم وحذف بتراجع. التخزين كما هو: `student_schedule_json`
/// عبر الخدمة و`student_tasks_done_<date>` لإنجاز اليوم.

class _StudyScheduleTab extends StatefulWidget {
  const _StudyScheduleTab();

  @override
  State<_StudyScheduleTab> createState() => _StudyScheduleTabState();
}

class _StudyScheduleTabState extends State<_StudyScheduleTab>
    with AutomaticKeepAliveClientMixin {
  final _hub = ThalabHubService.instance;

  /// مهام اليوم المُنجزة (نفس مفتاح ويدجت ركن الطلاب): إنجاز
  /// يوم بعينه لا يحذف المهمة الأسبوعية المتكررة.
  Set<String> _doneToday = {};

  String _selectedDay = scheduleDayCodeForWeekday(DateTime.now().weekday);
  final TextEditingController _taskCtrl = TextEditingController();
  TimeOfDay? _taskTime;

  @override
  bool get wantKeepAlive => true;

  String get _doneKey {
    final n = DateTime.now();
    return 'student_tasks_done_${n.year}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }

  bool get _isToday =>
      _selectedDay == scheduleDayCodeForWeekday(DateTime.now().weekday);

  @override
  void initState() {
    super.initState();
    _loadDone();
  }

  @override
  void dispose() {
    _taskCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDone() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _doneToday = (prefs.getStringList(_doneKey) ?? const []).toSet(),
    );
  }

  Future<void> _saveDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_doneKey, _doneToday.toList()..sort());
  }

  Future<void> _toggleDone(String task) async {
    final next = {..._doneToday};
    if (!next.remove(task)) next.add(task);
    setState(() => _doneToday = next);
    Haptics.selectionClick();
    await _saveDone();
  }

  String _withTime(String text, TimeOfDay? time) {
    if (time == null || leadingTaskMinutes(text) != null) return text;
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm $text';
  }

  void _addTask() {
    final t = _taskCtrl.text.trim();
    if (t.isEmpty) return;
    _hub.addScheduleTask(_selectedDay, _withTime(t, _taskTime));
    _taskCtrl.clear();
    setState(() => _taskTime = null);
    Haptics.selectionClick();
  }

  Future<void> _pickTaskTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _taskTime ?? TimeOfDay.now(),
    );
    if (picked != null && mounted) setState(() => _taskTime = picked);
  }

  /// حفظ الجدول بعد تعديل مباشر (نفس مفتاح الخدمة وشكله).
  Future<void> _persistSchedule() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('student_schedule_json', jsonEncode(_hub.schedule));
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

  void _editTaskDialog(int index, String task) {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController(text: task);
    showDialog(
      context: context,
      builder: (ctx) => _cornerDialog(
        ctx,
        title: l10n.studentsEditTask,
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: _cornerFieldDecoration(
            ctx,
            accent: ThalabPalette.gold,
            hintText: l10n.studentsScheduleHint(
              scheduleDayLabel(l10n, _selectedDay),
            ),
          ),
        ),
        actions: [
          _cornerCancelButton(
            ctx,
            label: l10n.commonCancel,
            onPressed: () => Navigator.pop(ctx),
          ),
          _cornerConfirmButton(
            accent: ThalabPalette.gold,
            label: l10n.commonSave,
            onPressed: () async {
              final next = ctrl.text.trim();
              if (next.isEmpty || next == task) {
                Navigator.pop(ctx);
                return;
              }
              final tasks = _hub.schedule[_selectedDay];
              if (tasks == null || index >= tasks.length) return;
              tasks[index] = next;
              _hub.schedule[_selectedDay] = sortScheduleTasks(tasks);
              // إنجاز اليوم ينتقل مع النص الجديد لا يضيع.
              if (_isToday && _doneToday.remove(task)) {
                _doneToday.add(next);
                await _saveDone();
              }
              await _persistSchedule();
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _copyDayDialog() async {
    final l10n = AppLocalizations.of(context);
    final source = List<String>.from(_hub.schedule[_selectedDay] ?? []);
    if (source.isEmpty) return;
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => _cornerDialog(
        ctx,
        title: l10n.studentsCopyDay,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final code in scheduleDayCodes)
              if (code != _selectedDay)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const MoreCornerIcon(
                    icon: Icons.calendar_view_week_rounded,
                    accent: ThalabPalette.gold,
                    size: 38,
                  ),
                  title: Text(
                    scheduleDayLabel(l10n, code),
                    style: TextStyle(
                      fontWeight: ThalabType.bold,
                      color: ThalabPalette.text(ctx),
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, code),
                ),
          ],
        ),
        actions: [
          _cornerCancelButton(
            ctx,
            label: l10n.commonCancel,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
    if (target == null || !mounted) return;
    final existing = (_hub.schedule[target] ?? []).toSet();
    var added = 0;
    for (final task in source) {
      if (existing.contains(task)) continue;
      await _hub.addScheduleTask(target, task);
      added++;
    }
    if (!mounted) return;
    _snack(
      l10n.studentsCopiedTasks('$added', scheduleDayLabel(l10n, target)),
    );
  }

  Widget _overviewCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final totals = weekTaskTotals(_hub.schedule);
    final todayCode = scheduleDayCodeForWeekday(DateTime.now().weekday);
    final todayTasks = _hub.schedule[todayCode] ?? [];
    final doneCount = todayTasks.where(_doneToday.contains).length;
    return _cornerPanel(
      context,
      accent: ThalabPalette.gold,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.calendar_view_week_rounded,
                accent: ThalabPalette.gold,
                size: 40,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  l10n.studentsWeekOverview(
                    '${totals.tasks}',
                    '${totals.days}',
                  ),
                  style: TextStyle(
                    fontWeight: ThalabType.bold,
                    fontSize: ThalabType.bodyLg,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (todayTasks.isNotEmpty) ...[
            const SizedBox(height: 12),
            Semantics(
              label: l10n.studentsTodayProgress(
                '$doneCount',
                '${todayTasks.length}',
              ),
              child: ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(ThalabRadius.pill),
                  child: LinearProgressIndicator(
                    value: doneCount / todayTasks.length,
                    minHeight: 8,
                    backgroundColor: ThalabPalette.border(context),
                    color: ThalabPalette.sage,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.studentsTodayProgress(
                '$doneCount',
                '${todayTasks.length}',
              ),
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: ThalabType.bodySm,
                fontWeight: ThalabType.semibold,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final dayTasks = _hub.schedule[_selectedDay] ?? [];
        final selectedLabel = scheduleDayLabel(l10n, _selectedDay);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 0),
              child: _cornerPanel(
                context,
                accent: ThalabPalette.gold,
                padding: const EdgeInsets.all(6),
                radius: ThalabRadius.xxl,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final code in scheduleDayCodes)
                        Expanded(child: _dayCell(context, l10n, code)),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 0),
              child: _overviewCard(context),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _taskCtrl,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addTask(),
                      decoration: _cornerFieldDecoration(
                        context,
                        accent: ThalabPalette.gold,
                        hintText: l10n.studentsScheduleHint(selectedLabel),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    tooltip: l10n.studentsAddTask,
                    style: IconButton.styleFrom(
                      backgroundColor: ThalabPalette.gold,
                      foregroundColor: ThalabPalette.ink,
                      fixedSize: const Size(54, 54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ThalabRadius.md),
                      ),
                    ),
                    onPressed: _addTask,
                    icon: const Icon(Icons.add_rounded, size: 26),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 2, 20, 8),
              child: Row(
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.schedule_rounded, size: 16),
                    label: Text(
                      _taskTime == null
                          ? l10n.studentsTaskTime
                          : _taskTime!.format(context),
                    ),
                    selected: _taskTime != null,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    selectedColor: ThalabPalette.gold,
                    backgroundColor: ThalabPalette.card(context),
                    side: BorderSide(color: ThalabPalette.border(context)),
                    labelStyle: TextStyle(
                      fontWeight: ThalabType.bold,
                      color: _taskTime != null
                          ? ThalabPalette.ink
                          : ThalabPalette.text(context),
                    ),
                    onSelected: (_) => _pickTaskTime(),
                  ),
                  if (_taskTime != null)
                    IconButton(
                      tooltip: l10n.studentsTaskNoTime,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() => _taskTime = null),
                    ),
                  const Spacer(),
                  if (dayTasks.isNotEmpty)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: ThalabPalette.readable(
                          context,
                          ThalabPalette.gold,
                        ),
                        textStyle: const TextStyle(
                          fontWeight: ThalabType.heavy,
                        ),
                      ),
                      onPressed: _copyDayDialog,
                      icon: const Icon(Icons.copy_all_rounded, size: 17),
                      label: Text(l10n.studentsCopyDay),
                    ),
                ],
              ),
            ),
            Expanded(
              child: dayTasks.isEmpty
                  ? ListView(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        20,
                        10,
                        20,
                        28,
                      ),
                      children: [
                        _cornerPanel(
                          context,
                          accent: ThalabPalette.gold,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: FoxEmptyState(
                            mood: FoxMood.idle,
                            title: l10n.studentsNoTasksDay(selectedLabel),
                            subtitle: l10n.studentsNoTasksSubtitle,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        20,
                        10,
                        20,
                        28,
                      ),
                      itemCount: dayTasks.length,
                      separatorBuilder: (_, __) => moreCornerGap,
                      itemBuilder: (ctx, i) =>
                          _taskRow(context, l10n, dayTasks[i], i),
                    ),
            ),
          ],
        );
      },
    );
  }

  /// خلية يوم كاملة: الاسم يلتف بلا قص وعدد المهام ونقطة اليوم
  /// الحالي تحتها، والمختار مظلل بلون الجدول الذهبي الخافت.
  Widget _dayCell(BuildContext context, AppLocalizations l10n, String code) {
    final label = scheduleDayLabel(l10n, code);
    final active = code == _selectedDay;
    final isToday = code == scheduleDayCodeForWeekday(DateTime.now().weekday);
    final count = (_hub.schedule[code] ?? []).length;
    final dark = ThalabPalette.isDark(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      selected: active,
      label: '${isToday ? '$label — ${l10n.studentsToday}' : label} ($count)',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.lg),
          onTap: () {
            Haptics.selectionClick();
            setState(() => _selectedDay = code);
          },
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 9),
            decoration: BoxDecoration(
              color: active
                  ? ThalabPalette.gold.withValues(alpha: dark ? 0.26 : 0.18)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
              border: Border.all(
                color: active
                    ? ThalabPalette.gold.withValues(alpha: dark ? 0.6 : 0.5)
                    : Colors.transparent,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // الاسم كاملًا في سطر واحد بلا قص ولا كسر كلمة
                // (الخميس/الأربعاء/Thursday): يُصغَّر ليلائم الخلية
                // بدل أن يلتفّ أو يُقصّ، وكل الأيام بنفس القاعدة.
                ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            active ? ThalabType.heavy : ThalabType.semibold,
                        color: active
                            ? ThalabPalette.text(context)
                            : ThalabPalette.muted(context),
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: count > 0
                      ? Text(
                          '$count',
                          style: TextStyle(
                            fontSize: ThalabType.caption,
                            fontWeight: ThalabType.heavy,
                            color: ThalabPalette.readable(
                              context,
                              ThalabPalette.gold,
                            ),
                          ),
                        )
                      : Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isToday
                                ? ThalabPalette.gold
                                : ThalabPalette.border(context),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _taskRow(
    BuildContext context,
    AppLocalizations l10n,
    String task,
    int i,
  ) {
    final done = _isToday && _doneToday.contains(task);
    final accent = done ? ThalabPalette.sage : ThalabPalette.gold;
    return _cornerPanel(
      context,
      accent: accent,
      emphasized: done,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
      radius: ThalabRadius.xl,
      child: Row(
        children: [
          if (_isToday)
            _cornerIconButton(
              context,
              icon: done
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              accent: accent,
              tooltip: done
                  ? l10n.studentsMarkTaskUndone
                  : l10n.studentsMarkTaskDone,
              onPressed: () => _toggleDone(task),
            )
          else
            const MoreCornerIcon(
              icon: Icons.menu_book_rounded,
              accent: ThalabPalette.gold,
              size: 40,
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              task,
              style: TextStyle(
                fontWeight: ThalabType.bold,
                fontSize: ThalabType.bodyLg,
                color: done
                    ? ThalabPalette.muted(context)
                    : ThalabPalette.text(context),
                decoration: done ? TextDecoration.lineThrough : null,
                height: 1.4,
              ),
            ),
          ),
          _cornerIconButton(
            context,
            icon: Icons.edit_outlined,
            accent: ThalabPalette.gold,
            tooltip: l10n.studentsEditTask,
            onPressed: () => _editTaskDialog(i, task),
          ),
          const SizedBox(width: 6),
          _cornerIconButton(
            context,
            icon: Icons.delete_outline_rounded,
            accent: ThalabPalette.ember,
            tooltip: l10n.studentsDeleteTask,
            onPressed: () async {
              final day = _selectedDay;
              await _hub.removeScheduleTask(day, i);
              if (!mounted) return;
              _snack(
                l10n.studentsTaskDeleted,
                onUndo: () => _hub.addScheduleTask(day, task),
              );
            },
          ),
        ],
      ),
    );
  }
}
