import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_paging.dart';

/// GAL-03 (تدقيق 2026-12-27): مكتبة 20 ألفًا كانت تُحمَّل كلها
/// بصفحات تمرير 240، وكل صفحة إعادة بناء كاملة للشبكة —
/// نحو 84 جلبًا وإعادة بناء. التحميل الكلي (فرز/فلترة/وسوم)
/// يحتاج المكتبة كلها دفعة منطقية واحدة، فصفحاته أكبر بكثير،
/// بينما يبقى تمرير الشبكة العادي بصفحة صغيرة سريعة أول رسم.
void main() {
  test('صفحة التمرير تبقى 240 وصفحة التحميل الكلي أكبر بكثير', () {
    expect(galleryScrollPageSize, 240);
    expect(galleryBulkPageSize, greaterThanOrEqualTo(1000));
  });

  test('مكتبة 20 ألفًا تُجلب كليًا في صفحات معدودة لا 84', () {
    final ends = galleryBulkPageEnds(have: 0, total: 20000);
    expect(ends.length, lessThanOrEqualTo(20));
    expect(ends.last, 20000);
    // متزايدة بلا فجوات: كل نهاية تبدأ منها الصفحة التالية.
    var prev = 0;
    for (final end in ends) {
      expect(end, greaterThan(prev));
      expect(end - prev, lessThanOrEqualTo(galleryBulkPageSize));
      prev = end;
    }
  });

  test('التحميل الكلي يكمل من المحمل ولا يتجاوز الإجمالي', () {
    expect(galleryBulkPageEnds(have: 240, total: 500), [500]);
    expect(galleryBulkPageEnds(have: 500, total: 500), isEmpty);
    expect(galleryBulkPageEnds(have: 600, total: 500), isEmpty);
    expect(galleryBulkPageEnds(have: 0, total: 0), isEmpty);
  });

  test('نهاية الصفحة الواحدة مقيدة بالإجمالي في الوضعين', () {
    expect(
      galleryNextPageEnd(
        have: 0,
        total: 20000,
        pageSize: galleryScrollPageSize,
      ),
      240,
    );
    expect(
      galleryNextPageEnd(
        have: 19900,
        total: 20000,
        pageSize: galleryBulkPageSize,
      ),
      20000,
    );
    expect(
      galleryNextPageEnd(
        have: 20000,
        total: 20000,
        pageSize: galleryBulkPageSize,
      ),
      20000,
    );
  });

  test('التحميل الكلي يستخدم الصفحة الكبيرة والتمرير الصغيرة', () {
    final load = File('lib/features/media/gallery_screen_load.dart')
        .readAsStringSync();
    // _loadEverything يجلب بالدفعات الكبيرة، و_loadMore الافتراضي
    // (نداء التمرير) يبقى بصفحة التمرير.
    expect(load, contains('_loadMore(bulk: true)'));
    expect(load, contains('galleryScrollPageSize'));
    expect(load, contains('galleryBulkPageSize'));
    // لا بقاء لحلقة 240 القديمة في التحميل الكلي.
    expect(load, isNot(contains('_GalleryScreenState._pageSize')));
  });
}
