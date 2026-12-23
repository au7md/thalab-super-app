part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// محرر كارت مشاركة الآية والتفسير.

extension _QuranReaderShare on _QuranPageReaderScreenState {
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
        docsPath: _docsPath,
        isNight: _isNight,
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

  /// مسار مستندات التطبيق لتحميل تفسير الآية اختياريًا داخل
  /// المحرر نفسه، فتفتح المشاركة فورًا بلا انتظار.
  final String docsPath;

  /// وضع المصحف الحالي حتى لا يظهر المحرر بثيم التطبيق المخالف.
  final bool isNight;

  const _VerseShareEditor({
    required this.surahNum,
    required this.verseNum,
    required this.verseText,
    this.docsPath = '',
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
  bool _showSurahTitle = true;
  bool _includeTafsir = false;
  String? _tafsirText;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadEditorPrefs();
    loadTafsirText(widget.docsPath, widget.surahNum, widget.verseNum).then((
      text,
    ) {
      if (mounted && text != null) setState(() => _tafsirText = text);
    });
  }

  @override
  void dispose() {
    // آخر تخصيص هو ما يفتح به المحرر المرة القادمة.
    _saveEditorPrefs();
    super.dispose();
  }

  /// استرجاع آخر قالب/مقاس/تنسيق اختاره المستخدم
  /// (SharedPreferences نفس آلية بقية رفيق)، بقصّ أي قيمة
  /// شاذة لحدود المحرر فلا يكسر مفتاح قديم العرض.
  Future<void> _loadEditorPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _template = (prefs.getInt('mushaf_card_template') ?? 0).clamp(
        0,
        _visibleTemplates - 1,
      );
      _size = (prefs.getInt('mushaf_card_size') ?? 0).clamp(
        0,
        _visibleSizes - 1,
      );
      _fontSize = (prefs.getDouble('mushaf_card_font') ?? 25.0).clamp(
        18.0,
        34.0,
      );
      _lineHeight = (prefs.getDouble('mushaf_card_line') ?? 2.0).clamp(
        1.6,
        2.4,
      );
      _padding = (prefs.getDouble('mushaf_card_padding') ?? 24.0).clamp(
        12.0,
        44.0,
      );
      _align = (prefs.getInt('mushaf_card_align') ?? 0).clamp(0, 2);
      _frame = prefs.getBool('mushaf_card_frame') ?? true;
      _medallion = prefs.getBool('mushaf_card_medallion') ?? true;
      _showRef = prefs.getBool('mushaf_card_show_ref') ?? true;
      _showApp = prefs.getBool('mushaf_card_show_app') ?? true;
      _showSurahTitle = prefs.getBool('mushaf_card_show_surah') ?? true;
    });
  }

  Future<void> _saveEditorPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('mushaf_card_template', _template);
      await prefs.setInt('mushaf_card_size', _size);
      await prefs.setDouble('mushaf_card_font', _fontSize);
      await prefs.setDouble('mushaf_card_line', _lineHeight);
      await prefs.setDouble('mushaf_card_padding', _padding);
      await prefs.setInt('mushaf_card_align', _align);
      await prefs.setBool('mushaf_card_frame', _frame);
      await prefs.setBool('mushaf_card_medallion', _medallion);
      await prefs.setBool('mushaf_card_show_ref', _showRef);
      await prefs.setBool('mushaf_card_show_app', _showApp);
      await prefs.setBool('mushaf_card_show_surah', _showSurahTitle);
    } catch (e) {
      debugPrint('verse card prefs save: $e');
    }
  }

  static const _ratios = [1.0, 4 / 5, 9 / 16, 16 / 9];

  /// ما يعرضه صف الاختصارات فعلًا: أربعة قوالب وثلاثة
  /// مقاسات. قالب/مقاس محفوظ قديم خارجها (٥/٦ أو ١٦:٩)
  /// يُقصّ لآخر اختيار ظاهر، فلا يفتح المحرر بلا اختيار
  /// مرئي يطابق الكارت المعروض.
  static const _visibleTemplates = 6;
  static const _visibleSizes = 4;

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
    _showSurahTitle = true;
    _includeTafsir = false;
  });

  /// التقاط الكارت PNG. سبب «تعذّر» الدائم قبلًا: المعاينة
  /// كانت أول عنصر في ListView طويلة، فعند التمرير لأسفل حتى
  /// زري المشاركة/الحفظ تُفكَّك المعاينة خارج الشاشة فيصير
  /// مفتاحها بلا سياق ويرجع الالتقاط null دائمًا (والمشاركة
  /// بلا أي رسالة). الآن المعاينة ثابتة ظاهرة دائمًا فيبقى
  /// حدّها مركّبًا ومرسومًا، وننتظر نهاية الإطار قبل الالتقاط
  /// حتى لا نلتقط حدًّا يحتاج رسمًا بعد تغييرٍ للتوّ، ونقصّ
  /// البايتات بحدود ByteData الصحيحة لا المخزن كله.
  Future<Uint8List?> _capturePngBytes() async {
    // محاولتان: الثانية بعد إطار إضافي وبدقة أقل قليلًا،
    // فلا يرى المستخدم «تعذّر» بسبب حدّ كان يحتاج رسمًا
    // أو ذاكرة صورة كبيرة لحظة الالتقاط الأولى.
    for (var attempt = 0; attempt < 2; attempt++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return null;
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null || !boundary.hasSize || boundary.size.isEmpty) {
        debugPrint('verse card capture: boundary unavailable');
        continue;
      }
      try {
        final longest = boundary.size.longestSide;
        final pixelRatio = attempt == 0
            ? (1440 / longest).clamp(1.5, 3.0)
            : 2.0;
        final image = await boundary.toImage(pixelRatio: pixelRatio);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          if (data != null) {
            return data.buffer.asUint8List(
              data.offsetInBytes,
              data.lengthInBytes,
            );
          }
        } finally {
          image.dispose();
        }
      } catch (e) {
        debugPrint('verse card capture attempt $attempt: $e');
      }
    }
    return null;
  }

  /// ملف مؤقت للمشاركة (يصل إليه مزوّد ملفات المشاركة دائمًا).
  Future<File?> _capturePngFile() async {
    final bytes = await _capturePngBytes();
    if (bytes == null) return null;
    final base = await getTemporaryDirectory();
    final cards = Directory('${base.path}/verse_cards');
    if (!await cards.exists()) await cards.create(recursive: true);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File(
      '${cards.path}/verse_${widget.surahNum}'
      '_${widget.verseNum}_$stamp.png',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// نسخ نص الكارت: الآية بين قوسيها مع مرجعها، أو نص
  /// التفسير مع مرجعه وسطر نسبته — بلا صورة.
  Future<void> _copyCardText() async {
    final l10n = AppLocalizations.of(context);
    final ref = l10n.mushafVerseRef(
      quran.getSurahNameArabic(widget.surahNum),
      widget.verseNum,
    );
    final text = !_includeTafsir || _tafsirText == null
        ? '﴿${widget.verseText}﴾\n— $ref'
        : '﴿${widget.verseText}﴾\n\n$_tafsirText\n— $ref\n${l10n.mushafTafsirRights}';
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.verseCopiedToast)));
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
      final file = await _capturePngFile();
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

  /// حفظ فعلي في معرض الجهاز (Pictures/Thalab) بنفس نمط
  /// حفظ QR ومحرر الصور في التطبيق: photo_manager الموجودة
  /// أصلًا في pubspec. قبلًا كان «الحفظ» يكتب داخل مستندات
  /// التطبيق فلا يراه المستخدم في معرضه أبدًا رغم رسالة
  /// النجاح. رفض الصلاحية أو فشل الإدراج = رسالة فشل صادقة.
  Future<void> _saveCard() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      if (!permission.isAuth && !permission.hasAccess) {
        if (mounted) _cardFailedSnack();
        return;
      }
      final bytes = await _capturePngBytes();
      if (!mounted) return;
      if (bytes == null) {
        _cardFailedSnack();
        return;
      }
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final name =
          'Thalab_Verse_${widget.surahNum}_${widget.verseNum}_$stamp.png';
      // saveImage بيرجع AssetEntity غير قابل للـnull ويرمي
      // عند الفشل، فالفشل يوصل للـcatch تحت برسالة صادقة.
      await PhotoManager.editor.saveImage(
        bytes,
        filename: name,
        title: name,
        relativePath: 'Pictures/Thalab',
      );
      if (!mounted) return;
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

  /// أكبر حجم خط (حتى [baseSize] الذي اختاره المستخدم) يسع
  /// به [text] داخل [maxWidth]×[maxHeight] فعلًا، بالقياس
  /// بنفس الخط والتباعد والمحاذاة المعروضة. آية طويلة
  /// (الكرسي، أطول آية) أو تفسير طويل كانا يُقصّان بصمت
  /// داخل الكارت؛ الآن يصغر الخط بقدر الحاجة فقط. الحد
  /// الأدنى ٩، وما لا يسع حتى عنده يكمّله FittedBox في
  /// العرض تصغيرًا متناسبًا فلا يُقصّ حرف أبدًا.
  double _fitFontSize({
    required String text,
    required TextStyle Function(double fontSize) styleFor,
    required double baseSize,
    required double maxWidth,
    required double maxHeight,
    required TextAlign align,
    required TextDirection direction,
  }) {
    bool fits(double fontSize) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: styleFor(fontSize)),
        textAlign: align,
        textDirection: direction,
      )..layout(maxWidth: maxWidth);
      final ok = painter.height <= maxHeight;
      painter.dispose();
      return ok;
    }

    if (fits(baseSize)) return baseSize;
    var low = 9.0;
    var high = baseSize;
    for (var i = 0; i < 10; i++) {
      final mid = (low + high) / 2;
      if (fits(mid)) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return low;
  }

  Widget _preview(AppLocalizations l10n) {
    final (colors, ink, accent) = _templates[_template];
    final align = switch (_align) {
      1 => TextAlign.start,
      2 => TextAlign.justify,
      _ => TextAlign.center,
    };
    final card = Container(
      key: const Key('mushaf_share_card_new'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(28),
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
            // كارت مشاركة جديد: قوس علوي هادئ يحمل اسم السورة،
            // والآية تحته في قلب الكارت، وتذييل حبة واحدة.
            if (_showSurahTitle)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(90),
                    bottom: Radius.circular(18),
                  ),
                  border: Border.all(color: accent.withValues(alpha: 0.55)),
                  color: accent.withValues(alpha: 0.08),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    l10n.mushafSurahTitle(
                      quran.getSurahNameArabic(widget.surahNum),
                    ),
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: accent,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Expanded(
              // آية طويلة أو تفسير طويل: الخط يصغر بالقياس
              // الفعلي حتى يسع النص كاملًا داخل الكارت،
              // وFittedBox ضمان أخير ضد أي قصّ. قبلًا كانت
              // الآية داخل تمرير ممنوع الحركة فيُقصّ أعلاها
              // وأسفلها بصمت في المعاينة والصورة الملتقطة.
              child: LayoutBuilder(
                builder: (boxContext, box) {
                  final includeTafsir = _includeTafsir && _tafsirText != null;
                  final text = includeTafsir
                      ? '${widget.verseText}\n\n$_tafsirText'
                      : widget.verseText;
                  TextStyle styleFor(double fontSize) => GoogleFonts.amiriQuran(
                    color: ink,
                    fontSize: fontSize,
                    height: includeTafsir ? 1.75 : _lineHeight,
                  );
                  final fitted = _fitFontSize(
                    text: text,
                    styleFor: styleFor,
                    baseSize: includeTafsir ? _fontSize * 0.72 : _fontSize,
                    maxWidth: box.maxWidth,
                    maxHeight: box.maxHeight,
                    align: align,
                    direction: Directionality.of(boxContext),
                  );
                  return Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: box.maxWidth,
                        child: Text(
                          text,
                          textAlign: align,
                          style: styleFor(fitted),
                        ),
                      ),
                    ),
                  );
                },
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
            if (_includeTafsir && _tafsirText != null) ...[
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.mushafTafsirRights,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: accent.withValues(alpha: 0.9),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (_showRef || _showApp) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: accent.withValues(alpha: 0.4)),
                  color: accent.withValues(alpha: 0.07),
                ),
                child: Directionality(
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
                                          widget.surahNum,
                                        ),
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
          for (var i = 0; i < _visibleTemplates; i++) ...[
            Semantics(
              button: true,
              selected: _template == i,
              label:
                  '${l10n.mushafCardTemplate} '
                  '${_uiDigits(context, '${i + 1}')}',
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

  Widget _groupTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 10, 2, 6),
    child: Text(
      title,
      style: TextStyle(
        color: _editorInk,
        fontSize: 14,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  Widget _controlsCard(List<Widget> children) => Container(
    decoration: BoxDecoration(
      color: _editorCard,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: ThalabPalette.gold.withValues(alpha: 0.35)),
    ),
    child: Material(
      color: Colors.transparent,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );

  Widget _switchRow({
    Key? key,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) => SwitchListTile(
    key: key,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    dense: true,
    title: Text(
      title,
      style: TextStyle(
        color: _editorInk,
        fontSize: 14,
        fontWeight: FontWeight.w900,
      ),
    ),
    subtitle: subtitle == null
        ? null
        : Text(subtitle, style: TextStyle(color: _editorMuted, fontSize: 11.5)),
    activeThumbColor: const Color(0xFF255C49),
    value: value,
    onChanged: onChanged,
  );

  Widget _sliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
    child: Row(
      children: [
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: TextStyle(
              color: _editorInk,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    ),
  );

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
                  key: const Key('mushaf_share_controls'),
                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                  children: [
                    _groupTitle(l10n.mushafCardElementsGroup),
                    _controlsCard([
                      _switchRow(
                        key: const Key('mushaf_share_include_tafsir'),
                        title: l10n.mushafCardAddTafsir,
                        subtitle: l10n.mushafCardAddTafsirSub,
                        value: _includeTafsir,
                        onChanged: _tafsirText == null
                            ? null
                            : (v) => setState(() => _includeTafsir = v),
                      ),
                      _switchRow(
                        title: l10n.mushafCardShowApp,
                        value: _showApp,
                        onChanged: (v) => setState(() => _showApp = v),
                      ),
                      _switchRow(
                        title: l10n.mushafCardShowRef,
                        value: _showRef,
                        onChanged: (v) => setState(() => _showRef = v),
                      ),
                      _switchRow(
                        title: l10n.mushafQuranTitle,
                        value: _showSurahTitle,
                        onChanged: (v) => setState(() => _showSurahTitle = v),
                      ),
                      _switchRow(
                        title: l10n.mushafCardGoldFrame,
                        value: _frame,
                        onChanged: (v) => setState(() => _frame = v),
                      ),
                      _switchRow(
                        title: l10n.mushafCardMedallion,
                        value: _medallion,
                        onChanged: (v) => setState(() => _medallion = v),
                      ),
                    ]),
                    _groupTitle(l10n.mushafCardTextGroup),
                    _controlsCard([
                      _sliderRow(
                        label: l10n.mushafCardFontSize,
                        value: _fontSize,
                        min: 18,
                        max: 34,
                        divisions: 16,
                        onChanged: (v) => setState(() => _fontSize = v),
                      ),
                      _sliderRow(
                        label: l10n.mushafCardLineHeight,
                        value: _lineHeight,
                        min: 1.6,
                        max: 2.4,
                        divisions: 8,
                        onChanged: (v) => setState(() => _lineHeight = v),
                      ),
                      _sliderRow(
                        label: l10n.mushafCardPadding,
                        value: _padding,
                        min: 12,
                        max: 44,
                        divisions: 16,
                        onChanged: (v) => setState(() => _padding = v),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.mushafCardAlign,
                                style: TextStyle(
                                  color: _editorInk,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            for (final (i, label) in [
                              (0, l10n.mushafAlignCenter),
                              (1, l10n.mushafAlignStart),
                              (2, l10n.mushafAlignJustify),
                            ])
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 6,
                                ),
                                child: ChoiceChip(
                                  label: Text(label),
                                  selected: _align == i,
                                  onSelected: (_) => setState(() => _align = i),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF255C49),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _busy ? null : _shareCard,
                      icon: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                              ),
                            )
                          : const Icon(Icons.share_rounded),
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
                  const SizedBox(width: 10),
                  IconButton.outlined(
                    tooltip: l10n.mushafCardCopyText,
                    style: IconButton.styleFrom(
                      foregroundColor: _editorInk,
                      side: BorderSide(
                        color: ThalabPalette.orange.withValues(alpha: 0.45),
                      ),
                      minimumSize: const Size(52, 52),
                    ),
                    onPressed: _busy ? null : _copyCardText,
                    icon: const Icon(Icons.copy_rounded),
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
