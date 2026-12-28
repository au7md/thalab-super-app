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

// تحديث 2026-12-28: حدود صفحات مصدر المضلعات (نفس طبعة
// صور الصفحات) مزاحة بآية أو آيتين عن `quran.getPageData`
// في صفحات مثبتة (587-589)، فاشتراط التطابق الحرفي رفض
// المضلعات الحقيقية وحسب تنزيل الصفحات الثلاث ناقصًا
// («تعذّر تنزيل ٣ صفحات») رغم صورها العاملة دون اتصال.
// البوابة تقبل إزاحة الحدود فقط: نافذة متصلة بلا فجوة
// داخلية، ونقص وزيادة صغيران عند الطرفين وحدهما.

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/lib_source.dart';

List<MushafVersePolygon> _polygons(List<(int, int, int)> ranges) => [
  for (final (surah, from, to) in ranges)
    for (var verse = from; verse <= to; verse++)
      MushafVersePolygon(surah, verse, const [
        [Offset(0, 0), Offset(10, 0), Offset(10, 10), Offset(0, 10)],
      ]),
];

void main() {
  group('R-03: تغطية آيات الصفحة', () {
    // صفحة ٣: البقرة ٦–١٦ (إحدى عشرة آية).
    final complete = mushafFallbackPolygons(3);

    test('مجموعة كاملة تغطي صفحتها', () {
      expect(complete, hasLength(11));
      expect(mushafPolygonsCoverPage(complete, 3), isTrue);
    });

    // نقص آية عند الطرف وحده صار مقبولًا عمدًا: لا يُميَّز
    // شكليًا عن إزاحة حدود حقيقية (انظر مجموعة 587-589
    // أدناه)، ورفضه كان يرفض مضلعات المصدر الحقيقية فلا
    // تُحفظ أبدًا. النقص الأكبر من قدر الإزاحة مرفوض.
    test('ناقصة آية عند الطرف إزاحة حدود، وثلاث اقتطاع', () {
      expect(mushafPolygonsCoverPage(complete.sublist(0, 10), 3), isTrue);
      expect(mushafPolygonsCoverPage(complete.sublist(1), 3), isTrue);
      expect(mushafPolygonsCoverPage(complete.sublist(0, 8), 3), isFalse);
      expect(mushafPolygonsCoverPage(complete.sublist(3), 3), isFalse);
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

  group('مضلعات حقيقية بإزاحة حدود عن getPageData', () {
    test('صفحة 587: تنتهي عند المطففين 4 لا 6', () {
      expect(
        mushafPolygonsCoverPage(_polygons([(82, 1, 19), (83, 1, 4)]), 587),
        isTrue,
      );
    });

    test('صفحة 588: 83:5-33 لا 7-34', () {
      expect(mushafPolygonsCoverPage(_polygons([(83, 5, 33)]), 588), isTrue);
    });

    test('صفحة 589: تبدأ 83:34 وتنتهي 84:24 لا 25', () {
      expect(
        mushafPolygonsCoverPage(_polygons([(83, 34, 36), (84, 1, 24)]), 589),
        isTrue,
      );
    });

    test('صفحة 590: زيادة ملاصقة قبلها وتغطية كاملة', () {
      expect(
        mushafPolygonsCoverPage(_polygons([(84, 25, 25), (85, 1, 22)]), 590),
        isTrue,
      );
    });
  });

  group('ناقص فعلًا يبقى مرفوضًا', () {
    test('فجوة داخلية في صفحة 588', () {
      expect(
        mushafPolygonsCoverPage(_polygons([(83, 5, 20), (83, 22, 33)]), 588),
        isFalse,
      );
    });

    test('اقتطاع نصف صفحة 588', () {
      expect(mushafPolygonsCoverPage(_polygons([(83, 5, 18)]), 588), isFalse);
    });

    test('مضلعات صفحة 588 مقدَّمة لصفحة 587', () {
      expect(mushafPolygonsCoverPage(_polygons([(83, 5, 33)]), 587), isFalse);
    });

    test('فارغ', () {
      expect(mushafPolygonsCoverPage(const [], 588), isFalse);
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
