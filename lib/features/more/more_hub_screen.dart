// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/transitions.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_expression.dart';
import '../../core/locale_format.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/theme.dart';
import '../../core/update_checker.dart';
import '../../core/vault_visibility.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'developer_sheet.dart';
import 'more_hub_widgets.dart';
import 'more_registry.dart';
import 'system/profile_and_settings.dart';
import 'system/update_banner.dart';

/// رئيسية «المزيد» — «أ · لوحة حية» المعتمدة: بلا AppBar تقليدي،
/// عنوان وثلاثة اختصارات أعلى اليسار (نهاية الصف في RTL: إعدادات،
/// 🌿 بطاقة تعريف المطوّر، شمس/قمر)، ويدجت هوية ديناميكية بالثعلب، كارت
/// صدقة جارية عريض، طلاب وتركيز متوازيتان، «جيب الثعلب السري»
/// عريض داكن، ثم «صندوق الأدوات» وكروت مستقلة مفرودة (عمر،
/// كلمات مرور، محلل نصوص، QR، نسخ احتياطي، ملاحظات سريعة،
/// مشاركة التطبيق) بلا أي عنوان فاصل آخر وبلا تكرار ملف/إعدادات
/// أسفل الصفحة.
class MoreHubScreen extends StatefulWidget {
  const MoreHubScreen({super.key});

  @override
  State<MoreHubScreen> createState() => _MoreHubScreenState();
}

