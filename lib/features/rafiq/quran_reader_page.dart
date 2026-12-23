part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

// صفحة المصحف المصوّرة العثمانية (مجمع الملك فهد) بكامل منطقة
// القراءة، وتحديد الآية بمضلعات Quran.ws (CC BY 4.0) من CDN
// الرسمي: ضغطة الآية تظلّلها في مكانها على الصورة ويظهر شريط
// اختصار شفاف فوقها أو تحتها (مشاركة/نسخ/استماع/تفسير/علامة).
// المضلعات تُجلب مرة لكل صفحة وتُحفظ على الجهاز.

const String _kMushafPolygonsBaseUrl =
    'https://cdn.quran.ws/svg/pages/v1.1.1/hafs-kfqc';

class _VersePolygon {
  final int surah;
  final int verse;
  final List<Rect> rects;
  const _VersePolygon(this.surah, this.verse, this.rects);
  Rect get bounds => rects.reduce((a, b) => a.expandToInclude(b));
}

List<Rect> _parsePolygonRects(String polygon) {
  final rects = <Rect>[];
  for (final chunk in polygon.split('Z')) {
    final nums = RegExp(r'-?\d+(?:\.\d+)?')
        .allMatches(chunk)
        .map((m) => double.parse(m.group(0)!))
        .toList();
    if (nums.length < 4) continue;
    var minX = nums[0], maxX = nums[0], minY = nums[1], maxY = nums[1];
    for (var i = 0; i + 1 < nums.length; i += 2) {
      if (nums[i] < minX) minX = nums[i];
      if (nums[i] > maxX) maxX = nums[i];
      if (nums[i + 1] < minY) minY = nums[i + 1];
      if (nums[i + 1] > maxY) maxY = nums[i + 1];
    }
    // مضلع متعدد الأسطر بصيغة نقاط متصلة: مستطيل واحد شامل
    // يكفي للتظليل واللمس على مستوى الآية.
    rects.add(Rect.fromLTRB(minX, minY, maxX, maxY));
  }
  return rects;
}

List<_VersePolygon> _parseVersePolygons(String jsonText) {
  final decoded = jsonDecode(jsonText);
  if (decoded is! List) return const [];
  final out = <_VersePolygon>[];
  for (final item in decoded) {
    if (item is! Map) continue;
    final surah = item['surahNumber'];
    final verse = item['ayahNumber'];
    final polygon = item['polygon'];
    if (surah is! int || verse is! int || polygon is! String) continue;
    final rects = _parsePolygonRects(polygon);
    if (rects.isNotEmpty) out.add(_VersePolygon(surah, verse, rects));
  }
  return out;
}

extension _QuranReaderScannedPage on _QuranPageReaderScreenState {
  Widget _buildScannedMushafPage(int pageNum) {
    return _ScannedMushafPage(
      pageNum: pageNum,
      isNight: _isNight,
      docsPath: _docsPath,
      isLocal: _localPages.contains(pageNum),
      highlightColorIndex: _highlightColorIndex,
      selected: _selectedVerse == null
          ? null
          : (_selectedVerse!.$1, _selectedVerse!.$2),
      onVerseTap: (surah, verse) {
        Haptics.selectionClick();
        setState(
          () => _selectedVerse = (
            surah,
            verse,
            quran.getVerse(surah, verse, verseEndSymbol: false),
          ),
        );
        _savePageVisit(pageNum, surah: surah, verse: verse);
      },
      onClearSelection: () => setState(() => _selectedVerse = null),
      toolbarBuilder: (surah, verse) => _verseToolbar(surah, verse),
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
      );
    }

    return Container(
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
  final bool isLocal;
  final int highlightColorIndex;
  final (int, int)? selected;
  final void Function(int surah, int verse) onVerseTap;
  final VoidCallback onClearSelection;
  final Widget Function(int surah, int verse) toolbarBuilder;

  const _ScannedMushafPage({
    required this.pageNum,
    required this.isNight,
    required this.docsPath,
    required this.isLocal,
    required this.highlightColorIndex,
    required this.selected,
    required this.onVerseTap,
    required this.onClearSelection,
    required this.toolbarBuilder,
  });

  @override
  State<_ScannedMushafPage> createState() => _ScannedMushafPageState();
}

class _ScannedMushafPageState extends State<_ScannedMushafPage> {
  static final Map<int, List<_VersePolygon>> _cache = {};
  List<_VersePolygon> _polygons = const [];

  /// جيل التحميل: نتيجة صفحة سابقة لا تصل بعد انتقال الصفحة
  /// فتغطي مضلعات الحالية أو تتركها فارغة بلا استجابة للمس.
  int _loadGeneration = 0;
  Offset? _downAt;
  bool _selectedOnDown = false;

