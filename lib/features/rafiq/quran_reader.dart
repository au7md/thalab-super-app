part of 'quran_screen.dart';

// قارئ المصحف: صفحة مصوّرة فقط بإطارها الأصلي، وشريط علوي
// منظم على مستويين هادئين: رجوع وكبسولتا السورة/الجزء وقائمة
// المشاركة، ثم سطر إجراءات موسوم (رقم الصفحة للانتقال، علامات،
// بحث، إعدادات) — رقم الصفحة له عرض ثابت لا ينكسر عموديًا أبدًا.
// تحت الصفحة شريط أرقام آيات هادئ بسهمي السابق/التالي، وفي وضع
// الختمة شريط إتمام أسفله: «إتمام الصفحة» ينقل للتالية، وعند آخر
// صفحة في الورد فقط يصبح «إتمام الورد». ضغط رقم الآية يفتح
// كارتها النصي (نسخ/مشاركة/علامة) ومحرر كارت المشاركة.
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

  int _imgRetry = 0;

  /// الأدوات ظاهرة افتراضيًا، وأول ضغطة على الصفحة تخفيها.
  /// الاختيار يُحفظ ويتفضّل في المرات الجاية.
  bool _chromeVisible = true;

  /// آخر تكبير استخدمه القارئ، عشان الصفحة الجديدة تفتح بنفس
  /// التكبير بدل ما المستخدم يكبّر من الأول كل صفحة.
  double _pageZoom = 1;

  /// مقاس منطقة الصفحة (بلا الشريطين) — مركزة التكبير تحتاجه.
  Size _pageViewport = Size.zero;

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
    _pageTransform.addListener(_trackZoom);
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
    _pageTransform.removeListener(_trackZoom);
    _pageTransform.dispose();
    super.dispose();
  }

  /// يتابع التكبير الحالي بلا إعادة بناء: القراءة منه عند تغيير
  /// الصفحة فقط.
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

  void _trackZoom() {
    final scale = _pageTransform.value.getMaxScaleOnAxis();
    if (scale.isFinite && scale > 0) _pageZoom = scale.clamp(1.0, 3.0);
  }

  /// يطبّق تكبيرًا حول مركز منطقة الصفحة (لا حول أعلى يسارها).
  void _applyZoom(double scale) {
    final vp = _pageViewport;
    if (scale <= 1.001 || vp.isEmpty) {
      _pageTransform.value = Matrix4.identity();
      return;
    }
    final dx = (vp.width - vp.width * scale) / 2;
    final dy = (vp.height - vp.height * scale) / 2;
    _pageTransform.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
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
              // الشريط العلوي بمستويين: كبسولتا السورة/الجزء فوق،
              // وسطر إجراءات موسوم تحتها. يختفي مع شريط الآيات في
              // وضع القراءة الغامر (ضغطة على الصفحة)، بالانزلاق.
              AnimatedSize(
                duration: ThalabMotion.navItem,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _chromeVisible
                    ? _buildReaderHeader(firstSurah, juzNumber)
                    : const SizedBox(width: double.infinity),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _pageViewport = constraints.biggest;
                    return GestureDetector(
                      // ضغطة واحدة على الصفحة تبدّل الأدوات. لا
                      // double-tap هنا: كان بيأخّر الضغطة الواحدة
                      // ~300ms والقراءة محتاجة استجابة فورية.
                      behavior: HitTestBehavior.translucent,
                      onTap: _toggleChrome,
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: 604,
                        onPageChanged: (index) {
                          // التكبير يُحفظ بين الصفحات: الصفحة
                          // الجديدة تفتح بنفس التكبير حول مركزها.
                          _applyZoom(_pageZoom);
                          setState(() {
                            _currentPage = index + 1;
                            _selectedVerse = null;
                          });
                          _savePageVisit(index + 1);
                        },
                        itemBuilder: (_, index) =>
                            _buildImageMushafPage(index + 1),
                      ),
                    );
                  },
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
                          _buildVerseStrip(pageData),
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

  /// الشريط العلوي المنظم: مستوى أول (رجوع، كبسولة السورة،
  /// كبسولة الجزء، مشاركة الصفحة) ومستوى ثانٍ موسوم بالكلمات
  /// لا أيقونات غامضة وحدها (صفحة، علامات، بحث، إعدادات).
  /// كل نص سطر واحد لا يلتفّ: كبسولة السورة وحدها مرنة وتقصّ
  /// بالحذف، ورقم الصفحة في حبة بعرض مضمون فلا ينكسر عموديًا.
  Widget _buildReaderHeader(int firstSurah, int juzNumber) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.commonBack,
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
              const SizedBox(width: 8),
              _ReaderCapsule(
                label: _uiDigits(context, l10n.mushafJuzTitle(juzNumber)),
                isNight: _isNight,
                onTap: () => _openIndexSheet(juz: true),
              ),
              IconButton(
                tooltip: l10n.mushafSharePageCard,
                icon: Icon(Icons.ios_share_rounded, color: _readerInk),
                onPressed: () => unawaited(_shareCurrentPageImage()),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _ReaderActionChip(
                  icon: Icons.menu_book_rounded,
                  label: _uiDigits(
                    context,
                    l10n.mushafPageOf(_currentPage),
                  ),
                  isNight: _isNight,
                  tooltip: l10n.mushafGoToPageTitle,
                  onTap: _openGoToPage,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: _ReaderActionChip(
                  icon: Icons.bookmarks_rounded,
                  label: l10n.mushafFavoritesTitle,
                  isNight: _isNight,
                  onTap: _openMarksScreen,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: _ReaderActionChip(
                  icon: Icons.search_rounded,
                  label: l10n.mushafSearchTitle,
                  isNight: _isNight,
                  onTap: _openReaderSearch,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: _ReaderActionChip(
                  icon: Icons.settings_rounded,
                  label: l10n.mushafSettingsTitle,
                  isNight: _isNight,
                  onTap: _openSettings,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// شريط إتمام الختمة أسفل شريط الآيات: تقدم ورد اليوم واضح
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
                  isLastPending
                      ? Icons.done_all_rounded
                      : Icons.check_rounded,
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

  /// سهم السابق/التالي في رأس شريط الآيات: تنقّل واضح بلا
  /// اعتماد على السحب وحده، واتجاهه يتبع اتجاه القراءة.
  Widget _stripNavButton({required bool next}) {
    final l10n = AppLocalizations.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final target = next ? _currentPage + 1 : _currentPage - 1;
    final enabled = target >= 1 && target <= 604;
    return IconButton(
      tooltip: next ? l10n.mushafNextPage : l10n.mushafPreviousPage,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        (next == isRtl)
            ? Icons.chevron_left_rounded
            : Icons.chevron_right_rounded,
        color: enabled ? _readerInk : _readerMuted.withValues(alpha: 0.4),
      ),
      onPressed: enabled ? () => _goToReaderPage(target) : null,
    );
  }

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
              _stripNavButton(next: false),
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
              _stripNavButton(next: true),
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
}

/// حبة إجراء موسومة في سطر الشريط العلوي الثاني: أيقونة وكلمة،
/// هدف لمس كامل، ونص سطر واحد لا يلتفّ مهما ضاق العرض.
class _ReaderActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isNight;
  final String? tooltip;
  final VoidCallback onTap;

  const _ReaderActionChip({
    required this.icon,
    required this.label,
    required this.isNight,
    this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = isNight ? ThalabPalette.nightText : ThalabPalette.ink;
    final chip = Material(
      color: isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: BorderSide(
          color: isNight
              ? const Color(0xFF4A3A2A)
              : const Color(0xFFE3D5B8),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ThalabTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: ink),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? chip : Tooltip(message: tooltip!, child: chip);
  }
}
