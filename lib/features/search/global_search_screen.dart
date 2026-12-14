// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../widgets/v6_entrance.dart';
import 'package:quran/quran.dart' as quran;

import '../../core/arabic_text.dart';
import '../../core/design_tokens.dart';
import '../../core/fox_mascot.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../more/more_hub_widgets.dart';
import '../more/more_registry.dart';
import '../rafiq/adhkar_hub_screen.dart';
import '../rafiq/adhkar_reader_screen.dart';
import '../rafiq/quran_screen.dart';

/// مدخل البحث الشامل الدائري لأي قسم (حاليًا رأس «رفيق» بجانب زر
/// الإشعارات، بنفس حجمه ولونه وحركته). افتراضيًا يفتح [GlobalSearchScreen]
/// على ملّاح السياق الحالي؛ و[onPressed] تتيح للقسم المضيف تمرير فتحه
/// الخاص (مثل تحديث ودجات رفيق عند الرجوع من نتيجة بحث).
/// نتائج البحث نفسها روابط عميقة تدفع شاشاتها على الملّاح الحالي،
/// فتعمل من أي قسم بلا اعتماد على سياق «المزيد».
class GlobalSearchEntryButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const GlobalSearchEntryButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).globalSearchTooltip;
    return Tooltip(
      message: label,
      child: PressableScale(
        semanticLabel: label,
        onTap: onPressed ??
            () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const GlobalSearchScreen(),
                  ),
                ),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: RafiqV6.purple.withValues(alpha: 0.13),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.search_rounded,
            color: RafiqV6.purple,
            size: ThalabIconSize.md,
          ),
        ),
      ),
    );
  }
}

