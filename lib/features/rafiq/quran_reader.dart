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

  /// الأدوات ظاهرة افتراضيًا، وأول ضغطة على الصفحة تخفيها.
  /// الاختيار يُحفظ ويتفضّل في المرات الجاية.
  bool _chromeVisible = true;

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

  /// ضغطة على الصفحة: تُظهر/تخفي الأدوات، والاختيار يُحفظ.
  Future<void> _toggleChrome() async {
    final next = !_chromeVisible;
    setState(() => _chromeVisible = next);
    unawaited(Haptics.selectionClick());
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('mushaf_chrome_visible', next);
    } catch (e) {
      debugPrint('mushaf chrome pref: $e');
    }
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
              // شريط علوي واحد رفيع، يختفي مع شريط التنقل السفلي
              // في وضع القراءة الغامر (ضغطة على فراغ الصفحة).
              AnimatedSize(
                duration: ThalabMotion.navItem,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _chromeVisible
                    ? _buildReaderHeader(firstSurah, juzNumber)
                    : const SizedBox(width: double.infinity),
              ),
              Expanded(
                child: GestureDetector(
                  // ضغطة الفراغ تبدّل الأدوات. ضغطة الآية نفسها
                  // يلتقطها معرّفها داخل النص أولًا فتفتح بطاقتها
                  // ولا تخفي الأدوات. لا double-tap هنا: كان
                  // بيأخّر الضغطة الواحدة ~300ms والقراءة محتاجة
                  // استجابة فورية.
                  behavior: HitTestBehavior.translucent,
                  onTap: _toggleChrome,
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
                    itemBuilder: (_, index) => _buildTextMushafPage(index + 1),
                  ),
                ),
              ),
              AnimatedSize(
                duration: ThalabMotion.navItem,
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child: _chromeVisible
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // زر الإتمام في وضع الختمة فقط، فوق
                          // قاعدة الشريط السفلي مباشرة؛ القراءة
                          // العادية بلا زر إتمام إطلاقًا.
                          if (widget.isKhatmahMode && _khatmaPlan != null)
                            _buildKhatmaBar(_khatmaPlan!),
                          _buildPageNavBar(),
                        ],
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// الشريط العلوي: صف واحد رفيع فقط — رجوع وكبسولة السورة
  /// وكبسولة الجزء. لا أيقونات هنا؛ الاختصارات كلها في قاعدة
  /// الشريط السفلي. كبسولة السورة وحدها مرنة وتقصّ بالحذف
  /// على الشاشات الضيقة بدل كسر الصف.
  Widget _buildReaderHeader(int firstSurah, int juzNumber) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.commonBack,
            constraints: const BoxConstraints.tightFor(
              width: ThalabTouch.min,
              height: ThalabTouch.min,
            ),
            padding: EdgeInsets.zero,
            iconSize: 21,
            icon: Icon(Icons.arrow_back_rounded, color: _readerInk),
            onPressed: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: _ReaderCapsule(
              label: l10n.mushafSurahTitle(
                quran.getSurahNameArabic(firstSurah),
              ),
              isNight: _isNight,
              onTap: () => _openIndexSheet(juz: false),
            ),
          ),
          const SizedBox(width: 6),
          _ReaderCapsule(
            label: _uiDigits(context, l10n.mushafJuzTitle(juzNumber)),
            isNight: _isNight,
            onTap: () => _openIndexSheet(juz: true),
          ),
        ],
      ),
    );
  }

  /// صف إتمام الختمة المضغوط داخل صفحة القراءة نفسها، في وضع
  /// الختمة فقط: تقدم ورد اليوم صغيرًا بجانب زر واحد — «أكملت
  /// الصفحة» بعلامة صح ينقلك للتالية، وآخر صفحة متبقية في
  /// الورد زرّها «إتمام الورد». خارج الورد لا يُعلَّم شيء عبثًا:
  /// الزر يعيدك لصفحة الورد الحالية. منطق الإتمام نفسه في
  /// _completeKhatmaPage بلا تغيير.
  Widget _buildKhatmaBar(_KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    final ward = plan.currentWardChunkPages;
    final done = ward.where(plan.completedPages.contains).length;
    final pending = ward
        .where((page) => !plan.completedPages.contains(page))
        .toList();
    final inWard = pending.contains(_currentPage);
    final isLastPending = inWard && pending.length == 1;
    final total = ward.isEmpty ? plan.pagesPerDay : ward.length;
    return Container(
      decoration: BoxDecoration(
        color: _isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
        border: Border(
          top: BorderSide(
            color: _isNight ? ThalabPalette.nightSoft : const Color(0xFFEEE5D3),
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Row(
        children: [
          Icon(Icons.done_all_rounded, size: 17, color: _accent),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              plan.finished
                  ? l10n.mushafKhatmaFinishedTitle
                  : _uiDigits(
                      context,
                      l10n.mushafKhatmaWardProgress(
                        done,
                        total,
                        pending.length,
                      ),
                    ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _readerInk,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (!plan.finished) ...[
            const SizedBox(width: 10),
            Flexible(
              child: inWard
                  ? _khatmaButton(
                      icon: isLastPending
                          ? Icons.done_all_rounded
                          : Icons.check_rounded,
                      label: isLastPending
                          ? l10n.mushafCompleteWard
                          : l10n.mushafICompletedPage,
                      filled: true,
                      onTap: _khatmaBusy
                          ? null
                          : () => unawaited(_completeKhatmaPage()),
                    )
                  : _khatmaButton(
                      icon: Icons.menu_book_rounded,
                      label: _uiDigits(
                        context,
                        l10n.mushafKhatmaContinueWard(plan.currentPage),
                      ),
                      filled: false,
                      onTap: _khatmaBusy
                          ? null
                          : () => _goToReaderPage(plan.currentPage),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  /// زر صف الختمة: حبة هادئة بهدف لمس كامل، ممتلئة بلون
  /// الثعلب للإتمام ومفرّغة للعودة لصفحة الورد.
  Widget _khatmaButton({
    required IconData icon,
    required String label,
    required bool filled,
    required VoidCallback? onTap,
  }) {
    final fg = filled ? ThalabTheme.onAccent : _accent;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Material(
        color: filled ? ThalabPalette.orange : Colors.transparent,
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: ThalabTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: filled
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: _accent),
                  ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 19, color: fg),
                const SizedBox(width: 6),
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// سهم السابق/التالي حول حبة الصفحة/الحزب: تنقّل واضح بلا
  /// اعتماد على السحب وحده، واتجاهه يتبع اتجاه القراءة.
  Widget _pageNavButton({required bool next}) {
    final l10n = AppLocalizations.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final target = next ? _currentPage + 1 : _currentPage - 1;
    final enabled = target >= 1 && target <= 604;
    return IconButton(
      tooltip: next ? l10n.mushafNextPage : l10n.mushafPreviousPage,
      constraints: const BoxConstraints.tightFor(
        width: ThalabTouch.min,
        height: ThalabTouch.min,
      ),
      padding: EdgeInsets.zero,
      icon: Icon(
        (next == isRtl)
            ? Icons.chevron_left_rounded
            : Icons.chevron_right_rounded,
        color: enabled ? _readerInk : _readerMuted.withValues(alpha: 0.4),
      ),
      onPressed: enabled ? () => _goToReaderPage(target) : null,
    );
  }

  /// آية الاختصارات: المختارة إن كانت في الصفحة الحالية، وإلا
  /// أول آية فيها — فالتلاوة والتفسير يفتحان دائمًا على موضع
  /// القراءة الحالي لا على اختيار قديم من صفحة أخرى.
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

  /// اختصار دائري واحد في قاعدة الشريط السفلي: دائرة ملونة
  /// هادئة بأيقونة وتسمية صغيرة تحتها، وهدف لمس كامل وتلميح
  /// بالاسم الكامل.
  Widget _readerShortcut({
    required IconData icon,
    required String label,
    required String tooltip,
    required Color background,
    required Color foreground,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Haptics.selectionClick();
                onTap();
              },
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: background,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 20, color: foreground),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: _readerInk,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// الشريط السفلي: قاعدة هادئة فيها سابق/تالي حول حبة
  /// «صفحة X / 604 • الحزب Y» القابلة للضغط للانتقال لصفحة،
  /// وتحتها الاختصارات الدائرية الستة: تلاوة وتفسير لآية
  /// الاختيار أو أول آية بالصفحة، مشاركة الصفحة الحالية،
  /// وبحث وعلامات وإعدادات بدوالها الموجودة.
  Widget _buildPageNavBar() {
    final l10n = AppLocalizations.of(context);
    final pageData = quran.getPageData(_currentPage);
    final hizb = _mushafHizbNumber(
      pageData.first['surah'] as int,
      pageData.first['start'] as int,
    );
    return Container(
      decoration: BoxDecoration(
        color: _isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
        border: Border(
          top: BorderSide(
            color: _isNight ? ThalabPalette.nightSoft : const Color(0xFFEEE5D3),
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _pageNavButton(next: false),
              Expanded(
                child: Center(
                  child: Tooltip(
                    message: l10n.mushafGoToPageTitle,
                    child: Semantics(
                      button: true,
                      label: l10n.mushafGoToPageTitle,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: _openGoToPage,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: ThalabTouch.min,
                            ),
                            child: Center(
                              widthFactor: 1,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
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
                                child: ExcludeSemantics(
                                  child: Text(
                                    _uiDigits(
                                      context,
                                      '${l10n.mushafPageOf(_currentPage)}'
                                      ' • ${l10n.mushafHizbTitle(hizb)}',
                                    ),
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _readerInk,
                                      fontSize: 13,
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
              _pageNavButton(next: true),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              _readerShortcut(
                icon: Icons.graphic_eq_rounded,
                label: l10n.quranAudioOpen,
                tooltip: l10n.quranAudioOpen,
                background: _isNight
                    ? ThalabPalette.orange.withValues(alpha: 0.22)
                    : const Color(0xFFFFE8D6),
                foreground: _isNight
                    ? const Color(0xFFFFB27A)
                    : ThalabPalette.ember,
                onTap: () {
                  final verse = _shortcutVerse();
                  unawaited(
                    _openQuranAudioSheet(verse.$1, startVerse: verse.$2),
                  );
                },
              ),
              _readerShortcut(
                icon: Icons.menu_book_rounded,
                label: l10n.mushafTafsir,
                tooltip: l10n.mushafTafsir,
                background: _isNight
                    ? ThalabPalette.sage.withValues(alpha: 0.30)
                    : ThalabPalette.sage.withValues(alpha: 0.18),
                foreground: _isNight
                    ? const Color(0xFFC9D2B8)
                    : ThalabPalette.sageDeep,
                onTap: () {
                  final verse = _shortcutVerse();
                  unawaited(_openTafsirSheet(verse.$1, verse.$2));
                },
              ),
              _readerShortcut(
                icon: Icons.ios_share_rounded,
                label: l10n.mushafActionShare,
                tooltip: l10n.mushafSharePageCard,
                background: _isNight
                    ? ThalabPalette.gold.withValues(alpha: 0.25)
                    : ThalabPalette.gold.withValues(alpha: 0.18),
                foreground: _isNight
                    ? const Color(0xFFE8C87A)
                    : ThalabPalette.goldDeep,
                onTap: () => unawaited(_shareCurrentPageImage()),
              ),
              _readerShortcut(
                icon: Icons.search_rounded,
                label: l10n.commonSearch,
                tooltip: l10n.mushafSearchTitle,
                background: _isNight
                    ? ThalabPalette.clay.withValues(alpha: 0.35)
                    : ThalabPalette.clay.withValues(alpha: 0.14),
                foreground: _isNight
                    ? const Color(0xFFE8B49A)
                    : ThalabPalette.clay,
                onTap: _openReaderSearch,
              ),
              _readerShortcut(
                icon: Icons.bookmarks_rounded,
                label: l10n.mushafBookmarksTab,
                tooltip: l10n.mushafFavoritesTitle,
                background: _isNight
                    ? ThalabPalette.apricot.withValues(alpha: 0.25)
                    : ThalabPalette.apricot.withValues(alpha: 0.28),
                foreground: _isNight
                    ? ThalabPalette.apricotLight
                    : ThalabPalette.warmBrown,
                onTap: () => unawaited(_openMarksScreen()),
              ),
              _readerShortcut(
                icon: Icons.settings_rounded,
                label: l10n.commonSettings,
                tooltip: l10n.mushafSettingsTitle,
                background: _isNight
                    ? Colors.white.withValues(alpha: 0.08)
                    : ThalabPalette.mutedLight.withValues(alpha: 0.12),
                foreground: _isNight
                    ? ThalabPalette.mutedDark
                    : ThalabPalette.mutedLight,
                onTap: _openSettings,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
