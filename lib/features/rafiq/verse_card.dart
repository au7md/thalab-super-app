import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import 'verse_library.dart';

/// عرض البطاقة المنطقي. الصورة المُصدَّرة = هذا العرض × 2.5 ≈ 1000px.
const double kVerseCardWidth = 400;

class VerseCardTheme {
  final String name;
  final List<Color> colors;
  final Color text;
  final Color accent;
  const VerseCardTheme(this.name, this.colors, this.text, this.accent);
}

List<VerseCardTheme> verseCardThemes = <VerseCardTheme>[
  VerseCardTheme(
    'ورقي',
    [Color(0xFFFFFBF4), Color(0xFFFFEBD2)],
    Color(0xFF2A2118),
    ThalabTheme.foxOrange,
  ),
  VerseCardTheme(
    'رملي',
    [Color(0xFFFDF4DE), Color(0xFFF1D794)],
    Color(0xFF3A2C0F),
    Color(0xFF8A5A0B),
  ),
  VerseCardTheme(
    'سماوي',
    [Color(0xFFF0F7FF), Color(0xFFCFE4F8)],
    Color(0xFF14263B),
    Color(0xFF2563EB),
  ),
  VerseCardTheme(
    'توتي',
    [Color(0xFFF6F0FC), Color(0xFFE0D2F3)],
    Color(0xFF2B1B3D),
    Color(0xFF7C3AED),
  ),
  VerseCardTheme(
    'زمردي',
    [Color(0xFF0F3D30), Color(0xFF1E6B52)],
    Color(0xFFF6FFF9),
    Color(0xFFF3D27A),
  ),
  VerseCardTheme(
    'ليلي',
    [Color(0xFF161A23), Color(0xFF2B3140)],
    Color(0xFFF4F1EA),
    Color(0xFFF7B267),
  ),
];

String toArabicDigits(int number) {
  const eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return number.toString().split('').map((c) {
    final d = int.tryParse(c);
    return d == null ? c : eastern[d];
  }).join();
}

/// بطاقة الآية. layout: 0 هادئ، 1 مزخرف. ratio: 0 تلقائي، 1 مربع، 2 قصة.
/// المعاينة والصورة المُصدَّرة من نفس هذا الودجت تماماً.
class VerseCardArt extends StatelessWidget {
  final String verse;
  final String surah;
  final String verseDigits;
  final VerseCardTheme theme;
  final double fontSize;
  final bool showSurah;
  final bool showApp;
  final int layout;
  final int ratio;

  const VerseCardArt({
    super.key,
    required this.verse,
    required this.surah,
    required this.verseDigits,
    required this.theme,
    required this.fontSize,
    required this.showSurah,
    required this.showApp,
    this.layout = 0,
    this.ratio = 0,
  });

  @override
  Widget build(BuildContext context) {
    final t = theme;
    final ornate = layout == 1;
    final len = verse.length;
    final autoScale = len > 420 ? 0.82 : (len > 220 ? 0.9 : 1.0);
    final verseSize = fontSize * autoScale;
    final minH = ratio == 1
        ? kVerseCardWidth
        : (ratio == 2 ? kVerseCardWidth * 16 / 9 : 0.0);

    // مساحة محجوزة لشارة التطبيق (أعلى البطاقة في المزخرف، وأسفلها في الهادئ)
    final double topPad = (ornate && showApp) ? 74 : 44;
    final double bottomPad = (!ornate && showApp) ? 62 : 44;

    final Widget reference = ornate
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: t.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'سورة $surah  •  آية $verseDigits',
              style: TextStyle(
                color: t.accent,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          )
        : Text(
            'سورة $surah  •  آية $verseDigits',
            style: TextStyle(
              color: t.accent,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          );

    final content = Padding(
      padding: EdgeInsets.fromLTRB(38, topPad, 38, bottomPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ornate) ...[
            _Ornament(color: t.accent),
            const SizedBox(height: 22),
          ] else ...[
            Container(
              width: 34,
              height: 2,
              decoration: BoxDecoration(
                color: t.accent.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
          ],
          Text(
            '﴿$verse﴾',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: GoogleFonts.amiriQuran(
              fontSize: verseSize,
              height: 2.1,
              color: t.text,
            ),
          ),
          if (showSurah) ...[
            const SizedBox(height: 22),
            if (ornate) ...[
              _Ornament(color: t.accent),
              const SizedBox(height: 16),
            ] else ...[
              Container(
                width: 34,
                height: 1.5,
                color: t.accent.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 14),
            ],
            reference,
          ],
        ],
      ),
    );

    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipOval(
          child: Image.asset(
            'assets/images/fox_head.png',
            width: ornate ? 30 : 20,
            height: ornate ? 30 : 20,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          ornate ? 'الثعلب' : 'تطبيق الثعلب',
          style: TextStyle(
            color: ornate ? t.accent : t.text.withValues(alpha: 0.6),
            fontWeight: ornate ? FontWeight.w900 : FontWeight.w700,
            fontSize: ornate ? 15 : 11,
          ),
        ),
      ],
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: kVerseCardWidth,
        constraints: BoxConstraints(minHeight: minH),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: t.colors,
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (ornate) ...[
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(21),
                      border: Border.all(
                        color: t.accent.withValues(alpha: 0.42),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color: t.accent.withValues(alpha: 0.2),
                        width: 0.8,
                      ),
                    ),
                  ),
                ),
              ),
              for (final a in const [
                Alignment.topLeft,
                Alignment.topRight,
                Alignment.bottomLeft,
                Alignment.bottomRight,
              ])
                Positioned.fill(
                  child: Align(
                    alignment: a,
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Transform.rotate(
                        angle: 0.785,
                        child: Container(
                          width: 7,
                          height: 7,
                          color: t.accent.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
            content,
            if (showApp)
              Positioned(
                top: ornate ? 26 : null,
                bottom: ornate ? null : 22,
                left: 0,
                right: 0,
                child: Center(child: brand),
              ),
          ],
        ),
      ),
    );
  }
}

