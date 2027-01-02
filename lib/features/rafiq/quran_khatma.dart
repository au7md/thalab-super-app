part of 'quran_screen.dart';

// علاماتي والمفضلة والختمة بالمحاكاة المعتمدة: تبويبا العلامات/
// المفضلة، وختمة بتفاصيل كاملة وزر «＋ ختمة جديدة»
// بدل ترس الإعدادات، وشاشة إضافة ختمة كاملة.

typedef _OpenMushafPage = Future<void> Function(
  int page, {
  int? surah,
  int? verse,
  bool focusVerse,
  _MushafActivityKind kind,
  String? planId,
});

AppBar _mushafAppBar(
  BuildContext context, {
  required Widget title,
  List<Widget> actions = const [],
  VoidCallback? onBack,
}) {
  final l10n = AppLocalizations.of(context);
  return AppBar(
    backgroundColor: _mushafBg(context),
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    centerTitle: false,
    toolbarHeight: 58,
    leadingWidth: 56,
    leading: Padding(
      padding: const EdgeInsetsDirectional.only(start: 8),
      child: _MushafCircleButton(
        icon: Icons.arrow_back_rounded,
        tooltip: l10n.commonBack,
        onPressed: onBack ?? () => Navigator.maybePop(context),
      ),
    ),
    titleSpacing: 2,
    title: title,
    actions: [...actions, const SizedBox(width: 10)],
  );
}

