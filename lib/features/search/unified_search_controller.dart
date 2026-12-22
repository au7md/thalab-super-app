// مُجمِّع البحث الشامل: يبني الفهرس مرة واحدة كسولًا ويجمع نتائج
// التصنيفات الأربعة في ترتيب واحد. مفيش واجهة هنا — الشاشة بتستخدمه.

import '../../core/unified_search.dart';
import '../../core/vault2_models.dart';
import '../../l10n/app_localizations.dart';
import '../more/more_registry.dart';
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

/// حد أعلى داخلي لجمع كل المطابقات قبل تطبيق حد العرض.
const int _allMatches = 200;

class UnifiedSearchController {
  final UnifiedSearchIndex _index = UnifiedSearchIndex();
  bool _loaded = false;

  /// زمن بناء الفهرس أول مرة بالمللي ثانية — قياس فعلي.
  int? buildMillis;

  bool get isLoaded => _loaded;

  /// بيبني فهرس الأذكار والملاحظات والأدوات مرة واحدة. الآيات
  /// مش داخلة هنا: ليها فهرسها المشترك (`QuranSearchIndex`) وبتتُسأل
  /// عند كل بحث.
  void ensureLoaded({
    required AppLocalizations l10n,
    required List<Vault2Item> vaultItems,
    required int nowMs,
    bool vaultHidden = false,
  }) {
    if (_loaded) return;
    final watch = Stopwatch()..start();
    _index
      ..addAll(adhkarSearchDocs())
      ..addAll(noteSearchDocs(vaultItems, nowMs: nowMs))
      ..addAll(
        toolSearchDocs(l10n, MoreRegistry.all, vaultHidden: vaultHidden),
      );
    buildMillis = watch.elapsedMilliseconds;
    _loaded = true;
  }

  /// مسح ملاحظات الخزنة من الفهرس عند قفلها: النص المفكوك لا
  /// يبقى قابلًا للبحث بعد القفل ولو الشاشة لسه مفتوحة.
  void wipeVaultNotes() =>
      _index.removeWhere((doc) => doc.kind == UnifiedSearchKind.note);

  /// مسح أداة الخزنة عند إخفائها من «المزيد» أثناء فتح الشاشة.
  void wipeVaultTool() => _index.removeWhere(
    (doc) => doc.kind == UnifiedSearchKind.tool && doc.id == 'vault',
  );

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

    // بنسأل الفهرس بلا حد عشان الإجماليات تبقى صح، والحد بيتطبق عند العرض.
    for (final hit in _index.search(
      query,
      perKind: _allMatches,
      maxTotal: 1000,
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
