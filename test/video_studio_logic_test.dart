// منطق استوديو الفيديو النقي: تطبيع القص (بما فيه الفيديو الأقصر من
// ثانية الذي كانت مقابضه تنهار)، أسماء التصدير، التقدم، والوقت.

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/video_studio_logic.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

void main() {
  group('normalizeTrim', () {
    test('نطاق سليم يبقى كما هو', () {
      final r = VideoStudioLogic.normalizeTrim(start: 2, end: 8, total: 20);
      expect(r.start, 2);
      expect(r.end, 8);
    });

    test('يُقصّ داخل حدود الفيديو', () {
      final r = VideoStudioLogic.normalizeTrim(start: -5, end: 99, total: 20);
      expect(r.start, 0);
      expect(r.end, 20);
    });

    test('مدة أقصر من الحد الأدنى تتوسع لثانية', () {
      final r = VideoStudioLogic.normalizeTrim(start: 5, end: 5.2, total: 20);
      expect(r.end - r.start, closeTo(1.0, 0.001));
    });

    test('التوسيع عند آخر الفيديو يحرّك البداية للخلف', () {
      final r = VideoStudioLogic.normalizeTrim(start: 19.8, end: 20, total: 20);
      expect(r.end, 20);
      expect(r.start, closeTo(19.0, 0.001));
    });

    test('فيديو أقصر من ثانية: الحد الأدنى هو مدته كلها', () {
      final r = VideoStudioLogic.normalizeTrim(start: 0, end: 0.4, total: 0.4);
      expect(r.start, 0);
      expect(r.end, 0.4);
      expect(VideoStudioLogic.effectiveMinTrim(0.4), 0.4);
    });

    test('قيم غير منتهية ومدة غير صالحة تعود لنطاق آمن', () {
      expect(
        VideoStudioLogic.normalizeTrim(
          start: double.nan,
          end: double.infinity,
          total: 10,
        ),
        (start: 0.0, end: 10.0),
      );
      expect(VideoStudioLogic.normalizeTrim(start: 1, end: 2, total: 0), (
        start: 0.0,
        end: 0.0,
      ));
      expect(
        VideoStudioLogic.normalizeTrim(start: 1, end: 2, total: double.nan),
        (start: 0.0, end: 0.0),
      );
    });
  });

  group('dragTrim', () {
    test('سحب البداية لا يتجاوز النهاية ناقص الحد الأدنى', () {
      final r = VideoStudioLogic.dragTrimStart(
        start: 0,
        end: 10,
        total: 20,
        deltaSeconds: 50,
      );
      expect(r.start, 9);
      expect(r.end, 10);
    });

    test('سحب النهاية لا ينزل تحت البداية زائد الحد الأدنى', () {
      final r = VideoStudioLogic.dragTrimEnd(
        start: 5,
        end: 15,
        total: 20,
        deltaSeconds: -50,
      );
      expect(r.start, 5);
      expect(r.end, 6);
    });

    test('فيديو 0.4 ثانية: السحب لا ينهار (clamp مقلوب قديمًا)', () {
      final a = VideoStudioLogic.dragTrimStart(
        start: 0,
        end: 0.4,
        total: 0.4,
        deltaSeconds: 0.1,
      );
      final b = VideoStudioLogic.dragTrimEnd(
        start: 0,
        end: 0.4,
        total: 0.4,
        deltaSeconds: -0.1,
      );
      expect(a.start, 0);
      expect(b.end, 0.4);
    });

    test('دلتا غير منتهية لا تغيّر شيئًا', () {
      final r = VideoStudioLogic.dragTrimStart(
        start: 2,
        end: 9,
        total: 20,
        deltaSeconds: double.nan,
      );
      expect(r, (start: 2.0, end: 9.0));
    });
  });

  group('isExportableTrim', () {
    test('يقبل نطاقًا سليمًا وفيديو قصيرًا كاملًا', () {
      expect(
        VideoStudioLogic.isExportableTrim(start: 1, end: 5, total: 20),
        isTrue,
      );
      expect(
        VideoStudioLogic.isExportableTrim(start: 0, end: 0.4, total: 0.4),
        isTrue,
      );
    });

    test('يرفض القصير جدًا وخارج الحدود وغير المنتهي', () {
      expect(
        VideoStudioLogic.isExportableTrim(start: 1, end: 1.5, total: 20),
        isFalse,
      );
      expect(
        VideoStudioLogic.isExportableTrim(start: -1, end: 5, total: 20),
        isFalse,
      );
      expect(
        VideoStudioLogic.isExportableTrim(start: 1, end: 25, total: 20),
        isFalse,
      );
      expect(
        VideoStudioLogic.isExportableTrim(start: double.nan, end: 5, total: 20),
        isFalse,
      );
      expect(
        VideoStudioLogic.isExportableTrim(start: 0, end: 1, total: 0),
        isFalse,
      );
    });
  });

  group('formatClock', () {
    test('دقائق وثوانٍ، وساعات بعد الستين دقيقة', () {
      expect(VideoStudioLogic.formatClock(0), '00:00');
      expect(VideoStudioLogic.formatClock(65), '01:05');
      expect(VideoStudioLogic.formatClock(3599), '59:59');
      expect(VideoStudioLogic.formatClock(3661), '1:01:01');
      expect(VideoStudioLogic.formatClock(90 * 60), '1:30:00');
    });

    test('سالب وغير منتهي يعرض 00:00', () {
      expect(VideoStudioLogic.formatClock(-3), '00:00');
      expect(VideoStudioLogic.formatClock(double.nan), '00:00');
      expect(VideoStudioLogic.formatClock(double.infinity), '00:00');
    });
  });

  group('exportFileName', () {
    final at = DateTime(2026, 12, 13, 6, 47, 5);

    test('اسم مقروء بطابع زمني', () {
      expect(
        VideoStudioLogic.exportFileName(
          prefix: 'Thalab_Clip',
          extension: 'mp4',
          at: at,
        ),
        'Thalab_Clip_20261213_064705.mp4',
      );
    });

    test('التصادم يضيف لاحقًا بدل الكتابة فوق ملف قائم', () {
      expect(
        VideoStudioLogic.exportFileName(
          prefix: 'Thalab_Audio',
          extension: 'm4a',
          at: at,
          taken: {
            'Thalab_Audio_20261213_064705.m4a',
            'Thalab_Audio_20261213_064705_2.m4a',
          },
        ),
        'Thalab_Audio_20261213_064705_3.m4a',
      );
    });

    test('ينظّف البادئة والامتداد من رموز المسارات', () {
      final name = VideoStudioLogic.exportFileName(
        prefix: '../evil name',
        extension: '.mp4/x',
        at: at,
      );
      expect(name.contains('/'), isFalse);
      expect(name.contains(' '), isFalse);
      expect(name.endsWith('.mp4x'), isTrue);
    });
  });

  group('monotonicProgress', () {
    test('يتقدم ولا يتراجع ويُقصّ عند الحدود', () {
      expect(VideoStudioLogic.monotonicProgress(0, 40), 0.4);
      expect(VideoStudioLogic.monotonicProgress(0.4, 25), 0.4);
      expect(VideoStudioLogic.monotonicProgress(0.4, 140), 1.0);
      expect(VideoStudioLogic.monotonicProgress(0.4, -10), 0.4);
    });

    test('قيمة غير منتهية تبقي السابق', () {
      expect(VideoStudioLogic.monotonicProgress(0.3, double.nan), 0.3);
    });
  });

  group('centeredCropRect / isFullCrop', () {
    test('نسبة عريضة تتمركز عموديًا وضيقة أفقيًا', () {
      final wide = VideoStudioLogic.centeredCropRect(2);
      expect(wide.left, 0);
      expect(wide.right, 1);
      expect(wide.top, 0.25);
      expect(wide.bottom, 0.75);
      final tall = VideoStudioLogic.centeredCropRect(0.5);
      expect(tall.left, 0.25);
      expect(tall.right, 0.75);
      expect(tall.top, 0);
      expect(tall.bottom, 1);
    });

    test('نسبة غير صالحة تعيد الإطار الكامل', () {
      for (final bad in <double?>[null, 0, -1, double.nan]) {
        final r = VideoStudioLogic.centeredCropRect(bad);
        expect(
          VideoStudioLogic.isFullCrop(
            left: r.left,
            top: r.top,
            right: r.right,
            bottom: r.bottom,
          ),
          isTrue,
        );
      }
      expect(
        VideoStudioLogic.isFullCrop(left: 0.1, top: 0, right: 1, bottom: 1),
        isFalse,
      );
    });
  });

  group('توطين الاستوديو', () {
    test('العربية والإنجليزية تحملان نصوص الاستوديو', () async {
      final ar = await AppLocalizations.delegate.load(const Locale('ar'));
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(ar.videoStudioTitle, 'استوديو تحرير الفيديو');
      expect(en.videoStudioTitle, 'Video editor studio');
      expect(ar.videoStudioDuration('00:12'), contains('00:12'));
      expect(en.videoStudioDuration('00:12'), contains('00:12'));
      expect(en.videoStudioExportCancelled, isNotEmpty);
      expect(ar.videoStudioTrimStartHandle, isNotEmpty);
    });
  });

  group('نسخ/نقل الألبوم', () {
    test('تفريد اسم متصادم', () {
      expect(VideoStudioLogic.uniqueFileName('a.jpg', {}), 'a.jpg');
      expect(VideoStudioLogic.uniqueFileName('a.jpg', {'a.jpg'}), 'a_2.jpg');
      expect(
        VideoStudioLogic.uniqueFileName('a.jpg', {'a.jpg', 'a_2.jpg'}),
        'a_3.jpg',
      );
    });
    test('رفض أسماء ألبوم خطرة', () {
      expect(VideoStudioLogic.sanitizeAlbumName('..'), isNull);
      expect(VideoStudioLogic.sanitizeAlbumName('a/b'), isNull);
      expect(VideoStudioLogic.sanitizeAlbumName(' سفر '), 'سفر');
    });
    test('تطبيع جذر الوجهة حسب النوع', () {
      expect(
        VideoStudioLogic.normalizeAlbumDir('Pictures/x', isVideo: true),
        'Movies/x',
      );
      expect(
        VideoStudioLogic.normalizeAlbumDir('DCIM/Camera', isVideo: true),
        'DCIM/Camera',
      );
      expect(VideoStudioLogic.normalizeAlbumDir('../x', isVideo: false), 'x');
    });
  });
}
