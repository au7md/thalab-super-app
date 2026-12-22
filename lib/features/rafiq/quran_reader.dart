part of 'quran_screen.dart';

// قارئ المصحف النصي التفاعلي: آيات الصفحة نفسها قابلة للضغط
// (تظليل هادئ + بطاقة الآية: نسخ/مشاركة/علامة/تفسير/تلاوة)،
// وترويسة سورة مزخرفة وبسملة عند بداية كل سورة. شريط علوي
// واحد رفيع: رجوع وكبسولتا السورة/الجزء فقط، بلا أيقونات
// مكررة. الشريط السفلي قاعدة هادئة: سابق/تالي حول حبة
// «صفحة X / 604 • الحزب Y» القابلة للضغط للانتقال، وتحتها
// ستة اختصارات دائرية ملونة هادئة (تلاوة/تفسير/مشاركة/بحث/
// علامات/إعدادات) بتسميات صغيرة. في وضع الختمة فقط صف مضغوط
// فوق القاعدة: تقدم الورد صغيرًا وزر «أكملت الصفحة» بعلامة
// صح ينقل للتالية، وآخر صفحة متبقية في الورد زرّها «إتمام
// الورد»؛ القراءة العادية بلا زر إتمام إطلاقًا. ضغطة الفراغ
// تخفي الأدوات وتُظهرها، وضغطة الآية لا تخفيها.

/// بدايات الأحزاب الستين (سورة، آية) بتقسيم المصحف المدني
/// القياسي — كل حزب نصف جزء، فالأحزاب الفردية بدايات أجزاء.
/// الحزب المعروض حزب أول آية في الصفحة، كما الجزء في الأعلى.
const List<(int, int)> _mushafHizbStarts = [
  (1, 1), (2, 75), (2, 142), (2, 203), (2, 253), (3, 15), //
  (3, 93), (3, 171), (4, 24), (4, 88), (4, 148), (5, 27), //
  (5, 82), (6, 36), (6, 111), (7, 1), (7, 88), (7, 171), //
  (8, 41), (9, 34), (9, 93), (10, 26), (11, 6), (11, 84), //
  (12, 53), (13, 19), (15, 1), (16, 51), (17, 1), (17, 99), //
  (18, 75), (20, 1), (21, 1), (22, 1), (23, 1), (24, 21), //
  (25, 21), (26, 111), (27, 56), (28, 51), (29, 46), (31, 22), //
  (33, 31), (34, 24), (36, 28), (37, 145), (39, 32), (40, 41), //
  (41, 47), (43, 24), (46, 1), (48, 18), (51, 31), (55, 1), //
  (58, 1), (62, 1), (67, 1), (72, 1), (78, 1), (87, 1),
];

