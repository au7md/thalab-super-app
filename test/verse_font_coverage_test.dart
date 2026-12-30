// تدقيق خط آيات الختمة وكل شاشات الآية: مربع البسملة كان من اسم
// عائلة خام ('AmiriQuran') عمره ما اتسجّل، فالنص وقع على خط
// احتياطي ناقص علامات قرآنية. الاختبار ده بيقرا جدول cmap من
// ملفات الخط المحزومة نفسها وبيقارنه بكل رموز الـ٦٢٣٦ آية،
// وبيمنع رجوع الاسم الخام أو نداء amiriQuran بره الدالة الموحّدة.

import 'dart:io';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran/quran.dart' as quran;
import 'package:thalab_app/core/verse_text_style.dart';

/// رموز Unicode اللي الخط بيغطيها فعلًا، من جدول cmap (صيغة ١٢ أو ٤).
Set<int> _cmapCoverage(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  int u16(int o) => data.getUint16(o);
  int u32(int o) => data.getUint32(o);

  int? cmapOffset;
  final tableCount = u16(4);
  for (var i = 0; i < tableCount; i++) {
    final record = 12 + i * 16;
    final tag = String.fromCharCodes(bytes.sublist(record, record + 4));
    if (tag == 'cmap') cmapOffset = u32(record + 8);
  }
  if (cmapOffset == null) throw StateError('$path بلا جدول cmap');
  final cmap = cmapOffset;

  int? format12;
  int? format4;
  final subtableCount = u16(cmap + 2);
  for (var i = 0; i < subtableCount; i++) {
    final record = cmap + 4 + i * 8;
    final offset = cmap + u32(record + 4);
    final format = u16(offset);
    if (format == 12) format12 = offset;
    if (format == 4) format4 = offset;
  }

  final covered = <int>{};
  if (format12 != null) {
    final groups = u32(format12 + 12);
    for (var g = 0; g < groups; g++) {
      final record = format12 + 16 + g * 12;
      final start = u32(record);
      final end = u32(record + 4);
      for (var cp = start; cp <= end; cp++) {
        covered.add(cp);
      }
    }
    return covered;
  }
  if (format4 == null) throw StateError('$path بلا cmap صيغة ٤ أو ١٢');
  final table = format4;
  final segCount = u16(table + 6) ~/ 2;
  final endCodes = table + 14;
  final startCodes = endCodes + segCount * 2 + 2;
  for (var s = 0; s < segCount; s++) {
    final end = u16(endCodes + s * 2);
    final start = u16(startCodes + s * 2);
    if (start == 0xFFFF && end == 0xFFFF) continue;
    for (var cp = start; cp <= end; cp++) {
      covered.add(cp);
    }
  }
  return covered;
}

void main() {
  late final Set<int> amiriQuran;
  late final Set<int> amiri;
  setUpAll(() {
    amiriQuran = _cmapCoverage('assets/google_fonts/AmiriQuran-Regular.ttf');
    amiri = _cmapCoverage('assets/google_fonts/Amiri-Regular.ttf');
  });

  test('كل رموز الـ٦٢٣٦ آية مغطاة بخط الآية واحتياطيه', () {
    final needed = <int>{};
    var verseCount = 0;
    for (var surah = 1; surah <= 114; surah++) {
      for (var verse = 1; verse <= quran.getVerseCount(surah); verse++) {
        verseCount++;
        needed.addAll(quran.getVerse(surah, verse, verseEndSymbol: true).runes);
      }
    }
    expect(verseCount, 6236);
    final missing = needed.difference(amiriQuran.union(amiri));
    expect(
      missing,
      isEmpty,
      reason:
          'رموز بلا glyph هتطلع مربع: '
          '${missing.map((cp) => 'U+${cp.toRadixString(16).toUpperCase()}')}',
    );
  });

  test('البسملة مغطاة بـAmiri Quran وحده، وفجوته الوحيدة U+065E', () {
    // بسملة الفاتحة كما في مصدر النص: فيها U+06E1 وU+0671 وU+0670،
    // وهي العلامات اللي كانت بتطلع مربع على الخط الاحتياطي.
    final basmala = quran.getVerse(1, 1, verseEndSymbol: true);
    expect(basmala.runes, containsAll(<int>[0x06E1, 0x0671, 0x0670, 0x06DD]));
    expect(basmala.runes.toSet().difference(amiriQuran), isEmpty);

    // Amiri Quran ناقص U+065E بس (في ١٢٤١ آية)؛ عشان كده الاحتياطي
    // Amiri جزء من الإصلاح، ولو الخط اتحدّث الاختبار ده ينبّه.
    final needed = <int>{};
    for (var surah = 1; surah <= 114; surah++) {
      for (var verse = 1; verse <= quran.getVerseCount(surah); verse++) {
        needed.addAll(quran.getVerse(surah, verse, verseEndSymbol: true).runes);
      }
    }
    expect(needed.difference(amiriQuran), <int>{0x065E});
    expect(amiri, contains(0x065E));
  });

  test('مفيش اسم عائلة خام ولا amiriQuran بره الدالة الموحّدة', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.endsWith('core/verse_text_style.dart')) continue;
      final source = entity.readAsStringSync();
      if (source.contains("fontFamily: 'AmiriQuran'") ||
          source.contains('GoogleFonts.amiriQuran')) {
        offenders.add(entity.path);
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'نص آية لازم يعدي على thalabVerseTextStyle: $offenders',
    );
  });

  testWidgets('أسلوب الآية مسجّل فعليًا واحتياطيه Amiri', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final style = thalabVerseTextStyle(fontSize: 24, height: 1.9);
    // google_fonts بيسجّل المحزوم باسم familyWithVariant، وده الاسم
    // اللي لازم الأسلوب يشيله؛ الاسم الخام القديم مكانش مسجّل أصلًا.
    expect(style.fontFamily, 'AmiriQuran_regular');
    expect(style.fontFamilyFallback, contains('Amiri_regular'));

    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Text(
                quran.getVerse(1, 1, verseEndSymbol: true),
                style: style,
                textDirection: TextDirection.rtl,
              ),
              // ٢:٧ فيها U+065E اللي بييجي من الاحتياطي.
              Text(
                quran.getVerse(2, 7, verseEndSymbol: true),
                style: style,
                textDirection: TextDirection.rtl,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.textContaining('بِس'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
