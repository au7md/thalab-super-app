part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

// صفحة المصحف المصوّرة العثمانية (مجمع الملك فهد) بكامل منطقة
// القراءة، وتحديد الآية بمضلعات Quran.ws (CC BY 4.0) من CDN
// الرسمي: الضغط العادي للقراءة والتنقل بلا تظليل ولا شريط،
// والضغط المطوّل على الآية ثانية كاملة يظلّلها في مكانها على
// الصورة ويظهر شريط اختصار فوقها أو تحتها
// (مشاركة/نسخ/استماع/تفسير/علامة).
// المضلعات تُجلب مرة لكل صفحة وتُحفظ على الجهاز.

extension _QuranReaderScannedPage on _QuranPageReaderScreenState {
  Widget _buildScannedMushafPage(int pageNum) {
    return _ScannedMushafPage(
      pageNum: pageNum,
      isNight: _isNight,
      docsPath: _docsPath,
      docsPathReady: _docsPathReady,
      isLocal: _localPages.contains(pageNum),
      highlightColorIndex: _highlightColorIndex,
      selected: _selectedVerse == null
          ? null
          : (_selectedVerse!.$1, _selectedVerse!.$2),
      onVerseLongPress: (surah, verse) {
        Haptics.selectionClick();
        // بلا setState على القارئ كله: الصفحة حدّثت تظليلها
        // وشريطها محليًا لحظة اكتمال الثانية، وهنا يُحفظ
        // الاختيار فقط لباقي الأدوات. إعادة بناء PageView
        // والصور مع كل اختيار كانت تجعل الاستجابة ثقيلة.
        _selectedVerse = (
          surah,
          verse,
          quran.getVerse(surah, verse, verseEndSymbol: false),
        );
        _savePageVisit(pageNum, surah: surah, verse: verse);
      },
      onClearSelection: () => _selectedVerse = null,
      toolbarBuilder: (surah, verse) => _verseSheetOpen
          ? const SizedBox.shrink()
          : _verseToolbar(surah, verse),
    );
  }

  /// شريط اختصار شفاف للآية المظللة: مشاركة ونسخ واستماع
  /// وتفسير وعلامة، بأيقونة وتسمية صغيرة لكل إجراء.
  Widget _verseToolbar(int surah, int verse) {
    final l10n = AppLocalizations.of(context);
    final verseText = quran.getVerse(surah, verse, verseEndSymbol: false);
    final bookmarked = _verseMarks['$surah:$verse']?.bookmarked ?? false;
    Widget action(
      IconData icon,
      String label,
      VoidCallback onTap, {
      Color? color,
    }) {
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
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 19, color: color ?? _accent),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: _readerInk,
                          fontSize: 11,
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
      );
    }

    return Container(
      key: const Key('mushaf_verse_toolbar'),
      decoration: BoxDecoration(
        // شريط يبان بوضوح فوق الصفحة، لا شفاف يضيع فيها.
        color: (_isNight ? const Color(0xFF2B2118) : const Color(0xFFFFF8EA))
            .withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isNight
              ? Colors.white.withValues(alpha: 0.14)
              : const Color(0xFFE3D5B8).withValues(alpha: 0.9),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Row(
        children: [
          action(
            Icons.ios_share_rounded,
            l10n.mushafActionShare,
            () => _openShareEditor(surah, verse, verseText),
          ),
          action(Icons.copy_rounded, l10n.verseToolbarCopy, () async {
            final ref = l10n.mushafVerseRef(
              quran.getSurahNameArabic(surah),
              verse,
            );
            await Clipboard.setData(
              ClipboardData(text: '﴿$verseText﴾\n— $ref'),
            );
            if (mounted) thalabToast(context, l10n.verseCopiedToast);
          }),
          action(
            Icons.graphic_eq_rounded,
            l10n.quranAudioOpen,
            () => unawaited(_playVerseInstant(surah, verse)),
          ),
          action(
            Icons.menu_book_rounded,
            l10n.mushafTafsir,
            () => unawaited(_openTafsirSheet(surah, verse)),
          ),
          action(
            bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            l10n.verseToolbarBookmark,
            () async {
              final saved = await _toggleVerseBookmark(surah, verse);
              if (!mounted) return;
              setState(() {});
              thalabToast(
                context,
                saved ? l10n.verseBookmarkSaved : l10n.verseBookmarkRemoved,
              );
            },
            color: bookmarked ? ThalabPalette.sageDeep : null,
          ),
        ],
      ),
    );
  }
}

