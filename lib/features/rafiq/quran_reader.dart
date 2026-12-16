part of 'quran_screen.dart';

class QuranPageReaderScreen extends StatefulWidget {
  final int initialPage;
  final bool isKhatmahMode;
  final String? khatmaPlanId;
  final int? focusSurah;
  final int? focusVerse;
  final VoidCallback onDownloadAllRequested;

  const QuranPageReaderScreen({
    super.key,
    required this.initialPage,
    this.isKhatmahMode = false,
    this.khatmaPlanId,
    this.focusSurah,
    this.focusVerse,
    required this.onDownloadAllRequested,
  });

  @override
  State<QuranPageReaderScreen> createState() => _QuranPageReaderScreenState();
}

class _QuranPageReaderScreenState extends State<QuranPageReaderScreen> {
  late PageController _pageController;
  late int _currentPage;
  bool _isImageMushaf = true;
  double _fontSize = 23.0;

  /// مظهر صفحة المصحف: auto يتبع مظهر التطبيق، أو light / dark يدوياً.
  String _readerTheme = 'auto';
  bool get _isNight =>
      _readerTheme == 'dark' ||
      (_readerTheme == 'auto' &&
          Theme.of(context).brightness == Brightness.dark);
  Color get _accent =>
      _isNight ? const Color(0xFFFFB27A) : const Color(0xFFB83A18);
  bool _isChromeVisible = true;
  Set<String> _bookmarks = {};
  Set<String> _favSurahs = {};
  Map<String, _VerseMark> _verseMarks = {};
  final List<GestureRecognizer> _verseRecognizers = [];
  String _docsPath = '';
  (int, int, String)? _selectedVerse;
  Future<void> _recentWriteQueue = Future<void>.value();

  /// المصحف محمّل بالكامل: نُخفي زر التنزيل من الإعدادات
  bool _offlineReady = false;
  int _imgRetry = 0;

  /// إحداثيات الآيات فوق الصور المصوّرة. فارغة حاليًا (لا بيانات
  /// موثقة في المشروع) فيفتح ضغط الصفحة قائمة آياتها؛ ملء ملف
  /// البيانات يفعّل الضغط المباشر على الآية دون تغيير كود.
  MushafVerseCoordinates _verseCoordinates = MushafVerseCoordinates.empty;

  /// نسبة أبعاد صورة كل صفحة (عرض÷ارتفاع) بعد تحميلها، لحساب
  /// مستطيل الصورة الفعلي داخل حاويتها عند تحويل الضغطة لنسب.
  final Map<int, double> _imageAspectByPage = {};
  final Set<int> _aspectResolving = {};

