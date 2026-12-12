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

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';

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
  VerseCardTheme('ورقي', [Color(0xFFFFFBF4), Color(0xFFFFEBD2)],
      Color(0xFF2A2118), ThalabTheme.foxOrange),
  VerseCardTheme('رملي', [Color(0xFFFDF4DE), Color(0xFFF1D794)],
      Color(0xFF3A2C0F), Color(0xFF8A5A0B)),
  VerseCardTheme('سماوي', [Color(0xFFF0F7FF), Color(0xFFCFE4F8)],
      Color(0xFF14263B), Color(0xFF2563EB)),
  VerseCardTheme('توتي', [Color(0xFFF6F0FC), Color(0xFFE0D2F3)],
      Color(0xFF2B1B3D), Color(0xFF7C3AED)),
  VerseCardTheme('زمردي', [Color(0xFF0F3D30), Color(0xFF1E6B52)],
      Color(0xFFF6FFF9), Color(0xFFF3D27A)),
  VerseCardTheme('ليلي', [Color(0xFF161A23), Color(0xFF2B3140)],
      Color(0xFFF4F1EA), Color(0xFFF7B267)),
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

  /// إطار البطاقة وخلفيتها: بيتقفل من محرّر الكارت.
  final bool showFrame;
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
    this.showFrame = true,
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
                  color: t.accent, fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
          )
        : Text(
            'سورة $surah  •  آية $verseDigits',
            style: TextStyle(
                color: t.accent, fontWeight: FontWeight.w700, fontSize: 13),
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
          // بدون إطار: خلفية مسطحة بلون واحد، عشان الصورة تفضل مقروءة.
          color: showFrame ? null : t.colors.first,
          gradient: showFrame
              ? LinearGradient(
                  colors: t.colors,
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                )
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (ornate && showFrame) ...[
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(21),
                      border: Border.all(
                          color: t.accent.withValues(alpha: 0.42), width: 1.2),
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
                          color: t.accent.withValues(alpha: 0.2), width: 0.8),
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
                            color: t.accent.withValues(alpha: 0.7)),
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
            child: Container(height: 1, color: color.withValues(alpha: 0.35))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Transform.rotate(
            angle: 0.785,
            child: Container(width: 6, height: 6, color: color),
          ),
        ),
        Expanded(
            child: Container(height: 1, color: color.withValues(alpha: 0.35))),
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

  /// لما المستخدم يختار "الصفحة كاملة": القارئ بيقفل الورقة وبيسيبه على الصفحة.
  final VoidCallback? onOpenPage;

  const VerseShareSheet({
    super.key,
    required this.surahNum,
    required this.surahName,
    required this.verseNum,
    required this.verseText,
    this.onOpenPage,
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
  bool _showFrame = true;

  /// 0 = كارت الإجراءات، 1 = تحرير الكارت.
  int _stage = 0;

  bool _busy = false;
  bool _copied = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _theme = (p.getInt('verse_card_theme') ?? 0)
          .clamp(0, verseCardThemes.length - 1);
      _font =
          (p.getDouble('verse_card_font') ?? 24).clamp(16.0, 32.0).toDouble();
      _layout = (p.getInt('verse_card_layout') ?? 0).clamp(0, 1);
      _ratio = (p.getInt('verse_card_ratio') ?? 0).clamp(0, 2);
      _showRef = p.getBool('verse_card_show_ref') ?? true;
      _showApp = p.getBool('verse_card_show_app') ?? true;
      _showFrame = p.getBool('verse_card_show_frame') ?? true;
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
    await p.setBool('verse_card_show_frame', _showFrame);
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
          '${dir.path}/thalab_verse_${widget.surahNum}_${widget.verseNum}.jpg');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/jpeg')],
        text: _plainText,
      );
    } catch (e) {
      debugPrint('verse image share failed: $e');
      if (mounted) _flash('تعذّرت مشاركة الصورة، شاركنا كنص بدلاً منها');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = verseCardThemes[_theme];
    final screenH = MediaQuery.of(context).size.height;
    // الورقة بتاخد قد محتواها (بحد أقصى 92%) بدل ما تسيب فراغ أبيض تحتها.
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screenH * 0.92),
        child: Container(
          decoration: BoxDecoration(
            color: ThalabPalette.surface(context),
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(ThalabRadius.hero)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: ThalabPalette.line(context),
                    borderRadius: BorderRadius.circular(2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 10, 4),
                child: Row(
                  children: [
                    if (_stage == 1)
                      ThalabPressable(
                        onTap: () => setState(() => _stage = 0),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 2, right: 10),
                          // سهم الرجوع لازم يشاور لليمين في RTL. بنثبّت
                          // الاتجاه صريح بدل الاعتماد على قلب الأيقونة.
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Icon(Icons.arrow_forward_rounded,
                                size: 22,
                                color: ThalabPalette.inkSecondary(context)),
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _stage == 0 ? 'مشاركة الآية' : 'تحرير الكارت',
                            style: ThalabType.h2
                                .copyWith(color: ThalabPalette.ink(context)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _stage == 0
                                ? 'سورة ${widget.surahName} • آية $_digits'
                                : 'اضغط على أي عنصر في البطاقة لتخفيه',
                            style: ThalabType.caption.copyWith(
                                color: ThalabPalette.inkSecondary(context)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded,
                          color: ThalabPalette.inkSecondary(context)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(16, 6, 16,
                      22 + MediaQuery.of(context).viewPadding.bottom),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _stage == 0
                        ? _shareStage(screenH, t)
                        : _editStage(screenH, t),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── كارت الإجراءات ────────────────────────────────────────────────────────
  List<Widget> _shareStage(double screenH, VerseCardTheme t) {
    return [
      _preview(screenH, t),
      const SizedBox(height: ThalabSpace.x4),
      Row(
        children: [
          Expanded(
            child: _action('كصورة', Icons.image_rounded,
                DomainHue.quran.of(context), _busy ? null : _shareImage),
          ),
          const SizedBox(width: ThalabSpace.x2),
          Expanded(
            child: _action(
                _copied ? 'تم النسخ' : 'نسخ النص',
                _copied ? Icons.check_rounded : Icons.copy_rounded,
                DomainHue.quran.of(context),
                _copy),
          ),
          const SizedBox(width: ThalabSpace.x2),
          Expanded(
            child: _action('الصفحة كاملة', Icons.fullscreen_rounded,
                DomainHue.calendar.of(context), () {
              Navigator.pop(context);
              widget.onOpenPage?.call();
            }),
          ),
          const SizedBox(width: ThalabSpace.x2),
          Expanded(
            child: _action('تحرير', Icons.tune_rounded,
                DomainHue.hisn.of(context), () => setState(() => _stage = 1)),
          ),
        ],
      ),
      if (_note != null) ...[
        const SizedBox(height: ThalabSpace.x3),
        Text(
          _note!,
          textAlign: TextAlign.center,
          style: ThalabType.caption.copyWith(
              color: ThalabPalette.accent(context),
              fontWeight: FontWeight.w700),
        ),
      ],
      const SizedBox(height: ThalabSpace.x3),
      Text(
        'البطاقة اللي فوق هي اللي هتتشارك بالظبط، بنفس ألوانها وحجمها.',
        textAlign: TextAlign.center,
        style: ThalabType.caption
            .copyWith(color: ThalabPalette.inkTertiary(context)),
      ),
    ];
  }

  // ── تحرير الكارت ──────────────────────────────────────────────────────────
  List<Widget> _editStage(double screenH, VerseCardTheme t) {
    return [
      _preview(screenH, t, editable: true),
      const SizedBox(height: ThalabSpace.x4),
      Container(
        decoration: BoxDecoration(
          color: ThalabPalette.surfaceSunken(context),
          borderRadius: BorderRadius.circular(ThalabRadius.card),
          border: Border.all(color: ThalabPalette.line(context)),
        ),
        child: Column(
          children: [
            _switchRow('اسم الآية', 'سورة ${widget.surahName} • آية $_digits',
                _showRef, (v) => _update(() => _showRef = v)),
            _divider(),
            _switchRow('اسم التطبيق', 'الثعلب • رفيق', _showApp,
                (v) => _update(() => _showApp = v)),
            _divider(),
            _switchRow('إطار الكارت', 'حدود البطاقة وخلفيتها', _showFrame,
                (v) => _update(() => _showFrame = v)),
          ],
        ),
      ),
      const SizedBox(height: ThalabSpace.x4),
      _label('الألوان'),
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
                    duration: ThalabMotion.fast,
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: th.colors),
                      border: Border.all(
                        color: selected
                            ? ThalabPalette.accent(context)
                            : ThalabPalette.line(context),
                        width: selected ? 2.6 : 1,
                      ),
                    ),
                    child: selected
                        ? Icon(Icons.check_rounded, size: 20, color: th.accent)
                        : null,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    th.name,
                    style: ThalabType.caption.copyWith(
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                      color: selected
                          ? ThalabPalette.ink(context)
                          : ThalabPalette.inkSecondary(context),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      const SizedBox(height: ThalabSpace.x3),
      _label('التخطيط'),
      _Segmented(
        labels: const ['هادئ', 'مزخرف'],
        selected: _layout,
        onChanged: (i) => _update(() => _layout = i),
      ),
      const SizedBox(height: ThalabSpace.x4),
      _label('الأبعاد'),
      _Segmented(
        labels: const ['تلقائي', 'مربع', 'قصة'],
        selected: _ratio,
        onChanged: (i) => _update(() => _ratio = i),
      ),
      const SizedBox(height: ThalabSpace.x4),
      _label('حجم الخط'),
      Row(
        children: [
          Icon(Icons.text_decrease_rounded,
              size: 18, color: ThalabPalette.inkTertiary(context)),
          Expanded(
            child: Slider(
              value: _font,
              min: 16,
              max: 32,
              activeColor: ThalabPalette.accent(context),
              onChanged: (v) => setState(() => _font = v),
              onChangeEnd: (_) => _savePrefs(),
            ),
          ),
          Icon(Icons.text_increase_rounded,
              size: 20, color: ThalabPalette.inkTertiary(context)),
        ],
      ),
      const SizedBox(height: ThalabSpace.x4),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                side: BorderSide(color: ThalabPalette.lineStrong(context)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.inner)),
              ),
              onPressed: _reset,
              child: Text('إعادة ضبط',
                  style: ThalabType.bodySm.copyWith(
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.ink(context))),
            ),
          ),
          const SizedBox(width: ThalabSpace.x3),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ThalabPalette.accent(context),
                foregroundColor: ThalabPalette.onAccent(context),
                elevation: 0,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.inner)),
              ),
              onPressed: () {
                _savePrefs();
                setState(() => _stage = 0);
              },
              child: Text('تطبيق',
                  style: ThalabType.bodySm.copyWith(
                      fontWeight: FontWeight.w900,
                      color: ThalabPalette.onAccent(context))),
            ),
          ),
        ],
      ),
      const SizedBox(height: ThalabSpace.x2),
      Text(
        'الكارت بيتحدّث فورًا قبل ما تشارك.',
        textAlign: TextAlign.center,
        style: ThalabType.caption
            .copyWith(color: ThalabPalette.inkTertiary(context)),
      ),
    ];
  }

  void _reset() {
    _update(() {
      _theme = 0;
      _font = 24;
      _layout = 0;
      _ratio = 0;
      _showRef = true;
      _showApp = true;
      _showFrame = true;
    });
  }

  Widget _divider() => Container(height: 1, color: ThalabPalette.line(context));

  Widget _switchRow(
      String title, String sub, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: ThalabType.bodySm.copyWith(
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.ink(context))),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ThalabType.caption.copyWith(
                        fontSize: 10.5,
                        color: ThalabPalette.inkSecondary(context))),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: ThalabPalette.accent(context),
            inactiveThumbColor: ThalabPalette.surface(context),
            inactiveTrackColor: ThalabPalette.lineStrong(context),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _action(
      String label, IconData icon, Color color, VoidCallback? onTap) {
    final enabled = onTap != null;
    return ThalabPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: ThalabPalette.surfaceSunken(context),
          borderRadius: BorderRadius.circular(ThalabRadius.inner),
          border: Border.all(color: ThalabPalette.line(context)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 20,
                color: enabled ? color : ThalabPalette.inkTertiary(context)),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: ThalabType.caption.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: ThalabPalette.ink(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(double screenH, VerseCardTheme t, {bool editable = false}) {
    final art = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: screenH * 0.34),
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
              showFrame: _showFrame,
              layout: _layout,
              ratio: _ratio,
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ThalabPalette.surfaceSunken(context),
        borderRadius: BorderRadius.circular(ThalabRadius.hero),
        border: Border.all(color: ThalabPalette.line(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(child: art),
          if (editable) ...[
            const SizedBox(height: ThalabSpace.x2),
            // الشيبس تحت الإطار بالكامل: ما تقطعش حدود الكارت.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _toggleChip('اسم الآية', _showRef,
                    () => _update(() => _showRef = !_showRef)),
                const SizedBox(width: ThalabSpace.x2),
                _toggleChip('اسم التطبيق', _showApp,
                    () => _update(() => _showApp = !_showApp)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _toggleChip(String label, bool on, VoidCallback onTap) {
    final accent = ThalabPalette.accent(context);
    return ThalabPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: ThalabPalette.surface(context),
          borderRadius: BorderRadius.circular(ThalabRadius.pill),
          border: Border.all(
              color: on ? accent : ThalabPalette.lineStrong(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(on ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                size: 12,
                color: on ? accent : ThalabPalette.inkTertiary(context)),
            const SizedBox(width: 4),
            Text(label,
                style: ThalabType.caption.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: ThalabPalette.inkSecondary(context))),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text,
          style: ThalabType.label.copyWith(
              fontWeight: FontWeight.w900, color: ThalabPalette.ink(context))),
    );
  }
}

class _Segmented extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  const _Segmented(
      {required this.labels, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: ThalabPalette.surfaceSunken(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ThalabPalette.line(context)),
      ),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: ThalabMotion.fast,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected
                        ? ThalabPalette.accent(context)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    labels[i],
                    style: ThalabType.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: i == selected
                          ? ThalabPalette.onAccent(context)
                          : ThalabPalette.ink(context),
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
