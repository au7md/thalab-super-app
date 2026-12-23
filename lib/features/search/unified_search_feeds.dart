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
// - الأدوات والأقسام: `MoreTool` بعناوينه المترجمة، وأقسام رفيق
//   الستة + «رفيقي»، وإدخالات خريطة الإعدادات (`kSettingsMap`)
//   نفسها بكلمات بحثها — لا سجل إعدادات ثانٍ يتناقض معها.
// - الملاحظات السريعة: محتوى مستخدم محلي غير مشفّر (ليست خزنة)،
//   فتدخل بنصها؛ ملاحظات الخزنة وحدها مشروطة بفتح الجيب.
//
// الشاشة هي اللي بتنادي الدوال دي عند أول فتح وتبني الفهرس.

import 'package:quran/quran.dart' as quran;

import '../../core/adhkar_data.dart';
import '../../core/arabic_text.dart';
import '../../core/settings_map.dart';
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
  addGroup('salah', AdhkarRepository.afterPrayerAdhkar);
  addGroup('nawm', AdhkarRepository.sleepAdhkar);
  addGroup('istiqaz', AdhkarRepository.wakingUpAdhkar);
  addGroup('ruqyah', AdhkarRepository.ruqyahAdhkar);
  addGroup('safar', AdhkarRepository.travelAdhkar);
  addGroup('manzil', AdhkarRepository.homeAdhkar);
  addGroup('taam', AdhkarRepository.foodAdhkar);
  addGroup('hamm', AdhkarRepository.distressAdhkar);
  addGroup('istighfar', AdhkarRepository.istighfarAdhkar);
  addGroup('qurani', AdhkarRepository.quranicDuas);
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

/// بادئات معرّفات المستندات غير الأدوات: الشاشة تفتح بها وجهتها،
/// فلا يتصادم معرّف قسم/إعداد/ملاحظة سريعة مع معرّف أداة أو ملاحظة
/// خزنة. ثابتة لا تتغير بتغير اللغة.
const String kRafiqDocPrefix = 'rafiq:';
const String kSettingsDocPrefix = 'settings:';
const String kQuickNoteDocPrefix = 'quick:';

/// أقسام رفيق الستة + «رفيقي» بعناوين بلاطاتها نفسها في رفيق،
/// تحت تصنيف «الأدوات والأقسام». النص المعروض «رفيق» كمسار،
/// والكلمات الإنجليزية بدائل بحث لا تظهر.
List<UnifiedSearchDoc> rafiqSectionSearchDocs(AppLocalizations l10n) {
  final section = l10n.onboardingFeatureRafiqTitle;
  UnifiedSearchDoc doc(String id, String title, String keywords) =>
      UnifiedSearchDoc(
        id: '$kRafiqDocPrefix$id',
        kind: UnifiedSearchKind.tool,
        title: title,
        body: section,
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
    doc('rafiqi', l10n.rafiqHomeTileRafiqi, l10n.rafiqSearchKeywordsRafiqi),
    doc('sadaqah', l10n.moreSadaqahTitle, l10n.rafiqSearchKeywordsSadaqah),
    doc(
      'recitations',
      l10n.recitationsTitle,
      l10n.rafiqSearchKeywordsRecitations,
    ),
  ];
}

/// إدخالات الإعدادات من خريطتها المعتمدة (`kSettingsMap`) بعناوينها
/// وأوصافها المترجمة وكلمات بحثها العربية/الإنجليزية كما هي.
///
/// استثناءان مقصودان:
/// - `backup` له أداة «المزيد» أصلًا؛ إدخاله ثانية يكرر النتيجة.
/// - إدخالا الخزنة (`vault_secure`/`vault_hidden`) يسقطان حين
///   الخزنة مخفية من «المزيد»، كأداتها تمامًا: الإخفاء إخفاء وجود.
List<UnifiedSearchDoc> settingsSearchDocs(
  AppLocalizations l10n, {
  bool vaultHidden = false,
}) {
  (String, String) textOf(SettingsEntry e) => switch (e.id) {
    'theme_mode' => (l10n.settingsThemeModeTitle, l10n.settingsThemeModeSub),
    'accent_color' => (l10n.settingsAccentTitle, l10n.settingsAccentSub),
    'app_font' => (l10n.settingsFontTitle, l10n.settingsFontSub),
    'language' => (l10n.settingsLanguageTitle, l10n.settingsLanguageSub),
    'all_notifications' => (
      l10n.settingsAllNotifications,
      l10n.settingsAllNotificationsSub,
    ),
    'follow_ringer' => (
      l10n.settingsFollowRinger,
      l10n.settingsFollowRingerSub,
    ),
    'notifications_center' => (
      l10n.settingsNotificationsCenter,
      l10n.settingsNotificationsCenterSub,
    ),
    'vault_secure' => (l10n.settingsVaultSecure, l10n.settingsVaultSecureSub),
    'vault_hidden' => (l10n.settingsVaultHidden, l10n.settingsVaultHiddenSub),
    'haptics' => (l10n.settingsHaptics, l10n.settingsHapticsSub),
    'update_check' => (l10n.settingsUpdateCheck, l10n.settingsUpdateCheckSub),
    'licenses' => (l10n.settingsLicensesTitle, l10n.settingsLicensesSub),
    'error_log' => (l10n.settingsErrorLogTitle, l10n.settingsErrorLogSub),
    'report_problem' => (l10n.settingsReportTitle, l10n.settingsReportSub),
    'about_developer' => (
      l10n.settingsAboutDeveloperTitle,
      l10n.settingsAboutDeveloperSub,
    ),
    'sources_rights' => (
      l10n.settingsSourcesRightsTitle,
      l10n.settingsSourcesRightsSub,
    ),
    _ => (e.id, ''),
  };
  return [
    for (final entry in kSettingsMap)
      if (entry.id != 'backup' &&
          !(vaultHidden &&
              (entry.id == 'vault_secure' || entry.id == 'vault_hidden')))
        UnifiedSearchDoc(
          id: '$kSettingsDocPrefix${entry.id}',
          kind: UnifiedSearchKind.tool,
          title: textOf(entry).$1,
          body: textOf(entry).$2,
          keywords:
              '${l10n.commonSettings} ${l10n.settingsTitle} '
              '${entry.keywords.join(' ')}',
        ),
  ];
}

/// الملاحظات السريعة («المزيد») كمستندات ملاحظات: عنوانها أول سطر
/// غير فارغ مقصوصًا، ونصها مقصوص كملاحظات الخزنة. تُمرَّر كسجلات
/// (معرّف/نص) حتى لا تستورد التغذية شاشة الملاحظات نفسها؛ الشاشة
/// تفكّها من تخزينها المعتمد وتمررها. فارغة النص تسقط.
List<UnifiedSearchDoc> quickNoteSearchDocs(
  AppLocalizations l10n,
  Iterable<({String id, String text})> notes,
) {
  final out = <UnifiedSearchDoc>[];
  for (final note in notes) {
    final text = note.text.trim();
    if (text.isEmpty) continue;
    var title = text.split('\n').first.trim();
    if (title.length > 60) title = '${title.substring(0, 60)}…';
    out.add(
      UnifiedSearchDoc(
        id: '$kQuickNoteDocPrefix${note.id}',
        kind: UnifiedSearchKind.note,
        title: title,
        body: _clip(text),
        keywords: l10n.moreNotesTitle,
      ),
    );
  }
  return out;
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
