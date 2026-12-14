part of 'quran_screen.dart';

class QuranPageReaderScreen extends StatefulWidget {
  final int initialPage;
  final bool isKhatmahMode;
  final VoidCallback onDownloadAllRequested;

  const QuranPageReaderScreen({
    super.key,
    required this.initialPage,
    this.isKhatmahMode = false,
    required this.onDownloadAllRequested,
  });

  @override
  State<QuranPageReaderScreen> createState() => _QuranPageReaderScreenState();
}

class _QuranPageReaderScreenState extends State<QuranPageReaderScreen> {
  late PageController _pageController;
  late int _currentPage;
  late bool _isKhatmahMode;
  bool _isImageMushaf = true;
  double _fontSize = 23.0;

  /// مظهر صفحة المصحف: auto يتبع مظهر التطبيق، أو light / dark يدوياً.
  String _readerTheme = 'auto';
  bool get _isNight =>
      _readerTheme == 'dark' ||
      (_readerTheme == 'auto' &&
          Theme.of(context).brightness == Brightness.dark);
  Color get _accent =>
      _isNight ? const Color(0xFFB79CED) : const Color(0xFF4B2A85);
  bool _isChromeVisible = true;
  Set<String> _bookmarks = {};
  Set<String> _completedPages = {};
  Map<String, VerseMark> _verseMarks = {};
  final List<GestureRecognizer> _verseRecognizers = [];
  String _docsPath = '';
  (int, int, String)? _selectedVerse;
  final AudioPlayer _versePlayer = AudioPlayer();
  bool _versePlaying = false;
  bool _tajweedOn = false;
  final Map<String, List<TajweedSpan>> _tajweedCache = {};

