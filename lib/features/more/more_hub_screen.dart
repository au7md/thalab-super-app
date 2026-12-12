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
import '../../core/thalab_hub_service.dart';
import '../../core/vault2_store.dart';
import '../../core/theme.dart';
import '../../core/update_checker.dart';
import 'system/update_banner.dart';
import '../../core/ui_kit.dart';
import 'developer_sheet.dart';
import '../search/global_search_screen.dart';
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
  static const _weekdays = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  static const _months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  static const _hijriMonths = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];
  static const _dayLetters = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];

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
  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 5) return 'ليلة سعيدة';
    if (h < 12) return 'صباح الخير';
    if (h < 17) return 'نهارك سعيد';
    return 'مساء الخير';
  }

  String _dateLine() {
    final now = DateTime.now();
    final h = HijriCalendar.fromDate(now.add(Duration(days: _hijriOffset)));
    final hm = _hijriMonths[(h.hMonth - 1).clamp(0, 11)];
    return '${_weekdays[now.weekday - 1]} ${now.day} ${_months[now.month - 1]}  •  ${h.hDay} $hm ${h.hYear} هـ';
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
    final willBeFav = !_hub.isFavoriteTool(tool.id);
    _hub.toggleFavoriteTool(tool.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            willBeFav
                ? 'أُضيفت «${tool.title}» إلى المفضلة'
                : 'أُزيلت «${tool.title}» من المفضلة',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  String _moduleBadge(String id) {
    switch (id) {
      case 'student_hub':
        return '${_hub.subjects.length} مواد • ${(_hub.studyProgress * 100).round()}%';
      case 'focus':
        return '${_hub.focusTodayMinutes} د اليوم';
      case 'habits':
        return '${_hub.completedHabitsCount} من ${_hub.habits.length}';
      case 'vault':
        // الخزنة واحدة: لو مفتوحة نعرض عدد عناصرها الفعلي، وإلا نعرض
        // محتوى النسخة القديمة (لو لسه فيه حاجة ما اتنقلتش).
        final v2 = Vault2Store.instance;
        if (v2.unlocked) return '${v2.items.length} عنصر';
        final n = _hub.vaultNoteCount + _hub.vaultCapsuleCount;
        return n == 0 ? '' : '$n عنصر في النسخة القديمة';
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

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('المزيد'),
            actions: [
              IconButton(
                tooltip: 'بحث شامل في التطبيق',
                icon: Icon(Icons.search_rounded, color: primary),
                onPressed: () => _pushAndRefresh(const GlobalSearchScreen()),
              ),
              IconButton(
                tooltip: 'الإعدادات والتخصيص والنسخ الاحتياطي',
                icon: Icon(Icons.settings_rounded, color: primary),
                onPressed: () => _pushAndRefresh(const AppSettingsScreen()),
              ),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.instance.mode,
                builder: (_, mode, __) {
                  final isDark = mode == ThemeMode.dark;
                  return IconButton(
                    tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الليلي',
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
              const SizedBox(height: 12),
              FadeSlideIn(
                delay: const Duration(milliseconds: 90),
                child: _buildWeekCard(context),
              ),
              const SizedBox(height: 18),
              if (favorites.isNotEmpty) ...[
                const _SectionHeader(
                  title: 'المفضلة',
                  icon: Icons.star_rounded,
                ),
                const SizedBox(height: 10),
                _chipWrap(favorites),
                const SizedBox(height: 16),
              ],
              if (!searching) ...[
                const _SectionHeader(
                  title: 'منظومة الإنتاجية والدراسة',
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
                      _BentoModuleCard(
                        tool: m,
                        badge: _moduleBadge(m.id),
                        onTap: () => _openTool(m),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
              _SectionHeader(
                title: searching ? 'نتائج البحث' : 'صندوق الأدوات',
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
                        'لا توجد أداة بهذا الاسم',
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
                      _ToolTile(
                        tool: t,
                        isFavorite: _hub.isFavoriteTool(t.id),
                        onTap: () => _openTool(t),
                        onLongPress: () => _toggleFavorite(t),
                      ),
                  ],
                ),
              if (gridTools.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'اضغط مطولاً على أي أداة لإضافتها للمفضلة',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: thalabMuted(context), fontSize: 11),
                  ),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _FooterButton(
                      icon: Icons.share_rounded,
                      label: 'مشاركة التطبيق',
                      onTap: () => Share.share(
                        'الثعلب — تطبيق عربي متكامل: مواقيت الصلاة والأذان، المصحف كامل، '
                        'الأذكار والقبلة، الخزنة المشفّرة، المعرض والصوتيات، وأدوات الدراسة والمساحة. '
                        'معظم ميزاته تعمل بدون إنترنت.\n'
                        'حمّله من هنا: https://github.com/au7md/thalab/releases/latest',
                        subject: 'تطبيق الثعلب',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _FooterButton(
                      icon: Icons.volunteer_activism_rounded,
                      label: 'عن المطور',
                      onTap: () => showDeveloperSheet(context),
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
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final secondary = theme.colorScheme.secondary;
    final avatar = getAvatarOption(_hub.userAvatarId);
    final khatmahPct = ((_hub.khatmahRead / 604) * 100).clamp(0, 100).round();
    final studyPct = (_hub.studyProgress * 100).round();

    return PressableScale(
      onTap: () => _pushAndRefresh(const UserProfileScreen()),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [primary, secondary],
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
                            ? _greeting()
                            : '${_greeting()}، ${_hub.userName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _dateLine(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left_rounded, color: Colors.white),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _heroPill(
                  Icons.local_fire_department_rounded,
                  '${_hub.streakDays} يوم',
                ),
                const SizedBox(width: 8),
                _heroPill(
                  Icons.military_tech_rounded,
                  'مستوى ${_hub.userLevel}',
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _hub.userRankTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11.5),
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
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'متبقي ${_hub.xpToNextLevel} نقطة للمستوى ${_hub.userLevel + 1}',
              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _heroMetric(
                    'العادات',
                    '${_hub.completedHabitsCount}/${_hub.habits.length}',
                  ),
                  _heroDivider(),
                  _heroMetric(
                    'التركيز',
                    '${_hub.focusTodayMinutes}/${_hub.dailyFocusGoalMinutes}د',
                  ),
                  _heroDivider(),
                  _heroMetric('الدراسة', '$studyPct%'),
                  _heroDivider(),
                  _heroMetric('الختمة', '$khatmahPct%'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String label, String value) {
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
              style: const TextStyle(
                color: Colors.white,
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
              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroDivider() =>
      Container(width: 1, height: 24, color: Colors.white24);

  // ------------------------------------------------------------- weekly card
  Widget _buildWeekCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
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
              const Flexible(
                child: Text(
                  'التزامك آخر 7 أيام',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_hub.unlockedBadgesCount}/6 أوسمة',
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
                          duration: const Duration(milliseconds: 450),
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
                          _dayLetters[days[i].key.weekday - 1],
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: i == days.length - 1
                                ? FontWeight.w900
                                : FontWeight.w500,
                            color: i == days.length - 1
                                ? primary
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
  Widget _chipWrap(List<MoreTool> list) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in list)
          PressableScale(
            onTap: () => _openTool(t),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: t.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: t.color.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(t.icon, color: t.color, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    t.title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final theme = Theme.of(context);
    return TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() => _query = v),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'ابحث عن أداة أو قسم...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: 'مسح البحث',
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
            color: selected ? Colors.white : primary,
          ),
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: primary,
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : onSurface,
          ),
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
            'الكل',
            Icons.apps_rounded,
            _category == null,
            () => setState(() => _category = null),
          ),
          for (final c in MoreCategory.values)
            chip(
              c.label,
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
class _ToolTile extends StatelessWidget {
  final MoreTool tool;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ToolTile({
    required this.tool,
    required this.isFavorite,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tool.color.withValues(alpha: 0.28)),
        ),
        child: Stack(
          children: [
            if (isFavorite)
              PositionedDirectional(
                top: 0,
                end: 0,
                child: Icon(Icons.star_rounded, color: tool.color, size: 15),
              ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tool.color.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(tool.icon, color: tool.color, size: 22),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tool.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoModuleCard extends StatelessWidget {
  final MoreTool tool;
  final String badge;
  final VoidCallback onTap;

  const _BentoModuleCard({
    required this.tool,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = tool.color;
    return PressableScale(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              accent.withValues(alpha: isDark ? 0.22 : 0.11),
              theme.cardColor
            ],
            begin: AlignmentDirectional.topEnd,
            end: AlignmentDirectional.bottomStart,
          ),
          borderRadius: BorderRadius.circular(24),
          border:
              Border.all(color: accent.withValues(alpha: isDark ? 0.35 : 0.26)),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -10,
              bottom: -14,
              child: Icon(tool.icon,
                  size: 74, color: accent.withValues(alpha: 0.09)),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(tool.icon, color: accent, size: 21),
                      ),
                      Flexible(
                        child: Container(
                          margin: const EdgeInsetsDirectional.only(start: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    tool.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tool.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: thalabMuted(context),
                      fontSize: 10.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Icon(icon, color: primary, size: 20),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 1.4,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primary.withValues(alpha: 0.35),
                  primary.withValues(alpha: 0.0)
                ],
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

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
