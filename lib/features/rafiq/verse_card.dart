import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/dua_journal.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../media/media_events.dart';
import 'dua_journal_screen.dart';
import 'hifz.dart';
import 'verse_library.dart';

/// عرض البطاقة المنطقي. الصورة المُصدَّرة = هذا العرض × 2.5 ≈ 1000px.
const double kVerseCardWidth = 400;

/// سطر الإسناد الصادق (#57) في ARB (`verseCardSourceLine`): نص الآيات
/// من حزمة quran 1.3.3 المحزومة، والحزمة لا توثّق مصدر نصّها الأصلي —
/// فلا نسبة لطبعة أو جهة بعينها. النص نفسه يأتي دائمًا من مصدر
/// التطبيق (quran.getVerse في القارئ)، ولا يُكتب أو يُخترع هنا أبدًا.

class VerseCardTheme {
  /// معرّف ثابت لا نص عرض؛ الاسم المعروض من ARB حسب الترتيب.
  final String name;
  final List<Color> colors;
  final Color text;
  final Color accent;
  const VerseCardTheme(this.name, this.colors, this.text, this.accent);
}

/// الثيمات مرتبة بترتيب الحفظ: الفهرس محفوظ في التفضيلات، فالجديد
/// يُضاف في الآخر فقط حتى لا يتغيّر معنى فهرس محفوظ عند مستخدم.
/// لون التمييز مختار ليقرأ سطر المرجع الصغير بتباين ≥ 4.5 على طرفي
/// التدرّج (كان برتقالي الثعلب الخام 2.78 على «ورقي»).
List<VerseCardTheme> verseCardThemes = <VerseCardTheme>[
  VerseCardTheme(
    'paper',
    [Color(0xFFFFFBF4), Color(0xFFFFEBD2)],
    Color(0xFF2A2118),
    Color(0xFFB44A08),
  ),
  VerseCardTheme(
    'sand',
    [Color(0xFFFDF4DE), Color(0xFFF1D794)],
    Color(0xFF3A2C0F),
    Color(0xFF7A4D06),
  ),
  VerseCardTheme(
    'sky',
    [Color(0xFFFFF1E6), Color(0xFFFFC9A3)],
    Color(0xFF3D1A08),
    Color(0xFF8A2A06),
  ),
  VerseCardTheme(
    'berry',
    [Color(0xFFFFE9D6), Color(0xFFFF9F5A)],
    Color(0xFF3D1A08),
    Color(0xFF6E2306),
  ),
  VerseCardTheme(
    'emerald',
    [Color(0xFF333B2C), Color(0xFF46523C)],
    Color(0xFFFFF7ED),
    Color(0xFFF1D794),
  ),
  VerseCardTheme(
    'night',
    [Color(0xFF211E1A), Color(0xFF3D362C)],
    Color(0xFFF4F1EA),
    Color(0xFFF7B267),
  ),
  VerseCardTheme(
    'rose',
    [Color(0xFFFFF0EB), Color(0xFFF5C6B8)],
    Color(0xFF3D1A08),
    Color(0xFF8A2E14),
  ),
  VerseCardTheme(
    'sea',
    [Color(0xFF2B1A0E), Color(0xFF4A2A12)],
    Color(0xFFFFE8C7),
    Color(0xFFFFC46B),
  ),
  // قوالب الهوية النهارية المشمسة — في الآخر حتى لا يتغير فهرس محفوظ.
  VerseCardTheme(
    'ember',
    [Color(0xFFA93212), Color(0xFFB83A18)],
    Color(0xFFFFF7ED),
    Color(0xFFFFE4C4),
  ),
  VerseCardTheme(
    'ivorySage',
    [Color(0xFFFFF7ED), Color(0xFFEEF1E8)],
    Color(0xFF2B241C),
    Color(0xFF8A2E14),
  ),
  VerseCardTheme(
    'warmNight',
    [Color(0xFF211E1A), Color(0xFF3A2C22)],
    Color(0xFFFFF1E5),
    Color(0xFFF7B267),
  ),
  VerseCardTheme(
    'quietGold',
    [Color(0xFFFFF3D6), Color(0xFFF1D794)],
    Color(0xFF3A2C0F),
    Color(0xFF7A4D06),
  ),
];