  /// تحويل التكبير/الإزاحة الحالي، لعكس ضغطة الشاشة إلى إحداثيات
  /// الصفحة قبل مطابقتها بمستطيلات الآيات.
  final TransformationController _pageTransform = TransformationController();

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _pageController = PageController(initialPage: _currentPage - 1);
    if (widget.focusSurah != null && widget.focusVerse != null) {
      _selectedVerse = (
        widget.focusSurah!,
        widget.focusVerse!,
        quran.getVerse(
          widget.focusSurah!,
          widget.focusVerse!,
          verseEndSymbol: false,
        ),
      );
    }
    _initReaderPrefs();
  }

  @override
  void dispose() {
    for (final r in _verseRecognizers) {
      r.dispose();
    }
    _pageController.dispose();
    _pageTransform.dispose();
    super.dispose();
  }

  Future<void> _initReaderPrefs() async {
    Directory? dir;
    try {
      dir = await getApplicationDocumentsDirectory();
    } catch (e) {
      // بلا مسار مستندات تعمل القراءة بالإنترنت/النص، ولا تنهار الشاشة.
      debugPrint('mushaf documents path: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    final askedOffline =
        prefs.getBool('mushaf_asked_offline_download') ?? false;
    final alreadyDownloaded =
        prefs.getBool('mushaf_offline_downloaded') ?? false;

    if (!mounted) return;
    setState(() {
      _docsPath = dir?.path ?? '';
      _isImageMushaf = prefs.getBool('quran_is_image_mode') ?? true;
      _fontSize = prefs.getDouble('quran_font_size') ?? 23.0;
      _readerTheme = prefs.getString('quran_reader_theme') ??
          ((prefs.getBool('quran_night_paper') ?? false) ? 'dark' : 'auto');
      _offlineReady = alreadyDownloaded;
      _bookmarks = (prefs.getStringList('quran_bookmarks') ?? []).toSet();
      _favSurahs =
          (prefs.getStringList('quran_fav_surahs') ?? const []).toSet();
    });
    final verseMarks = await _MushafStore.loadVerseMarks(prefs);
    if (mounted) setState(() => _verseMarks = verseMarks);
    final coordinates = await MushafVerseCoordinates.loadBundled();
    if (mounted) setState(() => _verseCoordinates = coordinates);

    // بعد تحديث مصدر الصور: احذف مجلد PNG القديم (كان من Quran.com) مرة واحدة.
    if (dir != null && !(prefs.getBool('mushaf_legacy_png_cleared') ?? false)) {
      final legacy = Directory('${dir.path}/mushaf_pages');
      try {
        if (await legacy.exists()) {
          await legacy.delete(recursive: true);
        }
      } catch (e) {
        debugPrint('mushaf legacy cleanup: $e');
      }
      await prefs.setBool('mushaf_legacy_png_cleared', true);
      await prefs.setBool('mushaf_offline_downloaded', false);
    }

    if (!askedOffline && !alreadyDownloaded && mounted) {
      await prefs.setBool('mushaf_asked_offline_download', true);
      _showOfflineDownloadDialog();
    }
  }

  void _showOfflineDownloadDialog() {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(Icons.download_for_offline_rounded, color: _accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.mushafOfflineTitle,
                style: TextStyle(
                  fontSize: 17,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? ThalabTheme.darkTextPrimary
                      : ThalabTheme.darkSlate,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          l10n.mushafOfflineBody,
          style: TextStyle(
            height: 1.5,
            fontSize: 13.5,
            color: Theme.of(context).brightness == Brightness.dark
                ? ThalabTheme.darkTextPrimary
                : ThalabTheme.darkSlate,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.mushafOfflineLater,
              style: TextStyle(color: thalabMuted(context)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: ThalabTheme.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              widget.onDownloadAllRequested();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.mushafDownloadStartedBg)),
              );
            },
            child: Text(l10n.mushafDownloadNow),
          ),
        ],
      ),
    );
  }

  Future<void> _savePageVisit(int page, {int? surah, int? verse}) {
    // تقليب سريع: الكتابات بالتسلسل حتى لا تكتب صفحة قديمة فوق الأحدث.
    _recentWriteQueue = _recentWriteQueue.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('quran_last_page', page);
      await prefs.setBool('quran_is_khatmah_entry', widget.isKhatmahMode);
      final first = quran.getPageData(page).first;
      await _MushafStore.upsertRecent(
        prefs,
        _RecentActivity(
          page: page,
          surah: surah ?? first['surah'] as int,
          verse: verse ?? first['start'] as int,
          kind: widget.isKhatmahMode
              ? _MushafActivityKind.khatma
              : _MushafActivityKind.reading,
          planId: widget.khatmaPlanId,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
    return _recentWriteQueue;
  }

  Future<void> _toggleFavoriteSurah(int surah) async {
    Haptics.selectionClick();
    final favorites = _resolveFavoriteSurahs(_favSurahs);
    if (!favorites.remove(surah)) favorites.add(surah);
    final next = favorites.map((value) => '$value').toSet();
    setState(() => _favSurahs = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('quran_fav_surahs', next.toList()..sort());
  }

  Future<void> _toggleBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _currentPage.toString();
    setState(() {
      if (_bookmarks.contains(key)) {
        _bookmarks.remove(key);
      } else {
        _bookmarks.add(key);
      }
    });
    await prefs.setStringList('quran_bookmarks', _bookmarks.toList());
  }

  void _openJumpToPageDialog() {
    final l10n = AppLocalizations.of(context);
    final pageCtrl = TextEditingController(text: '$_currentPage');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.mushafJumpQuickTitle,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
          ),
        ),
        content: TextField(
          controller: pageCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: l10n.mushafJumpHint,
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.commonCancel,
              style: TextStyle(color: thalabMuted(context)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: ThalabTheme.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              final target = int.tryParse(pageCtrl.text.trim());
              if (target != null && target >= 1 && target <= 604) {
                Navigator.pop(ctx);
                _pageController.jumpToPage(target - 1);
              }
            },
            child: Text(l10n.mushafJumpAction),
          ),
        ],
      ),
    );
  }

  /// اختيار آية يعرض الشريط الداكن: نسخ ومشاركة وعلامة فقط.
  void _showVerseActionsSheet(int surahNum, int verseNum, String verseText) {
    Haptics.selectionClick();
    setState(() => _selectedVerse = (surahNum, verseNum, verseText));
    _savePageVisit(_currentPage, surah: surahNum, verse: verseNum);
  }

  Future<void> _toggleSelectedVerseBookmark() async {
    final selected = _selectedVerse;
    if (selected == null) return;
    final (surahNum, verseNum, _) = selected;
    final prefs = await SharedPreferences.getInstance();
    final saved = await _MushafStore.toggleVerseBookmark(
      prefs,
      surahNum,
      verseNum,
    );
    final marks = await _MushafStore.loadVerseMarks(prefs);
    if (!mounted) return;
    setState(() => _verseMarks = marks);
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved ? l10n.verseBookmarkSaved : l10n.verseBookmarkRemoved,
          ),
        ),
      );
  }

  void _openDisplaySettings() {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.mushafDisplaySettings,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: ThalabPalette.orange,
                    selectedForegroundColor: ThalabTheme.onAccent,
                  ),
                  segments: [
                    ButtonSegment<bool>(
                      value: true,
                      label: Text(
                        l10n.mushafModeImage,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      icon: const Icon(Icons.image_outlined),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      label: Text(
                        l10n.mushafModeUthmani,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      icon: const Icon(Icons.text_fields_rounded),
                    ),
                  ],
                  selected: {_isImageMushaf},
                  onSelectionChanged: (sel) async {
                    final v = sel.first;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('quran_is_image_mode', v);
                    setState(() => _isImageMushaf = v);
                    setModalState(() {});
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isImageMushaf
                    ? l10n.mushafModeImageDesc
                    : l10n.mushafModeUthmaniDesc,
                style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
              ),
              const SizedBox(height: 14),
              if (!_isImageMushaf) ...[
                Text(
                  l10n.mushafUthmaniFontSize(_fontSize.toInt()),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                Slider(
                  value: _fontSize,
                  min: 18,
                  max: 34,
                  activeColor: _accent,
                  onChanged: (val) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setDouble('quran_font_size', val);
                    setState(() => _fontSize = val);
                    setModalState(() {});
                  },
                ),
              ],
              Text(
                l10n.mushafPageAppearance,
                style: TextStyle(fontWeight: FontWeight.bold, color: textColor),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: ThalabPalette.orange,
                    selectedForegroundColor: ThalabTheme.onAccent,
                  ),
                  segments: [
                    ButtonSegment<String>(
                      value: 'auto',
                      label: Text(l10n.mushafAppearanceAuto),
                      icon: const Icon(Icons.brightness_auto_rounded),
                    ),
                    ButtonSegment<String>(
                      value: 'light',
                      label: Text(l10n.mushafAppearanceLight),
                      icon: const Icon(Icons.light_mode_rounded),
                    ),
                    ButtonSegment<String>(
                      value: 'dark',
                      label: Text(l10n.mushafAppearanceDark),
                      icon: const Icon(Icons.dark_mode_rounded),
                    ),
                  ],
                  selected: {_readerTheme},
                  onSelectionChanged: (sel) async {
                    final v = sel.first;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('quran_reader_theme', v);
                    setState(() => _readerTheme = v);
                    setModalState(() {});
                  },
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.mushafAppearanceAutoDesc,
                style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await _toggleBookmark();
                        setModalState(() {});
                      },
                      icon: Icon(
                        _bookmarks.contains('$_currentPage')
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: _accent,
                      ),
                      label: Text(l10n.mushafBookmarkTooltip),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final first = quran.getPageData(_currentPage).first;
                        Share.share(
                          l10n.mushafSharePageText(
                            quran.getSurahNameArabic(first['surah'] as int),
                            _currentPage,
                          ),
                        );
                      },
                      icon: Icon(Icons.share_rounded, color: _accent),
                      label: Text(l10n.mushafSharePageTooltip),
                    ),
                  ),
                ],
              ),
              if (!_offlineReady) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onDownloadAllRequested();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(l10n.mushafDownloadStartedOffline),
                        ),
                      );
                    },
                    icon: Icon(
                      Icons.download_for_offline_rounded,
                      color: _accent,
                    ),
                    label: Text(l10n.mushafDownloadAllPages),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openContents() {
    final l10n = AppLocalizations.of(context);
    var tab = 0;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _mushafBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.82,
          maxChildSize: 0.94,
          builder: (_, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.mushafReaderContents,
                        style: TextStyle(
                          color: _mushafInk(context),
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.commonClose,
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: _mushafTabBg(context),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    children: [
                      for (final (index, label) in [
                        (0, l10n.mushafSurahTab),
                        (1, l10n.mushafJuzTab),
                      ])
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: () => setSheetState(() => tab = index),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: tab == index
                                    ? _mushafCard(context)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: tab == index
                                      ? ThalabPalette.ember
                                      : _mushafMuted(context),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                  itemCount: tab == 0 ? 114 : 30,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (tab == 0) {
                      final surah = index + 1;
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
                        current:
                            quran.getSurahPages(surah).contains(_currentPage),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _pageController.jumpToPage(page - 1);
                        },
                      );
                    }
                    final juz = index + 1;
                    final verses = quran.getSurahAndVersesFromJuz(juz);
                    final firstSurah = verses.keys.first;
                    final page = quran.getPageNumber(
                      firstSurah,
                      verses[firstSurah]!.first,
                    );
                    return _QuranRow(
                      number: _uiDigits(context, juz),
                      title: _uiDigits(context, l10n.mushafJuzTitle(juz)),
                      amiriTitle: false,
                      meta: _uiDigits(context, l10n.mushafJuzStartPage(page)),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _pageController.jumpToPage(page - 1);
                      },
                    );
                  },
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
    final pageData = quran.getPageData(_currentPage);
    final firstSurah = pageData.first['surah'] as int;
    final firstVerse = pageData.first['start'] as int;
    final juzNumber = quran.getJuzNumber(firstSurah, firstVerse);
    final isFavorite = _resolveFavoriteSurahs(_favSurahs).contains(firstSurah);
    final paperBg = _isNight ? ThalabPalette.night : ThalabPalette.ivory;

    Widget pill(String text) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: _isNight ? ThalabPalette.nightCard : Colors.white,
          borderRadius: BorderRadius.circular(99),
          boxShadow: [
            BoxShadow(
              color: ThalabPalette.ember.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _isNight ? ThalabPalette.ivory : ThalabPalette.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: paperBg,
      appBar: _isChromeVisible
          ? AppBar(
              backgroundColor: paperBg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              centerTitle: false,
              toolbarHeight: 68,
              leadingWidth: 62,
              leading: Padding(
                padding: const EdgeInsetsDirectional.only(start: 14),
                child: _MushafCircleButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: l10n.commonBack,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
              titleSpacing: 2,
              title: Row(
                children: [
                  Flexible(
                    child: pill(
                      l10n.mushafSurahTitle(
                        quran.getSurahNameArabic(firstSurah),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  pill(l10n.mushafJuzOrdinal('$juzNumber')),
                ],
              ),
            )
          : null,
      body: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onDoubleTap: () =>
                setState(() => _isChromeVisible = !_isChromeVisible),
            child: PageView.builder(
              controller: _pageController,
              itemCount: 604,
              onPageChanged: (index) {
                final newPage = index + 1;
                // كل صفحة تبدأ بلا تكبير حتى لا تنتقل إزاحة صفحة
                // لأخرى وتفسد مطابقة الضغطة لمستطيلات الآيات.
                _pageTransform.value = Matrix4.identity();
                setState(() {
                  _currentPage = newPage;
                  _selectedVerse = null;
                });
                _savePageVisit(newPage);
              },
              itemBuilder: (context, index) {
                final pageNum = index + 1;
                return _isImageMushaf
                    ? _buildImageMushafPage(pageNum)
                    : _buildUthmaniTextPage(pageNum);
              },
            ),
          ),
          if (_selectedVerse != null)
            Positioned(
              left: 18,
              right: 18,
              bottom: _isChromeVisible ? 18 : 18,
              child: _buildVerseToolbar(l10n),
            ),
        ],
      ),
      bottomNavigationBar: _isChromeVisible
          ? Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _isNight ? ThalabPalette.nightCard : Colors.white,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: ThalabPalette.ember.withValues(alpha: 0.10),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  IconButton(
                    tooltip:
                        isFavorite ? l10n.mushafFavRemove : l10n.mushafFavAdd,
                    onPressed: () => _toggleFavoriteSurah(firstSurah),
                    icon: Icon(
                      isFavorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: isFavorite
                          ? ThalabPalette.orange
                          : (_isNight
                              ? ThalabPalette.ivory
                              : ThalabPalette.ink),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.mushafReaderContents,
                    onPressed: _openContents,
                    icon: Icon(
                      Icons.menu_rounded,
                      color: _isNight ? ThalabPalette.ivory : ThalabPalette.ink,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.mushafDisplaySettingsTooltip,
                    onPressed: _openDisplaySettings,
                    icon: Icon(
                      Icons.keyboard_arrow_up_rounded,
                      color: _isNight ? ThalabPalette.ivory : ThalabPalette.ink,
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _openJumpToPageDialog,
                    onLongPress: _toggleBookmark,
                    child: SizedBox(
                      width: 56,
                      height: ThalabTouch.min,
                      child: Center(
                        child: Text(
                          _uiDigits(context, _currentPage),
                          style: const TextStyle(
                            color: ThalabPalette.orange,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  Widget _toolbarAction(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool active = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: SizedBox(
        width: 76,
        height: 58,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 21,
              color: active ? ThalabPalette.peach : Colors.white,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: active ? ThalabPalette.peach : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// شريط الآية الداكن من الفيديو: نسخ ومشاركة وعلامة فقط.
  Widget _buildVerseToolbar(AppLocalizations l10n) {
    final (surahNum, verseNum, verseText) = _selectedVerse!;
    final plain =
        '﴿$verseText﴾\n— ${l10n.mushafVerseRef(quran.getSurahNameArabic(surahNum), verseNum)}';
    final bookmarked = _verseMarks['$surahNum:$verseNum']?.bookmarked ?? false;
    void toast(String message) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: ThalabMotion.effective(
        context,
        const Duration(milliseconds: 320),
      ),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - v)),
          child: child,
        ),
      ),
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(99),
        color: ThalabPalette.ink,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _toolbarAction(Icons.copy_rounded, l10n.verseToolbarCopy,
                  () async {
                await Clipboard.setData(ClipboardData(text: plain));
                toast(l10n.verseCopiedToast);
              }),
              _toolbarAction(Icons.share_rounded, l10n.verseToolbarShare,
                  () => Share.share(plain)),
              _toolbarAction(
                bookmarked
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                l10n.verseToolbarBookmark,
                _toggleSelectedVerseBookmark,
                active: bookmarked,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageMushafPage(int pageNum) {
    final l10n = AppLocalizations.of(context);
    final imageUrl = _mushafPageUrl(pageNum);
    final localFile = _docsPath.isNotEmpty
        ? File('$_docsPath/$kMushafPagesDirName/page_$pageNum.webp')
        : null;
    final hasLocalFile = localFile != null && localFile.existsSync();

    Widget imageWidget;
    if (hasLocalFile) {
      imageWidget = Image.file(localFile, fit: BoxFit.contain);
    } else {
      imageWidget = Image.network(
        imageUrl,
        key: ValueKey('mushaf-$pageNum-$_imgRetry'),
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Center(child: CircularProgressIndicator(color: _accent));
        },
        errorBuilder: (_, __, ___) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.wifi_off_rounded, size: 46, color: _accent),
                const SizedBox(height: 12),
                Text(
                  l10n.mushafPageImageError,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.6,
                    color: thalabMuted(context),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: ThalabTheme.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => setState(() => _imgRetry++),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l10n.commonRetry),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: ThalabTheme.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => setState(() => _isImageMushaf = false),
                  icon: const Icon(Icons.text_fields_rounded),
                  label: Text(l10n.mushafSwitchUthmaniNow),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // الصفحة المصوّرة بيضاء في الأصل: نلوّنها بألوان التطبيق في الوضعين.
    // فاتح: ضرب بلون خلفية التطبيق (الأبيض يصير كريمي). ليلي: خريطة لونية
    // تحوّل الورق الأبيض إلى خلفية التطبيق الداكنة والحبر إلى لون النص الفاتح.
    if (_isNight) {
      const bg = ThalabTheme.darkBackground;
      const fg = ThalabTheme.darkTextPrimary;
      double k(double bgC, double fgC) => bgC - fgC;
      imageWidget = ColorFiltered(
        colorFilter: ColorFilter.matrix(<double>[
          k(bg.r, fg.r),
          0,
          0,
          0,
          fg.r * 255.0,
          0,
          k(bg.g, fg.g),
          0,
          0,
          fg.g * 255.0,
          0,
          0,
          k(bg.b, fg.b),
          0,
          fg.b * 255.0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: imageWidget,
      );
    } else {
      const paper = ThalabTheme.creamBackground;
      imageWidget = ColorFiltered(
        colorFilter: ColorFilter.matrix(<double>[
          paper.r,
          0,
          0,
          0,
          0,
          0,
          paper.g,
          0,
          0,
          0,
          0,
          0,
          paper.b,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: imageWidget,
      );
    }

    final ImageProvider pageImageProvider;
    if (hasLocalFile) {
      pageImageProvider = FileImage(localFile);
    } else {
      pageImageProvider = NetworkImage(imageUrl);
    }
    _resolveImageAspect(pageNum, pageImageProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final pageSize = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          // ضغط الآية نفسها يفتح شريطها (نسخ/مشاركة/علامة فقط)
          // متى وُجدت إحداثيات موثقة للصفحة وأصابت الضغطة مستطيل
          // آية؛ غير ذلك — وهو الوضع الحالي لعدم وجود بيانات —
          // تفتح قائمة آيات الصفحة ليختار المستخدم بنفسه، بلا
          // تخمين قد ينسب الضغطة لآية خاطئة. الضغط المطوّل يفتح
          // القائمة دائمًا مخرجًا صريحًا حتى مع وجود الإحداثيات.
          onTapUp: (details) =>
              _onScannedPageTap(pageNum, details.localPosition, pageSize),
          onLongPress: () => _openPageVersePicker(pageNum),
          child: InteractiveViewer(
            transformationController: _pageTransform,
            minScale: 1.0,
            maxScale: 3.0,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: _isNight
                    ? ThalabTheme.darkBackground
                    : ThalabTheme.creamBackground,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color:
                        Colors.black.withValues(alpha: _isNight ? 0.25 : 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(child: imageWidget),
                    ..._selectedVerseHighlights(pageNum),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// نسبة أبعاد صورة الصفحة من مصدرها نفسه، مرة واحدة لكل صفحة.
  void _resolveImageAspect(int pageNum, ImageProvider provider) {
    if (_imageAspectByPage.containsKey(pageNum) ||
        !_aspectResolving.add(pageNum)) {
      return;
    }
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    void finish() {
      stream.removeListener(listener);
      _aspectResolving.remove(pageNum);
    }

    listener = ImageStreamListener(
      (info, _) {
        finish();
        if (info.image.height == 0) return;
        final aspect = info.image.width / info.image.height;
        if (!mounted || _imageAspectByPage[pageNum] == aspect) return;
        // قد يصل الإشعار أثناء البناء من ذاكرة الصور؛ أجّل التحديث.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _imageAspectByPage[pageNum] = aspect);
        });
      },
      onError: (_, __) => finish(),
    );
    stream.addListener(listener);
  }

  /// مطابقة ضغطة على الصفحة المصوّرة بمستطيلات الآيات إن وُجدت.
  /// [local] بإحداثيات الصفحة على الشاشة و[pageSize] حجمها الكلي
  /// شاملًا هامش الحاوية (14 أفقيًا و6 رأسيًا).
  void _onScannedPageTap(int pageNum, Offset local, Size pageSize) {
    final aspect = _imageAspectByPage[pageNum];
    if (_verseCoordinates.hasPage(pageNum) && aspect != null) {
      final inner = Size(pageSize.width - 28, pageSize.height - 12);
      final content =
          mushafImageContentRect(inner, aspect).shift(const Offset(14, 6));
      // عكس التكبير/الإزاحة الحاليين قبل المطابقة، فتصيب الضغطة
      // الآية نفسها مكبّرة كانت الصفحة أم لا.
      final point = mushafNormalizeTap(_pageTransform.toScene(local), content);
      final hit =
          point == null ? null : _verseCoordinates.verseAt(pageNum, point);
      if (hit != null) {
        _showVerseActionsSheet(
          hit.surah,
          hit.verse,
          quran.getVerse(hit.surah, hit.verse, verseEndSymbol: false),
        );
        return;
      }
    }
    // لا بيانات لهذه الصفحة، أو ضغطة خارج الصورة/بين المستطيلات:
    // قائمة آيات الصفحة هي البديل الصريح، لا أقرب آية تخمينًا.
    _openPageVersePicker(pageNum);
  }

  /// إبراز مستطيلات الآية المختارة فوق الصورة متى وُجدت بياناتها،
  /// داخل التكبير نفسه فيتحرك مع الصورة. بلا بيانات: لا شيء.
  List<Widget> _selectedVerseHighlights(int pageNum) {
    final selected = _selectedVerse;
    final aspect = _imageAspectByPage[pageNum];
    if (selected == null || aspect == null) return const [];
    final rects = _verseCoordinates.rectsFor(pageNum, selected.$1, selected.$2);
    if (rects.isEmpty) return const [];
    return [
      Positioned.fill(
        child: IgnorePointer(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final content = mushafImageContentRect(
                Size(constraints.maxWidth, constraints.maxHeight),
                aspect,
              );
              return Stack(
                children: [
                  for (final rect in rects)
                    Positioned.fromRect(
                      rect: Rect.fromLTRB(
                        content.left + rect.normalized.left * content.width,
                        content.top + rect.normalized.top * content.height,
                        content.left + rect.normalized.right * content.width,
                        content.top + rect.normalized.bottom * content.height,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ThalabPalette.orange.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ];
  }

  void _openPageVersePicker(int pageNum) {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    final segments = quran.getPageData(pageNum);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _mushafBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (_, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  Icon(Icons.touch_app_rounded, color: _accent),
                  const SizedBox(width: 8),
                  Text(
                    l10n.mushafPageVersesTitle(pageNum),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  for (final seg in segments) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        l10n.mushafSurahTitle(
                          quran.getSurahNameArabic(seg['surah'] as int),
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: _accent,
                        ),
                      ),
                    ),
                    for (int v = seg['start'] as int;
                        v <= (seg['end'] as int);
                        v++)
                      _pageVerseTile(seg['surah'] as int, v, ctx),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pageVerseTile(int surahNum, int verseNum, BuildContext sheetCtx) {
    final text = quran.getVerse(surahNum, verseNum, verseEndSymbol: false);
    final selected =
        _selectedVerse?.$1 == surahNum && _selectedVerse?.$2 == verseNum;
    return ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: ThalabPalette.orange.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: _accent.withValues(alpha: 0.12),
        child: Text(
          _verseDigits(context, verseNum),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: _accent,
          ),
        ),
      ),
      title: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.amiriQuran(fontSize: 17, height: 1.8),
      ),
      onTap: () {
        Navigator.pop(sheetCtx);
        _showVerseActionsSheet(surahNum, verseNum, text);
      },
    );
  }

  Widget _buildUthmaniTextPage(int pageNum) {
    final l10n = AppLocalizations.of(context);
    // معرّفات ضغط الآيات تتراكم مع تقليب الصفحات؛ تخلّص من القديم
    // دوريًا (صفحات لم تعد معروضة) حتى لا تتسرب.
    if (_verseRecognizers.length > 1200) {
      for (final r in _verseRecognizers) {
        r.dispose();
      }
      _verseRecognizers.clear();
    }
    final segments = quran.getPageData(pageNum);
    // ليلي: أبيض صريح لأن الحركات الرفيعة تختفي مع الرمادي الفاتح
    final textColor = _isNight ? Colors.white : ThalabTheme.darkSlate;
    final frameBg =
        _isNight ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: frameBg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: segments.map((seg) {
            final int surahNum = seg['surah'] as int;
            final int startVerse = seg['start'] as int;
            final int endVerse = seg['end'] as int;

            final List<InlineSpan> verseSpans = [];
            for (int v = startVerse; v <= endVerse; v++) {
              final verseText = quran.getVerse(
                surahNum,
                v,
                verseEndSymbol: false,
              );
              // ضغط الآية نفسها (أو رقمها) يفتح شريط النسخ/المشاركة.
              final recognizer = TapGestureRecognizer()
                ..onTap = () => _showVerseActionsSheet(surahNum, v, verseText);
              _verseRecognizers.add(recognizer);
              final selected =
                  _selectedVerse?.$1 == surahNum && _selectedVerse?.$2 == v;
              final verseStyle = GoogleFonts.amiriQuran(
                fontSize: _fontSize,
                height: 2.25,
                color: textColor,
                backgroundColor: selected
                    ? ThalabPalette.orange.withValues(alpha: 0.20)
                    : null,
              );
              verseSpans.add(TextSpan(
                text: '$verseText ',
                recognizer: recognizer,
                style: verseStyle,
              ));
              verseSpans.add(
                TextSpan(
                  text: ' ﴿${toArabicDigits(v)}﴾ ',
                  recognizer: recognizer,
                  style: GoogleFonts.amiri(
                    fontSize: _fontSize * 0.85,
                    fontWeight: FontWeight.bold,
                    color: _accent,
                  ),
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (startVerse == 1) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10, top: 4),
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          _accent.withValues(alpha: 0.16),
                          ThalabTheme.foxOrangeLight.withValues(alpha: 0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _accent.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          quran.getPlaceOfRevelation(surahNum) == 'Makkah'
                              ? l10n.mushafMakki
                              : l10n.mushafMadani,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          l10n.mushafSurahTitle(
                            quran.getSurahNameArabic(surahNum),
                          ),
                          style: GoogleFonts.amiri(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: _accent,
                          ),
                        ),
                        Text(
                          l10n.mushafSurahVerseCount(
                            quran.getVerseCount(surahNum),
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (surahNum != 1 && surahNum != 9)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        quran.basmala,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.amiriQuran(
                          fontSize: _fontSize * 0.95,
                          height: 1.9,
                          color: textColor,
                        ),
                      ),
                    ),
                ],
                RichText(
                  textAlign: TextAlign.justify,
                  textDirection: TextDirection.rtl,
                  text: TextSpan(children: verseSpans),
                ),
                const SizedBox(height: 10),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

// =========================================================================
// محرك البحث الذكي في القرآن الكريم
// =========================================================================
class _QuranSearchMatch {
  final String type; // 'surah' | 'verse'
  final int surahNum;
  final int verseNum; // صفر لنتائج السور
  final bool isMakki;
  final int verseCount;
  final String verseText; // نص الآية لنتائج الآيات، فارغ للسور
  final int page;

  const _QuranSearchMatch({
    required this.type,
    required this.surahNum,
    this.verseNum = 0,
    this.isMakki = false,
    this.verseCount = 0,
    this.verseText = '',
    required this.page,
  });

  /// اسم السورة يبقى عربيًا كما في المصحف؛ إطار العنوان فقط يُترجم.
  String titleFor(AppLocalizations l10n) => type == 'surah'
      ? l10n.mushafSurahTitle(quran.getSurahNameArabic(surahNum))
      : l10n.mushafVerseRef(quran.getSurahNameArabic(surahNum), verseNum);

  String subtitleFor(AppLocalizations l10n) => type == 'surah'
      ? l10n.mushafSurahMeta(
          isMakki ? l10n.mushafMakki : l10n.mushafMadani,
          verseCount,
        )
      : verseText;
}

const String _kRecentSearchesKey = 'quran_recent_searches';
const int _kVerseResultsCap = 60;

/// سور مقترحة بأرقامها؛ الاسم العربي يأتي من بيانات المصحف نفسها.
const List<int> _kPopularSurahs = [1, 18, 36, 55, 67, 112, 108];

/// تطبيع للبحث العربي: يتجاهل التشكيل وفروق الهمزات والتاء المربوطة.
String _normalizeArabicQuery(String input) {
  return input
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('\u0671', 'ا')
      .replaceAll('\u0672', 'ا')
      .replaceAll('\u0673', 'ا')
      .replaceAll('\u0675', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .trim();
}

Future<void> _rememberSearch(String q) async {
  final text = q.trim();
  if (text.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  final list = prefs.getStringList(_kRecentSearchesKey) ?? <String>[];
  list.remove(text);
  list.insert(0, text);
  if (list.length > 8) list.removeRange(8, list.length);
  await prefs.setStringList(_kRecentSearchesKey, list);
}

/// يُبنى في isolate مرة واحدة: فهرس مطبَّع لكل آية + مرجعها ورقم صفحتها.
/// كل عنصر نصّه المطبَّع ثم '\u0001' ثم النص الأصلي.
Map<String, dynamic> _buildQuranSearchCorpus(Object? _) {
  final surahNames = <String>[];
  final surahMeta = <String>[];
  for (var s = 1; s <= 114; s++) {
    final nameAr = quran.getSurahNameArabic(s);
    final isMakki = quran.getPlaceOfRevelation(s) == 'Makkah';
    surahNames.add(_normalizeArabicQuery(nameAr));
    surahMeta.add(
      '${isMakki ? 1 : 0}\u0001${quran.getVerseCount(s)}\u0001${quran.getSurahPages(s).first}\u0001$s',
    );
  }
  final verseEntry = <String>[];
  final verseRef = <String>[];
  final versePage = <int>[];
  for (var s = 1; s <= 114; s++) {
    final count = quran.getVerseCount(s);
    for (var v = 1; v <= count; v++) {
      final verse = quran.getVerse(s, v, verseEndSymbol: false);
      verseEntry.add('${_normalizeArabicQuery(verse)}\u0001$verse');
      verseRef.add('$s\u0001$v');
      versePage.add(quran.getPageNumber(s, v));
    }
  }
  return {
    'surahNames': surahNames,
    'surahMeta': surahMeta,
    'verseEntry': verseEntry,
    'verseRef': verseRef,
    'versePage': versePage,
  };
}

/// واجهة البحث: حالة فارغة مفيدة (أخيراً + اقتراحات + نصيحة)، ونتائج مفلترة ومقسّمة.
class _QuranSearchView extends StatefulWidget {
  final String query;
  final ValueChanged<_QuranSearchMatch> onPick;
  final ValueChanged<String> onUseQuery;

  const _QuranSearchView({
    required this.query,
    required this.onPick,
    required this.onUseQuery,
  });

  @override
  State<_QuranSearchView> createState() => _QuranSearchViewState();
}

class _QuranSearchViewState extends State<_QuranSearchView> {
  List<String> _recent = <String>[];

  String? _computedFor;
  List<_QuranSearchMatch> _surahMatches = <_QuranSearchMatch>[];
  List<_QuranSearchMatch> _verseMatches = <_QuranSearchMatch>[];
  bool _verseCapped = false;

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _recent = prefs.getStringList(_kRecentSearchesKey) ?? <String>[],
    );
  }

  Future<void> _clearRecent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kRecentSearchesKey);
    if (!mounted) return;
    setState(() => _recent = <String>[]);
  }

  /// البحث يعمل خارج خيط الواجهة: يُبنى فهرس مطبَّع لكل آية مرة واحدة في isolate
  /// ويُخزَّن، ثم كل بحث مسح سريع في الذاكرة. قبل ذلك كان المسح كاملاً (6236 آية)
  /// يجري داخل build على خيط الواجهة مع كل حرف يُكتب، فتتجمّد الشاشة.
  static Map<String, dynamic>? _corpus;
  static Future<Map<String, dynamic>>? _corpusFuture;

  Timer? _debounce;
  bool _searching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _scheduleSearch() {
    final q = widget.query;
    if (_computedFor == q) return;
    _computedFor = q;
    _debounce?.cancel();
    _surahMatches = <_QuranSearchMatch>[];
    _verseMatches = <_QuranSearchMatch>[];
    _verseCapped = false;
    final norm = _normalizeArabicQuery(q);
    if (norm.isEmpty) {
      _searching = false;
      return;
    }
    _searching = true;
    _debounce = Timer(
      const Duration(milliseconds: 220),
      () => _runSearch(norm, q),
    );
  }

  Future<void> _runSearch(String norm, String forQuery) async {
    try {
      _corpusFuture ??= compute(_buildQuranSearchCorpus, null);
      try {
        _corpus ??= await _corpusFuture!.timeout(const Duration(seconds: 5));
      } catch (_) {
        // isolate بطيء/عالق لا يعلّق البحث للأبد: نفس الفهرس يُبنى هنا
        // مرة واحدة ويُخزّن، والبحثات التالية من الذاكرة.
        _corpus ??= _buildQuranSearchCorpus(null);
      }
      if (!mounted || _computedFor != forQuery) return;
      final corpus = _corpus!;
      final names = corpus['surahNames'] as List;
      final metas = corpus['surahMeta'] as List;
      final entries = corpus['verseEntry'] as List;
      final refs = corpus['verseRef'] as List;
      final pages = corpus['versePage'] as List;

      final surahs = <_QuranSearchMatch>[];
      for (var i = 0; i < names.length; i++) {
        if ((names[i] as String).contains(norm)) {
          final meta = (metas[i] as String).split('\u0001');
          surahs.add(
            _QuranSearchMatch(
              type: 'surah',
              surahNum: int.tryParse(meta[3]) ?? i + 1,
              isMakki: meta[0] == '1',
              verseCount: int.tryParse(meta[1]) ?? 0,
              page: int.tryParse(meta[2]) ?? 1,
            ),
          );
        }
      }

      final verses = <_QuranSearchMatch>[];
      var capped = false;
      for (var i = 0; i < entries.length; i++) {
        final entry = entries[i] as String;
        if (entry.contains(norm)) {
          final sep = entry.indexOf('\u0001');
          final ref = (refs[i] as String).split('\u0001');
          verses.add(
            _QuranSearchMatch(
              type: 'verse',
              surahNum: int.tryParse(ref[0]) ?? 1,
              verseNum: int.tryParse(ref[1]) ?? 1,
              verseText: sep >= 0 ? entry.substring(sep + 1) : entry,
              page: pages[i] as int,
            ),
          );
          if (verses.length >= _kVerseResultsCap) {
            capped = true;
            break;
          }
        }
      }

      setState(() {
        _surahMatches = surahs;
        _verseMatches = verses;
        _verseCapped = capped;
        _searching = false;
      });
    } catch (e) {
      // لو تعذّر بناء الفهرس في isolate لأي سبب، نعود للمسح المتزامن حتى لا
      // تبقى الشاشة بلا نتائج أبداً.
      debugPrint('quran search isolate failed: $e');
      if (!mounted || _computedFor != forQuery) return;
      _ensureComputedSync(norm);
      setState(() => _searching = false);
    }
  }

  /// احتياطي متزامن (يُستخدم فقط لو فشل الـisolate).
  void _ensureComputedSync(String norm) {
    _surahMatches = <_QuranSearchMatch>[];
    _verseMatches = <_QuranSearchMatch>[];
    _verseCapped = false;
    for (int s = 1; s <= 114; s++) {
      final nameAr = quran.getSurahNameArabic(s);
      if (_normalizeArabicQuery(nameAr).contains(norm)) {
        final isMakki = quran.getPlaceOfRevelation(s) == 'Makkah';
        _surahMatches.add(
          _QuranSearchMatch(
            type: 'surah',
            surahNum: s,
            isMakki: isMakki,
            verseCount: quran.getVerseCount(s),
            page: quran.getSurahPages(s).first,
          ),
        );
      }
    }
    outer:
    for (int s = 1; s <= 114; s++) {
      final count = quran.getVerseCount(s);
      for (int v = 1; v <= count; v++) {
        final verse = quran.getVerse(s, v, verseEndSymbol: false);
        if (_normalizeArabicQuery(verse).contains(norm)) {
          _verseMatches.add(
            _QuranSearchMatch(
              type: 'verse',
              surahNum: s,
              verseNum: v,
              verseText: verse,
              page: quran.getPageNumber(s, v),
            ),
          );
          if (_verseMatches.length >= _kVerseResultsCap) {
            _verseCapped = true;
            break outer;
          }
        }
      }
    }
  }

  void _pick(_QuranSearchMatch match) {
    _rememberSearch(widget.query);
    widget.onPick(match);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.query.trim().isEmpty) return _buildIdle(context);
    _scheduleSearch();
    if (_searching) return _buildSearching(context);

    final total = _surahMatches.length + _verseMatches.length;
    return ColoredBox(
      color: _mushafBg(context),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          if (total == 0)
            _buildNoResults(context)
          else ...[
            Text(
              _uiDigits(
                context,
                _verseCapped
                    ? l10n.mushafSearchResultsCapped(total, _kVerseResultsCap)
                    : l10n.mushafSearchResultsCount(total),
              ),
              style: TextStyle(fontSize: 12, color: _mushafMuted(context)),
            ),
            const SizedBox(height: 12),
          ],
          for (final match in _surahMatches) ...[
            _QuranRow(
              number: _uiDigits(context, match.surahNum),
              title: quran.getSurahNameArabic(match.surahNum),
              amiriTitle: true,
              meta: _uiDigits(context, match.subtitleFor(l10n)),
              trailing: _uiDigits(context, l10n.mushafPageShort(match.page)),
              onTap: () => _pick(match),
            ),
            const SizedBox(height: 10),
          ],
          for (final match in _verseMatches) ...[
            _buildVerseResult(context, match),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildSearching(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      color: _mushafBg(context),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: ThalabPalette.orange),
            const SizedBox(height: 14),
            Text(
              l10n.mushafSearchSearching,
              style: TextStyle(fontSize: 13, color: _mushafMuted(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerseResult(BuildContext context, _QuranSearchMatch match) {
    final l10n = AppLocalizations.of(context);
    return _MushafCard(
      padding: const EdgeInsets.all(20),
      onTap: () => _pick(match),
      onLongPress: () async {
        await Clipboard.setData(ClipboardData(text: match.verseText));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.mushafVerseCopied)),
        );
      },
      child: Column(
        children: [
          Text(
            match.verseText,
            textAlign: TextAlign.center,
            style: GoogleFonts.amiriQuran(
              color: _mushafInk(context),
              fontSize: 23,
              height: 2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${quran.getSurahNameArabic(match.surahNum)} · ${_uiDigits(context, match.verseNum)}',
            textAlign: TextAlign.center,
            style: TextStyle(color: _mushafMuted(context), fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 32),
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
              Icons.search_off_rounded,
              color: ThalabPalette.orange,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.mushafSearchNoResults(widget.query.trim()),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _mushafInk(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.mushafSearchNoResultsHint,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: _mushafMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildIdle(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      color: _mushafBg(context),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          _MushafCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: _mushafPeach(context),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: ThalabPalette.orange,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.mushafSearchIdleTitle,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: _mushafInk(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.mushafSearchIdleSubtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: _mushafMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_recent.isNotEmpty) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Text(
                  l10n.mushafSearchRecent,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: _mushafInk(context),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _clearRecent,
                  child: Text(l10n.mushafSearchClear),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final query in _recent)
                  _chip(
                    context,
                    query,
                    Icons.history_rounded,
                    () => widget.onUseQuery(query),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          Text(
            l10n.mushafSearchSuggestedSurahs,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: _mushafInk(context),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final surah in _kPopularSurahs)
                _chip(
                  context,
                  l10n.mushafSurahTitle(quran.getSurahNameArabic(surah)),
                  Icons.auto_stories_rounded,
                  () => widget.onUseQuery(quran.getSurahNameArabic(surah)),
                ),
            ],
          ),
          const SizedBox(height: 22),
          _MushafCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: ThalabPalette.orange,
                  size: 21,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.mushafSearchTip,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.6,
                      color: _mushafMuted(context),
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

  Widget _chip(
    BuildContext context,
    String text,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Material(
      color: _mushafCard(context),
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: ThalabPalette.orange),
              const SizedBox(width: 6),
              Text(
                text,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: _mushafInk(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuranSmartSearchDelegate extends SearchDelegate<void> {
  final AppLocalizations l10n;
  final ValueChanged<_QuranSearchMatch> onSelectMatch;

  _QuranSmartSearchDelegate({
    required this.l10n,
    required this.onSelectMatch,
  });

  @override
  String get searchFieldLabel => l10n.mushafSearchFieldLabel;

  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      scaffoldBackgroundColor: _mushafBg(context),
      appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: _mushafBg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _mushafCard(context),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          tooltip: l10n.mushafSearchClear,
          icon: const Icon(
            Icons.clear_rounded,
            color: ThalabPalette.orange,
          ),
          onPressed: () => query = '',
        ),
      TextButton(
        onPressed: () => close(context, null),
        child: Text(l10n.commonCancel),
      ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      tooltip: l10n.commonBack,
      icon: Icon(
        Icons.arrow_back_rounded,
        color: _mushafInk(context),
      ),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _view(context);

  @override
  Widget buildSuggestions(BuildContext context) => _view(context);

  Widget _view(BuildContext context) {
    return _QuranSearchView(
      query: query,
      onUseQuery: (value) => query = value,
      onPick: (match) {
        close(context, null);
        onSelectMatch(match);
      },
    );
  }
}
