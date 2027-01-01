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
    expect(reader, contains("Key('mushaf_more_share_page')"));
    expect(reader, contains("Key('mushaf_more_tafsir_page')"));
    // دائرة حفظ الصفحة كعلامة حُذفت من «المزيد» بطلب
    // أحمد ٢٢:٣٧؛ العلامة باقية في قاعدة القارئ.
    expect(reader, isNot(contains("Key('mushaf_more_save_page_bookmark')")));
    expect(reader, contains("Key('mushaf_dock_bookmark')"));
    expect(settings, contains('_shareCurrentPageImage()'));
    expect(settings, contains('_toggleCurrentPageBookmark()'));
    expect(settings, contains('_openPageTafsirSheet()'));
    expect('mushafDownloadAllPages'.allMatches(settings).length, 1);
  });

  test('اختصارات ظاهرة ودائرة رقم وصفحة مالئة متناسقة', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');
    final page = libSource('lib/features/rafiq/quran_reader_page.dart');
    expect(reader, isNot(contains("Key('mushaf_reader_bottom_bar')")));
    expect(reader, contains("Key('mushaf_instant_player_card')"));
    expect(reader, contains("Key('mushaf_page_number_circle')"));
    expect(reader, contains('width: 44'));
    expect(reader, contains("Key('mushaf_dock_listen')"));
    expect(reader, contains('Icons.settings_rounded'));
    expect(page, contains('alpha: 0.84'));
    // خلفية الصفحة والشريط العلوي من ثابتين مشتركين واحدين
    // فاتح/داكن، لا لونان منفصلان يفترقان.
    expect(page, contains('kMushafPaperLight'));
    expect(page, contains('Color(0xFF171512)'));
    final screen = libSource('lib/features/rafiq/quran_screen.dart');
    expect(screen, contains('kMushafPaperLight = Color(0xFFFDF8EC)'));
    expect(screen, contains('kMushafPaperNight = Color(0xFF211A14)'));
    expect(page, contains('ColorFiltered'));
    expect(page, isNot(contains('maxStretch')));
    expect(page, contains('Size(constraints.maxWidth, constraints.maxHeight)'));
  });

  test('استماع فوري بلا شيت تلاوة وبشريط إعادة وتقديم', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');
    final page = libSource('lib/features/rafiq/quran_reader_page.dart');
    expect(page, contains('_playVerseInstant(surah, verse)'));
    expect(page, isNot(contains('_openQuranAudioSheet(surah')));
    expect(reader, contains('Icons.skip_previous_rounded'));
    expect(reader, contains('Icons.skip_next_rounded'));
    expect(reader, contains('BackdropFilter'));
    expect(
      reader,
      contains('quranAyahAudioUrl(global, edition: settings.reciterEdition)'),
    );
  });

  test('تبديل الشيخ يعيد الآية بصوته من مصدره الحقيقي', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');
    expect(reader, contains('settings.reciterEdition != loadedEdition'));
    expect(reader, contains('quranMp3QuranAyahUrl('));
    expect(
      reader,
      contains('quranAyahAudioUrl(global, edition: settings.reciterEdition)'),
    );
    expect(reader, contains('const RecitationsScreen()'));
  });

  test('كارت مشاركة جديد بقوس وتذييل', () {
    final share = libSource('lib/features/rafiq/quran_reader_share.dart');
    expect(share, contains("Key('mushaf_share_card_new')"));
    expect(share, contains('Radius.circular(90)'));
    expect(share, contains("Key('mushaf_share_include_tafsir')"));
    expect(share, contains('_includeTafsir && _tafsirText != null'));
    expect(share, contains('mushafCardShowApp'));
    expect(share, contains('mushafCardShowRef'));
    // الإطار لم يعد ذهبيًا دائمًا: لونه لون الزخرفة الذي
    // يختاره المستخدم، فالتسمية بمفتاح التوطين
    // mushafCardFrameAround («إطار حول الكارت») بلا ذهبي،
    // ولا يستخدم المحرر مفتاح الإطار الذهبي القديم.
    expect(share, contains('mushafCardFrameAround'));
    expect(share, isNot(contains('mushafCardGoldFrame')));
    expect(share, contains('Border.all(color: accent, width: 2)'));
    expect(share, contains('_accentChoice'));
    expect(share, contains('mushafCardMedallion'));
    expect(share, contains('mushafCardFontSize'));
    expect(share, contains('mushafCardLineHeight'));
    expect(share, contains('mushafCardPadding'));
    expect(share, contains('mushafCardAlign'));
    expect(share, contains('_showSurahTitle'));
  });
}