  @override
  void initState() {
    super.initState();
    _loadPolygons();
  }

  @override
  void didUpdateWidget(_ScannedMushafPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // PageView يعيد استخدام العنصر لصفحة أخرى: بلا هذا كانت
    // مضلعات الصفحة الأولى تبقى أو تفرغ، فالضغط على الآية
    // لا يظلّل ولا يظهر شريط الاختصارات.
    if (oldWidget.pageNum != widget.pageNum ||
        (_polygons.isEmpty && oldWidget.docsPath != widget.docsPath)) {
      _polygons = _cache[widget.pageNum] ?? const [];
      _loadPolygons();
    }
  }

  Future<void> _loadPolygons() async {
    final pageNum = widget.pageNum;
    final generation = ++_loadGeneration;
    final cached = _cache[pageNum];
    if (cached != null && cached.isNotEmpty) {
      _polygons = cached;
      return;
    }
    try {
      String? text;
      File? cacheFile;
      if (widget.docsPath.isNotEmpty) {
        cacheFile = File(
          '${widget.docsPath}/mushaf_polygons_v1/page_$pageNum.json',
        );
        if (await cacheFile.exists()) {
          final cachedText = await cacheFile.readAsString();
          // كاش تالف/فارغ لا يحبس الصفحة بلا مضلعات للأبد:
          // يُتجاهل ويُجلب من المصدر من جديد.
          if (_parseVersePolygons(cachedText).isNotEmpty) text = cachedText;
        }
      }
      if (text == null) {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 10);
        try {
          final name = pageNum.toString().padLeft(3, '0');
          final req = await client
              .getUrl(Uri.parse('$_kMushafPolygonsBaseUrl/$name.json'))
              .timeout(const Duration(seconds: 15));
          final res = await req.close().timeout(const Duration(seconds: 20));
          if (res.statusCode != 200) {
            await res.drain<void>();
            return;
          }
          text = await res.transform(utf8.decoder).join();
        } finally {
          client.close(force: true);
        }
        if (cacheFile != null && text.length < 512 * 1024) {
          await cacheFile.parent.create(recursive: true);
          await cacheFile.writeAsString(text, flush: true);
        }
      }
      final parsed = _parseVersePolygons(text);
      if (parsed.isEmpty) return;
      _cache[pageNum] = parsed;
      if (mounted && generation == _loadGeneration) {
        setState(() => _polygons = parsed);
      }
    } catch (e) {
      debugPrint('mushaf polygons $pageNum: $e');
    }
  }

  /// فضاء إحداثيات المضلعات: صفحات عادية 342.5×547.46،
  /// وصفحتا الافتتاح مربعتان تقريبًا 242×242.
  Size get _space {
    var maxX = 0.0, maxY = 0.0;
    for (final p in _polygons) {
      final b = p.bounds;
      if (b.right > maxX) maxX = b.right;
      if (b.bottom > maxY) maxY = b.bottom;
    }
    if (maxX > 300) return const Size(342.5, 547.46);
    return const Size(242, 242);
  }

  _VersePolygon? _hitTest(Offset local, Size display) {
    final space = _space;
    final point = Offset(
      local.dx / display.width * space.width,
      local.dy / display.height * space.height,
    );
    _VersePolygon? nearest;
    var nearestDistance = double.infinity;
    for (final p in _polygons) {
      for (final rect in p.rects) {
        if (rect.contains(point)) return p;
        final center = rect.center;
        final d = (center - point).distance;
        if (d < nearestDistance) {
          nearestDistance = d;
          nearest = p;
        }
      }
    }
    // ضغطة قريبة من آية (هامش/إطار) تختار أقرب آية بدل لا شيء.
    return nearestDistance < 28 ? nearest : null;
  }

