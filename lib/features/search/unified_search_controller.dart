// مُجمِّع بحث رفيق: يبني الفهرس مرة واحدة كسولًا ويجمع نتائج
// تصنيفات رفيق الثلاثة في ترتيب واحد. مفيش واجهة هنا — الشاشة
// بتستخدمه.

import '../../core/unified_search.dart';
import '../../l10n/app_localizations.dart';
import 'unified_search_feeds.dart';

/// نتيجة بحث واحدة مجمّعة بترتيب التصنيفات.
class UnifiedSearchResults {
  final List<UnifiedSearchHit> hits;

  /// عدد النتائج لكل تصنيف قبل تطبيق حد العرض — لعرض «شوف الكل».
  final Map<UnifiedSearchKind, int> totalsByKind;

  const UnifiedSearchResults(this.hits, this.totalsByKind);

  bool get isEmpty => hits.isEmpty;

  int totalOf(UnifiedSearchKind kind) => totalsByKind[kind] ?? 0;
}

class UnifiedSearchController {
  final UnifiedSearchIndex _index = UnifiedSearchIndex();
  bool _loaded = false;

  /// زمن بناء الفهرس أول مرة بالمللي ثانية — قياس فعلي.
  int? buildMillis;

  bool get isLoaded => _loaded;

  /// بيبني فهرس الأذكار وأقسام رفيق التسعة مرة واحدة. الآيات مش
  /// داخلة هنا: ليها فهرسها المشترك (`QuranSearchIndex`) وبتتُسأل
  /// عند كل بحث. لا ملاحظات ولا أدوات ولا إعدادات في هذا الفهرس.
  void ensureLoaded({required AppLocalizations l10n}) {
    if (_loaded) return;
    final watch = Stopwatch()..start();
    _index
      ..addAll(adhkarSearchDocs(l10n: l10n))
      ..addAll(rafiqSectionSearchDocs(l10n));
    buildMillis = watch.elapsedMilliseconds;
    _loaded = true;
  }

  /// بحث واحد: نتائج كل تصنيف في مكانه، وبحد [perKind] لكل تصنيف،
  /// أو بحد خاص لكل تصنيف في [limits] (لتوسيع تصنيف واحد بـ«شوف الكل»).
  UnifiedSearchResults search(
    String query, {
    int perKind = 3,
    Map<UnifiedSearchKind, int>? limits,
  }) {
    int limitFor(UnifiedSearchKind kind) => limits?[kind] ?? perKind;
    final byKind = <UnifiedSearchKind, List<UnifiedSearchHit>>{};
    var ayahTotal = 0;

    final ayahLimit = limitFor(UnifiedSearchKind.ayah);
    final ayahs = ayahSearch(query, limit: ayahLimit);
    if (ayahs.hits.isNotEmpty) {
      byKind[UnifiedSearchKind.ayah] = ayahs.hits;
      ayahTotal = ayahs.total;
    }

    // بنسأل الفهرس بلا سقف عددي (الحد الوحيد حجم الفهرس نفسه)
    // عشان الإجماليات تبقى هي العدد الفعلي لا رقمًا مقصوصًا عند
    // ٢٠٠، وحد العرض بيتطبق بعدها على النتائج المعروضة فقط.
    // الفهرس محلي محدود أصلًا (أذكار + أقسام رفيق)، فجمع
    // مطابقاته كلها في الذاكرة أرخص من كذب الإجمالي.
    for (final hit in _index.search(
      query,
      perKind: _index.length,
      maxTotal: _index.length,
    )) {
      byKind.putIfAbsent(hit.doc.kind, () => <UnifiedSearchHit>[]).add(hit);
    }

    final hits = <UnifiedSearchHit>[];
    final totals = <UnifiedSearchKind, int>{};
    if (ayahTotal > 0) totals[UnifiedSearchKind.ayah] = ayahTotal;
    for (final kind in UnifiedSearchKind.values) {
      final bucket = byKind[kind];
      if (bucket == null || bucket.isEmpty) continue;
      totals.putIfAbsent(kind, () => bucket.length);
      hits.addAll(bucket.take(limitFor(kind)));
    }
    return UnifiedSearchResults(hits, totals);
  }
}
