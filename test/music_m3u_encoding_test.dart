import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/m3u_playlist.dart';

/// AUD-14: ملف M3U عربي بترميز Windows-1256 (تصدير ويندوز القديم
/// الشائع) كان يسقط إلى Latin-1 فيتشوّه العنوان واسم الملف العربي
/// معًا فتفشل المطابقة بالاسم والعنوان. وUTF-16 بلا BOM كان يُفكّ
/// UTF-8 صالحًا شكليًا (بايتات NUL) فيضيع كله.
void main() {
  group('فكّ ترميز M3U — AUD-14', () {
    test('Windows-1256 عربي: العنوان والمسار يرجعان كما هما', () {
      // بايتات CP1256 حقيقية لـ:
      // #EXTM3U\n#EXTINF:180,تلاوة الشيخ محمد\n
      // /storage/emulated/0/Music/تلاوة.mp3\n
      const bytes = <int>[
        35, 69, 88, 84, 77, 51, 85, 10, 35, 69, 88, 84, 73, 78, 70, 58, //
        49, 56, 48, 44, 202, 225, 199, 230, 201, 32, 199, 225, 212, 237, //
        206, 32, 227, 205, 227, 207, 10, 47, 115, 116, 111, 114, 97, 103, //
        101, 47, 101, 109, 117, 108, 97, 116, 101, 100, 47, 48, 47, 77, //
        117, 115, 105, 99, 47, 202, 225, 199, 230, 201, 46, 109, 112, 51, 10,
      ];
      final text = decodeM3uBytes(bytes);
      expect(text, contains('تلاوة الشيخ محمد'));
      final parsed = parseM3u(text);
      expect(parsed.entries.single.title, 'تلاوة الشيخ محمد');
      expect(
        parsed.entries.single.location,
        '/storage/emulated/0/Music/تلاوة.mp3',
      );
    });

    test('Windows-1256 بتشكيل: الحركات والشدة تبقى', () {
      // #EXTINF:60,مُحَمَّد\n/a/مُحَمَّد.mp3\n بترميز CP1256
      const bytes = <int>[
        35, 69, 88, 84, 73, 78, 70, 58, 54, 48, 44, 227, 245, 205, 243, //
        227, 243, 248, 207, 10, 47, 97, 47, 227, 245, 205, 243, 227, 243, //
        248, 207, 46, 109, 112, 51, 10,
      ];
      final parsed = parseM3u(decodeM3uBytes(bytes));
      expect(parsed.entries.single.title, 'مُحَمَّد');
      expect(parsed.entries.single.location, '/a/مُحَمَّد.mp3');
    });

    test('UTF-16LE بلا BOM يُكشف من نمط NUL والعربي', () {
      const text = '#EXTM3U\n#EXTINF:9,تلاوة\n/a/تلاوة.mp3\n';
      final bytes = <int>[];
      for (final unit in text.codeUnits) {
        bytes.addAll([unit & 0xFF, unit >> 8]);
      }
      expect(decodeM3uBytes(bytes), text);
    });

    test('UTF-16BE بلا BOM يُكشف من نمط NUL والعربي', () {
      const text = '#EXTM3U\n#EXTINF:9,تلاوة\n/a/تلاوة.mp3\n';
      final bytes = <int>[];
      for (final unit in text.codeUnits) {
        bytes.addAll([unit >> 8, unit & 0xFF]);
      }
      expect(decodeM3uBytes(bytes), text);
    });

    test('Latin-1 غربي يبقى كما هو ولا يُقرأ عربيًا', () {
      // أحرف مشكّلة غربية معزولة (ö ü ñ) بايتاتها في CP1256 حركات
      // عربية، لكنها ليست كلمات عربية فلا يجوز قلبها.
      final bytes = latin1.encode('/a/Mötley Crüe - niño.mp3\n');
      expect(decodeM3uBytes(bytes), '/a/Mötley Crüe - niño.mp3\n');
    });

    test('UTF-8 عربي لا يمسّه الكشف الجديد', () {
      const text = '#EXTM3U\n#EXTINF:9,تلاوة\n/a/تلاوة.mp3\n';
      expect(decodeM3uBytes(utf8.encode(text)), text);
    });
  });
}
