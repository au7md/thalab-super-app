import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('شريط الآية العائم: نسخ ومشاركة وعلامة فقط في المصحف', () {
    final src = File('lib/features/rafiq/quran_reader.dart').readAsStringSync();
    expect(src, contains('_buildVerseToolbar'));
    expect(src, contains('verseToolbarCopy'));
    expect(src, contains('verseToolbarShare'));
    expect(src, contains('verseToolbarBookmark'));
    // اختيار الآية يعرض الشريط في وضعي المصوّر والنص معًا لأنه
    // overlay فوق PageView نفسه، لا داخل صفحة بعينها.
    expect(src, contains('if (_selectedVerse != null)'));
    // لا صورة/استماع/تفسير/إغلاق في الشريط؛ العلامة هي الفعل الثالث فقط.
    for (final gone in [
      'VerseLibraryStore',
      'VerseShareSheet',
      'VerseContentSheet',
      'loadSelectedReciter',
    ]) {
      expect(src, isNot(contains(gone)), reason: gone);
    }
    final toolbar = src.substring(
      src.indexOf('Widget _buildVerseToolbar'),
      src.indexOf('Widget _buildImageMushafPage'),
    );
    expect(toolbar, isNot(contains('commonCancel')));
    expect(toolbar, isNot(contains('Icons.close')));
    for (final file in [
      'lib/features/rafiq/quran_screen.dart',
      'lib/features/rafiq/quran_reader.dart',
      'lib/features/rafiq/quran_khatma.dart',
      'lib/features/rafiq/quran_mushaf_data.dart',
    ]) {
      expect(File(file).readAsStringSync(), isNot(contains('FoxMascot')),
          reason: file);
    }
  });

  test('رسائل الخزنة واضحة لكل سبب بالعربية', () {
    final arb = File('lib/l10n/app_ar.arb').readAsStringSync();
    expect(arb, contains('مكرر كله وسهل التخمين'));
    expect(arb, contains('وجدنا محتوى خزنة بلا مفتاح'));
    expect(arb, contains('لم نحذف أو نغيّر شيئًا'));
  });
}
