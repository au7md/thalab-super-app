part of 'quran_screen.dart';

// قارئ المصحف بالمحاكاة المعتمدة: صفحة مصوّرة فقط برقيّها، شريط
// علوي صغير (سورة وتحتها الجزء، رقم صفحة هادئ قرب المنتصف، ثلاث
// نقط فيها «إعدادات المصحف» فقط). تحت الصفحة شريط أرقام آيات
// هادئ مسطح، وفي سطر رأسه حبة «إتمام الصفحة» في وضع الختمة
// فقط (نُقلت من الشريط العلوي حتى لا تفيّضه)؛ ضغط الرقم
// يفتح كارت الآية نصية (نسخ/مشاركة/علامة) ومحرر كارت المشاركة.
// لا مصحف نصي للقراءة ولا تظليل فوق الصورة؛ البحث بالكلمة
// يفتح الصفحة المصوّرة مع بطاقة الآية (quran_search).

/// ثيم قارئ المصحف وحده: وضع المصحف (فاتح/ليلي) مستقل عن ثيم
/// التطبيق، فكل ما داخل القارئ وأوراقه وحواراته وقوائمه يأخذ
/// سطوعه وألوانه من هذا الثيم لا من ثيم التطبيق — وإلا ظهرت
/// القوائم والأرقام بحبر فاتح فوق ورق ليلي أو العكس فلا تُقرأ.
ThemeData _mushafReaderThemeData(BuildContext context, bool isNight) {
  final base = Theme.of(context);
  final ink = isNight ? ThalabPalette.nightText : ThalabPalette.ink;
  final card = isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8);
  final bg = isNight ? ThalabPalette.night : ThalabPalette.ivory;
  final border = isNight ? const Color(0xFF4A3A2A) : const Color(0xFFE3D5B8);
  final scheme = isNight
      ? ColorScheme.dark(
          primary: ThalabPalette.orange,
          onPrimary: ThalabTheme.onAccent,
          secondary: ThalabPalette.peach,
          surface: card,
          onSurface: ink,
          surfaceContainerHighest: ThalabPalette.nightSoft,
          onSurfaceVariant: const Color(0xFFD8C7B2),
          outline: border,
          outlineVariant: border,
        )
      : ColorScheme.light(
          primary: ThalabPalette.orange,
          onPrimary: ThalabTheme.onAccent,
          secondary: ThalabPalette.ember,
          surface: card,
          onSurface: ink,
          surfaceContainerHighest: const Color(0xFFFFF3DC),
          onSurfaceVariant: const Color(0xFF6B5B47),
          outline: border,
          outlineVariant: border,
        );
  return base.copyWith(
    brightness: isNight ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    canvasColor: card,
    cardColor: card,
    dividerColor: border,
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    iconTheme: base.iconTheme.copyWith(color: ink),
    popupMenuTheme: PopupMenuThemeData(
      color: card,
      textStyle: TextStyle(color: ink, fontWeight: FontWeight.w700),
      iconColor: ink,
    ),
    listTileTheme: ListTileThemeData(textColor: ink, iconColor: ink),
  );
}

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
  // فاتح/ليلي فقط — لا «تلقائي» في إعدادات المصحف.
  String _readerTheme = 'light';
  bool _keepAwake = false;
  bool _sharingPage = false;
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

  bool get _isNight => _readerTheme == 'dark';
  Color get _accent =>
      _isNight ? const Color(0xFFFFB27A) : const Color(0xFFB83A18);

  // ألوان القارئ صريحة بوضعه هو: سياق build خارج غلاف ثيم
  // القارئ، فالاعتماد على سطوع السياق وحده كان يخفي القوائم
  // والأرقام ليلًا عند اختلاف ثيم التطبيق عن وضع المصحف.
  Color get _readerInk =>
      _isNight ? ThalabPalette.nightText : ThalabPalette.ink;
  Color get _readerMuted =>
      _isNight ? const Color(0xFFD8C7B2) : const Color(0xFF6B5B47);

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, 604);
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
      // ترحيل «تلقائي» القديم مرة واحدة: يُحسم الآن بحسب سطوع
      // التطبيق الحالي ثم يبقى فاتحًا أو ليليًا صريحًا بعدها.
      final storedTheme = prefs.getString('quran_reader_theme');
      _readerTheme = (storedTheme == 'dark' || storedTheme == 'light')
          ? storedTheme!
          : (prefs.getBool('quran_night_paper') ?? false)
          ? 'dark'
          : Theme.of(context).brightness == Brightness.dark
          ? 'dark'
          : 'light';
      if (storedTheme != _readerTheme) {
        unawaited(prefs.setString('quran_reader_theme', _readerTheme));
      }
      _keepAwake = prefs.getBool('mushaf_keep_awake') ?? false;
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
      builder: (ctx) => Theme(
        data: _mushafReaderThemeData(ctx, _isNight),
        child: AlertDialog(
          backgroundColor: _isNight
              ? ThalabPalette.nightCard
              : const Color(0xFFFFFDF8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Icon(Icons.download_for_offline_rounded, color: _accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.mushafOfflineTitle,
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ],
          ),
          content: Text(
            l10n.mushafOfflineBody,
            style: const TextStyle(height: 1.5, fontSize: 13.5),
          ),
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
      builder: (_) =>
          _GoToPageDialog(initialPage: _currentPage, isNight: _isNight),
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
      final planIndex = plans.indexWhere(
        (plan) => plan.id == widget.khatmaPlanId,
      );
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
      ..showSnackBar(
        SnackBar(
          content: Text(
            _uiDigits(
              context,
              wardDone
                  ? l10n.mushafWardCompletedToast
                  : l10n.mushafPageCompleted(page),
            ),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    if (page < 604) {
      await _pageController.nextPage(
        duration: ThalabMotion.effective(
          context,
          const Duration(milliseconds: 320),
        ),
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
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: StatefulBuilder(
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
                        : const Color(0xFFECDFC6),
                  ),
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
                          color: _readerMuted.withValues(alpha: 0.4),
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
                                quran.getSurahNameArabic(surahNum),
                                verseNum,
                              ),
                            ),
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _readerInk,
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
                              : const Color(0xFFECD9AC),
                        ),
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
                              color: _readerInk,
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: plain),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.verseCopiedToast),
                                  ),
                                );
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            onPressed: () async {
                              final saved = await _toggleVerseBookmark(
                                surahNum,
                                verseNum,
                              );
                              setSheetState(() {});
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      saved
                                          ? l10n.verseBookmarkSaved
                                          : l10n.verseBookmarkRemoved,
                                    ),
                                  ),
                                );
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
      ),
    );
  }

  void _openShareEditor(int surahNum, int verseNum, String verseText) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _isNight ? ThalabPalette.night : ThalabPalette.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _VerseShareEditor(
        surahNum: surahNum,
        verseNum: verseNum,
        verseText: verseText,
        isNight: _isNight,
      ),
    );
  }

  /// مشاركة الصفحة صورةً كما هي (ملف الصفحة المصوّرة نفسه)،
  /// لا نص «أقرأ الآن...». تُنسخ الصفحة المحلية إلى مجلد مؤقت
  /// قبل المشاركة (مزوّد ملفات المشاركة لا يصل دائمًا لمجلد
  /// مستندات التطبيق)، وإن لم تكن منزّلة تُجلب بايتاتها من
  /// نفس مصدر الصفحات بفحص ترويسة WebP وسقف الحجم نفسهما.
  Future<void> _shareCurrentPageImage() async {
    if (_sharingPage) return;
    _sharingPage = true;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final page = _currentPage;
    try {
      List<int>? bytes;
      if (_docsPath.isNotEmpty && _localPages.contains(page)) {
        final local = File('$_docsPath/$kMushafPagesDirName/page_$page.webp');
        if (await local.exists()) bytes = await local.readAsBytes();
      }
      if (bytes == null || !isMushafWebpHeader(bytes)) {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 10);
        try {
          final req = await client
              .getUrl(Uri.parse(_mushafPageUrl(page)))
              .timeout(const Duration(seconds: 15));
          final res = await req.close().timeout(const Duration(seconds: 30));
          if (res.statusCode != 200) {
            await res.drain<void>().timeout(const Duration(seconds: 15));
            throw StateError('mushaf page share http ${res.statusCode}');
          }
          final data = <int>[];
          await for (final chunk in res.timeout(const Duration(seconds: 30))) {
            data.addAll(chunk);
            if (data.length > kMushafPageMaxBytes) {
              throw StateError('mushaf page share too large');
            }
          }
          bytes = data;
        } finally {
          client.close(force: true);
        }
      }
      final pageBytes = bytes;
      if (!isMushafWebpHeader(pageBytes)) {
        throw StateError('mushaf page share not webp');
      }
      final tmp = await getTemporaryDirectory();
      final file = File('${tmp.path}/mushaf_page_$page.webp');
      await file.writeAsBytes(pageBytes, flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/webp'),
      ], subject: l10n.mushafSharePageTooltip);
    } catch (e) {
      debugPrint('mushaf page share: $e');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.mushafCardSaveFailed)));
    } finally {
      _sharingPage = false;
    }
  }

  /// قائمة السور/الأجزاء في كارت طويل فوق القراءة: اختيارٌ
  /// يقفز بالصفحة، وإغلاقٌ بلا اختيار يبقي موضع القراءة كما هو.
  Future<void> _openIndexSheet({required bool juz}) async {
    final pageData = quran.getPageData(_currentPage);
    final firstSurah = pageData.first['surah'] as int;
    final firstVerse = pageData.first['start'] as int;
    final currentJuz = quran.getJuzNumber(firstSurah, firstVerse);
    final target = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: _ReaderIndexSheet(
          juz: juz,
          currentSurah: firstSurah,
          currentJuz: currentJuz,
          isNight: _isNight,
        ),
      ),
    );
    if (target == null || !mounted || target == _currentPage) return;
    Haptics.selectionClick();
    _pageController.jumpToPage(target - 1);
  }

  void _openSettings() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isNight
          ? ThalabPalette.nightCard
          : const Color(0xFFFFFDF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: StatefulBuilder(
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
                      color: _readerInk,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.mushafPageAppearance,
                    style: TextStyle(
                      color: _readerInk,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      foregroundColor: _readerInk,
                      backgroundColor: _isNight
                          ? ThalabPalette.nightSoft
                          : const Color(0xFFFFF3DC),
                      selectedBackgroundColor: ThalabPalette.orange,
                      selectedForegroundColor: ThalabTheme.onAccent,
                      side: BorderSide(
                        color: _isNight
                            ? const Color(0xFF4A3A2A)
                            : const Color(0xFFE3D5B8),
                      ),
                    ),
                    segments: [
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
                    activeThumbColor: ThalabPalette.orange,
                    title: Text(
                      l10n.mushafKeepAwake,
                      style: TextStyle(color: _readerInk),
                    ),
                    value: _keepAwake,
                    onChanged: (value) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('mushaf_keep_awake', value);
                      setState(() => _keepAwake = value);
                      setModalState(() {});
                      unawaited(ScreenAwake.apply(value));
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
                            Navigator.pop(context);
                            unawaited(_shareCurrentPageImage());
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
                  ],
                ],
              ),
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

    return Theme(
      data: _mushafReaderThemeData(context, _isNight),
      child: Scaffold(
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
                    // كبسولتان اسطوانيتان هادئتان منفصلتان: اسم
                    // السورة واسم الجزء، وبجانب كلٍّ ⌄؛ الضغط على
                    // الاسم أو العلامة يفتح قائمته في كارت طويل،
                    // وارتفاع الشريط ثابت فلا تنقص مساحة القراءة.
                    Flexible(
                      flex: 5,
                      child: _ReaderCapsule(
                        label: l10n.mushafSurahTitle(
                          quran.getSurahNameArabic(firstSurah),
                        ),
                        isNight: _isNight,
                        onTap: () => _openIndexSheet(juz: false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 4,
                      child: _ReaderCapsule(
                        label: _uiDigits(
                          context,
                          l10n.mushafJuzTitle(juzNumber),
                        ),
                        isNight: _isNight,
                        onTap: () => _openIndexSheet(juz: true),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        // رقم الصفحة نفسه زر هادئ بلا صندوق: ضغطه
                        // يفتح كارت الانتقال لصفحة، وهدف لمسه ٤٨
                        // كاملة داخل الشريط الحالي. حبة إتمام
                        // الختمة ليست هنا: مكانها سطر رأس شريط
                        // الآيات أسفل الصفحة حتى لا تفيّض هذا
                        // الشريط على العروض الضيقة.
                        child: Tooltip(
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
                                        horizontal: 8,
                                      ),
                                      child: Center(
                                        widthFactor: 1,
                                        child: Text(
                                          _uiDigits(
                                            context,
                                            l10n.mushafPageShort(_currentPage),
                                          ),
                                          style: TextStyle(
                                            color: _readerMuted,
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
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: l10n.mushafSettingsTitle,
                      color: _isNight
                          ? ThalabPalette.nightCard
                          : const Color(0xFFFFFDF8),
                      icon: Icon(Icons.more_vert_rounded, color: _readerInk),
                      onSelected: (_) => _openSettings(),
                      itemBuilder: (_) => [
                        PopupMenuItem<String>(
                          value: 'settings',
                          child: Row(
                            children: [
                              Icon(
                                Icons.settings_rounded,
                                size: 19,
                                color: _readerInk,
                              ),
                              const SizedBox(width: 9),
                              Text(
                                l10n.mushafSettingsTitle,
                                style: TextStyle(color: _readerInk),
                              ),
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
      ),
    );
  }

  /// حبة «إتمام الصفحة/الورد» في سطر رأس شريط الآيات (وضع
  /// الختمة فقط): كانت في الشريط العلوي فزاحمت كبسولتي
  /// السورة/الجزء ورقم الصفحة وفيّضته على العروض الضيقة.
  /// الحبة المرئية هادئة صغيرة وهدف لمسها ٤٨ كاملة حولها،
  /// كنمر أرقام الآيات تحتها (دائرة ٣٨ بهدف ٤٨).
  Widget _khatmaCompletePill(AppLocalizations l10n) {
    // آخر صفحة في ورد اليوم: «إتمام الورد» بدل «إتمام الصفحة».
    final label = _isLastWardPage
        ? l10n.mushafCompleteWard
        : l10n.mushafCompletePage;
    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: _completePage,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: ThalabTouch.min,
                minHeight: ThalabTouch.min,
              ),
              child: Center(
                widthFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _isNight
                        ? ThalabPalette.nightSoft
                        : const Color(0xFFE8F3DF),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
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
      ),
    );
  }

  /// شريط أرقام آيات الصفحة: دوائر ٣٨ مسطحة بحدود رفيعة، بلا
  /// تدرج ولا ظل ولا إشعاع؛ المختار خلفيته عاجية هادئة فقط.
  /// سطر رأسه: العنوان وتلميح الضغط، وحبة إتمام الختمة في
  /// طرفه في وضع الختمة؛ النصان مرنان يقصّان بدل أن يفيّضا
  /// السطر مع الحبة على العروض الضيقة.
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
            children: [
              Flexible(
                child: Text(
                  l10n.mushafPageVersesStrip,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _readerMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  l10n.mushafTapVerseNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: _readerMuted.withValues(alpha: 0.75),
                    fontSize: 10.5,
                  ),
                ),
              ),
              if (widget.isKhatmahMode) ...[
                const SizedBox(width: 8),
                _khatmaCompletePill(l10n),
              ],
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
                final selected =
                    _selectedVerse?.$1 == surahNum &&
                    _selectedVerse?.$2 == verseNum;
                return Semantics(
                  button: true,
                  label: _uiDigits(
                    context,
                    l10n.mushafVerseNumberTitle(verseNum),
                  ),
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
                                ? ThalabPalette.orange.withValues(
                                    alpha: _isNight ? 0.28 : 0.16,
                                  )
                                : Colors.transparent,
                            border: Border.all(
                              color: _isNight
                                  ? const Color(0xFF6B543C)
                                  : const Color(0xFFE3D5B8),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            _verseDigits(context, verseNum),
                            style: TextStyle(
                              color: _readerInk,
                              fontSize: 13,
                              fontWeight: selected
                                  ? FontWeight.w900
                                  : FontWeight.w700,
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
    final localFile = _docsPath.isNotEmpty && _localPages.contains(pageNum)
        ? File('$_docsPath/$kMushafPagesDirName/page_$pageNum.webp')
        : null;
    // فكّ الصورة بعرض الشاشة الفعلي لا بكامل دقتها: PageView
    // يبني الجارتين أيضًا، فالذاكرة ووقت الفكّ يتضاعفان ثلاثًا.
    final cacheWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .ceil();
    return RepaintBoundary(
      child: InteractiveViewer(
        transformationController: _pageTransform,
        minScale: 1.0,
        maxScale: 3.0,
        child: _MushafPageImage(
          key: ValueKey('mushaf-$pageNum-$_imgRetry'),
          pageNum: pageNum,
          localFile: localFile,
          imageUrl: _mushafPageUrl(pageNum),
          cacheWidth: cacheWidth,
          isNight: _isNight,
          accent: _accent,
          onRetry: () => setState(() => _imgRetry++),
          onDownloadAll: () {
            Navigator.pop(context);
            widget.onDownloadAllRequested();
          },
        ),
      ),
    );
  }
}

/// كبسولة اسطوانية خفيفة هادئة لاسم السورة/الجزء في شريط
/// القراءة العلوي: الاسم وبجانبه ⌄، والكبسولة كلها زر واحد.
class _ReaderCapsule extends StatelessWidget {
  final String label;
  final bool isNight;
  final VoidCallback onTap;

  const _ReaderCapsule({
    required this.label,
    required this.isNight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = isNight ? ThalabPalette.nightText : ThalabPalette.ink;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          // الكبسولة المرئية ٤٠ كما هي وهدف لمسها ٤٨ كاملة
          // حولها، فلا يكبر الشريط العلوي ولا يقصر الهدف.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ThalabTouch.min),
            child: Center(
              widthFactor: 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsetsDirectional.fromSTEB(13, 7, 7, 7),
                decoration: BoxDecoration(
                  color: isNight
                      ? ThalabPalette.nightSoft
                      : const Color(0xFFFFF6E8),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: isNight
                        ? const Color(0xFF4A3A2A)
                        : const Color(0xFFE3D5B8),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 19,
                      color: isNight
                          ? const Color(0xFFD8C7B2)
                          : const Color(0xFF8A7557),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// كارت طويل جميل لقائمة السور أو الأجزاء فوق صفحة القراءة:
/// يفتح ممرّرًا عند موضعك الحالي مظلَّلًا، والضغط على أي صف
/// يرجع بصفحة بدايته للقارئ فيقفز إليها.
class _ReaderIndexSheet extends StatefulWidget {
  final bool juz;
  final int currentSurah;
  final int currentJuz;
  final bool isNight;

  const _ReaderIndexSheet({
    required this.juz,
    required this.currentSurah,
    required this.currentJuz,
    required this.isNight,
  });

  @override
  State<_ReaderIndexSheet> createState() => _ReaderIndexSheetState();
}

class _ReaderIndexSheetState extends State<_ReaderIndexSheet> {
  static const double _rowExtent = 58;
  late final ScrollController _controller;

  int get _count => widget.juz ? 30 : 114;
  int get _currentIndex =>
      (widget.juz ? widget.currentJuz : widget.currentSurah) - 1;

  @override
  void initState() {
    super.initState();
    // يفتح عند الحالي تقريبًا في المنتصف بدل أول القائمة دائمًا.
    final offset = (_currentIndex * _rowExtent - _rowExtent * 3).clamp(
      0.0,
      double.infinity,
    );
    _controller = ScrollController(initialScrollOffset: offset);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _startPage(int number) {
    if (!widget.juz) return quran.getSurahPages(number).first;
    final verses = quran.getSurahAndVersesFromJuz(number);
    final firstSurah = verses.keys.first;
    return quran.getPageNumber(firstSurah, verses[firstSurah]!.first);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final night = widget.isNight;
    final ink = night ? ThalabPalette.nightText : ThalabPalette.ink;
    final muted = night ? const Color(0xFFD8C7B2) : const Color(0xFF6B5B47);
    final border = night ? const Color(0xFF4A3A2A) : const Color(0xFFE3D5B8);
    return SafeArea(
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.84,
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        decoration: BoxDecoration(
          color: night ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.20),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.juz ? l10n.mushafJuzTab : l10n.mushafSurahTab,
                      style: TextStyle(
                        color: ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: ink),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _controller,
                itemExtent: _rowExtent,
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
                itemCount: _count,
                itemBuilder: (context, index) {
                  final number = index + 1;
                  final page = _startPage(number);
                  final current = index == _currentIndex;
                  final title = widget.juz
                      ? _uiDigits(context, l10n.mushafJuzTitle(number))
                      : quran.getSurahNameArabic(number);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: current
                          ? ThalabPalette.orange.withValues(
                              alpha: night ? 0.22 : 0.14,
                            )
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pop(context, page),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: current
                                  ? ThalabPalette.orange.withValues(alpha: 0.55)
                                  : border.withValues(alpha: 0.65),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: current
                                      ? ThalabPalette.orange
                                      : (night
                                            ? ThalabPalette.nightSoft
                                            : const Color(0xFFFFF3DC)),
                                ),
                                child: Text(
                                  _uiDigits(context, number),
                                  style: TextStyle(
                                    color: current ? ThalabTheme.onAccent : ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: widget.juz
                                      ? TextStyle(
                                          color: ink,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w900,
                                        )
                                      : GoogleFonts.amiri(
                                          color: ink,
                                          fontSize: 19,
                                          fontWeight: FontWeight.bold,
                                        ),
                                ),
                              ),
                              if (current) ...[
                                Icon(
                                  Icons.check_rounded,
                                  size: 19,
                                  color: night
                                      ? ThalabPalette.peach
                                      : ThalabPalette.ember,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                _uiDigits(context, l10n.mushafPageShort(page)),
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

/// صورة صفحة مصوّرة واحدة تملأ منطقة القراءة: هامش ٦px فقط،
/// تمدد رأسي بسقف ٦٪، وباقي المساحة امتداد إطار بلون الورق
/// (انظر mushaf_page_fill). نسبة أبعاد الصورة الحقيقية تُقرأ
/// من الصورة نفسها عند فكّها — لا تخمين — وقبل معرفتها
/// (تحميل/خطأ) تملأ المنطقة كما كانت.
class _MushafPageImage extends StatefulWidget {
  final int pageNum;
  final File? localFile;
  final String imageUrl;
  final int cacheWidth;
  final bool isNight;
  final Color accent;
  final VoidCallback onRetry;
  final VoidCallback onDownloadAll;

  const _MushafPageImage({
    super.key,
    required this.pageNum,
    required this.localFile,
    required this.imageUrl,
    required this.cacheWidth,
    required this.isNight,
    required this.accent,
    required this.onRetry,
    required this.onDownloadAll,
  });

  @override
  State<_MushafPageImage> createState() => _MushafPageImageState();
}

class _MushafPageImageState extends State<_MushafPageImage> {
  double? _aspectRatio;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  ImageProvider get _provider {
    final ImageProvider<Object> base;
    if (widget.localFile != null) {
      base = FileImage(widget.localFile!);
    } else {
      base = NetworkImage(widget.imageUrl);
    }
    return ResizeImage(base, width: widget.cacheWidth);
  }

  @override
  void initState() {
    super.initState();
    _resolveAspect();
  }

  @override
  void didUpdateWidget(_MushafPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.localFile?.path != widget.localFile?.path ||
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.cacheWidth != widget.cacheWidth) {
      _resolveAspect();
    }
  }

  @override
  void dispose() {
    _detachListener();
    super.dispose();
  }

  void _detachListener() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  /// يقرأ أبعاد الصورة المفكوكة نفسها التي يعرضها [Image]
  /// (نفس مفتاح الذاكرة المؤقتة، فلا فكّ ولا تنزيل مكرر).
  void _resolveAspect() {
    _detachListener();
    final stream = _provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        final aspect = info.image.width / info.image.height;
        if (mounted && aspect != _aspectRatio) {
          setState(() => _aspectRatio = aspect);
        }
      },
      // الخطأ تعرضه واجهة الصورة نفسها (errorBuilder)؛ هنا
      // فقط لا نسبة أبعاد فتبقى المنطقة كما هي.
      onError: (_, __) {},
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // صورة ممسوحة لا نص فيها لقارئ الشاشة: تسمية الصفحة على
    // الأقل، وآياتها تُقرأ من شريط أرقام الآيات أسفلها.
    Widget imageWidget = Image(
      image: _provider,
      // الملء الرأسي المحدود بسقف ٦٪ يحدث في صندوق الملء؛
      // قبل معرفة نسبة الأبعاد contain بلا قصّ أي حرف.
      fit: _aspectRatio == null ? BoxFit.contain : BoxFit.fill,
      width: double.infinity,
      height: double.infinity,
      semanticLabel: l10n.mushafPageOf(widget.pageNum),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Center(child: CircularProgressIndicator(color: widget.accent));
      },
      errorBuilder: (_, __, ___) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_off_rounded, size: 46, color: widget.accent),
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
                  backgroundColor: widget.accent,
                  foregroundColor: ThalabTheme.onAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: widget.onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l10n.commonRetry),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: widget.onDownloadAll,
                icon: const Icon(Icons.download_for_offline_rounded),
                label: Text(l10n.mushafDownloadAllPages),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.isNight) {
      // ليليًا: عكس إضاءة دافئ واحد لكل القنوات (لا عكس لوني
      // لكل قناة على حدة كان يقلب ذهبي الإطار أزرق ويذيب حدّ
      // الصفحة واسم السورة في الآيات). الإطار الأصلي وعنوان
      // السورة يبقيان خطوطًا فاتحة واضحة فوق ورق ليلي دافئ،
      // والحروف عاجية هادئة. نهارًا لا فلتر أصلًا: الصفحة
      // المصوّرة بإطارها وألوانها الأصلية كما هي بلا غسل.
      const r = -0.275, g = -0.540, b = -0.105;
      imageWidget = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          r,
          g,
          b,
          0,
          260,
          r,
          g,
          b,
          0,
          247,
          r,
          g,
          b,
          0,
          235,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: imageWidget,
      );
    }

    // الصفحة تملأ المساحة بين الشريط العلوي وشريط الآيات
    // بهامش ٦ فقط؛ امتداد الإطار بلون الورق نفسه لون الشاشة
    // فلا تظهر حدود ولا فراغ ضائع أعلى الصفحة أو أسفلها.
    return MushafPageFillView(
      imageAspectRatio: _aspectRatio,
      // امتداد الورق أغمق/أدفأ قليلًا من خلفية الشاشة وحدّ
      // ذهبي هادئ حول الصفحة نفسها، فيظهر إطار الصفحة الأصلي
      // وحدّها بوضوح دون قصّ أي حرف منها.
      paperColor: widget.isNight
          ? const Color(0xFF211912)
          : const Color(0xFFF3E9D2),
      frameBorderColor: widget.isNight
          ? const Color(0xFF9A7B45)
          : const Color(0xFFB9975B),
      child: imageWidget,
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
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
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
    return Theme(
      data: _mushafReaderThemeData(context, widget.isNight),
      child: AlertDialog(
        backgroundColor: widget.isNight
            ? ThalabPalette.nightCard
            : const Color(0xFFFFFDF8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          l10n.mushafGoToPageTitle,
          style: TextStyle(
            color: (widget.isNight
                ? ThalabPalette.nightText
                : ThalabPalette.ink),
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
                color: (widget.isNight
                    ? const Color(0xFFD8C7B2)
                    : const Color(0xFF6B5B47)),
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
                FilteringTextInputFormatter.allow(
                  RegExp(r'[0-9\u0660-\u0669\u06F0-\u06F9]'),
                ),
              ],
              style: TextStyle(
                color: (widget.isNight
                    ? ThalabPalette.nightText
                    : ThalabPalette.ink),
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
                  borderSide: const BorderSide(
                    color: ThalabPalette.orange,
                    width: 1.6,
                  ),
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _submit,
            child: Text(l10n.mushafGoToPageAction),
          ),
        ],
      ),
    );
  }
}

/// محرر كارت مشاركة الآية بالمحاكاة: معاينة حية مؤطرة، والتخصيص
/// في ٤ مجموعات قابلة للطي (القالب/المقاس/النص/العناصر): ٦ قوالب
/// مسماة، ٤ مقاسات، حجم خط وتباعد وحشوة ومحاذاة، إطار ذهبي
/// وميدالية رقم الآية، إظهار المرجع واسم التطبيق، مشاركة
/// أو حفظ كصورة PNG فعلية، وإعادة ضبط.
class _VerseShareEditor extends StatefulWidget {
  final int surahNum;
  final int verseNum;
  final String verseText;

  /// وضع المصحف الحالي حتى لا يظهر المحرر بثيم التطبيق المخالف.
  final bool isNight;

  const _VerseShareEditor({
    required this.surahNum,
    required this.verseNum,
    required this.verseText,
    this.isNight = false,
  });

  @override
  State<_VerseShareEditor> createState() => _VerseShareEditorState();
}

class _VerseShareEditorState extends State<_VerseShareEditor> {
  final GlobalKey _cardKey = GlobalKey();

  Color get _editorInk =>
      widget.isNight ? ThalabPalette.nightText : ThalabPalette.ink;
  Color get _editorMuted =>
      widget.isNight ? const Color(0xFFD8C7B2) : const Color(0xFF6B5B47);
  Color get _editorCard =>
      widget.isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8);
  int _template = 0;
  int _size = 0;
  double _fontSize = 25;
  double _lineHeight = 2.0;
  double _padding = 24;
  int _align = 0; // 0 center, 1 start, 2 justify
  bool _frame = true;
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
      Color(0xFFA07C3F),
    ),
    (
      [Color(0xFFEAF3E2), Color(0xFFD7E8C8)],
      Color(0xFF24351F),
      Color(0xFF5F7D4A),
    ),
    (
      [Color(0xFF1B1530), Color(0xFF2A1F4D)],
      Color(0xFFF7EEE5),
      Color(0xFFC9A24B),
    ),
    (
      [Color(0xFFFFFFFF), Color(0xFFF6F1E7)],
      Color(0xFF2B2118),
      Color(0xFFB83A18),
    ),
    (
      [Color(0xFFFDECEC), Color(0xFFF8D7D7)],
      Color(0xFF402626),
      Color(0xFFB85C5C),
    ),
    (
      [Color(0xFFE6F4EE), Color(0xFFCDE9DC)],
      Color(0xFF1F352B),
      Color(0xFF3E7D64),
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
    _medallion = true;
    _showRef = true;
    _showApp = true;
  });

  /// التقاط الكارت PNG. سبب «تعذّر» الدائم قبلًا: المعاينة
  /// كانت أول عنصر في ListView طويلة، فعند التمرير لأسفل حتى
  /// زري المشاركة/الحفظ تُفكَّك المعاينة خارج الشاشة فيصير
  /// مفتاحها بلا سياق ويرجع الالتقاط null دائمًا (والمشاركة
  /// بلا أي رسالة). الآن المعاينة ثابتة ظاهرة دائمًا فيبقى
  /// حدّها مركّبًا ومرسومًا، وننتظر نهاية الإطار قبل الالتقاط
  /// حتى لا نلتقط حدًّا يحتاج رسمًا بعد تغييرٍ للتوّ، ونقصّ
  /// البايتات بحدود ByteData الصحيحة لا المخزن كله.
  Future<File?> _capturePng({required bool forShare}) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return null;
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize || boundary.size.isEmpty) {
      debugPrint('verse card capture: boundary unavailable');
      return null;
    }
    final longest = boundary.size.longestSide;
    final pixelRatio = (1440 / longest).clamp(1.5, 3.0);
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return null;
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      // المشاركة من المؤقت (يصل إليه مزوّد ملفات المشاركة
      // دائمًا)، والحفظ في مستندات التطبيق كما كان — بلا أي
      // صلاحية تخزين، فالمساران داخل صندوق التطبيق.
      final base = forShare
          ? await getTemporaryDirectory()
          : await getApplicationDocumentsDirectory();
      final cards = Directory('${base.path}/verse_cards');
      if (!await cards.exists()) await cards.create(recursive: true);
      final file = File(
        '${cards.path}/verse_${widget.surahNum}_${widget.verseNum}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      return file;
    } finally {
      image.dispose();
    }
  }

  void _cardFailedSnack() {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.mushafCardSaveFailed)));
  }

  Future<void> _shareCard() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _capturePng(forShare: true);
      if (file == null) {
        _cardFailedSnack();
        return;
      }
      await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')]);
    } catch (e) {
      debugPrint('verse card share: $e');
      _cardFailedSnack();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveCard() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final file = await _capturePng(forShare: false);
      if (!mounted) return;
      if (file == null) {
        _cardFailedSnack();
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.mushafCardSaved)));
    } catch (e) {
      debugPrint('verse card save: $e');
      _cardFailedSnack();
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
                  color: const Color(0xFFC9A24B).withValues(alpha: 0.55),
                ),
              )
            : null,
        padding: EdgeInsets.all(_padding),
        // توزيع البطاقة: الآية في الأعلى، وميدالية رقمها تحتها في
        // المنتصف (بلا نجوم/معيّنات فوق الرقم)، وتذييل سفلي ثابت
        // بصريًا مهما كان اتجاه الواجهة: «الثعلب ـ رفيق» أسفل
        // اليسار، والسورة ورقم الآية أسفل اليمين.
        child: Column(
          children: [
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
            if (_medallion) ...[
              const SizedBox(height: 10),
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
                    color: accent,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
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
                                      quran.getSurahNameArabic(widget.surahNum),
                                      widget.verseNum,
                                    ),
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
    // ارتفاع ثابت محسوب من الشاشة: الكارت ظاهر كاملًا دائمًا
    // فوق أدوات التخصيص الممرّرة، فترى نتيجة كل تغيير لحظيًا.
    final maxH = (MediaQuery.sizeOf(context).height * 0.38).clamp(150.0, 360.0);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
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
        color: _editorInk,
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
            labelStyle: TextStyle(
              color: _editorInk,
              fontWeight: FontWeight.w800,
            ),
            backgroundColor: _editorCard,
            side: BorderSide(
              color: ThalabPalette.orange.withValues(alpha: 0.35),
            ),
            selected: selected == i,
            selectedColor: ThalabPalette.orange.withValues(alpha: 0.22),
            onSelected: (_) => setState(() => onTap(i)),
          ),
      ],
    );
  }

  Widget _slider(
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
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
      title: Text(title, style: TextStyle(fontSize: 13.5, color: _editorInk)),
      activeThumbColor: ThalabPalette.orange,
      value: value,
      onChanged: (v) => setState(() => onChanged(v)),
    );
  }

  /// مجموعة تخصيص قابلة للطي: عنوان واضح ومحتواها يظهر عند فتحها
  /// فقط، فلا تزحم المعاينة ولا بقية المجموعات.
  Widget _group(
    String title,
    List<Widget> children, {
    bool initiallyExpanded = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThalabPalette.orange.withValues(alpha: 0.22)),
      ),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        iconColor: _editorInk,
        collapsedIconColor: _editorMuted,
        textColor: _editorInk,
        collapsedTextColor: _editorInk,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        title: Text(
          title,
          style: TextStyle(
            color: _editorInk,
            fontSize: 14.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        children: children,
      ),
    );
  }

  /// اختصارات خفيفة فوق الكارت لا تزاحمه: دوائر ملوّنة لقوالب
  /// الكارت، وبجانبها مقاساته حبّات صغيرة — بدل مجموعتي
  /// «القالب/المقاس» الطويلتين داخل التمرير.
  Widget _shortcutsRow(AppLocalizations l10n) {
    final sizeLabels = [
      _uiDigits(context, l10n.mushafSizeSquare),
      _uiDigits(context, l10n.mushafSizePost),
      _uiDigits(context, l10n.mushafSizeStory),
      _uiDigits(context, l10n.mushafSizeWide),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < _templates.length; i++) ...[
            Semantics(
              button: true,
              selected: _template == i,
              label: l10n.mushafCardTemplate,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _template = i),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: _templates[i].$1,
                        ),
                        border: Border.all(
                          color: _template == i
                              ? ThalabPalette.orange
                              : _templates[i].$3.withValues(alpha: 0.55),
                          width: _template == i ? 2.6 : 1.2,
                        ),
                      ),
                      child: _template == i
                          ? Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: _templates[i].$3,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
          ],
          Container(
            width: 1,
            height: 26,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: _editorMuted.withValues(alpha: 0.35),
          ),
          for (var i = 0; i < sizeLabels.length; i++) ...[
            ChoiceChip(
              label: Text(sizeLabels[i]),
              labelStyle: TextStyle(
                color: _editorInk,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
              visualDensity: VisualDensity.compact,
              backgroundColor: _editorCard,
              side: BorderSide(
                color: ThalabPalette.orange.withValues(alpha: 0.35),
              ),
              selected: _size == i,
              selectedColor: ThalabPalette.orange.withValues(alpha: 0.22),
              onSelected: (_) => setState(() => _size = i),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // تنظيم ثابت: العنوان والاختصارات والكارت وشريط الإجراءات
    // ظاهرون دائمًا، وأدوات التخصيص وحدها تمرّ أسفل الكارت —
    // فلا يرتفع الكارت ولا يختفي أثناء أي تغيير وترى النتيجة
    // مباشرة، ويبقى حدّ الالتقاط مركّبًا للمشاركة والحفظ.
    return Theme(
      data: _mushafReaderThemeData(context, widget.isNight),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.94,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.mushafShareCardEdit,
                      style: TextStyle(
                        color: _editorInk,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.mushafCardReset,
                    onPressed: _reset,
                    icon: Icon(Icons.restart_alt_rounded, color: _editorMuted),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: _editorInk),
                  ),
                ],
              ),
              _shortcutsRow(l10n),
              const SizedBox(height: 6),
              _preview(l10n),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _group(l10n.mushafCardTextGroup, [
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
                          l10n.mushafAlignJustify,
                        ],
                        _align,
                        (i) => _align = i,
                      ),
                    ], initiallyExpanded: true),
                    _group(l10n.mushafCardElementsGroup, [
                      _toggle(
                        l10n.mushafCardGoldFrame,
                        _frame,
                        (v) => _frame = v,
                      ),
                      _toggle(
                        l10n.mushafCardMedallion,
                        _medallion,
                        (v) => _medallion = v,
                      ),
                      _toggle(
                        l10n.mushafCardShowRef,
                        _showRef,
                        (v) => _showRef = v,
                      ),
                      _toggle(
                        l10n.mushafCardShowApp,
                        _showApp,
                        (v) => _showApp = v,
                      ),
                    ]),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              const SizedBox(height: 10),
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
                      label: Text(
                        l10n.mushafCardShare,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _editorInk,
                        side: BorderSide(
                          color: ThalabPalette.orange.withValues(alpha: 0.45),
                        ),
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _busy ? null : _saveCard,
                      icon: const Icon(Icons.save_alt_rounded),
                      label: Text(l10n.mushafCardSaveImage),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
    _verseResults = index?.search(_verseQuery);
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
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      itemCount: header.length + hits.length,
      itemBuilder: (context, index) {
        if (index < header.length) return header[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _verseHitCard(l10n, hits[index - header.length]),
        );
      },
    );
  }

  Widget _verseHitCard(AppLocalizations l10n, QuranVerseHit hit) {
    final baseStyle = GoogleFonts.amiriQuran(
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