/// بحث شامل واحد لكل التطبيق: أدوات ووحدات «المزيد»، أقسام الأذكار
/// وأذكارها، وسور القرآن — بنتائج مجمّعة وبحث عربي متسامح مع التشكيل.
/// بحث نص الآيات نفسه موجود داخل شاشة القرآن (فهرس isolate) ويبقى هناك.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    // نجوم المفضلة تعكس المحفوظ حتى لو فُتح البحث من رفيق قبل «المزيد».
    ThalabHubService.instance.init().then((_) {
      if (mounted) setState(() {});
    });
  }

  // أدوات السجل تُبحث بالعربية والإنجليزية معًا مهما كانت لغة
  // الواجهة (MoreTool.matches). عناوين أقسام الأذكار تُبحث باللغتين
  // أيضًا؛ نصوص الأذكار نفسها محتوى ديني يبقى بالعربية.
  List<MoreTool> get _tools =>
      MoreRegistry.all.where((t) => t.matches(_query)).toList();

  List<AdhkarCategory> _adhkarCats(AppLocalizations l10n) => adhkarCategories(
          l10n: l10n)
      .where((c) =>
          arabicContains(
              c.titleFor(lookupAppLocalizations(const Locale('ar'))), _query) ||
          arabicContains(
              c.titleFor(lookupAppLocalizations(const Locale('en'))), _query) ||
          c.items.any((i) =>
              arabicContains(i.text, _query) ||
              arabicContains(i.subChapter, _query)))
      .toList();

  List<int> get _surahs => [
        for (var s = 1; s <= 114; s++)
          if (arabicContains(quran.getSurahNameArabic(s), _query) ||
              arabicContains(quran.getSurahNameEnglish(s), _query))
            s,
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final q = _query.trim();
    final tools = q.isEmpty ? <MoreTool>[] : _tools;
    final cats = q.isEmpty ? <AdhkarCategory>[] : _adhkarCats(l10n);
    final surahs = q.isEmpty ? <int>[] : _surahs;
    final empty =
        q.isNotEmpty && tools.isEmpty && cats.isEmpty && surahs.isEmpty;

    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(
        title: Text(l10n.globalSearchTitle,
            style: const TextStyle(fontWeight: FontWeight.w900)),
        centerTitle: true,
      ),
      body: V6Entrance(
          child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ThalabSpacing.xxxl,
                ThalabSpacing.md, ThalabSpacing.xxxl, ThalabSpacing.md),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: l10n.globalSearchHint,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: q.isEmpty
                ? FoxEmptyState(
                    mood: FoxMood.studying,
                    title: l10n.globalSearchEmptyTitle,
                    subtitle: l10n.globalSearchEmptySubtitle,
                  )
                : empty
                    ? FoxEmptyState(
                        mood: FoxMood.sleepy,
                        title: l10n.globalSearchNoResultsTitle,
                        subtitle: l10n.globalSearchNoResultsSubtitle,
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(
                            ThalabSpacing.xxxl, 0, ThalabSpacing.xxxl, 32),
                        children: [
                          if (surahs.isNotEmpty) ...[
                            _header(l10n.globalSearchSurahsHeader,
                                Icons.menu_book_rounded),
                            for (final s in surahs.take(12))
                              _tile(
                                icon: Icons.auto_stories_rounded,
                                color: RafiqV6.purple,
                                title: l10n.globalSearchSurahTitle(isEnglish
                                    ? quran.getSurahNameEnglish(s)
                                    : quran.getSurahNameArabic(s)),
                                subtitle: l10n.globalSearchSurahSubtitle(
                                    quran.getVerseCount(s),
                                    quran.getSurahPages(s).first),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => QuranPageReaderScreen(
                                      initialPage: quran.getSurahPages(s).first,
                                      onDownloadAllRequested: () {},
                                    ),
                                  ),
                                ),
                              ),
                          ],
                          if (cats.isNotEmpty) ...[
                            _header(l10n.globalSearchAdhkarHeader,
                                Icons.favorite_rounded),
                            for (final c in cats)
                              _tile(
                                icon: c.icon,
                                color: c.color,
                                title: c.titleFor(l10n),
                                subtitle: l10n
                                    .globalSearchAdhkarCount(c.items.length),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AdhkarReaderScreen(
                                      title: c.titleFor(l10n),
                                      categoryKey: c.key,
                                      items: c.items,
                                      accent: c.color,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                          if (tools.isNotEmpty) ...[
                            _header(l10n.globalSearchToolsHeader,
                                Icons.handyman_rounded),
                            for (final t in tools)
                              _tile(
                                icon: t.icon,
                                color: t.color,
                                title: t.titleFor(l10n),
                                subtitle: t.subtitleFor(l10n),
                                // الفتح من البحث استعمال حقيقي: يدخل
                                // «استخدمتها مؤخرًا» مثل الفتح من «المزيد».
                                onTap: () {
                                  ThalabHubService.instance
                                      .registerToolUse(t.id);
                                  t.open(context);
                                },
                                trailing: MoreFavoriteStarButton(
                                  tool: t,
                                  isFavorite: ThalabHubService.instance
                                      .isFavoriteTool(t.id),
                                  onPressed: () async {
                                    await ThalabHubService.instance
                                        .toggleFavoriteTool(t.id);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                          ],
                        ],
                      ),
          ),
        ],
      )),
    );
  }

  Widget _header(String title, IconData icon) {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(0, ThalabSpacing.xxxl, 0, ThalabSpacing.md),
      child: Row(
        children: [
          Icon(icon,
              size: 18,
              color: ThemeController.instance.accent.value.primaryIconOnSurface(
                  Theme.of(context).brightness == Brightness.dark)),
          const SizedBox(width: ThalabSpacing.md),
          Text(title,
              style: const TextStyle(
                  fontSize: ThalabType.bodyLg, fontWeight: ThalabType.heavy)),
        ],
      ),
    );
  }

  Widget _tile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: ThalabSpacing.md),
      child: PressableScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(ThalabSpacing.xl),
          decoration: BoxDecoration(
            color:
                isDark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface,
            borderRadius: ThalabRadius.lgAll,
            border: Border.all(
                color:
                    isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(ThalabSpacing.lg),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon,
                    color: thalabColorOnSurface(color, isDark, 3.2), size: 20),
              ),
              const SizedBox(width: ThalabSpacing.xl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: ThalabType.bold,
                            fontSize: ThalabType.bodyLg)),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: ThalabType.bodySm,
                            color: thalabMuted(context))),
                  ],
                ),
              ),
              if (trailing != null) trailing,
              Icon(Icons.arrow_back_ios_new_rounded,
                  size: 15, color: thalabMuted(context)),
            ],
          ),
        ),
      ),
    );
  }
}
