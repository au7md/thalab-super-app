part of 'quran_screen.dart';

// قارئ المصحف النصي التفاعلي: آيات الصفحة نفسها قابلة للضغط
// (تظليل هادئ + بطاقة الآية: نسخ/مشاركة/علامة/تفسير/تلاوة)،
// وترويسة سورة مزخرفة وبسملة عند بداية كل سورة. شريط علوي
// واحد رفيع: رجوع وكبسولتا السورة/الجزء وأيقونات صغيرة
// (بحث/علامات/إعدادات/مشاركة)، وشريط سفلي رفيع للتنقل
// (سابق/تالي ورقم الصفحة للانتقال). في وضع الختمة شريط
// إتمام أسفله: «إتمام الصفحة» ينقل للتالية، وعند آخر صفحة
// في الورد فقط يصبح «إتمام الورد». ضغطة الفراغ تخفي الأدوات
// وتُظهرها، وضغطة الآية لا تخفيها.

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
                          _buildPageNavBar(),
                          if (widget.isKhatmahMode && _khatmaPlan != null)
                            _buildKhatmaBar(_khatmaPlan!),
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

  /// الشريط العلوي: صف واحد رفيع فقط — رجوع، كبسولة السورة،
  /// كبسولة الجزء، وأيقونات صغيرة (بحث/علامات/إعدادات/مشاركة)
  /// بأهداف لمس ٤٨ كاملة وتلميحات موسومة. كبسولة السورة وحدها
  /// مرنة وتقصّ بالحذف على الشاشات الضيقة بدل كسر الصف.
  Widget _buildReaderHeader(int firstSurah, int juzNumber) {
    final l10n = AppLocalizations.of(context);
    Widget action({
      required IconData icon,
      required String tooltip,
      required VoidCallback onPressed,
    }) {
      return IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints.tightFor(
          width: ThalabTouch.min,
          height: ThalabTouch.min,
        ),
        padding: EdgeInsets.zero,
        iconSize: 21,
        icon: Icon(icon, color: _readerInk),
        onPressed: onPressed,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
      child: Row(
        children: [
          action(
            icon: Icons.arrow_back_rounded,
            tooltip: l10n.commonBack,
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
          action(
            icon: Icons.search_rounded,
            tooltip: l10n.mushafSearchTitle,
            onPressed: _openReaderSearch,
          ),
          action(
            icon: Icons.bookmarks_rounded,
            tooltip: l10n.mushafFavoritesTitle,
            onPressed: _openMarksScreen,
          ),
          action(
            icon: Icons.settings_rounded,
            tooltip: l10n.mushafSettingsTitle,
            onPressed: _openSettings,
          ),
          action(
            icon: Icons.ios_share_rounded,
            tooltip: l10n.mushafSharePageCard,
            onPressed: () => unawaited(_shareCurrentPageImage()),
          ),
        ],
      ),
    );
  }

  /// شريط إتمام الختمة أسفل شريط التنقل: تقدم ورد اليوم واضح
  /// (منجز/الكل/المتبقي وشريط رفيع)، وزر واحد يتغير وحده حسب
  /// مكانك — «إتمام الصفحة» ينقلك للتالية، وآخر صفحة متبقية في
  /// الورد زرّها «إتمام الورد». خارج الورد لا يُعلَّم شيء عبثًا:
  /// الزر يعيدك لصفحة الورد الحالية.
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
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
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
              Text(
                _uiDigits(
                  context,
                  l10n.percentValue(
                    _uiDigits(context, (plan.progress * 100).round()),
                  ),
                ),
                style: TextStyle(
                  color: _readerMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 5,
              backgroundColor: _isNight
                  ? ThalabPalette.nightSoft
                  : const Color(0xFFEEE5D3),
              valueColor: AlwaysStoppedAnimation<Color>(_accent),
            ),
          ),
          if (!plan.finished) ...[
            const SizedBox(height: 8),
            if (inWard)
              FilledButton.icon(
                onPressed: _khatmaBusy
                    ? null
                    : () => unawaited(_completeKhatmaPage()),
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.orange,
                  foregroundColor: ThalabTheme.onAccent,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                icon: Icon(
                  isLastPending ? Icons.done_all_rounded : Icons.check_rounded,
                ),
                label: Text(
                  _uiDigits(
                    context,
                    isLastPending
                        ? l10n.mushafCompleteWard
                        : l10n.mushafCompletePageNumber(_currentPage),
                  ),
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: _khatmaBusy
                    ? null
                    : () => _goToReaderPage(plan.currentPage),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: _accent,
                  side: BorderSide(color: _accent),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                icon: const Icon(Icons.menu_book_rounded, size: 19),
                label: Text(
                  _uiDigits(
                    context,
                    l10n.mushafKhatmaContinueWard(plan.currentPage),
                  ),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// سهم السابق/التالي في شريط التنقل السفلي: تنقّل واضح بلا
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

  /// الشريط السفلي الرفيع: سابق/تالي ورقم الصفحة في المنتصف
  /// قابلًا للضغط للانتقال لصفحة. لا شريط أرقام آيات بعد
  /// الآن — الآيات نفسها في النص قابلة للضغط.
  Widget _buildPageNavBar() {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: _isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
        border: Border(
          top: BorderSide(
            color: _isNight ? ThalabPalette.nightSoft : const Color(0xFFEEE5D3),
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
      child: Row(
        children: [
          _pageNavButton(next: false),
          Expanded(
            child: Tooltip(
              message: l10n.mushafGoToPageTitle,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: _openGoToPage,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: ThalabTouch.min),
                  child: Center(
                    child: Text(
                      _uiDigits(context, l10n.mushafPageOf(_currentPage)),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _readerInk,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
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
    );
  }
}
