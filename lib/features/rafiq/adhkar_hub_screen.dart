// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_data.dart';
import '../../core/adhkar_progress.dart';
import '../../core/design/thalab_design.dart';
import '../../core/motion.dart';
import '../../core/locale_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../core/ui_kit.dart';
import 'adhkar_reader_screen.dart';
import 'dua_journal_screen.dart';

/// قسم أذكار من الهب: المفتاح للحفظ، والأيقونة، واللون، والأذكار
/// نفسها. العنوان والوصف من ARB عبر [titleFor]/[subtitleFor]
/// (عناوين أقسام عرض تُترجم؛ نصوص الأذكار نفسها تبقى عربية).
class AdhkarCategory {
  final String key;
  final IconData icon;
  final Color color;
  final List<DhikrItem> items;

  const AdhkarCategory({
    required this.key,
    required this.icon,
    required this.color,
    required this.items,
  });

  String titleFor(AppLocalizations l10n) => switch (key) {
        'sabah' => l10n.adhkarCatSabahTitle,
        'masaa' => l10n.adhkarCatMasaaTitle,
        'istiqaz' => l10n.adhkarCatIstiqazTitle,
        'nawm' => l10n.adhkarCatNawmTitle,
        'salah' => l10n.adhkarCatSalahTitle,
        'asma' => l10n.adhkarCatAsmaTitle,
        'hisn' => l10n.rafiqHomeTileHisn,
        'ruqyah' => l10n.adhkarCatRuqyahTitle,
        _ => l10n.adhkarCatFavoritesTitle,
      };

  String subtitleFor(AppLocalizations l10n) => switch (key) {
        'sabah' => l10n.adhkarCatSabahSubtitle,
        'masaa' => l10n.adhkarCatMasaaSubtitle,
        'istiqaz' => l10n.adhkarCatIstiqazSubtitle,
        'nawm' => l10n.adhkarCatNawmSubtitle,
        'salah' => l10n.adhkarCatSalahSubtitle,
        'asma' => l10n.adhkarCatAsmaSubtitle,
        'hisn' => l10n.rafiqHomeHisnSubtitle,
        'ruqyah' => l10n.adhkarCatRuqyahSubtitle,
        _ => l10n.adhkarCatFavoritesSubtitle,
      };
}

/// أذكار المفضلة المحفوظة، بترتيب الشاشة القديمة نفسه (صباح، مساء،
/// بعد الصلاة، نوم، استيقاظ، مختارات الحصن، رقية) وبمفتاحها نفسه
/// `adhkar_favorites` (hashCode النص) — فلا تضيع مفضلة عند التوحيد.
List<DhikrItem> favoriteAdhkarItems(Set<String> favoriteKeys) {
  final combined = <DhikrItem>[
    ...AdhkarRepository.morningAdhkar,
    ...AdhkarRepository.eveningAdhkar,
    ...AdhkarRepository.afterPrayerAdhkar,
    ...AdhkarRepository.sleepAdhkar,
    ...AdhkarRepository.wakingUpAdhkar,
    ...AdhkarRepository.hisnAlMuslimAdhkar,
    ...AdhkarRepository.ruqyahAdhkar,
  ];
  return combined
      .where((d) => favoriteKeys.contains(d.text.hashCode.toString()))
      .toList();
}

