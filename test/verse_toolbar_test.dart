import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('شريط الآية العائم موجود بترتيب V6 في المصحف', () {
    final src = File('lib/features/rafiq/quran_reader.dart').readAsStringSync();
    expect(src, contains('_buildVerseToolbar'));
    expect(src, contains('verseToolbarCopy'));
    expect(src, contains('verseToolbarBookmark'));
    expect(src, contains('verseToolbarImage'));
    expect(src, contains('verseToolbarShare'));
    expect(src, contains('verseToolbarListen'));
    expect(src, contains('_toggleVerseListen'));
    expect(src, contains('_openVerseContent'));
    // اختيار الآية يعرض الشريط في وضعي المصوّر والنص معًا لأنه
    // overlay فوق PageView نفسه، لا داخل صفحة بعينها.
    expect(src, contains('if (_selectedVerse != null)'));
  });

  test('رسائل الخزنة واضحة لكل سبب بالعربية', () {
    final arb = File('lib/l10n/app_ar.arb').readAsStringSync();
    expect(arb, contains('مكرر كله وسهل التخمين'));
    expect(arb, contains('وجدنا محتوى خزنة بلا مفتاح'));
    expect(arb, contains('لم نحذف أو نغيّر شيئًا'));
  });
}
