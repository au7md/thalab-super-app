// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/transitions.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_data.dart';
import '../../core/adhkar_progress.dart';
import '../../core/motion.dart';
import '../../core/unified_search.dart';
import '../../core/locale_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../core/ui_kit.dart';
import 'adhkar_reader_screen.dart';
import 'adhkar_scene.dart';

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
    'ruqyah' => l10n.adhkarCatRuqyahTitle,
    'safar' => l10n.adhkarCatSafarTitle,
    'manzil' => l10n.adhkarCatManzilTitle,
    'taam' => l10n.adhkarCatTaamTitle,
    'hamm' => l10n.adhkarCatHammTitle,
    'istighfar' => l10n.adhkarCatIstighfarTitle,
    'qurani' => l10n.adhkarCatQuraniTitle,
    _ => l10n.adhkarCatFavoritesTitle,
  };

  String subtitleFor(AppLocalizations l10n) => switch (key) {
    'sabah' => l10n.adhkarCatSabahSubtitle,
    'masaa' => l10n.adhkarCatMasaaSubtitle,
    'istiqaz' => l10n.adhkarCatIstiqazSubtitle,
    'nawm' => l10n.adhkarCatNawmSubtitle,
    'salah' => l10n.adhkarCatSalahSubtitle,
    'asma' => l10n.adhkarCatAsmaSubtitle,
    'ruqyah' => l10n.adhkarCatRuqyahSubtitle,
    'safar' => l10n.adhkarCatSafarSubtitle,
    'manzil' => l10n.adhkarCatManzilSubtitle,
    'taam' => l10n.adhkarCatTaamSubtitle,
    'hamm' => l10n.adhkarCatHammSubtitle,
    'istighfar' => l10n.adhkarCatIstighfarSubtitle,
    'qurani' => l10n.adhkarCatQuraniSubtitle,
    _ => l10n.adhkarCatFavoritesSubtitle,
  };
}

/// أذكار المفضلة المحفوظة، بترتيب الشاشة القديمة نفسه (صباح، مساء،
/// بعد الصلاة، نوم، استيقاظ، رقية) وفي مفتاح التفضيلات نفسه
/// `adhkar_favorites`، بمفاتيح ثابتة حتمية مع قبول صيغة
/// hashCode القديمة عند القراءة — فلا تضيع مفضلة عند الهجرة.
/// الأقسام تتداخل (ذكر واحد في الصباح والمساء وبعد الصلاة) فتُزال
/// التكرارات بالنص، وأسماء الله الحسنى تدخل بصيغة قارئها نفسها
/// حتى تظهر مفضلة الاسم التي حُفظت من قسمه.
List<DhikrItem> favoriteAdhkarItems(Set<String> favoriteKeys) {
  final strings = lookupAppLocalizations(
    LocaleController.instance.locale.value,
  );
  final combined = <DhikrItem>[
    ...AdhkarRepository.morningAdhkar,
    ...AdhkarRepository.eveningAdhkar,
    ...AdhkarRepository.afterPrayerAdhkar,
    ...AdhkarRepository.sleepAdhkar,
    ...AdhkarRepository.wakingUpAdhkar,
    ...AdhkarRepository.ruqyahAdhkar,
    ...AdhkarRepository.diverseAdhkar,
    for (final a in AdhkarRepository.namesOfAllah)
      DhikrItem(
        text: '${a.name}\n${a.meaning}',
        reference: strings.adhkarNameReference(a.number),
        count: 1,
        category: strings.adhkarCatAsmaTitle,
        sourceStatus: DhikrSourceStatus.notApplicable,
      ),
  ];
  final seen = <String>{};
  return [
    for (final d in combined)
      if (AdhkarProgress.isFavoriteKey(favoriteKeys, d.text) &&
          seen.add(d.text))
        d,
  ];
}