  /// المصحف محمّل بالكامل: نُخفي زر التنزيل من الإعدادات
  bool _offlineReady = false;
  int _imgRetry = 0;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _isKhatmahMode = widget.isKhatmahMode;
    _pageController = PageController(initialPage: _currentPage - 1);
    _initReaderPrefs();
    _reloadVerseMarks();
  }

  @override
  void dispose() {
    for (final r in _verseRecognizers) {
      r.dispose();
    }
    _versePlayer.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _reloadVerseMarks() async {
    final marks = await VerseLibraryStore.load();
    if (mounted) setState(() => _verseMarks = marks);
  }

  Future<void> _initReaderPrefs() async {
    final dir = await getApplicationDocumentsDirectory();
    final prefs = await SharedPreferences.getInstance();
    final askedOffline =
        prefs.getBool('mushaf_asked_offline_download') ?? false;
    final alreadyDownloaded =
        prefs.getBool('mushaf_offline_downloaded') ?? false;

    if (!mounted) return;
    setState(() {
      _docsPath = dir.path;
      _isImageMushaf = prefs.getBool('quran_is_image_mode') ?? true;
      _fontSize = prefs.getDouble('quran_font_size') ?? 23.0;
      _tajweedOn = prefs.getBool('quran_tajweed_coloring') ?? false;
      _readerTheme = prefs.getString('quran_reader_theme') ??
          ((prefs.getBool('quran_night_paper') ?? false) ? 'dark' : 'auto');
      _isKhatmahMode = widget.isKhatmahMode;
      _offlineReady = alreadyDownloaded;
      _bookmarks = (prefs.getStringList('quran_bookmarks') ?? []).toSet();
      _completedPages =
          (prefs.getStringList('quran_completed_pages') ?? []).toSet();
    });

    // بعد تحديث مصدر الصور: احذف مجلد PNG القديم (كان من Quran.com) مرة واحدة.
    if (!(prefs.getBool('mushaf_legacy_png_cleared') ?? false)) {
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

  Future<void> _savePageVisit(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quran_last_page', page);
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

  /// إتمام الصفحة في الختمة: يسجّلها، ثم ينتقل تلقائياً للصفحة التالية.
  Future<void> _markPageAndAdvance() async {
    Haptics.mediumImpact();
    final prefs = await SharedPreferences.getInstance();
    final key = _currentPage.toString();
    if (!_completedPages.contains(key)) {
      final doneBefore = _completedPages.length;
      setState(() => _completedPages.add(key));
      await prefs.setStringList(
        'quran_completed_pages',
        _completedPages.toList(),
      );
      await prefs.setInt('khatmah_pages_read', _completedPages.length);
      // سجل ورد اليوم والسلسلة في خطة الختمة.
      await KhatmaPlanStore.recordPageDelta(
        prefs,
        delta: 1,
        donePagesBefore: doneBefore,
      );
    }
    if (_currentPage < 604 && _pageController.hasClients && mounted) {
      await _pageController.nextPage(
        duration:
            ThalabMotion.effective(context, const Duration(milliseconds: 420)),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// إلغاء الإتمام لهذه الصفحة (ضغطة مطولة فقط حتى لا يحصل بالخطأ).
  Future<void> _unmarkCurrentPage() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _currentPage.toString();
    if (!_completedPages.contains(key)) return;
    Haptics.lightImpact();
    setState(() => _completedPages.remove(key));
    await prefs.setStringList(
      'quran_completed_pages',
      _completedPages.toList(),
    );
    await prefs.setInt('khatmah_pages_read', _completedPages.length);
    await KhatmaPlanStore.recordPageDelta(
      prefs,
      delta: -1,
      donePagesBefore: _completedPages.length + 1,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).mushafPageUnmarked),
        ),
      );
    }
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

  /// ورقة واحدة: معاينة البطاقة + التخصيص + النسخ + المشاركة (بدل خطوتين منفصلتين).
  void _showVerseActionsSheet(int surahNum, int verseNum, String verseText) {
    Haptics.selectionClick();
    setState(() => _selectedVerse = (surahNum, verseNum, verseText));
  }

  void _openVerseSheet(int surahNum, int verseNum, String verseText) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VerseShareSheet(
        surahNum: surahNum,
        surahName: quran.getSurahNameArabic(surahNum),
        verseNum: verseNum,
        verseText: verseText,
        onMarksChanged: _reloadVerseMarks,
      ),
    );
  }

  Future<void> _toggleVerseListen(int surahNum, int verseNum) async {
    final l10n = AppLocalizations.of(context);
    try {
      if (_versePlaying) {
        await _versePlayer.pause();
        if (mounted) setState(() => _versePlaying = false);
        return;
      }
      final reciter = await loadSelectedReciter();
      await _versePlayer.setUrl(ayahAudioUrl(reciter, surahNum, verseNum));
      if (mounted) setState(() => _versePlaying = true);
      await _versePlayer.play();
      if (mounted) setState(() => _versePlaying = false);
    } catch (_) {
      if (mounted) {
        setState(() => _versePlaying = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.verseListenFailed)),
        );
      }
    }
  }

  void _openVerseContent(int surahNum, int verseNum, String verseText) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VerseContentSheet(
        surah: surahNum,
        verse: verseNum,
        verseText: verseText,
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
                    selectedBackgroundColor: _accent,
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
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.tajweedToggle),
                  subtitle: Text(l10n.tajweedSource,
                      style: const TextStyle(fontSize: 11.5)),
                  value: _tajweedOn,
                  onChanged: (v) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('quran_tajweed_coloring', v);
                    setState(() => _tajweedOn = v);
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
                    selectedBackgroundColor: _accent,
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pageData = quran.getPageData(_currentPage);
    final firstSurah = pageData.first['surah'] as int;
    final firstVerse = pageData.first['start'] as int;
    final juzNumber = quran.getJuzNumber(firstSurah, firstVerse);
    final isBookmarked = _bookmarks.contains(_currentPage.toString());
    final isCompleted = _completedPages.contains(_currentPage.toString());

    final Color paperBg =
        _isNight ? const Color(0xFF100C1E) : const Color(0xFFFBF6EC);
    final Color appBarTextColor =
        _isNight ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

    return Scaffold(
      backgroundColor: paperBg,
      appBar: _isChromeVisible
          ? AppBar(
              backgroundColor: paperBg,
              elevation: 0,
              title: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _openJumpToPageDialog,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.mushafSurahTitle(
                        quran.getSurahNameArabic(firstSurah),
                      ),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: appBarTextColor,
                      ),
                    ),
                    Text(
                      '${l10n.mushafJuzTitle} $juzNumber · ${((_currentPage - 1) ~/ 10) + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: appBarTextColor.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: 0,
                    end: (_completedPages.length / 604)
                        .clamp(0.0, 1.0)
                        .toDouble(),
                  ),
                  duration: ThalabMotion.effective(
                      context, const Duration(milliseconds: 700)),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 3,
                    backgroundColor: _accent.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(_accent),
                  ),
                ),
              ),
              iconTheme: IconThemeData(color: appBarTextColor),
              actions: [
                IconButton(
                  tooltip: l10n.mushafModeImage,
                  icon: Icon(
                      _isImageMushaf
                          ? Icons.text_fields_rounded
                          : Icons.image_outlined,
                      color: _accent),
                  onPressed: () async {
                    final v = !_isImageMushaf;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('quran_is_image_mode', v);
                    setState(() => _isImageMushaf = v);
                  },
                ),
                IconButton(
                  tooltip: l10n.mushafBookmarkTooltip,
                  icon: Icon(
                    isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: _accent,
                  ),
                  onPressed: _toggleBookmark,
                ),
                IconButton(
                  tooltip: l10n.mushafSharePageTooltip,
                  icon: Icon(Icons.share_rounded, color: _accent),
                  onPressed: () {
                    Share.share(
                      l10n.mushafSharePageText(
                        quran.getSurahNameArabic(firstSurah),
                        _currentPage,
                      ),
                    );
                  },
                ),
                IconButton(
                  tooltip: l10n.mushafDisplaySettingsTooltip,
                  icon: Icon(Icons.tune_rounded, color: _accent),
                  onPressed: _openDisplaySettings,
                ),
              ],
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
              left: 12,
              right: 12,
              bottom: 14,
              child: _buildVerseToolbar(l10n),
            ),
        ],
      ),
      bottomNavigationBar: _isChromeVisible
          ? Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: _isNight
                    ? ThalabTheme.darkCardSurface
                    : ThalabTheme.cardSurface,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: _accent.withValues(alpha: 0.18)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: _isKhatmahMode
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _openJumpToPageDialog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _isNight
                            ? ThalabTheme.darkBackground
                            : ThalabTheme.creamBackground,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _isNight
                              ? ThalabTheme.darkBorder
                              : ThalabTheme.softBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.mushafPageOf(_currentPage),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: appBarTextColor,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.unfold_more_rounded,
                            size: 16,
                            color: _accent,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_isKhatmahMode) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isCompleted ? const Color(0xFF1B8A5A) : _accent,
                          foregroundColor:
                              isCompleted ? Colors.white : ThalabTheme.onAccent,
                          minimumSize: const Size(0, ThalabTouch.min),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: _markPageAndAdvance,
                        onLongPress: _unmarkCurrentPage,
                        icon: AnimatedSwitcher(
                          duration: ThalabMotion.effective(
                              context, const Duration(milliseconds: 250)),
                          child: Icon(
                            isCompleted
                                ? Icons.check_circle_rounded
                                : Icons.task_alt_rounded,
                            key: ValueKey('icon_$isCompleted'),
                            size: 20,
                          ),
                        ),
                        label: AnimatedSwitcher(
                          duration: ThalabMotion.effective(
                              context, const Duration(milliseconds: 250)),
                          child: Text(
                            isCompleted
                                ? l10n.mushafPageReadDone
                                : l10n.mushafMarkPageComplete,
                            key: ValueKey('label_$isCompleted'),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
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
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        width: 52,
        height: 56,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 21,
              color: active ? const Color(0xFF4B2A85) : null,
            ),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(fontSize: 10.5)),
          ],
        ),
      ),
    );
  }

  /// شريط آية عائم بترتيب لقطة V6: نسخ/علامة/صورة/مشاركة/المزيد،
  /// ثم مجموعة استماع لافندر بزر تشغيل وصورة قارئ رمزية.
  /// الاستماع بثّ حقيقي من Islamic Network بالقارئ الافتراضي.
  Widget _buildVerseToolbar(AppLocalizations l10n) {
    final (surahNum, verseNum, verseText) = _selectedVerse!;
    final marked = _verseMarks['$surahNum:$verseNum']?.bookmarked ?? false;
    final plain =
        '﴿$verseText﴾\n— ${l10n.verseCardReference(quran.getSurahNameArabic(surahNum), '$verseNum')}';
    void toast(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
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
        elevation: 10,
        borderRadius: BorderRadius.circular(28),
        color: _isNight ? const Color(0xFF1B1530) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _toolbarAction(Icons.copy_rounded, l10n.verseToolbarCopy,
                  () async {
                await Clipboard.setData(ClipboardData(text: plain));
                toast(l10n.verseCopiedToast);
              }),
              _toolbarAction(
                marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                l10n.verseToolbarBookmark,
                () async {
                  await VerseLibraryStore.update(
                    surahNum,
                    verseNum,
                    (c) => c.copyWith(bookmarked: !c.bookmarked),
                  );
                  await _reloadVerseMarks();
                  toast(marked
                      ? l10n.verseBookmarkRemoved
                      : l10n.verseBookmarkAdded);
                },
                active: marked,
              ),
              _toolbarAction(Icons.image_outlined, l10n.verseToolbarImage,
                  () => _openVerseSheet(surahNum, verseNum, verseText)),
              _toolbarAction(Icons.share_rounded, l10n.verseToolbarShare,
                  () => Share.share(plain)),
              _toolbarAction(Icons.more_horiz_rounded, l10n.verseToolbarMore,
                  () => _openVerseContent(surahNum, verseNum, verseText)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3D7FA),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.verseToolbarListen,
                      onPressed: () => _toggleVerseListen(surahNum, verseNum),
                      icon: Icon(_versePlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                      color: Colors.white,
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFF6D4AC8),
                        minimumSize: const Size(44, 44),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const CircleAvatar(
                      radius: 17,
                      backgroundColor: Color(0xFF4B2A85),
                      child: Icon(
                        Icons.person_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.commonCancel,
                onPressed: () => setState(() => _selectedVerse = null),
                icon: const Icon(Icons.close_rounded, size: 18),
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

    return GestureDetector(
      // ضغط مطوّل على الصفحة المصوّرة: منتقي آيات الصفحة ثم ورقة
      // أفعال الآية نفسها (حفظ/تظليل/ملاحظة/نسخ/مشاركة).
      onLongPress: () => _openPageVersePicker(pageNum),
      child: InteractiveViewer(
        minScale: 1.0,
        maxScale: 3.0,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: _isNight
                ? ThalabTheme.darkBackground
                : ThalabTheme.creamBackground,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFC9A24B), width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _isNight ? 0.25 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Center(child: imageWidget),
          ),
        ),
      ),
    );
  }

  void _openPageVersePicker(int pageNum) {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    final segments = quran.getPageData(pageNum);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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
    final mark = _verseMarks['$surahNum:$verseNum'];
    final text = quran.getVerse(surahNum, verseNum, verseEndSymbol: false);
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor:
          mark?.highlighted == true ? _accent.withValues(alpha: 0.14) : null,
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
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mark?.bookmarked == true)
            Icon(Icons.bookmark_rounded, size: 18, color: _accent),
          if ((mark?.note ?? '').isNotEmpty)
            Icon(Icons.edit_note_rounded, size: 18, color: _accent),
        ],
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
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: _accent.withValues(alpha: 0.45),
            width: 1.6,
          ),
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
              final mark = _verseMarks['$surahNum:$v'];
              // ضغط الآية نفسها (أو رقمها) يفتح ورقة أفعالها؛ والتظليل
              // المحفوظ يظهر خلفيةً على نصها.
              final recognizer = TapGestureRecognizer()
                ..onTap = () => _showVerseActionsSheet(surahNum, v, verseText);
              _verseRecognizers.add(recognizer);
              final verseStyle = GoogleFonts.amiriQuran(
                fontSize: _fontSize,
                height: 2.25,
                color: textColor,
                backgroundColor: mark?.highlighted == true
                    ? _accent.withValues(alpha: 0.22)
                    : null,
              );
              if (_tajweedOn) {
                final key = '$surahNum:$v';
                final spans = _tajweedCache[key];
                if (spans == null) {
                  RafiqContentData.tajweedOf(surahNum, v).then((loaded) {
                    if (mounted) {
                      setState(() => _tajweedCache[key] = loaded);
                    }
                  });
                  verseSpans.add(TextSpan(
                    text: '$verseText ',
                    recognizer: recognizer,
                    style: verseStyle,
                  ));
                } else {
                  verseSpans.addAll(tajweedSpans(verseText, spans, verseStyle,
                      recognizer: recognizer));
                  verseSpans.add(TextSpan(
                      text: ' ', recognizer: recognizer, style: verseStyle));
                }
              } else {
                verseSpans.add(TextSpan(
                  text: '$verseText ',
                  recognizer: recognizer,
                  style: verseStyle,
                ));
              }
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
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int v = startVerse; v <= endVerse; v++)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ActionChip(
                            backgroundColor: const Color(0xFFE3D7FA),
                            side: BorderSide(
                              color: _accent.withValues(alpha: 0.25),
                            ),
                            label: Text(
                              l10n.mushafVerseChip(_verseDigits(context, v)),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                // الخام يهبط تحت AA نصًا صغيرًا
                                // (برتقالي 3.06:1)؛ المضبوط ≥4.5:1.
                                color: thalabColorOnSurface(
                                    _accent,
                                    Theme.of(context).brightness ==
                                        Brightness.dark,
                                    4.5),
                              ),
                            ),
                            onPressed: () {
                              final txt = quran.getVerse(
                                surahNum,
                                v,
                                verseEndSymbol: false,
                              );
                              _showVerseActionsSheet(surahNum, v, txt);
                            },
                          ),
                        ),
                    ],
                  ),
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
  final ValueChanged<int> onPick;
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
  int _filter = 0; // 0 الكل، 1 السور، 2 الآيات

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
      _corpus ??= await _corpusFuture!;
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

  void _pick(_QuranSearchMatch m) {
    _rememberSearch(widget.query);
    widget.onPick(m.page);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.query.trim().isEmpty) return _buildIdle(context);
    _scheduleSearch();
    if (_searching) return _buildSearching(context);

    final showSurahs = _filter != 2;
    final showVerses = _filter != 1;
    final surahs = showSurahs ? _surahMatches : <_QuranSearchMatch>[];
    final verses = showVerses ? _verseMatches : <_QuranSearchMatch>[];
    final total = _surahMatches.length + _verseMatches.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        _buildFilters(context),
        const SizedBox(height: 12),
        if (total == 0)
          _buildNoResults(context)
        else ...[
          Text(
            _verseCapped
                ? l10n.mushafSearchResultsCapped(total, _kVerseResultsCap)
                : l10n.mushafSearchResultsCount(total),
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
          ),
          const SizedBox(height: 10),
        ],
        if (surahs.isNotEmpty) ...[
          _sectionLabel(context, l10n.mushafSurahsLabel, surahs.length),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _borderOf(context)),
            ),
            child: Column(
              children: [
                for (int i = 0; i < surahs.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, indent: 70, color: _borderOf(context)),
                  _QuranRow(
                    number: '${i + 1}',
                    title: surahs[i].titleFor(l10n),
                    amiriTitle: true,
                    meta: surahs[i].subtitleFor(l10n),
                    trailing: l10n.mushafPageShort(surahs[i].page),
                    accent: ThalabTheme.foxOrange,
                    current: false,
                    textColor: _textOf(context),
                    mutedColor: thalabMuted(context),
                    onTap: () => _pick(surahs[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (verses.isNotEmpty) ...[
          _sectionLabel(context, l10n.mushafVersesLabel, verses.length),
          for (final m in verses) _buildVerseCard(context, m),
        ],
      ],
    );
  }

  Color _borderOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? ThalabTheme.darkBorder
          : ThalabTheme.softBorder;

  Color _textOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? ThalabTheme.darkTextPrimary
          : ThalabTheme.darkSlate;

  Widget _sectionLabel(BuildContext context, String text, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
      child: Row(
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: _textOf(context),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '($count)',
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildSearching(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text(
            l10n.mushafSearchSearching,
            style: TextStyle(fontSize: 13, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = [
      l10n.commonAll,
      l10n.mushafSurahsLabel,
      l10n.mushafVersesLabel,
    ];
    return Wrap(
      spacing: 8,
      children: [
        for (int i = 0; i < labels.length; i++)
          GestureDetector(
            onTap: () => setState(() => _filter = i),
            child: AnimatedContainer(
              duration: ThalabMotion.effective(
                  context, const Duration(milliseconds: 200)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: _filter == i
                    ? ThalabTheme.foxOrange
                    : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color:
                      _filter == i ? ThalabTheme.foxOrange : _borderOf(context),
                ),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _filter == i ? Colors.white : _textOf(context),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildVerseCard(BuildContext context, _QuranSearchMatch m) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _pick(m),
        onLongPress: () async {
          await Clipboard.setData(ClipboardData(text: m.verseText));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.mushafVerseCopied)));
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderOf(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      m.titleFor(l10n),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: ThalabTheme.foxOrange,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    l10n.mushafPageShort(m.page),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                m.verseText,
                style: GoogleFonts.amiri(
                  fontSize: 18,
                  height: 1.9,
                  color: _textOf(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.mushafSearchVerseHint,
                style: TextStyle(fontSize: 10, color: thalabMuted(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoResults(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          const FoxMascot(size: 80, mood: FoxMood.praying, showBadge: false),
          const SizedBox(height: 12),
          Text(
            l10n.mushafSearchNoResults(widget.query.trim()),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _textOf(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.mushafSearchNoResultsHint,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildIdle(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                ThalabTheme.foxOrange.withValues(alpha: 0.14),
                Theme.of(context).cardColor,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: ThalabTheme.foxOrange.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              const FoxMascot(
                size: 52,
                mood: FoxMood.praying,
                showBadge: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.mushafSearchIdleTitle,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: _textOf(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.mushafSearchIdleSubtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: thalabMuted(context),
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
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: _textOf(context),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _clearRecent,
                child: Text(
                  l10n.mushafSearchClear,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: thalabMuted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in _recent)
                _chip(
                  context,
                  q,
                  Icons.history_rounded,
                  () => widget.onUseQuery(q),
                ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        Text(
          l10n.mushafSearchSuggestedSurahs,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: _textOf(context),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _kPopularSurahs)
              _chip(
                context,
                l10n.mushafSurahTitle(quran.getSurahNameArabic(s)),
                Icons.auto_stories_rounded,
                () => widget.onUseQuery(quran.getSurahNameArabic(s)),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _borderOf(context)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                color: ThalabTheme.foxOrange,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.mushafSearchTip,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.6,
                    color: thalabMuted(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chip(
    BuildContext context,
    String text,
    IconData icon,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderOf(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: ThalabTheme.foxOrange),
            const SizedBox(width: 6),
            Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _textOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuranSmartSearchDelegate extends SearchDelegate<void> {
  final AppLocalizations l10n;
  final ValueChanged<int> onSelectPage;

  _QuranSmartSearchDelegate({required this.l10n, required this.onSelectPage});

  @override
  String get searchFieldLabel => l10n.mushafSearchFieldLabel;

  @override
  ThemeData appBarTheme(BuildContext context) {
    return Theme.of(context);
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          tooltip: l10n.mushafSearchClear,
          icon: Icon(Icons.clear_rounded, color: ThalabTheme.foxOrange),
          onPressed: () => query = '',
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      tooltip: l10n.commonBack,
      icon: const Icon(Icons.arrow_forward_rounded),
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
      onUseQuery: (q) => query = q,
      onPick: (page) {
        close(context, null);
        onSelectPage(page);
      },
    );
  }
}