int _mushafHizbNumber(int surah, int verse) {
  var hizb = 1;
  for (var i = 0; i < _mushafHizbStarts.length; i++) {
    final start = _mushafHizbStarts[i];
    if (surah > start.$1 || (surah == start.$1 && verse >= start.$2)) {
      hizb = i + 1;
    } else {
      break;
    }
  }
  return hizb;
}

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

  /// تنزيل نطاق صفحات (جزء أو سورة) — null يعني غير متاح.
  final void Function(int fromPage, int toPage)? onDownloadRangeRequested;

  const QuranPageReaderScreen({
    super.key,
    required this.initialPage,
    this.isKhatmahMode = false,
    this.khatmaPlanId,
    this.focusSurah,
    this.focusVerse,
    required this.onDownloadAllRequested,
    this.onDownloadRangeRequested,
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

  /// خطة الختمة الحالية في وضع الختمة، لمعرفة صفحات ورد اليوم
  /// وآخرها؛ تُحمَّل عند الفتح وتُحدَّث بعد كل إتمام من هنا.
  _KhatmaPlan? _khatmaPlan;

  /// إتمام صفحة جارٍ حفظه: الزر معطّل حتى لا يُحسب مرتين.
  bool _khatmaBusy = false;

  /// مشغّل الاستماع الفوري داخل القارئ: ضغطة «استماع» تشغّل
  /// الآية مباشرة بصوت الشيخ المحفوظ، بلا دخول شيت التلاوة،
  /// وشريط تحكمه يحل محل شريط الاختصارات السفلي.
  final AudioPlayer _instantPlayer = AudioPlayer();
  (int, int)? _instantVerse;
  String _instantReciterName = '';
  bool _instantPlaying = false;
  bool _instantLoading = false;
  Duration _instantPosition = Duration.zero;
  Duration? _instantDuration;
  File? _instantProtectedFile;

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
    _instantPlayer.positionStream.listen((position) {
      if (mounted && _instantVerse != null) {
        setState(() => _instantPosition = position);
      }
    });
    _instantPlayer.durationStream.listen((duration) {
      if (mounted && _instantVerse != null) {
        setState(() => _instantDuration = duration);
      }
    });
    _instantPlayer.playerStateStream.listen((state) {
      if (!mounted || _instantVerse == null) return;
      final completed = state.processingState == ProcessingState.completed;
      setState(() {
        _instantPlaying = state.playing && !completed;
        _instantLoading =
            state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering;
      });
    });
    _initReaderPrefs();
    if (widget.isKhatmahMode) unawaited(_loadKhatmaPlan());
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
    unawaited(_instantPlayer.stop());
    if (_instantProtectedFile != null) {
      QuranAudioStore.unprotect(_instantProtectedFile!);
    }
    _instantPlayer.dispose();
    _pageController.dispose();
    super.dispose();
  }

  /// علاماتي والمفضلة من القارئ مباشرة: اختيار علامة أو سورة يقفل
  /// الشاشة ويفتح صفحتها هنا، بلا رحلة للفهرس.
  Future<void> _openMarksScreen() async {
    final nav = Navigator.of(context);
    await nav.push(
      ThalabPageRoute(
        builder: (_) => _MushafFavoritesScreen(
          onOpenPage:
              (
                page, {
                surah,
                verse,
                focusVerse = false,
                kind = _MushafActivityKind.reading,
                planId,
              }) async {
                // شاشة العلامات تقفل نفسها قبل هذا النداء
                // (_open فيها)، فلا إغلاق ثانٍ هنا وإلا انقفل
                // القارئ نفسه معها.
                if (page >= 1 && page <= 604) {
                  _pageController.jumpToPage(page - 1);
                }
                if (focusVerse && surah != null && verse != null) {
                  _selectedVerse = (
                    surah,
                    verse,
                    quran.getVerse(surah, verse, verseEndSymbol: false),
                  );
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _selectedVerse != null) {
                      _openVerseSheet(surah, verse);
                    }
                  });
                }
              },
          onSearchMatch: (match) {
            // هنا الإغلاق واحد وصحيح: البحث انقفل في شاشة
            // العلامات، وهذا يقفل شاشة العلامات نفسها.
            nav.pop();
            if (match.page >= 1 && match.page <= 604) {
              _pageController.jumpToPage(match.page - 1);
            }
            final verseNum = match.verseNum;
            if (verseNum != null) {
              _selectedVerse = (
                match.surahNum,
                verseNum,
                quran.getVerse(match.surahNum, verseNum, verseEndSymbol: false),
              );
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _selectedVerse != null) {
                  _openVerseSheet(match.surahNum, verseNum);
                }
              });
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageData = quran.getPageData(_currentPage);
    final firstSurah = pageData.first['surah'] as int;
    final firstVerse = pageData.first['start'] as int;
    final juzNumber = quran.getJuzNumber(firstSurah, firstVerse);
    // خلفية الصفحة والشاشة لون ورق واحد متناسق فاتحًا وليليًا،
    // فلا تظهر الصفحة كبطاقة غريبة فوق خلفية مختلفة.
    final paperBg = _isNight
        ? const Color(0xFF211A14)
        : const Color(0xFFF7EEDD);

    return Theme(
      data: _mushafReaderThemeData(context, _isNight),
      child: Scaffold(
        backgroundColor: paperBg,
        body: SafeArea(
          child: Column(
            children: [
              _buildReaderHeader(firstSurah, firstVerse, juzNumber),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: 604,
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index + 1;
                      _selectedVerse = null;
                    });
                    _savePageVisit(index + 1);
                  },
                  itemBuilder: (_, index) => _buildScannedMushafPage(index + 1),
                ),
              ),
              // سطران فقط تحت الصفحة: شريط اختصارات واضح دائمًا،
              // ويتحول لشريط تحكم الاستماع الفوري عند التشغيل.
              _buildReaderBottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  /// الشريط الهادئ: يمين اسم السورة تفاعليًا وتحته الجزء بخط
  /// صغير، ويسار رقم الصفحة فقط ودائرة إتمام الختمة الصغيرة
  /// الخفيفة بجانبه في وضع الختمة، ثم «المزيد» ثلاث شرط جميلة
  /// وسطاها أقصر. الصفحة بعدها بكامل الشاشة بلا شريط سفلي.
  Widget _buildReaderHeader(int firstSurah, int firstVerse, int juzNumber) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Semantics(
            button: true,
            label: l10n.mushafSurahTitle(quran.getSurahNameArabic(firstSurah)),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openIndexSheet(juz: false),
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.mushafSurahTitle(
                              quran.getSurahNameArabic(firstSurah),
                            ),
                            style: TextStyle(
                              color: _readerInk,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: _readerMuted,
                          ),
                        ],
                      ),
                      Text(
                        _uiDigits(context, l10n.mushafJuzTitle(juzNumber)),
                        style: TextStyle(
                          color: _readerMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          if (widget.isKhatmahMode && _khatmaPlan != null) ...[
            _khatmaCheckCircle(_khatmaPlan!),
            const SizedBox(width: 8),
          ],
          Semantics(
            button: true,
            label:
                '${l10n.mushafGoToPageTitle} • '
                '${l10n.mushafHizbTitle(_mushafHizbNumber(firstSurah, firstVerse))}',
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: _openGoToPage,
              child: ExcludeSemantics(
                child: SizedBox(
                  width: ThalabTouch.min,
                  height: ThalabTouch.min,
                  child: Center(
                    child: Container(
                      key: const Key('mushaf_page_number_circle'),
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isNight
                            ? const Color(0xFF2B2118)
                            : const Color(0xFFFFF8EA),
                        border: Border.all(
                          color: ThalabPalette.gold.withValues(alpha: 0.75),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: ThalabPalette.gold.withValues(alpha: 0.18),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            _uiDigits(context, '$_currentPage'),
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: _readerInk,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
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
          Semantics(
            button: true,
            label: l10n.navMore,
            child: InkWell(
              key: const Key('mushaf_more_lines'),
              borderRadius: BorderRadius.circular(99),
              onTap: _openReaderMore,
              child: ExcludeSemantics(
                child: SizedBox(
                  width: ThalabTouch.min,
                  height: ThalabTouch.min,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final width in const [20.0, 13.0, 20.0]) ...[
                          Container(
                            width: width,
                            height: 2.6,
                            decoration: BoxDecoration(
                              color: _readerInk,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          if (width == 20.0) const SizedBox(height: 4),
                        ],
                      ],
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

  /// دائرة صح الختمة بجانب رقم الصفحة: صغيرة وخفيفة اللون،
  /// «أكملت الصفحة» وآخر متبقية «إتمام الورد»، وخارج الورد
  /// تعيد لصفحة الورد الحالية بلا احتساب.
  Widget _khatmaCheckCircle(_KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    final ward = plan.currentWardChunkPages;
    final pending = ward
        .where((page) => !plan.completedPages.contains(page))
        .toList();
    final inWard = pending.contains(_currentPage);
    final isLastPending = inWard && pending.length == 1;
    final label = plan.finished
        ? l10n.mushafKhatmaFinishedTitle
        : inWard
        ? (isLastPending ? l10n.mushafCompleteWard : l10n.mushafICompletedPage)
        : _uiDigits(context, l10n.mushafKhatmaContinueWard(plan.currentPage));
    final done = ward.where(plan.completedPages.contains).length;
    final total = ward.isEmpty ? plan.pagesPerDay : ward.length;
    return Tooltip(
      message: plan.finished
          ? label
          : '$label • ${_uiDigits(context, l10n.mushafKhatmaWardProgress(done, total, pending.length))}',
      child: Semantics(
        button: true,
        enabled: !plan.finished && !_khatmaBusy,
        label: label,
        child: Material(
          color: isLastPending
              ? ThalabPalette.gold.withValues(alpha: 0.35)
              : ThalabPalette.sage.withValues(alpha: 0.22),
          shape: CircleBorder(
            side: BorderSide(
              color:
                  (isLastPending
                          ? ThalabPalette.goldDeep
                          : ThalabPalette.sageDeep)
                      .withValues(alpha: 0.45),
            ),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: plan.finished || _khatmaBusy
                ? null
                : inWard
                ? () => unawaited(_completeKhatmaPage())
                : () => _goToReaderPage(plan.currentPage),
            child: SizedBox(
              width: ThalabTouch.min,
              height: ThalabTouch.min,
              child: Center(
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                  child: Icon(
                    inWard || plan.finished
                        ? Icons.check_rounded
                        : Icons.menu_book_rounded,
                    size: 14,
                    color: isLastPending
                        ? ThalabPalette.goldDeep
                        : ThalabPalette.sageDeep,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  (int, int) _shortcutVerse() {
    final pageData = quran.getPageData(_currentPage);
    final selected = _selectedVerse;
    if (selected != null) {
      for (final segment in pageData) {
        if (segment['surah'] == selected.$1 &&
            selected.$2 >= (segment['start'] as int) &&
            selected.$2 <= (segment['end'] as int)) {
          return (selected.$1, selected.$2);
        }
      }
    }
    return (pageData.first['surah'] as int, pageData.first['start'] as int);
  }

  /// «المزيد» بلا تلاوة نهائيًا (لها ركنها الخاص): بلاطات
  /// الصفحة، ثم محتوى إعدادات المصحف ظاهرًا كله في اللوحة
  /// نفسها مرتبًا — لا صفحة إعدادات منفصلة وبلا بحث.
  void _openReaderMore() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _isNight ? ThalabPalette.night : ThalabPalette.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: StatefulBuilder(
          builder: (context, setSheetState) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _readerMuted.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // «المزيد» مرتب بلا أي تكرار: بحث، ثم تنزيل
                  // بثلاثة اختيارات، ثم إعدادات القراءة فقط.
                  // المشاركة والتفسير والعلامات في الشريط السفلي
                  // وشريط الآية، فلا تتكرر هنا.
                  Material(
                    color: _isNight
                        ? ThalabPalette.nightCard
                        : const Color(0xFFFFFDF8),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      key: const Key('mushaf_more_search'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _openReaderSearch();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 24,
                              color: _accent,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l10n.mushafSearchTitle,
                                style: TextStyle(
                                  color: _readerInk,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 16,
                              color: _readerMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _moreSectionLabel(l10n.mushafDownloadByPart),
                  _downloadChoicesCard(sheetContext),
                  const SizedBox(height: 16),
                  _moreSectionLabel(l10n.mushafSettingsTitle),
                  _readerMoreSettings(sheetContext, () => setSheetState(() {})),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _moreSectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 3,
            decoration: BoxDecoration(
              color: ThalabPalette.orange.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: _readerMuted,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  /// بحث المصحف من «المزيد»: نفس بحث الرئيسية، والنتيجة تنتقل
  /// داخل القارئ نفسه لصفحتها وتظلّل الآية إن وجدت.
  void _openReaderSearch() {
    showSearch(
      context: context,
      delegate: _QuranSmartSearchDelegate(
        l10n: AppLocalizations.of(context),
        onSelectMatch: (match) {
          if (match.page >= 1 && match.page <= 604) {
            _pageController.jumpToPage(match.page - 1);
          }
          final verseNum = match.verseNum;
          setState(() {
            _currentPage = match.page.clamp(1, 604);
            _selectedVerse = verseNum == null
                ? null
                : (
                    match.surahNum,
                    verseNum,
                    quran.getVerse(
                      match.surahNum,
                      verseNum,
                      verseEndSymbol: false,
                    ),
                  );
          });
          _savePageVisit(
            match.page.clamp(1, 604),
            surah: match.surahNum,
            verse: verseNum,
          );
        },
      ),
    );
  }

  Future<void> _stopInstantListen({bool clear = false}) async {
    await _instantPlayer.stop();
    if (_instantProtectedFile != null) {
      QuranAudioStore.unprotect(_instantProtectedFile!);
      _instantProtectedFile = null;
    }
    if (mounted && clear) {
      setState(() {
        _instantVerse = null;
        _instantPlaying = false;
        _instantLoading = false;
        _instantPosition = Duration.zero;
        _instantDuration = null;
      });
    }
  }

  /// استماع فوري: يشغّل الآية الآن بصوت الشيخ المحفوظ فعلًا
  /// (رابط وكاش طبعة الشيخ نفسه)، بلا فتح شيت التلاوة.
  Future<void> _playVerseInstant(int surah, int verse) async {
    Haptics.selectionClick();
    final l10n = AppLocalizations.of(context);
    try {
      final settings = await QuranAudioSettings.load();
      final reciter = quranReciterByEdition(settings.reciterEdition);
      final global = quranGlobalAyahNumber(surah, verse);
      final file = await QuranAudioStore.fileForAyah(
        global,
        edition: settings.reciterEdition,
      );
      if (!mounted) return;
      setState(() {
        _instantVerse = (surah, verse);
        _selectedVerse = (
          surah,
          verse,
          quran.getVerse(surah, verse, verseEndSymbol: false),
        );
        _instantReciterName =
            Localizations.localeOf(context).languageCode == 'ar'
            ? reciter.nameAr
            : reciter.nameEn;
        _instantLoading = true;
        _instantPosition = Duration.zero;
        _instantDuration = null;
      });
      await _instantPlayer.stop();
      if (_instantProtectedFile != null) {
        QuranAudioStore.unprotect(_instantProtectedFile!);
        _instantProtectedFile = null;
      }
      if (await file.exists()) {
        _instantProtectedFile = file;
        QuranAudioStore.protect(file);
        QuranAudioStore.markUsed(file);
        await _instantPlayer.setFilePath(file.path);
      } else {
        await _instantPlayer.setUrl(
          quranAyahAudioUrl(global, edition: settings.reciterEdition),
        );
      }
      await _instantPlayer.setSpeed(settings.speed);
      await _instantPlayer.play();
    } catch (e) {
      debugPrint('mushaf instant listen: $e');
      if (!mounted) return;
      setState(() {
        _instantLoading = false;
        _instantPlaying = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.quranAudioPlayFailed)));
    }
  }

  Future<void> _seekInstant(Duration delta) async {
    final duration = _instantDuration ?? _instantPlayer.duration;
    var target = _instantPosition + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (duration != null && target > duration) target = duration;
    await _instantPlayer.seek(target);
  }

  /// السطران تحت الصفحة: اختصارات واضحة دائمًا، وعند الاستماع
  /// شريط تحكم فيه إعادة وتقديم وتشغيل وإغلاق واسم الشيخ.
  Widget _buildReaderBottomBar() {
    final l10n = AppLocalizations.of(context);
    final verse = _shortcutVerse();
    final bg = _isNight ? const Color(0xFF2B2118) : const Color(0xFFFFF8EA);
    final border = _isNight ? const Color(0xFF4A3A2A) : const Color(0xFFE3D5B8);
    Widget shortcut(IconData icon, String label, VoidCallback onTap) {
      return Expanded(
        child: Semantics(
          button: true,
          label: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Haptics.selectionClick();
              onTap();
            },
            child: ExcludeSemantics(
              child: SizedBox(
                height: 56,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 21, color: _accent),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: _readerInk,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final instant = _instantVerse;
    return Container(
      key: const Key('mushaf_reader_bottom_bar'),
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isNight ? 0.25 : 0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: instant == null
          ? Row(
              children: [
                shortcut(
                  Icons.graphic_eq_rounded,
                  l10n.quranAudioOpen,
                  () => unawaited(_playVerseInstant(verse.$1, verse.$2)),
                ),
                shortcut(
                  Icons.menu_book_rounded,
                  l10n.mushafTafsir,
                  () => unawaited(_openTafsirSheet(verse.$1, verse.$2)),
                ),
                shortcut(
                  Icons.ios_share_rounded,
                  l10n.mushafActionShare,
                  () => _openShareEditor(
                    verse.$1,
                    verse.$2,
                    quran.getVerse(verse.$1, verse.$2, verseEndSymbol: false),
                  ),
                ),
                shortcut(
                  Icons.bookmarks_rounded,
                  l10n.mushafBookmarksTab,
                  () => unawaited(_openMarksScreen()),
                ),
                shortcut(Icons.copy_rounded, l10n.verseToolbarCopy, () async {
                  final text = quran.getVerse(
                    verse.$1,
                    verse.$2,
                    verseEndSymbol: false,
                  );
                  final ref = l10n.mushafVerseRef(
                    quran.getSurahNameArabic(verse.$1),
                    verse.$2,
                  );
                  await Clipboard.setData(
                    ClipboardData(text: '﴿$text﴾\n— $ref'),
                  );
                  if (mounted) thalabToast(context, l10n.verseCopiedToast);
                }),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: l10n.commonClose,
                      onPressed: () =>
                          unawaited(_stopInstantListen(clear: true)),
                      icon: Icon(Icons.close_rounded, color: _readerMuted),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              '${quran.getSurahNameArabic(instant.$1)} • '
                              '${_uiDigits(context, '${instant.$2}')} • '
                              '$_instantReciterName',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                color: _readerInk,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value:
                                _instantDuration == null ||
                                    _instantDuration!.inMilliseconds == 0
                                ? null
                                : (_instantPosition.inMilliseconds /
                                          _instantDuration!.inMilliseconds)
                                      .clamp(0.0, 1.0),
                            minHeight: 3,
                            borderRadius: BorderRadius.circular(99),
                            color: ThalabPalette.orange,
                            backgroundColor: border,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '-10',
                      onPressed: () =>
                          unawaited(_seekInstant(const Duration(seconds: -10))),
                      icon: Icon(
                        Icons.replay_10_rounded,
                        color: _readerInk,
                        size: 26,
                      ),
                    ),
                    IconButton.filled(
                      tooltip: l10n.quranAudioOpen,
                      onPressed: () async {
                        if (_instantPlaying) {
                          await _instantPlayer.pause();
                        } else {
                          if (_instantPlayer.processingState ==
                              ProcessingState.completed) {
                            await _instantPlayer.seek(Duration.zero);
                          }
                          await _instantPlayer.play();
                        }
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: ThalabPalette.orange,
                        foregroundColor: ThalabTheme.onAccent,
                      ),
                      icon: _instantLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                              ),
                            )
                          : Icon(
                              _instantPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 26,
                            ),
                    ),
                    IconButton(
                      tooltip: '+10',
                      onPressed: () =>
                          unawaited(_seekInstant(const Duration(seconds: 10))),
                      icon: Icon(
                        Icons.forward_10_rounded,
                        color: _readerInk,
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
