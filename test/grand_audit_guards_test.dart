// حرّاس التدقيق الشامل: أبعاد الصور قبل الفك، ترويسة WebP
// لصفحات المصحف، قص اسم PDF، وتسلسل سجل الأخطاء.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/error_log.dart';
import 'package:thalab_app/core/image_guard.dart';
import 'package:thalab_app/core/pdf_export.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

void main() {
  group('imageWithinPixelBudget', () {
    final png = img.encodePng(img.Image(width: 4, height: 3));

    test('صورة صغيرة داخل الميزانية', () {
      expect(imageWithinPixelBudget(png, maxPixels: 60 * 1000 * 1000), isTrue);
    });

    test('ميزانية أصغر من الصورة ترفضها قبل الفك', () {
      expect(imageWithinPixelBudget(png, maxPixels: 11), isFalse);
    });

    test('بايتات ليست صورة تُرفض', () {
      expect(
        imageWithinPixelBudget(
          Uint8List.fromList('not an image'.codeUnits),
          maxPixels: 1000,
        ),
        isFalse,
      );
    });
  });

  group('isMushafWebpHeader', () {
    test('ترويسة WebP حقيقية', () {
      final head = <int>[
        ...'RIFF'.codeUnits,
        0x24,
        0x00,
        0x00,
        0x00,
        ...'WEBP'.codeUnits,
        ...'VP8 '.codeUnits,
      ];
      expect(isMushafWebpHeader(head), isTrue);
    });

    test('صفحة HTML بخطأ ليست WebP', () {
      expect(isMushafWebpHeader('<!DOCTYPE html><html>'.codeUnits), isFalse);
      expect(isMushafWebpHeader(const [0x52, 0x49]), isFalse);
    });
  });

  group('safePdfFileName', () {
    test('اسم طويل يُقص مع بقاء الامتداد', () {
      final name = safePdfFileName('أ' * 300);
      expect(name.length, lessThanOrEqualTo(100));
      expect(name.endsWith('.pdf'), isTrue);
    });

    test('اسم فارغ أو نقاط يعود للافتراضي', () {
      expect(safePdfFileName('   '), 'Thalab.pdf');
      expect(safePdfFileName('..'), 'Thalab.pdf');
    });
  });

  group('ErrorLog.record', () {
    test('أخطاء متزامنة لا تضيع فوق بعضها', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await Future.wait([
        for (var i = 0; i < 5; i++)
          ErrorLog.instance.record('خطأ رقم $i', null),
      ]);
      final entries = await ErrorLog.instance.entries();
      expect(entries.length, 5);
    });
  });
}
