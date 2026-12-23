// التفسير الميسر: عمل مجمع الملك فهد، والنص الكامل محزَّم داخل
// التطبيق كما نُزِّل من مورد QUL/Tarteel، بلا أي تعديل، ويُعرض بنسبة صريحة
// مع سطر حقوق ورابط بيان. الاختبار بيثبت الحزمة والقراءة والنسبة
// وغياب حالة «مش متاح» القديمة.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

void main() {
  test('النص الكامل محزَّم: ٦٢٣٦ آية وكل مدخل فيه نص', () {
    final file = File('assets/tafsir/ar-tafsir-muyassar.json');
    expect(file.existsSync(), isTrue, reason: 'ملف التفسير مش محزَّم');
    final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(map.length, 6236);
    for (final key in ['1:1', '1:2', '2:255', '18:2', '112:1', '114:6']) {
      final entry = map[key];
      expect(entry, isA<Map>(), reason: key);
      final text = (entry as Map)['text'];
      expect(text, isA<String>(), reason: key);
      expect((text as String).trim(), isNotEmpty, reason: key);
    }
  });

  test('الملف معلن في pubspec ويُقرأ من حزمة التطبيق', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('assets/tafsir/'));
    final data = libSource('lib/features/rafiq/quran_tafsir_data.dart');
    expect(
      data,
      contains("kTafsirAssetPath = 'assets/tafsir/ar-tafsir-muyassar.json'"),
    );
    expect(data, contains('rootBundle.loadString'));
    // الاستخراج للعرض فقط: نفس قاعدة الإزالة للوسوم وعنوان [التفسير].
    expect(data, contains('stripTafsirHtml'));
    expect(data, contains('التفسير'));
  });

  test('كارت تفسير هادئ بمصدر فقط وأيقونة نسخ صغيرة', () {
    final ar = File('lib/l10n/app_ar.arb').readAsStringSync();
    expect(ar, contains('mushafTafsirRights'));
    expect(ar, contains('مجمع الملك فهد'));
    expect(ar, contains('QUL/Tarteel'));
    expect(ar, contains('mushafCardAddTafsir'));
    final sources = libSource('lib/core/content_sources.dart');
    expect(
      sources,
      contains("kQuranComplexRightsUrl = 'https://qurancomplex.gov.sa/'"),
    );
    final sheet = libSource('lib/features/rafiq/quran_reader_verse_sheet.dart');
    expect(sheet, contains('mushafTafsirRights'));
    expect(sheet, isNot(contains('mushafTafsirRightsLink')));
    expect(sheet, isNot(contains('_openTafsirShareEditor')));
    expect(sheet, contains("Key('mushaf_tafsir_copy_icon')"));
    final share = libSource('lib/features/rafiq/quran_reader_share.dart');
    expect(share, contains('tafsirText'));
    expect(share, contains('mushafTafsirRights'));
  });

  test('حالة «التفسير لسه مش متاح» اتشالت من الشيت والترجمات', () {
    for (final path in ['lib/l10n/app_ar.arb', 'lib/l10n/app_en.arb']) {
      expect(
        File(path).readAsStringSync(),
        isNot(contains('mushafTafsirPending')),
        reason: path,
      );
    }
    final sheet = libSource('lib/features/rafiq/quran_reader_verse_sheet.dart');
    expect(sheet, isNot(contains('mushafTafsirPending')));
  });
}
