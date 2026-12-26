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
import '../more_hub_widgets.dart';
import '../../rafiq/prayer_times_ui.dart';
import 'report_problem.dart';
import '../sources_rights_screen.dart';
import 'update_banner.dart';
import 'widget_customization_screen.dart';
import '../../../core/transitions.dart';

part 'app_settings_appearance_part.dart';

/// الإعدادات المعتمدة (2026-12-26): خمس مجموعات فقط في
/// بطاقة واحدة بصفوف صغيرة وحالة حقيقية قبل الفتح — المظهر
/// واللغة، الصلاة والأذان، الإشعارات، الخصوصية والبيانات،
/// حول التطبيق — وكل مجموعة شاشة لوحدها. بلا بحث. كل تغيير
/// كبير اختيار معلّق لا يُفعَّل إلا بالتأكيد، وبلا «حسب
/// الجهاز». إعدادات كل قسم جوه قسمه، وما يعيش في شاشة أخرى
/// يوصَل إليه برابط لشاشته الأصلية بلا نسخ حالة.
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key, this.section});

  /// المجموعة المفتوحة؛ غيابها يعني قائمة المجموعات الخمس.
  final SettingsSection? section;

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
  String _cityLabel = '';

  /// لون التمييز المعروض في المعاينة ولم يُفعَّل بعد: النقر على
  /// مصغّرة يعاين فقط، وزر التفعيل وحده يطبّق — فلا يتغير التطبيق
  /// قبل أن يرى المستخدم شكله باللون الجديد.
  ThalabAccentPreset? _pendingAccent;
  ThemeMode? _pendingMode;
  ThalabFont? _pendingFont;
  Locale? _pendingLocale;
  double? _pendingTextScale;
  UpdateCheckResult? _updateResult;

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
      _cityLabel = prefs.getString('saved_loc_name') ?? '';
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
  /// لون أيقونة كل مجموعة كما في التصميم المعتمد.
  Color _sectionAccent(SettingsSection section) => switch (section) {
    SettingsSection.appearanceLanguage => const Color(0xFF5B3F8F),
    SettingsSection.prayerAdhan => const Color(0xFF2E7D32),
    SettingsSection.notifications => const Color(0xFF9A6C14),
    SettingsSection.privacyData => const Color(0xFF14705E),
    SettingsSection.about => const Color(0xFF1D6FB8),
  };

  /// خلفية أيقونة المجموعة الفاتحة كما في التصميم.
  Color _sectionIconBg(SettingsSection section) => switch (section) {
    SettingsSection.appearanceLanguage => const Color(0xFFE4D8F7),
    SettingsSection.prayerAdhan => const Color(0xFFCFE8C9),
    SettingsSection.notifications => const Color(0xFFF6DDAE),
    SettingsSection.privacyData => const Color(0xFFBFE6DD),
    SettingsSection.about => const Color(0xFFC4DEF2),
  };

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
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 0),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: dark ? 0.24 : 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              size: 20,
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
                    fontSize: 15,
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

  // ---------------------------------------------------------- المجموعات الخمس
  String _sectionTitle(AppLocalizations l10n, SettingsSection section) =>
      switch (section) {
        SettingsSection.appearanceLanguage =>
          l10n.settingsGroupAppearanceLanguage,
        SettingsSection.prayerAdhan => l10n.settingsGroupPrayerAdhan,
        SettingsSection.notifications => l10n.settingsNotificationsGroup,
        SettingsSection.privacyData => l10n.settingsGroupPrivacyData,
        SettingsSection.about => l10n.settingsAboutGroup,
      };

  String _sectionSub(AppLocalizations l10n, SettingsSection section) =>
      switch (section) {
        SettingsSection.appearanceLanguage =>
          l10n.settingsGroupAppearanceLanguageSub,
        SettingsSection.prayerAdhan => l10n.settingsGroupPrayerAdhanSub,
        SettingsSection.notifications => l10n.settingsGroupNotificationsSub2,
        SettingsSection.privacyData => l10n.settingsGroupPrivacyDataSub,
        SettingsSection.about => l10n.settingsGroupAboutSub2,
      };

  IconData _sectionIcon(SettingsSection section) => switch (section) {
    SettingsSection.appearanceLanguage => Icons.dark_mode_rounded,
    SettingsSection.prayerAdhan => Icons.mosque_rounded,
    SettingsSection.notifications => Icons.notifications_rounded,
    SettingsSection.privacyData => Icons.shield_rounded,
    SettingsSection.about => Icons.info_outline_rounded,
  };

  /// حالة المجموعة الحقيقية قبل فتحها كما في التصميم.
  String _sectionChip(AppLocalizations l10n, SettingsSection section) {
    final theme = ThemeController.instance;
    return switch (section) {
      SettingsSection.appearanceLanguage =>
        '${_plainLabel(theme.mode.value == ThemeMode.dark ? l10n.themeDark : l10n.themeLight)}'
            ' · ${_fontLabel(l10n, theme.font.value).split(' ').last}',
      SettingsSection.prayerAdhan => _cityChip(l10n),
      SettingsSection.notifications =>
        _notifMaster ? l10n.settingsEnabledF : l10n.settingsDisabled,
      SettingsSection.privacyData => l10n.settingsProtected,
      SettingsSection.about => AppInfo.version,
    };
  }

  String _cityChip(AppLocalizations l10n) {
    final stored = _cityLabel.trim();
    final resolved = stored.isEmpty
        ? offlineCityPresets.first.labelFor(l10n)
        : resolveLocationLabel(l10n, stored);
    return resolved.split(RegExp('[\\u060C,]')).first.trim();
  }

  /// بطاقة القائمة الواحدة: سطح شفاف بحدّ هادئ وصفوف مفصولة
  /// بخطوط خفيفة، كما في التصميم فاتحًا وليليًا.
  Widget _cardList(List<Widget> rows) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFF16233F).withValues(alpha: 0.8)
            : Colors.white.withValues(alpha: 0.71),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.16)
              : const Color(0xFFE5D3AE),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7A5A20).withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: dark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
              ),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _groupRow(AppLocalizations l10n, SettingsSection section) {
    final dark = ThalabPalette.isDark(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final accent = _sectionAccent(section);
    return PressableScale(
      key: ValueKey('settings-group-${section.name}'),
      onTap: () async {
        Haptics.selectionClick();
        await Navigator.of(context).push(
          ThalabPageRoute<void>(
            builder: (_) => AppSettingsScreen(section: section),
          ),
        );
        if (mounted) _load();
      },
      semanticLabel:
          '${_sectionTitle(l10n, section)} · ${_sectionChip(l10n, section)}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: dark
                      ? Colors.white.withValues(alpha: 0.11)
                      : _sectionIconBg(section),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _sectionIcon(section),
                  size: 20,
                  color: dark ? ThalabPalette.text(context) : accent,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _sectionTitle(l10n, section),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ThalabPalette.text(context),
                        height: 1.4,
                      ),
                    ),
                    Text(
                      _sectionSub(l10n, section),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: ThalabPalette.text(context)
                            .withValues(alpha: 0.75),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xFF2A3A5F)
                        : const Color(0xFFF3E2BA),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _sectionChip(l10n, section),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: dark
                          ? const Color(0xFFF2E9D8)
                          : const Color(0xFF6B4A12),
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              Icon(
                rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                size: 16,
                color: ThalabPalette.text(context).withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _groupContent(AppLocalizations l10n, SettingsSection section) {
    final accent = _sectionAccent(section);
    return switch (section) {
      SettingsSection.appearanceLanguage => [
        _appearanceCard(l10n),
        _languageCard(l10n),
        _cardList([
          _navRow(
            Icons.widgets_rounded,
            accent,
            l10n.settingsWidgetsTitle,
            l10n.settingsWidgetsSub,
            () => Navigator.of(context).push(
              ThalabPageRoute<void>(
                builder: (_) => const WidgetCustomizationScreen(),
              ),
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: ThemeController.instance.reduceMotion,
            builder: (_, reduceMotion, __) => _switchRow(
              Icons.motion_photos_off_rounded,
              accent,
              l10n.settingsReduceMotion,
              l10n.settingsReduceMotionSub,
              reduceMotion,
              (v) => ThemeController.instance.setReduceMotion(v),
            ),
          ),
        ]),
      ],
      SettingsSection.prayerAdhan => [
        _cardList([
          _navRow(
            Icons.mosque_rounded,
            accent,
            l10n.settingsPrayerCenterTitle,
            l10n.settingsPrayerCenterSub,
            () => AppRoutes.pushNotifications(context, tab: 0),
            valueLabel: _cityChip(l10n),
          ),
          _switchRow(
            Icons.volume_off_rounded,
            accent,
            l10n.settingsFollowRinger,
            l10n.settingsFollowRingerSub,
            _followRinger,
            _setFollowRinger,
          ),
        ]),
      ],
      SettingsSection.notifications => [
        _cardList([
          _switchRow(
            Icons.notifications_rounded,
            accent,
            l10n.settingsAllNotifications,
            l10n.settingsAllNotificationsSub,
            _notifMaster,
            _setMaster,
          ),
          _navRow(
            Icons.menu_book_rounded,
            accent,
            l10n.settingsAdhkarCenterTitle,
            l10n.settingsAdhkarCenterSub,
            () => AppRoutes.pushNotifications(context, tab: 1),
          ),
          _switchRow(
            Icons.vibration_rounded,
            accent,
            l10n.settingsHaptics,
            l10n.settingsHapticsSub,
            _haptic,
            _setHaptic,
            feedback: false,
          ),
        ]),
      ],
      SettingsSection.privacyData => [
        _cardList([
          _navRow(
            Icons.cloud_sync_rounded,
            accent,
            l10n.settingsBackupTitle,
            l10n.settingsBackupSub,
            () => AppRoutes.push(context, AppRoute.backup),
          ),
          _navRow(
            Icons.lock_rounded,
            accent,
            l10n.settingsVaultOpenTitle,
            l10n.settingsVaultOpenSub,
            () => AppRoutes.push(context, AppRoute.vault2),
          ),
          _switchRow(
            Icons.shield_rounded,
            accent,
            l10n.settingsVaultSecure,
            l10n.settingsVaultSecureSub,
            _vaultSecure,
            _setVaultSecure,
          ),
          _switchRow(
            Icons.visibility_off_rounded,
            accent,
            l10n.settingsVaultHidden,
            l10n.settingsVaultHiddenSub,
            _vaultHidden,
            _setVaultHidden,
          ),
          _navRow(
            Icons.restart_alt_rounded,
            accent,
            l10n.settingsResetDefaults,
            l10n.settingsResetDefaultsSub,
            () => _resetDefaults(l10n),
          ),
        ]),
      ],
      SettingsSection.about => [
        _cardList([
          _navRow(
            Icons.code_rounded,
            accent,
            l10n.settingsAboutDeveloperTitle,
            l10n.settingsAboutDeveloperSub,
            () => showDeveloperSheet(context),
          ),
          _navRow(
            Icons.share_rounded,
            accent,
            l10n.settingsShareAppTitle,
            l10n.settingsShareAppSub,
            () => showShareAppSheet(context),
          ),
          _navRow(
            Icons.verified_user_rounded,
            accent,
            l10n.settingsSourcesRightsTitle,
            l10n.settingsSourcesRightsSub,
            () => showSourcesRights(context),
          ),
          _navRow(
            Icons.description_rounded,
            accent,
            l10n.settingsLicensesTitle,
            l10n.settingsLicensesSub,
            () => showThalabLicenses(context),
          ),
          _navRow(
            Icons.support_agent_rounded,
            accent,
            l10n.settingsReportTitle,
            l10n.settingsReportSub,
            () => showReportProblemSheet(context),
          ),
          _navRow(
            Icons.bug_report_rounded,
            accent,
            l10n.settingsErrorLogTitle,
            l10n.settingsErrorLogSub,
            () => AppRoutes.push(context, AppRoute.errorLog),
          ),
          _switchRow(
            Icons.system_update_rounded,
            accent,
            l10n.settingsUpdateCheck,
            l10n.settingsUpdateCheckSub,
            _updateCheck,
            _setUpdateCheck,
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 49, bottom: 8),
            child: _updateCheckRow(l10n),
          ),
          _organizedRow(
            icon: Icons.info_outline_rounded,
            accent: accent,
            title: l10n.settingsVersionTitle,
            subtitle: '',
            trailing: _valuePill(AppInfo.display, accent),
          ),
        ]),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final section = widget.section;
    final dark = ThalabPalette.isDark(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            ThemeController.instance.mode,
            ThemeController.instance.accent,
            ThemeController.instance.font,
            ThemeController.instance.textScale,
            ThemeController.instance.reduceMotion,
            LocaleController.instance.locale,
          ]),
          builder: (_, __) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 120),
            children: [
              Row(
                children: [
                  PressableScale(
                    key: const ValueKey('settings-back'),
                    onTap: () => Navigator.of(context).maybePop(),
                    semanticLabel: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: dark
                            ? const Color(0xFF16233F).withValues(alpha: 0.8)
                            : Colors.white.withValues(alpha: 0.66),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: dark
                              ? Colors.white.withValues(alpha: 0.16)
                              : const Color(0xFFE5D3AE),
                        ),
                      ),
                      child: Icon(
                        rtl
                            ? Icons.arrow_forward_rounded
                            : Icons.arrow_back_rounded,
                        size: 18,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      section == null
                          ? l10n.commonSettings
                          : _sectionTitle(l10n, section),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (section == null) ...[
                _cardList([
                  for (final s in SettingsSection.values) _groupRow(l10n, s),
                ]),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    l10n.settingsHintSectionOwn,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.85,
                      color: ThalabPalette.text(context)
                          .withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ] else
                for (final child in _groupContent(l10n, section)) ...[
                  child,
                  const SizedBox(height: 8),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
