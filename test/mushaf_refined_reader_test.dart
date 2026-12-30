// تصور المصحف المضبوط: فكرة ٥ أزرار عائمة صغيرة نفس الحجم،
// شريط علوي صغير بالتشكيل وسهم يمين، خلفية مطابقة، وإطار
// اسم سورة مزخرف داخل فجوة العنوان لا فوق النص.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran/quran.dart' as quran;
import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/lib_source.dart';

String _strip(String value) => value
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
    .replaceAll('إ', 'ا')
    .replaceAll('أ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ين', 'ون');

void main() {
  test('أسماء السور بالتشكيل حروفها هي أسماء الحزمة', () {
    for (var surah = 1; surah <= 114; surah++) {
      expect(
        _strip(mushafVocalizedSurahName(surah)),
        _strip(quran.getSurahNameArabic(surah)),
        reason: 'سورة $surah',
      );
    }
    expect(mushafVocalizedSurahName(18), 'الْكَهْفِ');
  });

  test('إطار السورة داخل فجوة العنوان ولا يغطي بسملة أو آية', () {
    const image = Rect.fromLTWH(10, 0, 360, 600);
    final rect = mushafSurahBannerRect(
      imageRect: image,
      previousVerseBottom: 300,
      firstVerseTop: 384,
      hasBasmala: true,
    )!;
    expect(rect.top, greaterThanOrEqualTo(300));
    // البسملة في النصف السفلي من الفجوة، والإطار فوقها.
    expect(rect.bottom, lessThan(342));
    expect(rect.width, closeTo(331.2, 0.01));
    // فجوة ضيقة: لا إطار بدل تغطية حرف.
    expect(
      mushafSurahBannerRect(
        imageRect: image,
        previousVerseBottom: 300,
        firstVerseTop: 324,
        hasBasmala: true,
      ),
      isNull,
    );
  });

  test('أزرار عائمة نفس الحجم وشريط صغير وخلفية مطابقة', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');
    final page = libSource('lib/features/rafiq/quran_reader_page.dart');
    expect(reader, contains('width: 44'));
    expect(reader, contains('height: 44'));
    expect(reader, contains('EdgeInsets.fromLTRB(16, 6, 16, 24)'));
    expect(reader, contains('mushafVocalizedJuzTitle(juzNumber)'));
    expect(reader, contains('mushafVocalizedSurahTitle(firstSurah)'));
    expect(reader, contains('textDirection: TextDirection.ltr'));
    expect(reader, isNot(contains('borderRadius: BorderRadius.circular(32)')));
    expect(page, contains('mushaf_surah_banner_'));
    expect(page, contains('_hasRealPolygons && widget.pageNum > 2'));
    expect(page, contains('0.972'));
    expect(reader, contains('Color(0xFF171512)'));
    expect(page, contains('Color(0xFF171512)'));
  });
}
