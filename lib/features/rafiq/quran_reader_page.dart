part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// صفحة المصحف النصية التفاعلية: آيات الصفحة نفسها قابلة
/// للضغط — ضغطة الآية تظلّلها وتفتح بطاقتها (نسخ/مشاركة/
/// علامة/تفسير/تلاوة)، وترويسة سورة مزخرفة وبسملة عند بداية
/// كل سورة (عدا الفاتحة بسملتها آيتها الأولى، والتوبة بلا
/// بسملة). لا إحداثيات مخمنة: النص من بيانات الصفحة نفسها
/// (quran.getPageData + quran.getVerse) فالضغطة على الحروف
/// ذاتها. الصفحة الطويلة تُمرَّر رأسيًا داخل إطارها، والسحب
/// الأفقي يبقى لقلب الصفحات في PageView.

/// نص الآية مع رمز نهايتها، مخزّنًا: quran.getVerse يمسح
/// قائمة الآيات كلها عند كل نداء، والصفحة تُبنى مع جارتيها
/// في PageView فلا يتكرر المسح مع كل إعادة بناء.
final Map<(int, int), String> _mushafVerseTextCache = {};

String _mushafVerseText(int surah, int verse) =>
    _mushafVerseTextCache.putIfAbsent((
      surah,
      verse,
    ), () => quran.getVerse(surah, verse, verseEndSymbol: true));

extension _QuranReaderPage on _QuranPageReaderScreenState {
  Widget _buildTextMushafPage(int pageNum) {
    return _MushafTextPage(
      key: ValueKey('mushaf-text-$pageNum'),
      pageNum: pageNum,
      isNight: _isNight,
      selectedSurah: _selectedVerse?.$1,
      selectedVerse: _selectedVerse?.$2,
      onTapVerse: _openVerseSheet,
    );
  }
}

class _MushafTextPage extends StatefulWidget {
  final int pageNum;
  final bool isNight;
  final int? selectedSurah;
  final int? selectedVerse;
  final void Function(int surah, int verse) onTapVerse;

  const _MushafTextPage({
    super.key,
    required this.pageNum,
    required this.isNight,
    required this.selectedSurah,
    required this.selectedVerse,
    required this.onTapVerse,
  });

  @override
  State<_MushafTextPage> createState() => _MushafTextPageState();
}

class _MushafTextPageState extends State<_MushafTextPage> {
  /// معرّفات ضغط الآيات الحالية: تُبنى مع النص وتُحرَّر عند
  /// استبداله أو إغلاق الصفحة، فلا تتسرب مع كل إعادة بناء.
  List<TapGestureRecognizer> _recognizers = const [];

  List<Widget> _children = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // أول بناء، وأي تغيير لغة يعيد ترويسات السور بلغتها.
    _rebuildChildren();
  }

  @override
  void didUpdateWidget(_MushafTextPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNum != widget.pageNum ||
        oldWidget.isNight != widget.isNight ||
        oldWidget.selectedSurah != widget.selectedSurah ||
        oldWidget.selectedVerse != widget.selectedVerse) {
      _rebuildChildren();
    }
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  void _rebuildChildren() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    final recognizers = <TapGestureRecognizer>[];
    final children = <Widget>[];
    final l10n = AppLocalizations.of(context);
    final ink = widget.isNight ? ThalabPalette.nightText : ThalabPalette.ink;
    final highlight = ThalabPalette.orange.withValues(
      alpha: widget.isNight ? 0.30 : 0.18,
    );
    final verseStyle = GoogleFonts.amiriQuran(
      color: ink,
      fontSize: 24,
      height: 2.05,
    );

    for (final segment in quran.getPageData(widget.pageNum)) {
      final surah = segment['surah'] as int;
      final start = segment['start'] as int;
      final end = segment['end'] as int;
      if (start == 1) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 18));
        children.add(
          _SurahHeader(
            title: l10n.mushafSurahTitle(quran.getSurahNameArabic(surah)),
            isNight: widget.isNight,
          ),
        );
        // البسملة قبل كل سورة عدا الفاتحة (بسملتها آيتها
        // الأولى وتظهر في النص) والتوبة (بلا بسملة).
        if (surah != 1 && surah != 9) {
          children.add(const SizedBox(height: 10));
          children.add(
            Text(
              quran.getVerse(1, 1, verseEndSymbol: false),
              textAlign: TextAlign.center,
              style: GoogleFonts.amiriQuran(
                color: ink,
                fontSize: 23,
                height: 1.9,
              ),
            ),
          );
        }
        children.add(const SizedBox(height: 8));
      } else if (children.isNotEmpty) {
        children.add(const SizedBox(height: 14));
      }

      final spans = <InlineSpan>[];
      for (var verse = start; verse <= end; verse++) {
        final selected =
            widget.selectedSurah == surah && widget.selectedVerse == verse;
        final recognizer = TapGestureRecognizer()
          ..onTap = () => widget.onTapVerse(surah, verse);
        recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: '${_mushafVerseText(surah, verse)} ',
            style: selected
                ? verseStyle.copyWith(backgroundColor: highlight)
                : verseStyle,
            recognizer: recognizer,
          ),
        );
      }
      children.add(
        RichText(
          textAlign: TextAlign.justify,
          text: TextSpan(children: spans),
        ),
      );
    }

    _recognizers = recognizers;
    _children = children;
  }

  @override
  Widget build(BuildContext context) {
    final gold = widget.isNight
        ? const Color(0xFF9A7B45)
        : const Color(0xFFB9975B);
    // بطاقة ورقية ناعمة بإطار ذهبي هادئ مزدوج، على خلفية
    // القارئ العاجية/الليلية نفسها فلا ينكسر لون الصفحة عن
    // باقي التطبيق. التمرير رأسي داخل الإطار عند الحاجة.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
      child: Container(
        decoration: BoxDecoration(
          color: widget.isNight
              ? ThalabPalette.nightCard
              : const Color(0xFFFFFDF8),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gold.withValues(alpha: 0.55), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: widget.isNight ? 0.30 : 0.06,
              ),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Container(
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: gold.withValues(alpha: 0.30)),
          ),
          child: Directionality(
            // نص المصحف عربي يمين-ليسار دائمًا، حتى لو واجهة
            // التطبيق إنجليزية.
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ترويسة سورة مزخرفة هادئة: اسم السورة في المنتصف بخط
/// المصحف، وخطّان ذهبيان ونقطتان على الجانبين — بلا زحمة
/// ولا رموز فوق النص.
class _SurahHeader extends StatelessWidget {
  final String title;
  final bool isNight;

  const _SurahHeader({required this.title, required this.isNight});

  @override
  Widget build(BuildContext context) {
    final gold = isNight ? const Color(0xFF9A7B45) : const Color(0xFFB9975B);
    final ink = isNight ? const Color(0xFFFFB27A) : ThalabPalette.emberDeep;
    Widget line() => Expanded(
      child: Container(height: 1, color: gold.withValues(alpha: 0.65)),
    );
    Widget dot() => Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: gold, shape: BoxShape.circle),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isNight
            ? ThalabPalette.nightSoft
            : ThalabPalette.orange.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: gold.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          line(),
          const SizedBox(width: 10),
          dot(),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.amiriQuran(
                color: ink,
                fontSize: 22,
                height: 1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          dot(),
          const SizedBox(width: 10),
          line(),
        ],
      ),
    );
  }
}
