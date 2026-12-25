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
import '../../../home_widgets/widget_customization.dart';
import '../../../home_widgets/widget_snapshot_service.dart';
import '../../../l10n/app_localizations.dart';
import '../developer_sheet.dart';
import '../licenses_screen.dart';
import '../more_corner_design.dart';
import 'report_problem.dart';
import '../sources_rights_screen.dart';
import 'update_banner.dart';
import 'widget_customization_screen.dart';
import '../../../core/transitions.dart';

part 'app_settings_appearance_part.dart';

/// إعدادات جديدة بالكامل بأمر أحمد: مجموعات مرتبة قابلة للطي
/// (واحدة مفتوحة في كل مرة وتُطوى بضغطتها فلا شاشة طويلة)،
/// وكل تغيير كبير — الوضع واللون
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
  SettingsSection? _openGroup = SettingsSection.appearance;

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

  /// إعادة ضبط عملية لكل ما يعيش في هذه الشاشة لقيمه
  /// الافتراضية، بعد تأكيد صريح، وبلا مساس بالبيانات أو اللغة
  /// أو الملفات أو الجيب نفسه.
  Future<void> _resetDefaults(AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsResetConfirmTitle),
        content: Text(l10n.settingsResetConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.settingsResetDefaults),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final theme = ThemeController.instance;
    await theme.setTheme(ThemeMode.light);
    await theme.setAccent(ThalabAccentPreset.foxOrange);
    await theme.setFont(ThalabFont.cairo);
    await theme.setTextScale(1.0);
    await theme.setReduceMotion(false);
    await WidgetCustomization.syncAccentFromAppPreset(
      ThalabAccentPreset.foxOrange.name,
      force: true,
    );
    await WidgetSnapshotService.push();
    await _setMaster(true);
    await _setFollowRinger(true);
    await _setHaptic(true);
    await _setVaultSecure(true);
    await _setVaultHidden(false);
    await _setUpdateCheck(true);
    if (!mounted) return;
    setState(() {
      _pendingAccent = null;
      _pendingMode = null;
      _pendingFont = null;
      _pendingTextScale = null;
      _updateResult = null;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.settingsResetDone)));
  }

  Future<void> _setHaptic(bool v) async {
    await Haptics.setEnabled(v);
    if (mounted) setState(() => _haptic = v);
    // التفعيل يُسمَع فورًا: اهتزاز فعلي يؤكد أن المفتاح يعمل،
    // والإطفاء صامت كما وعد.
    if (v) await Haptics.mediumImpact();
  }

  /// اسم الخط المرح المعتمد كما في التصور وشاشة البداية.
  String _fontLabel(AppLocalizations l10n, ThalabFont font) => switch (font) {
    ThalabFont.cairo => l10n.onboardingFontAsil,
    ThalabFont.readexPro => l10n.onboardingFontWaraqa,
  };

  String _accentLabel(AppLocalizations l10n, ThalabAccentPreset preset) =>
      preset.labelFor(l10n);

  /// تسميات الوضع في ARB تحمل إيموجي؛ التصميم بلا شكليات
  /// فتُعرض الكلمة وحدها مع أيقونة موحدة.
  String _plainLabel(String label) =>
      label.replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), '').trim();

  // ---------------------------------------------------------- صفوف موحدة
  /// لون هادئ خاص بكل مجموعة من عائلة لون الثيم المختار
  /// نفسه بدرجات مختلفة، يوحّد أيقونتها وصفوفها وحالاتها في
  /// الفاتح والداكن؛ اختيار الأخضر يلوّن الإعدادات كلها
  /// أخضر فور التأكيد لا مجموعة المظهر وحدها.
  Color _sectionAccent(SettingsSection section) {
    // برتقالي الثعلب بألوان مجموعاته المعتمدة حرفيًا؛ لون آخر
    // مختار يلوّن المجموعات كلها بدرجات عائلته.
    if (ThalabPalette.isFoxAccent(context)) {
      return switch (section) {
        SettingsSection.appearance => MoreCornerColors.settings,
        SettingsSection.language => const Color(0xFF2F5DA8),
        SettingsSection.notifications => ThalabPalette.sageDeep,
        SettingsSection.dataPrivacy => const Color(0xFF7C3F96),
        SettingsSection.experience => ThalabPalette.goldDeep,
        SettingsSection.aboutHelp => ThalabPalette.accentClay(context),
      };
    }
    return switch (section) {
      SettingsSection.appearance => ThalabPalette.accentReadable(context),
      SettingsSection.language => ThalabPalette.accent(context),
      SettingsSection.notifications => ThalabPalette.accentClay(context),
      SettingsSection.dataPrivacy => ThalabPalette.accentDeep(context),
      SettingsSection.experience => ThalabPalette.accentSecondary(context),
      SettingsSection.aboutHelp => ThalabPalette.accentClay(context),
    };
  }

  Widget _valuePill(String label, Color accent) {
    accent = ThalabPalette.identity(context, accent);
    final dark = ThalabPalette.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: dark ? 0.24 : 0.13),
        borderRadius: ThalabRadius.pillAll,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: ThalabType.captionLg,
          fontWeight: ThalabType.bold,
          color: ThalabPalette.readable(context, accent),
        ),
      ),
    );
  }

  /// صف التصميم المعتمد: أيقونة 36 موحدة + عنوان وشرح + قيمة
  /// حالية أو مفتاح أو سهم، داخل بطاقة المجموعة الواحدة وبفاصل
  /// خفيف بين الصفوف — لا بطاقة منفصلة لكل إعداد.
  Widget _organizedRow({
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    accent = ThalabPalette.identity(context, accent);
    final dark = ThalabPalette.isDark(context);
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: dark ? 0.24 : 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              size: 18,
              color: ThalabPalette.readable(context, accent),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: ThalabType.bold,
                    color: ThalabPalette.text(context),
                    height: 1.4,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: ThalabType.captionLg,
                      fontWeight: ThalabType.medium,
                      color: ThalabPalette.muted(context),
                      height: ThalabType.captionLineHeight,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing],
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: subtitle.isEmpty ? title : '$title · $subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            Haptics.selectionClick();
            onTap();
          },
          child: content,
        ),
      ),
    );
  }

  Widget _switchRow(
    IconData icon,
    Color accent,
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged, {
    bool feedback = true,
  }) {
    return _organizedRow(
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
    VoidCallback onTap, {
    String? valueLabel,
  }) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return _organizedRow(
      icon: icon,
      accent: accent,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      trailing: valueLabel != null
          ? _valuePill(valueLabel, accent)
          : Icon(
              rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              size: 20,
              color: ThalabPalette.muted(context),
            ),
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
    SettingsSection.appearance => Icons.contrast_rounded,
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
    'reset_defaults' => (
      l10n.settingsResetDefaults,
      l10n.settingsResetDefaultsSub,
    ),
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
    'reset_defaults' => Icons.restart_alt_rounded,
    'licenses' => Icons.description_rounded,
    'error_log' => Icons.bug_report_rounded,
    'report_problem' => Icons.support_agent_rounded,
    'about_developer' => Icons.code_rounded,
    'sources_rights' => Icons.verified_user_rounded,
    _ => Icons.settings_rounded,
  };

  Color _entryAccent(SettingsEntry e) => _sectionAccent(e.section);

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
          ThalabPageRoute<void>(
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
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: _sectionAccent(section),
            radius: ThalabRadius.xxl,
          ),
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                child: Row(
                  children: [
                    Icon(
                      _sectionIcon(section),
                      size: 19,
                      color: ThalabPalette.readable(
                        context,
                        _sectionAccent(section),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _sectionTitleText(l10n, section),
                        style: TextStyle(
                          fontSize: ThalabType.bodyLg,
                          fontWeight: ThalabType.heavy,
                          color: ThalabPalette.text(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, color: ThalabPalette.border(context)),
                _organizedRow(
                  icon: _entryIcon(entries[i]),
                  accent: _entryAccent(entries[i]),
                  title: _entryText(l10n, entries[i]).$1,
                  subtitle: _entryText(l10n, entries[i]).$2,
                  onTap: () => _openEntry(entries[i]),
                  trailing:
                      entries[i].destination == SettingsDestination.inPlace
                      ? _valuePill(
                          l10n.settingsHereBadge,
                          _entryAccent(entries[i]),
                        )
                      : Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_left_rounded
                              : Icons.chevron_right_rounded,
                          size: 20,
                          color: ThalabPalette.muted(context),
                        ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    ];
  }

  /// سطر الحالة الحالية تحت عنوان كل مجموعة كما في التصور:
  /// ما هو مفعّل الآن فعلًا، لا وصف عام للمجموعة.
  String _groupSub(AppLocalizations l10n, SettingsSection section) {
    final theme = ThemeController.instance;
    return switch (section) {
      SettingsSection.appearance =>
        '${_plainLabel(theme.mode.value == ThemeMode.dark ? l10n.themeDark : l10n.themeLight)}'
            ' · ${_fontLabel(l10n, theme.font.value)}'
            ' · ${_textSizeLabel(l10n, theme.textScale.value)}',
      SettingsSection.language =>
        '${LocaleController.instance.locale.value.languageCode == 'en' ? l10n.settingsLanguageEnglish : l10n.settingsLanguageArabic}'
            ' · ${l10n.settingsCurrentChoice}',
      SettingsSection.notifications =>
        '${l10n.settingsAllNotifications}: '
            '${_notifMaster ? l10n.settingsEnabled : l10n.settingsDisabled}',
      SettingsSection.dataPrivacy =>
        '${l10n.settingsBackupTitle} · ${l10n.settingsVaultOpenTitle}',
      SettingsSection.experience =>
        '${l10n.settingsHaptics}: '
            '${_haptic ? l10n.settingsEnabled : l10n.settingsDisabled}'
            ' · ${l10n.settingsReduceMotion}: '
            '${theme.reduceMotion.value ? l10n.settingsEnabled : l10n.settingsDisabled}',
      SettingsSection.aboutHelp =>
        '${l10n.settingsSourcesRightsTitle} · ${AppInfo.display}',
    };
  }

  String _textSizeLabel(AppLocalizations l10n, double scale) {
    final labels = [
      l10n.settingsTextSizeSmall,
      l10n.settingsTextSizeNormal,
      l10n.settingsTextSizeLarge,
      l10n.settingsTextSizeLargest,
    ];
    var best = 0;
    for (var i = 1; i < ThemeController.textScaleChoices.length; i++) {
      if ((scale - ThemeController.textScaleChoices[i]).abs() <
          (scale - ThemeController.textScaleChoices[best]).abs()) {
        best = i;
      }
    }
    return labels[best];
  }

  SettingsAnchor? _groupAnchor(SettingsSection section) => switch (section) {
    SettingsSection.appearance => SettingsAnchor.appearance,
    SettingsSection.language => SettingsAnchor.language,
    SettingsSection.notifications => SettingsAnchor.notifications,
    SettingsSection.dataPrivacy => SettingsAnchor.dataPrivacy,
    SettingsSection.experience => SettingsAnchor.experience,
    SettingsSection.aboutHelp => null,
  };

  /// مجموعة واحدة كبطاقة التصور: ترويسة بأيقونة 42 ملونة وحالة
  /// حالية وسهم يدور، وجسمها صفوف مفصولة بخطوط خفيفة داخل
  /// البطاقة نفسها. فتح واحدة يطوي الباقي، وضغطة المفتوحة تطويها.
  Widget _group(
    AppLocalizations l10n,
    SettingsSection section,
    List<Widget> children,
  ) {
    final open = _openGroup == section;
    final anchor = _groupAnchor(section);
    final accent = _sectionAccent(section);
    final dark = ThalabPalette.isDark(context);
    final header = PressableScale(
      onTap: () {
        Haptics.selectionClick();
        setState(() => _openGroup = open ? null : section);
      },
      semanticLabel: _sectionTitleText(l10n, section),
      selected: open,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: dark ? 0.24 : 0.13),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _sectionIcon(section),
                size: 19,
                color: ThalabPalette.readable(context, accent),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _sectionTitleText(l10n, section),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.text(context),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _groupSub(l10n, section),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ThalabType.captionLg,
                      fontWeight: ThalabType.medium,
                      color: ThalabPalette.muted(context),
                      height: ThalabType.captionLineHeight,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: ThalabMotion.effective(context, ThalabMotion.navItem),
              child: Icon(
                Icons.expand_more_rounded,
                size: 20,
                color: ThalabPalette.muted(context),
              ),
            ),
          ],
        ),
      ),
    );
    final card = Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: accent,
        radius: ThalabRadius.xxl,
        emphasized: open,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          // المحتوى المطوي لا يُبنى أصلًا: أخف، ولا يقرأه قارئ
          // الشاشة وهو مخفي.
          AnimatedSize(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            curve: ThalabMotion.enter,
            alignment: Alignment.topCenter,
            child: open
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: ThalabPalette.border(context),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < children.length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  color: ThalabPalette.border(context),
                                ),
                              children[i],
                            ],
                          ],
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
    return anchor == null
        ? card
        : KeyedSubtree(key: _anchorKeys[anchor], child: card);
  }

  List<Widget> _allGroups(AppLocalizations l10n) {
    return [
      _group(l10n, SettingsSection.appearance, [
        _appearanceCard(l10n),
        _navRow(
          Icons.widgets_rounded,
          MoreCornerColors.settings,
          l10n.settingsWidgetsTitle,
          l10n.settingsWidgetsSub,
          () => Navigator.of(context).push(
            ThalabPageRoute<void>(
              builder: (_) => const WidgetCustomizationScreen(),
            ),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      _group(l10n, SettingsSection.language, [_languageCard(l10n)]),
      const SizedBox(height: 12),
      _group(l10n, SettingsSection.notifications, [
        _switchRow(
          Icons.notifications_rounded,
          _sectionAccent(SettingsSection.notifications),
          l10n.settingsAllNotifications,
          l10n.settingsAllNotificationsSub,
          _notifMaster,
          _setMaster,
        ),
        _switchRow(
          Icons.volume_off_rounded,
          _sectionAccent(SettingsSection.notifications),
          l10n.settingsFollowRinger,
          l10n.settingsFollowRingerSub,
          _followRinger,
          _setFollowRinger,
        ),
        _navRow(
          Icons.notifications_active_rounded,
          _sectionAccent(SettingsSection.notifications),
          l10n.settingsNotificationsCenter,
          l10n.settingsNotificationsCenterSub,
          () => AppRoutes.push(context, AppRoute.notificationsHub),
          valueLabel: _notifMaster
              ? l10n.settingsEnabled
              : l10n.settingsDisabled,
        ),
      ]),
      const SizedBox(height: 12),
      _group(l10n, SettingsSection.dataPrivacy, [
        _navRow(
          Icons.cloud_sync_rounded,
          _sectionAccent(SettingsSection.dataPrivacy),
          l10n.settingsBackupTitle,
          l10n.settingsBackupSub,
          () => AppRoutes.push(context, AppRoute.backup),
        ),
        _navRow(
          Icons.lock_rounded,
          _sectionAccent(SettingsSection.dataPrivacy),
          l10n.settingsVaultOpenTitle,
          l10n.settingsVaultOpenSub,
          () => AppRoutes.push(context, AppRoute.vault2),
        ),
        _switchRow(
          Icons.shield_rounded,
          _sectionAccent(SettingsSection.dataPrivacy),
          l10n.settingsVaultSecure,
          l10n.settingsVaultSecureSub,
          _vaultSecure,
          _setVaultSecure,
        ),
        _switchRow(
          Icons.visibility_off_rounded,
          _sectionAccent(SettingsSection.dataPrivacy),
          l10n.settingsVaultHidden,
          l10n.settingsVaultHiddenSub,
          _vaultHidden,
          _setVaultHidden,
        ),
      ]),
      const SizedBox(height: 12),
      _group(l10n, SettingsSection.experience, [
        _switchRow(
          Icons.vibration_rounded,
          _sectionAccent(SettingsSection.experience),
          l10n.settingsHaptics,
          l10n.settingsHapticsSub,
          _haptic,
          _setHaptic,
          feedback: false,
        ),
        ValueListenableBuilder<bool>(
          valueListenable: ThemeController.instance.reduceMotion,
          builder: (_, reduceMotion, __) => _switchRow(
            Icons.motion_photos_off_rounded,
            _sectionAccent(SettingsSection.experience),
            l10n.settingsReduceMotion,
            l10n.settingsReduceMotionSub,
            reduceMotion,
            (v) => ThemeController.instance.setReduceMotion(v),
          ),
        ),
        _navRow(
          Icons.timer_rounded,
          _sectionAccent(SettingsSection.experience),
          l10n.settingsFocusTitle,
          l10n.settingsFocusSub,
          () => AppRoutes.push(context, AppRoute.pomodoro),
        ),
        _switchRow(
          Icons.system_update_rounded,
          _sectionAccent(SettingsSection.experience),
          l10n.settingsUpdateCheck,
          l10n.settingsUpdateCheckSub,
          _updateCheck,
          _setUpdateCheck,
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 49, bottom: 8),
          child: _updateCheckRow(l10n),
        ),
        _navRow(
          Icons.restart_alt_rounded,
          _sectionAccent(SettingsSection.experience),
          l10n.settingsResetDefaults,
          l10n.settingsResetDefaultsSub,
          () => _resetDefaults(l10n),
        ),
      ]),
      const SizedBox(height: 12),
      _group(l10n, SettingsSection.aboutHelp, [
        _navRow(
          Icons.verified_user_rounded,
          _sectionAccent(SettingsSection.aboutHelp),
          l10n.settingsSourcesRightsTitle,
          l10n.settingsSourcesRightsSub,
          () => showSourcesRights(context),
        ),
        _navRow(
          Icons.description_rounded,
          _sectionAccent(SettingsSection.aboutHelp),
          l10n.settingsLicensesTitle,
          l10n.settingsLicensesSub,
          () => showThalabLicenses(context),
        ),
        _navRow(
          Icons.bug_report_rounded,
          _sectionAccent(SettingsSection.aboutHelp),
          l10n.settingsErrorLogTitle,
          l10n.settingsErrorLogSub,
          () => AppRoutes.push(context, AppRoute.errorLog),
        ),
        _navRow(
          Icons.support_agent_rounded,
          _sectionAccent(SettingsSection.aboutHelp),
          l10n.settingsReportTitle,
          l10n.settingsReportSub,
          () => showReportProblemSheet(context),
        ),
        _navRow(
          Icons.code_rounded,
          _sectionAccent(SettingsSection.aboutHelp),
          l10n.settingsAboutDeveloperTitle,
          l10n.settingsAboutDeveloperSub,
          () => showDeveloperSheet(context),
        ),
        // الإصدار عرض فقط: فتح ورقة المطوّر له مدخله الواحد أعلاه.
        _organizedRow(
          icon: Icons.info_outline_rounded,
          accent: _sectionAccent(SettingsSection.aboutHelp),
          title: l10n.settingsVersionTitle,
          subtitle: '',
          trailing: _valuePill(
            AppInfo.display,
            _sectionAccent(SettingsSection.aboutHelp),
          ),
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
      subtitle: l10n.settingsSubtitle,
      children: [
        _searchField(l10n),
        const SizedBox(height: 14),
        AnimatedBuilder(
          animation: Listenable.merge([
            ThemeController.instance.mode,
            ThemeController.instance.accent,
            ThemeController.instance.font,
            ThemeController.instance.textScale,
            ThemeController.instance.reduceMotion,
            LocaleController.instance.locale,
          ]),
          builder: (_, __) => AnimatedSwitcher(
            duration: ThalabMotion.effective(
              context,
              ThalabMotion.navIndicator,
            ),
            switchInCurve: ThalabMotion.enter,
            switchOutCurve: ThalabMotion.exit,
            child: Column(
              key: ValueKey(searching),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: searching ? _searchResults(l10n) : _allGroups(l10n),
            ),
          ),
        ),
      ],
    );
  }
}