  @override
  Widget build(BuildContext context) {
    final paper = widget.isNight ? kMushafPaperNight : kMushafPaperLight;
    final image = widget.isLocal && widget.docsPath.isNotEmpty
        ? Image.file(
            File(
              '${widget.docsPath}/$kMushafPagesDirName/'
              'page_${widget.pageNum}.webp',
            ),
            fit: BoxFit.fill,
            errorBuilder: (_, _, _) => _networkImage(),
          )
        : _networkImage();
    return ColoredBox(
      color: paper,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final space = _space;
          // الصفحة تملأ العرض والفراغ كله عدا السطرين تحتها
          // (شريط الاختصارات خارج منطقة الصفحة). التمدد
          // الرأسي محدود بصفحتي الافتتاح المربعتين حتى لا
          // تتشوه حروفهما، وباقي الصفحات تملأ الارتفاع.
          // سطور الصفحة نفسها تمتد لتملأ منطقة القراءة كلها:
          // لا فراغ فوقها ولا تحتها ولا مطابقة ألوان فقط، حتى
          // صفحتا الفاتحة وبداية البقرة. المضلعات تُقاس على
          // نفس العرض والارتفاع فيبقى التظليل على الآية بالظبط.
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final display = Size(width, height);
          final selected = widget.selected;
          _VersePolygon? selectedPolygon;
          if (selected != null) {
            for (final p in _polygons) {
              if (p.surah == selected.$1 && p.verse == selected.$2) {
                selectedPolygon = p;
                break;
              }
            }
          }
          Rect? selectedRect;
          if (selectedPolygon != null) {
            final b = selectedPolygon.bounds;
            selectedRect = Rect.fromLTRB(
              b.left / space.width * width,
              b.top / space.height * height,
              b.right / space.width * width,
              b.bottom / space.height * height,
            );
          }
          final toolbarBelow =
              selectedRect != null && selectedRect.center.dy < height / 2;
          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    // لمس فوري بلا انتظار حسم إيماءة PageView:
                    // التظليل والشريط يظهران لحظة الضغط، وإن
                    // تحرك الإصبع لقلب الصفحة يُلغى الاختيار.
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (event) {
                        _downAt = event.localPosition;
                        _selectedOnDown = false;
                        if (_polygons.isEmpty) {
                          // أول ضغطة بعد فشل تحميل تعيد المحاولة
                          // بدل صمت دائم، والضغطة التالية تختار.
                          _loadPolygons();
                          return;
                        }
                        final hit = _hitTest(event.localPosition, display);
                        if (hit == null) {
                          widget.onClearSelection();
                        } else {
                          _selectedOnDown = true;
                          widget.onVerseTap(hit.surah, hit.verse);
                        }
                      },
                      onPointerMove: (event) {
                        final down = _downAt;
                        if (_selectedOnDown &&
                            down != null &&
                            (event.localPosition - down).distance > 18) {
                          _selectedOnDown = false;
                          widget.onClearSelection();
                        }
                      },
                      onPointerUp: (_) => _downAt = null,
                      onPointerCancel: (_) => _downAt = null,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // ليلًا تُدفأ الصفحة المصورة بفلتر هادئ
                          // فلا تلمع بيضاء فوق الخلفية الليلية،
                          // وتبقى حروفها واضحة.
                          if (widget.isNight)
                            ColorFiltered(
                              colorFilter: const ColorFilter.matrix([
                                0.72,
                                0.06,
                                0.02,
                                0,
                                12,
                                0.04,
                                0.60,
                                0.02,
                                0,
                                7,
                                0.02,
                                0.03,
                                0.40,
                                0,
                                2,
                                0,
                                0,
                                0,
                                1,
                                0,
                              ]),
                              child: image,
                            )
                          else
                            image,
                          if (selectedPolygon != null)
                            CustomPaint(
                              painter: _VerseHighlightPainter(
                                rects: selectedPolygon.rects,
                                space: space,
                                color:
                                    const [
                                          Color(0xFFE58A3C),
                                          Color(0xFF7DBB9B),
                                          Color(0xFFD7A3B5),
                                        ][widget.highlightColorIndex.clamp(
                                          0,
                                          2,
                                        )]
                                        .withValues(
                                          alpha: widget.isNight ? 0.34 : 0.28,
                                        ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (selected != null && selectedRect != null)
                    Positioned(
                      left: 10,
                      right: 10,
                      top: toolbarBelow
                          ? (selectedRect.bottom + 8).clamp(0, height - 64)
                          : null,
                      bottom: toolbarBelow
                          ? null
                          : (height - selectedRect.top + 8).clamp(
                              0,
                              height - 64,
                            ),
                      child: widget.toolbarBuilder(selected.$1, selected.$2),
                    ),
                ],
              ),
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

class _VerseHighlightPainter extends CustomPainter {
  final List<Rect> rects;
  final Size space;
  final Color color;
  const _VerseHighlightPainter({
    required this.rects,
    required this.space,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final rect in rects) {
      final scaled = Rect.fromLTRB(
        rect.left / space.width * size.width,
        rect.top / space.height * size.height,
        rect.right / space.width * size.width,
        rect.bottom / space.height * size.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(scaled, const Radius.circular(4)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_VerseHighlightPainter old) =>
      old.rects != rects || old.color != color || old.space != space;
}
