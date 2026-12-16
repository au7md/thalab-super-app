// إحداثيات آيات المصحف المصوّر: مطابقة دقيقة متى وُجدت بيانات
// موثقة، وبديل صريح (قائمة آيات الصفحة) عند غيابها أو إخطاء
// الضغطة — لا تخمين ينسب الضغطة لآية خاطئة.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/mushaf_verse_coordinates.dart';

MushafVerseCoordinates _sample() => MushafVerseCoordinates.fromJson({
      'version': 1,
      'source': 'test',
      'pages': {
        '1': [
          {
            's': 1,
            'v': 1,
            'rects': [
              [0.10, 0.20, 0.90, 0.26],
            ],
          },
          {
            // آية منكسرة على سطرين: مستطيل لكل مقطع سطر.
            's': 1,
            'v': 2,
            'rects': [
              [0.55, 0.28, 0.90, 0.33],
              [0.10, 0.35, 0.40, 0.40],
            ],
          },
        ],
      },
    });

void main() {
  group('مطابقة الضغطة بمستطيلات الآيات', () {
    test('ضغطة داخل مستطيل الآية ترجعها هي', () {
      final hit = _sample().verseAt(1, const Offset(0.5, 0.23));
      expect(hit?.surah, 1);
      expect(hit?.verse, 1);
    });

    test('آية متعددة الأسطر تُصاب من أي مقطع سطر', () {
      final coords = _sample();
      expect(coords.verseAt(1, const Offset(0.7, 0.30))?.verse, 2);
      expect(coords.verseAt(1, const Offset(0.2, 0.37))?.verse, 2);
      expect(coords.rectsFor(1, 1, 2), hasLength(2));
    });

    test('ضغطة بين المستطيلات أو خارج الصورة: لا آية (بديل القائمة)', () {
      final coords = _sample();
      // بين سطري الآية الثانية أفقيًا خارج مقطعيها.
      expect(coords.verseAt(1, const Offset(0.2, 0.30)), isNull);
      expect(coords.verseAt(1, const Offset(0.5, 0.90)), isNull);
      expect(coords.verseAt(1, const Offset(-0.1, 0.23)), isNull);
      expect(coords.verseAt(1, const Offset(0.5, 1.2)), isNull);
    });

    test('صفحة بلا بيانات: لا إصابة أبدًا', () {
      final coords = _sample();
      expect(coords.hasPage(1), isTrue);
      expect(coords.hasPage(2), isFalse);
      expect(coords.verseAt(2, const Offset(0.5, 0.23)), isNull);
      expect(MushafVerseCoordinates.empty.isEmpty, isTrue);
      expect(
        MushafVerseCoordinates.empty.verseAt(1, const Offset(0.5, 0.5)),
        isNull,
      );
    });

    test('تداخل مستطيلات: الأصغر مساحة يفوز', () {
      final coords = MushafVerseCoordinates.fromJson({
        'pages': {
          '5': [
            {
              's': 2,
              'v': 10,
              'rects': [
                [0.0, 0.0, 1.0, 1.0],
              ],
            },
            {
              's': 2,
              'v': 11,
              'rects': [
                [0.4, 0.4, 0.6, 0.6],
              ],
            },
          ],
        },
      });
      expect(coords.verseAt(5, const Offset(0.5, 0.5))?.verse, 11);
      expect(coords.verseAt(5, const Offset(0.1, 0.1))?.verse, 10);
    });
  });

  group('تحليل ملف البيانات بتسامح', () {
    test('قيم فاسدة تُتجاهل قطعة قطعة ولا تُسقط الباقي', () {
      final coords = MushafVerseCoordinates.fromJson({
        'pages': {
          '0': [
            {
              's': 1,
              'v': 1,
              'rects': [
                [0.1, 0.1, 0.9, 0.2],
              ],
            },
          ],
          '605': [
            {
              's': 1,
              'v': 1,
              'rects': [
                [0.1, 0.1, 0.9, 0.2],
              ],
            },
          ],
          '3': [
            {
              's': 115,
              'v': 1,
              'rects': [
                [0.1, 0.1, 0.9, 0.2],
              ],
            },
            {
              's': 2,
              'v': 5,
              'rects': [
                [0.9, 0.1, 0.1, 0.2], // مقلوب
                [-0.1, 0.1, 0.9, 0.2], // خارج النسب
                [0.1, 0.1, 0.1, 0.2], // صفري العرض
                [0.1, 0.1, 0.9], // ناقص
                [0.10, 0.10, 0.90, 0.20],
                [0.10, 0.10, 0.90, 0.20], // مكرر يُدمج
              ],
            },
            'ليس خريطة',
          ],
          'x': [],
        },
      });
      expect(coords.pageCount, 1);
      expect(coords.rectsFor(3, 2, 5), hasLength(1));
      expect(coords.verseAt(3, const Offset(0.5, 0.15))?.verse, 5);
    });

    test('مدخلات ليست خريطة بيانات ترجع فارغة', () {
      expect(MushafVerseCoordinates.fromJson(null).isEmpty, isTrue);
      expect(MushafVerseCoordinates.fromJson('نص').isEmpty, isTrue);
      expect(
        MushafVerseCoordinates.fromJson({'pages': 'x'}).isEmpty,
        isTrue,
      );
    });

    test('الملف المدمج الحالي فارغ بصراحة حتى تتوفر بيانات موثقة', () {
      final raw = jsonDecode(
        File('assets/mushaf/verse_coordinates.json').readAsStringSync(),
      );
      final coords = MushafVerseCoordinates.fromJson(raw);
      expect(coords.isEmpty, isTrue);
      expect(coords.source, isEmpty);
      // مسجل في pubspec حتى يصل التطبيق فعلًا عند ملئه.
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('assets/mushaf/verse_coordinates.json'),
      );
    });
  });

  group('هندسة الصورة داخل حاويتها (BoxFit.contain)', () {
    test('صورة طولية في حاوية أعرض: أشرطة يمين ويسار', () {
      // حاوية 400x600، صورة بنسبة 0.5 -> عرض معروض 300 متمركز.
      final content = mushafImageContentRect(const Size(400, 600), 0.5);
      expect(content.left, 50);
      expect(content.right, 350);
      expect(content.top, 0);
      expect(content.bottom, 600);
      expect(
        mushafNormalizeTap(const Offset(200, 300), content),
        const Offset(0.5, 0.5),
      );
      // ضغطة في الشريط الفارغ ليست على الصورة.
      expect(mushafNormalizeTap(const Offset(20, 300), content), isNull);
    });

    test('صورة أعرض من الحاوية: أشرطة أعلى وأسفل', () {
      final content = mushafImageContentRect(const Size(300, 600), 1.0);
      expect(content.top, 150);
      expect(content.bottom, 450);
      expect(
        mushafNormalizeTap(const Offset(150, 150), content),
        const Offset(0.5, 0),
      );
      expect(mushafNormalizeTap(const Offset(150, 100), content), isNull);
    });

    test('أبعاد فاسدة لا تنتج مستطيلًا', () {
      expect(mushafImageContentRect(Size.zero, 0.5).isEmpty, isTrue);
      expect(
        mushafImageContentRect(const Size(100, 100), 0).isEmpty,
        isTrue,
      );
      expect(
        mushafNormalizeTap(
            const Offset(1, 1),
            mushafImageContentRect(
              const Size(100, 100),
              double.nan,
            )),
        isNull,
      );
    });
  });

  test('القارئ: ضغط مباشر عند وجود بيانات وبديل القائمة عند غيابها', () {
    final src = File('lib/features/rafiq/quran_reader.dart').readAsStringSync();
    expect(src, contains('_onScannedPageTap'));
    expect(src, contains('verseAt(pageNum, point)'));
    expect(src, contains('_pageTransform.toScene(local)'));
    // الإصابة تفتح الشريط الثلاثي نفسه، والإخطاء/الغياب يفتح القائمة.
    expect(src, contains('_showVerseActionsSheet('));
    expect(src, contains('_openPageVersePicker(pageNum)'));
    expect(src, contains('onLongPress: () => _openPageVersePicker(pageNum)'));
  });
}
