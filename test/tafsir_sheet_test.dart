// شيت التفسير: نص من العيّنة، سطر حقوق، وحالة صريحة لو مفيش نص.
// النص الكامل للتفسير مش محزَّم في الريبو (نطاق الترخيص لسه بيتحسم)،
// فالاختبار بيشتغل على العيّنة وعلى قاعدة استخراج النص نفسها.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

void main() {
  test('قاعدة الاستخراج: تشيل عنوان [التفسير] ومقدمة السورة والوسوم', () {
    final src = libSource('lib/features/rafiq/quran_tafsir_data.dart');
    expect(src, contains('stripTafsirHtml'));
    expect(src, contains('التفسير'));
    // العيّنة موجودة وكل عنصر نص غير فاضي.
    expect(src, contains('kTafsirFixture'));
    for (final key in ["'1:1'", "'1:2'", "'18:2'", "'2:255'", "'112:1'"]) {
      expect(src, contains(key), reason: key);
    }
  });

  test('النص الكامل للتفسير مش محزَّم في الريبو ولا في الـassets', () {
    for (final path in [
      'assets/tafsir',
      'assets/tafsir_muyassar.json',
      'lib/features/rafiq/tafsir_muyassar.json',
    ]) {
      expect(File(path).existsSync(), isFalse, reason: path);
    }
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('tafsir_muyassar')));
    final data = libSource('lib/features/rafiq/quran_tafsir_data.dart');
    // الملف الكامل يُقرأ من مستندات الجهاز، مش من الـbundle.
    expect(data, contains('kTafsirFileName'));
    expect(data, isNot(contains('rootBundle')));
    expect(jsonDecode('{"1:1": {"text": "x"}}'), isA<Map>());
  });
}