String toArabicDigits(int number) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  return number.toString().split('').map((c) {
    final d = int.tryParse(c);
    return d == null ? c : eastern[d];
  }).join();
}

/// تفضيلات تصميم البطاقة المحفوظة.
///
/// قرار النسخة الاحتياطية: كل مفاتيح `verse_card_*` تدخل النسخة
/// الاحتياطية (انظر backup_prefs.dart — القائمة قائمة منع للأسرار
/// والمحلي للجهاز، وهذه تفضيلات تصميم عادية لا سرّ فيها ولا مسار
/// جهاز، وقيمتها أن يجد المستخدم قالبه على جهازه الجديد). الصورة
/// المحفوظة نفسها ملف معرض لا يدخل نسخة التفضيلات. القرار مختبَر
/// في verse_card_test.dart (تصدير واسترجاع كل المفاتيح).
class VerseCardPrefs {
  int theme;
  double font;
  int layout; // 0 هادئ، 1 مزخرف، 2 قوس
  int ratio; // 0 تلقائي، 1 مربع، 2 قصة
  int align; // 0 وسط، 1 يمين (بداية RTL)، 2 ضبط
  int background; // 0 تدرّج، 1 سادة، 2 نقاط، 3 أقواس
  bool showRef;
  bool showApp;
  bool showSource;

  VerseCardPrefs({
    this.theme = 0,
    this.font = 24,
    this.layout = 0,
    this.ratio = 0,
    this.align = 0,
    this.background = 0,
    this.showRef = true,
    this.showApp = true,
    this.showSource = true,
  });

  static const List<String> keys = <String>[
    'verse_card_theme',
    'verse_card_font',
    'verse_card_layout',
    'verse_card_ratio',
    'verse_card_align',
    'verse_card_background',
    'verse_card_show_ref',
    'verse_card_show_app',
    'verse_card_show_source',
  ];

  /// يقرأ ويقصّ كل قيمة لمداها: نسخة احتياطية قديمة/معدّلة يدويًا
  /// لا يجوز أن توقّع الورقة بفهرس خارج القائمة.
  factory VerseCardPrefs.fromPrefs(SharedPreferences p) => VerseCardPrefs(
        theme: (p.getInt('verse_card_theme') ?? 0)
            .clamp(0, verseCardThemes.length - 1),
        font: (p.getDouble('verse_card_font') ?? 24).clamp(16.0, 32.0),
        layout: (p.getInt('verse_card_layout') ?? 0).clamp(0, 2),
        ratio: (p.getInt('verse_card_ratio') ?? 0).clamp(0, 2),
        align: (p.getInt('verse_card_align') ?? 0).clamp(0, 2),
        background: (p.getInt('verse_card_background') ?? 0).clamp(0, 3),
        showRef: p.getBool('verse_card_show_ref') ?? true,
        showApp: p.getBool('verse_card_show_app') ?? true,
        showSource: p.getBool('verse_card_show_source') ?? true,
      );

  Future<void> save(SharedPreferences p) async {
    await p.setInt('verse_card_theme', theme);
    await p.setDouble('verse_card_font', font);
    await p.setInt('verse_card_layout', layout);
    await p.setInt('verse_card_ratio', ratio);
    await p.setInt('verse_card_align', align);
    await p.setInt('verse_card_background', background);
    await p.setBool('verse_card_show_ref', showRef);
    await p.setBool('verse_card_show_app', showApp);
    await p.setBool('verse_card_show_source', showSource);
  }

  TextAlign get textAlign => switch (align) {
        1 => TextAlign.right,
        2 => TextAlign.justify,
        _ => TextAlign.center,
      };
}

/// بطاقة الآية. المعاينة والصورة المُصدَّرة من نفس هذا الودجت تمامًا،
/// فما يراه المستخدم هو ما يُحفظ/يُشارك بلا فرق.
class VerseCardArt extends StatelessWidget {
  final String verse;
  final String surah;
  final String verseDigits;
  final VerseCardTheme theme;
  final double fontSize;
  final bool showSurah;
  final bool showApp;
  final bool showSource;
  final int layout;
  final int ratio;
  final int align;
  final int background;