/// كل الأقسام. الأسماء الحسنى بتتحوّل لنفس شكل الذكر عشان تتقري بنفس الشاشة.
/// قسم المفضلة يُضاف فقط عند تمرير [favoriteItems] (مركز الأذكار) حتى لا
/// يظهر بجانب أقسامه الأصلية داخل مركز الأذكار.
/// ذاكرة الأقسام الأساسية بحسب اللغة: بناؤها يحوّل ٩٩ اسمًا
/// ويركّب ١٣ قسمًا، وكان يتكرر في كل build للبانر والشبكة
/// وكل فتح للمركز. المفضلة وحدها تُركَّب طازجة كل مرة.
String? _adhkarCategoriesLocale;
List<AdhkarCategory>? _adhkarCategoriesCache;

List<AdhkarCategory> adhkarCategories({
  List<DhikrItem>? favoriteItems,
  AppLocalizations? l10n,
}) {
  // مرجع «الاسم N» وتصنيف الأسماء الحسنى إطار واجهة حول محتوى
  // ديني يبقى عربيًا؛ بلا l10n صريح نأخذ لغة الواجهة الحالية.
  final strings =
      l10n ?? lookupAppLocalizations(LocaleController.instance.locale.value);
  final cached = _adhkarCategoriesCache;
  if (cached != null && _adhkarCategoriesLocale == strings.localeName) {
    return [
      ...cached,
      if (favoriteItems != null)
        AdhkarCategory(
          key: 'favorites',
          icon: Icons.favorite_rounded,
          color: const Color(0xFFB83A18),
          items: favoriteItems,
        ),
    ];
  }
  final names = AdhkarRepository.namesOfAllah
      .map(
        (a) => DhikrItem(
          text: '${a.name}\n${a.meaning}',
          reference: strings.adhkarNameReference(a.number),
          count: 1,
          category: strings.adhkarCatAsmaTitle,
          sourceStatus: DhikrSourceStatus.notApplicable,
        ),
      )
      .toList();
  final base = <AdhkarCategory>[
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
      key: 'ruqyah',
      icon: Icons.menu_book_rounded,
      color: const Color(0xFF5F6B52),
      items: AdhkarRepository.ruqyahAdhkar,
    ),
    // أبواب «أذكار متنوعة» بعد الأسماء الحسنى في الواجهة.
    AdhkarCategory(
      key: 'safar',
      icon: Icons.flight_takeoff_rounded,
      color: const Color(0xFF2E7D8C),
      items: AdhkarRepository.travelAdhkar,
    ),
    AdhkarCategory(
      key: 'manzil',
      icon: Icons.home_rounded,
      color: const Color(0xFFB07A2A),
      items: AdhkarRepository.homeAdhkar,
    ),
    AdhkarCategory(
      key: 'taam',
      icon: Icons.restaurant_rounded,
      color: const Color(0xFFC65B3C),
      items: AdhkarRepository.foodAdhkar,
    ),
    AdhkarCategory(
      key: 'hamm',
      icon: Icons.cloud_rounded,
      color: const Color(0xFF5D5A8E),
      items: AdhkarRepository.distressAdhkar,
    ),
    AdhkarCategory(
      key: 'istighfar',
      icon: Icons.water_drop_rounded,
      color: const Color(0xFF3F7A5C),
      items: AdhkarRepository.istighfarAdhkar,
    ),
    AdhkarCategory(
      key: 'qurani',
      icon: Icons.menu_book_rounded,
      color: const Color(0xFF7A4410),
      items: AdhkarRepository.quranicDuas,
    ),
  ];
  _adhkarCategoriesLocale = strings.localeName;
  _adhkarCategoriesCache = base;
  return [
    ...base,
    if (favoriteItems != null)
      AdhkarCategory(
        key: 'favorites',
        icon: Icons.favorite_rounded,
        color: const Color(0xFFB83A18),
        items: favoriteItems,
      ),
  ];
}

