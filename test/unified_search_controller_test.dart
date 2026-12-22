// مُجمِّع البحث الشامل: الترتيب، الحدود، والكسل.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/unified_search.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/features/search/unified_search_controller.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

Vault2Item note(String id, String name, String text) => Vault2Item(
  id: id,
  kind: Vault2Kind.note,
  name: name,
  mime: '',
  size: 0,
  addedAtMs: 0,
  text: text,
  tag: 'note',
  pinned: false,
  openAtMs: 0,
  secretUser: '',
  secretPass: '',
);

void main() {
  final l10n = lookupAppLocalizations(const Locale('ar'));

  test('الفهرس بيتبني مرة واحدة بس', () {
    final controller = UnifiedSearchController();
    expect(controller.isLoaded, isFalse);
    controller.ensureLoaded(l10n: l10n, vaultItems: const [], nowMs: 0);
    expect(controller.isLoaded, isTrue);
    final first = controller.buildMillis;
    controller.ensureLoaded(
      l10n: l10n,
      vaultItems: [note('n1', 'مشتريات', 'لبن')],
      nowMs: 0,
    );
    expect(controller.buildMillis, first);
  });

  test('البحث بيرجّع الملاحظة والتصنيف بتاعها', () {
    final controller = UnifiedSearchController()
      ..ensureLoaded(
        l10n: l10n,
        vaultItems: [note('n1', 'قائمة المشتريات', 'لبن وخبز')],
        nowMs: 0,
      );
    final results = controller.search('لبن');
    expect(results.isEmpty, isFalse);
    expect(
      results.hits.any((h) => h.doc.kind == UnifiedSearchKind.note),
      isTrue,
    );
    expect(results.totalOf(UnifiedSearchKind.note), greaterThan(0));
  });

  test('الآيات بتظهر من فهرس المصحف المشترك', () {
    final controller = UnifiedSearchController()
      ..ensureLoaded(l10n: l10n, vaultItems: const [], nowMs: 0);
    final results = controller.search('الرحمن');
    expect(
      results.hits.any((h) => h.doc.kind == UnifiedSearchKind.ayah),
      isTrue,
    );
  });

  test('الحد لكل تصنيف بيتحترم', () {
    final controller = UnifiedSearchController()
      ..ensureLoaded(
        l10n: l10n,
        vaultItems: [
          note('n1', 'مشتريات', 'لبن وخبز'),
          note('n2', 'طلبات', 'لبن وزبادي'),
          note('n3', 'سوق', 'لبن صغير'),
        ],
        nowMs: 0,
      );
    final one = controller.search('لبن', perKind: 1);
    expect(
      one.hits.where((h) => h.doc.kind == UnifiedSearchKind.note).length,
      1,
    );
    expect(one.totalOf(UnifiedSearchKind.note), 3);
  });

  test('استعلام فاضي مابيرجّعش حاجة', () {
    final controller = UnifiedSearchController()
      ..ensureLoaded(l10n: l10n, vaultItems: const [], nowMs: 0);
    expect(controller.search('').isEmpty, isTrue);
  });

  test('ترتيب التصنيفات ثابت: آية ثم ذكر ثم ملاحظة ثم أداة', () {
    final controller = UnifiedSearchController()
      ..ensureLoaded(
        l10n: l10n,
        vaultItems: [note('n1', 'رحمة الله', 'رحمة')],
        nowMs: 0,
      );
    final kinds = controller
        .search('رحمة', perKind: 3)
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
  });
}
