import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;

/// عرض البطاقة المنطقي (بكسل منطقي). الصورة المُصدَّرة = هذا العرض × 2.5 ≈ 1000px.
const double kVerseCardWidth = 400;

class VerseCardTheme {
  final String name;
  final List<Color> colors;
  final Color text;
  final Color accent;
  const VerseCardTheme(this.name, this.colors, this.text, this.accent);
}

const List<VerseCardTheme> verseCardThemes = <VerseCardTheme>[
  VerseCardTheme('ورقي', [Color(0xFFFFFBF4), Color(0xFFFFE9CF)], Color(0xFF2A2118), Color(0xFFE86A17)),
  VerseCardTheme('ليلي', [Color(0xFF161A23), Color(0xFF2B3140)], Color(0xFFF4F1EA), Color(0xFFF7B267)),
  VerseCardTheme('زمردي', [Color(0xFF0F3D30), Color(0xFF1E6B52)], Color(0xFFF6FFF9), Color(0xFFF3D27A)),
  VerseCardTheme('ذهبي', [Color(0xFFFDF4DE), Color(0xFFF1D794)], Color(0xFF3A2C0F), Color(0xFF8A5A0B)),
];

/// بطاقة الآية: نفس التصميم في المعاينة وفي الصورة المُصدَّرة.
class VerseCardArt extends StatelessWidget {
  final String verse;
  final String surah;
  final String verseDigits;
  final VerseCardTheme theme;
  final double fontSize;
  final bool showSurah;
  final bool showApp;

  const VerseCardArt({
    super.key,
    required this.verse,
    required this.surah,
    required this.verseDigits,
    required this.theme,
    required this.fontSize,
    required this.showSurah,
    required this.showApp,
  });

  @override
  Widget build(BuildContext context) {
    final t = theme;
    // الآيات الطويلة تصغّر خطها تلقائياً حتى لا تطول البطاقة بلا داع
    final len = verse.length;
    final autoScale = len > 420 ? 0.84 : (len > 220 ? 0.92 : 1.0);
    final verseSize = fontSize * autoScale;

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
      width: kVerseCardWidth,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: t.colors,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Stack(
        children: [
          // إطار داخلي رفيع يعطي البطاقة طابعاً أنيقاً
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: t.accent.withOpacity(0.35), width: 1),
                ),
              ),
            ),
          ),
          // زخرفة خفيفة في الزاوية
          Positioned(
            top: -40,
            left: -40,
            child: Icon(Icons.auto_awesome_rounded, size: 170, color: t.accent.withOpacity(0.06)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(34, 34, 34, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipOval(
                      child: Image.asset(
                        'assets/images/fox_head.png',
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'الثعلب',
                      style: TextStyle(color: t.accent, fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _Ornament(color: t.accent),
                const SizedBox(height: 22),
                Text(
                  '﴿$verse﴾',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: GoogleFonts.amiriQuran(
                    fontSize: verseSize,
                    height: 2.05,
                    color: t.text,
                  ),
                ),
                const SizedBox(height: 20),
                _Ornament(color: t.accent),
                if (showSurah) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: t.accent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'سورة $surah  •  آية $verseDigits',
                      style: TextStyle(color: t.accent, fontWeight: FontWeight.w800, fontSize: 12.5),
                    ),
                  ),
                ],
                if (showApp) ...[
                  const SizedBox(height: 12),
                  Text(
                    'المصحف الشريف • تطبيق الثعلب',
                    style: TextStyle(
                      color: t.text.withOpacity(0.55),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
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
    final line = Expanded(child: Container(height: 1, color: color.withOpacity(0.35)));
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Transform.rotate(
            angle: 0.785,
            child: Container(width: 6, height: 6, color: color),
          ),
        ),
        Expanded(child: Container(height: 1, color: color.withOpacity(0.35))),
      ],
    );
  }
}

/// يلتقط البطاقة كصورة JPEG بحجم معقول (لا تتجاوز ~2400px طولاً).
/// يعيد null عند الفشل بدل أن يوقف المشاركة.
Future<Uint8List?> captureVerseCard(GlobalKey key) async {
  try {
    final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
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
