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
                nav.pop();
                if (page >= 1 && page <= 604) {
                  _pageController.jumpToPage(page - 1);
                }
              },
          onSearchMatch: (match) {
            nav.pop();
            if (match.page >= 1 && match.page <= 604) {
              _pageController.jumpToPage(match.page - 1);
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
              // يختفي مع شريط الآيات في وضع القراءة الغامر (ضغطة
              // على الصفحة)، بالانزلاق لا بالقفز.
              AnimatedSize(
                duration: ThalabMotion.navItem,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _chromeVisible
                    ? Padding(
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
                                          borderRadius: BorderRadius.circular(
                                            99,
                                          ),
                                          onTap: _openGoToPage,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minWidth: ThalabTouch.min,
                                              minHeight: ThalabTouch.min,
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                  ),
                                              child: Center(
                                                widthFactor: 1,
                                                child: Text(
                                                  _uiDigits(
                                                    context,
                                                    l10n.mushafPageShort(
                                                      _currentPage,
                                                    ),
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
                            IconButton(
                              tooltip: l10n.mushafFavoritesTitle,
                              icon: Icon(
                                Icons.bookmarks_rounded,
                                color: _readerInk,
                              ),
                              onPressed: _openMarksScreen,
                            ),
                            PopupMenuButton<String>(
                              tooltip: l10n.mushafSettingsTitle,
                              color: _isNight
                                  ? ThalabPalette.nightCard
                                  : const Color(0xFFFFFDF8),
                              icon: Icon(
                                Icons.more_vert_rounded,
                                color: _readerInk,
                              ),
                              onSelected: (value) {
                                if (value == 'share_page') {
                                  unawaited(_shareCurrentPageImage());
                                  return;
                                }
                                _openSettings();
                              },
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
                                PopupMenuItem<String>(
                                  value: 'share_page',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.ios_share_rounded,
                                        size: 19,
                                        color: _readerInk,
                                      ),
                                      const SizedBox(width: 9),
                                      Text(
                                        l10n.mushafSharePageCard,
                                        style: TextStyle(color: _readerInk),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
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
                    ? _buildVerseStrip(pageData)
                    : const SizedBox(width: double.infinity),
              ),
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
}
