part of 'quran_screen.dart';

// قارئ المصحف بالمحاكاة المعتمدة: صفحة مصوّرة فقط برقيّها، شريط
// علوي صغير (سورة وتحتها الجزء، رقم صفحة هادئ قرب المنتصف، ثلاث
// نقط فيها «إعدادات المصحف» فقط)، وكبسولة «إتمام الصفحة» في وضع
// الختمة فقط. تحت الصفحة شريط أرقام آيات هادئ مسطح؛ ضغط الرقم
// يفتح كارت الآية نصية (نسخ/مشاركة/علامة) ومحرر كارت المشاركة.
// لا مصحف نصي للقراءة ولا بحث داخل الآيات ولا تظليل فوق الصورة.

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
  late final PageController _pageController;
  late int _currentPage;
  String _readerTheme = 'auto';
  bool _keepAwake = false;
  bool _showPageNumber = true;
  Set<String> _bookmarks = {};
  Map<String, _VerseMark> _verseMarks = {};
  String _docsPath = '';

  /// الصفحات المنزّلة محليًا، تُمسح مرة واحدة عند الفتح بدل
  /// existsSync متزامن على خيط الواجهة داخل بناء كل صفحة.
  Set<int> _localPages = const {};
  (int, int, String)? _selectedVerse;
  Future<void> _recentWriteQueue = Future<void>.value();
  bool _offlineReady = false;
  bool _completingPage = false;

  /// خطة الختمة الحالية في وضع الختمة، لمعرفة آخر صفحة في
  /// ورد اليوم؛ تُحدَّث بعد كل إتمام صفحة من نفس الشاشة.
  _KhatmaPlan? _khatmaPlan;

  bool get _isLastWardPage =>
      widget.isKhatmahMode &&
      (_khatmaPlan?.isLastWardPage(_currentPage) ?? false);
  int _imgRetry = 0;
  final TransformationController _pageTransform = TransformationController();

  bool get _isNight =>
      _readerTheme == 'dark' ||
      (_readerTheme == 'auto' &&
          Theme.of(context).brightness == Brightness.dark);
  Color get _accent =>
      _isNight ? const Color(0xFFFFB27A) : const Color(0xFFB83A18);

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, 604);
    _pageController = PageController(initialPage: _currentPage - 1);
    if (widget.focusSurah != null && widget.focusVerse != null) {
      _selectedVerse = (
        widget.focusSurah!,
        widget.focusVerse!,
        quran.getVerse(widget.focusSurah!, widget.focusVerse!,
            verseEndSymbol: false),
      );
    }
    _initReaderPrefs();
    if (_selectedVerse != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedVerse != null) {
          _openVerseSheet(_selectedVerse!.$1, _selectedVerse!.$2);
        }
      });
    }
  }

  @override
  void dispose() {
    unawaited(ScreenAwake.apply(false));
    _pageController.dispose();
    _pageTransform.dispose();
    super.dispose();
  }

  Future<void> _initReaderPrefs() async {
    Directory? dir;
    try {
      dir = await getApplicationDocumentsDirectory();
    } catch (e) {
      debugPrint('mushaf documents path: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    final askedOffline =
        prefs.getBool('mushaf_asked_offline_download') ?? false;
    final alreadyDownloaded =
        prefs.getBool('mushaf_offline_downloaded') ?? false;
    final khatmaPlan = widget.isKhatmahMode
        ? (await _MushafStore.loadKhatmas(prefs))
            .where((plan) => plan.id == widget.khatmaPlanId)
            .firstOrNull
        : null;
    if (!mounted) return;
    setState(() {
      _khatmaPlan = khatmaPlan;
      _docsPath = dir?.path ?? '';
      _readerTheme = prefs.getString('quran_reader_theme') ??
          ((prefs.getBool('quran_night_paper') ?? false) ? 'dark' : 'auto');
      _keepAwake = prefs.getBool('mushaf_keep_awake') ?? false;
      _showPageNumber = prefs.getBool('mushaf_show_page_number') ?? true;
      _offlineReady = alreadyDownloaded;
      _bookmarks = (prefs.getStringList('quran_bookmarks') ?? []).toSet();
    });
    if (_keepAwake) unawaited(ScreenAwake.apply(true));
    if (dir != null) unawaited(_scanLocalPages(dir.path));
    final verseMarks = await _MushafStore.loadVerseMarks(prefs);
    if (mounted) setState(() => _verseMarks = verseMarks);
    if (dir != null && !(prefs.getBool('mushaf_legacy_png_cleared') ?? false)) {
      final legacy = Directory('${dir.path}/mushaf_pages');
      try {
        if (await legacy.exists()) await legacy.delete(recursive: true);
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

  Future<void> _scanLocalPages(String docsPath) async {
    final pages = <int>{};
    try {
      final dir = Directory('$docsPath/$kMushafPagesDirName');
      if (await dir.exists()) {
        await for (final entry in dir.list()) {
          final name = entry.path.split('/').last;
          final match = RegExp(r'^page_(\d+)\.webp$').firstMatch(name);
          if (match != null) pages.add(int.parse(match.group(1)!));
        }
      }
    } catch (e) {
      debugPrint('mushaf local pages scan: $e');
    }
    if (mounted && pages.isNotEmpty) {
      setState(() => _localPages = pages);
    }
  }

  void _showOfflineDownloadDialog() {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(Icons.download_for_offline_rounded, color: _accent),
            const SizedBox(width: 8),
            Expanded(
                child: Text(l10n.mushafOfflineTitle,
                    style: const TextStyle(fontSize: 17))),
          ],
        ),
        content: Text(l10n.mushafOfflineBody,
            style: const TextStyle(height: 1.5, fontSize: 13.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.mushafOfflineLater),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: ThalabTheme.onAccent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              widget.onDownloadAllRequested();
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.mushafDownloadStartedBg)));
            },
            child: Text(l10n.mushafDownloadNow),
          ),
        ],
      ),
    );
  }

  Future<void> _savePageVisit(int page, {int? surah, int? verse}) {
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

  /// ضغط رقم الصفحة يفتح كارتًا هادئًا لكتابة رقم صفحة
  /// والانتقال إليها (١–٦٠٤)؛ التحقق داخل الكارت نفسه.
  Future<void> _openGoToPage() async {
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _GoToPageDialog(
        initialPage: _currentPage,
        isNight: _isNight,
      ),
    );
    if (target == null || !mounted || target == _currentPage) return;
    Haptics.selectionClick();
    _pageController.jumpToPage(target - 1);
  }

  /// إتمام الصفحة في وضع الختمة: تُعلَّم منجزة في الخطة فعلًا،
  /// وإذا اكتمل بها ورد اليوم يُسجَّل تاريخه، ثم تنتقل للتالية.
  Future<void> _completePage() async {
    if (_completingPage) return;
    _completingPage = true;
    try {
      await _completePageInner();
    } finally {
      _completingPage = false;
    }
  }

  Future<void> _completePageInner() async {
    final l10n = AppLocalizations.of(context);
    final page = _currentPage;
    var wardDone = false;
    if (widget.isKhatmahMode) {
      final prefs = await SharedPreferences.getInstance();
      final plans = await _MushafStore.loadKhatmas(prefs);
      // الخطة المحددة فقط: خطة محذوفة لا تُحتسب صفحتها لخطة أخرى.
      final planIndex =
          plans.indexWhere((plan) => plan.id == widget.khatmaPlanId);
      if (planIndex >= 0) {
        final plan = plans[planIndex];
        final completed = {...plan.completedPages, page};
        // الورد يكتمل فقط بإتمام آخر صفحة باقية من قطعته
        // الثابتة؛ nextWardPages تتدحرج فلا تصلح لهذا الحكم.
        wardDone = plan.completesWardWith(page);
        final now = DateTime.now();
        final today =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final updated = plan.copyWith(
          completedPages: completed,
          completedWards: plan.completedWards + (wardDone ? 1 : 0),
          lastCompletedDate: wardDone ? today : plan.lastCompletedDate,
          wardDates: wardDone && !plan.wardDates.contains(today)
              ? [...plan.wardDates, today]
              : plan.wardDates,
        );
        final next = [...plans];
        next[planIndex] = updated;
        await _MushafStore.saveKhatmas(prefs, next, activeId: updated.id);
        if (mounted) setState(() => _khatmaPlan = updated);
      }
    }
    if (!mounted) return;
    Haptics.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(_uiDigits(
          context,
          wardDone
              ? l10n.mushafWardCompletedToast
              : l10n.mushafPageCompleted(page),
        )),
        duration: const Duration(seconds: 2),
      ));
    if (page < 604) {
      await _pageController.nextPage(
        duration:
            ThalabMotion.effective(context, const Duration(milliseconds: 320)),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<bool> _toggleVerseBookmark(int surah, int verse) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await _MushafStore.toggleVerseBookmark(prefs, surah, verse);
    final marks = await _MushafStore.loadVerseMarks(prefs);
    if (mounted) setState(() => _verseMarks = marks);
    return saved;
  }

  /// بطاقة الآية مضغوطة على قد المحتوى: مقبض سحب، سطر مرجع
  /// واحد، نص الآية في المنتصف، وصف أزرار واحد (نسخ / تحرير
  /// للمشاركة / علامة). بلا طول مهدور؛ الآية الطويلة تُمرَّر
  /// داخل حدّ أقصى بدل ما تمدّ الورقة على الشاشة كلها.
  void _openVerseSheet(int surahNum, int verseNum) {
    final l10n = AppLocalizations.of(context);
    final verseText = quran.getVerse(surahNum, verseNum, verseEndSymbol: false);
    Haptics.selectionClick();
    setState(() => _selectedVerse = (surahNum, verseNum, verseText));
    _savePageVisit(_currentPage, surah: surahNum, verse: verseNum);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final bookmarked =
              _verseMarks['$surahNum:$verseNum']?.bookmarked ?? false;
          final plain =
              '﴿$verseText﴾\n— ${l10n.mushafVerseRef(quran.getSurahNameArabic(surahNum), verseNum)}';
          // زر بسطر واحد لا ينكسر أبدًا («تحرير للمشاركة» كاملة).
          Widget actionLabel(String text) => FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, maxLines: 1, softWrap: false),
              );
          return SafeArea(
            child: Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: _isNight
                    ? ThalabPalette.nightCard
                    : const Color(0xFFFFFDF8),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                    color: _isNight
                        ? ThalabPalette.nightSoft
                        : const Color(0xFFECDFC6)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _mushafMuted(context).withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 48),
                        child: Text(
                          _uiDigits(
                            context,
                            l10n.mushafVerseRef(
                                quran.getSurahNameArabic(surahNum), verseNum),
                          ),
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _mushafInk(context),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        end: 0,
                        // أيقونة صغيرة هادئة كما في التصميم المضغوط،
                        // لكن هدف اللمس كامل ٤٨ وبتسمية إغلاق لقارئ
                        // الشاشة (tooltip) — لا compact يُصغّره.
                        child: IconButton(
                          tooltip: l10n.commonClose,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: ThalabTouch.min,
                            minHeight: ThalabTouch.min,
                          ),
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded, size: 19),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: _isNight
                            ? const [Color(0xFF2A2118), Color(0xFF211A12)]
                            : const [Color(0xFFFFF8E7), Color(0xFFFDF1D7)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: _isNight
                              ? ThalabPalette.nightSoft
                              : const Color(0xFFECD9AC)),
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.42,
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          verseText,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.amiriQuran(
                            color: _mushafInk(context),
                            fontSize: 24,
                            height: 1.9,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 10,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: plain));
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(
                                  content: Text(l10n.verseCopiedToast)));
                          },
                          icon: const Icon(Icons.copy_rounded, size: 17),
                          label: actionLabel(l10n.verseToolbarCopy),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 14,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: ThalabPalette.orange,
                            foregroundColor: ThalabTheme.onAccent,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _openShareEditor(surahNum, verseNum, verseText);
                          },
                          icon: const Icon(Icons.share_rounded, size: 17),
                          label: actionLabel(l10n.verseToolbarShare),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 10,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: () async {
                            final saved =
                                await _toggleVerseBookmark(surahNum, verseNum);
                            setSheetState(() {});
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(
                                content: Text(saved
                                    ? l10n.verseBookmarkSaved
                                    : l10n.verseBookmarkRemoved),
                              ));
                          },
                          icon: Icon(
                            bookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            size: 17,
                            color: bookmarked ? ThalabPalette.orange : null,
                          ),
                          label: actionLabel(l10n.verseToolbarBookmark),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openShareEditor(int surahNum, int verseNum, String verseText) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _mushafBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _VerseShareEditor(
        surahNum: surahNum,
        verseNum: verseNum,
        verseText: verseText,
      ),
    );
  }

  void _openSettings() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _mushafCard(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.mushafSettingsTitle,
                  style: TextStyle(
                    color: _mushafInk(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.mushafApprovedTitle,
                  style: TextStyle(
                    color: _mushafMuted(context),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _mushafTabBg(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.menu_book_rounded,
                              color: ThalabPalette.orange, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            l10n.mushafScannedOnlyTitle,
                            style: TextStyle(
                              color: _mushafInk(context),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.mushafScannedOnlyBody,
                        style: TextStyle(
                          color: _mushafMuted(context),
                          fontSize: 12.5,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.mushafPageAppearance,
                  style: TextStyle(
                    color: _mushafInk(context),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: ThalabPalette.orange,
                    selectedForegroundColor: ThalabTheme.onAccent,
                  ),
                  segments: [
                    ButtonSegment(
                      value: 'auto',
                      label: Text(l10n.mushafAppearanceAuto),
                      icon: const Icon(Icons.brightness_auto_rounded),
                    ),
                    ButtonSegment(
                      value: 'light',
                      label: Text(l10n.mushafAppearanceLight),
                      icon: const Icon(Icons.light_mode_rounded),
                    ),
                    ButtonSegment(
                      value: 'dark',
                      label: Text(l10n.mushafAppearanceDark),
                      icon: const Icon(Icons.dark_mode_rounded),
                    ),
                  ],
                  selected: {_readerTheme},
                  onSelectionChanged: (sel) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('quran_reader_theme', sel.first);
                    setState(() => _readerTheme = sel.first);
                    setModalState(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.mushafKeepAwake),
                  value: _keepAwake,
                  activeThumbColor: ThalabPalette.orange,
                  onChanged: (value) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('mushaf_keep_awake', value);
                    setState(() => _keepAwake = value);
                    setModalState(() {});
                    unawaited(ScreenAwake.apply(value));
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.mushafShowPageNumber),
                  value: _showPageNumber,
                  activeThumbColor: ThalabPalette.orange,
                  onChanged: (value) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('mushaf_show_page_number', value);
                    setState(() => _showPageNumber = value);
                    setModalState(() {});
                  },
                ),
                const SizedBox(height: 6),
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
                          Share.share(l10n.mushafSharePageText(
                            quran.getSurahNameArabic(first['surah'] as int),
                            _currentPage,
                          ));
                        },
                        icon: Icon(Icons.share_rounded, color: _accent),
                        label: Text(l10n.mushafSharePageTooltip),
                      ),
                    ),
                  ],
                ),
                if (!_offlineReady) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onDownloadAllRequested();
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(l10n.mushafDownloadStartedOffline)));
                    },
                    icon: Icon(Icons.download_for_offline_rounded,
                        color: _accent),
                    label: Text(l10n.mushafDownloadAllPages),
                  ),
                ],
              ],
            ),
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
    final paperBg = _isNight ? ThalabPalette.night : ThalabPalette.ivory;

    return Scaffold(
      backgroundColor: paperBg,
      body: SafeArea(
        child: Column(
          children: [
            // الشريط العلوي الصغير بالمحاكاة: سورة يمينًا وتحتها
            // الجزء، رقم صفحة هادئ صغير قرب المنتصف، ثلاث نقط
            // شمالًا فيها إعدادات المصحف فقط. لا حزب ولا لوجو.
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.mushafSurahTitle(
                            quran.getSurahNameArabic(firstSurah)),
                        style: TextStyle(
                          color: _mushafInk(context),
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        l10n.mushafJuzOrdinal('$juzNumber'),
                        style: TextStyle(
                          color: _mushafMuted(context),
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.isKhatmahMode) ...[
                            // آخر صفحة في ورد اليوم: «إتمام الورد»
                            // بدل «إتمام الصفحة»؛ قبلها تبقى صفحة.
                            Semantics(
                              button: true,
                              label: _isLastWardPage
                                  ? l10n.mushafCompleteWard
                                  : l10n.mushafCompletePage,
                              child: ExcludeSemantics(
                                child: Material(
                                  color: _isNight
                                      ? ThalabPalette.nightSoft
                                      : const Color(0xFFE8F3DF),
                                  borderRadius: BorderRadius.circular(99),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(99),
                                    onTap: _completePage,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                      child: Text(
                                        _isLastWardPage
                                            ? l10n.mushafCompleteWard
                                            : l10n.mushafCompletePage,
                                        style: TextStyle(
                                          color: _isNight
                                              ? const Color(0xFFB7D9A8)
                                              : const Color(0xFF3F6B34),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                          ],
                          if (_showPageNumber)
                            // رقم الصفحة نفسه زر هادئ بلا صندوق:
                            // ضغطه يفتح كارت الانتقال لصفحة،
                            // وهدف لمسه كامل داخل الشريط الحالي.
                            Tooltip(
                              message: l10n.mushafGoToPageTitle,
                              child: Semantics(
                                button: true,
                                label:
                                    '${l10n.mushafGoToPageTitle}: ${_uiDigits(context, l10n.mushafPageShort(_currentPage))}',
                                child: ExcludeSemantics(
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(99),
                                      onTap: _openGoToPage,
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: ThalabTouch.min,
                                          minHeight: ThalabTouch.min,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8),
                                          child: Center(
                                            widthFactor: 1,
                                            child: Text(
                                              _uiDigits(
                                                  context,
                                                  l10n.mushafPageShort(
                                                      _currentPage)),
                                              style: TextStyle(
                                                color: _mushafMuted(context),
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: l10n.mushafSettingsTitle,
                    icon: Icon(Icons.more_vert_rounded,
                        color: _mushafInk(context)),
                    onSelected: (_) => _openSettings(),
                    itemBuilder: (_) => [
                      PopupMenuItem<String>(
                        value: 'settings',
                        child: Row(
                          children: [
                            const Icon(Icons.settings_rounded, size: 19),
                            const SizedBox(width: 9),
                            Text(l10n.mushafSettingsTitle),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: 604,
                onPageChanged: (index) {
                  _pageTransform.value = Matrix4.identity();
                  setState(() {
                    _currentPage = index + 1;
                    _selectedVerse = null;
                  });
                  _savePageVisit(index + 1);
                },
                itemBuilder: (_, index) => _buildImageMushafPage(index + 1),
              ),
            ),
            _buildVerseStrip(pageData),
          ],
        ),
      ),
    );
  }

  /// شريط أرقام آيات الصفحة: دوائر ٣٨ مسطحة بحدود رفيعة، بلا
  /// تدرج ولا ظل ولا إشعاع؛ المختار خلفيته عاجية هادئة فقط.
  Widget _buildVerseStrip(List<dynamic> pageData) {
    final l10n = AppLocalizations.of(context);
    final items = <(int, int)>[
      for (final seg in pageData)
        for (var v = seg['start'] as int; v <= (seg['end'] as int); v++)
          (seg['surah'] as int, v),
    ];
    return Container(
      decoration: BoxDecoration(
        color: _isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
        border: Border(
          top: BorderSide(
            color: _isNight ? ThalabPalette.nightSoft : const Color(0xFFEEE5D3),
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.mushafPageVersesStrip,
                style: TextStyle(
                  color: _mushafMuted(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                l10n.mushafTapVerseNumber,
                style: TextStyle(
                  color: _mushafMuted(context).withValues(alpha: 0.75),
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: ThalabTouch.min,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 4),
              itemBuilder: (context, index) {
                final (surahNum, verseNum) = items[index];
                final selected = _selectedVerse?.$1 == surahNum &&
                    _selectedVerse?.$2 == verseNum;
                return Semantics(
                  button: true,
                  label:
                      _uiDigits(context, l10n.mushafVerseNumberTitle(verseNum)),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _openVerseSheet(surahNum, verseNum),
                    child: SizedBox(
                      width: ThalabTouch.min,
                      height: ThalabTouch.min,
                      child: Center(
                        child: Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected
                                ? (_isNight
                                    ? ThalabPalette.nightSoft
                                    : const Color(0xFFFFF3DC))
                                : Colors.transparent,
                            border: Border.all(
                              color: _isNight
                                  ? ThalabPalette.nightSoft
                                  : const Color(0xFFE3D5B8),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            _verseDigits(context, verseNum),
                            style: TextStyle(
                              color: _mushafInk(context),
                              fontSize: 13,
                              fontWeight:
                                  selected ? FontWeight.w900 : FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageMushafPage(int pageNum) {
    final l10n = AppLocalizations.of(context);
    final imageUrl = _mushafPageUrl(pageNum);
    final localFile = _docsPath.isNotEmpty && _localPages.contains(pageNum)
        ? File('$_docsPath/$kMushafPagesDirName/page_$pageNum.webp')
        : null;
    final hasLocalFile = localFile != null;
    // فكّ الصورة بعرض الشاشة الفعلي لا بكامل دقتها: PageView
    // يبني الجارتين أيضًا، فالذاكرة ووقت الفكّ يتضاعفان ثلاثًا.
    final cacheWidth = (MediaQuery.sizeOf(context).width *
            MediaQuery.devicePixelRatioOf(context))
        .ceil();

    Widget imageWidget;
    // صورة ممسوحة لا نص فيها لقارئ الشاشة: تسمية الصفحة على
    // الأقل، وآياتها تُقرأ من شريط أرقام الآيات أسفلها.
    final pageLabel = l10n.mushafPageOf(pageNum);
    if (hasLocalFile) {
      imageWidget = Image.file(
        localFile,
        cacheWidth: cacheWidth,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: pageLabel,
      );
    } else {
      imageWidget = Image.network(
        imageUrl,
        key: ValueKey('mushaf-$pageNum-$_imgRetry'),
        cacheWidth: cacheWidth,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: pageLabel,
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
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => setState(() => _imgRetry++),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l10n.commonRetry),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onDownloadAllRequested();
                  },
                  icon: const Icon(Icons.download_for_offline_rounded),
                  label: Text(l10n.mushafDownloadAllPages),
                ),
              ],
            ),
          ),
        ),
      );
    }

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

    // الصفحة مكبّرة تملأ المساحة بين الشريط العلوي وشريط الآيات:
    // هامش جانبي هادئ ١٠ فقط، بلا فجوات علوية/سفلية وبلا صندوق
    // أو ظل يرسم فراغًا حولها. contain بلا قصّ أي حرف، وخلفية
    // الورق نفس لون الشاشة فلا تظهر حدود.
    return RepaintBoundary(
      child: InteractiveViewer(
        transformationController: _pageTransform,
        minScale: 1.0,
        maxScale: 3.0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: SizedBox.expand(child: imageWidget),
        ),
      ),
    );
  }
}

/// كارت الانتقال لصفحة: رقم من ١ إلى ٦٠٤ بأرقام عربية أو
/// غربية؛ خارج النطاق يبقى الكارت مفتوحًا مع تنبيه واضح.
/// يملك متحكم النص ويحرّره معه بعد انتهاء حركة الإغلاق.
class _GoToPageDialog extends StatefulWidget {
  final int initialPage;
  final bool isNight;

  const _GoToPageDialog({required this.initialPage, required this.isNight});

  @override
  State<_GoToPageDialog> createState() => _GoToPageDialogState();
}

class _GoToPageDialogState extends State<_GoToPageDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.text.isEmpty) {
      _controller.text = _uiDigits(context, widget.initialPage);
      _controller.selection =
          TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _parsePage(String raw) {
    const eastern = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final western = raw.trim().split('').map((char) {
      final easternIndex = eastern.indexOf(char);
      if (easternIndex >= 0) return '$easternIndex';
      final persianIndex = persian.indexOf(char);
      if (persianIndex >= 0) return '$persianIndex';
      return char;
    }).join();
    final page = int.tryParse(western);
    return (page != null && page >= 1 && page <= 604) ? page : null;
  }

  void _submit() {
    final page = _parsePage(_controller.text);
    if (page == null) {
      setState(() => _error = AppLocalizations.of(context).mushafGoToPageError);
    } else {
      Navigator.pop(context, page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor:
          widget.isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        l10n.mushafGoToPageTitle,
        style: TextStyle(
          color: _mushafInk(context),
          fontSize: 17,
          fontWeight: FontWeight.w900,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.mushafGoToPageHint,
            style: TextStyle(
              color: _mushafMuted(context),
              fontSize: 13,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.go,
            maxLength: 3,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9\u0660-\u0669\u06F0-\u06F9]')),
            ],
            style: TextStyle(
              color: _mushafInk(context),
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
            decoration: InputDecoration(
              labelText: l10n.mushafGoToPageLabel,
              errorText: _error,
              counterText: '',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide:
                    const BorderSide(color: ThalabPalette.orange, width: 1.6),
              ),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.orange,
            foregroundColor: ThalabTheme.onAccent,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _submit,
          child: Text(l10n.mushafGoToPageAction),
        ),
      ],
    );
  }
}

/// محرر كارت مشاركة الآية بالمحاكاة: معاينة حية مؤطرة، ٦ قوالب
/// مسماة، ٤ مقاسات، حجم خط وتباعد وحشوة ومحاذاة، إطار ذهبي
/// وزخرفة وميدالية رقم الآية، إظهار المرجع واسم التطبيق، مشاركة
/// أو حفظ كصورة PNG فعلية، وإعادة ضبط.
class _VerseShareEditor extends StatefulWidget {
  final int surahNum;
  final int verseNum;
  final String verseText;

  const _VerseShareEditor({
    required this.surahNum,
    required this.verseNum,
    required this.verseText,
  });

  @override
  State<_VerseShareEditor> createState() => _VerseShareEditorState();
}

class _VerseShareEditorState extends State<_VerseShareEditor> {
  final GlobalKey _cardKey = GlobalKey();
  int _template = 0;
  int _size = 0;
  double _fontSize = 25;
  double _lineHeight = 2.0;
  double _padding = 24;
  int _align = 0; // 0 center, 1 start, 2 justify
  bool _frame = true;
  bool _ornament = true;
  bool _medallion = true;
  bool _showRef = true;
  bool _showApp = true;
  bool _busy = false;

  static const _ratios = [1.0, 4 / 5, 9 / 16, 16 / 9];

  // (background gradient, ink, accent)
  static const _templates = <(List<Color>, Color, Color)>[
    (
      [Color(0xFFFFF8E7), Color(0xFFF7E7C3)],
      Color(0xFF2B2118),
      Color(0xFFA07C3F)
    ),
    (
      [Color(0xFFEAF3E2), Color(0xFFD7E8C8)],
      Color(0xFF24351F),
      Color(0xFF5F7D4A)
    ),
    (
      [Color(0xFF1B1530), Color(0xFF2A1F4D)],
      Color(0xFFF7EEE5),
      Color(0xFFC9A24B)
    ),
    (
      [Color(0xFFFFFFFF), Color(0xFFF6F1E7)],
      Color(0xFF2B2118),
      Color(0xFFB83A18)
    ),
    (
      [Color(0xFFFDECEC), Color(0xFFF8D7D7)],
      Color(0xFF402626),
      Color(0xFFB85C5C)
    ),
    (
      [Color(0xFFE6F4EE), Color(0xFFCDE9DC)],
      Color(0xFF1F352B),
      Color(0xFF3E7D64)
    ),
  ];

  void _reset() => setState(() {
        _template = 0;
        _size = 0;
        _fontSize = 25;
        _lineHeight = 2.0;
        _padding = 24;
        _align = 0;
        _frame = true;
        _ornament = true;
        _medallion = true;
        _showRef = true;
        _showApp = true;
      });

  Future<File?> _capturePng() async {
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final cards = Directory('${dir.path}/verse_cards');
    if (!await cards.exists()) await cards.create(recursive: true);
    final file = File(
        '${cards.path}/verse_${widget.surahNum}_${widget.verseNum}_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file;
  }

  Future<void> _shareCard() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _capturePng();
      if (file != null) await Share.shareXFiles([XFile(file.path)]);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveCard() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final file = await _capturePng();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(
              file == null ? l10n.mushafCardSaveFailed : l10n.mushafCardSaved),
        ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.mushafCardSaveFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _preview(AppLocalizations l10n) {
    final (colors, ink, accent) = _templates[_template];
    final align = switch (_align) {
      1 => TextAlign.start,
      2 => TextAlign.justify,
      _ => TextAlign.center,
    };
    final card = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(20),
        border: _frame
            ? Border.all(color: const Color(0xFFC9A24B), width: 2)
            : null,
      ),
      child: Container(
        margin: EdgeInsets.all(_frame ? 6 : 0),
        decoration: _frame
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                    color: const Color(0xFFC9A24B).withValues(alpha: 0.55)),
              )
            : null,
        padding: EdgeInsets.all(_padding),
        // توزيع البطاقة: زخرفة وميدالية أعلى، الآية متمركزة في
        // المنتصف تمامًا، وتذييل سفلي ثابت بصريًا مهما كان اتجاه
        // الواجهة: «الثعلب ـ رفيق» أسفل اليسار، والسورة ورقم
        // الآية أسفل اليمين.
        child: Column(
          children: [
            if (_ornament)
              Text('✦ ✦ ✦',
                  style:
                      TextStyle(color: accent, fontSize: 13, letterSpacing: 4)),
            if (_medallion) ...[
              const SizedBox(height: 8),
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 1.4),
                ),
                child: Text(
                  _verseDigits(context, widget.verseNum),
                  style: TextStyle(
                      color: accent, fontWeight: FontWeight.w900, fontSize: 14),
                ),
              ),
            ],
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(
                      widget.verseText,
                      textAlign: align,
                      style: GoogleFonts.amiriQuran(
                        color: ink,
                        fontSize: _fontSize,
                        height: _lineHeight,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_showRef || _showApp) ...[
              const SizedBox(height: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: _showApp
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  l10n.mushafShareCardBrand,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: accent.withValues(alpha: 0.85),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _showRef
                          ? Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _uiDigits(
                                    context,
                                    l10n.mushafVerseRef(
                                        quran.getSurahNameArabic(
                                            widget.surahNum),
                                        widget.verseNum),
                                  ),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Center(
      child: SizedBox(
        height: 360,
        child: AspectRatio(
          aspectRatio: _ratios[_size],
          child: RepaintBoundary(key: _cardKey, child: card),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            color: _mushafInk(context),
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
      );

  Widget _chips(List<String> labels, int selected, ValueChanged<int> onTap) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < labels.length; i++)
          ChoiceChip(
            label: Text(labels[i]),
            selected: selected == i,
            selectedColor: ThalabPalette.orange.withValues(alpha: 0.18),
            onSelected: (_) => setState(() => onTap(i)),
          ),
      ],
    );
  }

  Widget _slider(
      double value, double min, double max, ValueChanged<double> onChanged) {
    return Slider(
      value: value,
      min: min,
      max: max,
      activeColor: ThalabPalette.orange,
      onChanged: (v) => setState(() => onChanged(v)),
    );
  }

  Widget _toggle(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title, style: const TextStyle(fontSize: 13.5)),
      value: value,
      activeThumbColor: ThalabPalette.orange,
      onChanged: (v) => setState(() => onChanged(v)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.94,
      maxChildSize: 0.97,
      minChildSize: 0.6,
      builder: (_, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.mushafShareCardEdit,
                  style: TextStyle(
                    color: _mushafInk(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.commonClose,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _preview(l10n),
          _label(l10n.mushafCardTemplate),
          _chips(
            [
              l10n.mushafTplGold,
              l10n.mushafTplGreen,
              l10n.mushafTplNight,
              l10n.mushafTplWhite,
              l10n.mushafTplRose,
              l10n.mushafTplMint,
            ],
            _template,
            (i) => _template = i,
          ),
          _label(l10n.mushafCardSize),
          _chips(
            [
              _uiDigits(context, l10n.mushafSizeSquare),
              _uiDigits(context, l10n.mushafSizePost),
              _uiDigits(context, l10n.mushafSizeStory),
              _uiDigits(context, l10n.mushafSizeWide),
            ],
            _size,
            (i) => _size = i,
          ),
          _label(l10n.mushafCardFontSize),
          _slider(_fontSize, 18, 34, (v) => _fontSize = v),
          _label(l10n.mushafCardLineHeight),
          _slider(_lineHeight, 1.6, 2.4, (v) => _lineHeight = v),
          _label(l10n.mushafCardPadding),
          _slider(_padding, 12, 44, (v) => _padding = v),
          _label(l10n.mushafCardAlign),
          _chips(
            [
              l10n.mushafAlignCenter,
              l10n.mushafAlignStart,
              l10n.mushafAlignJustify
            ],
            _align,
            (i) => _align = i,
          ),
          const SizedBox(height: 8),
          _toggle(l10n.mushafCardGoldFrame, _frame, (v) => _frame = v),
          _toggle(l10n.mushafCardOrnament, _ornament, (v) => _ornament = v),
          _toggle(l10n.mushafCardMedallion, _medallion, (v) => _medallion = v),
          _toggle(l10n.mushafCardShowRef, _showRef, (v) => _showRef = v),
          _toggle(l10n.mushafCardShowApp, _showApp, (v) => _showApp = v),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ThalabPalette.orange,
                    foregroundColor: ThalabTheme.onAccent,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: _busy ? null : _shareCard,
                  icon: const Icon(Icons.share_rounded),
                  label: Text(l10n.mushafCardShare,
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                  onPressed: _busy ? null : _saveCard,
                  icon: const Icon(Icons.save_alt_rounded),
                  label: Text(l10n.mushafCardSaveImage),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _reset,
            icon: const Icon(Icons.restart_alt_rounded),
            label: Text(l10n.mushafCardReset),
          ),
        ],
      ),
    );
  }
}

/// نتيجة بحث: سورة أو صفحة فقط (لا بحث داخل الآيات).
class _QuranSearchMatch {
  final int surahNum;
  final int page;
  final bool isPage;

  const _QuranSearchMatch({
    required this.surahNum,
    required this.page,
    this.isPage = false,
  });
}

String _normalizeArabicQuery(String input) {
  var text = input.trim().toLowerCase();
  text = text.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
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

class _QuranSearchView extends StatelessWidget {
  final String query;
  final ValueChanged<_QuranSearchMatch> onSelect;

  const _QuranSearchView({required this.query, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final trimmed = query.trim();
    final page = _parsePageInput(trimmed);
    final norm = _normalizeArabicQuery(trimmed);
    final surahs = <int>[
      if (trimmed.isNotEmpty)
        for (var s = 1; s <= 114; s++)
          if (_normalizeArabicQuery(quran.getSurahNameArabic(s))
                  .contains(norm) ||
              '$s' == trimmed)
            s,
    ];

    return ColoredBox(
      color: _mushafBg(context),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _mushafTabBg(context),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.menu_book_rounded,
                    color: ThalabPalette.orange, size: 20),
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
          const SizedBox(height: 14),
          if (trimmed.isEmpty) ...[
            _mushafSectionTitle(context, l10n.mushafSearchSuggestedSurahs),
            for (final surah in [1, 18, 36, 56, 67, 112]) ...[
              _surahRow(context, surah),
              const SizedBox(height: 8),
            ],
          ] else if (page == null && surahs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(
                children: [
                  Icon(Icons.search_off_rounded,
                      size: 44, color: _mushafMuted(context)),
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
                    l10n.mushafSearchNoResultsScannedHint,
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: _mushafMuted(context), fontSize: 12.5),
                  ),
                ],
              ),
            )
          else ...[
            if (page != null) ...[
              _QuranRow(
                number: _uiDigits(context, page),
                title: _uiDigits(context, l10n.mushafSearchPageResult(page)),
                amiriTitle: false,
                meta: l10n.mushafSurahTitle(quran.getSurahNameArabic(
                    quran.getPageData(page).first['surah'] as int)),
                onTap: () => onSelect(_QuranSearchMatch(
                  surahNum: quran.getPageData(page).first['surah'] as int,
                  page: page,
                  isPage: true,
                )),
              ),
              const SizedBox(height: 8),
            ],
            for (final surah in surahs) ...[
              _surahRow(context, surah),
              const SizedBox(height: 8),
            ],
          ],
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
      onTap: () => onSelect(_QuranSearchMatch(surahNum: surah, page: page)),
    );
  }
}

class _QuranSmartSearchDelegate extends SearchDelegate<void> {
  final AppLocalizations l10n;
  final ValueChanged<_QuranSearchMatch> onSelectMatch;

  _QuranSmartSearchDelegate({required this.l10n, required this.onSelectMatch});

  @override
  String get searchFieldLabel => l10n.mushafSearchFieldScanned;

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
      );

  @override
  Widget buildResults(BuildContext context) => _view(context);

  @override
  Widget buildSuggestions(BuildContext context) => _view(context);
}