class _ScannedMushafPage extends StatefulWidget {
  final int pageNum;
  final bool isNight;
  final String docsPath;

  /// هل حُسم مسار مستندات الجهاز؟ قبلها لا يُجلب مضلع من
  /// الشبكة فوق نسخة محفوظة على الجهاز لم تُقرأ بعد.
  final bool docsPathReady;
  final bool isLocal;
  final int highlightColorIndex;
  final (int, int)? selected;

  /// اختيار آية بضغط مطوّل ثانية كاملة، لا بضغط عادي.
  final void Function(int surah, int verse) onVerseLongPress;
  final VoidCallback onClearSelection;
  final Widget Function(int surah, int verse) toolbarBuilder;

  const _ScannedMushafPage({
    required this.pageNum,
    required this.isNight,
    required this.docsPath,
    required this.docsPathReady,
    required this.isLocal,
    required this.highlightColorIndex,
    required this.selected,
    required this.onVerseLongPress,
    required this.onClearSelection,
    required this.toolbarBuilder,
  });

  @override
  State<_ScannedMushafPage> createState() => _ScannedMushafPageState();
}

class _ScannedMushafPageState extends State<_ScannedMushafPage> {
  // كاش مسقوف LRU (R-04): لا مضلعات ٦٠٤ صفحات في الذاكرة.
  static final _cache = MushafPolygonCache();
  List<MushafVersePolygon> _polygons = const [];

  /// اختيار هذه الصفحة محليًا: اكتمال ضغط مطوّل ثانية على
  /// آية يحدّث التظليل والشريط بلا إعادة بناء القارئ
  /// وPageView والصور. الضغط العادي لا يختار شيئًا.
  (int, int)? _selected;

  bool _hasRealPolygons = false;
  int _loadGeneration = 0;
  Offset? _downAt;

  /// مؤقّت الثانية الكاملة للضغط المطوّل: يُلغى عند رفع
  /// الإصبع قبلها أو تحريكه أو قلب الصفحة، فلا يظهر تظليل
  /// ولا شريط إلا بثبات الإصبع على الآية ثانية كاملة.
  Timer? _longPressTimer;

  /// إصبع الضغطة الجارية وحده صاحب المؤقّت؛ إصبع ثانٍ
  /// يلغي الضغط المطوّل ولا يرثه.
  int? _activePointer;

  /// الاختيار الظاهر جاء من هذه الضغطة المطوّلة نفسها،
  /// فرفع الإصبع بعدها لا يصرفه كضغط عادي.
  bool _selectedOnDown = false;

  /// ضغط مطوّل اكتمل والمضلعات الحقيقية لم تصل بعد: اختير
  /// بالبديل المؤقت، ويُعاد تقييم نفس الموضع لحظة وصولها
  /// حتى لا يثبت اختيار تقريبي خاطئ.
  (Offset, Size)? _pendingTap;

  @override
  void initState() {
    super.initState();
    _selected = widget.selected;
    _polygons = _cache[widget.pageNum] ?? mushafOpeningPolygons(widget.pageNum);
    _hasRealPolygons = _polygons.isNotEmpty;
    if (_hasRealPolygons) {
      _cache[widget.pageNum] = _polygons;
    } else {
      // بديل فوري: الضغط المطوّل على الآية يعمل من أول
      // لحظة، والمضلعات الحقيقية تستبدله عند وصولها.
      _polygons = mushafFallbackPolygons(widget.pageNum);
    }
    _loadPolygons();
  }

