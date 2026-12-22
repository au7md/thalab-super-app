part of 'quran_screen.dart';

// علاماتي والمفضلة: تبويبان — علامات الآيات والصفحات المحفوظة، والسور
// المفضلة. كانت الشاشة مدفونة في quran_khatma.dart مع الختمة، ومكانها
// هنا مع مسار القراءة (تُفتح من القارئ)، بلا أي تغيير في التخزين:
// quran_bookmarks وquran_verse_marks_json زي ما هما.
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
    // العقد مع المستدعي: هذه الشاشة تقفل نفسها هنا، فلا يقفلها
    // onOpenPage مرة ثانية (كان ذلك يقفل القارئ نفسه عند الفتح
    // منه). focusVerse يمرَّر ليفتح بطاقة الآية عند الوصول.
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