class _Ornament extends StatelessWidget {
  final Color color;
  const _Ornament({required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(height: 1, color: color.withValues(alpha: 0.35)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Transform.rotate(
            angle: 0.785,
            child: Container(width: 6, height: 6, color: color),
          ),
        ),
        Expanded(
          child: Container(height: 1, color: color.withValues(alpha: 0.35)),
        ),
      ],
    );
  }
}

/// يلتقط البطاقة كصورة JPEG بحجم معقول (لا تتجاوز ~2400px طولاً).
Future<Uint8List?> captureVerseCard(GlobalKey key) async {
  try {
    final boundary =
        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final h = boundary.size.height;
    final ratio = h <= 0 ? 2.5 : (2400 / h).clamp(1.0, 2.5).toDouble();
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) return null;
    return await compute(_pngToJpeg, data.buffer.asUint8List());
  } catch (e) {
    debugPrint('verse card capture failed: $e');
    return null;
  }
}

Uint8List _pngToJpeg(Uint8List png) {
  final decoded = img.decodePng(png);
  if (decoded == null) return png;
  return Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
}

// =============================================================================
// ورقة واحدة: معاينة + تخصيص + نسخ + مشاركة (بدل خطوتين منفصلتين)
// =============================================================================
class VerseShareSheet extends StatefulWidget {
  final int surahNum;
  final String surahName;
  final int verseNum;
  final String verseText;

  /// يُستدعى بعد أي تغيير في علامة الآية (حفظ/تظليل/ملاحظة) حتى
  /// يحدّث القارئ التظليل الظاهر فورًا.
  final VoidCallback? onMarksChanged;

  const VerseShareSheet({
    super.key,
    required this.surahNum,
    required this.surahName,
    required this.verseNum,
    required this.verseText,
    this.onMarksChanged,
  });

  @override
  State<VerseShareSheet> createState() => _VerseShareSheetState();
}

class _VerseShareSheetState extends State<VerseShareSheet> {
  final GlobalKey _cardKey = GlobalKey();

  int _theme = 0;
  double _font = 24;
  int _layout = 0;
  int _ratio = 0;
  bool _showRef = true;
  bool _showApp = true;

