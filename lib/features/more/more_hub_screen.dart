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

import '../../core/fox_expression.dart';
import '../../core/locale_format.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/theme.dart';
import '../../core/app_info.dart';
import '../../core/update_checker.dart';
import '../../core/vault_visibility.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'alarm/alarm_models.dart';
import 'alarm/alarm_service.dart';
import 'about_screen.dart';
import 'more_hub_widgets.dart';
import 'more_registry.dart';
import 'system/profile_and_settings.dart';
import 'system/report_problem.dart';
import 'system/update_banner.dart';
import '../../core/error_log.dart';
import '../../core/double_push_guard.dart';

/// رئيسية «المزيد» بشكل ١ وبلا دفتر (2026-12-26): عنوان
/// وزر الوضع فقط، ملف شخصي «دفترك الأنيق»، ثم ثلاثة أقسام
/// فقط — أدواتك اليومية (منبّه الثعلب وحده ببطاقة عريضة:
/// القادم الحقيقي ووقته وكبسولات التكرار والاهتزاز)، حمايتك
/// (خزنة عريضة بالثعلب)، تطبيقك (المظهر واللغة، النسخ
/// الاحتياطي، حول التطبيق). بلا ركن/بطاقة إعدادات وبلا
/// دفتر ملاحظات وبلا بحث وبلا سطر «يومك».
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

  /// نسخة أحدث وجدها فحص الشهر التلقائي ولم تُخفَ بعد.
  String? _updateVersion;

  /// حالة البطاقات الحقيقية: المنبّه القادم ووقت آخر نسخة
  /// احتياطية. تُقرأ من التفضيلات
  /// مباشرة بلا آثار جانبية (لا استهلاك أحداث منبّه ولا
  /// تثبيت مواعيد من مجرد فتح «المزيد»).
  (FoxAlarm, DateTime)? _nextAlarm;
  DateTime? _lastBackupAt;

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
      } catch (e) {
        ErrorLog.instance.record(
          'profile: avatar base64 decode failed',
          StackTrace.current,
          kind: 'profile',
          where: 'profile:photo-decode',
          errorType: '${e.runtimeType}',
        );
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
    // ثعلب الخزنة جاهز من أول إطار بلا ظهور متأخر.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        precacheImage(
          const AssetImage('assets/images/onboarding/fox_key.webp'),
          context,
        );
      }
    });
    _loadHijriOffset();
    _loadCardStates();
    _checkForUpdate();
  }

  /// فحص التحديث التلقائي عند فتح «المزيد»: يحترم إيقاف
  /// المستخدم واستحقاق الشهر داخل UpdateChecker نفسه،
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

  /// قراءة حالات البطاقات من مفاتيح التفضيلات القائمة نفسها
  /// (منبّه/نسخ) بفكّ متسامح: أي بيانات تالفة تعني
  /// حالة فارغة صادقة لا تعطلًا ولا أرقامًا مخترعة.
  Future<void> _loadCardStates() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    (FoxAlarm, DateTime)? next;
    try {
      final rawAlarms = prefs.getString(AlarmService.alarmsKey);
      final decoded = rawAlarms == null ? null : jsonDecode(rawAlarms);
      if (decoded is List) {
        for (final alarm
            in decoded.map(FoxAlarm.fromJson).whereType<FoxAlarm>()) {
          final when = nextAlarmOccurrence(alarm);
          if (when != null && (next == null || when.isBefore(next.$2))) {
            next = (alarm, when);
          }
        }
      }
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'more-hub:alarm-state');
    }

    final backupMs = prefs.getInt('last_backup_at_ms');
    if (!mounted) return;
    setState(() {
      _nextAlarm = next;
      _lastBackupAt = backupMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(backupMs);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // عند الرجوع لتبويب «المزيد» نحدّث الهوية وحالات البطاقات
    // (المنبّه قد تغيّر في قسمه).
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_wasActive) {
      _hub.refresh();
      _loadHijriOffset();
      _loadCardStates();
      _checkForUpdate();
    }
    _wasActive = active;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _hub.refresh();
      _loadHijriOffset();
      _loadCardStates();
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

  /// حارس الدفع المزدوج لبطاقات المزيد (600ms كنمط main):
  /// ضغطة مزدوجة كانت تدفع الشاشة مرتين فوق بعضها.
  final _cardPushGuard = DoublePushGuard();

  Future<void> _openTool(MoreTool tool) async {
    if (!_cardPushGuard.allow()) return;
    await tool.open(context);
    if (mounted) {
      _hub.refresh();
      _loadCardStates();
    }
  }

  Future<void> _pushAndRefresh(Widget page) async {
    if (!_cardPushGuard.allow()) return;
    await Navigator.push(context, ThalabPageRoute(builder: (_) => page));
    if (mounted) {
      _hub.refresh();
      _loadCardStates();
    }
  }

  /// أرقام عربية مشرقية في الواجهة العربية كما في التصميم
  /// (العدد والإصدار)، وغربية في الإنجليزية.
  String _digits(String value) {
    if (Localizations.localeOf(context).languageCode != 'ar') return value;
    const eastern = [
      '\u0660',
      '\u0661',
      '\u0662',
      '\u0663',
      '\u0664',
      '\u0665',
      '\u0666',
      '\u0667',
      '\u0668',
      '\u0669',
    ];
    return value.replaceAllMapped(
      RegExp(r'[0-9.]'),
      (m) => m[0] == '.' ? '\u066B' : eastern[int.parse(m[0]!)],
    );
  }

  String? _backupState(AppLocalizations l10n) {
    final at = _lastBackupAt;
    if (at == null) return null;
    final today = alarmDateOnly(DateTime.now());
    final day = alarmDateOnly(at);
    if (day == today) return l10n.alarmToday;
    if (day == today.subtract(const Duration(days: 1))) {
      return l10n.moreHubYesterday;
    }
    return _digits('${at.day}/${at.month}/${at.year}');
  }

  /// حالة بطاقة المظهر واللغة الحقيقية: الوضع الحالي واسم
  /// الخط المرح، كما في شكل ١ المعتمد.
  String _appearanceState(AppLocalizations l10n) {
    final theme = ThemeController.instance;
    final mode = theme.isDark ? l10n.themeDark : l10n.themeLight;
    final plainMode = mode
        .replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), '')
        .trim();
    final font = theme.font.value == ThalabFont.readexPro
        ? l10n.onboardingFontWaraqa
        : l10n.onboardingFontAsil;
    return '$plainMode · ${font.split(' ').last}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final alarm = MoreRegistry.byId('alarm')!;
    final vault = MoreRegistry.byId('vault')!;
    final backup = MoreRegistry.byId('backup')!;
    final developer = MoreRegistry.byId('developer')!;
    final dark = ThalabPalette.isDark(context);
    final next = _nextAlarm;

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        var entrance = 0;
        Widget enter(Widget child) =>
            MoreEntrance(index: entrance++, child: child);
        Widget section(String title) => Padding(
          padding: const EdgeInsetsDirectional.only(start: 2, top: 5),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: ThalabPalette.text(context).withValues(alpha: 0.9),
              height: 1.4,
            ),
          ),
        );
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(13, 16, 13, 120),
              children: [
                enter(_buildHeader(context)),
                if (_updateVersion != null) ...[
                  const SizedBox(height: 11),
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
                const SizedBox(height: 11),
                enter(_buildIdentity(context)),
                const SizedBox(height: 11),
                enter(section(l10n.moreDailyTools)),
                const SizedBox(height: 11),
                enter(
                  _AlarmWideCard(
                    key: const ValueKey('more-tool-alarm'),
                    dark: dark,
                    title: alarm.titleFor(l10n),
                    next: next,
                    onTap: () => _openTool(alarm),
                  ),
                ),
                const SizedBox(height: 11),
                enter(section(l10n.moreProtection)),
                // إخفاء الخزنة من «المزيد» بطلب المستخدم: البطاقة
                // ومسافتها تختفيان، والوصول بالضغط المطوّل على
                // تبويب «المزيد» في الشريط السفلي.
                ValueListenableBuilder<bool>(
                  valueListenable: VaultVisibility.hidden,
                  builder: (context, vaultHidden, _) => vaultHidden
                      ? const SizedBox.shrink()
                      : Column(
                          children: [
                            const SizedBox(height: 11),
                            enter(
                              _VaultCard(
                                title: vault.titleFor(l10n),
                                subtitle: l10n.moreHubVaultSub,
                                state: l10n.moreHubLocked,
                                onTap: () => _openTool(vault),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 11),
                enter(section(l10n.moreYourApp)),
                const SizedBox(height: 11),
                enter(
                  _MoreToolCard(
                    key: const ValueKey('more-tool-appearance'),
                    dark: dark,
                    light: const [Color(0xFFE7DDFF), Color(0xFFCDBCF7)],
                    darkColors: const [Color(0xFF3A2A63), Color(0xFF2B1F4D)],
                    foreground: dark
                        ? const Color(0xFFE7DDFF)
                        : const Color(0xFF3D2470),
                    icon: Icons.dark_mode_rounded,
                    title: l10n.settingsGroupAppearanceLanguage,
                    subtitle: l10n.moreHubAppearanceSub,
                    state: _appearanceState(l10n),
                    onTap: () => _pushAndRefresh(const AppSettingsScreen()),
                  ),
                ),
                const SizedBox(height: 11),
                enter(
                  _MoreToolCard(
                    key: const ValueKey('more-tool-backup'),
                    dark: dark,
                    light: const [Color(0xFFDCEFFB), Color(0xFFB7DCF7)],
                    darkColors: const [Color(0xFF1C4066), Color(0xFF16324F)],
                    foreground: dark
                        ? const Color(0xFFDFF1FF)
                        : const Color(0xFF17507A),
                    icon: Icons.cloud_upload_rounded,
                    title: backup.titleFor(l10n),
                    subtitle: l10n.moreHubBackupSub,
                    state: _backupState(l10n),
                    onTap: () => _openTool(backup),
                  ),
                ),
                const SizedBox(height: 11),
                enter(
                  _AboutCard(
                    dark: dark,
                    title: l10n.moreHubAboutTitle,
                    subtitle:
                        '${l10n.moreHubAboutVersion(_digits(AppInfo.version))}'
                        ' · ${l10n.moreHubAboutSub}',
                    developerLabel: l10n.moreHubDeveloperShort,
                    shareLabel: l10n.moreHubShareShort,
                    reportLabel: l10n.moreHubReportShort,
                    onTap: () => showAboutApp(context),
                    onDeveloper: () => _openTool(developer),
                    onShare: () => showShareAppSheet(context),
                    onReport: () => showReportProblemSheet(context),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// العنوان وزر الوضع فاتح/ليلي فقط كما في شكل ١: لا ترس
  /// إعدادات فوق، فالمظهر واللغة بطاقة في «تطبيقك».
  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.navMore,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
          ),
        ),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.instance.mode,
          builder: (context, mode, _) {
            final dark = ThemeController.instance.isDark;
            return _shortcut(
              context,
              key: const ValueKey('more-shortcut-theme'),
              icon: dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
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
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final dark = ThalabPalette.isDark(context);
    return Tooltip(
      message: tooltip,
      child: PressableScale(
        key: key,
        onTap: onTap,
        semanticLabel: tooltip,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: dark
                ? const Color(0xFF16233F).withValues(alpha: 0.72)
                : Colors.white.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.16)
                  : const Color(0xFFE5D3AE),
            ),
          ),
          child: Icon(icon, size: 19, color: ThalabPalette.text(context)),
        ),
      ),
    );
  }

  /// الملف الشخصي فوق كما في التصميم: ثعلب/صورة المستخدم،
  /// التحية والاسم الحقيقي، التاريخ أو النبذة، وكبسولة
  /// «الملف الشخصي» بسهمها. نقره يفتح الملف التعريفي.
  Widget _buildIdentity(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expression = FoxExpression.fromId(_hub.profileMoodId);
    final photoBytes = _profilePhotoBytes;
    final greeting = LocaleFormat.greeting(l10n, DateTime.now().hour);
    final bio = _hub.profileBio.trim();
    final dark = ThalabPalette.isDark(context);
    return PressableScale(
      key: const ValueKey('more-identity'),
      onTap: () async {
        if (!_cardPushGuard.allow()) return;
        await Navigator.push(
          context,
          ThalabPageRoute(builder: (_) => const UserProfileScreen()),
        );
        if (mounted) _hub.refresh();
      },
      semanticLabel: l10n.profileTitle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: dark
              ? const Color(0xFF16233F).withValues(alpha: 0.66)
              : Colors.white.withValues(alpha: 0.66),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: dark
                ? Colors.white.withValues(alpha: 0.16)
                : const Color(0xFFE5D3AE),
          ),
        ),
        child: Row(
          children: [
            if (photoBytes != null)
              CircleAvatar(radius: 22, backgroundImage: MemoryImage(photoBytes))
            else
              FoxExpressionAvatar(expression: expression, size: 44),
            const SizedBox(width: 10),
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
                      color: ThalabPalette.text(context),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      bio.isNotEmpty ? bio : _dateLine(l10n),
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: ThalabPalette.text(context)
                            .withValues(alpha: 0.75),
                        fontSize: 11.5,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: dark ? const Color(0xFF2A3A5F) : const Color(0xFFF3E2BD),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.moreHubProfileShort,
                    maxLines: 1,
                    style: TextStyle(
                      color: dark
                          ? const Color(0xFFFFD98A)
                          : const Color(0xFF6B4A16),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 13,
                    color: dark
                        ? const Color(0xFFFFD98A)
                        : const Color(0xFF6B4A16),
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

/// بطاقة أداة التصميم المتكامل: تدرّج هادئ بلون القسم،
/// أيقونة ٣٨ في مربع شفاف، عنوان ووصف، وكبسولة حالة
/// حقيقية، صفّية عريضة.
class _MoreToolCard extends StatelessWidget {
  const _MoreToolCard({
    super.key,
    required this.dark,
    required this.light,
    required this.darkColors,
    required this.foreground,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.state,
  });

  final bool dark;
  final List<Color> light;
  final List<Color> darkColors;
  final Color foreground;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? state;
  final VoidCallback onTap;

  Widget _iconBox() => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: dark ? 0.13 : 0.56),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, size: 21, color: foreground),
  );

  Widget _texts() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: foreground,
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          height: 1.4,
        ),
      ),
      Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: foreground.withValues(alpha: 0.78),
          fontSize: 11.5,
          height: 1.5,
        ),
      ),
    ],
  );

  Widget _statePill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: dark ? 0.15 : 0.66),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      state!,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: foreground,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        height: 1.35,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final content = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: dark ? darkColors : light,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7A5A20).withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          _iconBox(),
          const SizedBox(width: 9),
          Expanded(child: _texts()),
          if (state != null) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 104),
              child: _statePill(),
            ),
          ],
        ],
      ),
    );
    return PressableScale(
      onTap: onTap,
      semanticLabel: state == null ? '$title · $subtitle' : '$title · $state',
      child: content,
    );
  }
}