/// حمولة فتح الأذكار من إشعار/وجهة: `adhkar:<قسم>` أو
/// `adhkar:salah:<فرض>` حين يُعرف الفرض (إشعار أذكار بعد
/// الصلاة مجدول لكل فرض على حدة). فرض مشوّه أو زائد لا يُخترع
/// منه سياق: القسم يفتح بلا فرض. غير حمولة أذكار أصلًا `null`.
({String categoryKey, String? prayerKey})? parseAdhkarPayload(String payload) {
  final parts = payload.split(':');
  if (parts.length < 2 || parts.length > 3 || parts[0] != 'adhkar') {
    return null;
  }
  if (parts[1].isEmpty) return null;
  const prayerKeys = {'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'};
  final prayerKey = parts.length == 3 && prayerKeys.contains(parts[2])
      ? parts[2]
      : null;
  return (categoryKey: parts[1], prayerKey: prayerKey);
}

/// مركز الأذكار الموحّد: المدخل الوحيد لكل الأذكار (رفيق، المزيد،
/// العادات، الاختصارات).
/// [initialCategoryKey] يفتح قسمًا بعينه داخل المركز فورًا (الرجوع
/// يعود للمركز) بدل شاشات قديمة منفصلة لكل مدخل.
/// [prayerKey] فرض معروف من المدخل (شاشة الأذان، إشعار بعد
/// الصلاة، بطاقة الفرض): قسم «salah» يأخذ أعداده بسياقه —
/// المعوذات ثلاثًا بعد الفجر والمغرب. بلا فرض يبقى العدد
/// الأساسي مرة واحدة كما في مرجعها.
class AdhkarHubScreen extends StatefulWidget {
  final String? initialCategoryKey;
  final String? prayerKey;
  const AdhkarHubScreen({super.key, this.initialCategoryKey, this.prayerKey});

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
    // هجرة شاملة مرة عند فتح المركز: كل نصوص الأقسام معروفة
    // هنا (بما فيها صيغة أسماء الله الحسنى في المفضلة)، فتُرحَّل
    // مفاتيح hashCode القديمة كلها إلى الثابتة دفعة واحدة.
    // نصوص الأسماء الحسنى بصيغة قارئها داخل أقسام adhkarCategories
    // نفسها، فتشملها الهجرة كما تشمل بقية الأقسام.
    final allTexts = <String>{
      for (final c in adhkarCategories()) ...c.items.map((i) => i.text),
    };
    final migrated = await AdhkarProgress.migrateFavoriteKeys(
      p,
      knownTexts: allTexts,
    );
    final favorites = favoriteAdhkarItems(migrated.toSet());
    final cats = adhkarCategories(favoriteItems: favorites);
    // تقدّم الشاشة القديمة لليوم نفسه يُرحَّل قبل عرض الأرقام.
    await AdhkarProgress.migrateLegacyDailyProgress(
      p,
      itemsByCategory: {for (final c in cats) c.key: c.items},
    );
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

