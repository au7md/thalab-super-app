// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/locale_format.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'more_hub_widgets.dart';
import 'more_registry.dart';
import 'system/profile_and_settings.dart';

/// قسم «المزيد» الجديد كما في المحاكاة المعتمدة: ملف شخصي مصغر
/// أعلى، ركن الطلاب وواحة التركيز، «جيب الثعلب السري» بطاقة
/// داكنة بعرض كامل، أدوات QR وأدوات صغيرة ونسخ احتياطي ومشاركة
/// التطبيق، ثم إعدادات وملف شخصي. بلا مفضلة ولا أخيرة ولا بطاقة
/// أسبوع ولا بحث أدوات ولا مداخل مكررة ولا أي محذوف.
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hub.init();
    _loadHijriOffset();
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
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) _hub.refresh();
  }

  String _cornerBadge(AppLocalizations l10n, String id) => switch (id) {
        'student_hub' => l10n.moreHubModuleSubjects(
            _hub.subjects.length, (_hub.studyProgress * 100).round()),
        'focus' => l10n.moreHubModuleFocusToday(_hub.focusTodayMinutes),
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final student = MoreRegistry.byId('student_hub')!;
    final focus = MoreRegistry.byId('focus')!;
    final pocket = MoreRegistry.byId('vault')!;
    final qr = MoreRegistry.byId('qr')!;
    final backup = MoreRegistry.byId('backup')!;

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: Text(l10n.navMore)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            children: [
              MoreEntrance(index: 0, child: _buildMiniProfile(context)),
              const SizedBox(height: 18),
              MoreEntrance(
                index: 1,
                child: MoreSectionHeader(
                  title: l10n.rafiqHomeArkanak,
                  icon: Icons.grid_view_rounded,
                ),
              ),
              const SizedBox(height: 10),
              MoreEntrance(
                index: 2,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: MoreCornerCard(
                        tool: student,
                        badge: _cornerBadge(l10n, student.id),
                        onTap: () => _openTool(student),
                      ),
                    ),
                    const SizedBox(width: 10),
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
              const SizedBox(height: 10),
              MoreEntrance(
                index: 3,
                child: MorePocketCard(
                  tool: pocket,
                  onTap: () => _openTool(pocket),
                ),
              ),
              const SizedBox(height: 20),
              MoreEntrance(
                index: 4,
                child: MoreSectionHeader(
                  title: l10n.moreHubToolbox,
                  icon: Icons.handyman_rounded,
                ),
              ),
              const SizedBox(height: 10),
              MoreEntrance(
                index: 5,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: MoreToolTile(
                        icon: qr.icon,
                        color: qr.color,
                        label: 'QR',
                        onTap: () => _openTool(qr),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MoreToolTile(
                        icon: Icons.calculate_rounded,
                        color: MoreSunny.sage,
                        label: l10n.moreCategoryTools,
                        onTap: () => showSmallToolsSheet(
                          context,
                          onOpen: _openTool,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MoreToolTile(
                        icon: backup.icon,
                        color: backup.color,
                        label: backup.titleFor(l10n),
                        onTap: () => _openTool(backup),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MoreToolTile(
                        icon: Icons.share_rounded,
                        color: MoreSunny.ember,
                        label: l10n.moreHubShareApp,
                        onTap: () => showShareAppSheet(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              MoreEntrance(
                index: 6,
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Column(
                    children: [
                      MoreListRow(
                        icon: Icons.settings_rounded,
                        label: l10n.commonSettings,
                        onTap: () =>
                            _pushAndRefresh(const AppSettingsScreen()),
                      ),
                      MoreListRow(
                        icon: Icons.person_rounded,
                        label: l10n.profileTitle,
                        showDivider: false,
                        onTap: () =>
                            _pushAndRefresh(const UserProfileScreen()),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// ملف شخصي مصغر أعلى الشاشة: الثعلب شفاف بلا خلفية، الاسم
  /// (أو التحية) والتاريخ، ونقره يفتح الملف الشخصي.
  Widget _buildMiniProfile(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final avatar = getAvatarOption(_hub.userAvatarId);
    final greeting = LocaleFormat.greeting(l10n, DateTime.now().hour);
    return PressableScale(
      onTap: () => _pushAndRefresh(const UserProfileScreen()),
      semanticLabel: l10n.profileTitle,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(
          children: [
            Stack(
              alignment: AlignmentDirectional.bottomEnd,
              children: [
                FoxMascot(size: 52, mood: avatar.mood, showBadge: false),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Text(
                    avatar.emoji,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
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
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _dateLine(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
}
