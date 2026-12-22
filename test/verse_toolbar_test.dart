import 'dart:io';

import './support/lib_source.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('صفحة نصية تفاعلية وكارت الآية: نسخ ومشاركة وعلامة فقط', () {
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
    expect(src, contains('_buildTextMushafPage'));
    expect(src, contains('TapGestureRecognizer'));
    expect(src, contains('_buildPageNavBar'));
    // اختصارات دائرية سفلية وحبة صفحة/حزب، وزر «أكملت
    // الصفحة» لوضع الختمة فقط.
    expect(src, contains('_readerShortcut'));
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
    expect(arb, contains('مكرر كله وسهل التخمين'));
    expect(arb, contains('وجدنا محتوى خزنة بلا مفتاح'));
    expect(arb, contains('لم نحذف أو نغيّر شيئًا'));
  });
}
