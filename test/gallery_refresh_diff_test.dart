import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_refresh_diff.dart';

/// GAL-04 (تدقيق 2026-12-27): التحديث الصامت كان يجلب كل
/// المحمل دفعة واحدة — مكتبة محملة 20 ألفًا تُجلب كاملة عند
/// كل تغير وسائط (حفظ صورة، حذف، مراجعة). التحديث التفاضلي:
/// نافذة رأس صغيرة + فرق الإجمالي تحسم الحالات الشائعة
/// (لا تغير/إضافة في الرأس/حذف يُلصق ببحث ثنائي بمجسات
/// مفردة)، وأي التباس يرجع للجلب الكامل القديم كما هو.
void main() {
  List<String> ids(int from, int to) => [
    for (var i = from; i < to; i++) 'id$i',
  ];

  group('خطة التحديث من نافذة الرأس وفرق الإجمالي', () {
    test('إجمالي ثابت ورأس مطابق: لا تغير ولا جلب كامل', () {
      final plan = galleryPlanRefresh(
        oldTotal: 20000,
        newTotal: 20000,
        loaded: 20000,
        oldHeadIds: ids(0, 240),
        newHeadIds: ids(0, 240),
      );
      expect(plan, GalleryDiffAction.unchanged);
    });

    test('إضافة في الرأس: إلحاق الجديد فقط فوق المحمل', () {
      final plan = galleryPlanRefresh(
        oldTotal: 20000,
        newTotal: 20003,
        loaded: 20000,
        oldHeadIds: ids(0, 240),
        newHeadIds: ['new1', 'new2', 'new3', ...ids(0, 240)],
      );
      expect(plan, GalleryDiffAction.prepend);
    });

    test('حذف: لصق تفاضلي لا جلب كامل', () {
      final plan = galleryPlanRefresh(
        oldTotal: 20000,
        newTotal: 19999,
        loaded: 20000,
        oldHeadIds: ids(0, 240),
        newHeadIds: ids(0, 240),
      );
      expect(plan, GalleryDiffAction.spliceDeleted);
    });

    test('إضافة ليست في الرأس أو رأس متغير بلا فرق: جلب كامل', () {
      expect(
        galleryPlanRefresh(
          oldTotal: 20000,
          newTotal: 20001,
          loaded: 20000,
          oldHeadIds: ids(0, 240),
          newHeadIds: ids(0, 241),
        ),
        GalleryDiffAction.refetch,
      );
      expect(
        galleryPlanRefresh(
          oldTotal: 20000,
          newTotal: 20000,
          loaded: 20000,
          oldHeadIds: ids(0, 240),
          newHeadIds: ['other', ...ids(1, 240)],
        ),
        GalleryDiffAction.refetch,
      );
    });

    test('محمل صغير أصلًا: الجلب القديم رخيص ويبقى كما هو', () {
      expect(
        galleryPlanRefresh(
          oldTotal: 300,
          newTotal: 300,
          loaded: 240,
          oldHeadIds: ids(0, 240),
          newHeadIds: ids(0, 240),
        ),
        GalleryDiffAction.refetch,
      );
    });
  });

  group('لصق الحذف بمجسات مفردة', () {
    Future<List<String>?> splice(
      List<String> oldIds,
      List<String> newOrdering, {
      int? oldTotal,
    }) {
      var probes = 0;
      return gallerySpliceDeleted(
        oldIds: oldIds,
        oldTotal: oldTotal ?? oldIds.length,
        newTotal: newOrdering.length,
        probe: (i) async {
          probes++;
          return i < newOrdering.length ? newOrdering[i] : null;
        },
      ).then((r) {
        // مجسات لوغاريتمية لا جلب مكتبة: حذف واحد من 20 ألفًا
        // لا يتجاوز عشرات المجسات المفردة.
        expect(probes, lessThanOrEqualTo(64));
        return r;
      });
    }

    test('حذف واحد من وسط 20 ألفًا', () async {
      final old = ids(0, 20000);
      final neu = [...old]..removeAt(12345);
      expect(await splice(old, neu), neu);
    });

    test('حذوف متفرقة ومتجاورة', () async {
      final old = ids(0, 5000);
      final neu = [...old]
        ..removeAt(4000)
        ..removeAt(100)
        ..removeAt(101)
        ..removeAt(0);
      expect(await splice(old, neu), neu);
    });

    test('حذف خارج المحمل: القائمة كما هي', () async {
      final old = ids(0, 1000);
      final neu = ids(0, 19999);
      expect(await splice(old, neu, oldTotal: 20000), old);
    });

    test('حذف ذيل المحمل كله: تقليم للإجمالي الجديد', () async {
      final old = ids(0, 1000);
      final neu = ids(0, 990);
      expect(await splice(old, neu), neu);
    });

    test('حذف محلي سبق اللصق: لا حذف مزدوج', () async {
      // حذف داخل التطبيق أزال العنصر من القائمة وخفّض الإجمالي
      // المحفوظ قبل التحديث الصامت؛ الترتيب الجديد يطابق القائمة.
      final current = ids(0, 1000)..removeAt(500);
      expect(await splice(current, [...current], oldTotal: 1000), current);
    });
  });

  test('التحديث الصامت يمر بالتفاضلي والكامل يبقى احتياطًا', () {
    final load = File('lib/features/media/gallery_screen_load.dart')
        .readAsStringSync();
    expect(load, contains('_differentialRefresh'));
    expect(load, contains('galleryPlanRefresh'));
    expect(load, contains('gallerySpliceDeleted'));
    // الاحتياط القديم باقٍ لأي التباس: جلب النطاق المحمل كاملًا.
    expect(load, contains('getAssetListRange(start: 0, end: end)'));
  });
}