  Future<void> _open(AdhkarCategory c, {int? initialIndex}) async {
    if (c.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).adhkarFavoritesEmpty),
        ),
      );
      return;
    }
    await Navigator.push(
      context,
      ThalabPageRoute<void>(
        builder: (_) => AdhkarReaderScreen(
          title: c.titleFor(AppLocalizations.of(context)),
          categoryKey: c.key,
          // قسم بعد الصلاة وحده له عدد بسياق الفرض المعروف.
          items: c.key == 'salah'
              ? AdhkarRepository.afterPrayerAdhkarFor(widget.prayerKey)
              : c.items,
          accent: c.color,
          initialIndex: initialIndex,
        ),
      ),
    );
    _load();
  }

  /// بانر متغيّر حسب الوقت: صباح بعد الفجر، ظهر، مساء، ثم النوم.
  AdhkarCategory _bannerCategory(AppLocalizations l10n) {
    final h = DateTime.now().hour;
    // نفس منطق رئيسية رفيق حتى لا يختلف «ذكر وقتك» بين الشاشتين.
    final key = (h >= 4 && h < 7)
        ? 'istiqaz'
        : (h >= 7 && h < 15)
        ? 'sabah'
        : (h >= 15 && h < 20)
        ? 'masaa'
        : 'nawm';
    return adhkarCategories(l10n: l10n).firstWhere((c) => c.key == key);
  }

  /// ترتيب بلاطات الدرجة أ المعتمدة: ٢×٣، والأسماء الحسنى شريط سفلي
  /// حتى لا تضيع من الواجهة، والمفضلة قلب أعلى الشاشة.
  static const _gridKeys = [
    'sabah',
    'masaa',
    'salah',
    'nawm',
    'istiqaz',
    'ruqyah',
  ];

  /// أبواب «أذكار متنوعة» الستة بعد الأسماء الحسنى.
  static const _diverseKeys = [
    'safar',
    'manzil',
    'taam',
    'hamm',
    'istighfar',
    'qurani',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final baseCats = adhkarCategories(l10n: l10n);
    final byKey = {for (final c in baseCats) c.key: c};
    final grid = [for (final k in _gridKeys) byKey[k]!];
    final asma = byKey['asma']!;
    final favorites = AdhkarCategory(
      key: 'favorites',
      icon: Icons.favorite_rounded,
      color: ThalabPalette.accentReadable(context),
      items: _favoriteItems,
    );
    final banner = _bannerCategory(l10n);
    final diverse = [for (final k in _diverseKeys) byKey[k]!];
    final counted = [...grid, ...diverse];
    final total = counted.fold<int>(0, (s, c) => s + c.items.length);
    final verified = counted
        .expand((c) => c.items)
        .where((d) => d.hasVerifiedSource)
        .length;
    final q = _query.trim();
    final isDark = theme.brightness == Brightness.dark;

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.rafiqHomeTileAdhkar,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 27,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                  color: isDark
                      ? const Color(0xFFFFE3CC)
                      : const Color(0xFFB84A12),
                ),
              ),
              Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8A33D),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Text(
                '${l10n.adhkarHubSubtitle} • ${l10n.adhkarHubStats(baseCats.length, total)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
        ),
        // المفضلة وبجانبها زر رجوع صغير (طلب أحمد 2026-12-16):
        // مقاسات المحاكاة بالضبط، ومنطقة لمس ٤٨ حول كل منهما.
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: l10n.adhkarCatFavoritesTitle,
              onTap: () => _open(favorites),
              child: ExcludeSemantics(
                child: PressableScale(
                  onTap: () => _open(favorites),
                  child: SizedBox(
                    // GEN-16 بقرار أحمد: الصندوق أوسع (62) حتى
                    // تحمل «المفضلة»/Favorites خط 11 بلا قصّ.
                    width: 64,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 62,
                        height: 47,
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: ThalabPalette.border(context),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF784614)
                                  .withValues(alpha: 0.09),
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.favorite_rounded,
                              size: 20,
                              color: ThalabPalette.readable(
                                context,
                                const Color(0xFFD94F16),
                              ),
                            ),
                            Text(
                              l10n.adhkarCatFavoritesTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.62,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            Semantics(
              button: true,
              label: l10n.commonBack,
              onTap: () => Navigator.of(context).maybePop(),
              child: Tooltip(
                message: l10n.commonBack,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: ThalabPalette.border(context),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF784614)
                                  .withValues(alpha: 0.09),
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Icon(
                          thalabBackChevron(context),
                          size: 19,
                          color: ThalabPalette.readable(
                            context,
                            const Color(0xFFB84A12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    final search = SizedBox(
      height: 48,
      child: TextField(
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: l10n.adhkarSearchHint,
          hintStyle: const TextStyle(fontSize: 13),
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          filled: true,
          fillColor: theme.cardColor,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: ThalabPalette.border(context)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: ThalabPalette.border(context)),
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // شفاف: تدرّج «سماوي» المعتمد خلف الشاشة كلها.
            colors: [Colors.transparent, Colors.transparent],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 98),
              child: q.isNotEmpty
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        const SizedBox(height: 13),
                        search,
                        const SizedBox(height: 12),
                        ..._searchResults(baseCats, q),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        const SizedBox(height: 13),
                        search,
                        const SizedBox(height: 11),
                        _nowStrip(banner),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.adhkarSectionsTitle,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Text(
                              l10n.adhkarChooseSection,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _grid(grid),
                        const SizedBox(height: 11),
                        _asmaStrip(asma),
                        const SizedBox(height: 18),
                        _diverseSection(diverse),
                        const SizedBox(height: 13),
                        Text(
                          l10n.adhkarHubFooter(verified, total),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.8,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.58,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// شريط «الآن وقتها» الصغير: قسم الوقت الحالي وزر إكمال.
  Widget _nowStrip(AdhkarCategory c) {
    final l10n = AppLocalizations.of(context);
    final done = _done[c.key] ?? 0;
    return FadeSlideIn(
      child: PressableScale(
        onTap: () => _open(c),
        semanticLabel: l10n.adhkarOpenSemantic(
          c.titleFor(l10n),
          done,
          c.items.length,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            // ذهبي هادئ فاتحًا وذهبي عميق داكنًا: لا شريط
            // مضيء بعرض الشاشة في الوضع الليلي.
            gradient: LinearGradient(
              colors: ThalabPalette.isDark(context)
                  ? const [Color(0xFF4A3517), Color(0xFF3A2A12)]
                  : const [Color(0xFFF7E2B2), Color(0xFFF3C98B)],
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.titleFor(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: ThalabPalette.isDark(context)
                            ? const Color(0xFFFFE3CC)
                            : const Color(0xFF7A4410),
                      ),
                    ),
                    Text(
                      '${l10n.adhkarNowTime} • ${l10n.ramadanOfDays(done, c.items.length)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: ThalabPalette.isDark(context)
                            ? const Color(0xFFE8C896)
                            : const Color(0xFF6B4A1F),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF2E2118),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.adhkarContinueNow,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFFD9A0),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grid(List<AdhkarCategory> grid) {
    return Column(
      children: [
        for (var r = 0; r < 3; r++) ...[
          if (r > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _tile(grid[r * 2], r * 2)),
                const SizedBox(width: 10),
                Expanded(child: _tile(grid[r * 2 + 1], r * 2 + 1)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// بلاطة بمشهد مصغّر مرسوم + عنوان وعدد ونسبة وشريط تقدم.
  Widget _tile(AdhkarCategory c, int index) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final done = _done[c.key] ?? 0;
    final ratio = c.items.isEmpty
        ? 0.0
        : (done / c.items.length).clamp(0.0, 1.0);
    return FadeSlideIn(
      delay: Duration(milliseconds: 55 * index),
      child: PressableScale(
        onTap: () => _open(c),
        semanticLabel: c.items.isEmpty
            ? l10n.adhkarEmptySemantic(c.titleFor(l10n))
            : l10n.adhkarOpenSemantic(c.titleFor(l10n), done, c.items.length),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: ThalabPalette.border(context)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF784614).withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AdhkarScene(categoryKey: c.key),
                    PositionedDirectional(
                      end: 7,
                      top: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFCF6)
                              .withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${(ratio * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFA34D16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.titleFor(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${l10n.ramadanOfDays(done, c.items.length)} • ${c.subtitleFor(l10n)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.58,
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: ratio),
                        duration: ThalabMotion.effective(
                          context,
                          const Duration(milliseconds: 650),
                        ),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => LinearProgressIndicator(
                          value: v,
                          minHeight: 5,
                          backgroundColor: ThalabPalette.border(context),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFFD96A16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// شريط الأسماء الحسنى السفلي: القسم السابع خارج شبكة ٢×٣.
  Widget _asmaStrip(AdhkarCategory c) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final done = _done[c.key] ?? 0;
    return PressableScale(
      onTap: () => _open(c),
      semanticLabel: l10n.adhkarOpenSemantic(
        c.titleFor(l10n),
        done,
        c.items.length,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: c.color.withValues(alpha: 0.30)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: const SizedBox(
                width: 58,
                height: 46,
                child: AdhkarScene(categoryKey: 'asma'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // عنوان القسم يسافر لعنوان القارئ (Hero)؛ شريط
                  // أسماء الله وحيد في الشاشة فلا تكرار وسم.
                  ThalabHero(
                    tag: 'adhkar-title-${c.key}',
                    child: Text(
                      c.titleFor(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    '${c.subtitleFor(l10n)} • ${l10n.ramadanOfDays(done, c.items.length)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.58,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              thalabForwardChevron(context),
              size: 20,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }

  /// قسم «أذكار متنوعة» بعد الأسماء الحسنى: ستة أبواب بأسلوب
  /// التطبيق، وعدد كل باب هو عدد أذكاره الفعلي.
  Widget _diverseSection(List<AdhkarCategory> diverse) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.adhkarDiverseTitle,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: ThalabPalette.accentReadable(context),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                l10n.adhkarDiverseNewBadge,
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          l10n.adhkarDiverseSubtitle,
          maxLines: 2,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.6,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.58),
          ),
        ),
        const SizedBox(height: 10),
        for (var r = 0; r < 3; r++) ...[
          if (r > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _doorCard(diverse[r * 2], r * 2)),
                const SizedBox(width: 10),
                Expanded(child: _doorCard(diverse[r * 2 + 1], r * 2 + 1)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// بطاقة باب من أبواب «أذكار متنوعة»: أيقونة ووصف وعدد فعلي
  /// وشريط تقدم، وتفتح قارئ الذكر نفسه.
  Widget _doorCard(AdhkarCategory c, int index) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final done = _done[c.key] ?? 0;
    final ratio = c.items.isEmpty
        ? 0.0
        : (done / c.items.length).clamp(0.0, 1.0);
    return FadeSlideIn(
      delay: Duration(milliseconds: 55 * index),
      child: PressableScale(
        onTap: () => _open(c),
        semanticLabel: l10n.adhkarOpenSemantic(
          c.titleFor(l10n),
          done,
          c.items.length,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: ThalabPalette.border(context)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF784614).withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.color.withValues(alpha: isDark ? 0.28 : 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      c.icon,
                      size: 20,
                      color: ThalabPalette.readable(context, c.color),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E2)
                          .withValues(alpha: isDark ? 0.25 : 1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.adhkarDiverseCount(c.items.length),
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: ThalabPalette.readable(
                          context,
                          const Color(0xFFA34D16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                c.titleFor(l10n),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                c.subtitleFor(l10n),
                maxLines: 2,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.58),
                ),
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: ratio),
                  duration: ThalabMotion.effective(
                    context,
                    const Duration(milliseconds: 650),
                  ),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 5,
                    backgroundColor: ThalabPalette.border(context),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFD96A16),
                    ),
                  ),
                ),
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
    // نفس تطبيع بحث رفيق الموحّد (تشكيل وهمزات وتاء مربوطة وألف
    // مقصورة ووصل وتطويل) حتى يجد من يكتب بلا تشكيل الذكر المشكّل.
    final needle = unifiedNormalize(q);
    for (final c in cats) {
      for (var i = 0; i < c.items.length; i++) {
        final it = c.items[i];
        if (needle.isNotEmpty &&
            (unifiedNormalize(it.text).contains(needle) ||
                unifiedNormalize(it.reference).contains(needle) ||
                unifiedNormalize(it.subChapter).contains(needle))) {
          out.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PressableScale(
                // النتيجة تفتح الذكر نفسه في موضعه لا أول القسم.
                onTap: () => _open(c, initialIndex: i),
                semanticLabel: it.subChapter.isEmpty
                    ? l10n.adhkarOpenCategorySemantic(c.titleFor(l10n))
                    : l10n.adhkarOpenChapterSemantic(
                        c.titleFor(l10n),
                        it.subChapter,
                      ),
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
                          color: ThalabPalette.readable(context, c.color),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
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
            ),
          );
        }
      }
    }
    if (out.isEmpty) {
      out.add(
        Padding(
          padding: const EdgeInsets.all(24),
          child: Center(child: Text(l10n.adhkarNoSearchResults)),
        ),
      );
    }
    return out;
  }
}