Widget _mushafTabs(
  BuildContext context, {
  required List<String> labels,
  required int selected,
  required ValueChanged<int> onTap,
}) {
  return Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: _mushafTabBg(context),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: ThalabMotion.effective(
                  context,
                  const Duration(milliseconds: 220),
                ),
                // ارتفاع لمس ٤٨ مع حشوة الحاوية (٤+٤٠+٤).
                constraints: const BoxConstraints(minHeight: 40),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: selected == i
                      ? _mushafCard(context)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected == i
                        ? (_mushafIsDark(context)
                              ? ThalabPalette.peach
                              : ThalabPalette.ember)
                        : _mushafMuted(context),
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// إضافة ختمة جديدة بالمحاكاة: الاسم، نقطة البداية (أول المصحف /
/// موضعي الحالي / جزء أختاره)، المدة مع الورد اليومي المحسوب،
/// تذكير الورد، إنشاء/إلغاء — والختمة الحالية تبقى بتقدمها.
class _KhatmaSetupScreen extends StatefulWidget {
  final int initialStartPage;
  final _KhatmaPlan? existingPlan;
  final _OpenMushafPage onOpenPage;

  /// من شاشة التفاصيل: ارجع لها بدل دفع تفاصيل ثانية فوقها.
  final bool popOnCreate;

  const _KhatmaSetupScreen({
    required this.initialStartPage,
    required this.onOpenPage,
    this.existingPlan,
    this.popOnCreate = false,
  });

  @override
  State<_KhatmaSetupScreen> createState() => _KhatmaSetupScreenState();
}

class _KhatmaSetupScreenState extends State<_KhatmaSetupScreen> {
  final TextEditingController _nameController = TextEditingController();
  int _startMode = 0; // 0 first, 1 current, 2 juz
  int _startJuz = 1;
  int _days = 30;
  bool _reminder = true;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);
  bool _hasCurrentPlan = false;

  static const _dayOptions = [7, 15, 30, 60];

  /// الصفحات المتبقية فعلًا لهذه الخطة: من الأول ٦٠٤، ومن
  /// موضعي/جزءٍ أختاره ما تبقّى حتى آخر المصحف (ما قبل نقطة
  /// البداية قرأتَه أصلًا فلا يُعاد ولا يلتفّ الورد إليه)، وفي
  /// التعديل ما لم يُنجز بعد من الخطة الحالية.
  int get _remainingPages {
    final existing = widget.existingPlan;
    if (existing != null) {
      return (604 - existing.completedPages.length).clamp(1, 604);
    }
    return _startMode == 0 ? 604 : (604 - _startPage + 1).clamp(1, 604);
  }

  int get _pagesPerDay => (_remainingPages / _days).ceil().clamp(1, 604);

  int get _startPage {
    final existing = widget.existingPlan;
    // في التعديل «من موضعي» هي نقطة بداية الخطة نفسها، لا آخر
    // صفحة قراءة — وإلا اختلف المعروض عن المحفوظ.
    if (existing != null && _startMode == 1) return existing.startPage;
    return switch (_startMode) {
      1 => widget.initialStartPage.clamp(1, 604),
      2 => () {
        final verses = quran.getSurahAndVersesFromJuz(_startJuz);
        final firstSurah = verses.keys.first;
        return quran.getPageNumber(firstSurah, verses[firstSurah]!.first);
      }(),
      _ => 1,
    };
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existingPlan;
    if (existing != null) {
      _nameController.text = existing.name;
      _days = _dayOptions.contains(existing.goalDays) ? existing.goalDays : 30;
      _startMode = existing.startPage <= 1 ? 0 : 1;
    }
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final plans = await _MushafStore.loadKhatmas(prefs);
    if (!mounted) return;
    setState(() {
      _hasCurrentPlan = plans.any((plan) => !plan.finished);
      _reminder = prefs.getBool('notif_quran_wird') ?? true;
      // نفس افتراضي مركز الإشعارات والخدمة: ٨:٠٠ مساءً.
      _reminderTime = TimeOfDay(
        hour: (prefs.getInt('notif_wird_hour') ?? 20).clamp(0, 23),
        minute: (prefs.getInt('notif_wird_min') ?? 0).clamp(0, 59),
      );
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveReminder(SharedPreferences prefs) async {
    await prefs.setBool('notif_quran_wird', _reminder);
    await prefs.setInt('notif_wird_hour', _reminderTime.hour);
    await prefs.setInt('notif_wird_min', _reminderTime.minute);
    // إنشاء الختمة يرجع فورًا للتنقّل؛ الجدولة مؤجلة مجمّعة
    // في الخلفية فلا تنافس حركة فتح تفاصيل الختمة.
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
  }

  Future<void> _create() async {
    final prefs = await SharedPreferences.getInstance();
    final plans = await _MushafStore.loadKhatmas(prefs);
    final existing = widget.existingPlan;
    await _saveReminder(prefs);
    if (existing != null) {
      final saved = existing.copyWith(
        name: _nameController.text.trim(),
        mode: 'days',
        goalDays: _days,
        pagesPerDay: _pagesPerDay,
        startPage: _startPage,
      );
      await _MushafStore.saveKhatmas(prefs, [
        for (final plan in plans)
          if (plan.id == saved.id) saved else plan,
      ], activeId: saved.id);
      if (mounted) Navigator.pop(context, true);
      return;
    }
    final number =
        plans.fold<int>(
          0,
          (max, plan) => plan.number > max ? plan.number : max,
        ) +
        1;
    final saved = _KhatmaPlan(
      id: 'khatma-${DateTime.now().millisecondsSinceEpoch}',
      number: number,
      mode: 'days',
      goalDays: _days,
      pagesPerDay: _pagesPerDay,
      startPage: _startPage,
      // من منتصفها/من جزءٍ أختاره: ما قبل نقطة البداية منجز
      // أصلًا، فيبدأ الورد من موضعه وينتهي بآخر المصحف بلا
      // إعادة ولا التفاف. من الأول: لا شيء منجزًا.
      completedPages: _startMode == 0
          ? const {}
          : {for (var page = 1; page < _startPage; page++) page},
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      completedWards: 0,
      lastCompletedDate: '',
      name: _nameController.text.trim(),
    );
    await _MushafStore.saveKhatmas(prefs, [
      ...plans,
      saved,
    ], activeId: saved.id);
    if (!mounted) return;
    if (widget.popOnCreate) {
      Navigator.pop(context, saved.id);
      return;
    }
    await Navigator.pushReplacement(
      context,
      ThalabPageRoute(
        builder: (_) => _KhatmaDetailsScreen(
          onOpenPage: widget.onOpenPage,
          initialPlanId: saved.id,
        ),
      ),
    );
  }

  Future<void> _deleteExisting() async {
    final existing = widget.existingPlan;
    if (existing == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.mushafKhatmaDeleteTitle),
        content: Text(l10n.mushafKhatmaDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final plans = await _MushafStore.loadKhatmas(prefs);
    await _MushafStore.saveKhatmas(
      prefs,
      plans.where((plan) => plan.id != existing.id).toList(),
    );
    // لا أنشطة/مهام معلّقة لخطة محذوفة: النشاط يرجع قراءة عادية.
    final recents = await _MushafStore.loadRecent(prefs);
    await prefs.setString(
      _kRecentActivitiesKey,
      jsonEncode([
        for (final r in recents)
          (r.planId == existing.id
                  ? _RecentActivity(
                      page: r.page,
                      surah: r.surah,
                      verse: r.verse,
                      kind: _MushafActivityKind.reading,
                      updatedAtMs: r.updatedAtMs,
                    )
                  : r)
              .toJson(),
      ]),
    );
    try {
      final raw = prefs.getString('khatma_tasks_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.removeWhere((key, _) => '$key'.startsWith('${existing.id}:'));
          await prefs.setString('khatma_tasks_v1', jsonEncode(decoded));
        }
      }
    } catch (e) {
      ErrorLog.instance.record(
        'khatma: delete existing tasks failed',
        StackTrace.current,
        kind: 'data',
        where: 'khatma:delete-existing',
        errorType: '${e.runtimeType}',
      );
    }
    if (mounted) Navigator.pop(context, true);
  }

  int _juzStartPageOf(int juz) {
    final verses = quran.getSurahAndVersesFromJuz(juz);
    final firstSurah = verses.keys.first;
    return quran.getPageNumber(firstSurah, verses[firstSurah]!.first);
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
    child: Text(
      text,
      style: TextStyle(
        color: _mushafInk(context),
        fontSize: 15,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  Widget _startOption(int mode, String title, String subtitle) {
    final selected = _startMode == mode;
    return Material(
      color: _mushafCard(context),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _startMode = mode),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? ThalabPalette.orange : Colors.transparent,
              width: 1.6,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? ThalabPalette.orange : _mushafMuted(context),
                size: 21,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: _mushafInk(context),
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: _mushafMuted(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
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
    // «موضعي» المعروض هو نفسه المحفوظ: في التعديل بداية الخطة،
    // وفي الجديد آخر صفحة قراءة.
    final currentPage = widget.existingPlan != null
        ? widget.existingPlan!.startPage
        : widget.initialStartPage.clamp(1, 604);
    final currentFirst = quran.getPageData(currentPage).first;
    final juzFirst = quran.getPageData(_startPage).first;
    return Scaffold(
      backgroundColor: _mushafBg(context),
      appBar: _mushafAppBar(
        context,
        title: Text(
          widget.existingPlan == null
              ? l10n.mushafKhatmaNewTitle
              : l10n.mushafKhatmaEdit,
          style: TextStyle(
            color: _mushafInk(context),
            fontSize: 23,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
        children: [
          if (_hasCurrentPlan && widget.existingPlan == null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _mushafTabBg(context),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                l10n.mushafKhatmaNewNote,
                style: TextStyle(
                  color: _mushafMuted(context),
                  fontSize: 12.5,
                  height: 1.6,
                ),
              ),
            ),
          _title(l10n.mushafKhatmaName),
          TextField(
            controller: _nameController,
            style: TextStyle(
              color: _mushafInk(context),
              fontWeight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              hintText: l10n.mushafKhatmaNameHint,
              filled: true,
              fillColor: _mushafCard(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          _title(l10n.mushafKhatmaStartWhere),
          _startOption(
            0,
            l10n.mushafKhatmaStartFirst,
            l10n.mushafKhatmaStartFirstSub,
          ),
          const SizedBox(height: 8),
          _startOption(
            1,
            l10n.mushafKhatmaStartCurrent,
            _uiDigits(
              context,
              l10n.mushafKhatmaStartCurrentSub(
                quran.getSurahNameArabic(currentFirst['surah'] as int),
                currentPage,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _startOption(
            2,
            l10n.mushafKhatmaStartJuz,
            _startMode == 2
                ? _uiDigits(
                    context,
                    l10n.mushafKhatmaStartCurrentSub(
                      quran.getSurahNameArabic(juzFirst['surah'] as int),
                      _startPage,
                    ),
                  )
                : l10n.mushafKhatmaStartJuzSub,
          ),
          if (_startMode == 2) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var juz = 1; juz <= 30; juz++)
                  ChoiceChip(
                    // رقم الجزء وصفحة بدايته معًا حتى تختار بمعرفة.
                    label: Text(
                      _uiDigits(
                        context,
                        '$juz · ${l10n.mushafPageShort(_juzStartPageOf(juz))}',
                      ),
                    ),
                    selected: _startJuz == juz,
                    selectedColor: ThalabPalette.orange.withValues(alpha: 0.18),
                    onSelected: (_) => setState(() => _startJuz = juz),
                  ),
              ],
            ),
          ],
          _title(l10n.mushafKhatmaDuration),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final days in _dayOptions)
                ChoiceChip(
                  label: Text(
                    _uiDigits(
                      context,
                      '$days ${l10n.mushafKhatmaDayUnit(days)}',
                    ),
                  ),
                  selected: _days == days,
                  selectedColor: ThalabPalette.orange.withValues(alpha: 0.18),
                  onSelected: (_) => setState(() => _days = days),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _mushafTabBg(context),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _uiDigits(
                    context,
                    l10n.mushafKhatmaDailyComputed(_pagesPerDay),
                  ),
                  style: TextStyle(
                    color: _mushafInk(context),
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _uiDigits(
                    context,
                    '${l10n.mushafKhatmaRemainingPages(_remainingPages)}'
                    ' • ${l10n.mushafKhatmaDuration}: '
                    '$_days ${l10n.mushafKhatmaDayUnit(_days)}',
                  ),
                  style: TextStyle(
                    color: _mushafMuted(context),
                    fontSize: 12.5,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          _title(l10n.mushafKhatmaReminder),
          _MushafCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.mushafKhatmaReminderDaily),
                    subtitle: Text(
                      _uiDigits(context, _reminderTime.format(context)),
                    ),
                    value: _reminder,
                    onChanged: (v) => setState(() => _reminder = v),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.schedule_rounded,
                      color: ThalabPalette.orange,
                    ),
                    title: Text(
                      _uiDigits(context, _reminderTime.format(context)),
                    ),
                    trailing: Icon(thalabForwardChevron(context)),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _reminderTime,
                      );
                      if (picked != null) {
                        setState(() => _reminderTime = picked);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _create,
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.orange,
              foregroundColor: ThalabTheme.onAccent,
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            child: Text(
              widget.existingPlan == null
                  ? l10n.mushafKhatmaCreateStart
                  : l10n.mushafKhatmaSaveChanges,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.commonCancel),
          ),
          if (widget.existingPlan != null)
            TextButton.icon(
              onPressed: _deleteExisting,
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(l10n.mushafKhatmaDelete),
            ),
        ],
      ),
    );
  }
}

/// الختمة بلا ازدحام: قائمة هادية بختماتك، ولكل ختمة شاشة
/// واحدة فيها تقدمها وورد يومها (ابدأ من / استأنف من / أكمل
/// عند) وزرا الاستئناف وإتمام الورد — بلا قائمة صفحات طويلة
/// ولا شبكات إحصاء مكررة. إتمام الصفحة نفسه من شاشة القراءة.
class _KhatmaDetailsScreen extends StatefulWidget {
  final _OpenMushafPage onOpenPage;
  final String? initialPlanId;

  const _KhatmaDetailsScreen({required this.onOpenPage, this.initialPlanId});

  @override
  State<_KhatmaDetailsScreen> createState() => _KhatmaDetailsScreenState();
}

class _KhatmaDetailsScreenState extends State<_KhatmaDetailsScreen> {
  List<_KhatmaPlan> _plans = const [];
  String? _selectedId;
  bool _loaded = false;

  /// إتمام ورد جارٍ: ضغطة ثانية أثناء الحفظ كانت تفتح تأكيدًا
  /// بجسم الورد القديم ثم تُكمل الورد التالي بعد إعادة التحميل.
  bool _completingWard = false;

  _KhatmaPlan? get _selected {
    for (final plan in _plans) {
      if (plan.id == _selectedId) return plan;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialPlanId;
    _load();
  }

  Future<void> _load({String? focusPlanId, bool toList = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final plans = await _MushafStore.loadKhatmas(prefs);
    if (!mounted) return;
    if (plans.isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _plans = plans;
      _loaded = true;
      if (toList) {
        _selectedId = null;
      } else if (focusPlanId != null) {
        _selectedId = focusPlanId;
      } else if (_selectedId != null &&
          !plans.any((plan) => plan.id == _selectedId)) {
        _selectedId = null;
      }
    });
  }

  Future<void> _startReading(_KhatmaPlan plan, int page) async {
    final first = quran.getPageData(page).first;
    Navigator.pop(context);
    await widget.onOpenPage(
      page,
      surah: first['surah'] as int,
      verse: first['start'] as int,
      kind: _MushafActivityKind.khatma,
      planId: plan.id,
    );
  }

  Future<void> _newPlan() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final createdId = await Navigator.push<String>(
      context,
      ThalabPageRoute(
        builder: (_) => _KhatmaSetupScreen(
          initialStartPage: prefs.getInt('quran_last_page') ?? 1,
          onOpenPage: widget.onOpenPage,
          popOnCreate: true,
        ),
      ),
    );
    await _load(focusPlanId: createdId, toList: createdId == null);
  }

  Future<void> _editPlan(_KhatmaPlan plan) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    await Navigator.push(
      context,
      ThalabPageRoute(
        builder: (_) => _KhatmaSetupScreen(
          initialStartPage: prefs.getInt('quran_last_page') ?? 1,
          existingPlan: plan,
          onOpenPage: widget.onOpenPage,
        ),
      ),
    );
    await _load(focusPlanId: plan.id);
  }

  int _chunkIndexOf(_KhatmaPlan plan) {
    if (plan.pagesPerDay <= 0) return 0;
    final firstPending = plan.sequencePages.indexWhere(
      (page) => !plan.completedPages.contains(page),
    );
    if (firstPending < 0) return _chunkCount(plan) - 1;
    return firstPending ~/ plan.pagesPerDay;
  }

  int _chunkCount(_KhatmaPlan plan) =>
      plan.pagesPerDay <= 0 ? 1 : (604 / plan.pagesPerDay).ceil();

  List<int> _chunkPages(_KhatmaPlan plan, int chunk) {
    final start = chunk * plan.pagesPerDay;
    final end = (start + plan.pagesPerDay).clamp(0, 604);
    return plan.sequencePages.sublist(start, end);
  }

  int _delayDays(_KhatmaPlan plan) =>
      plan.finished ? 0 : plan.ageDays - _chunkIndexOf(plan);

  String _planName(BuildContext context, _KhatmaPlan plan) =>
      plan.name.isNotEmpty
      ? plan.name
      : _uiDigits(
          context,
          AppLocalizations.of(context).mushafKhatmaNumbered(plan.number),
        );

  /// إتمام ورد اليوم من التفاصيل: تأكيد أولًا، ثم تُعلَّم صفحات
  /// الورد المتبقية منجزة ويُختم الورد بعدّاده وتاريخه، فيتقدم
  /// الورد الحالي لليوم التالي. القراءة صفحةً صفحة تبقى كما هي.
  Future<void> _completeWard(_KhatmaPlan plan) async {
    if (_completingWard) return;
    _completingWard = true;
    try {
      await _completeWardNow(plan);
    } finally {
      _completingWard = false;
    }
  }

  Future<void> _completeWardNow(_KhatmaPlan plan) async {
    final l10n = AppLocalizations.of(context);
    final ward = plan.currentWardChunkPages;
    if (ward.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.mushafKhatmaCompleteWard),
        content: Text(
          _uiDigits(
            context,
            l10n.mushafKhatmaCompleteWardBody(ward.first, ward.last),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.mushafKhatmaCompleteWard),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final plans = await _MushafStore.loadKhatmas(prefs);
    final index = plans.indexWhere((item) => item.id == plan.id);
    if (index < 0) return;
    final current = plans[index];
    final currentWard = current.currentWardChunkPages;
    if (currentWard.isEmpty) return;
    final now = DateTime.now();
    final today =
        '${now.year}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final updated = current.copyWith(
      completedPages: {...current.completedPages, ...currentWard},
      completedWards: current.completedWards + 1,
      lastCompletedDate: today,
      wardDates: current.wardDates.contains(today)
          ? current.wardDates
          : [...current.wardDates, today],
    );
    final next = [...plans];
    next[index] = updated;
    await _MushafStore.saveKhatmas(prefs, next, activeId: updated.id);
    if (!mounted) return;
    setState(() => _plans = next);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(_uiDigits(context, l10n.mushafWardCompletedToast)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Scaffold(
      backgroundColor: _mushafBg(context),
      appBar: selected == null ? _listAppBar(context) : _detailAppBar(selected),
      body: !_loaded
          ? const Center(
              child: CircularProgressIndicator(color: ThalabPalette.orange),
            )
          : selected == null
          ? _buildList(context)
          : _KhatmaPlanDetail(
              key: ValueKey(selected.id),
              plan: selected,
              planName: _planName(context, selected),
              chunkIndex: _chunkIndexOf(selected),
              chunkCount: _chunkCount(selected),
              delayDays: _delayDays(selected),
              chunkPages: (chunk) => _chunkPages(selected, chunk),
              onOpenPage: (page) => _startReading(selected, page),
              onCompleteWard: () => _completeWard(selected),
            ),
    );
  }

  AppBar _listAppBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _mushafAppBar(
      context,
      title: Text(
        l10n.mushafKhatmaTitle,
        style: TextStyle(
          color: _mushafInk(context),
          fontSize: 23,
          fontWeight: FontWeight.w900,
        ),
      ),
      actions: [
        _MushafCircleButton(
          icon: Icons.add_rounded,
          tooltip: l10n.mushafKhatmaAddNew,
          onPressed: _newPlan,
        ),
      ],
    );
  }

  AppBar _detailAppBar(_KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    return _mushafAppBar(
      context,
      onBack: () => setState(() => _selectedId = null),
      title: Text(
        _planName(context, plan),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: _mushafInk(context),
          fontSize: 21,
          fontWeight: FontWeight.w900,
        ),
      ),
      actions: [
        _MushafCircleButton(
          icon: Icons.edit_outlined,
          tooltip: l10n.mushafKhatmaEdit,
          onPressed: () => _editPlan(plan),
        ),
      ],
    );
  }

  Widget _buildList(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = _plans.where((plan) => !plan.finished).toList();
    final finished = _plans.where((plan) => plan.finished).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (active.isNotEmpty) ...[
          _sectionLabel(context, l10n.mushafKhatmaActive),
          for (final plan in active) ...[
            _planCard(context, plan),
            const SizedBox(height: 12),
          ],
        ],
        if (finished.isNotEmpty) ...[
          _sectionLabel(context, l10n.mushafKhatmaCompletedSection),
          for (final plan in finished) ...[
            _planCard(context, plan),
            const SizedBox(height: 12),
          ],
        ],
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: _newPlan,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: ThalabPalette.orange,
            side: BorderSide(
              color: ThalabPalette.orange.withValues(alpha: 0.55),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text(
            l10n.mushafKhatmaAddNew,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
    child: Text(
      text,
      style: TextStyle(
        color: _mushafMuted(context),
        fontSize: 13,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  Widget _planCard(BuildContext context, _KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    final percent = (plan.progress * 100).round();
    final late = _delayDays(plan) > 0;
    return _MushafCard(
      padding: const EdgeInsets.all(18),
      onTap: () => setState(() => _selectedId = plan.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _planName(context, plan),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _mushafInk(context),
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (late)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFB3261E).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    l10n.mushafKhatmaLate,
                    style: const TextStyle(
                      color: Color(0xFFB3261E),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: l10n.mushafKhatmaEdit,
                onPressed: () => _editPlan(plan),
                icon: Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: _mushafMuted(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _uiDigits(
              context,
              '${l10n.mushafKhatmaJourney(plan.goalDays)}'
              ' • ${l10n.mushafKhatmaPagesDaily(plan.pagesPerDay)}',
            ),
            style: TextStyle(color: _mushafMuted(context), fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.finished
                      ? l10n.mushafKhatmaFinishedTitle
                      : _uiDigits(
                          context,
                          l10n.mushafKhatmaDaysLeft(plan.remainingDays),
                        ),
                  style: TextStyle(
                    color: _mushafMuted(context),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                _uiDigits(
                  context,
                  l10n.percentValue(_uiDigits(context, percent)),
                ),
                style: TextStyle(
                  color: _mushafInk(context),
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: plan.progress,
              minHeight: 7,
              backgroundColor: _mushafTabBg(context),
              valueColor: const AlwaysStoppedAnimation<Color>(
                ThalabPalette.orange,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// تفاصيل ختمة واحدة: بطاقة تقدم، وورد اليوم قابل للتصفح
/// بين الأيام (الماضي مكتمل، والحالي ابدأ/استأنف/أكمل عند،
/// والقادم ينتظر)، وزرا الاستئناف وإتمام الورد أسفل الشاشة.
class _KhatmaPlanDetail extends StatefulWidget {
  final _KhatmaPlan plan;
  final String planName;
  final int chunkIndex;
  final int chunkCount;
  final int delayDays;
  final List<int> Function(int chunk) chunkPages;
  final ValueChanged<int> onOpenPage;
  final VoidCallback onCompleteWard;

  const _KhatmaPlanDetail({
    super.key,
    required this.plan,
    required this.planName,
    required this.chunkIndex,
    required this.chunkCount,
    required this.delayDays,
    required this.chunkPages,
    required this.onOpenPage,
    required this.onCompleteWard,
  });

  @override
  State<_KhatmaPlanDetail> createState() => _KhatmaPlanDetailState();
}

class _KhatmaPlanDetailState extends State<_KhatmaPlanDetail> {
  late final PageController _wardController;
  late int _wardIndex;

  @override
  void initState() {
    super.initState();
    _wardIndex = widget.chunkIndex;
    _wardController = PageController(initialPage: _wardIndex);
  }

  @override
  void didUpdateWidget(_KhatmaPlanDetail oldWidget) {
    super.didUpdateWidget(oldWidget);
    // بعد إتمام الورد يتقدم الورد الحالي: اتبعه بدل البقاء على
    // يوم اكتمل، ما لم يكن المستخدم يتصفح يومًا آخر بنفسه.
    if (oldWidget.chunkIndex != widget.chunkIndex &&
        _wardIndex == oldWidget.chunkIndex) {
      _wardIndex = widget.chunkIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_wardController.hasClients) {
          _wardController.animateToPage(
            _wardIndex,
            duration: ThalabMotion.effective(
              context,
              const Duration(milliseconds: 320),
            ),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _wardController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _progressCard(context, plan),
          const SizedBox(height: 18),
          Expanded(
            child: PageView.builder(
              controller: _wardController,
              itemCount: widget.chunkCount,
              onPageChanged: (index) => setState(() => _wardIndex = index),
              itemBuilder: (_, index) => _wardPage(context, plan, index),
            ),
          ),
          _wardDots(context),
          const SizedBox(height: 12),
          _bottomActions(context, plan),
        ],
      ),
    );
  }

  Widget _progressCard(BuildContext context, _KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    final percent = (plan.progress * 100).round();
    return _MushafCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _uiDigits(
                        context,
                        l10n.mushafKhatmaJourney(plan.goalDays),
                      ),
                      style: TextStyle(
                        color: _mushafInk(context),
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _uiDigits(
                        context,
                        l10n.mushafKhatmaPagesDaily(plan.pagesPerDay),
                      ),
                      style: TextStyle(
                        color: _mushafMuted(context),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _uiDigits(
                      context,
                      l10n.percentValue(_uiDigits(context, percent)),
                    ),
                    style: TextStyle(
                      color: ThalabPalette.orange,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    plan.finished
                        ? l10n.mushafKhatmaFinishedTitle
                        : _uiDigits(
                            context,
                            l10n.mushafKhatmaDaysLeft(plan.remainingDays),
                          ),
                    style: TextStyle(
                      color: _mushafMuted(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: plan.progress,
              minHeight: 8,
              backgroundColor: _mushafTabBg(context),
              valueColor: const AlwaysStoppedAnimation<Color>(
                ThalabPalette.orange,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wardPage(BuildContext context, _KhatmaPlan plan, int chunk) {
    final l10n = AppLocalizations.of(context);
    final pages = widget.chunkPages(chunk);
    final doneCount = pages.where(plan.completedPages.contains).length;
    final isCurrent = chunk == widget.chunkIndex && !plan.finished;
    final isDone = pages.isNotEmpty && doneCount == pages.length;
    final pending = pages
        .where((page) => !plan.completedPages.contains(page))
        .toList();
    final resumePage = pending.isEmpty ? pages.last : pending.first;
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isDone
                    ? Icons.check_circle_rounded
                    : isCurrent
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 21,
                color: isDone || isCurrent
                    ? ThalabPalette.orange
                    : _mushafMuted(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _uiDigits(context, l10n.mushafKhatmaWardDay(chunk + 1)),
                  style: TextStyle(
                    color: _mushafInk(context),
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (isCurrent && widget.delayDays > 0)
                Text(
                  _uiDigits(
                    context,
                    l10n.mushafKhatmaSinceDays(widget.delayDays),
                  ),
                  style: const TextStyle(
                    color: Color(0xFFB3261E),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                )
              else if (isDone)
                Text(
                  l10n.mushafKhatmaWardDone,
                  style: TextStyle(
                    color: _mushafMuted(context),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _MushafCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Column(
              children: [
                _verseRow(
                  context,
                  plan,
                  label: l10n.mushafKhatmaWardStart,
                  page: pages.first,
                  firstVerse: true,
                  dimmed: isDone,
                ),
                if (isCurrent && doneCount > 0 && resumePage != pages.first)
                  _verseRow(
                    context,
                    plan,
                    label: l10n.mushafKhatmaWardResume,
                    page: resumePage,
                    firstVerse: true,
                    dimmed: false,
                    emphasized: true,
                  ),
                _verseRow(
                  context,
                  plan,
                  label: l10n.mushafKhatmaWardEnd,
                  page: pages.last,
                  firstVerse: false,
                  dimmed: !isDone,
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _uiDigits(
              context,
              '${l10n.mushafKhatmaWardRange(pages.first, pages.last)}'
              ' • ${l10n.mushafKhatmaTasksCount(doneCount, pages.length)}',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: _mushafMuted(context), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _verseRow(
    BuildContext context,
    _KhatmaPlan plan, {
    required String label,
    required int page,
    required bool firstVerse,
    required bool dimmed,
    bool emphasized = false,
    bool last = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final data = quran.getPageData(page);
    final entry = firstVerse ? data.first : data.last;
    final surah = entry['surah'] as int;
    final verse = (firstVerse ? entry['start'] : entry['end']) as int;
    final ink = dimmed ? _mushafMuted(context) : _mushafInk(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => widget.onOpenPage(page),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            border: last
                ? null
                : Border(
                    bottom: BorderSide(color: _mushafTabBg(context), width: 1),
                  ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: emphasized
                            ? ThalabPalette.orange
                            : _mushafMuted(context),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    _uiDigits(
                      context,
                      l10n.mushafVerseRef(
                        quran.getSurahNameArabic(surah),
                        verse,
                      ),
                    ),
                    style: TextStyle(
                      color: emphasized
                          ? ThalabPalette.orange
                          : _mushafMuted(context),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    thalabForwardChevron(context),
                    size: 17,
                    color: _mushafMuted(context),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                quran.getVerse(surah, verse, verseEndSymbol: true),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: thalabVerseTextStyle(
                  color: ink,
                  fontSize: 21,
                  height: 1.75,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wardDots(BuildContext context) {
    final count = widget.chunkCount;
    if (count <= 1) return const SizedBox(height: 8);
    // نافذة نقاط حول اليوم الحالي حتى لا تزدحم مع ٦٠ وردًا.
    final start = (_wardIndex - 2).clamp(0, count - 5 < 0 ? 0 : count - 5);
    final end = (start + 5).clamp(0, count);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = start; i < end; i++)
            AnimatedContainer(
              duration: ThalabMotion.effective(
                context,
                const Duration(milliseconds: 220),
              ),
              width: i == _wardIndex ? 18 : 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i == _wardIndex
                    ? ThalabPalette.orange
                    : ThalabPalette.orange.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bottomActions(BuildContext context, _KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    if (plan.finished) {
      return FilledButton.icon(
        onPressed: () => widget.onOpenPage(plan.startPage),
        style: FilledButton.styleFrom(
          backgroundColor: ThalabPalette.orange,
          foregroundColor: ThalabTheme.onAccent,
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: const Icon(Icons.menu_book_rounded),
        label: Text(
          l10n.mushafKhatmaStartReading,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      );
    }
    final viewingCurrent = _wardIndex == widget.chunkIndex;
    if (!viewingCurrent) {
      return OutlinedButton.icon(
        onPressed: () => _wardController.animateToPage(
          widget.chunkIndex,
          duration: ThalabMotion.effective(
            context,
            const Duration(milliseconds: 320),
          ),
          curve: Curves.easeOutCubic,
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          foregroundColor: ThalabPalette.orange,
          side: BorderSide(color: ThalabPalette.orange.withValues(alpha: 0.55)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: const Icon(Icons.today_rounded),
        label: Text(
          _uiDigits(context, l10n.mushafKhatmaWardDay(widget.chunkIndex + 1)),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: widget.onCompleteWard,
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.orange,
              foregroundColor: ThalabTheme.onAccent,
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.done_all_rounded),
            label: Text(
              l10n.mushafKhatmaCompleteWard,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.icon(
            onPressed: () => widget.onOpenPage(plan.currentPage),
            style: FilledButton.styleFrom(
              backgroundColor: _mushafTabBg(context),
              foregroundColor: _mushafInk(context),
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              l10n.mushafKhatmaResume,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }
}
