import 'dart:io';

import './support/lib_source.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('صفحة مصورة عثمانية تفاعلية وشريط آية شفاف والمزيد بلا بحث', () {
    // قارئ المصحف مكتبة واحدة موزّعة على أجزاء: المدخل + كل ملفات part.
    final readerParts = RegExp(r"part '([^']+)';")
        .allMatches(libSource('lib/features/rafiq/quran_screen.dart'))
        .map((m) => m.group(1)!)
        .toList();
    final src = [
      'quran_reader.dart',
      ...readerParts,
    ].map((f) => libSource('lib/features/rafiq/$f')).join('\n');
    // صفحة نصية آياتها قابلة للضغط تفتح كارت الآية، وشريط
    // تنقل سفلي رفيع بدل شريط أرقام الآيات المحذوف.
    expect(src, contains('_buildScannedMushafPage'));
    expect(src, contains('cdn.quran.ws/svg/pages'));
    expect(src, contains('_verseToolbar'));
    expect(src, contains('_openReaderMore'));
    expect(src, contains('_khatmaCheckCircle'));
    expect(src, isNot(contains('_buildTextMushafPage')));
    expect(src, isNot(contains('_buildPageNavBar')));
    expect(src, isNot(contains('_readerShortcut')));
    // اختصارات دائرية سفلية وحبة صفحة/حزب، وزر «أكملت
    // الصفحة» لوضع الختمة فقط.
    expect(src, contains('_shortcutVerse'));
    expect(src, contains('_mushafHizbNumber'));
    expect(src, contains('mushafHizbTitle'));
    expect(src, contains('mushafICompletedPage'));
    expect(src, contains('quranAudioOpen'));
    expect(src, isNot(contains('_buildVerseStrip')));
    expect(src, contains('_openVerseSheet'));
    expect(src, contains('verseToolbarCopy'));
    expect(src, contains('mushafActionShare'));
    expect(src, contains('mushafTafsir'));
    expect(src, contains('verseToolbarBookmark'));
    expect(src, contains('_playVerseInstant'));
    expect(src, contains('verseCopiedToast'));
    expect(src, contains('verseBookmarkSaved'));
    expect(src, contains('mushaf_more_lines'));
    // المزيد شرطتان مرتبتان لا ثلاث، وبحث المصحف وحده في
    // رأسه بلا أيقونة بحث شامل، واختيار الآية بضغط مطوّل
    // ثانية كاملة وحده لا بضغط عادي، ويعيد تحميل مضلعات
    // الصفحة عند انتقالها.
    expect(src, contains('Icons.settings_rounded'));
    expect(src, contains("Key('mushaf_dock_bookmark')"));
    expect(src, contains("Key('mushaf_khatma_toast')"));
    expect(src, isNot(contains('manage_search_rounded')));
    expect(src, contains('didUpdateWidget'));
    expect(src, contains('onPointerDown'));
    expect(src, contains('onVerseLongPress'));
    expect(src, contains('_longPressTimer'));
    expect(src, contains('const Duration(seconds: 1)'));
    expect(src, isNot(contains('onVerseTap')));
    expect(src, contains('kMushafPaperLight'));
    expect(src, isNot(contains('more_horiz_rounded')));
    expect(src, isNot(contains('_ReaderCapsule')));
    expect(src, contains('_openReaderSearch'));
    // صف الأفعال أربعة مربعات بأسماء قصيرة لا تنكسر،
    // وتذييل بطاقة المشاركة ثابت الاتجاه (العلامة يسارًا والمرجع يمينًا).
    final arb = libSource('lib/l10n/app_ar.arb');
    expect(arb, contains('"mushafActionShare": "مشاركة"'));
    expect(arb, contains('"mushafTafsir": "تفسير"'));
    expect(arb, contains('"mushafICompletedPage": "أكملت الصفحة"'));
    expect(arb, contains('"mushafShareCardBrand": "الثعلب ـ رفيق"'));
    expect(src, contains('softWrap: false'));
    expect(src, contains('TextDirection.ltr'));
    // لا إحداثيات مخمنة ولا تظليل فوق صورة: الضغط على حروف
    // الآية نفسها في النص.
    for (final gone in [
      '_buildUthmaniTextPage',
      'MushafVerseCoordinates',
      '_selectedVerseHighlights',
      'VerseLibraryStore',
      'loadSelectedReciter',
    ]) {
      expect(src, isNot(contains(gone)), reason: gone);
    }
    for (final file in [
      'lib/features/rafiq/quran_screen.dart',
      'lib/features/rafiq/quran_reader.dart',
      'lib/features/rafiq/quran_khatma.dart',
      'lib/features/rafiq/quran_mushaf_data.dart',
    ]) {
      expect(
        File(file).readAsStringSync(),
        isNot(contains('FoxMascot')),
        reason: file,
      );
    }
  });

  test('رسائل الخزنة واضحة لكل سبب بالعربية', () {
    final arb = libSource('lib/l10n/app_ar.arb');
    expect(arb, contains('هذا الرمز سهل التخمين'));
    expect(arb, contains('وجدنا محتوى خزنة بلا مفتاح'));
    expect(arb, contains('لم نحذف أو نغيّر شيئًا'));
  });
}
