// R-03 (تدقيق 2026-12-27): مضلعات محلية ناقصة تُقبل كحقيقية.
//
// ملف مضلعات محفوظ على الجهاز فيه آية واحدة من صفحة آياتها
// إحدى عشرة (تنزيل مقطوع/ملف من إصدار أقدم/فساد جزئي) كان
// يُقبل في `_loadPolygons` لمجرد أنه غير فارغ: لا يُجلب
// الكامل من الشبكة، ويُخزَّن في الكاش، ويُعلَّم
// `_hasRealPolygons`، فآيات الصفحة الغائبة لا تُضغط أبدًا
// أو تُختار أقرب آية حاضرة مكانها. محرك التنزيل نفسه كان
// يشترط التغطية الكاملة (`hasValidPolygons`)، والقارئ وحده
// يتجاوزها. الإصلاح: بوابة تغطية واحدة مشتركة — الناقص
// كأنه غير موجود: يُعاد جلبه، ولا يُخزَّن ولا يُطبَّق،
// ويبقى البديل المؤقت عاملًا حتى يصل الكامل.

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/lib_source.dart';

void main() {
  group('R-03: تغطية آيات الصفحة', () {
    // صفحة ٣: البقرة ٦–١٦ (إحدى عشرة آية).
    final complete = mushafFallbackPolygons(3);

    test('مجموعة كاملة تغطي صفحتها', () {
      expect(complete, hasLength(11));
      expect(mushafPolygonsCoverPage(complete, 3), isTrue);
    });

    test('ناقصة آية واحدة لا تغطي', () {
      expect(mushafPolygonsCoverPage(complete.sublist(0, 10), 3), isFalse);
      expect(mushafPolygonsCoverPage(complete.sublist(1), 3), isFalse);
    });

    test('آية واحدة أو تكرارها لا يغطي الصفحة', () {
      expect(mushafPolygonsCoverPage([complete.first], 3), isFalse);
      expect(
        mushafPolygonsCoverPage(List.filled(11, complete.first), 3),
        isFalse,
      );
    });

    test('فارغة أو لصفحة أخرى لا تغطي', () {
      expect(mushafPolygonsCoverPage(const [], 3), isFalse);
      expect(mushafPolygonsCoverPage(complete, 4), isFalse);
    });

    test('مضلعات الافتتاح المحزومة تغطي صفحتيها', () {
      expect(mushafPolygonsCoverPage(mushafOpeningPolygons(1), 1), isTrue);
      expect(mushafPolygonsCoverPage(mushafOpeningPolygons(2), 2), isTrue);
    });
  });

  group('R-03: القارئ لا يقبل الناقص كحقيقي', () {
    // `_ScannedMushafPage` خاص داخل مكتبة القارئ، فيُثبَّت
    // مسار القبول بعقد مصدر على نمط اختبار سباق R-02.
    final src = libSource('lib/features/rafiq/quran_reader_page.dart');
    final start = src.indexOf('Future<void> _loadPolygons()');
    final end = src.indexOf('void _selectAt(', start);
    final body = src.substring(start, end);

    test('الناقص محليًا يُعيد الجلب، لا يُقبل لكونه غير فارغ', () {
      final coverGate = body.indexOf(
        'if (!mushafPolygonsCoverPage(parsed, pageNum))',
      );
      final fetch = body.indexOf('MushafDownloadEngine.ensurePolygons');
      expect(coverGate, isNonNegative);
      expect(fetch, isNonNegative);
      expect(
        coverGate,
        lessThan(fetch),
        reason:
            'شرط الجلب من الشبكة يجب أن يكون نقص التغطية، '
            'لا فراغ القائمة وحده',
      );
      // قبل الجلب لا شرط فراغ: الفراغ وحده كان يقبل الناقص.
      // (فراغ ما بعد البوابة الأخيرة مسار آخر مشروع.)
      expect(body.substring(0, fetch), isNot(contains('if (parsed.isEmpty)')));
    });

    test('بوابة أخيرة قبل الكاش والتطبيق: الناقص يُفرَّغ', () {
      final gates = 'mushafPolygonsCoverPage(parsed, pageNum)'
          .allMatches(body)
          .length;
      expect(
        gates,
        greaterThanOrEqualTo(2),
        reason: 'بوابة قبل الجلب وبوابة أخيرة قبل القبول',
      );
      final lastGate = body.lastIndexOf(
        'mushafPolygonsCoverPage(parsed, pageNum)',
      );
      final cache = body.indexOf('_cache[pageNum] = parsed;');
      expect(cache, isNonNegative);
      expect(
        lastGate,
        lessThan(cache),
        reason: 'لا كاش ولا تطبيق قبل إثبات التغطية الكاملة',
      );
      expect(body, contains('parsed = const [];'));
    });
  });
}
