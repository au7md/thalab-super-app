// تغذية بحث رفيق من مصادر رفيق الموجودة — بلا أي فهرس جديد
// وبلا أي نسخة تانية من منطق البحث.
//
// المصادر رفيق وحدها:
// - الآيات: `QuranSearchIndex` المشترك (نفس فهرس بحث المصحف) — مش
//   فهرس آيات تاني.
// - الأذكار: `AdhkarRepository` كما هي، بأبواب مركز الأذكار نفسها
//   (بما فيها الأسماء الحسنى) حتى تفتح النتيجة الذكر بعينه.
// - أقسام رفيق الحقيقية التسعة بعناوين بلاطاتها نفسها.
//
// لا ملاحظات (خزنة أو سريعة) ولا أدوات «المزيد» ولا إعدادات هنا:
// هذا بحث رفيق فقط، وما عداه له بحثه في مكانه.

import 'package:quran/quran.dart' as quran;

import '../../core/adhkar_data.dart';
import '../../core/arabic_text.dart';
import '../../core/unified_search.dart';
import '../../l10n/app_localizations.dart';
import '../rafiq/quran_search.dart';

/// كل الأذكار كمستندات بحث، بترتيب أبواب مركز الأذكار نفسه.
/// [l10n] لعنوان باب الأسماء الحسنى في كلمات البحث فقط؛ بدونه
/// يبقى الاسم ومعناه قابلين للبحث كما هما.
List<UnifiedSearchDoc> adhkarSearchDocs({AppLocalizations? l10n}) {
  final out = <UnifiedSearchDoc>[];
  // المعرّف مفتاح قسم الأذكار نفسه + موضع الذكر، حتى تفتح
  // النتيجة الذكر بعينه في قارئه لا باب الأذكار فقط.

  void addGroup(String group, List<DhikrItem> items) {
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

  addGroup('sabah', AdhkarRepository.morningAdhkar);
  addGroup('masaa', AdhkarRepository.eveningAdhkar);
  addGroup('istiqaz', AdhkarRepository.wakingUpAdhkar);
  addGroup('nawm', AdhkarRepository.sleepAdhkar);
  addGroup('salah', AdhkarRepository.afterPrayerAdhkar);
  // الأسماء الحسنى باب في مركز الأذكار (`asma`) بنفس ترتيب
  // `namesOfAllah`، فموضع النتيجة هو موضع الاسم في قارئه.
  for (var i = 0; i < AdhkarRepository.namesOfAllah.length; i++) {
    final name = AdhkarRepository.namesOfAllah[i];
    out.add(
      UnifiedSearchDoc(
        id: 'asma#$i',
        kind: UnifiedSearchKind.dhikr,
        title: name.name,
        body: '${name.name}\n${name.meaning}',
        keywords: l10n?.adhkarCatAsmaTitle ?? '',
      ),
    );
  }
  addGroup('ruqyah', AdhkarRepository.ruqyahAdhkar);
  addGroup('safar', AdhkarRepository.travelAdhkar);
  addGroup('manzil', AdhkarRepository.homeAdhkar);
  addGroup('taam', AdhkarRepository.foodAdhkar);
  addGroup('hamm', AdhkarRepository.distressAdhkar);
  addGroup('istighfar', AdhkarRepository.istighfarAdhkar);
  addGroup('qurani', AdhkarRepository.quranicDuas);
  return out;
}

/// بادئة معرّفات أقسام رفيق: الشاشة تفتح بها وجهة القسم، فلا
/// يتصادم معرّف قسم مع معرّف ذكر أو آية. ثابتة لا تتغير باللغة.
const String kRafiqDocPrefix = 'rafiq:';

/// أقسام رفيق الحقيقية التسعة: الستة (مصحف/أذكار/سبحة/قبلة/
/// تقويم/رمضان) والتلاوات و«رفيقي» و«صدقة جارية»، بعناوين
/// بلاطاتها نفسها في رفيق. لا نص معروض تحت العنوان: اسم القسم
/// يكفي، وكلمة «رفيق» في كلمات البحث وحدها حتى يجدها بحثها.
List<UnifiedSearchDoc> rafiqSectionSearchDocs(AppLocalizations l10n) {
  final section = l10n.onboardingFeatureRafiqTitle;
  UnifiedSearchDoc doc(String id, String title, String keywords) =>
      UnifiedSearchDoc(
        id: '$kRafiqDocPrefix$id',
        kind: UnifiedSearchKind.section,
        title: title,
        keywords: '$section $keywords',
      );
  return [
    doc('mushaf', l10n.rafiqHomeTileMushaf, l10n.rafiqSearchKeywordsMushaf),
    doc('adhkar', l10n.rafiqHomeTileAdhkar, l10n.rafiqSearchKeywordsAdhkar),
    doc('tasbih', l10n.rafiqHomeTileTasbeeh, l10n.rafiqSearchKeywordsTasbeeh),
    doc('qibla', l10n.rafiqHomeTileQibla, l10n.rafiqSearchKeywordsQibla),
    doc(
      'calendar',
      l10n.rafiqHomeTileCalendar,
      l10n.rafiqSearchKeywordsCalendar,
    ),
    doc('ramadan', l10n.ramadanTitle, l10n.rafiqSearchKeywordsRamadan),
    doc(
      'recitations',
      l10n.recitationsTitle,
      l10n.rafiqSearchKeywordsRecitations,
    ),
    doc(
      'radio',
      l10n.rafiqHomeQuranRadioTitle,
      l10n.rafiqSearchKeywordsRadio,
    ),
    doc('sadaqah', l10n.moreSadaqahTitle, l10n.rafiqSearchKeywordsSadaqah),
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
        // ١٠٠ للتامة، ٨٠ لكل الكلمات، ٦٠ للجزئية القوية،
        // ٤٠ لتتابع الحروف الضعيف — ترتيب فهرس المصحف.
        score: switch (hit.rank) {
          0 => 100,
          1 => 80,
          2 => 60,
          _ => 40,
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
