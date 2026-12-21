part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// كبسولة السورة/الجزء، قائمة السور والأجزاء، وكارت «اذهب لصفحة».
/// اتقصّت من quran_reader.dart زي ما هي، بلا أي تغيير.

extension _QuranReaderIndex on _QuranPageReaderScreenState {
  /// ضغط رقم الصفحة يفتح كارتًا هادئًا لكتابة رقم صفحة
  /// والانتقال إليها (١–٦٠٤)؛ التحقق داخل الكارت نفسه.
  Future<void> _openGoToPage() async {
    final target = await showDialog<int>(
      context: context,
      builder: (_) =>
          _GoToPageDialog(initialPage: _currentPage, isNight: _isNight),
    );
    if (target == null || !mounted || target == _currentPage) return;
    Haptics.selectionClick();
    _pageController.jumpToPage(target - 1);
  }

  /// قائمة السور/الأجزاء في كارت طويل فوق القراءة: اختيارٌ
  /// يقفز بالصفحة، وإغلاقٌ بلا اختيار يبقي موضع القراءة كما هو.
  Future<void> _openIndexSheet({required bool juz}) async {
    final pageData = quran.getPageData(_currentPage);
    final firstSurah = pageData.first['surah'] as int;
    final firstVerse = pageData.first['start'] as int;
    final currentJuz = quran.getJuzNumber(firstSurah, firstVerse);
    final target = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: _ReaderIndexSheet(
          juz: juz,
          currentSurah: firstSurah,
          currentJuz: currentJuz,
          isNight: _isNight,
        ),
      ),
    );
    if (target == null || !mounted || target == _currentPage) return;
    Haptics.selectionClick();
    _pageController.jumpToPage(target - 1);
  }
}

/// كبسولة اسطوانية خفيفة هادئة لاسم السورة/الجزء في شريط
/// القراءة العلوي: الاسم وبجانبه ⌄، والكبسولة كلها زر واحد.
class _ReaderCapsule extends StatelessWidget {
  final String label;
  final bool isNight;
  final VoidCallback onTap;