class _MoreHubScreenState extends State<MoreHubScreen>
    with WidgetsBindingObserver {
  final _hub = ThalabHubService.instance;
  int _hijriOffset = 0;
  bool _wasActive = true;

  /// نسخة أحدث وجدها فحص الـ١٠ أيام التلقائي ولم تُخفَ بعد.
  String? _updateVersion;

  /// بايتات صورة الملف مفكوكة مرة واحدة لكل قيمة محفوظة:
  /// فكّ base64 من جديد في كل بناء كان يعطي MemoryImage بهوية
  /// جديدة فتُعاد إعادة فكّ الصورة نفسها مع كل تحديث للوحة.
  String _photoB64Seen = '';
  Uint8List? _photoBytesSeen;

  Uint8List? get _profilePhotoBytes {
    final b64 = _hub.profilePhotoB64;
    if (b64 != _photoB64Seen) {
      _photoB64Seen = b64;
      try {
        _photoBytesSeen = b64.isEmpty ? null : base64Decode(b64);
      } catch (_) {
        _photoBytesSeen = null;
      }
    }
    return _photoBytesSeen;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hub.init();
    VaultVisibility.load();
    _loadHijriOffset();
    _checkForUpdate();
  }

  /// فحص التحديث التلقائي عند فتح «المزيد»: يحترم إيقاف
  /// المستخدم واستحقاق الـ١٠ أيام داخل UpdateChecker نفسه،
  /// فلا شبكة إلا عند الاستحقاق، والتنبيه شريط هادئ هنا فقط.
  Future<void> _checkForUpdate() async {
    final version = await UpdateChecker.newerVersion();
    if (mounted && version != null) {
      setState(() => _updateVersion = version);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    // عند الرجوع لتبويب «المزيد» نحدّث الأرقام (الدراسة/التركيز
    // قد تغيّرا في أركانهما).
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
    await tool.open(context);
    if (mounted) _hub.refresh();
  }

  Future<void> _pushAndRefresh(Widget page) async {
    await Navigator.push(context, ThalabPageRoute(builder: (_) => page));
    if (mounted) _hub.refresh();
  }

  String _cornerBadge(AppLocalizations l10n, String id) => switch (id) {
    'student_hub' => l10n.moreHubModuleSubjects(
      _hub.subjects.length,
      (_hub.studyProgress * 100).round(),
    ),
    'focus' => l10n.moreHubModuleFocusToday(_hub.focusTodayMinutes),
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final student = MoreRegistry.byId('student_hub')!;
    final focus = MoreRegistry.byId('focus')!;
    final pocket = MoreRegistry.byId('vault')!;
    final sadaqah = MoreRegistry.byId('sadaqah')!;
    // كروت صندوق الأدوات بترتيب التصميم، والملاحظات والمشاركة
    // كروت عادية ضمن نفس التتابع بلا عنوان فاصل.
    final toolbox = [
      for (final id in ['age', 'password', 'text', 'qr', 'backup', 'notes'])
        MoreRegistry.byId(id)!,
    ];

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        var entrance = 0;
        Widget enter(Widget child) =>
            MoreEntrance(index: entrance++, child: child);
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
              children: [
                enter(_buildHeader(context)),
                if (_updateVersion != null) ...[
                  const SizedBox(height: 12),
                  enter(
                    UpdateBanner(
                      version: _updateVersion!,
                      onDismiss: () async {
                        await UpdateChecker.dismiss(_updateVersion!);
                        if (mounted) {
                          setState(() => _updateVersion = null);
                        }
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                enter(_buildIdentity(context)),
                const SizedBox(height: 13),
                enter(
                  MoreSadaqahCard(
                    key: const ValueKey('more-sadaqah-card'),
                    tool: sadaqah,
                    onTap: () => _openTool(sadaqah),
                  ),
                ),
                const SizedBox(height: 13),
                enter(
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: MoreCornerCard(
                          tool: student,
                          badge: _cornerBadge(l10n, student.id),
                          onTap: () => _openTool(student),
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: MoreCornerCard(
                          tool: focus,
                          badge: _cornerBadge(l10n, focus.id),
                          onTap: () => _openTool(focus),
                        ),
                      ),
                    ],
                  ),
                ),
                // إخفاء الخزنة من «المزيد» بطلب المستخدم: البطاقة
                // ومسافتها تختفيان، والوصول بالضغط المطوّل على
                // تبويب «المزيد» في الشريط السفلي.
                ValueListenableBuilder<bool>(
                  valueListenable: VaultVisibility.hidden,
                  builder: (context, vaultHidden, _) => vaultHidden
                      ? const SizedBox.shrink()
                      : Column(
                          children: [
                            const SizedBox(height: 13),
                            enter(
                              MorePocketCard(
                                tool: pocket,
                                onTap: () => _openTool(pocket),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 22),
                enter(
                  MoreSectionHeader(
                    title: l10n.moreHubToolbox,
                    icon: Icons.handyman_rounded,
                  ),
                ),
                const SizedBox(height: 12),
                for (final tool in toolbox) ...[
                  enter(
                    MoreToolCard(
                      key: ValueKey('more-tool-${tool.id}'),
                      icon: tool.icon,
                      color: tool.color,
                      title: tool.titleFor(l10n),
                      subtitle: tool.subtitleFor(l10n),
                      onTap: () => _openTool(tool),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                enter(
                  MoreToolCard(
                    key: const ValueKey('more-tool-share'),
                    icon: Icons.share_rounded,
                    color: MoreSunny.ember,
                    title: l10n.moreHubShareApp,
                    subtitle: l10n.moreHubShareSubtitle,
                    onTap: () => showShareAppSheet(context),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// العنوان وثلاثة اختصارات متناسقة في نهاية الصف (أعلى اليسار
  /// في RTL): ترس إعدادات، ورقة 🌿 تفتح بطاقة تعريف المطوّر
  /// (صدقة جارية بكارتها المستقل أسفلها)، شمس/قمر يبدّل فعليًا.
  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.navMore,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
        ),
        _shortcut(
          context,
          key: const ValueKey('more-shortcut-settings'),
          icon: Icons.settings_rounded,
          color: MoreSunny.ember,
          tooltip: l10n.commonSettings,
          onTap: () => _pushAndRefresh(const AppSettingsScreen()),
        ),
        const SizedBox(width: 8),
        _shortcut(
          context,
          key: const ValueKey('more-shortcut-developer'),
          icon: Icons.eco_rounded,
          color: MoreSunny.sageDeep,
          tooltip: l10n.settingsAboutDeveloperTitle,
          onTap: () => showDeveloperSheet(context),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.instance.mode,
          builder: (context, mode, _) {
            final dark = ThemeController.instance.isDark;
            return _shortcut(
              context,
              key: const ValueKey('more-shortcut-theme'),
              icon: dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: MoreSunny.goldDeep,
              tooltip: dark
                  ? l10n.moreHubThemeLightTooltip
                  : l10n.moreHubThemeDarkTooltip,
              onTap: () => ThemeController.instance.toggle(),
            );
          },
        ),
      ],
    );
  }

  Widget _shortcut(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: PressableScale(
        key: key,
        onTap: onTap,
        semanticLabel: tooltip,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Icon(
            icon,
            size: 21,
            color: thalabColorOnSurface(
              color,
              theme.brightness == Brightness.dark,
              3.2,
            ),
          ),
        ),
      ),
    );
  }

  /// ويدجت هوية ديناميكية: صورة المستخدم من جهازه أو تعبير الثعلب
  /// المستقل وشارة مزاجه، الاسم أو التحية، النبذة إن وجدت وإلا
  /// التاريخ الهجري/الميلادي، على تدرج دافئ. نقرها يفتح الملف.
  Widget _buildIdentity(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expression = FoxExpression.fromId(_hub.profileMoodId);
    final photoBytes = _profilePhotoBytes;
    final greeting = LocaleFormat.greeting(l10n, DateTime.now().hour);
    final bio = _hub.profileBio.trim();
    // بطاقة الهوية تتمدد لتصبح شاشة الملف (OpenContainer)،
    // وعند الرجوع تتحدث بياناتها كما كان الدفع العادي يفعل.
    return ThalabOpenCard(
      openBuilder: (_) => const UserProfileScreen(),
      onClosed: () {
        if (mounted) _hub.refresh();
      },
      closedBuilder: (context, open) => PressableScale(
      key: const ValueKey('more-identity'),
      onTap: open,
      semanticLabel: l10n.profileTitle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
        decoration: BoxDecoration(
          gradient: ThalabPalette.heroGradient(context),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              // ليلًا ظل أسود هادئ لا توهّج بلون التمييز.
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withValues(alpha: 0.36)
                  : Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.30),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          children: [
            // صورة المستخدم من جهازه إن اختارها، وإلا تعبير الثعلب؛
            // حذفها من الملف يرجع بالتعبير هنا تلقائيًا.
            if (photoBytes != null)
              Stack(
                alignment: AlignmentDirectional.bottomEnd,
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundImage: MemoryImage(photoBytes),
                  ),
                  Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: expression.badgeColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Icon(
                      expression.badgeIcon,
                      size: 11,
                      color: expression.badgeColor,
                    ),
                  ),
                ],
              )
            else
              FoxExpressionAvatar(expression: expression, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _hub.userName.isEmpty
                        ? greeting
                        : l10n.moreHubGreetingWithName(greeting, _hub.userName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ThalabPalette.onHero(context),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    bio.isNotEmpty ? bio : _dateLine(l10n),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ThalabPalette.onHero(context)
                          .withValues(alpha: 0.85),
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _identityChip(
                        l10n.profileMoodToday(expression.labelFor(l10n)),
                      ),
                      _identityChip(l10n.moreHubIdentityTag),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const MoreOpenArrow(color: MoreSunny.emberDeep),
          ],
        ),
      ),
      ),
    );
  }

  Widget _identityChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: ThalabPalette.onHero(context),
          fontSize: 12,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
      ),
    );
  }
}