/// كل الأقسام. الأسماء الحسنى بتتحوّل لنفس شكل الذكر عشان تتقري بنفس الشاشة.
/// قسم المفضلة يُضاف فقط عند تمرير [favoriteItems] (مركز الأذكار) حتى لا
/// يظهر مكررًا في البحث الشامل بجانب أقسامه الأصلية.
List<AdhkarCategory> adhkarCategories(
    {List<DhikrItem>? favoriteItems, AppLocalizations? l10n}) {
  // مرجع «الاسم N» وتصنيف الأسماء الحسنى إطار واجهة حول محتوى
  // ديني يبقى عربيًا؛ بلا l10n صريح نأخذ لغة الواجهة الحالية.
  final strings =
      l10n ?? lookupAppLocalizations(LocaleController.instance.locale.value);
  final names = AdhkarRepository.namesOfAllah
      .map((a) => DhikrItem(
            text: '${a.name}\n${a.meaning}',
            reference: strings.adhkarNameReference(a.number),
            count: 1,
            category: strings.adhkarCatAsmaTitle,
            sourceStatus: DhikrSourceStatus.notApplicable,
          ))
      .toList();
  return [
    AdhkarCategory(
      key: 'sabah',
      icon: Icons.wb_sunny_rounded,
      color: const Color(0xFFD97706),
      items: AdhkarRepository.morningAdhkar,
    ),
    AdhkarCategory(
      key: 'masaa',
      icon: Icons.nights_stay_rounded,
      color: const Color(0xFF9A3412),
      items: AdhkarRepository.eveningAdhkar,
    ),
    AdhkarCategory(
      key: 'istiqaz',
      icon: Icons.wb_twilight_rounded,
      color: const Color(0xFFE8793A),
      items: AdhkarRepository.wakingUpAdhkar,
    ),
    AdhkarCategory(
      key: 'nawm',
      icon: Icons.bedtime_rounded,
      color: const Color(0xFF78836A),
      items: AdhkarRepository.sleepAdhkar,
    ),
    AdhkarCategory(
      key: 'salah',
      icon: Icons.self_improvement_rounded,
      color: const Color(0xFF78836A),
      items: AdhkarRepository.afterPrayerAdhkar,
    ),
    AdhkarCategory(
      key: 'asma',
      icon: Icons.auto_awesome_rounded,
      color: const Color(0xFFC65B3C),
      items: names,
    ),
    AdhkarCategory(
      key: 'hisn',
      icon: Icons.shield_rounded,
      color: const Color(0xFFB45309),
      items: AdhkarRepository.hisnAlMuslimAdhkar,
    ),
    AdhkarCategory(
      key: 'ruqyah',
      icon: Icons.menu_book_rounded,
      color: const Color(0xFF5F6B52),
      items: AdhkarRepository.ruqyahAdhkar,
    ),
    if (favoriteItems != null)
      AdhkarCategory(
        key: 'favorites',
        icon: Icons.favorite_rounded,
        color: const Color(0xFFB83A18),
        items: favoriteItems,
      ),
  ];
}

/// مركز الأذكار الموحّد: المدخل الوحيد لكل الأذكار (رفيق، المزيد،
/// العادات، الاختصارات، مختارات الحصن، البانر الوقتي).
/// [initialCategoryKey] يفتح قسمًا بعينه داخل المركز فورًا (الرجوع
/// يعود للمركز) بدل شاشات قديمة منفصلة لكل مدخل.
class AdhkarHubScreen extends StatefulWidget {
  final String? initialCategoryKey;
  const AdhkarHubScreen({super.key, this.initialCategoryKey});

  @override
  State<AdhkarHubScreen> createState() => _AdhkarHubScreenState();
}

