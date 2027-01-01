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

/// محرر كارت مشاركة الآية: معاينة حية ثابتة أعلى،
/// والتخصيص أسفلها في ٣ مجموعات موسومة (القالب والمقاس/
/// النص/العناصر): ٦ قوالب بأسمائها، ٤ مقاسات، حجم خط
/// وتباعد وحشوة واستدارة زوايا ومحاذاة بعرض كامل، لون
/// خط الآية ولون الإطار والزخرفة، إطار وميدالية رقم
/// الآية، إظهار المرجع واسم التطبيق وعنوان السورة،
/// ومشاركة/حفظ/نسخ بأزرار موسومة وإعادة ضبط. كل عنصر
/// ظاهر يؤثر فعلًا في المعاينة والصورة الملتقطة.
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

  /// لون خط الآية ولون الزخرفة (إطار/ميدالية/عناوين):
  /// ‎-1 يعني لون القالب نفسه، وغيره فهرس في لوحة ألوان
  /// المحرر. واستدارة زوايا الكارت. كلها تؤثر في
  /// المعاينة والصورة الملتقطة وتُحفظ كغيرها.
  int _inkChoice = -1;
  int _accentChoice = -1;
  double _cornerRadius = 28;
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
      _inkChoice = (prefs.getInt('mushaf_card_ink') ?? -1).clamp(
        -1,
        _inkPalette.length - 1,
      );
      _accentChoice = (prefs.getInt('mushaf_card_accent') ?? -1).clamp(
        -1,
        _accentPalette.length - 1,
      );
      _cornerRadius = (prefs.getDouble('mushaf_card_radius') ?? 28.0).clamp(
        0.0,
        44.0,
      );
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
      await prefs.setInt('mushaf_card_ink', _inkChoice);
      await prefs.setInt('mushaf_card_accent', _accentChoice);
      await prefs.setDouble('mushaf_card_radius', _cornerRadius);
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

  /// أسماء القوالب الستة كما تظهر للمستخدم، فلا دوائر
  /// ملوّنة بلا كلام يعرف به ما يختاره.
  static const _templateNamesAr = [
    'عاجي ذهبي',
    'أخضر هادئ',
    'ليلي بنفسجي',
    'أبيض نقي',
    'وردي هادئ',
    'نعناعي',
  ];
  static const _templateNamesEn = [
    'Golden ivory',
    'Calm green',
    'Violet night',
    'Pure white',
    'Calm rose',
    'Mint',
  ];

  /// لوحتا لون خط الآية ولون الزخرفة؛ الاختيار الأول
  /// دائمًا «لون القالب» في المحرر نفسه.
  static const _inkPalette = <Color>[
    Color(0xFF2B2118),
    Color(0xFF1F352B),
    Color(0xFF2A1F4D),
    Color(0xFF5B2C14),
    Color(0xFF7A1F1F),
    Color(0xFFF7EEE5),
  ];
  static const _accentPalette = <Color>[
    Color(0xFFC9A24B),
    Color(0xFF3E7D64),
    Color(0xFFB83A18),
    Color(0xFF5A6AB0),
    Color(0xFFB85C5C),
    Color(0xFF2A8A7D),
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
    _inkChoice = -1;
    _accentChoice = -1;
    _cornerRadius = 28;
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
    final (colors, templateInk, templateAccent) = _templates[_template];
    final ink = _inkChoice >= 0 ? _inkPalette[_inkChoice] : templateInk;
    final accent = _accentChoice >= 0
        ? _accentPalette[_accentChoice]
        : templateAccent;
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
        borderRadius: BorderRadius.circular(_cornerRadius),
        border: _frame ? Border.all(color: accent, width: 2) : null,
      ),
      child: Container(
        margin: EdgeInsets.all(_frame ? 6 : 0),
        decoration: _frame
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(
                  (_cornerRadius - 13).clamp(0.0, 44.0),
                ),
                border: Border.all(color: accent.withValues(alpha: 0.55)),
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
                  TextStyle styleFor(double fontSize) => thalabVerseTextStyle(
                    color: ink,
                    fontSize: fontSize,
                    height: includeTafsir ? _lineHeight * 0.88 : _lineHeight,
                  );
                  final fitted = _fitFontSize(
                    text: text,
                    styleFor: styleFor,
                    baseSize: includeTafsir ? _fontSize * 0.72 : _fontSize,
                    maxWidth: box.maxWidth,
                    maxHeight: box.maxHeight,
                    align: align,
                    // نص الآية عربي دائمًا: اتجاهه يمين-ليسار
                    // ولو كانت واجهة التطبيق إنجليزية، فتبقى
                    // «يمين» يمينًا فعلًا في المعاينة والصورة.
                    direction: TextDirection.rtl,
                  );
                  return Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: box.maxWidth,
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Text(
                            text,
                            textAlign: align,
                            style: styleFor(fitted),
                          ),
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
                    fontSize: 11,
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

  /// شبكة القوالب الستة بأسمائها: كل قالب عيّنة ملوّنة
  /// باسمه تحتها وعلامة صح على المختار، فلا دوائر شكل
  /// فقط لا يعرف المستخدم ما تعنيه.
  Widget _templateGrid(bool arabic) {
    Widget tile(int i) {
      final selected = _template == i;
      final name = arabic ? _templateNamesAr[i] : _templateNamesEn[i];
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: name,
          child: InkWell(
            key: Key('mushaf_share_template_$i'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _template = i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                children: [
                  Container(
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: _templates[i].$1,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? ThalabPalette.orange
                            : _templates[i].$3.withValues(alpha: 0.55),
                        width: selected ? 2.4 : 1.2,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_circle_rounded,
                            size: 20,
                            color: _templates[i].$3,
                          )
                        : null,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _editorInk,
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      child: Column(
        children: [
          Row(children: [tile(0), tile(1), tile(2)]),
          Row(children: [tile(3), tile(4), tile(5)]),
        ],
      ),
    );
  }

  /// مقاسات الكارت الأربعة حبّات موسومة بعلامة اختيار،
  /// تلتفّ لسطر ثانٍ عند ضيق الشاشة بدل قصّ الكلام.
  Widget _sizeRow(AppLocalizations l10n) {
    final sizeLabels = [
      _uiDigits(context, l10n.mushafSizeSquare),
      _uiDigits(context, l10n.mushafSizePost),
      _uiDigits(context, l10n.mushafSizeStory),
      _uiDigits(context, l10n.mushafSizeWide),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < sizeLabels.length; i++)
            ChoiceChip(
              key: Key('mushaf_share_size_$i'),
              label: Text(sizeLabels[i]),
              labelStyle: TextStyle(
                color: _editorInk,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
              backgroundColor: _editorCard,
              side: BorderSide(
                color: ThalabPalette.orange.withValues(alpha: 0.4),
              ),
              selected: _size == i,
              selectedColor: ThalabPalette.orange.withValues(alpha: 0.24),
              onSelected: (_) => setState(() => _size = i),
            ),
        ],
      ),
    );
  }

  /// صف ألوان موسوم: «تلقائي» (لون القالب) ثم دوائر
  /// الألوان، والمختار بعلامة صح وإطار واضح.
  Widget _colorRow({
    required String keyPrefix,
    required String label,
    required int choice,
    required List<Color> palette,
    required ValueChanged<int> onChanged,
    required bool arabic,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            color: _editorInk,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              key: Key('${keyPrefix}_auto'),
              label: Text(arabic ? 'تلقائي' : 'Auto'),
              labelStyle: TextStyle(
                color: _editorInk,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
              backgroundColor: _editorCard,
              side: BorderSide(
                color: ThalabPalette.orange.withValues(alpha: 0.4),
              ),
              selected: choice < 0,
              selectedColor: ThalabPalette.orange.withValues(alpha: 0.24),
              onSelected: (_) => onChanged(-1),
            ),
            for (var i = 0; i < palette.length; i++)
              Semantics(
                button: true,
                selected: choice == i,
                label: '$label ${i + 1}',
                child: InkWell(
                  key: Key('${keyPrefix}_$i'),
                  customBorder: const CircleBorder(),
                  onTap: () => onChanged(i),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette[i],
                      border: Border.all(
                        color: choice == i
                            ? ThalabPalette.orange
                            : _editorMuted.withValues(alpha: 0.45),
                        width: choice == i ? 2.6 : 1.2,
                      ),
                    ),
                    child: choice == i
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: palette[i].computeLuminance() > 0.5
                                ? const Color(0xFF2B2118)
                                : Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _groupTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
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

  /// منزلق موسوم فوقه اسمه وقيمته الحالية، والمنزلق
  /// نفسه بعرض البطاقة كله — لا عمود اسم ضيق يقصّ
  /// الكلام أو يكسره حرفًا حرفًا.
  Widget _sliderRow({
    required Key key,
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: _editorInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: ThalabPalette.orange.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                _uiDigits(context, valueText),
                style: TextStyle(
                  color: _editorInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        Slider(
          key: key,
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    ),
  );

  /// محاذاة الآية: الاسم في سطر وحده بعرض كامل، وتحتة
  /// ثلاثة اختيارات متساوية بأيقونة وكلام — إصلاح كسر
  /// «محاذاة الآية» عموديًا حرفًا حرفًا في الصف القديم
  /// الذي حشر الاسم بجانب الحبّات الثلاث.
  Widget _alignRow(AppLocalizations l10n) {
    final options = [
      (0, l10n.mushafAlignCenter, Icons.format_align_center_rounded),
      (1, l10n.mushafAlignStart, Icons.format_align_right_rounded),
      (2, l10n.mushafAlignJustify, Icons.format_align_justify_rounded),
    ];
    return Padding(
      key: const Key('mushaf_share_align'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.mushafCardAlign,
            style: TextStyle(
              color: _editorInk,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, label, icon) in options) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: _align == i,
                    label: label,
                    child: InkWell(
                      key: Key('mushaf_share_align_$i'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _align = i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _align == i
                              ? ThalabPalette.orange.withValues(alpha: 0.2)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: ThalabPalette.orange.withValues(
                              alpha: _align == i ? 0.85 : 0.35,
                            ),
                            width: _align == i ? 1.6 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(icon, size: 19, color: _editorInk),
                            const SizedBox(height: 3),
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _editorInk,
                                fontSize: 12,
                                fontWeight: _align == i
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    // تنظيم ثابت: العنوان والكارت وشريط الإجراءات ظاهرون
    // دائمًا، وأدوات التخصيص وحدها تمرّ أسفل الكارت في
    // ثلاث مجموعات موسومة (القالب والمقاس/النص/العناصر) —
    // فلا يختفي الكارت أثناء أي تغيير وترى النتيجة
    // مباشرة، ويبقى حدّ الالتقاط مركّبًا للمشاركة والحفظ.
    // كل عنصر ظاهر هنا يعمل فعلًا في المعاينة والصورة.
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
                  TextButton.icon(
                    key: const Key('mushaf_share_reset'),
                    onPressed: _reset,
                    icon: Icon(
                      Icons.restart_alt_rounded,
                      size: 18,
                      color: _editorMuted,
                    ),
                    label: Text(
                      l10n.mushafCardReset,
                      style: TextStyle(
                        color: _editorMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: _editorInk),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _preview(l10n),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(
                  key: const Key('mushaf_share_controls'),
                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                  children: [
                    _groupTitle(
                      arabic ? 'القالب والمقاس' : 'Template and size',
                    ),
                    _controlsCard([
                      _templateGrid(arabic),
                      Divider(
                        height: 1,
                        color: _editorMuted.withValues(alpha: 0.25),
                      ),
                      _sizeRow(l10n),
                    ]),
                    _groupTitle(l10n.mushafCardTextGroup),
                    _controlsCard([
                      _sliderRow(
                        key: const Key('mushaf_share_font_slider'),
                        label: l10n.mushafCardFontSize,
                        valueText: '${_fontSize.round()}',
                        value: _fontSize,
                        min: 18,
                        max: 34,
                        divisions: 16,
                        onChanged: (v) => setState(() => _fontSize = v),
                      ),
                      _sliderRow(
                        key: const Key('mushaf_share_line_slider'),
                        label: l10n.mushafCardLineHeight,
                        valueText: '×${_lineHeight.toStringAsFixed(1)}',
                        value: _lineHeight,
                        min: 1.6,
                        max: 2.4,
                        divisions: 8,
                        onChanged: (v) => setState(() => _lineHeight = v),
                      ),
                      _sliderRow(
                        key: const Key('mushaf_share_padding_slider'),
                        label: l10n.mushafCardPadding,
                        valueText: '${_padding.round()}',
                        value: _padding,
                        min: 12,
                        max: 44,
                        divisions: 16,
                        onChanged: (v) => setState(() => _padding = v),
                      ),
                      _sliderRow(
                        key: const Key('mushaf_share_radius_slider'),
                        label: arabic
                            ? 'استدارة زوايا الكارت'
                            : 'Card corner radius',
                        valueText: '${_cornerRadius.round()}',
                        value: _cornerRadius,
                        min: 0,
                        max: 44,
                        divisions: 22,
                        onChanged: (v) => setState(() => _cornerRadius = v),
                      ),
                      _alignRow(l10n),
                      Divider(
                        height: 1,
                        color: _editorMuted.withValues(alpha: 0.25),
                      ),
                      _colorRow(
                        keyPrefix: 'mushaf_share_ink',
                        label: arabic ? 'لون خط الآية' : 'Verse text color',
                        choice: _inkChoice,
                        palette: _inkPalette,
                        onChanged: (v) => setState(() => _inkChoice = v),
                        arabic: arabic,
                      ),
                      _colorRow(
                        keyPrefix: 'mushaf_share_accent',
                        label: arabic
                            ? 'لون الإطار والزخرفة'
                            : 'Frame and ornament color',
                        choice: _accentChoice,
                        palette: _accentPalette,
                        onChanged: (v) => setState(() => _accentChoice = v),
                        arabic: arabic,
                      ),
                      const SizedBox(height: 10),
                    ]),
                    _groupTitle(l10n.mushafCardElementsGroup),
                    _controlsCard([
                      _switchRow(
                        key: const Key('mushaf_share_include_tafsir'),
                        title: l10n.mushafCardAddTafsir,
                        // غير متاح لهذه الآية الآن: السبب ظاهر
                        // بدل مفتاح معطّل بلا تفسير يبدو شكليًا.
                        subtitle: _tafsirText == null
                            ? (arabic
                                  ? 'التفسير غير متاح لهذه الآية الآن'
                                  : 'Tafsir is not available for this verse yet')
                            : l10n.mushafCardAddTafsirSub,
                        value: _includeTafsir && _tafsirText != null,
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
                        title: arabic
                            ? 'عنوان السورة أعلى الكارت'
                            : 'Surah title at the top',
                        value: _showSurahTitle,
                        onChanged: (v) => setState(() => _showSurahTitle = v),
                      ),
                      _switchRow(
                        title: arabic
                            ? 'إطار حول الكارت'
                            : 'Frame around the card',
                        value: _frame,
                        onChanged: (v) => setState(() => _frame = v),
                      ),
                      _switchRow(
                        title: l10n.mushafCardMedallion,
                        value: _medallion,
                        onChanged: (v) => setState(() => _medallion = v),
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
                      key: const Key('mushaf_share_share_button'),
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
                      key: const Key('mushaf_share_save_button'),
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
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('mushaf_share_copy_button'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _editorInk,
                  side: BorderSide(
                    color: ThalabPalette.orange.withValues(alpha: 0.45),
                  ),
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: _busy ? null : _copyCardText,
                icon: const Icon(Icons.copy_rounded, size: 19),
                label: Text(l10n.mushafCardCopyText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
