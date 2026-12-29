// R-04 (P3): كاش مضلعات المصحف بلا سقف.
//
// `_ScannedMushafPageState._cache` كان `Map` ثابتًا بلا حد:
// كل صفحة تُفتح تبقى مضلعاتها في الذاكرة طوال عمر العملية،
// فتصفح المصحف كله يحتفظ بمضلعات ٦٠٤ صفحات بلا حاجة —
// الصفحة المعروضة تحتفظ بنسختها في حالتها، والمطرودة تُعاد
// قراءتها من ملفها المحلي أو تُولَّد للافتتاح. الإصلاح كاش
// LRU بسقف صفحات: الأقل استعمالًا أخيرًا يُطرد أولًا،
// والقراءة والكتابة ترقّيان الصفحة.

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/lib_source.dart';

List<MushafVersePolygon> _page(int page) => [
  MushafVersePolygon(1, page, const [
    [Offset(0, 0), Offset(10, 0), Offset(10, 10), Offset(0, 10)],
  ]),
];

void main() {
  group('R-04: كاش مضلعات LRU بسقف', () {
    test('السقف الافتراضي محدود وأصغر بكثير من صفحات المصحف', () {
      expect(kMushafPolygonCacheCapacity, 24);
      final cache = MushafPolygonCache();
      for (var page = 1; page <= 604; page++) {
        cache[page] = _page(page);
      }
      expect(cache.length, kMushafPolygonCacheCapacity);
      expect(cache[604], isNotNull);
      expect(cache[1], isNull);
    });

    test('تجاوز السقف يطرد الأقل استعمالًا أخيرًا', () {
      final cache = MushafPolygonCache(3);
      cache[1] = _page(1);
      cache[2] = _page(2);
      cache[3] = _page(3);
      cache[4] = _page(4);
      expect(cache.length, 3);
      expect(cache[1], isNull);
      expect(cache[2], isNotNull);
      expect(cache[4], isNotNull);
    });

    test('قراءة صفحة ترقّيها فلا تُطرد قبل غير المقروءة', () {
      final cache = MushafPolygonCache(3);
      cache[1] = _page(1);
      cache[2] = _page(2);
      cache[3] = _page(3);
      expect(cache[1], isNotNull);
      cache[4] = _page(4);
      expect(cache[2], isNull);
      expect(cache[1], isNotNull);
      expect(cache[3], isNotNull);
    });

    test('إعادة كتابة صفحة تحدّثها وترقّيها بلا نمو', () {
      final cache = MushafPolygonCache(3);
      cache[1] = _page(1);
      cache[2] = _page(2);
      cache[3] = _page(3);
      final updated = _page(1);
      cache[1] = updated;
      expect(cache.length, 3);
      cache[4] = _page(4);
      expect(cache[2], isNull);
      expect(cache[1], same(updated));
    });

    test('قائمة فارغة لا تُخزَّن ولا تطرد صفحة حقيقية', () {
      final cache = MushafPolygonCache(2);
      cache[1] = _page(1);
      cache[2] = _page(2);
      cache[3] = const [];
      expect(cache.length, 2);
      expect(cache[1], isNotNull);
      expect(cache[3], isNull);
    });
  });

  test('R-04: القارئ يستعمل الكاش المسقوف لا Map بلا حد', () {
    final src = libSource('lib/features/rafiq/quran_reader_page.dart');
    expect(src, contains('static final _cache = MushafPolygonCache();'));
    expect(src, isNot(contains('Map<int, List<MushafVersePolygon>> _cache')));
    // نتيجة التحميل تبقى بمفتاح صفحتها هي (R-02/R-03).
    expect(src, contains('_cache[pageNum] = parsed;'));
  });
}
