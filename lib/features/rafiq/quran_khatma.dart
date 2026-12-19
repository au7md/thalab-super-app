part of 'quran_screen.dart';

// علاماتي والمفضلة والختمة بالمحاكاة المعتمدة: تبويبا العلامات/
// المفضلة، وختمة بتفاصيل ومهام يوم كاملة وزر «＋ ختمة جديدة»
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
        onPressed: () => Navigator.maybePop(context),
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

class _MushafFavoritesScreen extends StatefulWidget {
  final _OpenMushafPage onOpenPage;
  final ValueChanged<_QuranSearchMatch> onSearchMatch;

  const _MushafFavoritesScreen({
    required this.onOpenPage,
    required this.onSearchMatch,
  });

  @override
  State<_MushafFavoritesScreen> createState() => _MushafFavoritesScreenState();
}

class _MushafFavoritesScreenState extends State<_MushafFavoritesScreen> {
  Set<int> _favoriteSurahs = {};
  List<_VerseMark> _savedVerses = const [];
  List<int> _savedPages = const [];
  Set<String> _legacyVerseBookmarks = {};
  int _tab = 0; // 0 العلامات، 1 المفضلة

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final favorites = _resolveFavoriteSurahs(
      (prefs.getStringList('quran_fav_surahs') ?? const []).toSet(),
    );
    final marks = await _MushafStore.loadVerseMarks(prefs);
    final saved = <String, _VerseMark>{
      for (final mark in marks.values)
        if (mark.bookmarked) mark.key: mark,
    };
    final pages = <int>{};
    final legacyVerses = <String>{};
    for (final raw in prefs.getStringList('quran_bookmarks') ?? const []) {
      final page = int.tryParse(raw);
      if (page != null && page >= 1 && page <= 604) {
        pages.add(page);
        continue;
      }
      final parts = raw.split(':');
      if (parts.length != 2) continue;
      final surah = int.tryParse(parts[0]);
      final verse = int.tryParse(parts[1]);
      if (surah == null || verse == null) continue;
      if (surah < 1 || surah > 114 || verse < 1) continue;
      if (verse > quran.getVerseCount(surah)) continue;
      legacyVerses.add(raw);
      saved.putIfAbsent(
        raw,
        () => _VerseMark(surah: surah, verse: verse, bookmarked: true),
      );
    }
    final verses = saved.values.toList()
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    if (!mounted) return;
    setState(() {
      _favoriteSurahs = favorites;
      _savedVerses = verses;
      _savedPages = pages.toList()..sort();
      _legacyVerseBookmarks = legacyVerses;
    });
  }

  Future<void> _removeFavoriteSurah(int surah) async {
    Haptics.selectionClick();
    final next = {..._favoriteSurahs}..remove(surah);
    setState(() => _favoriteSurahs = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'quran_fav_surahs',
      next.map((v) => '$v').toList()..sort(),
    );
  }

  Future<void> _removeVerse(_VerseMark mark) async {
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    if (_legacyVerseBookmarks.contains(mark.key)) {
      final raw = (prefs.getStringList('quran_bookmarks') ?? const [])
          .where((value) => value != mark.key)
          .toList();
      await prefs.setStringList('quran_bookmarks', raw);
    }
    final marks = await _MushafStore.loadVerseMarks(prefs);
    final current = marks[mark.key];
    if (current != null && current.bookmarked) {
      final next = current.copyWith(
        bookmarked: false,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      if (next.isEmpty) {
        marks.remove(mark.key);
      } else {
        marks[mark.key] = next;
      }
      await _MushafStore.saveVerseMarks(prefs, marks);
    }
    await _load();
  }

  Future<void> _removePage(int page) async {
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    final raw = (prefs.getStringList('quran_bookmarks') ?? const [])
        .where((value) => value != '$page')
        .toList();
    await prefs.setStringList('quran_bookmarks', raw);
    await _load();
  }

  void _openSearch() {
    showSearch(
      context: context,
      delegate: _QuranSmartSearchDelegate(
        l10n: AppLocalizations.of(context),
        onSelectMatch: (match) {
          Navigator.pop(context);
          widget.onSearchMatch(match);
        },
      ),
    );
  }

  Future<void> _open(int page, {int? surah, int? verse}) async {
    Navigator.pop(context);
    await widget.onOpenPage(
      page,
      surah: surah,
      verse: verse,
      focusVerse: verse != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final favorites = _favoriteSurahs.toList()..sort();
    final bookmarksEmpty = _savedVerses.isEmpty && _savedPages.isEmpty;

    return Scaffold(
      backgroundColor: _mushafBg(context),
      appBar: _mushafAppBar(
        context,
        title: Text(
          l10n.mushafBookmarksFavoritesTitle,
          style: TextStyle(
            color: _mushafInk(context),
            fontSize: 23,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          _MushafCircleButton(
            icon: Icons.search_rounded,
            tooltip: l10n.mushafSearchTitle,
            onPressed: _openSearch,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: _mushafTabs(
              context,
              labels: [l10n.mushafBookmarksTab, l10n.mushafFilterFavorites],
              selected: _tab,
              onTap: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 28),
              children: [
                if (_tab == 0) ...[
                  if (bookmarksEmpty) _emptyCard(context),
                  for (final mark in _savedVerses) ...[
                    _buildSavedVerse(mark),
                    const SizedBox(height: 8),
                  ],
                  if (_savedPages.isNotEmpty) ...[
                    _mushafSectionTitle(context, l10n.mushafSavedPages),
                    for (final page in _savedPages) ...[
                      _buildSavedPage(page),
                      const SizedBox(height: 8),
                    ],
                  ],
                ] else ...[
                  if (favorites.isEmpty) _emptyCard(context),
                  for (final surah in favorites) ...[
                    _QuranRow(
                      number: _uiDigits(context, surah),
                      title: quran.getSurahNameArabic(surah),
                      amiriTitle: true,
                      meta: _uiDigits(
                        context,
                        l10n.mushafSurahMeta(
                          quran.getPlaceOfRevelation(surah) == 'Makkah'
                              ? l10n.mushafMakki
                              : l10n.mushafMadani,
                          quran.getVerseCount(surah),
                        ),
                      ),
                      isFav: true,
                      onFav: () => _removeFavoriteSurah(surah),
                      onTap: () => _open(
                        quran.getSurahPages(surah).first,
                        surah: surah,
                        verse: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _MushafCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _mushafPeach(context),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.bookmark_border_rounded,
              color: ThalabPalette.orange,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.mushafFavoritesEmptyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _mushafInk(context),
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.mushafFavoritesEmptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(color: _mushafMuted(context), height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedVerse(_VerseMark mark) {
    final l10n = AppLocalizations.of(context);
    final text = quran.getVerse(mark.surah, mark.verse, verseEndSymbol: false);
    return _MushafCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      onTap: () => _open(
        quran.getPageNumber(mark.surah, mark.verse),
        surah: mark.surah,
        verse: mark.verse,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              children: [
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.amiriQuran(
                    color: _mushafInk(context),
                    fontSize: 21,
                    height: 1.9,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${quran.getSurahNameArabic(mark.surah)} · ${_uiDigits(context, mark.verse)} · ${l10n.mushafSavedVerseBadge}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _mushafMuted(context),
                    fontSize: 12.5,
                  ),
                ),
                if (mark.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    mark.note.trim(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mushafMuted(context),
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.mushafRemoveBookmark,
            onPressed: () => _removeVerse(mark),
            icon: const Icon(
              Icons.bookmark_rounded,
              color: ThalabPalette.orange,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedPage(int page) {
    final l10n = AppLocalizations.of(context);
    final first = quran.getPageData(page).first;
    final surah = first['surah'] as int;
    return _QuranRow(
      number: _uiDigits(context, page),
      title: l10n.mushafSurahTitle(quran.getSurahNameArabic(surah)),
      amiriTitle: true,
      meta: _uiDigits(context, l10n.mushafPageShort(page)),
      isFav: true,
      onFav: () => _removePage(page),
      onTap: () => _open(page, surah: surah, verse: first['start'] as int),
    );
  }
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

  int get _pagesPerDay => (604 / _days).ceil();

  int get _startPage {
    final existing = widget.existingPlan;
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
      _startMode = 1;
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
      completedPages: const {},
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
      MaterialPageRoute(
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
    } catch (_) {}
    if (mounted) Navigator.pop(context, true);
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
    final currentFirst = quran
        .getPageData(widget.initialStartPage.clamp(1, 604))
        .first;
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
                widget.initialStartPage.clamp(1, 604),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _startOption(
            2,
            l10n.mushafKhatmaStartJuz,
            l10n.mushafKhatmaStartJuzSub,
          ),
          if (_startMode == 2) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var juz = 1; juz <= 30; juz++)
                  ChoiceChip(
                    label: Text(_uiDigits(context, juz)),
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
                  _uiDigits(context, l10n.mushafKhatmaDailyComputedSub(_days)),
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

/// تفاصيل الختمة بالمحاكاة: زر «＋ ختمة جديدة» بدل الترس، حلقة
/// تقدم وورد اليوم ومهام قابلة للتعليم وتفاصيل خطة وآخر ٧ أيام
/// ومدة قابلة للتغيير وشبكة الأجزاء الثلاثين.
class _KhatmaDetailsScreen extends StatefulWidget {
  final _OpenMushafPage onOpenPage;
  final String? initialPlanId;

  const _KhatmaDetailsScreen({required this.onOpenPage, this.initialPlanId});

  @override
  State<_KhatmaDetailsScreen> createState() => _KhatmaDetailsScreenState();
}

class _KhatmaDetailsScreenState extends State<_KhatmaDetailsScreen> {
  final PageController _pageController = PageController();
  List<_KhatmaPlan> _plans = const [];
  int _index = 0;
  Map<String, List<bool>> _tasks = {};

  _KhatmaPlan? get _plan =>
      _plans.isEmpty ? null : _plans[_index.clamp(0, _plans.length - 1)];

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load({String? focusPlanId}) async {
    final prefs = await SharedPreferences.getInstance();
    final plans = await _MushafStore.loadKhatmas(prefs);
    if (!mounted) return;
    if (plans.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final tasks = <String, List<bool>>{};
    try {
      final raw = prefs.getString('khatma_tasks_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is List) {
              tasks['$key'] = value.map((e) => e == true).toList();
            }
          });
        }
      }
    } catch (_) {}
    final wanted = focusPlanId ?? widget.initialPlanId;
    var index = plans.indexWhere((plan) => plan.id == wanted);
    if (index < 0) index = _index.clamp(0, plans.length - 1);
    setState(() {
      _plans = plans;
      _index = index;
      _tasks = tasks;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients) _pageController.jumpToPage(index);
    });
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('khatma_tasks_v1', jsonEncode(_tasks));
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
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _KhatmaSetupScreen(
          initialStartPage: prefs.getInt('quran_last_page') ?? 1,
          onOpenPage: widget.onOpenPage,
          popOnCreate: true,
        ),
      ),
    );
    final plans = await _MushafStore.loadKhatmas(prefs);
    await _load(focusPlanId: plans.isEmpty ? null : plans.last.id);
  }

  Future<void> _editPlan(_KhatmaPlan plan) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _KhatmaSetupScreen(
          initialStartPage: prefs.getInt('quran_last_page') ?? 1,
          existingPlan: plan,
          onOpenPage: widget.onOpenPage,
        ),
      ),
    );
    await _load(focusPlanId: plan.id);
  }

  Future<void> _changeDuration(_KhatmaPlan plan, int days) async {
    if (days == plan.goalDays) return;
    final prefs = await SharedPreferences.getInstance();
    final updated = plan.copyWith(
      mode: 'days',
      goalDays: days,
      pagesPerDay: (604 / days).ceil(),
    );
    final next = [
      for (final item in _plans)
        if (item.id == updated.id) updated else item,
    ];
    await _MushafStore.saveKhatmas(prefs, next, activeId: updated.id);
    if (mounted) setState(() => _plans = next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = _plan;
    return Scaffold(
      backgroundColor: _mushafBg(context),
      appBar: _mushafAppBar(
        context,
        title: Text(
          plan != null && plan.name.isNotEmpty
              ? plan.name
              : l10n.mushafKhatmaTitle,
          style: TextStyle(
            color: _mushafInk(context),
            fontSize: 23,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: _newPlan,
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.orange,
              foregroundColor: ThalabTheme.onAccent,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            child: Text(
              l10n.mushafKhatmaAddNew,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
      body: plan == null
          ? const Center(
              child: CircularProgressIndicator(color: ThalabPalette.orange),
            )
          : Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _plans.length,
                    onPageChanged: (index) => setState(() => _index = index),
                    itemBuilder: (_, index) => _buildPlan(_plans[index]),
                  ),
                ),
                _mushafDots(context, _plans.length, _index),
                const SizedBox(height: 10),
              ],
            ),
    );
  }

  int _juzStartPage(int juz) {
    final verses = quran.getSurahAndVersesFromJuz(juz);
    final firstSurah = verses.keys.first;
    return quran.getPageNumber(firstSurah, verses[firstSurah]!.first);
  }

  int _longestStreak(_KhatmaPlan plan) {
    final dates =
        {
              ...plan.wardDates,
              if (plan.lastCompletedDate.isNotEmpty) plan.lastCompletedDate,
            }
            .map(DateTime.tryParse)
            .whereType<DateTime>()
            .map((d) => DateTime(d.year, d.month, d.day))
            .toSet()
            .toList()
          ..sort();
    var best = 0;
    var run = 0;
    DateTime? previous;
    for (final date in dates) {
      run = previous != null && date.difference(previous).inDays == 1
          ? run + 1
          : 1;
      if (run > best) best = run;
      previous = date;
    }
    return best;
  }

  Widget _buildPlan(_KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    final percent = (plan.progress * 100).round();
    final ward = plan.nextWardPages;
    final wardStart = ward.isEmpty ? plan.startPage : ward.first;
    final wardEnd = ward.isEmpty ? plan.startPage : ward.last;
    final doneToday = plan.pagesPerDay == 0
        ? 0
        : plan.completedPages.length % plan.pagesPerDay;
    final currentFirst = quran.getPageData(plan.currentPage).first;
    final currentJuz = quran.getJuzNumber(
      currentFirst['surah'] as int,
      currentFirst['start'] as int,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        _MushafCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 92,
                    height: 92,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: plan.progress,
                            strokeWidth: 9,
                            backgroundColor: _mushafTabBg(context),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              ThalabPalette.orange,
                            ),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _uiDigits(
                                context,
                                l10n.percentValue(_uiDigits(context, percent)),
                              ),
                              style: TextStyle(
                                color: _mushafInk(context),
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              l10n.mushafKhatmaOfTotal,
                              style: TextStyle(
                                color: _mushafMuted(context),
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.finished
                              ? l10n.mushafKhatmaFinishedTitle
                              : _uiDigits(
                                  context,
                                  l10n.mushafKhatmaWardRange(
                                    wardStart,
                                    wardEnd,
                                  ),
                                ),
                          style: TextStyle(
                            color: _mushafInk(context),
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          plan.finished
                              ? l10n.mushafKhatmaFinishedBody
                              : _uiDigits(
                                  context,
                                  l10n.mushafKhatmaWardSummary(
                                    doneToday,
                                    plan.pagesPerDay,
                                    l10n.mushafJuzOrdinal('$currentJuz'),
                                    plan.remainingDays,
                                  ),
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
                ],
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _startReading(
                  plan,
                  plan.finished ? plan.startPage : plan.currentPage,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.orange,
                  foregroundColor: ThalabTheme.onAccent,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  plan.finished
                      ? l10n.mushafKhatmaStartReading
                      : _uiDigits(
                          context,
                          l10n.mushafKhatmaContinueWard(plan.currentPage),
                        ),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
        if (!plan.finished) _buildTasks(plan, ward, doneToday, currentJuz),
        _sectionTitle(l10n.mushafKhatmaPlanDetails),
        _buildDetailsGrid(plan, percent),
        _sectionTitle(l10n.mushafKhatmaLastSeven),
        _buildLastSeven(plan),
        const SizedBox(height: 8),
        Text(
          l10n.mushafKhatmaCompensateNote,
          style: TextStyle(
            color: _mushafMuted(context),
            fontSize: 12,
            height: 1.6,
          ),
        ),
        _sectionTitle(l10n.mushafKhatmaDuration),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final days in const [7, 15, 30, 60])
              ChoiceChip(
                label: Text(
                  _uiDigits(context, '$days ${l10n.mushafKhatmaDayUnit(days)}'),
                ),
                selected: plan.goalDays == days,
                selectedColor: ThalabPalette.orange.withValues(alpha: 0.18),
                onSelected: (_) => _changeDuration(plan, days),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n.mushafKhatmaDurationNote,
          style: TextStyle(color: _mushafMuted(context), fontSize: 12),
        ),
        _sectionTitle(l10n.mushafKhatmaJuzGrid),
        Text(
          l10n.mushafKhatmaJuzLegend,
          style: TextStyle(
            color: _mushafMuted(context),
            fontSize: 12,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 10),
        _buildJuzGrid(plan, currentJuz),
        const SizedBox(height: 14),
        TextButton.icon(
          onPressed: () => _editPlan(plan),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(l10n.mushafKhatmaEdit),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
    child: Text(
      text,
      style: TextStyle(
        color: _mushafInk(context),
        fontSize: 15.5,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  Widget _buildTasks(
    _KhatmaPlan plan,
    List<int> ward,
    int doneToday,
    int currentJuz,
  ) {
    final l10n = AppLocalizations.of(context);
    final key = '${plan.id}:${_todayKey()}';
    final firstCount = ward.length < 3 ? ward.length : 3;
    final juzEndPage = currentJuz >= 30
        ? 604
        : _juzStartPage(currentJuz + 1) - 1;
    final juzInWard = ward.contains(juzEndPage);
    final defaults = <bool>[
      doneToday >= firstCount && firstCount > 0,
      false,
      false,
      juzInWard && plan.completedPages.contains(juzEndPage),
    ];
    final saved = _tasks[key];
    final states = List<bool>.generate(
      4,
      (i) => saved != null && i < saved.length ? saved[i] : defaults[i],
    );
    final doneCount = states.where((e) => e).length;

    final titles = <String>[
      _uiDigits(context, l10n.mushafTaskFirstPages(firstCount)),
      _uiDigits(
        context,
        l10n.mushafTaskRemaining((ward.length - firstCount).clamp(0, 604)),
      ),
      l10n.mushafTaskBookmark,
      juzInWard
          ? l10n.mushafTaskFinishJuz(l10n.mushafJuzOrdinal('$currentJuz'))
          : l10n.mushafKhatmaCompleteWard,
    ];
    final subs = <String>[
      ward.isEmpty
          ? ''
          : _uiDigits(
              context,
              l10n.mushafTaskFirstPagesSub(ward.first, ward[firstCount - 1]),
            ),
      ward.length > firstCount
          ? _uiDigits(
              context,
              l10n.mushafTaskRemainingSub(ward[firstCount], ward.last),
            )
          : l10n.mushafTaskDoneSub,
      l10n.mushafTaskBookmarkSub,
      juzInWard
          ? _uiDigits(context, l10n.mushafTaskFinishJuzSub(juzEndPage))
          : _uiDigits(
              context,
              l10n.mushafKhatmaWardRange(ward.first, ward.last),
            ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.mushafKhatmaTasks,
                style: TextStyle(
                  color: _mushafInk(context),
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                _uiDigits(context, l10n.mushafKhatmaTasksCount(doneCount, 4)),
                style: TextStyle(
                  color: _mushafMuted(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        _MushafCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (var i = 0; i < 4; i++)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: ThalabPalette.orange,
                    value: states[i],
                    title: Text(
                      titles[i],
                      style: TextStyle(
                        color: _mushafInk(context),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        decoration: states[i]
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: Text(
                      states[i] && i == 0 ? l10n.mushafTaskDoneSub : subs[i],
                      style: TextStyle(
                        color: _mushafMuted(context),
                        fontSize: 11.5,
                      ),
                    ),
                    onChanged: (value) {
                      final next = [...states];
                      next[i] = value ?? false;
                      setState(() => _tasks = {..._tasks, key: next});
                      _saveTasks();
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailsGrid(_KhatmaPlan plan, int percent) {
    final l10n = AppLocalizations.of(context);
    final totalDays = plan.ageDays + 1;
    final stats = <(String, String)>[
      (
        _uiDigits(
          context,
          l10n.mushafKhatmaDonePages(plan.completedPages.length),
        ),
        _uiDigits(context, l10n.mushafKhatmaDoneOf(604, percent)),
      ),
      (
        _uiDigits(
          context,
          l10n.mushafKhatmaRemainingPages(plan.remainingPages),
        ),
        l10n.mushafKhatmaRemainingOf,
      ),
      (
        _uiDigits(context, l10n.mushafKhatmaDailyWard(plan.pagesPerDay)),
        _uiDigits(context, l10n.mushafKhatmaDailyWardSub(plan.goalDays)),
      ),
      (
        _uiDigits(context, l10n.mushafKhatmaDaysLeft(plan.remainingDays)),
        _uiDigits(context, l10n.mushafKhatmaDaysLeftSub(plan.ageDays)),
      ),
      (
        _uiDigits(
          context,
          l10n.mushafKhatmaWardsRatio(plan.completedWards, totalDays),
        ),
        l10n.mushafKhatmaWardsRatioSub,
      ),
      (
        _uiDigits(context, l10n.mushafKhatmaStreak(_longestStreak(plan))),
        l10n.mushafKhatmaStreakSub,
      ),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stats.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 2.15,
      ),
      itemBuilder: (_, index) => _MushafCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              stats[index].$1,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _mushafInk(context),
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              stats[index].$2,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _mushafMuted(context), fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLastSeven(_KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    final doneDates = {
      ...plan.wardDates,
      if (plan.lastCompletedDate.isNotEmpty) plan.lastCompletedDate,
    };
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekdays = MaterialLocalizations.of(context).narrowWeekdays;
    return Row(
      children: [
        for (var offset = 6; offset >= 0; offset--)
          Expanded(
            child: Builder(
              builder: (context) {
                final date = today.subtract(Duration(days: offset));
                final key =
                    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                final done = doneDates.contains(key);
                final isToday = offset == 0;
                return Column(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done
                            ? const Color(0xFF5F7D4A)
                            : isToday
                            ? ThalabPalette.orange
                            : _mushafTabBg(context),
                      ),
                      child: Icon(
                        done
                            ? Icons.check_rounded
                            : isToday
                            ? Icons.circle
                            : Icons.remove_rounded,
                        size: done ? 19 : 10,
                        color: done || isToday
                            ? Colors.white
                            : _mushafMuted(context),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      isToday
                          ? l10n.mushafTodayLabel
                          : weekdays[date.weekday % 7],
                      style: TextStyle(
                        color: _mushafMuted(context),
                        fontSize: 10.5,
                        fontWeight: isToday ? FontWeight.w900 : FontWeight.w700,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildJuzGrid(_KhatmaPlan plan, int currentJuz) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 30,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 6,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemBuilder: (_, index) {
        final juz = index + 1;
        final start = _juzStartPage(juz);
        final end = juz >= 30 ? 604 : _juzStartPage(juz + 1) - 1;
        final done = List<int>.generate(
          end - start + 1,
          (i) => start + i,
        ).every(plan.completedPages.contains);
        final current = juz == currentJuz && !plan.finished;
        return Material(
          color: done
              ? const Color(0xFF5F7D4A)
              : current
              ? ThalabPalette.orange
              : _mushafCard(context),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _startReading(plan, start),
            child: Center(
              child: Text(
                _uiDigits(context, juz),
                style: TextStyle(
                  color: done || current ? Colors.white : _mushafInk(context),
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
