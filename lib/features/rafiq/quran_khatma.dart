part of 'quran_screen.dart';

// المفضلة والختمة بتنظيم الفيديو الفاتح نفسه: بطاقات بيضاء على
// عاجي، برتقالي/جمر، وبلا أي شعار ثعلب داخل المصحف.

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
    toolbarHeight: 76,
    leadingWidth: 62,
    leading: Padding(
      padding: const EdgeInsetsDirectional.only(start: 18),
      child: _MushafCircleButton(
        icon: Icons.arrow_back_rounded,
        tooltip: l10n.commonBack,
        onPressed: () => Navigator.maybePop(context),
      ),
    ),
    titleSpacing: 4,
    title: title,
    actions: [...actions, const SizedBox(width: 18)],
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
      // علامات قديمة جدًا بصيغة سورة:آية تبقى ظاهرة كآيات محفوظة.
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
      next.map((value) => '$value').toList()..sort(),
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
        // التظليل أو الملاحظة القديمة لا تضيع بإزالة العلامة.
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
    final empty =
        favorites.isEmpty && _savedVerses.isEmpty && _savedPages.isEmpty;

    return Scaffold(
      backgroundColor: _mushafBg(context),
      appBar: _mushafAppBar(
        context,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.mushafFilterFavorites,
              style: TextStyle(
                color: _mushafInk(context),
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.star_border_rounded,
              color: ThalabPalette.orange,
              size: 28,
            ),
          ],
        ),
        actions: [
          _MushafCircleButton(
            icon: Icons.search_rounded,
            tooltip: l10n.mushafSearchFieldLabel,
            onPressed: _openSearch,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          if (empty)
            _MushafCard(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: _mushafPeach(context),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.star_border_rounded,
                      color: ThalabPalette.orange,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.mushafFavoritesEmptyTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mushafInk(context),
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.mushafFavoritesEmptyBody,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mushafMuted(context),
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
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
            const SizedBox(height: 10),
          ],
          if (_savedVerses.isNotEmpty) ...[
            _mushafSectionTitle(context, l10n.mushafSavedVerses),
            for (final mark in _savedVerses) ...[
              _buildSavedVerse(mark),
              const SizedBox(height: 10),
            ],
          ],
          if (_savedPages.isNotEmpty) ...[
            _mushafSectionTitle(context, l10n.mushafSavedPages),
            for (final page in _savedPages) ...[
              _buildSavedPage(page),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSavedVerse(_VerseMark mark) {
    final l10n = AppLocalizations.of(context);
    final text = quran.getVerse(mark.surah, mark.verse, verseEndSymbol: false);
    return _MushafCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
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
                    fontSize: 23,
                    height: 2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${quran.getSurahNameArabic(mark.surah)} · ${_uiDigits(context, mark.verse)} · ${l10n.mushafSavedVerseBadge}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _mushafMuted(context), fontSize: 13),
                ),
                if (mark.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    mark.note.trim(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mushafMuted(context),
                      fontSize: 12.5,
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
    return _MushafCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      onTap: () => _open(page, surah: surah, verse: first['start'] as int),
      child: Row(
        children: [
          _HexBadge(text: _uiDigits(context, page)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              l10n.mushafSurahTitle(quran.getSurahNameArabic(surah)),
              style: GoogleFonts.amiri(
                color: _mushafInk(context),
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            _uiDigits(context, l10n.mushafPageShort(page)),
            style: TextStyle(color: _mushafMuted(context)),
          ),
          IconButton(
            tooltip: l10n.mushafRemoveBookmark,
            onPressed: () => _removePage(page),
            icon: const Icon(
              Icons.bookmark_rounded,
              color: ThalabPalette.orange,
            ),
          ),
        ],
      ),
    );
  }
}

class _KhatmaSetupScreen extends StatefulWidget {
  final int initialStartPage;
  final _KhatmaPlan? existingPlan;
  final _OpenMushafPage onOpenPage;

  const _KhatmaSetupScreen({
    required this.initialStartPage,
    required this.onOpenPage,
    this.existingPlan,
  });

  @override
  State<_KhatmaSetupScreen> createState() => _KhatmaSetupScreenState();
}

class _KhatmaSetupScreenState extends State<_KhatmaSetupScreen> {
  late String _mode;
  late int _goalValue;
  late final TextEditingController _startController;
  String? _error;

  static const _dayOptions = [7, 10, 30, 15, 40, 60];
  static const _pageOptions = [5, 10, 15, 20, 30, 40];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingPlan;
    _mode = existing?.mode ?? 'days';
    _goalValue = existing == null
        ? 30
        : _mode == 'days'
            ? existing.goalDays
            : existing.pagesPerDay;
    _startController = TextEditingController(
      text: '${existing?.startPage ?? widget.initialStartPage}',
    );
  }

  @override
  void dispose() {
    _startController.dispose();
    super.dispose();
  }

  int get _goalDays => _mode == 'days' ? _goalValue : (604 / _goalValue).ceil();
  int get _pagesPerDay =>
      _mode == 'pages' ? _goalValue : (604 / _goalValue).ceil();

  void _setMode(String mode) {
    if (mode == _mode) return;
    setState(() {
      _goalValue = mode == 'pages'
          ? (604 / _goalValue).ceil()
          : (604 / _goalValue).ceil();
      _mode = mode;
    });
  }

  Future<void> _continue() async {
    final l10n = AppLocalizations.of(context);
    final startPage = _parsePageInput(_startController.text);
    if (startPage == null) {
      setState(() => _error = l10n.mushafKhatmaInvalidPage);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final plans = await _MushafStore.loadKhatmas(prefs);
    final existing = widget.existingPlan;
    final _KhatmaPlan saved;
    if (existing != null) {
      saved = existing.copyWith(
        mode: _mode,
        goalDays: _goalDays,
        pagesPerDay: _pagesPerDay,
        startPage: startPage,
      );
      final next = [
        for (final plan in plans)
          if (plan.id == saved.id) saved else plan,
      ];
      await _MushafStore.saveKhatmas(prefs, next, activeId: saved.id);
    } else {
      final number = plans.fold<int>(
            0,
            (max, plan) => plan.number > max ? plan.number : max,
          ) +
          1;
      saved = _KhatmaPlan(
        id: 'khatma-${DateTime.now().millisecondsSinceEpoch}',
        number: number,
        mode: _mode,
        goalDays: _goalDays,
        pagesPerDay: _pagesPerDay,
        startPage: startPage,
        completedPages: const {},
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        completedWards: 0,
        lastCompletedDate: '',
      );
      await _MushafStore.saveKhatmas(
        prefs,
        [...plans, saved],
        activeId: saved.id,
      );
    }
    if (!mounted) return;
    if (existing != null) {
      Navigator.pop(context, true);
    } else {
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
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = _mode == 'days' ? _dayOptions : _pageOptions;

    return Scaffold(
      backgroundColor: _mushafBg(context),
      appBar: _mushafAppBar(
        context,
        title: Text(
          l10n.mushafKhatmaTitle,
          style: TextStyle(
            color: _mushafInk(context),
            fontSize: 28,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          if (widget.existingPlan != null)
            _MushafCircleButton(
              icon: Icons.add_rounded,
              tooltip: l10n.mushafKhatmaNew,
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => _KhatmaSetupScreen(
                    initialStartPage: widget.initialStartPage,
                    onOpenPage: widget.onOpenPage,
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
        child: FilledButton(
          onPressed: _continue,
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.orange,
            foregroundColor: ThalabTheme.onAccent,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          child: Text(
            l10n.mushafKhatmaContinue,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        children: [
          Text(
            l10n.mushafKhatmaSetupSubtitle,
            style: TextStyle(color: _mushafMuted(context), fontSize: 15),
          ),
          _setupTitle(context, l10n.mushafKhatmaGoal),
          _buildModeTabs(),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: options.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.72,
            ),
            itemBuilder: (context, index) => _buildOption(options[index]),
          ),
          _setupTitle(context, l10n.mushafKhatmaStartPage),
          TextField(
            controller: _startController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9\u0660-\u0669]')),
            ],
            style: TextStyle(
              color: _mushafInk(context),
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
            decoration: InputDecoration(
              hintText: l10n.mushafKhatmaStartPageHint,
              hintStyle: TextStyle(color: _mushafMuted(context)),
              errorText: _error,
              filled: true,
              fillColor: _mushafCard(context),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 17,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(
                  color: ThalabPalette.orange,
                  width: 1.6,
                ),
              ),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          _setupTitle(context, l10n.mushafKhatmaAdjust),
          _MushafCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                _adjustButton(Icons.remove_rounded, -1),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        _uiDigits(context, _goalValue),
                        style: TextStyle(
                          color: _mushafIsDark(context)
                              ? ThalabPalette.peach
                              : ThalabPalette.ember,
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _mode == 'days'
                            ? l10n.mushafKhatmaDayUnit(_goalValue)
                            : l10n.mushafKhatmaPageUnit(_goalValue),
                        style: TextStyle(color: _mushafMuted(context)),
                      ),
                    ],
                  ),
                ),
                _adjustButton(Icons.add_rounded, 1),
              ],
            ),
          ),
          if (widget.existingPlan != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _deleteExisting,
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(l10n.mushafKhatmaDelete),
            ),
          ],
        ],
      ),
    );
  }

  Widget _setupTitle(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(
        text,
        style: TextStyle(
          color: _mushafInk(context),
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildModeTabs() {
    final l10n = AppLocalizations.of(context);
    Widget tab(String mode, String label) {
      final selected = _mode == mode;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: () => _setMode(mode),
          child: AnimatedContainer(
            duration: ThalabMotion.effective(
              context,
              const Duration(milliseconds: 220),
            ),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected ? _mushafCard(context) : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: ThalabPalette.ember.withValues(alpha: 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected
                    ? (_mushafIsDark(context)
                        ? ThalabPalette.peach
                        : ThalabPalette.ember)
                    : _mushafMuted(context),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _mushafTabBg(context),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        children: [
          tab('days', l10n.mushafKhatmaDayTab),
          tab('pages', l10n.mushafKhatmaPagesTab),
        ],
      ),
    );
  }

  Widget _buildOption(int value) {
    final l10n = AppLocalizations.of(context);
    final selected = _goalValue == value;
    final String unit;
    final String description;
    if (_mode == 'days') {
      final pages = (604 / value).ceil();
      unit = l10n.mushafKhatmaDayUnit(value);
      description = value <= 30
          ? l10n.mushafKhatmaJuzPerDay((pages / 20).round().clamp(1, 30))
          : l10n.mushafKhatmaPagesPerDay(pages);
    } else {
      unit = l10n.mushafKhatmaPageUnit(value);
      description = l10n.mushafKhatmaDaysToFinish((604 / value).ceil());
    }
    return Material(
      color: _mushafCard(context),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _goalValue = value),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _mushafCard(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? ThalabPalette.orange : Colors.transparent,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: ThalabPalette.ember.withValues(alpha: 0.045),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _uiDigits(context, value),
                style: TextStyle(
                  color: _mushafIsDark(context)
                      ? ThalabPalette.peach
                      : ThalabPalette.ember,
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                unit,
                style: TextStyle(
                  color: _mushafInk(context),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _uiDigits(context, description),
                textAlign: TextAlign.center,
                style: TextStyle(color: _mushafMuted(context), fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _adjustButton(IconData icon, int delta) {
    return Material(
      color: _mushafBg(context),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          Haptics.selectionClick();
          setState(() {
            _goalValue = (_goalValue + delta).clamp(1, 604);
          });
        },
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: _mushafInk(context)),
        ),
      ),
    );
  }
}

class _KhatmaDetailsScreen extends StatefulWidget {
  final _OpenMushafPage onOpenPage;
  final String? initialPlanId;

  const _KhatmaDetailsScreen({
    required this.onOpenPage,
    this.initialPlanId,
  });

  @override
  State<_KhatmaDetailsScreen> createState() => _KhatmaDetailsScreenState();
}

class _KhatmaDetailsScreenState extends State<_KhatmaDetailsScreen> {
  final PageController _pageController = PageController();
  List<_KhatmaPlan> _plans = const [];
  int _index = 0;
  bool _reminderEnabled = true;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);

  _KhatmaPlan? get _plan =>
      _plans.isEmpty ? null : _plans[_index.clamp(0, _plans.length - 1)];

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
    final wanted = focusPlanId ?? widget.initialPlanId;
    var index = plans.indexWhere((plan) => plan.id == wanted);
    if (index < 0) index = _index.clamp(0, plans.length - 1);
    setState(() {
      _plans = plans;
      _index = index;
      _reminderEnabled = prefs.getBool('notif_quran_wird') ?? true;
      _reminderTime = TimeOfDay(
        hour: (prefs.getInt('notif_wird_hour') ?? 20).clamp(0, 23),
        minute: (prefs.getInt('notif_wird_min') ?? 0).clamp(0, 59),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients) _pageController.jumpToPage(index);
    });
  }

  Future<void> _completeWard() async {
    final plan = _plan;
    if (plan == null || plan.finished) return;
    Haptics.mediumImpact();
    final now = DateTime.now();
    final updated = plan.copyWith(
      completedPages: {...plan.completedPages, ...plan.nextWardPages},
      completedWards: plan.completedWards + 1,
      lastCompletedDate:
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
    );
    final prefs = await SharedPreferences.getInstance();
    final next = [
      for (final item in _plans)
        if (item.id == updated.id) updated else item,
    ];
    await _MushafStore.saveKhatmas(prefs, next, activeId: updated.id);
    if (!mounted) return;
    setState(() => _plans = next);
  }

  Future<void> _startReading() async {
    final plan = _plan;
    if (plan == null) return;
    final page = plan.finished ? plan.startPage : plan.currentPage;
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

  Future<void> _editPlan() async {
    final plan = _plan;
    if (plan == null) return;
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

  Future<void> _newPlan() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _KhatmaSetupScreen(
          initialStartPage: prefs.getInt('quran_last_page') ?? 1,
          onOpenPage: widget.onOpenPage,
        ),
      ),
    );
    final plans = await _MushafStore.loadKhatmas(prefs);
    await _load(focusPlanId: plans.isEmpty ? null : plans.last.id);
  }

  Future<void> _openReminder() async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _mushafCard(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.mushafKhatmaReminder,
                style: TextStyle(
                  color: _mushafInk(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _reminderEnabled
                      ? l10n.mushafKhatmaReminderOn
                      : l10n.mushafKhatmaReminderOff,
                ),
                value: _reminderEnabled,
                activeThumbColor: ThalabPalette.orange,
                onChanged: (value) async {
                  setState(() => _reminderEnabled = value);
                  setSheetState(() {});
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('notif_quran_wird', value);
                  unawaited(
                    RafiqNotificationsService.instance
                        .resyncFromSavedLocation(),
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.schedule_rounded,
                  color: ThalabPalette.orange,
                ),
                title: Text(_uiDigits(context, _reminderTime.format(context))),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _reminderTime,
                  );
                  if (picked == null) return;
                  setState(() => _reminderTime = picked);
                  setSheetState(() {});
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setInt('notif_wird_hour', picked.hour);
                  await prefs.setInt('notif_wird_min', picked.minute);
                  unawaited(
                    RafiqNotificationsService.instance
                        .resyncFromSavedLocation(),
                  );
                },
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
    final plan = _plan;
    return Scaffold(
      backgroundColor: _mushafBg(context),
      appBar: _mushafAppBar(
        context,
        title: Text(
          plan == null
              ? l10n.mushafKhatmaTitle
              : _uiDigits(context, l10n.mushafKhatmaNumber(plan.number)),
          style: TextStyle(
            color: _mushafInk(context),
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          _MushafCircleButton(
            icon: _reminderEnabled
                ? Icons.notifications_rounded
                : Icons.notifications_none_rounded,
            tooltip: l10n.mushafKhatmaReminder,
            filled: _reminderEnabled,
            onPressed: _openReminder,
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
                    itemBuilder: (context, index) => _buildPlan(_plans[index]),
                  ),
                ),
                _mushafDots(context, _plans.length, _index),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: plan.finished ? _newPlan : _startReading,
                          style: FilledButton.styleFrom(
                            backgroundColor: ThalabPalette.orange,
                            foregroundColor: ThalabTheme.onAccent,
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          icon: Icon(
                            plan.finished
                                ? Icons.add_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(
                            plan.finished
                                ? l10n.mushafKhatmaNew
                                : l10n.mushafKhatmaStartReading,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed:
                              plan.finished ? _startReading : _completeWard,
                          style: FilledButton.styleFrom(
                            backgroundColor: _mushafIsDark(context)
                                ? ThalabPalette.nightSoft
                                : ThalabPalette.ink,
                            foregroundColor: ThalabPalette.ivory,
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          icon: Icon(
                            plan.finished
                                ? Icons.menu_book_rounded
                                : Icons.check_rounded,
                          ),
                          label: Text(
                            plan.finished
                                ? l10n.mushafKhatmaStartReading
                                : l10n.mushafKhatmaCompleteWard,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildPlan(_KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    final percent = (plan.progress * 100).round();
    final ward = plan.nextWardPages;
    final startPage = ward.isEmpty ? plan.startPage : ward.first;
    final endPage = ward.isEmpty ? plan.startPage : ward.last;
    final start = quran.getPageData(startPage).first;
    final end = quran.getPageData(endPage).last;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
      children: [
        _MushafCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _uiDigits(
                          context, l10n.mushafKhatmaJourney(plan.goalDays)),
                      style: TextStyle(
                        color: _mushafInk(context),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    l10n.percentValue(_uiDigits(context, percent)),
                    style: TextStyle(
                      color: _mushafIsDark(context)
                          ? ThalabPalette.peach
                          : ThalabPalette.ember,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.mushafKhatmaEdit,
                    onPressed: _editPlan,
                    icon: Icon(
                      Icons.edit_outlined,
                      color: _mushafMuted(context),
                      size: 20,
                    ),
                  ),
                ],
              ),
              Text(
                '${_uiDigits(context, l10n.mushafKhatmaPagesPerDay(plan.pagesPerDay))} · ${_uiDigits(context, l10n.mushafKhatmaRemainingDays(plan.remainingDays))}',
                style: TextStyle(color: _mushafMuted(context)),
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
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(
            '${_uiDigits(context, l10n.mushafKhatmaWardsDone(plan.completedWards))} · ${_uiDigits(context, l10n.mushafKhatmaAge(plan.ageDays))}',
            style: TextStyle(color: _mushafMuted(context)),
          ),
        ),
        if (plan.finished)
          _MushafCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  color: ThalabPalette.orange,
                  size: 42,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.mushafKhatmaFinishedTitle,
                  style: TextStyle(
                    color: _mushafInk(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.mushafKhatmaFinishedBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _mushafMuted(context), height: 1.6),
                ),
              ],
            ),
          )
        else ...[
          _buildWardVerse(
            surah: start['surah'] as int,
            verse: start['start'] as int,
            label: l10n.mushafKhatmaStartFrom(
              quran.getSurahNameArabic(start['surah'] as int),
              start['start'] as int,
            ),
          ),
          const SizedBox(height: 12),
          _buildWardVerse(
            surah: end['surah'] as int,
            verse: end['end'] as int,
            label: l10n.mushafKhatmaFinishAt(
              quran.getSurahNameArabic(end['surah'] as int),
              end['end'] as int,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildWardVerse({
    required int surah,
    required int verse,
    required String label,
  }) {
    return _MushafCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Text(
            quran.getVerse(surah, verse, verseEndSymbol: false),
            textAlign: TextAlign.center,
            style: GoogleFonts.amiriQuran(
              color: _mushafInk(context),
              fontSize: 23,
              height: 2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _uiDigits(context, label),
            textAlign: TextAlign.center,
            style: TextStyle(color: _mushafMuted(context), fontSize: 13),
          ),
        ],
      ),
    );
  }
}
