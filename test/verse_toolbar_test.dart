import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('شريط الآية العائم: نسخ ومشاركة فقط في المصحف', () {
    final src = File('lib/features/rafiq/quran_reader.dart').readAsStringSync();
    expect(src, contains('_buildVerseToolbar'));
    expect(src, contains('verseToolbarCopy'));
    expect(src, contains('verseToolbarShare'));
    // اختيار الآية يعرض الشريط في وضعي المصوّر والنص معًا لأنه
    // overlay فوق PageView نفسه، لا داخل صفحة بعينها.
    expect(src, contains('if (_selectedVerse != null)'));
    // لا علامة/صورة/استماع/تفسير في الشريط بعد تقليص رفيق.
    for (final gone in [
      'VerseLibraryStore',
      'VerseShareSheet',
      'VerseContentSheet',
      'loadSelectedReciter',
    ]) {
      expect(src, isNot(contains(gone)), reason: gone);
    }
  });

  test('رسائل الخزنة واضحة لكل سبب بالعربية', () {
    final arb = File('lib/l10n/app_ar.arb').readAsStringSync();
    expect(arb, contains('مكرر كله وسهل التخمين'));
    expect(arb, contains('وجدنا محتوى خزنة بلا مفتاح'));
    expect(arb, contains('لم نحذف أو نغيّر شيئًا'));
  });
}
