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
    final paperBg = _isNight ? ThalabPalette.night : ThalabPalette.ivory;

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
            ],
          ),
        ),
      ),
    );
  }

  /// الشريط الهادئ: يمين اسم السورة تفاعليًا وتحته الجزء بخط
  /// صغير، ويسار رقم الصفحة ودائرة إتمام الختمة الصغيرة الخفيفة
  /// بجانبه في وضع الختمة، ثم «المزيد» ثلاث نقط. الصفحة بعدها
  /// بكامل الشاشة بلا شريط سفلي.
  Widget _buildReaderHeader(int firstSurah, int firstVerse, int juzNumber) {
    final l10n = AppLocalizations.of(context);
    final hizb = _mushafHizbNumber(firstSurah, firstVerse);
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
            label: l10n.mushafGoToPageTitle,
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: _openGoToPage,
              child: ExcludeSemantics(
                child: Container(
                  constraints: const BoxConstraints(minHeight: ThalabTouch.min),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _isNight
                        ? ThalabPalette.nightSoft
                        : const Color(0xFFFFF6E8),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: _isNight
                          ? const Color(0xFF4A3A2A)
                          : const Color(0xFFE3D5B8),
                    ),
                  ),
                  child: Text(
                    _uiDigits(
                      context,
                      '${l10n.mushafPageOf(_currentPage)}'
                      ' • ${l10n.mushafHizbTitle(hizb)}',
                    ),
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: _readerInk,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.navMore,
            constraints: const BoxConstraints.tightFor(
              width: ThalabTouch.min,
              height: ThalabTouch.min,
            ),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.more_horiz_rounded, color: _readerInk),
            onPressed: _openReaderMore,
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
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                  child: Icon(
                    inWard || plan.finished
                        ? Icons.check_rounded
                        : Icons.menu_book_rounded,
                    size: 17,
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

  /// «المزيد» مرتب بأسلوب مختلف: بطاقة تلاوة بارزة، ثم بلاطات
  /// الصفحة، ثم قائمة هادئة — وبلا بحث نهائيًا.
  void _openReaderMore() {
    final l10n = AppLocalizations.of(context);
    final verse = _shortcutVerse();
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
        child: SafeArea(
          child: Padding(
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
                _moreSectionLabel(l10n.quranAudioTitle),
                Material(
                  color: _isNight
                      ? ThalabPalette.orange.withValues(alpha: 0.20)
                      : const Color(0xFFFFE8D6),
                  borderRadius: BorderRadius.circular(20),
                  child: ListTile(
                    minTileHeight: 64,
                    leading: CircleAvatar(
                      backgroundColor: ThalabPalette.orange.withValues(
                        alpha: 0.25,
                      ),
                      child: Icon(
                        Icons.graphic_eq_rounded,
                        color: _isNight
                            ? const Color(0xFFFFB27A)
                            : ThalabPalette.ember,
                      ),
                    ),
                    title: Text(
                      l10n.quranAudioOpen,
                      style: TextStyle(
                        color: _readerInk,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    subtitle: Text(
                      l10n.mushafVerseRef(
                        quran.getSurahNameArabic(verse.$1),
                        verse.$2,
                      ),
                      style: TextStyle(color: _readerMuted, fontSize: 12),
                    ),
                    trailing: Icon(
                      Icons.chevron_left_rounded,
                      color: _readerMuted,
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      unawaited(
                        _openQuranAudioSheet(verse.$1, startVerse: verse.$2),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                _moreSectionLabel(l10n.mushafSharePageCard.split(' ').first),
                Row(
                  children: [
                    _moreTile(
                      sheetContext,
                      Icons.ios_share_rounded,
                      l10n.mushafSharePageCard,
                      () => unawaited(_shareCurrentPageImage()),
                    ),
                    const SizedBox(width: 10),
                    _moreTile(
                      sheetContext,
                      Icons.menu_book_rounded,
                      l10n.mushafTafsir,
                      () => unawaited(_openTafsirSheet(verse.$1, verse.$2)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _moreTile(
                      sheetContext,
                      Icons.bookmarks_rounded,
                      l10n.mushafBookmarksTab,
                      () => unawaited(_openMarksScreen()),
                    ),
                    const SizedBox(width: 10),
                    _moreTile(
                      sheetContext,
                      Icons.download_rounded,
                      l10n.mushafDownloadByPart,
                      _openDownloadRangeSheet,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Material(
                  color: _isNight
                      ? ThalabPalette.nightCard
                      : const Color(0xFFFFFDF8),
                  borderRadius: BorderRadius.circular(20),
                  child: ListTile(
                    minTileHeight: 56,
                    leading: Icon(Icons.settings_rounded, color: _readerInk),
                    title: Text(
                      l10n.mushafSettingsTitle,
                      style: TextStyle(
                        color: _readerInk,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_left_rounded,
                      color: _readerMuted,
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _openSettings();
                    },
                  ),
                ),
              ],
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

  Widget _moreTile(
    BuildContext sheetContext,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: Material(
        color: _isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            Navigator.pop(sheetContext);
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: _accent),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 2,
                  style: TextStyle(
                    color: _readerInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
