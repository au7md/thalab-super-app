// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/locale_format.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/vault2_store.dart';
import '../../core/theme.dart';
import '../../core/update_checker.dart';
import 'system/update_banner.dart';
import '../../core/ui_kit.dart';
import '../../core/motion.dart';
import '../../l10n/app_localizations.dart';
import '../search/global_search_screen.dart';
import 'more_hub_widgets.dart';
import 'more_registry.dart';
import 'system/profile_and_settings.dart';

/// قسم «المزيد»: لوحة القيادة + الوحدات الكبيرة + سجل الأدوات الموحّد.
class MoreHubScreen extends StatefulWidget {
  const MoreHubScreen({super.key});

  @override
  State<MoreHubScreen> createState() => _MoreHubScreenState();
}

class _MoreHubScreenState extends State<MoreHubScreen>
    with WidgetsBindingObserver {
  final _hub = ThalabHubService.instance;
  final _searchCtrl = TextEditingController();
  String _query = '';
  MoreCategory? _category;
  int _hijriOffset = 0;
  bool _wasActive = true;
  String? _newerVersion;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hub.init();
    _loadHijriOffset();
    _checkForUpdate();
  }

  /// فحص هادي للنسخة الأحدث: مرة كل 24 ساعة كتير، وبيسكت لو النت مش متاح.
  Future<void> _checkForUpdate() async {
    final v = await UpdateChecker.newerVersion();
    if (!mounted || v == null) return;
    setState(() => _newerVersion = v);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHijriOffset() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _hijriOffset = prefs.getInt('hijri_day_offset') ?? 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // عند الرجوع لتبويب «المزيد» نحدّث الأرقام (القرآن/الأذكار/التركيز قد تغيّرت).
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_wasActive) {
      _hub.refresh();
      _loadHijriOffset();
    }
    _wasActive = active;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _hub.refresh();
      _loadHijriOffset();
    }
  }

  // ----------------------------------------------------------------- helpers
  String _greeting(AppLocalizations l10n) =>
      LocaleFormat.greeting(l10n, DateTime.now().hour);

  String _dateLine(AppLocalizations l10n) {
    final now = DateTime.now();
    final h = HijriCalendar.fromDate(now.add(Duration(days: _hijriOffset)));
    return LocaleFormat.dateLine(
      l10n,
      date: now,
      hijriDay: h.hDay,
      hijriMonth: h.hMonth.clamp(1, 12),
      hijriYear: h.hYear,
    );
  }

  Future<void> _openTool(MoreTool tool) async {
    _hub.registerToolUse(tool.id);
    await tool.open(context);
    if (mounted) _hub.refresh();
  }

  Future<void> _pushAndRefresh(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) _hub.refresh();
  }

  void _toggleFavorite(MoreTool tool) {
    Haptics.mediumImpact();
    final l10n = AppLocalizations.of(context);
    final willBeFav = !_hub.isFavoriteTool(tool.id);
    _hub.toggleFavoriteTool(tool.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            willBeFav
                ? l10n.moreFavoriteAdded(tool.titleFor(l10n))
                : l10n.moreFavoriteRemoved(tool.titleFor(l10n)),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _clearRecents() {
    Haptics.mediumImpact();
    _hub.clearRecentTools();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).moreRecentsCleared),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  String _moduleBadge(AppLocalizations l10n, String id) {
    switch (id) {
      case 'student_hub':
        return l10n.moreHubModuleSubjects(
            _hub.subjects.length, (_hub.studyProgress * 100).round());
      case 'focus':
        return l10n.moreHubModuleFocusToday(_hub.focusTodayMinutes);
      case 'habits':
        return l10n.moreHubModuleHabits(
            _hub.completedHabitsCount, _hub.habits.length);
      case 'vault':
        // الخزنة واحدة: لو مفتوحة نعرض عدد عناصرها الفعلي، وإلا نعرض
        // محتوى النسخة القديمة (لو لسه فيه حاجة ما اتنقلتش).
        final v2 = Vault2Store.instance;
        if (v2.unlocked) return l10n.moreHubModuleVaultItems(v2.items.length);
        final n = _hub.vaultNoteCount + _hub.vaultCapsuleCount;
        return n == 0 ? '' : l10n.moreHubModuleVaultLegacy(n);
      default:
        return '';
    }
  }

  // ------------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final searching = _query.trim().isNotEmpty;
        final modules = MoreRegistry.modules;
        final tools = MoreRegistry.tools;

        List<MoreTool> gridTools;
        if (searching) {
          gridTools = MoreRegistry.all.where((t) => t.matches(_query)).toList();
        } else if (_category != null) {
          gridTools = tools.where((t) => t.category == _category).toList();
        } else {
          gridTools = tools;
        }

        final favorites = _hub.favoriteTools
            .map(MoreRegistry.byId)
            .whereType<MoreTool>()
            .toList();
        // معرّفات لا يعرفها السجل الحالي تُحفظ في التخزين وتُخفى هنا.
        final recents = _hub.recentTools
            .map(MoreRegistry.byId)
            .whereType<MoreTool>()
            .toList();

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(AppLocalizations.of(context).navMore),
            actions: [
              IconButton(
                tooltip: AppLocalizations.of(context).globalSearchTooltip,
                icon: Icon(Icons.search_rounded, color: primary),
                onPressed: () => _pushAndRefresh(const GlobalSearchScreen()),
              ),
              IconButton(
                tooltip: AppLocalizations.of(context).moreHubSettingsTooltip,
                icon: Icon(Icons.settings_rounded, color: primary),
                onPressed: () => _pushAndRefresh(const AppSettingsScreen()),
              ),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.instance.mode,
                builder: (_, mode, __) {
                  final isDark = mode == ThemeMode.dark;
                  return IconButton(
                    tooltip: isDark
                        ? AppLocalizations.of(context).moreHubThemeLightTooltip
                        : AppLocalizations.of(context).moreHubThemeDarkTooltip,
                    icon: Icon(
                      isDark
                          ? Icons.wb_sunny_rounded
                          : Icons.nights_stay_rounded,
                      color: primary,
                    ),
                    onPressed: () {
                      Haptics.selectionClick();
                      ThemeController.instance.toggle();
                    },
                  );
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            children: [
              FadeSlideIn(child: _buildHero(context)),
              const SizedBox(height: 12),
              FadeSlideIn(
                delay: const Duration(milliseconds: 40),
                child: _buildDashboardEntry(context),
              ),
              if (_newerVersion != null) ...[
                const SizedBox(height: 10),
                UpdateBanner(
                  version: _newerVersion!,
                  onDismiss: () async {
                    await UpdateChecker.dismiss(_newerVersion!);
                    if (mounted) setState(() => _newerVersion = null);
                  },
                ),
              ],
              // تنظيم المستخدم أولًا: مفضلته ثم آخر ما استخدمه، قبل
              // بطاقة الالتزام والوحدات. أثناء البحث تختفي حتى لا
              // تزاحم النتائج.
              if (!searching) ...[
                const SizedBox(height: 16),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 60),
                  child: MoreFavoritesSection(
                    tools: favorites,
                    onOpen: _openTool,
                    onToggleFavorite: _toggleFavorite,
                  ),
                ),
                if (recents.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 90),
                    child: MoreRecentsSection(
                      tools: recents,
                      favoriteIds: _hub.favoriteTools.toSet(),
                      onOpen: _openTool,
                      onToggleFavorite: _toggleFavorite,
                      onClear: _clearRecents,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              FadeSlideIn(
                delay: const Duration(milliseconds: 90),
                child: _buildWeekCard(context),
              ),
              const SizedBox(height: 18),
              if (!searching) ...[
                MoreSectionHeader(
                  title: AppLocalizations.of(context).moreHubModulesTitle,
                  icon: Icons.grid_view_rounded,
                ),
                const SizedBox(height: 10),
                GridView.count(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.25 /
                      MediaQuery.textScalerOf(context)
                          .scale(1.0)
                          .clamp(1.0, 1.5),
                  children: [
                    for (final m in modules)
                      MoreModuleCard(
                        tool: m,
                        badge: _moduleBadge(AppLocalizations.of(context), m.id),
                        isFavorite: _hub.isFavoriteTool(m.id),
                        onTap: () => _openTool(m),
                        onToggleFavorite: () => _toggleFavorite(m),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
              MoreSectionHeader(
                title: searching
                    ? AppLocalizations.of(context).moreHubSearchResults
                    : AppLocalizations.of(context).moreHubToolbox,
                icon: Icons.handyman_rounded,
              ),
              const SizedBox(height: 10),
              _buildSearchField(context),
              if (!searching) ...[
                const SizedBox(height: 10),
                _buildCategoryChips(context),
              ],
              const SizedBox(height: 12),
              if (gridTools.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      const FoxMascot(size: 72, mood: FoxMood.sleepy),
                      const SizedBox(height: 10),
                      Text(
                        AppLocalizations.of(context).moreHubNoTool,
                        style: TextStyle(color: thalabMuted(context)),
                      ),
                    ],
                  ),
                )
              else
                GridView.count(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.95 /
                      MediaQuery.textScalerOf(context)
                          .scale(1.0)
                          .clamp(1.0, 1.5),
                  children: [
                    for (final t in gridTools)
                      MoreToolTile(
                        tool: t,
                        isFavorite: _hub.isFavoriteTool(t.id),
                        onTap: () => _openTool(t),
                        onToggleFavorite: () => _toggleFavorite(t),
                      ),
                  ],
                ),
              if (gridTools.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    AppLocalizations.of(context).morePinHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: thalabMuted(context), fontSize: 11),
                  ),
                ),
              const SizedBox(height: 20),
              // صف «المشاركة»: صندوق الوارد (ما شاركه المستخدم إلى
              // الثعلب) بجانب مشاركة التطبيق. «عن المطوّر» وسجل
              // الأخطاء انتقلا للإعدادات (موجودان هناك أصلًا في
              // خريطة الإعدادات) فلا مدخل مكرر لهما هنا.
              Row(
                children: [
                  Expanded(
                    child: _FooterButton(
                      icon: Icons.inbox_rounded,
                      label:
                          AppLocalizations.of(context).moreToolShareInboxTitle,
                      onTap: () {
                        final inbox = MoreRegistry.byId('share_inbox');
                        if (inbox != null) _openTool(inbox);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _FooterButton(
                      icon: Icons.share_rounded,
                      label: AppLocalizations.of(context).moreHubShareApp,
                      onTap: () => Share.share(
                        AppLocalizations.of(context).moreHubShareText,
                        subject:
                            AppLocalizations.of(context).moreHubShareSubject,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------------- hero
  Widget _buildHero(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    // تدرّج يحمل نصًا: الطرف الثاني gradientEnd والمقدمة onAccent
    // (الأبيض فوق secondary الفاتح كان يهبط تحت AA في ألوان عدة).
    final preset = ThemeController.instance.accent.value;
    final fg = preset.onAccent;
    final avatar = getAvatarOption(_hub.userAvatarId);
    final khatmahPct = ((_hub.khatmahRead / 604) * 100).clamp(0, 100).round();
    final studyPct = (_hub.studyProgress * 100).round();

    return PressableScale(
      onTap: () => _pushAndRefresh(const UserProfileScreen()),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [primary, preset.gradientEnd],
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stack(
                  alignment: AlignmentDirectional.bottomEnd,
                  children: [
                    FoxMascot(size: 58, mood: avatar.mood, showBadge: false),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        avatar.emoji,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _hub.userName.isEmpty
                            ? _greeting(l10n)
                            : l10n.moreHubGreetingWithName(
                                _greeting(l10n), _hub.userName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _dateLine(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: fg, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: fg),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _heroPill(
                  Icons.local_fire_department_rounded,
                  l10n.moreHubStreakDays(_hub.streakDays),
                  fg,
                ),
                const SizedBox(width: 8),
                _heroPill(
                  Icons.military_tech_rounded,
                  l10n.moreHubLevel(_hub.userLevel),
                  fg,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _hub.userRankTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fg, fontSize: 11.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _hub.levelProgress,
                minHeight: 7,
                backgroundColor: fg.withValues(alpha: 0.3),
                valueColor: AlwaysStoppedAnimation<Color>(fg),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              l10n.moreHubXpToNext(_hub.xpToNextLevel, _hub.userLevel + 1),
              style: TextStyle(color: fg, fontSize: 10.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: fg.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _heroMetric(
                    l10n.moreHubMetricHabits,
                    '${_hub.completedHabitsCount}/${_hub.habits.length}',
                    fg,
                  ),
                  _heroDivider(fg),
                  _heroMetric(
                    l10n.moreHubMetricFocus,
                    l10n.moreHubFocusMinutes(
                        _hub.focusTodayMinutes, _hub.dailyFocusGoalMinutes),
                    fg,
                  ),
                  _heroDivider(fg),
                  _heroMetric(l10n.moreHubMetricStudy, '$studyPct%', fg),
                  _heroDivider(fg),
                  _heroMetric(l10n.moreHubMetricKhatmah, '$khatmahPct%', fg),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroPill(IconData icon, String text, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fg, size: 14),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String label, String value, Color fg) {
    // Flexible + FittedBox: لما المستخدم يكبّر خط النظام الأرقام تصغر
    // بدل ما تطلع بره الكارت.
    return Flexible(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(color: fg, fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroDivider(Color fg) =>
      Container(width: 1, height: 24, color: fg.withValues(alpha: 0.35));

  // ---------------------------------------------------------- dashboard entry
  /// مدخل «لوحتي» (Mo5) تحت البطاقة الرئيسية: بلاطات حية بترتيب
  /// المستخدم، تكمّل المفضلة/الأخيرة (روابط) ولا تكررهما.
  Widget _buildDashboardEntry(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tool = MoreRegistry.byId('dashboard');
    if (tool == null) return const SizedBox.shrink();
    return PressableScale(
      onTap: () => _openTool(tool),
      semanticLabel:
          '${tool.titleFor(l10n)}${l10n.commonSemanticSeparator}${tool.subtitleFor(l10n)}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tool.color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(tool.icon,
                  color: thalabColorOnSurface(tool.color,
                      Theme.of(context).brightness == Brightness.dark, 3.2),
                  size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tool.titleFor(l10n),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tool.subtitleFor(l10n),
                    style:
                        TextStyle(color: thalabMuted(context), fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              color: thalabMuted(context),
              textDirection: TextDirection.ltr,
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------- weekly card
  Widget _buildWeekCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final primaryText = ThemeController.instance.accent.value
        .primaryOnSurface(theme.brightness == Brightness.dark);
    final days = _hub.habitsLastDays(7);
    final total = _hub.habits.isEmpty ? 1 : _hub.habits.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, color: primary, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  l10n.moreHubWeekCommitment,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                l10n.moreHubBadgesCount(_hub.unlockedBadgesCount),
                maxLines: 1,
                style: TextStyle(color: thalabMuted(context), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 62,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AnimatedContainer(
                          duration: ThalabMotion.effective(
                              context, const Duration(milliseconds: 450)),
                          curve: Curves.easeOutCubic,
                          width: 16,
                          height:
                              6 + 34 * (days[i].value / total).clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            color: days[i].value == 0
                                ? theme.dividerColor
                                : (i == days.length - 1
                                    ? primary
                                    : primary.withValues(alpha: 0.5)),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          LocaleFormat.weekdayLetter(l10n, days[i].key.weekday),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == days.length - 1
                                ? FontWeight.w900
                                : FontWeight.w500,
                            color: i == days.length - 1
                                ? primaryText
                                : thalabMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------- tools section
  Widget _buildSearchField(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() => _query = v),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: l10n.moreHubSearchHint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.moreHubClearSearch,
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _query = '');
                },
              ),
        filled: true,
        fillColor: theme.cardColor,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.dividerColor),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    Widget chip(
      String label,
      IconData icon,
      bool selected,
      VoidCallback onTap,
    ) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ChoiceChip(
          avatar: Icon(
            icon,
            size: 16,
            color: selected ? ThalabTheme.onAccent : primary,
          ),
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: primary,
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: selected ? ThalabTheme.onAccent : onSurface,
          ),
          materialTapTargetSize: MaterialTapTargetSize.padded,
          onSelected: (_) {
            Haptics.selectionClick();
            onTap();
          },
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(
            l10n.commonAll,
            Icons.apps_rounded,
            _category == null,
            () => setState(() => _category = null),
          ),
          for (final c in MoreCategory.values)
            chip(
              c.labelFor(l10n),
              c.icon,
              _category == c,
              () => setState(() => _category = c),
            ),
        ],
      ),
    );
  }
}

// ==========================================================================
// عناصر الواجهة
// ==========================================================================
class _FooterButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _FooterButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