  bool _busy = false;
  bool _copied = false;
  String? _note;
  VerseMark? _mark;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final marks = await VerseLibraryStore.load();
    if (mounted) {
      setState(() => _mark = marks['${widget.surahNum}:${widget.verseNum}']);
    }
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _theme = (p.getInt('verse_card_theme') ?? 0).clamp(
        0,
        verseCardThemes.length - 1,
      );
      _font = (p.getDouble('verse_card_font') ?? 24)
          .clamp(16.0, 32.0)
          .toDouble();
      _layout = (p.getInt('verse_card_layout') ?? 0).clamp(0, 1);
      _ratio = (p.getInt('verse_card_ratio') ?? 0).clamp(0, 2);
      _showRef = p.getBool('verse_card_show_ref') ?? true;
      _showApp = p.getBool('verse_card_show_app') ?? true;
    });
  }

  Future<void> _savePrefs() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('verse_card_theme', _theme);
    await p.setDouble('verse_card_font', _font);
    await p.setInt('verse_card_layout', _layout);
    await p.setInt('verse_card_ratio', _ratio);
    await p.setBool('verse_card_show_ref', _showRef);
    await p.setBool('verse_card_show_app', _showApp);
  }

  void _update(VoidCallback fn) {
    setState(fn);
    _savePrefs();
  }

  String get _digits => toArabicDigits(widget.verseNum);

  String get _plainText =>
      '﴿${widget.verseText}﴾\n— سورة ${widget.surahName} • آية $_digits';

  void _flash(String text) {
    setState(() => _note = text);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _note = null);
    });
  }

  Future<void> _copy() async {
    Haptics.selectionClick();
    await Clipboard.setData(ClipboardData(text: _plainText));
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _shareText() async {
    Haptics.selectionClick();
    try {
      await Share.share(_plainText);
    } catch (e) {
      debugPrint('verse text share failed: $e');
    }
  }

  Future<void> _shareImage() async {
    if (_busy) return;
    Haptics.lightImpact();
    setState(() => _busy = true);
    final bytes = await captureVerseCard(_cardKey);
    if (bytes == null) {
      if (!mounted) return;
      setState(() => _busy = false);
      _flash('تعذّر تجهيز الصورة، جرّب مرة أخرى أو شارك كنص');
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/thalab_verse_${widget.surahNum}_${widget.verseNum}.jpg',
      );
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/jpeg'),
      ], text: _plainText);
    } catch (e) {
      debugPrint('verse image share failed: $e');
      if (mounted) _flash('تعذّرت مشاركة الصورة، شاركنا كنص بدلاً منها');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _toggleBookmark() async {
    Haptics.selectionClick();
    final next = await VerseLibraryStore.update(
      widget.surahNum,
      widget.verseNum,
      (m) => m.copyWith(bookmarked: !m.bookmarked),
    );
    if (!mounted) return;
    setState(() => _mark = next);
    widget.onMarksChanged?.call();
    _flash(next?.bookmarked == true ? 'حُفظت الآية في آياتي' : 'أُزيل الحفظ');
  }

  Future<void> _toggleHighlight() async {
    Haptics.selectionClick();
    final next = await VerseLibraryStore.update(
      widget.surahNum,
      widget.verseNum,
      (m) => m.copyWith(highlighted: !m.highlighted),
    );
    if (!mounted) return;
    setState(() => _mark = next);
    widget.onMarksChanged?.call();
    _flash(next?.highlighted == true ? 'ظُلّلت الآية' : 'أُزيل التظليل');
  }

  Future<void> _editNote() async {
    Haptics.selectionClick();
    final controller = TextEditingController(text: _mark?.note ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('ملاحظة على الآية $_digits'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'اكتب ملاحظتك الشخصية…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null) return;
    final next = await VerseLibraryStore.update(
      widget.surahNum,
      widget.verseNum,
      (m) => m.copyWith(note: saved),
    );
    if (!mounted) return;
    setState(() => _mark = next);
    widget.onMarksChanged?.call();
    _flash(saved.isEmpty ? 'حُذفت الملاحظة' : 'حُفظت الملاحظة في آياتي');
  }

  Widget _markAction({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
    required Color textColor,
    required Color border,
  }) {
    return Expanded(
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          backgroundColor: active
              ? ThalabTheme.foxOrange.withValues(alpha: 0.14)
              : null,
          side: BorderSide(
            color: active ? ThalabTheme.foxOrange : border,
            width: active ? 1.6 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: ThalabTheme.foxOrange),
        label: Text(label, style: TextStyle(color: textColor, fontSize: 12.5)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = isDark
        ? ThalabTheme.darkTextPrimary
        : ThalabTheme.darkSlate;
    final border = isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    final muted = isDark ? Colors.white60 : ThalabTheme.mutedSlate;
    final screenH = MediaQuery.of(context).size.height;
    final t = verseCardThemes[_theme];

    return Container(
      height: screenH * 0.92,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'سورة ${widget.surahName} • آية $_digits',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'احفظها أو ظلّلها أو صمّم بطاقتها وشاركها',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  icon: Icon(Icons.close_rounded, color: textColor),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // المعاينة
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: border),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: screenH * 0.38),
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: SizedBox(
                            width: kVerseCardWidth,
                            child: RepaintBoundary(
                              key: _cardKey,
                              child: VerseCardArt(
                                verse: widget.verseText,
                                surah: widget.surahName,
                                verseDigits: _digits,
                                theme: t,
                                fontSize: _font,
                                showSurah: _showRef,
                                showApp: _showApp,
                                layout: _layout,
                                ratio: _ratio,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _label('الألوان', textColor),
                  SizedBox(
                    height: 70,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: verseCardThemes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (_, i) {
                        final th = verseCardThemes[i];
                        final selected = i == _theme;
                        return GestureDetector(
                          onTap: () => _update(() => _theme = i),
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(colors: th.colors),
                                  border: Border.all(
                                    color: selected
                                        ? ThalabTheme.foxOrange
                                        : border,
                                    width: selected ? 2.6 : 1,
                                  ),
                                ),
                                child: selected
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: 20,
                                        color: th.accent,
                                      )
                                    : null,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                th.name,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  _label('التخطيط', textColor),
                  _Segmented(
                    labels: const ['هادئ', 'مزخرف'],
                    selected: _layout,
                    onChanged: (i) => _update(() => _layout = i),
                  ),
                  const SizedBox(height: 16),
                  _label('الأبعاد', textColor),
                  _Segmented(
                    labels: const ['تلقائي', 'مربع', 'قصة'],
                    selected: _ratio,
                    onChanged: (i) => _update(() => _ratio = i),
                  ),
                  const SizedBox(height: 16),
                  _label('حجم الخط', textColor),
                  Row(
                    children: [
                      Icon(Icons.text_decrease_rounded, size: 18, color: muted),
                      Expanded(
                        child: Slider(
                          value: _font,
                          min: 16,
                          max: 32,
                          activeColor: ThalabTheme.foxOrange,
                          onChanged: (v) => setState(() => _font = v),
                          onChangeEnd: (_) => _savePrefs(),
                        ),
                      ),
                      Icon(Icons.text_increase_rounded, size: 20, color: muted),
                    ],
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          dense: true,
                          title: Text(
                            'اسم السورة ورقم الآية',
                            style: TextStyle(fontSize: 13, color: textColor),
                          ),
                          activeThumbColor: ThalabTheme.foxOrange,
                          value: _showRef,
                          onChanged: (v) => _update(() => _showRef = v),
                        ),
                        Divider(height: 1, color: border),
                        SwitchListTile(
                          dense: true,
                          title: Text(
                            'الشعار واسم التطبيق',
                            style: TextStyle(fontSize: 13, color: textColor),
                          ),
                          activeThumbColor: ThalabTheme.foxOrange,
                          value: _showApp,
                          onChanged: (v) => _update(() => _showApp = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // شريط الإجراءات ثابت أسفل الورقة
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              14 + MediaQuery.of(context).padding.bottom,
            ),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(top: BorderSide(color: border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_note != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _note!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: ThalabTheme.foxOrange,
                      ),
                    ),
                  ),
                Row(
                  children: [
                    _markAction(
                      icon: _mark?.bookmarked == true
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      label: 'حفظ',
                      active: _mark?.bookmarked == true,
                      onTap: _toggleBookmark,
                      textColor: textColor,
                      border: border,
                    ),
                    const SizedBox(width: 10),
                    _markAction(
                      icon: Icons.highlight_rounded,
                      label: 'تظليل',
                      active: _mark?.highlighted == true,
                      onTap: _toggleHighlight,
                      textColor: textColor,
                      border: border,
                    ),
                    const SizedBox(width: 10),
                    _markAction(
                      icon: Icons.edit_note_rounded,
                      label: 'ملاحظة',
                      active: (_mark?.note ?? '').isNotEmpty,
                      onTap: _editNote,
                      textColor: textColor,
                      border: border,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _copy,
                        icon: Icon(
                          _copied ? Icons.check_rounded : Icons.copy_rounded,
                          size: 18,
                          color: ThalabTheme.foxOrange,
                        ),
                        label: Text(_copied ? 'تم النسخ' : 'نسخ الآية'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _shareText,
                        icon: Icon(
                          Icons.notes_rounded,
                          size: 18,
                          color: ThalabTheme.foxOrange,
                        ),
                        label: const Text('مشاركة نص'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThalabTheme.foxOrange,
                      foregroundColor: ThalabTheme.onAccent,
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _busy ? null : _shareImage,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.image_rounded, size: 20),
                    label: Text(_busy ? 'جارٍ التجهيز…' : 'مشاركة كصورة'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  const _Segmented({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = isDark
        ? ThalabTheme.darkTextPrimary
        : ThalabTheme.darkSlate;
    final border = isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected
                        ? ThalabTheme.foxOrange
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: i == selected ? Colors.white : textColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
