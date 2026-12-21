import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('شريط أرقام الآيات وكارت الآية: نسخ ومشاركة وعلامة فقط', () {
    // قارئ المصحف مكتبة واحدة موزّعة على أجزاء: المدخل + كل ملفات part.
    final readerParts = RegExp(r"part '([^']+)';")
        .allMatches(
          File('lib/features/rafiq/quran_screen.dart').readAsStringSync(),
        )
        .map((m) => m.group(1)!)
        .toList();
    final src = [
      'quran_reader.dart',
      ...readerParts,
    ].map((f) => File('lib/features/rafiq/$f').readAsStringSync()).join('\n');
    // شريط هادئ تحت الصفحة المصوّرة، وضغط الرقم يفتح كارت الآية.
    expect(src, contains('_buildVerseStrip'));
    expect(src, contains('_openVerseSheet'));
    expect(src, contains('verseToolbarCopy'));
    expect(src, contains('mushafActionShare'));
    expect(src, contains('mushafTafsir'));
    expect(src, contains('verseToolbarBookmark'));
    // صف الأفعال أربعة مربعات بأسماء قصيرة لا تنكسر،
    // وتذييل بطاقة المشاركة ثابت الاتجاه (العلامة يسارًا والمرجع يمينًا).
    final arb = File('lib/l10n/app_ar.arb').readAsStringSync();
    expect(arb, contains('"mushafActionShare": "مشاركة"'));
    expect(arb, contains('"mushafTafsir": "تفسير"'));
    expect(arb, contains('"mushafShareCardBrand": "الثعلب ـ رفيق"'));
    expect(src, contains('softWrap: false'));
    expect(src, contains('TextDirection.ltr'));
    // لا مصحف نصي للقراءة ولا إحداثيات/تظليل فوق الصورة.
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
    final arb = File('lib/l10n/app_ar.arb').readAsStringSync();
    expect(arb, contains('مكرر كله وسهل التخمين'));
    expect(arb, contains('وجدنا محتوى خزنة بلا مفتاح'));
    expect(arb, contains('لم نحذف أو نغيّر شيئًا'));
  });
}
