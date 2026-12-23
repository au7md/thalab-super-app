// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../../core/app_routes.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/app_info.dart';
import '../../../core/design/thalab_design.dart';
import '../../../core/haptics.dart';
import '../../../core/locale_controller.dart';
import '../../../core/motion.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/screen_secure.dart';
import '../../../core/settings_map.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../core/update_checker.dart';
import '../../../core/vault_visibility.dart';
import '../../../l10n/app_localizations.dart';
import '../developer_sheet.dart';
import '../licenses_screen.dart';
import '../more_corner_design.dart';
import 'report_problem.dart';
import '../sources_rights_screen.dart';
import 'update_banner.dart';
import 'widget_customization_screen.dart';

part 'app_settings_appearance_part.dart';

/// إعدادات جديدة بالكامل بأمر أحمد: مجموعات مرتبة قابلة للطي
/// (واحدة مفتوحة في كل مرة فلا شاشة طويلة على الفاضي)، وملخص
/// اختياراتك الحالية في الأعلى، وكل تغيير كبير — الوضع واللون
/// والخط وحجمه واللغة — اختيار معلّق لا يُفعَّل إلا بزر تأكيد،
/// وبلا «حسب الجهاز» نهائيًا: فاتح أو ليلي صريحان.
///
/// بلا مواقيت صلاة وبلا فرق هلال (مكانهما رفيق/التقويم)
/// وبلا ملف شخصي مكرر (مدخله الواحد في «المزيد») — حتى بحث
/// الإعدادات لا يعرضها. لكل إعداد مصدر حقيقة واحد: ما يعيش
/// هنا يُضبط هنا، وما يعيش في شاشة أخرى يوصَل إليه برابط
/// (مركز الإشعارات، الويدجت، النسخ، الجيب، واحة التركيز).
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  bool _notifMaster = true;
  bool _followRinger = true;
  bool _haptic = true;
  bool _vaultSecure = true;
  bool _vaultHidden = false;
  bool _updateCheck = true;

  /// لون التمييز المعروض في المعاينة ولم يُفعَّل بعد: النقر على
  /// مصغّرة يعاين فقط، وزر التفعيل وحده يطبّق — فلا يتغير التطبيق
  /// قبل أن يرى المستخدم شكله باللون الجديد.
  ThalabAccentPreset? _pendingAccent;
  ThemeMode? _pendingMode;
  ThalabFont? _pendingFont;
  Locale? _pendingLocale;
  double? _pendingTextScale;
  UpdateCheckResult? _updateResult;

  /// المجموعة المفتوحة وحدها؛ الباقي مطوي بملخصه، فالشاشة
  /// قصيرة مرتبة بدل قائمة طويلة على الفاضي.
  SettingsSection _openGroup = SettingsSection.appearance;

  final _searchCtrl = TextEditingController();
  String _query = '';

  /// مراسي مجموعات هذه الشاشة: نتيجة بحث لإعداد يعيش هنا تمرّر إليه.
  final Map<SettingsAnchor, GlobalKey> _anchorKeys = {
    for (final a in SettingsAnchor.values) a: GlobalKey(),
  };

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notifMaster = prefs.getBool('notif_master_enabled') ?? true;
      _followRinger = prefs.getBool('adhan_follow_ringer') ?? true;
      _haptic = prefs.getBool('settings_haptic') ?? true;
      _vaultSecure = prefs.getBool(ScreenSecure.prefKey) ?? true;
      _vaultHidden = prefs.getBool(VaultVisibility.prefKey) ?? false;
    });
    final updateCheck = await UpdateChecker.isEnabled();
    if (mounted) setState(() => _updateCheck = updateCheck);
  }

  Future<void> _setMaster(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_master_enabled', v);
    if (mounted) setState(() => _notifMaster = v);
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
  }

  Future<void> _setFollowRinger(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adhan_follow_ringer', v);
    if (mounted) setState(() => _followRinger = v);
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
  }

  Future<void> _setVaultSecure(bool v) async {
    await ScreenSecure.setEnabled(v);
    if (mounted) setState(() => _vaultSecure = v);
  }

  Future<void> _setVaultHidden(bool v) async {
    await VaultVisibility.setHidden(v);
    if (mounted) setState(() => _vaultHidden = v);
  }

  Future<void> _setUpdateCheck(bool v) async {
    await UpdateChecker.setEnabled(v);
    if (mounted) setState(() => _updateCheck = v);
  }

  /// فحص يدوي صريح بطلب المستخدم: يشتغل حتى لو الفحص التلقائي مقفول،
  /// ويعرض حالته بصدق (بيفحص/أحدث نسخة/فيه تحديث/فشل) بدل الصمت.
  Future<void> _checkUpdateNow() async {
    setState(
      () => _updateResult = const UpdateCheckResult(UpdateCheckState.checking),
    );
    final result = await UpdateChecker.check(force: true);
    if (mounted) setState(() => _updateResult = result);
  }

  Future<void> _setHaptic(bool v) async {
    await Haptics.setEnabled(v);
    if (mounted) setState(() => _haptic = v);
    // التفعيل يُسمَع فورًا: اهتزاز فعلي يؤكد أن المفتاح يعمل،
    // والإطفاء صامت كما وعد.
    if (v) await Haptics.mediumImpact();
  }

  String _accentLabel(AppLocalizations l10n, ThalabAccentPreset preset) =>
      preset.labelFor(l10n);

  /// تسميات الوضع في ARB تحمل إيموجي؛ التصميم بلا شكليات
  /// فتُعرض الكلمة وحدها مع أيقونة موحدة.
  String _plainLabel(String label) =>
      label.replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), '').trim();

  // ---------------------------------------------------------- صفوف موحدة
  Widget _switchRow(
    IconData icon,
    Color accent,
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged, {
    bool feedback = true,
  }) {
    return MoreCornerSettingRow(
      icon: icon,
      accent: accent,
      title: title,
      subtitle: subtitle,
      trailing: Switch(
        value: value,
        onChanged: (v) {
          // اهتزاز تبديل فعلي يحترم مفتاح الاهتزاز نفسه.
          if (feedback) Haptics.selectionClick();
          onChanged(v);
        },
      ),
    );
  }

  Widget _navRow(
    IconData icon,
    Color accent,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return MoreCornerCard(
      icon: icon,
      accent: accent,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }

  Widget _updateCheckRow(AppLocalizations l10n) {
    final result = _updateResult;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: result?.state == UpdateCheckState.checking
                ? null
                : _checkUpdateNow,
            icon: const Icon(Icons.system_update_rounded, size: 18),
            label: Text(l10n.updateCheckNow),
          ),
        ),
        if (result != null)
          UpdateBanner.status(
            state: result.state,
            version: result.version,
            onRetry: _checkUpdateNow,
            onDismiss:
                result.state == UpdateCheckState.available &&
                    result.version != null
                ? () async {
                    await UpdateChecker.dismiss(result.version!);
                    if (mounted) setState(() => _updateResult = null);
                  }
                : () => setState(() => _updateResult = null),
          ),
      ],
    );
  }

  // ---------------------------------------------------------- خريطة البحث
  String _sectionTitleText(AppLocalizations l10n, SettingsSection section) =>
      switch (section) {
        SettingsSection.appearance => l10n.settingsAppearanceGroup,
        SettingsSection.language => l10n.settingsLanguageGroup,
        SettingsSection.notifications => l10n.settingsNotificationsGroup,
        SettingsSection.dataPrivacy => l10n.settingsDataPrivacyGroup,
        SettingsSection.experience => l10n.settingsExperienceGroup,
        SettingsSection.aboutHelp => l10n.settingsAboutGroup,
      };

  IconData _sectionIcon(SettingsSection section) => switch (section) {
    SettingsSection.appearance => Icons.palette_rounded,
    SettingsSection.language => Icons.language_rounded,
    SettingsSection.notifications => Icons.notifications_rounded,
    SettingsSection.dataPrivacy => Icons.shield_rounded,
    SettingsSection.experience => Icons.tune_rounded,
    SettingsSection.aboutHelp => Icons.info_outline_rounded,
  };

  /// عنوان الإدخال ووصفه من ARB — السجل في settings_map يحمل المعرّف
  /// وكلمات البحث فقط، فلا نص معروض مكرر خارج التوطين.
  (String, String) _entryText(
    AppLocalizations l10n,
    SettingsEntry e,
  ) => switch (e.id) {
    'theme_mode' => (l10n.settingsThemeModeTitle, l10n.settingsThemeModeSub),
    'accent_color' => (l10n.settingsAccentTitle, l10n.settingsAccentSub),
    'app_font' => (l10n.settingsFontTitle, l10n.settingsFontSub),
    'home_widgets' => (l10n.settingsWidgetsTitle, l10n.settingsWidgetsSub),
    'text_size' => (l10n.settingsTextSizeTitle, l10n.settingsTextSizeSub),
    'vault_open' => (l10n.settingsVaultOpenTitle, l10n.settingsVaultOpenSub),
    'reduce_motion' => (
      l10n.settingsReduceMotion,
      l10n.settingsReduceMotionSub,
    ),
    'focus_oasis' => (l10n.settingsFocusTitle, l10n.settingsFocusSub),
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
    'backup' => (l10n.settingsBackupTitle, l10n.settingsBackupSub),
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

  IconData _entryIcon(SettingsEntry e) => switch (e.id) {
    'theme_mode' => Icons.brightness_6_rounded,
    'accent_color' => Icons.palette_rounded,
    'app_font' => Icons.text_fields_rounded,
    'home_widgets' => Icons.widgets_rounded,
    'text_size' => Icons.format_size_rounded,
    'vault_open' => Icons.lock_rounded,
    'reduce_motion' => Icons.motion_photos_off_rounded,
    'focus_oasis' => Icons.timer_rounded,
    'language' => Icons.language_rounded,
    'all_notifications' => Icons.notifications_rounded,
    'follow_ringer' => Icons.volume_off_rounded,
    'notifications_center' => Icons.notifications_active_rounded,
    'backup' => Icons.cloud_sync_rounded,
    'vault_secure' => Icons.lock_rounded,
    'vault_hidden' => Icons.visibility_off_rounded,
    'haptics' => Icons.vibration_rounded,
    'update_check' => Icons.system_update_rounded,
    'licenses' => Icons.description_rounded,
    'error_log' => Icons.bug_report_rounded,
    'report_problem' => Icons.support_agent_rounded,
    'about_developer' => Icons.code_rounded,
    'sources_rights' => Icons.verified_user_rounded,
    _ => Icons.settings_rounded,
  };

  Color _entryAccent(SettingsEntry e) => switch (e.section) {
    SettingsSection.notifications => ThalabPalette.goldDeep,
    SettingsSection.dataPrivacy => MoreCornerColors.backup,
    SettingsSection.experience => ThalabPalette.sage,
    _ => MoreCornerColors.settings,
  };

  /// فتح إدخال من نتيجة بحث: تمرير لموضعه هنا، أو رابط عميق لشاشته
  /// الأصلية — بلا نسخ أي حالة إعداد إلى هذه الشاشة.
  void _openEntry(SettingsEntry e) {
    switch (e.destination) {
      case SettingsDestination.inPlace:
        setState(() {
          _query = '';
          _searchCtrl.clear();
          _openGroup = e.section;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _anchorKeys[e.anchor]?.currentContext;
          if (ctx == null || !mounted) return;
          Scrollable.ensureVisible(
            ctx,
            duration: ThalabMotion.effective(context, ThalabMotion.page),
            curve: ThalabMotion.enter,
            alignment: 0.02,
          );
        });
      case SettingsDestination.notificationsHub:
        AppRoutes.push(context, AppRoute.notificationsHub);
      case SettingsDestination.backup:
        AppRoutes.push(context, AppRoute.backup);
      case SettingsDestination.errorLog:
        AppRoutes.push(context, AppRoute.errorLog);
      case SettingsDestination.licenses:
        showThalabLicenses(context);
      case SettingsDestination.reportProblem:
        showReportProblemSheet(context);
      case SettingsDestination.developer:
        showDeveloperSheet(context);
      case SettingsDestination.sourcesRights:
        showSourcesRights(context);
      case SettingsDestination.widgetCustomization:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const WidgetCustomizationScreen(),
          ),
        );
      case SettingsDestination.vault:
        AppRoutes.push(context, AppRoute.vault2);
      case SettingsDestination.focus:
        AppRoutes.push(context, AppRoute.pomodoro);
    }
  }

  Widget _searchField(AppLocalizations l10n) {
    return TextField(
      controller: _searchCtrl,
      textInputAction: TextInputAction.search,
      onChanged: (v) => setState(() => _query = v),
      decoration: InputDecoration(
        hintText: l10n.settingsSearchHint,
        hintStyle: TextStyle(color: ThalabPalette.muted(context)),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: ThalabPalette.readable(context, MoreCornerColors.settings),
        ),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.settingsSearchClear,
                icon: const Icon(Icons.clear_rounded),
                onPressed: () => setState(() {
                  _query = '';
                  _searchCtrl.clear();
                }),
              ),
        filled: true,
        fillColor: ThalabPalette.card(context),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.lg),
          borderSide: BorderSide(color: ThalabPalette.border(context)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.lg),
          borderSide: BorderSide(color: ThalabPalette.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.lg),
          borderSide: BorderSide(
            color: ThalabPalette.readable(context, MoreCornerColors.settings),
            width: 1.6,
          ),
        ),
      ),
    );
  }

  /// نتائج البحث مجمّعة على أقسام الخريطة، والأقسام الفارغة لا تظهر.
  /// خريطة الإعدادات لا تحمل إدخالات ملف/مواقيت/هلال أصلًا، فلا
  /// قائمة حجب هنا.
  List<Widget> _searchResults(AppLocalizations l10n) {
    final results = searchSettingsMap(
      _query,
      entries: kSettingsMap,
      displayTextOf: (e) {
        final (title, sub) = _entryText(l10n, e);
        return '$title $sub';
      },
      sectionTextOf: (s) => _sectionTitleText(l10n, s),
    );
    if (results.isEmpty) {
      return [
        const SizedBox(height: 36),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.settings,
          ),
          child: Column(
            children: [
              const MoreCornerIcon(
                icon: Icons.search_off_rounded,
                accent: MoreCornerColors.settings,
                size: 56,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.settingsNoResultsTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: ThalabType.title,
                  fontWeight: ThalabType.heavy,
                  color: ThalabPalette.text(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.settingsNoResultsSub,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: ThalabType.bodySm,
                  color: ThalabPalette.muted(context),
                  height: ThalabType.captionLineHeight,
                ),
              ),
            ],
          ),
        ),
      ];
    }
    return [
      for (final (section, entries) in groupSettingsEntries(results)) ...[
        MoreCornerSectionTitle(
          title: _sectionTitleText(l10n, section),
          icon: _sectionIcon(section),
        ),
        for (final e in entries) ...[
          MoreCornerCard(
            icon: _entryIcon(e),
            accent: _entryAccent(e),
            title: _entryText(l10n, e).$1,
            subtitle: _entryText(l10n, e).$2,
            onTap: () => _openEntry(e),
            trailing: e.destination == SettingsDestination.inPlace
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: MoreCornerColors.settings.withValues(alpha: 0.14),
                      borderRadius: ThalabRadius.pillAll,
                    ),
                    child: Text(
                      l10n.settingsHereBadge,
                      style: TextStyle(
                        fontSize: ThalabType.caption,
                        fontWeight: ThalabType.bold,
                        color: ThalabPalette.readable(
                          context,
                          MoreCornerColors.settings,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
          if (e != entries.last) moreCornerGap,
        ],
      ],
    ];
  }

  String _groupSub(AppLocalizations l10n, SettingsSection section) =>
      switch (section) {
        SettingsSection.appearance => l10n.settingsGroupAppearanceSub,
        SettingsSection.language => l10n.settingsGroupLanguageSub,
        SettingsSection.notifications => l10n.settingsGroupNotificationsSub,
        SettingsSection.dataPrivacy => l10n.settingsGroupDataSub,
        SettingsSection.experience => l10n.settingsGroupExperienceSub,
        SettingsSection.aboutHelp => l10n.settingsGroupAboutSub,
      };

  SettingsAnchor? _groupAnchor(SettingsSection section) => switch (section) {
    SettingsSection.appearance => SettingsAnchor.appearance,
    SettingsSection.language => SettingsAnchor.language,
    SettingsSection.notifications => SettingsAnchor.notifications,
    SettingsSection.dataPrivacy => SettingsAnchor.dataPrivacy,
    SettingsSection.experience => SettingsAnchor.experience,
    SettingsSection.aboutHelp => null,
  };

  /// مجموعة مطوية بعنوانها وملخصها؛ فتح واحدة يطوي الباقي،
  /// فكل شيء مع بعضه والشاشة قصيرة بلا زحمة.
  Widget _group(
    AppLocalizations l10n,
    SettingsSection section,
    List<Widget> children,
  ) {
    final open = _openGroup == section;
    final anchor = _groupAnchor(section);
    final header = PressableScale(
      onTap: () {
        Haptics.selectionClick();
        setState(() => _openGroup = section);
      },
      semanticLabel: _sectionTitleText(l10n, section),
      selected: open,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: moreCornerCardDecoration(
          context,
          accent: MoreCornerColors.settings,
          emphasized: open,
        ),
        child: Row(
          children: [
            MoreCornerIcon(
              icon: _sectionIcon(section),
              accent: MoreCornerColors.settings,
              size: 44,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _sectionTitleText(l10n, section),
                    style: TextStyle(
                      fontSize: ThalabType.title,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _groupSub(l10n, section),
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      color: ThalabPalette.muted(context),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: ThalabMotion.effective(context, ThalabMotion.navItem),
              child: Icon(
                Icons.expand_more_rounded,
                color: ThalabPalette.muted(context),
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (anchor != null)
          KeyedSubtree(key: _anchorKeys[anchor], child: header)
        else
          header,
        // المحتوى المطوي لا يُبنى أصلًا: أخف، ولا يقرأه قارئ
        // الشاشة وهو مخفي.
        AnimatedSize(
          duration: ThalabMotion.effective(context, ThalabMotion.navItem),
          curve: ThalabMotion.enter,
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  /// ملخص اختياراتك الحالية في رقائق هادئة أعلى المجموعات.
  Widget _summaryChips(AppLocalizations l10n) {
    Widget chip(IconData icon, String label) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: MoreCornerColors.settings.withValues(alpha: 0.12),
        borderRadius: ThalabRadius.pillAll,
        border: Border.all(color: ThalabPalette.border(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: ThalabPalette.readable(context, MoreCornerColors.settings),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: ThalabType.bodySm,
              fontWeight: ThalabType.bold,
              color: ThalabPalette.text(context),
            ),
          ),
        ],
      ),
    );
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance.mode,
      builder: (_, mode, __) => ValueListenableBuilder<ThalabFont>(
        valueListenable: ThemeController.instance.font,
        builder: (_, font, __) => ValueListenableBuilder<Locale>(
          valueListenable: LocaleController.instance.locale,
          builder: (_, locale, __) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              chip(
                mode == ThemeMode.dark
                    ? Icons.dark_mode_rounded
                    : Icons.light_mode_rounded,
                _plainLabel(
                  mode == ThemeMode.dark ? l10n.themeDark : l10n.themeLight,
                ),
              ),
              chip(Icons.text_fields_rounded, font.family),
              chip(
                Icons.language_rounded,
                locale.languageCode == 'en'
                    ? l10n.settingsLanguageEnglish
                    : l10n.settingsLanguageArabic,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _allGroups(AppLocalizations l10n) {
    return [
      _summaryChips(l10n),
      const SizedBox(height: 16),
      _group(l10n, SettingsSection.appearance, [
        _appearanceCard(l10n),
        moreCornerGap,
        _navRow(
          Icons.widgets_rounded,
          MoreCornerColors.settings,
          l10n.settingsWidgetsTitle,
          l10n.settingsWidgetsSub,
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const WidgetCustomizationScreen(),
            ),
          ),
        ),
      ]),
      moreCornerGap,
      _group(l10n, SettingsSection.language, [_languageCard(l10n)]),
      moreCornerGap,
      _group(l10n, SettingsSection.notifications, [
        _switchRow(
          Icons.notifications_rounded,
          ThalabPalette.goldDeep,
          l10n.settingsAllNotifications,
          l10n.settingsAllNotificationsSub,
          _notifMaster,
          _setMaster,
        ),
        moreCornerGap,
        _switchRow(
          Icons.volume_off_rounded,
          ThalabPalette.goldDeep,
          l10n.settingsFollowRinger,
          l10n.settingsFollowRingerSub,
          _followRinger,
          _setFollowRinger,
        ),
        moreCornerGap,
        _navRow(
          Icons.notifications_active_rounded,
          ThalabPalette.goldDeep,
          l10n.settingsNotificationsCenter,
          l10n.settingsNotificationsCenterSub,
          () => AppRoutes.push(context, AppRoute.notificationsHub),
        ),
      ]),
      moreCornerGap,
      _group(l10n, SettingsSection.dataPrivacy, [
        _navRow(
          Icons.cloud_sync_rounded,
          MoreCornerColors.backup,
          l10n.settingsBackupTitle,
          l10n.settingsBackupSub,
          () => AppRoutes.push(context, AppRoute.backup),
        ),
        moreCornerGap,
        _navRow(
          Icons.lock_rounded,
          MoreCornerColors.vault,
          l10n.settingsVaultOpenTitle,
          l10n.settingsVaultOpenSub,
          () => AppRoutes.push(context, AppRoute.vault2),
        ),
        moreCornerGap,
        _switchRow(
          Icons.shield_rounded,
          MoreCornerColors.vault,
          l10n.settingsVaultSecure,
          l10n.settingsVaultSecureSub,
          _vaultSecure,
          _setVaultSecure,
        ),
        moreCornerGap,
        _switchRow(
          Icons.visibility_off_rounded,
          MoreCornerColors.vault,
          l10n.settingsVaultHidden,
          l10n.settingsVaultHiddenSub,
          _vaultHidden,
          _setVaultHidden,
        ),
      ]),
      moreCornerGap,
      _group(l10n, SettingsSection.experience, [
        _switchRow(
          Icons.vibration_rounded,
          ThalabPalette.sage,
          l10n.settingsHaptics,
          l10n.settingsHapticsSub,
          _haptic,
          _setHaptic,
          feedback: false,
        ),
        moreCornerGap,
        ValueListenableBuilder<bool>(
          valueListenable: ThemeController.instance.reduceMotion,
          builder: (_, reduceMotion, __) => _switchRow(
            Icons.motion_photos_off_rounded,
            ThalabPalette.sage,
            l10n.settingsReduceMotion,
            l10n.settingsReduceMotionSub,
            reduceMotion,
            (v) => ThemeController.instance.setReduceMotion(v),
          ),
        ),
        moreCornerGap,
        _navRow(
          Icons.timer_rounded,
          ThalabPalette.sage,
          l10n.settingsFocusTitle,
          l10n.settingsFocusSub,
          () => AppRoutes.push(context, AppRoute.pomodoro),
        ),
        moreCornerGap,
        _switchRow(
          Icons.system_update_rounded,
          ThalabPalette.sage,
          l10n.settingsUpdateCheck,
          l10n.settingsUpdateCheckSub,
          _updateCheck,
          _setUpdateCheck,
        ),
        _updateCheckRow(l10n),
      ]),
      moreCornerGap,
      _group(l10n, SettingsSection.aboutHelp, [
        _navRow(
          Icons.verified_user_rounded,
          MoreCornerColors.settings,
          l10n.settingsSourcesRightsTitle,
          l10n.settingsSourcesRightsSub,
          () => showSourcesRights(context),
        ),
        moreCornerGap,
        _navRow(
          Icons.description_rounded,
          MoreCornerColors.settings,
          l10n.settingsLicensesTitle,
          l10n.settingsLicensesSub,
          () => showThalabLicenses(context),
        ),
        moreCornerGap,
        _navRow(
          Icons.bug_report_rounded,
          MoreCornerColors.settings,
          l10n.settingsErrorLogTitle,
          l10n.settingsErrorLogSub,
          () => AppRoutes.push(context, AppRoute.errorLog),
        ),
        moreCornerGap,
        _navRow(
          Icons.support_agent_rounded,
          MoreCornerColors.settings,
          l10n.settingsReportTitle,
          l10n.settingsReportSub,
          () => showReportProblemSheet(context),
        ),
        moreCornerGap,
        _navRow(
          Icons.code_rounded,
          MoreCornerColors.settings,
          l10n.settingsAboutDeveloperTitle,
          l10n.settingsAboutDeveloperSub,
          () => showDeveloperSheet(context),
        ),
        moreCornerGap,
        // الإصدار عرض فقط: فتح ورقة المطوّر له مدخله الواحد أعلاه.
        MoreCornerSettingRow(
          icon: Icons.info_outline_rounded,
          accent: MoreCornerColors.settings,
          title: l10n.settingsVersionTitle,
          subtitle: AppInfo.display,
          trailing: const SizedBox.shrink(),
        ),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searching = _query.trim().isNotEmpty;
    return MoreCornerScaffold(
      title: l10n.settingsTitle,
      children: [
        _searchField(l10n),
        AnimatedSwitcher(
          duration: ThalabMotion.effective(context, ThalabMotion.navIndicator),
          switchInCurve: ThalabMotion.enter,
          switchOutCurve: ThalabMotion.exit,
          child: Column(
            key: ValueKey(searching),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: searching ? _searchResults(l10n) : _allGroups(l10n),
          ),
        ),
      ],
    );
  }
}
