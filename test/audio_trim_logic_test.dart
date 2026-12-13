import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/audio_trim_logic.dart';

void main() {
  group('مدة صادقة', () {
    test('مدة مجهولة أو صفر لا تُخترع', () {
      expect(trimTotalFromMs(null), isNull);
      expect(trimTotalFromMs(0), isNull);
      expect(trimTotalFromMs(-5), isNull);
      expect(trimTotalFromMs(90500), 90.5);
    });
  });

  group('تقييد المقابض', () {
    test('البداية داخل الملف وقبل النهاية بحد أدنى', () {
      expect(clampTrimStart(-3, total: 60, end: 30), 0);
      expect(clampTrimStart(45, total: 60, end: 30), closeTo(29.8, 1e-9));
      expect(clampTrimStart(double.nan, total: 60, end: 30), 0);
    });

    test('النهاية بعد البداية بحد أدنى وداخل الملف', () {
      expect(clampTrimEnd(5, total: 60, start: 10), closeTo(10.2, 1e-9));
      expect(clampTrimEnd(999, total: 60, start: 10), 60);
      expect(clampTrimEnd(double.infinity, total: 60, start: 10), 60);
    });

    test('ملف أقصر من الحد الأدنى لا ينهار', () {
      expect(clampTrimStart(0.05, total: 0.1, end: 0.1), 0);
      expect(clampTrimEnd(0.05, total: 0.1, start: 0), 0.1);
    });
  });

  group('تحقق النطاق', () {
    TrimProblem v(double total, double s, double e, TrimMode m) =>
        validateTrim(total: total, start: s, end: e, mode: m);

    test('قص أطراف صالح وجزئي', () {
      expect(v(60, 5, 30, TrimMode.keep), TrimProblem.none);
      expect(v(60, 0, 30, TrimMode.keep), TrimProblem.none);
    });

    test('قص الأطراف على الملف كله مرفوض بهامش التقريب', () {
      expect(v(60, 0, 60, TrimMode.keep), TrimProblem.keepWholeFile);
      expect(v(60, 0.03, 59.98, TrimMode.keep), TrimProblem.keepWholeFile);
    });

    test('حذف يترك بقية كافية صالح، وأقل من 0.3 مرفوض', () {
      expect(v(60, 5, 30, TrimMode.cut), TrimProblem.none);
      expect(v(60, 0.1, 59.9, TrimMode.cut), TrimProblem.remainderTooShort);
      expect(v(60, 0, 60, TrimMode.cut), TrimProblem.remainderTooShort);
    });

    test('تحديد أقصر من الحد الأدنى مرفوض في الوضعين', () {
      expect(v(60, 10, 10.1, TrimMode.keep), TrimProblem.selectionTooShort);
      expect(v(60, 10, 10.1, TrimMode.cut), TrimProblem.selectionTooShort);
    });

    test('قيم فاسدة مرفوضة لا تُصلح بصمت', () {
      expect(v(0, 0, 1, TrimMode.keep), TrimProblem.invalidTotal);
      expect(v(double.nan, 0, 1, TrimMode.keep), TrimProblem.invalidTotal);
      expect(v(60, 30, 20, TrimMode.keep), TrimProblem.invalidRange);
      expect(v(60, -1, 20, TrimMode.keep), TrimProblem.invalidRange);
      expect(v(60, 10, 61, TrimMode.keep), TrimProblem.invalidRange);
      expect(v(60, double.nan, 20, TrimMode.cut), TrimProblem.invalidRange);
    });

    test('التحديد الجزئي بهامش التقريب', () {
      expect(isPartialSelection(total: 60, start: 0, end: 60), isFalse);
      expect(isPartialSelection(total: 60, start: 0.04, end: 59.97), isFalse);
      expect(isPartialSelection(total: 60, start: 1, end: 60), isTrue);
      expect(isPartialSelection(total: 60, start: 0, end: 59), isTrue);
    });
  });

  group('مقاطع دمج ما بعد الحذف', () {
    test('ترتيب الدمج: قبل التحديد ثم بعده بلا تداخل', () {
      final seg = cutMergeSegments(total: 60, start: 10, end: 25);
      expect(seg, [(0.0, 10.0), (25.0, 60.0)]);
      // مجموع البقية = الكل ناقص المحذوف
      final kept = seg.fold<double>(0, (a, s) => a + (s.$2 - s.$1));
      expect(kept, 45);
    });

    test('حذف من البداية أو النهاية يترك مقطعًا واحدًا', () {
      expect(cutMergeSegments(total: 60, start: 0, end: 20), [(20.0, 60.0)]);
      expect(cutMergeSegments(total: 60, start: 40, end: 60), [(0.0, 40.0)]);
    });

    test('حذف غير صالح لا ينتج مقاطع', () {
      expect(cutMergeSegments(total: 60, start: 0, end: 60), isEmpty);
      expect(cutMergeSegments(total: 60, start: 30, end: 20), isEmpty);
    });
  });

  group('اختيار مقبض السحب', () {
    test('الأقرب ضمن العتبة، وخارجها تنقّل', () {
      expect(nearestTrimHandle(x: 105, startX: 100, endX: 300), 'start');
      expect(nearestTrimHandle(x: 290, startX: 100, endX: 300), 'end');
      expect(nearestTrimHandle(x: 200, startX: 100, endX: 300), isNull);
    });

    test('مقبضان متقاربان: جانب اللمس يحسم حتى لا يعلق مقبض', () {
      expect(nearestTrimHandle(x: 102, startX: 100, endX: 110), 'start');
      expect(nearestTrimHandle(x: 108, startX: 100, endX: 110), 'end');
      expect(nearestTrimHandle(x: 105, startX: 100, endX: 110), 'start');
    });
  });

  group('تسمية التصدير', () {
    test('ختم النطاق دقائق وثوانٍ وساعات عند الحاجة', () {
      expect(trimRangeStamp(5, 72), '00-05_01-12');
      expect(trimRangeStamp(3661, 3725), '1-01-01_1-02-05');
      expect(trimRangeStamp(-3, double.nan), '00-00_00-00');
    });

    test('امتداد صادق: المحرَّر M4A والأصل يحتفظ بصيغته', () {
      expect(exportExtension(sourcePath: '/x/song.mp3', edited: false), 'mp3');
      expect(exportExtension(sourcePath: '/x/song.MP3', edited: true), 'm4a');
      expect(exportExtension(sourcePath: '/x/rec.wav', edited: false), 'wav');
      expect(exportExtension(sourcePath: '/x/noext', edited: false), 'm4a');
      expect(exportExtension(sourcePath: '/x/a.b/c', edited: false), 'm4a');
    });

    test('العنوان يحمل النطاق فقط عند قصّ فعلي', () {
      expect(
        exportTitle(
            base: 'درس',
            suffix: 'مقصوص',
            extension: 'm4a',
            rangeStart: 5,
            rangeEnd: 72),
        'درس - مقصوص 00-05_01-12.m4a',
      );
      expect(
        exportTitle(base: 'درس', suffix: 'نسخة', extension: 'mp3'),
        'درس - نسخة.mp3',
      );
      expect(exportTitle(base: '  ', suffix: 'نسخة', extension: 'm4a'),
          'تسجيل - نسخة.m4a');
    });
  });
}