  @override
  void didUpdateWidget(_ScannedMushafPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      _selected = widget.selected;
    }
    if (oldWidget.pageNum != widget.pageNum) {
      _cancelLongPress();
      _activePointer = null;
      _downAt = null;
      _selectedOnDown = false;
      _selected = widget.selected;
      _pendingTap = null;
      _polygons =
          _cache[widget.pageNum] ?? mushafOpeningPolygons(widget.pageNum);
      _hasRealPolygons = _polygons.isNotEmpty;
      if (_hasRealPolygons) {
        _cache[widget.pageNum] = _polygons;
      } else {
        _polygons = mushafFallbackPolygons(widget.pageNum);
      }
      _loadPolygons();
    } else if (!_hasRealPolygons &&
        (oldWidget.docsPath != widget.docsPath ||
            oldWidget.docsPathReady != widget.docsPathReady)) {
      _loadPolygons();
    }
  }

  @override
  void dispose() {
    _cancelLongPress();
    super.dispose();
  }

  void _cancelLongPress() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  /// هل هذا التحميل ما يزال تحميل الصفحة المعروضة الآن؟
  /// الجيل والصفحة معًا: جيل وحده لا يكفي إن تغيّرت الصفحة
  /// دون تحميل جديد (مضلعاتها جاهزة مخزّنة أو افتتاحية).
  bool _isCurrentLoad(int generation, int pageNum) =>
      generation == _loadGeneration && widget.pageNum == pageNum;

  Future<void> _loadPolygons() async {
    // رفع الجيل دائمًا أولًا، قبل أي رجوع مبكر: الانتقال
    // لصفحة مضلعاتها جاهزة كان يرجع هنا بلا رفع، فلا يُبطل
    // تحميل الصفحة السابقة وتركّب مضلعاتها على الحالية
    // عند اكتماله، فتُنسخ آية غير المضغوطة (R-02).
    final generation = ++_loadGeneration;
    if (_hasRealPolygons) return;
    final pageNum = widget.pageNum;
    // قبل حسم مسار الجهاز لا شبكة: النسخة المحفوظة قد تكون
    // موجودة، والجلب الأعمى كان يفشل دون اتصال رغم وجودها.
    if (!widget.docsPathReady) return;
    try {
      List<MushafVersePolygon> parsed = const [];
      if (widget.docsPath.isNotEmpty) {
        final file = MushafDownloadEngine.polygonFile(widget.docsPath, pageNum);
        if (await file.exists()) {
          if (!_isCurrentLoad(generation, pageNum)) return;
          parsed = parseMushafVersePolygons(await file.readAsString());
        }
        // الناقص كالغائب (R-03): ملف محلي فيه بعض آيات
        // الصفحة كان يُقبل لمجرد أنه غير فارغ فلا يُجلب
        // الكامل أبدًا وآياته الغائبة لا تُضغط. نقص
        // التغطية يُعيد الجلب، والمحرك يستبدل الملف ذريًا
        // بالكامل المتحقق منه.
        if (!mushafPolygonsCoverPage(parsed, pageNum)) {
          if (!_isCurrentLoad(generation, pageNum)) return;
          final client = HttpClient()
            ..connectionTimeout = const Duration(seconds: 10);
          try {
            if (await MushafDownloadEngine.ensurePolygons(
              client,
              widget.docsPath,
              pageNum,
            )) {
              parsed = parseMushafVersePolygons(await file.readAsString());
            }
          } finally {
            client.close(force: true);
          }
        }
      }
      // بوابة أخيرة قبل القبول: ما لا يغطي آيات الصفحة
      // كلها (جلب فشل فوق ملف ناقص، أو ملف تبدّل أثناء
      // القراءة) لا يُخزَّن ولا يُعلَّم حقيقيًا؛ يبقى
      // البديل المؤقت عاملًا وتُعاد المحاولة عند الضغط.
      if (!mushafPolygonsCoverPage(parsed, pageNum)) parsed = const [];
      // الكاش بمفتاح صفحة التحميل نفسها دائمًا، حتى لو بطل
      // للعرض: نتيجته صالحة لصفحته عند العودة إليها.
      if (parsed.isNotEmpty) _cache[pageNum] = parsed;
      // بائت للعرض: لا تركيب على صفحة أخرى، ولا مسح لضغطة
      // معلّقة تخص الصفحة أو التحميل الأحدث.
      if (!mounted || !_isCurrentLoad(generation, pageNum)) return;
      if (parsed.isEmpty) {
        _pendingTap = null;
        return;
      }
      setState(() {
        _polygons = parsed;
        _hasRealPolygons = true;
      });
      final pending = _pendingTap;
      _pendingTap = null;
      if (pending != null) _selectAt(pending.$1, pending.$2);
    } catch (e) {
      if (_isCurrentLoad(generation, pageNum)) _pendingTap = null;
      debugPrint('mushaf polygons $pageNum: $e');
    }
  }

  void _selectAt(Offset local, Size display) {
    final hit = mushafVerseAtPoint(
      _polygons,
      widget.pageNum,
      local,
      display,
      mushafPageImageRect(display),
    );
    if (hit == null) {
      _selectedOnDown = false;
      if (_selected != null) setState(() => _selected = null);
      widget.onClearSelection();
      return;
    }
    _selectedOnDown = true;
    // التظليل والشريط أولًا في نفس الإطار، ثم إشعار القارئ.
    setState(() => _selected = (hit.surah, hit.verse));
    widget.onVerseLongPress(hit.surah, hit.verse);
  }

  Rect _displayBounds(MushafVersePolygon polygon, Size display) {
    final rect = mushafPolygonDisplayRect(
      widget.pageNum,
      display,
      mushafPageImageRect(display),
    );
    final space = mushafPolygonSpace(widget.pageNum);
    final bounds = polygon.bounds;
    return Rect.fromLTRB(
      rect.left + bounds.left / space.width * rect.width,
      rect.top + bounds.top / space.height * rect.height,
      rect.left + bounds.right / space.width * rect.width,
      rect.top + bounds.bottom / space.height * rect.height,
    );
  }

  @override
  Widget build(BuildContext context) {
    final paper = widget.isNight ? const Color(0xFF171512) : kMushafPaperLight;
    final image = widget.isLocal && widget.docsPath.isNotEmpty
        ? Image.file(
            MushafDownloadEngine.pageFile(widget.docsPath, widget.pageNum),
            fit: BoxFit.fill,
            errorBuilder: (_, _, _) => _networkImage(),
          )
        : _networkImage();
    return ColoredBox(
      color: paper,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final display = Size(constraints.maxWidth, constraints.maxHeight);
          final selected = _selected;
          MushafVersePolygon? selectedPolygon;
          if (selected != null) {
            for (final polygon in _polygons) {
              if (polygon.surah == selected.$1 &&
                  polygon.verse == selected.$2) {
                selectedPolygon = polygon;
                break;
              }
            }
          }
          final selectedRect = selectedPolygon == null
              ? null
              : _displayBounds(selectedPolygon, display);
          final toolbarBelow =
              selectedRect != null &&
              selectedRect.center.dy < display.height / 2;
          return SizedBox(
            width: display.width,
            height: display.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  // لمس خام بلا انتظار حسم إيماءة PageView، لكن
                  // بلا اختيار عند النزول: الضغط العادي للقراءة
                  // والتنقل لا يظلّل ولا يُظهر شريطًا، والتظليل
                  // والشريط للضغط المطوّل ثانية كاملة وحده.
                  // اهتزاز الإصبع الصغير لا يلغي الثانية،
                  // وتحريكه أو قلب الصفحة يلغيها.
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (event) {
                      if (_activePointer != null) {
                        // إصبع ثانٍ يلغي الضغط المطوّل، ورفع
                        // الأول بعده لا يُحسب ضغطًا عاديًا يصرف
                        // اختيارًا سابقًا.
                        _cancelLongPress();
                        _downAt = null;
                        return;
                      }
                      _activePointer = event.pointer;
                      _downAt = event.localPosition;
                      _selectedOnDown = false;
                      final downAt = event.localPosition;
                      final pointer = event.pointer;
                      _longPressTimer = Timer(const Duration(seconds: 1), () {
                        _longPressTimer = null;
                        if (!mounted || _activePointer != pointer) {
                          return;
                        }
                        if (!_hasRealPolygons) {
                          // اختيار بالبديل المؤقت، ثم إعادة
                          // تقييم نفس الموضع بالمضلعات
                          // الحقيقية لحظة وصولها حتى لا يثبت
                          // اختيار تقريبي خاطئ.
                          _pendingTap = (downAt, display);
                          _loadPolygons();
                        }
                        _selectAt(downAt, display);
                      });
                    },
                    onPointerMove: (event) {
                      if (event.pointer != _activePointer) return;
                      final down = _downAt;
                      if (down == null) return;
                      final delta = event.localPosition - down;
                      if (delta.distance > 24) _cancelLongPress();
                      if (delta.dx.abs() > 24 &&
                          delta.dx.abs() > delta.dy.abs() * 1.2) {
                        // قلب صفحة: لا اختيار يركب الصفحة
                        // التالية ولا شريط يزعج التنقل.
                        _selectedOnDown = false;
                        _pendingTap = null;
                        if (_selected != null) {
                          setState(() => _selected = null);
                        }
                        widget.onClearSelection();
                      }
                    },
                    onPointerUp: (event) {
                      if (event.pointer != _activePointer) return;
                      final down = _downAt;
                      final wasLongPress = _selectedOnDown;
                      _cancelLongPress();
                      _activePointer = null;
                      _downAt = null;
                      _selectedOnDown = false;
                      final isOrdinaryTap =
                          !wasLongPress &&
                          down != null &&
                          (event.localPosition - down).distance <= 24;
                      if (isOrdinaryTap) {
                        // ضغط عادي: لا تظليل للآية المضغوطة
                        // ولا شريط، ويصرف اختيارًا سابقًا
                        // فتعود الصفحة للقراءة الصافية.
                        _pendingTap = null;
                        if (_selected != null) {
                          setState(() => _selected = null);
                        }
                        widget.onClearSelection();
                      }
                    },
                    onPointerCancel: (event) {
                      if (event.pointer != _activePointer) return;
                      _cancelLongPress();
                      _activePointer = null;
                      _downAt = null;
                      _selectedOnDown = false;
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fromRect(
                          rect: mushafPageImageRect(display),
                          child: ColorFiltered(
                            // بياض الصورة يُدفَّأ ليلًا ونهارًا
                            // ليلتحم بلون خلفية التطبيق الورقي،
                            // فلا صفحة بيضاء فوق خلفية مصفرة.
                            colorFilter: ColorFilter.matrix(
                              widget.isNight
                                  ? const [
                                      0.72, 0.06, 0.02, 0, 12, //
                                      0.04, 0.60, 0.02, 0, 7, //
                                      0.02, 0.03, 0.40, 0, 2, //
                                      0, 0, 0, 1, 0,
                                    ]
                                  : const [
                                      1, 0, 0, 0, 0, //
                                      0, 0.972, 0, 0, 1, //
                                      0, 0, 0.902, 0, 5, //
                                      0, 0, 0, 1, 0,
                                    ],
                            ),
                            child: image,
                          ),
                        ),
                        if (selectedPolygon != null)
                          CustomPaint(
                            key: const Key('mushaf_verse_highlight'),
                            painter: _VerseHighlightPainter(
                              polygon: selectedPolygon,
                              pageNum: widget.pageNum,
                              imageRect: mushafPageImageRect(display),
                              color:
                                  const [
                                        Color(0xFFE58A3C),
                                        Color(0xFF7DBB9B),
                                        Color(0xFFD7A3B5),
                                      ][widget.highlightColorIndex.clamp(0, 2)]
                                      .withValues(
                                        alpha: widget.isNight ? 0.34 : 0.28,
                                      ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // إطارات أسماء السور المزخرفة داخل فجوة العنوان
                // نفسها بمواضع مضمّنة مقاسة، حتى لا تركب فوق
                // آية أو بسملة.
                // بلا شرط المضلعات المنزّلة: مواضع البدايات
                // مضمّنة، فالزخرفة حاضرة من أول إطار. وبلا
                // استثناء صفحتي الافتتاح: الفاتحة والبقرة
                // لهما إطارهما المحسوب بقياس صورتيهما،
                // فالبدايات الـ١١٤ كلها مزخرفة.
                for (final banner in mushafSurahBannersForPage(
                  widget.pageNum,
                  mushafPageImageRect(display),
                ))
                  Positioned.fromRect(
                    rect: banner.$2,
                    child: IgnorePointer(
                      child: _SurahNameBanner(
                        surah: banner.$1,
                        isNight: widget.isNight,
                      ),
                    ),
                  ),
                if (selected != null && selectedRect != null)
                  Positioned(
                    left: 10,
                    right: 10,
                    top: toolbarBelow
                        ? (selectedRect.bottom + 8).clamp(
                            0,
                            display.height - 64,
                          )
                        : null,
                    bottom: toolbarBelow
                        ? null
                        : (display.height - selectedRect.top + 8).clamp(
                            0,
                            display.height - 64,
                          ),
                    child: widget.toolbarBuilder(selected.$1, selected.$2),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _networkImage() {
    return Image.network(
      _mushafPageUrl(widget.pageNum),
      fit: BoxFit.fill,
      loadingBuilder: (_, child, progress) => progress == null
          ? child
          : const Center(child: CircularProgressIndicator()),
      errorBuilder: (_, _, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppLocalizations.of(context).mushafPageImageError,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

/// تظليل مضلع الآية نفسه بحلقاته، لا مستطيله الشامل: آية
/// متعددة الأسطر تتلون أسطرها فقط ولا تبتلع ما بينها.
class _VerseHighlightPainter extends CustomPainter {
  final MushafVersePolygon polygon;
  final int pageNum;
  final Rect imageRect;
  final Color color;

  const _VerseHighlightPainter({
    required this.polygon,
    required this.pageNum,
    required this.imageRect,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = mushafPolygonDisplayRect(pageNum, size, imageRect);
    final space = mushafPolygonSpace(pageNum);
    Offset map(Offset point) => Offset(
      rect.left + point.dx / space.width * rect.width,
      rect.top + point.dy / space.height * rect.height,
    );
    final paint = Paint()..color = color;
    for (final ring in polygon.rings) {
      if (ring.length < 3) continue;
      final path = Path()..moveTo(map(ring.first).dx, map(ring.first).dy);
      for (final point in ring.skip(1)) {
        final mapped = map(point);
        path.lineTo(mapped.dx, mapped.dy);
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_VerseHighlightPainter old) =>
      old.polygon != polygon ||
      old.color != color ||
      old.pageNum != pageNum ||
      old.imageRect != imageRect;
}

/// إطار اسم السورة المزخرف: حدّان ذهبيان ووردتان جانبيتان
/// والاسم بالتشكيل، بخلفية ورقية مطابقة لصفحة القراءة
/// فاتحة وداكنة، فيبدو جزءًا من الصفحة لا ملصقًا فوقها.
class _SurahNameBanner extends StatelessWidget {
  final int surah;
  final bool isNight;

  const _SurahNameBanner({required this.surah, required this.isNight});

  @override
  Widget build(BuildContext context) {
    final frame = isNight ? const Color(0xFFC9B083) : const Color(0xFF4A3B28);
    final inner = isNight ? const Color(0xFF8A6D43) : const Color(0xFF8A6D43);
    return Container(
      key: Key('mushaf_surah_banner_$surah'),
      decoration: BoxDecoration(
        color: isNight ? const Color(0xFF1D1915) : const Color(0xFFFDF6E3),
        border: Border.all(color: frame, width: 1.4),
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(
            color: frame.withValues(alpha: 0.35),
            blurRadius: 0,
            spreadRadius: -3,
            offset: const Offset(0, 0),
          ),
        ],
      ),
      child: Container(
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          border: Border.all(color: inner, width: 0.8),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(
          children: [
            const SizedBox(width: 10),
            Text(
              '❁',
              style: TextStyle(
                color: isNight
                    ? const Color(0xFFC9B083)
                    : const Color(0xFF6D5433),
                fontSize: 17,
                height: 1,
              ),
            ),
            Expanded(
              // حبر الاسم بالتشكيل مركزه أسفل مركز صندوق سطره
              // بنحو نقطة (قياس بكسلات: صندوق ٢٢ وحبره نازل
              // ٠٫٧٥)، فرفعة نقطة واحدة تُجلس الاسم بصريًا في
              // قلب الإطار لا نازلًا نحو حدّه السفلي. وFittedBox
              // يصغّر الاسم كله داخل الإطار مهما كبر خط النظام،
              // فلا يخرج حرف ولا تشكيل عن الحدّين.
              child: Transform.translate(
                offset: const Offset(0, -1),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    mushafVocalizedSurahTitle(surah),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: thalabVerseTextStyle(
                      color: isNight
                          ? const Color(0xFFF4EAD8)
                          : const Color(0xFF29241D),
                      fontSize: 19,
                      height: 1.15,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            Text(
              '❁',
              style: TextStyle(
                color: isNight
                    ? const Color(0xFFC9B083)
                    : const Color(0xFF6D5433),
                fontSize: 17,
                height: 1,
              ),
            ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}
