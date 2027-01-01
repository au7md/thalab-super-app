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
    // أوسع قليلًا بأمر أحمد: ٩٦٪ عرضًا وارتفاع أكبر من
    // القديم (٣٦٫٩٦ لهذه الفجوة) مع بقاء الحد فوق البسملة.
    expect(rect.width, closeTo(345.6, 0.01));
    expect(rect.height, greaterThan(36.96));
    expect(rect.left, greaterThanOrEqualTo(image.left));
    expect(rect.right, lessThanOrEqualTo(image.right));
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
    // فجوة صغيرة فيها بسملة: الارتفاع الأدنى القديم (٢٨)
    // كان يدخل نصف البسملة؛ الآن إما إطار فوق المنتصف
    // تمامًا يحمل الاسم، أو لا إطار ويبقى عنوان الصورة.
    for (var gap = 30.0; gap <= 160; gap += 2) {
      final r = mushafSurahBannerRect(
        imageRect: image,
        previousVerseBottom: 300,
        firstVerseTop: 300 + gap,
        hasBasmala: true,
      );
      if (r == null) continue;
      expect(r.bottom, lessThanOrEqualTo(300 + gap / 2), reason: 'gap $gap');
      expect(r.height, greaterThanOrEqualTo(26), reason: 'gap $gap');
      expect(r.top, greaterThanOrEqualTo(300), reason: 'gap $gap');
    }
    expect(
      mushafSurahBannerRect(
        imageRect: image,
        previousVerseBottom: 300,
        firstVerseTop: 340,
        hasBasmala: true,
      ),
      isNull,
    );
    // التوبة بلا بسملة: إطار أطول داخل الفجوة نفسها.
    final tawba = mushafSurahBannerRect(
      imageRect: image,
      previousVerseBottom: 300,
      firstVerseTop: 384,
      hasBasmala: false,
    )!;
    expect(tawba.height, greaterThan(rect.height));
    expect(tawba.bottom, lessThan(384));
  });

  test('زخرفة اسم السورة حاضرة لكل البدايات بلا مضلعات منزّلة', () {
    // مواضع البدايات مضمّنة من مضلعات المصدر، فالإطار لا
    // ينتظر جلبًا: الشورى ٤٨٣ والإسراء ٢٨٢ والإخلاص والفلق
    // والناس ٦٠٤ (لقطات أحمد) وكل بداية سورة بعد البقرة.
    expect(kMushafSurahStartGaps.length, 112);
    // العدّ الشامل: مسح الصفحات ١–٦٠٤ كلها يجمع إطارًا
    // واحدًا بالضبط لكل سورة من الـ١١٤، بما فيها الفاتحة
    // والبقرة اللتان كانتا مستثناتين (لقطتا أحمد ١٨:٣٧).
    const sweepImage = Rect.fromLTWH(10, 0, 360, 576);
    final counted = <int>[
      for (var page = 1; page <= 604; page++)
        for (final banner in mushafSurahBannersForPage(page, sweepImage))
          banner.$1,
    ]..sort();
    expect(counted, [for (var surah = 1; surah <= 114; surah++) surah]);
    const image = Rect.fromLTWH(10, 0, 360, 576);
    for (final entry in kMushafSurahStartGaps.entries) {
      final banners = mushafSurahBannersForPage(entry.value.$1, image);
      final banner = banners.where((b) => b.$1 == entry.key).toList();
      expect(banner, hasLength(1), reason: 'سورة ${entry.key}');
      final rect = banner.single.$2;
      expect(
        rect.height,
        greaterThanOrEqualTo(26),
        reason: 'سورة ${entry.key}',
      );
      expect(rect.left, greaterThanOrEqualTo(image.left));
      expect(rect.right, lessThanOrEqualTo(image.right));
    }
    expect(
      mushafSurahBannersForPage(483, image).map((b) => b.$1),
      contains(42),
    );
    expect(
      mushafSurahBannersForPage(282, image).map((b) => b.$1),
      contains(17),
    );
    expect(
      mushafSurahBannersForPage(604, image).map((b) => b.$1),
      containsAll([112, 113, 114]),
    );
  });

  test('إطارا الفاتحة والبقرة فوق البسملة ويغطيان الاسم المطبوع', () {
    // قياس حبر الصورتين المنشورتين (١٠٢٤×١٦٣٣): الاسم
    // المطبوع ٢٥٫٠٪–٢٨٫٤٪ من الارتفاع، والبسملة من ٣٩٫٦٪.
    // الإطار يبتلع الاسم المطبوع كله فلا يطلّ حرف منه،
    // وحدّه السفلي قبل ٣٧٫٥٪ بهامش عن البسملة والآيات،
    // وعرضه كتلة النص الوسطى (١٧٫١٪–٨٣٫٩٪) على مقاسات
    // صورة واقعية صغيرة وكبيرة.
    for (final size in [
      const Size(320, 510),
      const Size(360, 576),
      const Size(412, 657),
      const Size(768, 1225),
    ]) {
      final image = Rect.fromLTWH(10, 20, size.width, size.height);
      for (final page in [1, 2]) {
        final banners = mushafSurahBannersForPage(page, image);
        expect(banners, hasLength(1), reason: 'صفحة $page مقاس $size');
        expect(banners.single.$1, page);
        final rect = banners.single.$2;
        expect(
          rect.top,
          lessThanOrEqualTo(image.top + image.height * 0.250),
          reason: 'صفحة $page مقاس $size',
        );
        expect(
          rect.bottom,
          greaterThanOrEqualTo(image.top + image.height * 0.284),
          reason: 'صفحة $page مقاس $size',
        );
        expect(
          rect.bottom,
          lessThan(image.top + image.height * 0.375),
          reason: 'صفحة $page مقاس $size',
        );
        expect(rect.height, greaterThanOrEqualTo(30));
        expect(rect.left, closeTo(image.left + image.width * 0.171, 0.01));
        expect(rect.right, closeTo(image.left + image.width * 0.839, 0.01));
      }
    }
    // لا حارس استثناء في الواجهة يعيد إخفاء صفحتي الافتتاح.
    final page = libSource('lib/features/rafiq/quran_reader_page.dart');
    expect(page, isNot(contains('widget.pageNum > 2')));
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
    // الاسم مرفوع نقطة لمركز حبره داخل الإطار، ومصغّر
    // كله داخله مهما كبر خط النظام.
    expect(page, contains('offset: const Offset(0, -1)'));
    expect(page, contains('fit: BoxFit.scaleDown'));
    expect(page, contains('mushafSurahBannersForPage('));
    expect(page, contains('0.972'));
    expect(reader, contains('Color(0xFF171512)'));
    expect(page, contains('Color(0xFF171512)'));
  });
}
