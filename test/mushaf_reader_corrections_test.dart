// تصحيحات قارئ المصحف: اختصارات ظاهرة، صفحة مالئة بخلفية
// متناسقة، «المزيد» بلا تكرار مع بحث وتنزيل كامل/جزء/سورة،
// دائرة رقم صغيرة، كارت مشاركة جديد، واستماع فوري بصوت
// الشيخ المختار فعلًا.

import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

void main() {
  test('المزيد مرتب بلا تكرار وفيه بحث وتنزيل بثلاثة اختيارات', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');
    final settings = libSource('lib/features/rafiq/quran_reader_settings.dart');
    expect(reader, contains("Key('mushaf_more_search')"));
    expect(reader, contains('_openReaderSearch()'));
    expect(settings, contains("Key('mushaf_download_full')"));
    expect(settings, contains("Key('mushaf_download_juz')"));
    expect(settings, contains("Key('mushaf_download_surah')"));
    // لا مشاركة/علامة/تنزيل مكررة داخل إعدادات المزيد.
    expect(settings, isNot(contains('_toggleBookmark()')));
    expect(settings, isNot(contains('_shareCurrentPageImage()')));
    expect('mushafDownloadAllPages'.allMatches(settings).length, 1);
  });

  test('اختصارات ظاهرة ودائرة رقم وصفحة مالئة متناسقة', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');
    final page = libSource('lib/features/rafiq/quran_reader_page.dart');
    expect(reader, contains("Key('mushaf_reader_bottom_bar')"));
    expect(reader, contains("Key('mushaf_page_number_circle')"));
    expect(reader, contains('width: 38'));
    expect(page, contains('alpha: 0.96'));
    expect(page, contains('Color(0xFFF7EEDD)'));
    expect(page, contains('Color(0xFF211A14)'));
    expect(page, contains('ColorFiltered'));
    expect(page, contains('naturalHeight * maxStretch'));
  });

  test('استماع فوري بلا شيت تلاوة وبشريط إعادة وتقديم', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');
    final page = libSource('lib/features/rafiq/quran_reader_page.dart');
    expect(page, contains('_playVerseInstant(surah, verse)'));
    expect(page, isNot(contains('_openQuranAudioSheet(surah')));
    expect(reader, contains('Icons.replay_10_rounded'));
    expect(reader, contains('Icons.forward_10_rounded'));
    expect(
      reader,
      contains('quranAyahAudioUrl(global, edition: settings.reciterEdition)'),
    );
  });

  test('تبديل الشيخ يفرغ المصدر السابق فلا يبقى العفاسي للكل', () {
    final sheet = libSource('lib/features/rafiq/quran_audio_sheet.dart');
    expect(sheet, contains('_loadedAyah = null'));
    expect(sheet, contains('_loadedSurah = false'));
    expect(
      sheet,
      contains('quranAyahAudioUrl(global, edition: _settings.reciterEdition)'),
    );
  });

  test('كارت مشاركة جديد بقوس وتذييل', () {
    final share = libSource('lib/features/rafiq/quran_reader_share.dart');
    expect(share, contains("Key('mushaf_share_card_new')"));
    expect(share, contains('Radius.circular(90)'));
  });
}
