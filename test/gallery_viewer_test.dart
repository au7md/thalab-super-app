// عارض الوسائط: تنسيق معلومات الملف + مشاركة آمنة بلا بيانات موقع.
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:thalab_app/features/media/media_file_info.dart';

Uint8List _jpegWithGps() {
  final image = img.Image(width: 8, height: 6);
  img.fill(image, color: img.ColorRgb8(200, 100, 50));
  image.exif.gpsIfd[0x0002] = img.IfdValueRational(30, 1); // GPSLatitude
  image.exif.gpsIfd[0x0004] = img.IfdValueRational(31, 1); // GPSLongitude
  image.exif.imageIfd[0x010f] = 'TestPhone'; // Make
  return Uint8List.fromList(img.encodeJpg(image));
}

void main() {
  group('formatMediaBytes', () {
    const units = ['بايت', 'كيلوبايت', 'ميجابايت', 'جيجابايت'];
    test('بايتات وكيلوبايت وميجا وجيجا بلا «0.00 ميجابايت»', () {
      expect(formatMediaBytes(0, units), '0 بايت');
      expect(formatMediaBytes(512, units), '512 بايت');
      expect(formatMediaBytes(1536, units), '1.5 كيلوبايت');
      expect(formatMediaBytes(5 * 1024 * 1024, units), '5.0 ميجابايت');
      expect(formatMediaBytes(250 * 1024 * 1024, units), '250 ميجابايت');
      expect(formatMediaBytes(3 * 1024 * 1024 * 1024, units), '3.0 جيجابايت');
      expect(formatMediaBytes(-5, units), '0 بايت');
    });
  });

  group('formatMediaDuration', () {
    test('m:ss و h:mm:ss', () {
      expect(formatMediaDuration(Duration.zero), '0:00');
      expect(formatMediaDuration(const Duration(seconds: 65)), '1:05');
      expect(formatMediaDuration(const Duration(seconds: 3725)), '1:02:05');
      expect(formatMediaDuration(const Duration(seconds: -3)), '0:00');
    });
  });

  group('aspectRatioLabel / megapixelsLabel', () {
    test('نسب بسيطة فقط', () {
      expect(aspectRatioLabel(4032, 3024), '4:3');
      expect(aspectRatioLabel(1920, 1080), '16:9');
      expect(aspectRatioLabel(1170, 830), isNull);
      expect(aspectRatioLabel(0, 100), isNull);
    });
    test('ميجابكسل', () {
      expect(megapixelsLabel(4032, 3024), '12.2 MP');
      expect(megapixelsLabel(100, 100), isNull);
    });
  });

  group('safeShareFileName', () {
    test('تنظيف رموز المسارات والامتداد الفعلي', () {
      expect(safeShareFileName('IMG 1234.heic', 'jpg'), 'IMG_1234_safe.jpg');
      expect(safeShareFileName('a/b:c.png', 'png'), 'a_b_c_safe.png');
      expect(safeShareFileName(null, 'jpg'), 'thalab_image_safe.jpg');
      expect(safeShareFileName('.hidden', 'jpg'), 'hidden_safe.jpg');
    });
  });

  group('isAnimatedImageName', () {
    test('GIF فقط', () {
      expect(isAnimatedImageName('x.GIF'), isTrue);
      expect(isAnimatedImageName('x.jpg'), isFalse);
      expect(isAnimatedImageName(null), isFalse);
    });
  });

  group('jpegHasGps + stripImageMetadata', () {
    test('يكشف GPS في الأصل ويزيله من النسخة الآمنة', () {
      final original = _jpegWithGps();
      expect(jpegHasGps(original), isTrue);

      final safe = stripImageMetadata(original);
      expect(safe, isNotNull);
      expect(safe!.extension, 'jpg');
      expect(safe.mimeType, 'image/jpeg');
      // لا GPS ولا أي EXIF في النسخة المشاركة.
      expect(jpegHasGps(safe.bytes), isFalse);
      final exif = img.decodeJpgExif(safe.bytes);
      expect(exif == null || exif.isEmpty, isTrue);
      // والصورة نفسها سليمة الأبعاد.
      final decoded = img.decodeImage(safe.bytes);
      expect(decoded!.width, 8);
      expect(decoded.height, 6);
    });

    test('JPEG بلا GPS لا يُنذر كذبًا', () {
      final image = img.Image(width: 4, height: 4);
      final bytes = Uint8List.fromList(img.encodeJpg(image));
      expect(jpegHasGps(bytes), isFalse);
    });

    test('PNG يبقى PNG وتُمسح نصوصه المضمّنة', () {
      final image = img.Image(width: 4, height: 4, numChannels: 4);
      image.textData = {'Comment': 'secret location note'};
      final bytes = Uint8List.fromList(img.encodePng(image));
      final safe = stripImageMetadata(bytes);
      expect(safe!.extension, 'png');
      final decoded = img.decodeImage(safe.bytes);
      expect(decoded!.textData == null || decoded.textData!.isEmpty, isTrue);
    });

    test('يعمل عبر compute كما في الواجهة فعليًا', () async {
      final safe = await compute(stripImageMetadataIsolate, _jpegWithGps());
      expect(safe, isNotNull);
      expect(jpegHasGps(safe!.bytes), isFalse);
    });

    test('بيانات تالفة ترجع null بدل مشاركة الأصل', () {
      expect(stripImageMetadata(Uint8List.fromList([1, 2, 3])), isNull);
      expect(jpegHasGps(Uint8List.fromList([1, 2, 3])), isFalse);
    });
  });
}