class _AdhkarHubScreenState extends State<AdhkarHubScreen> {
  Map<String, int> _done = {};
  List<DhikrItem> _favoriteItems = const [];
  String _query = '';
  bool _openedInitial = false;
  late final Future<void> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = _load();
    if (widget.initialCategoryKey != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openInitial());
    }
  }

  Future<void> _openInitial() async {
    if (_openedInitial) return;
    _openedInitial = true;
    await _loadFuture;
    if (!mounted) return;
    for (final c in adhkarCategories(favoriteItems: _favoriteItems)) {
      if (c.key == widget.initialCategoryKey) {
        await _open(c);
        return;
      }
    }
    // مفتاح غير معروف: نبقى في المركز بدل شاشة فارغة.
  }

  String get _dateKey {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final favorites = favoriteAdhkarItems(
        (p.getStringList(AdhkarProgress.favoritesPrefsKey) ?? const [])
            .toSet());
    final cats = adhkarCategories(favoriteItems: favorites);
    // تقدّم الشاشة القديمة لليوم نفسه يُرحَّل قبل عرض الأرقام.
    await AdhkarProgress.migrateLegacyDailyProgress(p,
        itemsByCategory: {for (final c in cats) c.key: c.items});
    final m = <String, int>{};
    for (final c in cats) {
      final v = p.getInt('adhkar_v2_${c.key}_$_dateKey') ?? 0;
      m[c.key] = v.clamp(0, c.items.length);
    }
    if (!mounted) return;
    setState(() {
      _done = m;
      _favoriteItems = favorites;
    });
  }

  Future<void> _open(AdhkarCategory c) async {
    if (c.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).adhkarFavoritesEmpty),
      ));
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AdhkarReaderScreen(
          title: c.titleFor(AppLocalizations.of(context)),
          categoryKey: c.key,
          items: c.items,
          accent: c.color,
        ),
      ),
    );
    _load();
  }

  /// بانر متغيّر حسب الوقت: صباح بعد الفجر، ظهر، مساء، ثم النوم.
  AdhkarCategory _bannerCategory(AppLocalizations l10n) {
    final h = DateTime.now().hour;
    final key = (h >= 4 && h < 12)
        ? 'sabah'
        : (h >= 12 && h < 15)
            ? 'salah'
            : (h >= 15 && h < 20)
                ? 'masaa'
                : 'nawm';
    return adhkarCategories(l10n: l10n).firstWhere((c) => c.key == key);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final cats = adhkarCategories(favoriteItems: _favoriteItems, l10n: l10n);
    final baseCats = adhkarCategories(l10n: l10n);
    final banner = _bannerCategory(l10n);
    final grid = cats;
    // المفضلة تكرار لأذكار من أقسام أخرى فلا تُحسب في المجموع.
    final total = baseCats.fold<int>(0, (s, c) => s + c.items.length);
    final q = _query.trim();

    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF211E1A) : const Color(0xFFFFF7ED),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, ThalabSpacing.md, 20, 40),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.rafiqHomeTileAdhkar,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: isDark
                              ? const Color(0xFFFFE3CC)
                              : const Color(0xFFB83A18),
                        ),
                      ),
                      Container(
                        width: 44,
                        height: 3,
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD59A2A),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Text(
                        l10n.adhkarHubStats(baseCats.length, total),
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                const BackButton(),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: l10n.adhkarSearchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: theme.cardColor,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (q.isNotEmpty)
              ..._searchResults(baseCats, q)
            else ...[
              _bannerCard(banner),
              const SizedBox(height: 14),
              // «دفتر دعائي» مدمج داخل الأذكار: مدخله هنا، ومدخله في
              // سجل المزيد رابط عميق للبحث/المفضلة فقط (parentId).
              _duaJournalEntry(),
              const SizedBox(height: 14),
              for (var r = 0; r < (grid.length / 2).ceil(); r++) ...[
                if (r > 0) const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _tile(grid[r * 2], r * 2)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: r * 2 + 1 < grid.length
                            ? _tile(grid[r * 2 + 1], r * 2 + 1)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              _sourceHonestyCard(baseCats, total),
            ],
          ],
        ),
      ),
    );
  }

  /// كارت صدق المصدر: كم ذكرًا موثّقًا برقمه من المجموع، بلا نسبة مخترعة.
  Widget _sourceHonestyCard(List<AdhkarCategory> cats, int total) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final verified =
        cats.expand((c) => c.items).where((d) => d.hasVerifiedSource).length;
    return FadeSlideIn(
      delay: const Duration(milliseconds: 330),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2A211B) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: const Color(0xFFD59A2A).withValues(alpha: 0.55),
              width: 1.2),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified_rounded,
                color: Color(0xFFD59A2A), size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${l10n.adhkarSourceLabel}: $verified / $total',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  color: isDark
                      ? const Color(0xFFFFE3CC)
                      : const Color(0xFFB83A18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bannerCard(AdhkarCategory c) {
    final l10n = AppLocalizations.of(context);
    final done = _done[c.key] ?? 0;
    return FadeSlideIn(
      child: PressableScale(
        onTap: () => _open(c),
        semanticLabel:
            l10n.adhkarOpenSemantic(c.titleFor(l10n), done, c.items.length),
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(ThalabSpacing.mega),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFB83A18), Color(0xFFF18A3C)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: -14,
                bottom: -18,
                child: Icon(c.icon,
                    size: 130, color: Colors.white.withValues(alpha: 0.14)),
              ),
              const PositionedDirectional(
                end: 2,
                top: 0,
                child: _FloatingCrescent(),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(c.icon, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          c.titleFor(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    c.subtitleFor(l10n),
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _ProgressRing(
                        ratio: c.items.isEmpty
                            ? 0
                            : (done / c.items.length).clamp(0.0, 1.0),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.adhkarNowProgress(done, c.items.length),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(
                                    begin: 0,
                                    end: c.items.isEmpty
                                        ? 0
                                        : (done / c.items.length)
                                            .clamp(0.0, 1.0)),
                                duration: ThalabMotion.effective(
                                    context, const Duration(milliseconds: 650)),
                                curve: Curves.easeOutCubic,
                                builder: (_, v, __) => LinearProgressIndicator(
                                  value: v,
                                  minHeight: 7,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.18),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                          Color(0xFFD59A2A)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _duaJournalEntry() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const color = Color(0xFF5F6B52);
    return FadeSlideIn(
      delay: const Duration(milliseconds: 60),
      child: PressableScale(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const DuaJournalScreen()),
        ),
        semanticLabel:
            '${l10n.moreToolDuaJournalTitle}${l10n.commonSemanticSeparator}${l10n.moreToolDuaJournalSubtitle}',
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: isDark ? 0.30 : 0.18),
                theme.cardColor
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: color.withValues(alpha: 0.32), width: 1.2),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child:
                    const Icon(Icons.menu_book_rounded, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.moreToolDuaJournalTitle,
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(l10n.moreToolDuaJournalSubtitle,
                        style: TextStyle(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.65),
                            fontSize: 12)),
                  ],
                ),
              ),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                color: color,
                textDirection: TextDirection.ltr,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(AdhkarCategory c, int index) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final done = _done[c.key] ?? 0;
    final complete = done >= c.items.length && c.items.isNotEmpty;
    return FadeSlideIn(
      delay: Duration(milliseconds: 55 * index),
      child: PressableScale(
        onTap: () => _open(c),
        semanticLabel: c.items.isEmpty
            ? l10n.adhkarEmptySemantic(c.titleFor(l10n))
            : l10n.adhkarOpenSemantic(c.titleFor(l10n), done, c.items.length),
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(ThalabSpacing.xxl),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                c.color.withValues(alpha: isDark ? 0.30 : 0.18),
                theme.cardColor
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: c.color.withValues(alpha: 0.32), width: 1.2),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: -12,
                bottom: -16,
                child: Icon(c.icon,
                    size: 90, color: c.color.withValues(alpha: 0.12)),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: c.color.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(c.icon, color: c.color, size: 20),
                      ),
                      const Spacer(),
                      if (complete)
                        Icon(Icons.check_circle_rounded,
                            color: c.color, size: 20),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    c.titleFor(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.subtitleFor(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: c.color,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.ramadanOfDays(done, c.items.length),
                    style: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(
                          begin: 0,
                          end: c.items.isEmpty
                              ? 0
                              : (done / c.items.length).clamp(0.0, 1.0)),
                      duration: ThalabMotion.effective(
                          context, const Duration(milliseconds: 650)),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => LinearProgressIndicator(
                        value: v,
                        minHeight: 6,
                        backgroundColor: c.color.withValues(alpha: 0.15),
                        valueColor: AlwaysStoppedAnimation<Color>(c.color),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _searchResults(List<AdhkarCategory> cats, String q) {
    final l10n = AppLocalizations.of(context);
    final out = <Widget>[];
    for (final c in cats) {
      for (final it in c.items) {
        if (it.text.contains(q) ||
            it.reference.contains(q) ||
            it.subChapter.contains(q)) {
          out.add(Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PressableScale(
              onTap: () => _open(c),
              semanticLabel: it.subChapter.isEmpty
                  ? l10n.adhkarOpenCategorySemantic(c.titleFor(l10n))
                  : l10n.adhkarOpenChapterSemantic(
                      c.titleFor(l10n), it.subChapter),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.color.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.titleFor(l10n),
                      style: TextStyle(
                          color: c.color,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      it.text.replaceAll(RegExp(r'\\n|\n'), ' '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.6),
                    ),
                  ],
                ),
              ),
            ),
          ));
        }
      }
    }
    if (out.isEmpty) {
      out.add(Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text(l10n.adhkarNoSearchResults)),
      ));
    }
    return out;
  }
}

/// حلقة تقدّم ورد اليوم في بطل المركز، تمتلئ بحركة وتقف مع تقليل الحركة.
class _ProgressRing extends StatelessWidget {
  final double ratio;
  const _ProgressRing({required this.ratio});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      height: 58,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: ratio),
        duration:
            ThalabMotion.effective(context, const Duration(milliseconds: 650)),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: v,
              strokeWidth: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFFD59A2A)),
            ),
            Center(
              child: Text(
                '${(v * 100).round()}%',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// هلال ذهبي يطفو بهدوء في بطل المركز؛ ثابت مع تقليل حركة النظام.
class _FloatingCrescent extends StatefulWidget {
  const _FloatingCrescent();

  @override
  State<_FloatingCrescent> createState() => _FloatingCrescentState();
}

class _FloatingCrescentState extends State<_FloatingCrescent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ThalabMotion.reduced(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -5 * Curves.easeInOut.transform(_c.value)),
        child: child,
      ),
      child: const Icon(Icons.nightlight_round,
          color: Color(0xFFD59A2A), size: 30),
    );
  }
}