/// بطاقة منبّه الثعلب العريضة وحده في «أدواتك اليومية»
/// (تصميم بلا دفتر 2026-12-26): أيقونة واسم، القادم
/// الحقيقي ووقته كبيرًا، كبسولات التكرار والاهتزاز
/// و«＋ منبّه جديد»، وشمس شروق هادية في الركن.
class _AlarmWideCard extends StatelessWidget {
  const _AlarmWideCard({
    super.key,
    required this.dark,
    required this.title,
    required this.next,
    required this.onTap,
  });

  final bool dark;
  final String title;
  final (FoxAlarm, DateTime)? next;
  final VoidCallback onTap;

  // كبسولة التكرار بالنموذج الجديد: مرة واحدة، أو مخصص
  // (أيام محددة أو كل كام يوم بفاصله الحقيقي).
  String _repeatLabel(AppLocalizations l10n, FoxAlarm alarm) =>
      switch (alarm.repeat) {
        AlarmRepeat.once => l10n.alarmRepeatOnce,
        AlarmRepeat.custom => switch (alarm.customMode) {
          AlarmCustomMode.days => l10n.alarmRepeatCustom,
          AlarmCustomMode.interval => l10n.alarmEveryDaysShort(
            '${alarm.intervalDays}',
          ),
        },
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final foreground = dark ? const Color(0xFFE6EEFF) : const Color(0xFF1D2C52);
    final n = next;
    Widget pill(String label, {bool plus = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: plus
            ? const Color(0xFFF28C28)
            : Colors.white.withValues(alpha: dark ? 0.15 : 0.6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          color: plus ? Colors.white : foreground,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          height: 1.35,
        ),
      ),
    );
    return PressableScale(
      onTap: onTap,
      semanticLabel: n == null
          ? '$title · ${l10n.alarmNoNext}'
          : '$title · ${TimeOfDay(hour: n.$2.hour, minute: n.$2.minute).format(context)}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 106),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: dark
                ? const [Color(0xFF26365F), Color(0xFF1A2749)]
                : const [Color(0xFFDBE7FF), Color(0xFFBCD2FB)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -38,
              bottom: -48,
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: [Color(0xFFFFB35C), Color(0xFFF28C28)],
                  ),
                  color: const Color(0xFFF28C28).withValues(alpha: 0.55),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: dark ? 0.13 : 0.55,
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.alarm_rounded,
                        size: 22,
                        color: foreground,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: foreground,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.4,
                            ),
                          ),
                          Text(
                            n == null
                                ? l10n.alarmNoNext
                                : '${l10n.moreHubAlarmNext} · '
                                      '${n.$1.label.isEmpty ? l10n.moreHubAlarmSub : n.$1.label}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: foreground.withValues(alpha: 0.82),
                              fontSize: 11.5,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (n != null)
                      Text(
                        TimeOfDay(
                          hour: n.$2.hour,
                          minute: n.$2.minute,
                        ).format(context),
                        maxLines: 1,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          height: 1.3,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (n != null) pill(_repeatLabel(l10n, n.$1)),
                    if (n != null)
                      pill(
                        n.$1.vibration == AlarmVibration.off
                            ? l10n.alarmVibrationOff
                            : l10n.moreHubAlarmVibrationOn,
                      ),
                    pill('＋ ${l10n.alarmNew}', plus: true),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// بطاقة الخزنة العريضة البنفسجية بالثعلب بالمفتاح وكبسولة
/// «مقفولة» — نفسها فاتحًا وليليًا كما في التصميم.
class _VaultCard extends StatelessWidget {
  const _VaultCard({
    required this.title,
    required this.subtitle,
    required this.state,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      key: const ValueKey('more-tool-vault'),
      onTap: onTap,
      semanticLabel: '$title · $state',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [Color(0xFF4B3577), Color(0xFF35245C)],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF35245C).withValues(alpha: 0.2),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Image.asset(
                'assets/images/onboarding/fox_key.webp',
                width: 50,
                height: 50,
                fit: BoxFit.contain,
                cacheWidth: (50 * MediaQuery.devicePixelRatioOf(context))
                    .ceil()
                    .clamp(1, 256),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.4,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 11.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_rounded, size: 13, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    state,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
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

/// بطاقة «حول التطبيق» الخضراء آخر الشاشة: الثعلب والإصدار
/// الحقيقي، وكبسولات المطوّر والمشاركة والإبلاغ بأفعالها
/// القائمة نفسها.
class _AboutCard extends StatelessWidget {
  const _AboutCard({
    required this.dark,
    required this.title,
    required this.subtitle,
    required this.developerLabel,
    required this.shareLabel,
    required this.reportLabel,
    required this.onTap,
    required this.onDeveloper,
    required this.onShare,
    required this.onReport,
  });

  final bool dark;
  final String title;
  final String subtitle;
  final String developerLabel;
  final String shareLabel;
  final String reportLabel;
  final VoidCallback onTap;
  final VoidCallback onDeveloper;
  final VoidCallback onShare;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final foreground = dark ? const Color(0xFFE4F5DC) : const Color(0xFF2C5222);
    Widget act(Key key, IconData icon, String label, VoidCallback onTap) {
      return PressableScale(
        key: key,
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: dark ? 0.15 : 0.66),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: foreground),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            key: const ValueKey('more-about-card'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: dark
                    ? const [Color(0xFF274A2E), Color(0xFF1D3A24)]
                    : const [Color(0xFFE6F3DF), Color(0xFFCFE8C2)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF3D6B2A).withValues(alpha: 0.11),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Image.asset(
                    'assets/images/onboarding/fox_wave.webp',
                    width: 48,
                    height: 48,
                    fit: BoxFit.contain,
                    cacheWidth: (48 * MediaQuery.devicePixelRatioOf(context))
                        .ceil()
                        .clamp(1, 256),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground.withValues(alpha: 0.78),
                          fontSize: 11.5,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          act(
                            const ValueKey('more-tool-developer'),
                            Icons.eco_rounded,
                            developerLabel,
                            onDeveloper,
                          ),
                          act(
                            const ValueKey('more-about-share'),
                            Icons.share_rounded,
                            shareLabel,
                            onShare,
                          ),
                          act(
                            const ValueKey('more-about-report'),
                            Icons.flag_rounded,
                            reportLabel,
                            onReport,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
