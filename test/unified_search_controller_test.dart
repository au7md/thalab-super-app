// مُجمِّع بحث رفيق: الترتيب، الحدود، والكسل — رفيق فقط.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/unified_search.dart';
import 'package:thalab_app/features/search/unified_search_controller.dart';
import 'package:thalab_app/features/search/unified_search_feeds.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('ar'));

  UnifiedSearchController loaded() =>
      UnifiedSearchController()..ensureLoaded(l10n: l10n);

  test('الفهرس بيتبني مرة واحدة بس', () {
    final controller = UnifiedSearchController();
    expect(controller.isLoaded, isFalse);
    controller.ensureLoaded(l10n: l10n);
    expect(controller.isLoaded, isTrue);
    final first = controller.buildMillis;
    controller.ensureLoaded(l10n: l10n);
    expect(controller.buildMillis, first);
  });

  test('تبديل اللغة يعيد بناء الفهرس بعناوينها بلا تضاعف', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final controller = loaded();
    expect(controller.loadedLocaleName, 'ar');
    String qiblaTitle(String query) => controller
        .search(query, perKind: 10)
        .hits
        .firstWhere(
          (h) =>
              h.doc.kind == UnifiedSearchKind.section &&
              h.doc.id == '${kRafiqDocPrefix}qibla',
        )
        .doc
        .title;
    expect(qiblaTitle('القبلة'), l10n.rafiqHomeTileQibla);

    controller.ensureLoaded(l10n: en);
    expect(controller.loadedLocaleName, 'en');
    expect(qiblaTitle('Qibla'), en.rafiqHomeTileQibla);
    // قسم واحد لا نسختان (عربية + إنجليزية) بعد إعادة البناء.
    final sections = controller
        .search('qibla', perKind: 100)
        .hits
        .where(
          (h) =>
              h.doc.kind == UnifiedSearchKind.section &&
              h.doc.id == '${kRafiqDocPrefix}qibla',
        );
    expect(sections, hasLength(1));

    // والرجوع للعربية يعيد العناوين العربية.
    controller.ensureLoaded(l10n: l10n);
    expect(controller.loadedLocaleName, 'ar');
    expect(qiblaTitle('القبلة'), l10n.rafiqHomeTileQibla);
  });

  test('الآيات بتظهر من فهرس المصحف المشترك', () {
    final results = loaded().search('الرحمن');
    expect(
      results.hits.any((h) => h.doc.kind == UnifiedSearchKind.ayah),
      isTrue,
    );
  });

  test('الأذكار وأقسام رفيق في الفهرس', () {
    final controller = loaded();
    final dhikr = controller.search('الكريم');
    expect(
      dhikr.hits.any((h) => h.doc.kind == UnifiedSearchKind.dhikr),
      isTrue,
    );
    final section = controller.search('القبلة');
    expect(
      section.hits.any(
        (h) =>
            h.doc.kind == UnifiedSearchKind.section &&
            h.doc.id == '${kRafiqDocPrefix}qibla',
      ),
      isTrue,
    );
  });

  test('لا ملاحظات ولا أدوات ولا إعدادات في النتائج', () {
    final controller = loaded();
    // كلمات من خارج رفيق: لا قسم يطابقها، ولا تصنيف رابع أصلًا.
    for (final query in ['الإعدادات', 'ملاحظات سريعة', 'الخزنة', 'المزيد']) {
      final results = controller.search(query, perKind: 10);
      expect(
        results.hits.where((h) => h.doc.kind == UnifiedSearchKind.section),
        isEmpty,
        reason: query,
      );
      expect(
        results.hits.every(
          (h) => UnifiedSearchKind.values.contains(h.doc.kind),
        ),
        isTrue,
        reason: query,
      );
    }
    expect(UnifiedSearchKind.values, [
      UnifiedSearchKind.ayah,
      UnifiedSearchKind.dhikr,
      UnifiedSearchKind.section,
    ]);
  });

  test('الحد لكل تصنيف بيتحترم والإجمالي فعلي', () {
    final controller = loaded();
    final one = controller.search('الله', perKind: 1);
    expect(
      one.hits.where((h) => h.doc.kind == UnifiedSearchKind.dhikr).length,
      1,
    );
    expect(one.totalOf(UnifiedSearchKind.dhikr), greaterThan(3));
    final expanded = controller.search(
      'الله',
      limits: {UnifiedSearchKind.dhikr: 100000},
    );
    expect(
      expanded.hits.where((h) => h.doc.kind == UnifiedSearchKind.dhikr).length,
      expanded.totalOf(UnifiedSearchKind.dhikr),
    );
  });

  test('استعلام فاضي مابيرجّعش حاجة', () {
    expect(loaded().search('').isEmpty, isTrue);
  });

  test('ترتيب التصنيفات ثابت: آية ثم ذكر ثم قسم رفيق', () {
    final kinds = loaded()
        .search('الأذكار', perKind: 3)
        .hits
        .map((h) => h.doc.kind)
        .toList();
    final order = <UnifiedSearchKind>[];
    for (final kind in kinds) {
      if (order.isEmpty || order.last != kind) order.add(kind);
    }
    final expected = [
      for (final kind in UnifiedSearchKind.values)
        if (order.contains(kind)) kind,
    ];
    expect(order, expected);
    expect(order, contains(UnifiedSearchKind.section));
  });
}
