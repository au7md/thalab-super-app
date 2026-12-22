part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// مشاركة الصفحة صورةً ومحرر كارت المشاركة.
/// اتقصّ من quran_reader.dart زي ما هو، بلا أي تغيير.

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
        isNight: _isNight,
      ),
    );
  }

  /// محرر كارت التفسير: نفس محرر الكارت (قالب/مقاس/تنسيق/التقاط)
  /// لكن المتن نص التفسير بدل نص الآية، ومعه سطر النسبة للمجمع.
  void _openTafsirShareEditor(int surahNum, int verseNum, String tafsirText) {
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
        verseText: quran.getVerse(surahNum, verseNum, verseEndSymbol: false),
        tafsirText: tafsirText,
        isNight: _isNight,
      ),
    );
  }

  /// مشاركة الصفحة صورةً كما هي (ملف الصفحة المصوّرة نفسه)،
  /// لا نص «أقرأ الآن...». تُنسخ الصفحة المحلية إلى مجلد مؤقت
  /// قبل المشاركة (مزوّد ملفات المشاركة لا يصل دائمًا لمجلد
  /// مستندات التطبيق)، وإن لم تكن منزّلة تُجلب بايتاتها من
  /// نفس مصدر الصفحات بفحص ترويسة WebP وسقف الحجم نفسهما.
  /// فكّ فعلي لإطار الصورة: بنية سليمة ببيانات صورة فاسدة
  /// تمرّ الفحص البنيوي وتفشل هنا، فلا تُشارك.
  Future<bool> _isDecodablePageImage(List<int> bytes) async {
    ui.Codec? codec;
    try {
      codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
      final frame = await codec.getNextFrame();
      frame.image.dispose();
      return true;
    } catch (e) {
      debugPrint('mushaf page share decode check: $e');
      return false;
    } finally {
      codec?.dispose();
    }
  }

  Future<void> _shareCurrentPageImage() async {
    if (_sharingPage) return;
    _sharingPage = true;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final page = _currentPage;
    try {
      List<int>? bytes;
      if (_docsPath.isNotEmpty && _localPages.contains(page)) {
        final local = File('$_docsPath/$kMushafPagesDirName/page_$page.webp');
        if (await local.exists()) bytes = await local.readAsBytes();
      }
      // محلي مقطوع/تالف بنيويًا أو غير قابل للفكّ لا يُشارك
      // كما هو: يُجلب من الشبكة بدل مشاركة صورة ناقصة.
      if (bytes == null ||
          !MushafPageIntegrity.isStructurallyCompleteWebp(
            bytes,
            bytes.length,
          ) ||
          !await _isDecodablePageImage(bytes)) {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 10);
        try {
          final req = await client
              .getUrl(Uri.parse(_mushafPageUrl(page)))
              .timeout(const Duration(seconds: 15));
          final res = await req.close().timeout(const Duration(seconds: 30));
          if (res.statusCode != 200) {
            await res.drain<void>().timeout(const Duration(seconds: 15));
            throw StateError('mushaf page share http ${res.statusCode}');
          }
          final data = <int>[];
          await for (final chunk in res.timeout(const Duration(seconds: 30))) {
            data.addAll(chunk);
            if (data.length > kMushafPageMaxBytes) {
              throw StateError('mushaf page share too large');
            }
          }
          if (res.contentLength > 0 && data.length != res.contentLength) {
            throw StateError('mushaf page share truncated');
          }
          bytes = data;
        } finally {
          client.close(force: true);
        }
      }
      final pageBytes = bytes;
      if (!MushafPageIntegrity.isStructurallyCompleteWebp(
        pageBytes,
        pageBytes.length,
      )) {
        throw StateError('mushaf page share not webp');
      }
      final tmp = await getTemporaryDirectory();
      final file = File('${tmp.path}/mushaf_page_$page.webp');
      await file.writeAsBytes(pageBytes, flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/webp'),
      ], subject: l10n.mushafSharePageTooltip);
    } catch (e) {
      debugPrint('mushaf page share: $e');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.mushafCardSaveFailed)));
    } finally {
      _sharingPage = false;
    }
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

  /// لما تكون موجودة، الكارت بيحمل التفسير بدل نص الآية.
  final String? tafsirText;

  /// وضع المصحف الحالي حتى لا يظهر المحرر بثيم التطبيق المخالف.
  final bool isNight;

  const _VerseShareEditor({
    required this.surahNum,
    required this.verseNum,
    required this.verseText,
    this.tafsirText,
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
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadEditorPrefs();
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
        _templates.length - 1,
      );
      _size = (prefs.getInt('mushaf_card_size') ?? 0).clamp(
        0,
        _ratios.length - 1,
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
    } catch (e) {
      debugPrint('verse card prefs save: $e');
    }
  }

  static const _ratios = [1.0, 4 / 5, 9 / 16, 16 / 9];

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
    final text = widget.tafsirText == null
        ? '﴿${widget.verseText}﴾\n— $ref'
        : '${widget.tafsirText}\n— $ref\n${l10n.mushafTafsirRights}';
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
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
                  final isTafsir = widget.tafsirText != null;
                  final text = isTafsir ? widget.tafsirText! : widget.verseText;
                  TextStyle styleFor(double fontSize) => isTafsir
                      ? TextStyle(
                          color: ink,
                          fontSize: fontSize,
                          height: _lineHeight * 0.95,
                          fontWeight: FontWeight.w600,
                        )
                      : GoogleFonts.amiriQuran(
                          color: ink,
                          fontSize: fontSize,
                          height: _lineHeight,
                        );
                  final fitted = _fitFontSize(
                    text: text,
                    styleFor: styleFor,
                    baseSize: isTafsir ? _fontSize * 0.62 : _fontSize,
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
            if (widget.tafsirText != null) ...[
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

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        color: _editorInk,
        fontSize: 14,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  Widget _chips(List<String> labels, int selected, ValueChanged<int> onTap) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < labels.length; i++)
          ChoiceChip(
            label: Text(labels[i]),
            labelStyle: TextStyle(
              color: _editorInk,
              fontWeight: FontWeight.w800,
            ),
            backgroundColor: _editorCard,
            side: BorderSide(
              color: ThalabPalette.orange.withValues(alpha: 0.35),
            ),
            selected: selected == i,
            selectedColor: ThalabPalette.orange.withValues(alpha: 0.22),
            onSelected: (_) => setState(() => onTap(i)),
          ),
      ],
    );
  }

  Widget _slider(
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Slider(
      value: value,
      min: min,
      max: max,
      activeColor: ThalabPalette.orange,
      onChanged: (v) => setState(() => onChanged(v)),
    );
  }

  Widget _toggle(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title, style: TextStyle(fontSize: 13.5, color: _editorInk)),
      activeThumbColor: ThalabPalette.orange,
      value: value,
      onChanged: (v) => setState(() => onChanged(v)),
    );
  }

  /// مجموعة تخصيص قابلة للطي: عنوان واضح ومحتواها يظهر عند فتحها
  /// فقط، فلا تزحم المعاينة ولا بقية المجموعات.
  Widget _group(
    String title,
    List<Widget> children, {
    bool initiallyExpanded = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThalabPalette.orange.withValues(alpha: 0.22)),
      ),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        iconColor: _editorInk,
        collapsedIconColor: _editorMuted,
        textColor: _editorInk,
        collapsedTextColor: _editorInk,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        title: Text(
          title,
          style: TextStyle(
            color: _editorInk,
            fontSize: 14.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        children: children,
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
          for (var i = 0; i < _templates.length; i++) ...[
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
          Container(
            width: 1,
            height: 26,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: _editorMuted.withValues(alpha: 0.35),
          ),
          IconButton(
            tooltip: l10n.mushafCardFontSmaller,
            onPressed: _fontSize > 18
                ? () => setState(
                    () => _fontSize = (_fontSize - 1).clamp(18.0, 34.0),
                  )
                : null,
            icon: Icon(Icons.text_decrease_rounded, color: _editorInk),
          ),
          IconButton(
            tooltip: l10n.mushafCardFontBigger,
            onPressed: _fontSize < 34
                ? () => setState(
                    () => _fontSize = (_fontSize + 1).clamp(18.0, 34.0),
                  )
                : null,
            icon: Icon(Icons.text_increase_rounded, color: _editorInk),
          ),
        ],
      ),
    );
  }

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
                      widget.tafsirText == null
                          ? l10n.mushafShareCardEdit
                          : l10n.mushafTafsirShareTitle,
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
                  padding: EdgeInsets.zero,
                  children: [
                    _group(l10n.mushafCardTextGroup, [
                      _label(l10n.mushafCardFontSize),
                      _slider(_fontSize, 18, 34, (v) => _fontSize = v),
                      _label(l10n.mushafCardLineHeight),
                      _slider(_lineHeight, 1.6, 2.4, (v) => _lineHeight = v),
                      _label(l10n.mushafCardPadding),
                      _slider(_padding, 12, 44, (v) => _padding = v),
                      _label(l10n.mushafCardAlign),
                      _chips(
                        [
                          l10n.mushafAlignCenter,
                          l10n.mushafAlignStart,
                          l10n.mushafAlignJustify,
                        ],
                        _align,
                        (i) => _align = i,
                      ),
                    ], initiallyExpanded: true),
                    _group(l10n.mushafCardElementsGroup, [
                      _toggle(
                        l10n.mushafCardGoldFrame,
                        _frame,
                        (v) => _frame = v,
                      ),
                      _toggle(
                        l10n.mushafCardMedallion,
                        _medallion,
                        (v) => _medallion = v,
                      ),
                      _toggle(
                        l10n.mushafCardShowRef,
                        _showRef,
                        (v) => _showRef = v,
                      ),
                      _toggle(
                        l10n.mushafCardShowApp,
                        _showApp,
                        (v) => _showApp = v,
                      ),
                    ]),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ThalabPalette.orange,
                        foregroundColor: ThalabTheme.onAccent,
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