  const _ReaderCapsule({
    required this.label,
    required this.isNight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = isNight ? ThalabPalette.nightText : ThalabPalette.ink;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          // الكبسولة المرئية ٤٠ كما هي وهدف لمسها ٤٨ كاملة
          // حولها، فلا يكبر الشريط العلوي ولا يقصر الهدف.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ThalabTouch.min),
            child: Center(
              widthFactor: 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsetsDirectional.fromSTEB(13, 7, 7, 7),
                decoration: BoxDecoration(
                  color: isNight
                      ? ThalabPalette.nightSoft
                      : const Color(0xFFFFF6E8),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: isNight
                        ? const Color(0xFF4A3A2A)
                        : const Color(0xFFE3D5B8),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 19,
                      color: isNight
                          ? const Color(0xFFD8C7B2)
                          : const Color(0xFF8A7557),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// كارت طويل جميل لقائمة السور أو الأجزاء فوق صفحة القراءة:
/// يفتح ممرّرًا عند موضعك الحالي مظلَّلًا، والضغط على أي صف
/// يرجع بصفحة بدايته للقارئ فيقفز إليها.
class _ReaderIndexSheet extends StatefulWidget {
  final bool juz;
  final int currentSurah;
  final int currentJuz;
  final bool isNight;

  const _ReaderIndexSheet({
    required this.juz,
    required this.currentSurah,
    required this.currentJuz,
    required this.isNight,
  });

  @override
  State<_ReaderIndexSheet> createState() => _ReaderIndexSheetState();
}

class _ReaderIndexSheetState extends State<_ReaderIndexSheet> {
  static const double _rowExtent = 58;
  late final ScrollController _controller;

  int get _count => widget.juz ? 30 : 114;
  int get _currentIndex =>
      (widget.juz ? widget.currentJuz : widget.currentSurah) - 1;

  @override
  void initState() {
    super.initState();
    // يفتح عند الحالي تقريبًا في المنتصف بدل أول القائمة دائمًا.
    final offset = (_currentIndex * _rowExtent - _rowExtent * 3).clamp(
      0.0,
      double.infinity,
    );
    _controller = ScrollController(initialScrollOffset: offset);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _startPage(int number) {
    if (!widget.juz) return quran.getSurahPages(number).first;
    final verses = quran.getSurahAndVersesFromJuz(number);
    final firstSurah = verses.keys.first;
    return quran.getPageNumber(firstSurah, verses[firstSurah]!.first);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final night = widget.isNight;
    final ink = night ? ThalabPalette.nightText : ThalabPalette.ink;
    final muted = night ? const Color(0xFFD8C7B2) : const Color(0xFF6B5B47);
    final border = night ? const Color(0xFF4A3A2A) : const Color(0xFFE3D5B8);
    return SafeArea(
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.84,
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        decoration: BoxDecoration(
          color: night ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.20),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.juz ? l10n.mushafJuzTab : l10n.mushafSurahTab,
                      style: TextStyle(
                        color: ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: ink),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _controller,
                itemExtent: _rowExtent,
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
                itemCount: _count,
                itemBuilder: (context, index) {
                  final number = index + 1;
                  final page = _startPage(number);
                  final current = index == _currentIndex;
                  final title = widget.juz
                      ? _uiDigits(context, l10n.mushafJuzTitle(number))
                      : quran.getSurahNameArabic(number);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: current
                          ? ThalabPalette.orange.withValues(
                              alpha: night ? 0.22 : 0.14,
                            )
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pop(context, page),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: current
                                  ? ThalabPalette.orange.withValues(alpha: 0.55)
                                  : border.withValues(alpha: 0.65),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: current
                                      ? ThalabPalette.orange
                                      : (night
                                            ? ThalabPalette.nightSoft
                                            : const Color(0xFFFFF3DC)),
                                ),
                                child: Text(
                                  _uiDigits(context, number),
                                  style: TextStyle(
                                    color: current ? ThalabTheme.onAccent : ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: widget.juz
                                      ? TextStyle(
                                          color: ink,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w900,
                                        )
                                      : GoogleFonts.amiri(
                                          color: ink,
                                          fontSize: 19,
                                          fontWeight: FontWeight.bold,
                                        ),
                                ),
                              ),
                              if (current) ...[
                                Icon(
                                  Icons.check_rounded,
                                  size: 19,
                                  color: night
                                      ? ThalabPalette.peach
                                      : ThalabPalette.ember,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                _uiDigits(context, l10n.mushafPageShort(page)),
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

/// كارت الانتقال لصفحة: رقم من ١ إلى ٦٠٤ بأرقام عربية أو
/// غربية؛ خارج النطاق يبقى الكارت مفتوحًا مع تنبيه واضح.
/// يملك متحكم النص ويحرّره معه بعد انتهاء حركة الإغلاق.
class _GoToPageDialog extends StatefulWidget {
  final int initialPage;
  final bool isNight;

  const _GoToPageDialog({required this.initialPage, required this.isNight});

  @override
  State<_GoToPageDialog> createState() => _GoToPageDialogState();
}

class _GoToPageDialogState extends State<_GoToPageDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.text.isEmpty) {
      _controller.text = _uiDigits(context, widget.initialPage);
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _parsePage(String raw) {
    const eastern = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final western = raw.trim().split('').map((char) {
      final easternIndex = eastern.indexOf(char);
      if (easternIndex >= 0) return '$easternIndex';
      final persianIndex = persian.indexOf(char);
      if (persianIndex >= 0) return '$persianIndex';
      return char;
    }).join();
    final page = int.tryParse(western);
    return (page != null && page >= 1 && page <= 604) ? page : null;
  }

  void _submit() {
    final page = _parsePage(_controller.text);
    if (page == null) {
      setState(() => _error = AppLocalizations.of(context).mushafGoToPageError);
    } else {
      Navigator.pop(context, page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Theme(
      data: _mushafReaderThemeData(context, widget.isNight),
      child: AlertDialog(
        backgroundColor: widget.isNight
            ? ThalabPalette.nightCard
            : const Color(0xFFFFFDF8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          l10n.mushafGoToPageTitle,
          style: TextStyle(
            color: (widget.isNight
                ? ThalabPalette.nightText
                : ThalabPalette.ink),
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.mushafGoToPageHint,
              style: TextStyle(
                color: (widget.isNight
                    ? const Color(0xFFD8C7B2)
                    : const Color(0xFF6B5B47)),
                fontSize: 13,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.go,
              maxLength: 3,
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r'[0-9\u0660-\u0669\u06F0-\u06F9]'),
                ),
              ],
              style: TextStyle(
                color: (widget.isNight
                    ? ThalabPalette.nightText
                    : ThalabPalette.ink),
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
              decoration: InputDecoration(
                labelText: l10n.mushafGoToPageLabel,
                errorText: _error,
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: ThalabPalette.orange,
                    width: 1.6,
                  ),
                ),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.orange,
              foregroundColor: ThalabTheme.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _submit,
            child: Text(l10n.mushafGoToPageAction),
          ),
        ],
      ),
    );
  }
}
