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

  group('safeSharePreflight (GAL-10: فحص قبل جلب البايتات)', () {
    test('صورة عادية ضمن السقف تمر بلا فك نظامي', () {
      final r = safeSharePreflight(
        width: 4032,
        height: 3024,
        fileSizeBytes: 4 * 1024 * 1024,
        mimeType: 'image/jpeg',
        title: 'IMG_1.jpg',
      );
      expect(r.block, SafeShareBlock.none);
      expect(r.needsSystemDecode, isFalse);
    });

    test('بكسلات فوق السقف تُرفض من البيانات الوصفية وحدها', () {
      final r = safeSharePreflight(
        width: 12000,
        height: 9000,
        fileSizeBytes: 1024,
        mimeType: 'image/jpeg',
        title: 'huge.jpg',
      );
      expect(r.block, SafeShareBlock.tooLarge);
    });

    test('حجم ملف فوق السقف يُرفض قبل أي جلب', () {
      final r = safeSharePreflight(
        width: 100,
        height: 100,
        fileSizeBytes: kSafeShareMaxBytes + 1,
        mimeType: 'image/png',
        title: 'big.png',
      );
      expect(r.block, SafeShareBlock.tooLarge);
    });

    test('HEIC/HEIF/AVIF تحتاج فكًا نظاميًا ولا تُرفض', () {
      for (final (mime, title) in [
        ('image/heic', 'IMG_2.heic'),
        ('image/heif', 'IMG_3.heif'),
        ('image/avif', 'IMG_4.avif'),
        (null, 'IMG_5.HEIC'),
      ]) {
        final r = safeSharePreflight(
          width: 4032,
          height: 3024,
          fileSizeBytes: 2 * 1024 * 1024,
          mimeType: mime,
          title: title,
        );
        expect(r.block, SafeShareBlock.none, reason: '$mime $title');
        expect(r.needsSystemDecode, isTrue, reason: '$mime $title');
      }
    });

    test('WebP ثابت يمر وGIF متحرك يُرفض كمتحرك', () {
      expect(
        safeSharePreflight(
          width: 800,
          height: 600,
          fileSizeBytes: 10,
          mimeType: 'image/webp',
          title: 'a.webp',
        ).block,
        SafeShareBlock.none,
      );
      expect(
        safeSharePreflight(
          width: 800,
          height: 600,
          fileSizeBytes: 10,
          mimeType: 'image/gif',
          title: 'a.gif',
        ).block,
        SafeShareBlock.animated,
      );
    });

    test('حجم مجهول (صفر/سالب) لا يرفض وحده', () {
      final r = safeSharePreflight(
        width: 800,
        height: 600,
        fileSizeBytes: 0,
        mimeType: 'image/jpeg',
        title: 'a.jpg',
      );
      expect(r.block, SafeShareBlock.none);
    });
  });

  group('webpIsAnimated + strip (GAL-10)', () {
    Uint8List riffWebp(List<String> chunks) {
      final body = <int>[];
      for (final c in chunks) {
        body.addAll(c.codeUnits);
        body.addAll([0, 0, 0, 0]); // حجم chunk = 0
      }
      final riffSize = 4 + body.length;
      return Uint8List.fromList([
        ...'RIFF'.codeUnits,
        riffSize & 0xff,
        (riffSize >> 8) & 0xff,
        (riffSize >> 16) & 0xff,
        (riffSize >> 24) & 0xff,
        ...'WEBP'.codeUnits,
        ...body,
      ]);
    }

    test('ANIM تعني متحركًا وتُرفض النسخة الآمنة بدل تسطيحها', () {
      final animated = riffWebp(['VP8X', 'ANIM', 'ANMF']);
      expect(webpIsAnimated(animated), isTrue);
      expect(stripImageMetadata(animated), isNull);
    });

    test('WebP ثابت بلا ANIM ليس متحركًا، وغير WebP كذلك', () {
      expect(webpIsAnimated(riffWebp(['VP8 '])), isFalse);
      expect(webpIsAnimated(Uint8List.fromList([1, 2, 3])), isFalse);
    });

    test('بايتات فوق سقف الحجم تُرفض في strip نفسه دفاعًا أخيرًا', () {
      final huge = Uint8List(kSafeShareMaxBytes + 1);
      expect(stripImageMetadata(huge), isNull);
    });
  });

  group('imageHeadHasGps (GAL-10: GPS خارج JPEG)', () {
    // TIFF صغير: IFD0 فيه مؤشر GPS (0x8825) إلى IFD فيه خط العرض.
    Uint8List tiffWithGps() {
      final b = ByteData(8 + 2 + 12 + 4 + 2 + 12 + 4);
      b.setUint8(0, 0x49);
      b.setUint8(1, 0x49); // II
      b.setUint16(2, 42, Endian.little);
      b.setUint32(4, 8, Endian.little); // IFD0 عند 8
      b.setUint16(8, 1, Endian.little);
      b.setUint16(10, 0x8825, Endian.little); // GPSInfo
      b.setUint16(12, 4, Endian.little); // LONG
      b.setUint32(14, 1, Endian.little);
      b.setUint32(18, 26, Endian.little); // GPS IFD عند 26
      b.setUint32(22, 0, Endian.little);
      b.setUint16(26, 1, Endian.little);
      b.setUint16(28, 0x0002, Endian.little); // GPSLatitude
      b.setUint16(30, 5, Endian.little); // RATIONAL
      b.setUint32(32, 3, Endian.little);
      b.setUint32(36, 0, Endian.little);
      b.setUint32(40, 0, Endian.little);
      return b.buffer.asUint8List();
    }

    test('PNG بـeXIf فيه GPS يُكشف', () {
      final tiff = tiffWithGps();
      final png = Uint8List.fromList([
        0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
        0, 0, 0, tiff.length,
        ...'eXIf'.codeUnits,
        ...tiff,
        0, 0, 0, 0, // CRC لا يفحصه الكاشف
      ]);
      expect(imageHeadHasGps(png), isTrue);
    });

    test('WebP بـEXIF فيه GPS يُكشف، وبلا GPS لا يُنذر', () {
      final tiff = tiffWithGps();
      Uint8List webp(Uint8List exif) {
        final body = <int>[
          ...'EXIF'.codeUnits,
          exif.length & 0xff,
          (exif.length >> 8) & 0xff,
          0,
          0,
          ...exif,
          if (exif.length.isOdd) 0,
        ];
        final riffSize = 4 + body.length;
        return Uint8List.fromList([
          ...'RIFF'.codeUnits,
          riffSize & 0xff,
          (riffSize >> 8) & 0xff,
          0,
          0,
          ...'WEBP'.codeUnits,
          ...body,
        ]);
      }

      expect(imageHeadHasGps(webp(tiff)), isTrue);
      expect(imageHeadHasGps(webp(Uint8List.fromList([1, 2, 3, 4]))), isFalse);
      expect(imageHeadHasGps(_jpegWithGps()), isTrue);
      expect(imageHeadHasGps(Uint8List.fromList([9, 9, 9])), isFalse);
    });
  });
}
