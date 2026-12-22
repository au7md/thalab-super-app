// تغذية البحث الشامل من مصادر التطبيق الموجودة — بلا أي فهرس جديد
// وبلا أي نسخة تانية من منطق البحث.
//
// المصادر:
// - الآيات: `QuranSearchIndex` المشترك (نفس فهرس بحث المصحف) — مش
//   فهرس آيات تاني.
// - الملاحظات: `vaultSearchFields` بقواعده نفسها؛ والبحث الشامل
//   بيدخل **الملاحظات بس** — لا حسابات ولا كبسولات ولا صور — عشان
//   البحث ما يبقاش وسيلة لقراءة حاجة مقفولة.
// - الأذكار: `AdhkarRepository` كما هي.
// - الأدوات والأقسام: `MoreTool` بعناوينه المترجمة.
//
// الشاشة هي اللي بتنادي الدوال دي عند أول فتح وتبني الفهرس.

import 'package:quran/quran.dart' as quran;

import '../../core/adhkar_data.dart';
import '../../core/arabic_text.dart';
import '../../core/unified_search.dart';
import '../../core/vault2_models.dart';
import '../../core/vault2_search.dart';
import '../../l10n/app_localizations.dart';
import '../more/more_registry.dart';
import '../rafiq/quran_search.dart';

/// سقف نص الملاحظة المخزَّن كمقتطف. الأذكار لا تُقصّ: فهرسة نص
/// الذكر كاملًا شرط حتى تُوجد كلمة في آخره، والمقتطف المعروض
/// مقصوص أصلًا في نواة البحث (`kUnifiedSnippetLength`).
const int kSearchDocBodyCap = 400;

String _clip(String text) {
  final trimmed = text.trim();
  if (trimmed.length <= kSearchDocBodyCap) return trimmed;
  return '${trimmed.substring(0, kSearchDocBodyCap)}…';
}

/// كل الأذكار كمستندات بحث، بترتيب أبوابها.
List<UnifiedSearchDoc> adhkarSearchDocs() {
  final out = <UnifiedSearchDoc>[];
  var groupIndex = 0;

  void addGroup(List<DhikrItem> items) {
    final group = 'g${groupIndex++}';
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      out.add(
        UnifiedSearchDoc(
          id: '$group#$i',
          kind: UnifiedSearchKind.dhikr,
          title: item.subChapter.isEmpty ? item.category : item.subChapter,
          body: item.text.trim(),
          keywords: '${item.category} ${item.reference} ${item.source}',
        ),
      );
    }
  }

  addGroup(AdhkarRepository.morningAdhkar);
  addGroup(AdhkarRepository.eveningAdhkar);
  addGroup(AdhkarRepository.afterPrayerAdhkar);
  addGroup(AdhkarRepository.sleepAdhkar);
  addGroup(AdhkarRepository.wakingUpAdhkar);
  addGroup(AdhkarRepository.ruqyahAdhkar);
  addGroup(AdhkarRepository.travelAdhkar);
  addGroup(AdhkarRepository.homeAdhkar);
  addGroup(AdhkarRepository.foodAdhkar);
  addGroup(AdhkarRepository.distressAdhkar);
  addGroup(AdhkarRepository.istighfarAdhkar);
  addGroup(AdhkarRepository.quranicDuas);
  return out;
}

/// الملاحظات فقط. الحسابات والكبسولات والصور مش داخلة البحث الشامل،
/// وكلمة السر مش بتظهر هنا بأي حال.
List<UnifiedSearchDoc> noteSearchDocs(
  List<Vault2Item> items, {
  required int nowMs,
}) {
  final out = <UnifiedSearchDoc>[];
  for (final item in items) {
    if (item.kind != Vault2Kind.note) continue;
    out.add(
      UnifiedSearchDoc(
        id: item.id,
        kind: UnifiedSearchKind.note,
        title: item.name,
        body: _clip(item.text),
        // نفس حقول البحث المعتمدة في الجيب (النص + الوسم بلغتين).
        keywords: vaultSearchFields(item, nowMs: nowMs).join(' '),
      ),
    );
  }
  return out;
}

/// الأدوات والأقسام بعناوينها المترجمة. الخزنة المخفية من
/// «المزيد» (`VaultVisibility`) لا تظهر هنا كمان: الإخفاء اختيار
/// إخفاء وجودها، والبحث الشامل لا يكشفه من باب خلفي.
List<UnifiedSearchDoc> toolSearchDocs(
  AppLocalizations l10n,
  Iterable<MoreTool> tools, {
  bool vaultHidden = false,
}) {
  return [
    for (final tool in tools)
      if (!(vaultHidden && tool.id == 'vault'))
        UnifiedSearchDoc(
          id: tool.id,
          kind: UnifiedSearchKind.tool,
          title: tool.titleFor(l10n),
          body: tool.subtitleFor(l10n),
        ),
  ];
}

/// نتائج الآيات من فهرس المصحف المشترك، مع إجمالي المطابقات
/// (لعرض «شوف الكل»).
///
/// العنوان «اسم السورة • رقم الآية» بلا كلمة عربية مكتوبة في الكود؛
/// والترتيب من `QuranSearchIndex` نفسه (٠ تامة، ٢ جزئية).
({List<UnifiedSearchHit> hits, int total}) ayahSearch(
  String query, {
  int limit = 3,
}) {
  if (query.trim().isEmpty) {
    return (hits: const <UnifiedSearchHit>[], total: 0);
  }
  final result = QuranSearchIndex.ensureLoaded().search(query, cap: limit);
  final out = <UnifiedSearchHit>[];
  for (final hit in result.hits) {
    if (out.length >= limit) break;
    final highlights = hit.snippetHighlights;
    out.add(
      UnifiedSearchHit(
        doc: UnifiedSearchDoc(
          id: '${hit.surah}:${hit.verse}',
          kind: UnifiedSearchKind.ayah,
          title:
              '${quran.getSurahNameArabic(hit.surah)} • '
              '${easternDigits('${hit.verse}')}',
          body: hit.verseText,
        ),
        // ١٠٠ للتامة، ٨٠ لكل الكلمات، ٦٠ للجزئية — ترتيب فهرس المصحف.
        score: switch (hit.rank) {
          0 => 100,
          1 => 80,
          _ => 60,
        },
        snippet: hit.snippet,
        snippetMatch: highlights.isEmpty
            ? null
            : UnifiedMatchRange(highlights.first.$1, highlights.first.$2),
      ),
    );
  }
  return (hits: out, total: result.total);
}

/// الآيات وحدها بلا الإجمالي.
List<UnifiedSearchHit> ayahSearchHits(String query, {int limit = 3}) =>
    ayahSearch(query, limit: limit).hits;
