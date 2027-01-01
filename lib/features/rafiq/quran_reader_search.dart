part of 'quran_screen.dart';

/// بحث المصحف: نتيجة البحث، عرض النتائج، والبحث الذكي.
/// اتقصّت من quran_reader.dart زي ما هي، بلا أي تغيير.

/// نتيجة بحث: سورة أو صفحة أو آية (بحث بالكلمة يفتح صفحتها
/// المصوّرة مع بطاقة الآية).
class _QuranSearchMatch {
  final int surahNum;
  final int page;
  final bool isPage;
  final int? verseNum;

  const _QuranSearchMatch({
    required this.surahNum,
    required this.page,
    this.isPage = false,
    this.verseNum,
  });
}

final RegExp _arabicQueryDiacritics = RegExp(r'[\u064B-\u065F\u0670\u0640]');

/// أسماء السور مطبّعة مرة واحدة للجلسة: مطابقة السورة كانت
/// تطبّع ١١٤ اسمًا (وتبني RegExp لكلٍّ) في كل إعادة بناء أثناء الكتابة.
final List<String> _normalizedSurahNames = [
  for (var s = 1; s <= 114; s++)
    _normalizeArabicQuery(quran.getSurahNameArabic(s)),
];

String _normalizeArabicQuery(String input) {
  var text = input.trim().toLowerCase();
  text = text.replaceAll(_arabicQueryDiacritics, '');
  text = text
      .replaceAll('إ', 'ا')
      .replaceAll('أ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  return text;
}

/// بحث المصحف بثلاثة تبويبات: سورة / صفحة / كلمة أو آية
/// (الافتراضي كلمة أو آية). بحث السورة والصفحة كما كان تمامًا؛
/// بحث الكلمة محلي دون اتصال من نص الآيات المحفوظ لبطاقة
/// الآية، وفهرسه يُبنى كسولًا عند فتح البحث أول مرة فقط.
class _QuranSearchView extends StatefulWidget {
  final String query;
  final ValueChanged<_QuranSearchMatch> onSelect;
  final ValueChanged<String> onExampleTap;

  const _QuranSearchView({
    required this.query,
    required this.onSelect,
    required this.onExampleTap,
  });

  @override
  State<_QuranSearchView> createState() => _QuranSearchViewState();
}

class _QuranSearchViewState extends State<_QuranSearchView> {
  /// ٠ سورة، ١ صفحة، ٢ كلمة أو آية.
  int _tab = 2;
  Timer? _debounce;
  String _verseQuery = '';
  QuranSearchIndex? _index;
  ({List<QuranVerseHit> hits, int total})? _verseResults;

  /// عرض كل نتائج الآيات لا أول ٦٠ فقط؛ يُصفَّر مع كل استعلام
  /// جديد حتى لا تلتصق نتائج سابقة بالبحث الحالي.
  bool _showAllVerses = false;

  @override
  void initState() {
    super.initState();
    _verseQuery = widget.query;
    // الفهرس يُبنى بعد أول إطار حتى تفتح شاشة البحث فورًا؛
    // بناء واحد كسول ثم يبقى في الذاكرة لبقية الجلسة.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _index = QuranSearchIndex.ensureLoaded();
        _runVerseSearch();
      });
    });
  }

  @override
  void didUpdateWidget(_QuranSearchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      // مهلة قصيرة أثناء الكتابة حتى لا يُبحث مع كل حرف.
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 120), () {
        if (!mounted) return;
        setState(() {
          _verseQuery = widget.query;
          _showAllVerses = false;
          _runVerseSearch();
        });
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _runVerseSearch() {
    final index = _index;
    _verseResults = index?.search(
      _verseQuery,
      cap: _showAllVerses ? null : 60,
    );
  }

  List<int> _surahMatches(String trimmed) {
    if (trimmed.isEmpty) return const [];
    final norm = _normalizeArabicQuery(trimmed);
    return <int>[
      for (var s = 1; s <= 114; s++)
        if (_normalizedSurahNames[s - 1].contains(norm) || '$s' == trimmed) s,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      color: _mushafBg(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _mushafTabBg(context),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.menu_book_rounded,
                    color: ThalabPalette.orange,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.mushafSearchTitle,
                          style: TextStyle(
                            color: _mushafInk(context),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.mushafSearchScannedNote,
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
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: _tabSwitcher(l10n),
          ),
          Expanded(
            child: switch (_tab) {
              0 => _surahTab(l10n),
              1 => _pageTab(l10n),
              _ => _wordTab(l10n),
            },
          ),
        ],
      ),
    );
  }

  Widget _tabSwitcher(AppLocalizations l10n) {
    final labels = [
      l10n.mushafSurahTab,
      l10n.mushafSearchTabPage,
      l10n.mushafSearchTabWord,
    ];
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
              child: Semantics(
                button: true,
                selected: _tab == i,
                label: labels[i],
                child: Material(
                  color: _tab == i ? _mushafCard(context) : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                  child: InkWell(
                    key: ValueKey('mushaf-search-tab-$i'),
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => setState(() => _tab = i),
                    child: Container(
                      height: 38,
                      alignment: Alignment.center,
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        style: TextStyle(
                          color: _tab == i
                              ? ThalabPalette.ember
                              : _mushafMuted(context),
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _noResults(AppLocalizations l10n, String trimmed, String hint) {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 44,
            color: _mushafMuted(context),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.mushafSearchNoResults(trimmed),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _mushafInk(context),
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(color: _mushafMuted(context), fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  /// تبويب السورة: نفس فلترة الاسم/الرقم والسور المقترحة كما كانت.
  /// قائمة كسولة: مطابقة حرف واحد قد ترجع عشرات السور، وبناؤها
  /// كلها دفعة واحدة كان يهزّ أول إطار للنتائج.
  Widget _surahTab(AppLocalizations l10n) {
    final trimmed = widget.query.trim();
    final surahs = _surahMatches(trimmed);
    if (trimmed.isNotEmpty && surahs.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
        children: [
          _noResults(l10n, trimmed, l10n.mushafSearchNoResultsScannedHint),
        ],
      );
    }
    final suggested = trimmed.isEmpty;
    final rows = suggested ? const [1, 18, 36, 56, 67, 112] : surahs;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      itemCount: rows.length + (suggested ? 1 : 0),
      itemBuilder: (context, index) {
        if (suggested && index == 0) {
          return _mushafSectionTitle(context, l10n.mushafSearchSuggestedSurahs);
        }
        final surah = rows[suggested ? index - 1 : index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _surahRow(context, surah),
        );
      },
    );
  }

  Widget _pageRow(AppLocalizations l10n, int page) {
    final firstSurah = quran.getPageData(page).first['surah'] as int;
    return _QuranRow(
      number: _uiDigits(context, page),
      title: _uiDigits(context, l10n.mushafSearchPageResult(page)),
      amiriTitle: false,
      meta: l10n.mushafSurahTitle(quran.getSurahNameArabic(firstSurah)),
      onTap: () => widget.onSelect(
        _QuranSearchMatch(surahNum: firstSurah, page: page, isPage: true),
      ),
    );
  }

  /// تبويب الصفحة: نفس إدخال الرقم ١–٦٠٤ كما كان، وصفحات سريعة.
  Widget _pageTab(AppLocalizations l10n) {
    final trimmed = widget.query.trim();
    final page = _parsePageInput(trimmed);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      children: [
        Text(
          l10n.mushafGoToPageHint,
          style: TextStyle(color: _mushafMuted(context), fontSize: 12.5),
        ),
        const SizedBox(height: 12),
        if (page != null) ...[
          _pageRow(l10n, page),
          const SizedBox(height: 8),
        ] else if (trimmed.isNotEmpty)
          _noResults(l10n, trimmed, l10n.mushafSearchNoResultsScannedHint),
        _mushafSectionTitle(context, l10n.mushafSearchQuickPages),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final quick in [1, 293, 440, 604])
              ActionChip(
                label: Text(
                  _uiDigits(
                    context,
                    '$quick · ${quran.getSurahNameArabic(quran.getPageData(quick).first['surah'] as int)}',
                  ),
                ),
                onPressed: () => widget.onSelect(
                  _QuranSearchMatch(
                    surahNum: quran.getPageData(quick).first['surah'] as int,
                    page: quick,
                    isPage: true,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// تبويب الكلمة أو الآية: فلترة فورية بتطبيع عربي، مقتطف
  /// مظلَّل ومرجع وصفحة، والضغط يفتح الصفحة المصوّرة مع
  /// بطاقة الآية. اختصارا الصفحة والسورة يظهران فوق النتائج
  /// عند انطباقهما حتى لا يضيع البحث القديم.
  Widget _wordTab(AppLocalizations l10n) {
    final trimmed = widget.query.trim();
    final examples = l10n.mushafSearchExamples.split('|');
    final page = _parsePageInput(trimmed);
    final surahs = trimmed.isEmpty ? const <int>[] : _surahMatches(trimmed);
    final results = _verseResults;
    final searching =
        trimmed.isNotEmpty && (_index == null || _verseQuery.trim() != trimmed);
    // الرأس (أمثلة/اختصارات/عدد النتائج) صغير ويُبنى دفعة واحدة،
    // وبطاقات الآيات حتى ٦٠ نتيجة تُبنى كسولًا عند التمرير إليها
    // بدل تخطيط نصوصها المظللة كلها في أول إطار.
    final header = <Widget>[
      Row(
        children: [
          Text(
            l10n.mushafSearchExamplesLabel,
            style: TextStyle(
              color: _mushafMuted(context),
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final example in examples)
                  ActionChip(
                    label: Text(example),
                    onPressed: () => widget.onExampleTap(example),
                  ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (trimmed.isEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(
            children: [
              Icon(
                Icons.search_rounded,
                size: 44,
                color: _mushafMuted(context),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.mushafSearchWordEmpty,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _mushafInk(context),
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.mushafSearchOfflineNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _mushafMuted(context),
                  fontSize: 12.5,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ] else if (searching)
        const Padding(
          padding: EdgeInsets.only(top: 40),
          child: Center(
            child: CircularProgressIndicator(color: ThalabPalette.orange),
          ),
        )
      else ...[
        if (page != null) ...[_pageRow(l10n, page), const SizedBox(height: 8)],
        for (final surah in surahs.take(3)) ...[
          _surahRow(context, surah),
          const SizedBox(height: 8),
        ],
        if (results == null || results.total == 0)
          if (page == null && surahs.isEmpty)
            _noResults(l10n, trimmed, l10n.mushafSearchWordNoResultsHint)
          else
            const SizedBox.shrink()
        else ...[
          Text(
            _uiDigits(
              context,
              results.total > results.hits.length
                  ? l10n.mushafSearchResultsCapped(
                      results.total,
                      results.hits.length,
                    )
                  : l10n.mushafSearchResultsCount(results.total),
            ),
            style: TextStyle(
              color: _mushafMuted(context),
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
    final hits = (trimmed.isNotEmpty && !searching && results != null)
        ? results.hits
        : const <QuranVerseHit>[];
    final hasMore =
        trimmed.isNotEmpty &&
        !searching &&
        results != null &&
        results.total > hits.length;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      itemCount: header.length + hits.length + (hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index < header.length) return header[index];
        if (hasMore && index == header.length + hits.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 4),
            child: OutlinedButton.icon(
              key: const ValueKey('mushaf-search-show-all-verses'),
              onPressed: () => setState(() {
                _showAllVerses = true;
                _runVerseSearch();
              }),
              icon: const Icon(Icons.expand_more_rounded),
              label: Text(
                '${l10n.searchSeeAll} '
                '(${_uiDigits(context, '${results.total}')})',
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _verseHitCard(l10n, hits[index - header.length]),
        );
      },
    );
  }

  Widget _verseHitCard(AppLocalizations l10n, QuranVerseHit hit) {
    final baseStyle = thalabVerseTextStyle(
      color: _mushafInk(context),
      fontSize: 19,
      height: 1.9,
    );
    final spans = <TextSpan>[];
    var cursor = 0;
    final highlights = [...hit.snippetHighlights]
      ..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (start, end) in highlights) {
      if (start > cursor) {
        spans.add(TextSpan(text: hit.snippet.substring(cursor, start)));
      }
      spans.add(
        TextSpan(
          text: hit.snippet.substring(
            start.clamp(cursor, hit.snippet.length),
            end.clamp(cursor, hit.snippet.length),
          ),
          style: TextStyle(
            backgroundColor: ThalabPalette.orange.withValues(alpha: 0.28),
            fontWeight: FontWeight.w900,
          ),
        ),
      );
      cursor = end.clamp(cursor, hit.snippet.length);
    }
    if (cursor < hit.snippet.length) {
      spans.add(TextSpan(text: hit.snippet.substring(cursor)));
    }
    return _MushafCard(
      key: ValueKey('mushaf-verse-hit-${hit.surah}-${hit.verse}'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      onTap: () => widget.onSelect(
        _QuranSearchMatch(
          surahNum: hit.surah,
          page: hit.page,
          verseNum: hit.verse,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(style: baseStyle, children: spans),
            textAlign: TextAlign.start,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  _uiDigits(
                    context,
                    l10n.mushafVerseRef(
                      quran.getSurahNameArabic(hit.surah),
                      hit.verse,
                    ),
                  ),
                  style: TextStyle(
                    color: ThalabPalette.readable(context, ThalabPalette.ember),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                _uiDigits(context, l10n.mushafPageShort(hit.page)),
                style: TextStyle(
                  color: _mushafMuted(context),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _surahRow(BuildContext context, int surah) {
    final l10n = AppLocalizations.of(context);
    final page = quran.getSurahPages(surah).first;
    return _QuranRow(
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
      trailing: _uiDigits(context, l10n.mushafPageShort(page)),
      onTap: () =>
          widget.onSelect(_QuranSearchMatch(surahNum: surah, page: page)),
    );
  }
}

class _QuranSmartSearchDelegate extends SearchDelegate<void> {
  final AppLocalizations l10n;
  final ValueChanged<_QuranSearchMatch> onSelectMatch;

  _QuranSmartSearchDelegate({required this.l10n, required this.onSelectMatch});

  @override
  String get searchFieldLabel => l10n.mushafSearchFieldScanned;

  // النص التوضيحي كاملًا: حجم أصغر من الافتراضي الكبير الذي كان
  // يقص «ابحث بسورة أو صفحة أو كلمة من آية...» داخل شريط البحث.
  @override
  TextStyle? get searchFieldStyle =>
      const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600);

  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      scaffoldBackgroundColor: _mushafBg(context),
      appBarTheme: AppBarTheme(
        backgroundColor: _mushafBg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _mushafCard(context),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        hintStyle: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: _mushafMuted(context),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        tooltip: l10n.mushafSearchClear,
        onPressed: () => query = '',
        icon: const Icon(Icons.clear_rounded),
      ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    tooltip: l10n.commonBack,
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back_rounded),
  );

  Widget _view(BuildContext context) => _QuranSearchView(
    query: query,
    onSelect: (match) {
      close(context, null);
      onSelectMatch(match);
    },
    onExampleTap: (example) => query = example,
  );

  @override
  Widget buildResults(BuildContext context) => _view(context);

  @override
  Widget buildSuggestions(BuildContext context) => _view(context);
}