  /// نصوص البطاقة نفسها (مرجع/شعار/مصدر) تأتي مترجمة من الورقة؛
  /// وبلا تمريرها تُؤخذ من لغة الواجهة الحالية.
  final String? referenceLabel;
  final String? brandLabel;
  final String? sourceLabel;

  const VerseCardArt({
    super.key,
    required this.verse,
    required this.surah,
    required this.verseDigits,
    required this.theme,
    required this.fontSize,
    required this.showSurah,
    required this.showApp,
    this.showSource = true,
    this.layout = 0,
    this.ratio = 0,
    this.align = 0,
    this.background = 0,
    this.referenceLabel,
    this.brandLabel,
    this.sourceLabel,
  });

  TextAlign get _textAlign => switch (align) {
        1 => TextAlign.right,
        2 => TextAlign.justify,
        _ => TextAlign.center,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = theme;
    final ornate = layout == 1;
    final arch = layout == 2;
    final framed = ornate || arch;
    final len = verse.length;
    final autoScale = len > 420 ? 0.82 : (len > 220 ? 0.9 : 1.0);
    final verseSize = fontSize * autoScale;
    final minH = ratio == 1
        ? kVerseCardWidth
        : (ratio == 2 ? kVerseCardWidth * 16 / 9 : 0.0);

    // مساحة محجوزة لشارة التطبيق (أعلى البطاقة في المؤطر، وأسفلها في الهادئ)
    final double topPad = (framed && showApp) ? 74 : 44;
    final double bottomPad = (!framed && showApp) ? 62 : 44;

    final referenceText =
        referenceLabel ?? l10n.verseCardReference(surah, verseDigits);
    final Widget reference = framed
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: t.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              referenceText,
              style: TextStyle(
                color: t.accent,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          )
        : Text(
            referenceText,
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (framed) ...[
            _Ornament(color: t.accent),
            const SizedBox(height: 22),
          ] else ...[
            Center(
              child: Container(
                width: 34,
                height: 2,
                decoration: BoxDecoration(
                  color: t.accent.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
          Text(
            '﴿$verse﴾',
            textAlign: _textAlign,
            textDirection: TextDirection.rtl,
            style: GoogleFonts.amiriQuran(
              fontSize: verseSize,
              height: 2.1,
              color: t.text,
            ),
          ),
          if (showSurah) ...[
            const SizedBox(height: 22),
            if (framed) ...[
              _Ornament(color: t.accent),
              const SizedBox(height: 16),
            ] else ...[
              Center(
                child: Container(
                  width: 34,
                  height: 1.5,
                  color: t.accent.withValues(alpha: 0.35),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Center(child: reference),
          ],
          if (showSource) ...[
            const SizedBox(height: 14),
            Text(
              sourceLabel ?? l10n.verseCardSourceLine,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: t.text.withValues(alpha: 0.62),
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );

    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipOval(
          child: Image.asset(
            'assets/images/fox_icon.png',
            width: framed ? 30 : 20,
            height: framed ? 30 : 20,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          brandLabel ??
              (framed ? l10n.verseCardBrandShort : l10n.verseCardBrand),
          style: TextStyle(
            color: framed ? t.accent : t.text.withValues(alpha: 0.6),
            fontWeight: framed ? FontWeight.w900 : FontWeight.w700,
            fontSize: framed ? 15 : 11,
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
          gradient: background == 1
              ? null
              : LinearGradient(
                  colors: t.colors,
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
          color: background == 1 ? t.colors.first : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (background == 2 || background == 3)
              Positioned.fill(
                child: CustomPaint(
                  painter: _CardPatternPainter(
                    color: t.accent,
                    arches: background == 3,
                  ),
                ),
              ),
            if (arch)
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(170),
                        bottom: Radius.circular(20),
                      ),
                      border: Border.all(
                        color: t.accent.withValues(alpha: 0.45),
                        width: 1.3,
                      ),
                    ),
                  ),
                ),
              ),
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
                top: framed ? 26 : null,
                bottom: framed ? null : 22,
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

/// نقش خلفية مرسوم بالكود (بلا أصول جديدة): نقاط هادئة أو أقواس
/// متكررة بشفافية منخفضة حتى لا تنافس نص الآية.
class _CardPatternPainter extends CustomPainter {
  final Color color;
  final bool arches;
  const _CardPatternPainter({required this.color, required this.arches});

  @override
  void paint(Canvas canvas, Size size) {
    if (arches) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = color.withValues(alpha: 0.13);
      const w = 56.0;
      const h = 84.0;
      for (double x = -w / 2; x < size.width + w; x += w) {
        for (double y = -h / 3; y < size.height + h; y += h) {
          final rect = Rect.fromLTWH(x, y, w, h);
          final path = Path()
            ..moveTo(rect.left, rect.bottom)
            ..lineTo(rect.left, rect.top + w / 2)
            ..arcToPoint(
              Offset(rect.right, rect.top + w / 2),
              radius: const Radius.circular(w / 2),
            )
            ..lineTo(rect.right, rect.bottom);
          canvas.drawPath(path, paint);
        }
      }
    } else {
      final paint = Paint()..color = color.withValues(alpha: 0.16);
      const step = 26.0;
      var row = 0;
      for (double y = step / 2; y < size.height; y += step, row++) {
        final offset = row.isOdd ? step / 2 : 0.0;
        for (double x = step / 2 + offset; x < size.width; x += step) {
          canvas.drawCircle(Offset(x, y), 1.7, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CardPatternPainter old) =>
      old.color != color || old.arches != arches;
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
///
/// صحّة الالتقاط:
/// - ننتظر نهاية الإطار واكتمال الرسم، فلا تُلتقط معاينة قبل آخر
///   تغيير في القالب/الخط.
/// - زوايا البطاقة مستديرة وشفافة، وJPEG بلا قناة ألفا كان يحوّلها
///   سوداء؛ تُسطّح الشفافية على لون خلفية البطاقة نفسه قبل الترميز.
Future<Uint8List?> captureVerseCard(GlobalKey key, {Color? background}) async {
  try {
    final boundary =
        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    if (boundary.debugNeedsPaint) {
      // جدولة إطار صراحة: انتظار endOfFrame وحده قد يعلّق إن لم يكن
      // هناك إطار قادم (شاشة ساكنة بعد آخر تغيير في القالب).
      SchedulerBinding.instance.scheduleFrame();
      await SchedulerBinding.instance.endOfFrame;
    }
    final h = boundary.size.height;
    final ratio = h <= 0 ? 2.5 : (2400 / h).clamp(1.0, 2.5).toDouble();
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) return null;
    final bg = background ?? Colors.white;
    return await compute(
      _flattenToJpeg,
      (data.buffer.asUint8List(), bg.toARGB32()),
    );
  } catch (e) {
    debugPrint('verse card capture failed: $e');
    return null;
  }
}

/// يُسطّح PNG ذا شفافية على [backgroundArgb] ويرمّزه JPEG.
/// مكشوف للاختبار: الزاوية الشفافة يجب أن تخرج بلون الخلفية لا أسود.
@visibleForTesting
Uint8List flattenVerseCardJpeg(Uint8List png, int backgroundArgb) =>
    _flattenToJpeg((png, backgroundArgb));

Uint8List _flattenToJpeg((Uint8List, int) args) {
  final (png, argb) = args;
  final decoded = img.decodePng(png);
  if (decoded == null) return png;
  final flat = img.Image(width: decoded.width, height: decoded.height);
  img.fill(
    flat,
    color: img.ColorRgb8(
      (argb >> 16) & 0xFF,
      (argb >> 8) & 0xFF,
      argb & 0xFF,
    ),
  );
  img.compositeImage(flat, decoded);
  return Uint8List.fromList(img.encodeJpg(flat, quality: 90));
}

// =============================================================================
// ورقة واحدة: معاينة + تخصيص + نسخ + مشاركة + حفظ (بدل خطوات منفصلة)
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

  VerseCardPrefs _prefs = VerseCardPrefs();
  bool _busy = false;
  bool _saving = false;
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
    setState(() => _prefs = VerseCardPrefs.fromPrefs(p));
  }

  Future<void> _savePrefs() async {
    final p = await SharedPreferences.getInstance();
    await _prefs.save(p);
  }

  void _update(VoidCallback fn) {
    setState(fn);
    _savePrefs();
  }

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String get _digits =>
      _isArabic ? toArabicDigits(widget.verseNum) : '${widget.verseNum}';

  String _reference(AppLocalizations l10n) =>
      l10n.verseCardReference(widget.surahName, _digits);

  String _plainText(AppLocalizations l10n) =>
      '﴿${widget.verseText}﴾\n— ${_reference(l10n)}';

  void _flash(String text) {
    setState(() => _note = text);
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _note = null);
    });
  }

  Future<void> _copy(AppLocalizations l10n) async {
    Haptics.selectionClick();
    await Clipboard.setData(ClipboardData(text: _plainText(l10n)));
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _shareText(AppLocalizations l10n) async {
    Haptics.selectionClick();
    try {
      await Share.share(_plainText(l10n));
    } catch (e) {
      debugPrint('verse text share failed: $e');
    }
  }

  String get _fileName => 'thalab_verse_${widget.surahNum}_${widget.verseNum}_'
      '${DateTime.now().millisecondsSinceEpoch}.jpg';

  Future<void> _shareImage(AppLocalizations l10n) async {
    if (_busy) return;
    Haptics.lightImpact();
    setState(() => _busy = true);
    final bytes = await captureVerseCard(
      _cardKey,
      background: verseCardThemes[_prefs.theme].colors.first,
    );
    if (bytes == null) {
      if (!mounted) return;
      setState(() => _busy = false);
      _flash(l10n.verseCardCaptureFailed);
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      // اسم فريد كل مرة: إعادة استعمال نفس المسار كانت قد تُرسل
      // نسخة مخزّنة من قالب سابق في بعض تطبيقات المشاركة.
      final file = File('${dir.path}/$_fileName');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/jpeg'),
      ], text: _plainText(l10n));
    } catch (e) {
      debugPrint('verse image share failed: $e');
      if (mounted) _flash(l10n.verseCardShareImageFailed);
    }
    if (mounted) setState(() => _busy = false);
  }

  /// حفظ مباشر في المعرض (ألبوم Thalab) بنفس طريق محرر الصور:
  /// photo_manager الموجودة أصلًا، وإشعار المعرض بالأصل الجديد.
  Future<void> _saveImage(AppLocalizations l10n) async {
    if (_busy) return;
    Haptics.lightImpact();
    setState(() {
      _busy = true;
      _saving = true;
    });
    final bytes = await captureVerseCard(
      _cardKey,
      background: verseCardThemes[_prefs.theme].colors.first,
    );
    if (bytes == null) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _saving = false;
      });
      _flash(l10n.verseCardCaptureFailed);
      return;
    }
    try {
      final name = _fileName;
      final saved = await PhotoManager.editor.saveImage(
        bytes,
        filename: name,
        title: name,
        relativePath: 'Pictures/Thalab',
      );
      MediaEvents.savedAsset(saved);
      if (mounted) _flash(l10n.verseCardSavedToGallery);
    } catch (e) {
      debugPrint('verse image save failed: $e');
      if (mounted) _flash(l10n.verseCardSaveFailed);
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _saving = false;
      });
    }
  }

  Future<void> _toggleBookmark(AppLocalizations l10n) async {
    Haptics.selectionClick();
    final next = await VerseLibraryStore.update(
      widget.surahNum,
      widget.verseNum,
      (m) => m.copyWith(bookmarked: !m.bookmarked),
    );
    if (!mounted) return;
    setState(() => _mark = next);
    widget.onMarksChanged?.call();
    _flash(
      next?.bookmarked == true
          ? l10n.verseCardMarkSaved
          : l10n.verseCardMarkRemoved,
    );
  }

  Future<void> _toggleHighlight(AppLocalizations l10n) async {
    Haptics.selectionClick();
    final next = await VerseLibraryStore.update(
      widget.surahNum,
      widget.verseNum,
      (m) => m.copyWith(highlighted: !m.highlighted),
    );
    if (!mounted) return;
    setState(() => _mark = next);
    widget.onMarksChanged?.call();
    _flash(
      next?.highlighted == true
          ? l10n.verseCardHighlighted
          : l10n.verseCardHighlightRemoved,
    );
  }

  Future<void> _editNote(AppLocalizations l10n) async {
    Haptics.selectionClick();
    final controller = TextEditingController(text: _mark?.note ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.verseCardNoteTitle(_digits)),
        content: TextField(
          controller: controller,
          maxLines: 4,
          autofocus: true,
          decoration: InputDecoration(
            hintText: l10n.verseCardNoteHint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.commonSave),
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
    _flash(saved.isEmpty ? l10n.verseCardNoteDeleted : l10n.verseCardNoteSaved);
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
      child: Semantics(
        button: true,
        selected: active,
        label: label,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            backgroundColor:
                active ? ThalabTheme.foxOrange.withValues(alpha: 0.14) : null,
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
          label:
              Text(label, style: TextStyle(color: textColor, fontSize: 12.5)),
        ),
      ),
    );
  }

  List<String> _themeNames(AppLocalizations l10n) => [
        l10n.verseCardThemePaper,
        l10n.verseCardThemeSand,
        l10n.verseCardThemeSky,
        l10n.verseCardThemeBerry,
        l10n.verseCardThemeEmerald,
        l10n.verseCardThemeNight,
        l10n.verseCardThemeRose,
        l10n.verseCardThemeSea,
        l10n.verseCardThemeEmber,
        l10n.verseCardThemeIvorySage,
        l10n.verseCardThemeWarmNight,
        l10n.verseCardThemeQuietGold,
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor =
        isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;
    final border = isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    final muted = isDark ? Colors.white60 : ThalabTheme.mutedSlate;
    final screenH = MediaQuery.of(context).size.height;
    final t = verseCardThemes[_prefs.theme];
    final themeNames = _themeNames(l10n);
    // حركة عناصر التحكم من توكنات الحركة وتحترم تقليل الحركة؛
    // المعاينة نفسها فورية بلا أنيميشن حتى لا يُلتقط إطار وسط حركة.
    final controlDuration =
        ThalabMotion.effective(context, ThalabMotion.navItem);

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
                        _reference(l10n),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.verseCardSubtitle,
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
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
                  // المعاينة الحية: نفس ودجت الصورة المُصدَّرة.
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
                            child: Semantics(
                              image: true,
                              label:
                                  '${_reference(l10n)} — ${themeNames[_prefs.theme]}. ${widget.verseText}',
                              child: ExcludeSemantics(
                                child: RepaintBoundary(
                                  key: _cardKey,
                                  child: VerseCardArt(
                                    verse: widget.verseText,
                                    surah: widget.surahName,
                                    verseDigits: _digits,
                                    theme: t,
                                    fontSize: _prefs.font,
                                    showSurah: _prefs.showRef,
                                    showApp: _prefs.showApp,
                                    showSource: _prefs.showSource,
                                    layout: _prefs.layout,
                                    ratio: _prefs.ratio,
                                    align: _prefs.align,
                                    background: _prefs.background,
                                    referenceLabel: _reference(l10n),
                                    brandLabel: _prefs.layout == 0
                                        ? l10n.verseCardBrand
                                        : l10n.verseCardBrandShort,
                                    sourceLabel: l10n.verseCardSourceLine,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _label(l10n.verseCardColors, textColor),
                  SizedBox(
                    height: 74,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: verseCardThemes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final th = verseCardThemes[i];
                        final selected = i == _prefs.theme;
                        return Semantics(
                          button: true,
                          selected: selected,
                          label: themeNames[i],
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _update(() => _prefs.theme = i),
                            child: SizedBox(
                              width: 52,
                              child: ExcludeSemantics(
                                child: Column(
                                  children: [
                                    AnimatedContainer(
                                      duration: controlDuration,
                                      curve: ThalabMotion.micro,
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient:
                                            LinearGradient(colors: th.colors),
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
                                      themeNames[i],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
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
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  _label(l10n.verseCardLayout, textColor),
                  _Segmented(
                    labels: [
                      l10n.verseCardLayoutCalm,
                      l10n.verseCardLayoutOrnate,
                      l10n.verseCardLayoutArch,
                    ],
                    selected: _prefs.layout,
                    onChanged: (i) => _update(() => _prefs.layout = i),
                  ),
                  const SizedBox(height: 16),
                  _label(l10n.verseCardBackground, textColor),
                  _Segmented(
                    labels: [
                      l10n.verseCardBgGradient,
                      l10n.verseCardBgSolid,
                      l10n.verseCardBgDots,
                      l10n.verseCardBgArches,
                    ],
                    selected: _prefs.background,
                    onChanged: (i) => _update(() => _prefs.background = i),
                  ),
                  const SizedBox(height: 16),
                  _label(l10n.verseCardRatio, textColor),
                  _Segmented(
                    labels: [
                      l10n.verseCardRatioAuto,
                      l10n.verseCardRatioSquare,
                      l10n.verseCardRatioStory,
                    ],
                    selected: _prefs.ratio,
                    onChanged: (i) => _update(() => _prefs.ratio = i),
                  ),
                  const SizedBox(height: 16),
                  _label(l10n.verseCardAlign, textColor),
                  _Segmented(
                    labels: [
                      l10n.verseCardAlignCenter,
                      l10n.verseCardAlignStart,
                      l10n.verseCardAlignJustify,
                    ],
                    selected: _prefs.align,
                    onChanged: (i) => _update(() => _prefs.align = i),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                          child: _label(l10n.verseCardFontSize, textColor)),
                      Text(
                        '${_prefs.font.round()}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: muted,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.verseCardFontReset,
                        icon: Icon(Icons.restart_alt_rounded,
                            size: 18, color: muted),
                        onPressed: _prefs.font == 24
                            ? null
                            : () => _update(() => _prefs.font = 24),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: l10n.verseCardFontDecrease,
                        icon: Icon(Icons.text_decrease_rounded,
                            size: 18, color: muted),
                        onPressed: _prefs.font <= 16
                            ? null
                            : () => _update(
                                  () => _prefs.font =
                                      (_prefs.font - 1).clamp(16.0, 32.0),
                                ),
                      ),
                      Expanded(
                        child: Slider(
                          value: _prefs.font,
                          min: 16,
                          max: 32,
                          divisions: 16,
                          label: '${_prefs.font.round()}',
                          semanticFormatterCallback: (v) =>
                              '${l10n.verseCardFontSize} ${v.round()}',
                          activeColor: ThalabTheme.foxOrange,
                          onChanged: (v) => setState(() => _prefs.font = v),
                          onChangeEnd: (_) => _savePrefs(),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.verseCardFontIncrease,
                        icon: Icon(Icons.text_increase_rounded,
                            size: 20, color: muted),
                        onPressed: _prefs.font >= 32
                            ? null
                            : () => _update(
                                  () => _prefs.font =
                                      (_prefs.font + 1).clamp(16.0, 32.0),
                                ),
                      ),
                    ],
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: border),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        children: [
                          SwitchListTile(
                            dense: true,
                            title: Text(
                              l10n.verseCardShowRef,
                              style: TextStyle(fontSize: 13, color: textColor),
                            ),
                            activeThumbColor: ThalabTheme.foxOrange,
                            value: _prefs.showRef,
                            onChanged: (v) => _update(() => _prefs.showRef = v),
                          ),
                          Divider(height: 1, color: border),
                          SwitchListTile(
                            dense: true,
                            title: Text(
                              l10n.verseCardShowSource,
                              style: TextStyle(fontSize: 13, color: textColor),
                            ),
                            subtitle: Text(
                              l10n.verseCardSourceLine,
                              style: TextStyle(fontSize: 10.5, color: muted),
                            ),
                            activeThumbColor: ThalabTheme.foxOrange,
                            value: _prefs.showSource,
                            onChanged: (v) =>
                                _update(() => _prefs.showSource = v),
                          ),
                          Divider(height: 1, color: border),
                          SwitchListTile(
                            dense: true,
                            title: Text(
                              l10n.verseCardShowApp,
                              style: TextStyle(fontSize: 13, color: textColor),
                            ),
                            activeThumbColor: ThalabTheme.foxOrange,
                            value: _prefs.showApp,
                            onChanged: (v) => _update(() => _prefs.showApp = v),
                          ),
                        ],
                      ),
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
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _note!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: ThalabTheme.foxOrange,
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    _markAction(
                      icon: _mark?.bookmarked == true
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      label: l10n.verseCardSaveMark,
                      active: _mark?.bookmarked == true,
                      onTap: () => _toggleBookmark(l10n),
                      textColor: textColor,
                      border: border,
                    ),
                    const SizedBox(width: 10),
                    _markAction(
                      icon: Icons.highlight_rounded,
                      label: l10n.verseCardHighlight,
                      active: _mark?.highlighted == true,
                      onTap: () => _toggleHighlight(l10n),
                      textColor: textColor,
                      border: border,
                    ),
                    const SizedBox(width: 10),
                    _markAction(
                      icon: Icons.edit_note_rounded,
                      label: l10n.verseCardNote,
                      active: (_mark?.note ?? '').isNotEmpty,
                      onTap: () => _editNote(l10n),
                      textColor: textColor,
                      border: border,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // حفظي ودفتر دعائي (R5) في صف واحد حتى لا تطول
                // الورقة: الدعاء يرتبط بمرجع الآية فقط، بلا نسخ نصها.
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () async {
                          final added = await HifzStore.add(
                            widget.surahNum,
                            widget.verseNum,
                            widget.verseNum,
                          );
                          if (!mounted) return;
                          setState(() => _note =
                              added ? l10n.hifzAdded : l10n.hifzAlreadyAdded);
                        },
                        icon: Icon(
                          Icons.record_voice_over_rounded,
                          size: 18,
                          color: ThalabTheme.foxOrange,
                        ),
                        label: Text(
                          l10n.hifzVerseAction,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Tooltip(
                        message: l10n.duaVerseAction,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DuaJournalScreen(
                                  initialLink: DuaLink.verse(
                                    surah: widget.surahNum,
                                    verse: widget.verseNum,
                                    surahName: widget.surahName,
                                  ),
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                            Icons.menu_book_rounded,
                            size: 18,
                            color: ThalabTheme.foxOrange,
                          ),
                          label: Text(
                            l10n.duaTitle,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => _copy(l10n),
                        icon: Icon(
                          _copied ? Icons.check_rounded : Icons.copy_rounded,
                          size: 18,
                          color: ThalabTheme.foxOrange,
                        ),
                        label: Text(
                          _copied ? l10n.verseCardCopied : l10n.verseCardCopy,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => _shareText(l10n),
                        icon: Icon(
                          Icons.notes_rounded,
                          size: 18,
                          color: ThalabTheme.foxOrange,
                        ),
                        label: Text(l10n.verseCardShareText),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _busy ? null : () => _saveImage(l10n),
                        icon: _busy && _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                Icons.download_rounded,
                                size: 20,
                                color: ThalabTheme.foxOrange,
                              ),
                        label: Text(
                          _busy && _saving
                              ? l10n.verseCardPreparing
                              : l10n.verseCardSaveImage,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ThalabTheme.foxOrange,
                          foregroundColor: ThalabTheme.onAccent,
                          minimumSize: const Size(0, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _busy ? null : () => _shareImage(l10n),
                        icon: _busy && !_saving
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: ThalabTheme.onAccent,
                                ),
                              )
                            : const Icon(Icons.image_rounded, size: 20),
                        label: Text(
                          _busy && !_saving
                              ? l10n.verseCardPreparing
                              : l10n.verseCardShareImage,
                        ),
                      ),
                    ),
                  ],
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
    final textColor =
        isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;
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
              child: Semantics(
                button: true,
                selected: i == selected,
                label: labels[i],
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration:
                        ThalabMotion.effective(context, ThalabMotion.navItem),
                    curve: ThalabMotion.micro,
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected
                          ? ThalabTheme.foxOrange
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color:
                              i == selected ? ThalabTheme.onAccent : textColor,
                        ),
                      ),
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
