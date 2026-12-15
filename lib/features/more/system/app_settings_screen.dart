// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../../core/app_routes.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/haptics.dart';
import '../../../core/locale_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/theme.dart';
import '../../../core/screen_secure.dart';
import '../../../core/ui_kit.dart';
import '../../../core/app_info.dart';
import '../../../core/design/thalab_design.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/motion.dart';
import '../../../core/prayer_settings.dart';
import '../../../core/settings_map.dart';
import '../../../core/update_checker.dart';
import '../developer_sheet.dart';
import '../licenses_screen.dart';
import 'report_problem.dart';
import 'update_banner.dart';
import '../../onboarding/onboarding_screen.dart';

/// شاشة الإعدادات الموحدة: خريطة واحدة لكل إعدادات التطبيق مع بحث
/// فيها (core/settings_map.dart). الإعدادات التي تعيش هنا تُضبط هنا،
/// والتي تعيش في شاشات أخرى (الملف الشخصي، مركز الإشعارات، الموقع،
/// فرق الهلال، النسخ الاحتياطي، التراخيص...) توصّل الخريطة إليها
/// برابط عميق بدل نسخ حالتها هنا — فلكل إعداد مصدر حقيقة واحد.
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  /// لون التمييز كنص فوق سطح الثيم (الخام يهبط تحت 4.5:1).
  Color get _primaryText => ThemeController.instance.accent.value
      .primaryOnSurface(Theme.of(context).brightness == Brightness.dark);

  bool _notifMaster = true;
  bool _followRinger = true;
  bool _haptic = true;
  bool _vaultSecure = true;
  bool _updateCheck = true;
  UpdateCheckResult? _updateResult;

  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  String _query = '';

  /// مراسي مجموعات هذه الشاشة: نتيجة بحث لإعداد يعيش هنا تمرّر إليه.
  final Map<SettingsAnchor, GlobalKey> _anchorKeys = {
    for (final a in SettingsAnchor.values) a: GlobalKey(),
  };

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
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
    });
    final updateCheck = await UpdateChecker.isEnabled();
    if (mounted) setState(() => _updateCheck = updateCheck);
  }

  Future<void> _setMaster(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_master_enabled', v);
    setState(() => _notifMaster = v);
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _setFollowRinger(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adhan_follow_ringer', v);
    setState(() => _followRinger = v);
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _setVaultSecure(bool v) async {
    await ScreenSecure.setEnabled(v);
    setState(() => _vaultSecure = v);
  }

  Future<void> _setUpdateCheck(bool v) async {
    await UpdateChecker.setEnabled(v);
    if (mounted) setState(() => _updateCheck = v);
  }

  /// فحص يدوي صريح بطلب المستخدم: يشتغل حتى لو الفحص التلقائي مقفول،
  /// ويعرض حالته بصدق (بيفحص/أحدث نسخة/فيه تحديث/فشل) بدل الصمت.
  Future<void> _checkUpdateNow() async {
    setState(() =>
        _updateResult = const UpdateCheckResult(UpdateCheckState.checking));
    final result = await UpdateChecker.check(force: true);
    if (mounted) setState(() => _updateResult = result);
  }

  Widget _updateCheckRow(AppLocalizations l10n) {
    final result = _updateResult;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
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
              onDismiss: result.state == UpdateCheckState.available &&
                      result.version != null
                  ? () async {
                      await UpdateChecker.dismiss(result.version!);
                      if (mounted) setState(() => _updateResult = null);
                    }
                  : () => setState(() => _updateResult = null),
            ),
        ],
      ),
    );
  }

  Future<void> _setHaptic(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_haptic', v);
    Haptics.setEnabled(v);
    setState(() => _haptic = v);
  }

  /// تسميات موضعية لما يظهر داخل الإعدادات من بيانات النواة (أسماء الصلوات
  /// وطرق الحساب وألوان الثيم): القيم المخزنة مفاتيح ثابتة، والعرض من ARB،
  /// وأي مفتاح مستقبلي غير معروف يرجع لتسميته العربية الأصلية.
  String _prayerLabel(AppLocalizations l10n, String key) =>
      PrayerSettings.labelFor(l10n, key);

  String _methodLabel(AppLocalizations l10n, String value) =>
      PrayerSettings.methodLabelFor(l10n, value);

  String _accentLabel(AppLocalizations l10n, ThalabAccentPreset preset) =>
      preset.labelFor(l10n);

  /// اختيار اللغة (تجريبي): الإنجليزية تغطي الترحيب والإعدادات فقط حاليًا،
  /// والتنبيه تحت الاختيار يقول ذلك صراحة حتى لا يفاجأ المستخدم بباقي
  /// التطبيق عربيًا. الافتراضي عربي، والاختيار محفوظ في LocaleController.
  Widget _languageTiles(AppLocalizations l10n) {
    return ValueListenableBuilder<Locale>(
      valueListenable: LocaleController.instance.locale,
      builder: (_, current, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _languageChoice(
                  l10n.settingsLanguageArabic,
                  current.languageCode != 'en',
                  () async {
                    await LocaleController.instance
                        .setLocale(LocaleController.arabic);
                    // نصوص الإشعارات تُخبز وقت الجدولة: إعادة جدولة
                    // حتى تصل باللغة الجديدة لا القديمة.
                    await RafiqNotificationsService.instance
                        .resyncFromSavedLocation();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _languageChoice(
                  l10n.settingsLanguageEnglish,
                  current.languageCode == 'en',
                  () async {
                    await LocaleController.instance
                        .setLocale(LocaleController.english);
                    // نصوص الإشعارات تُخبز وقت الجدولة: إعادة جدولة
                    // حتى تصل باللغة الجديدة لا القديمة.
                    await RafiqNotificationsService.instance
                        .resyncFromSavedLocation();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.settingsLanguagePilotNote,
            style: TextStyle(fontSize: 12, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _languageChoice(String label, bool selected, VoidCallback onTap) {
    final primary = Theme.of(context).colorScheme.primary;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        constraints: const BoxConstraints(minHeight: ThalabTouch.min),
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: 0.16)
              : Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? primary : Theme.of(context).dividerColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: selected ? _primaryText : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  /// صف تعديل بالدقايق لصلاة واحدة.
  Widget _offsetRow(String key) {
    final l10n = AppLocalizations.of(context);
    final minutes = PrayerSettings.offsetFor(key);
    final muted = thalabMuted(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _prayerLabel(l10n, key),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            minutes == 0
                ? l10n.settingsOffsetNone
                : l10n.settingsOffsetMinutes(
                    '${minutes > 0 ? '+' : ''}$minutes',
                  ),
            style: TextStyle(fontSize: 12, color: muted),
          ),
          IconButton(
            tooltip: l10n.settingsOffsetLess,
            constraints: const BoxConstraints(
                minWidth: ThalabTouch.min, minHeight: ThalabTouch.min),
            onPressed: () => _changeOffset(key, -1),
            icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
          ),
          IconButton(
            tooltip: l10n.settingsOffsetMore,
            constraints: const BoxConstraints(
                minWidth: ThalabTouch.min, minHeight: ThalabTouch.min),
            onPressed: () => _changeOffset(key, 1),
            icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Future<void> _changeOffset(String key, int delta) async {
    Haptics.selectionClick();
    await PrayerSettings.setOffset(key, PrayerSettings.offsetFor(key) + delta);
    if (!mounted) return;
    setState(() {});
    // المواقيت المجدولة لازم تتحدّث فورًا بعد أي تعديل.
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _changeMethod(String method) async {
    await PrayerSettings.setMethod(method);
    if (!mounted) return;
    setState(() {});
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _changeAsrMadhab(String value) async {
    await PrayerSettings.setAsrMadhab(value);
    if (!mounted) return;
    setState(() {});
    // وقت العصر المجدول (أذان/ويدجت) لازم يتحدّث فورًا.
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  String _asrMadhabLabel(AppLocalizations l10n, String value) =>
      PrayerSettings.madhabLabelFor(l10n, value);

  List<Widget> _prayerSettingsTiles() {
    final l10n = AppLocalizations.of(context);
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: DropdownButtonFormField<String>(
          initialValue: PrayerSettings.methodOverride,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.settingsCalculationMethod,
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
          items: [
            for (final m in PrayerSettings.methods)
              DropdownMenuItem(
                value: m,
                child: Text(
                  _methodLabel(l10n, m),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
          ],
          onChanged: (v) {
            if (v != null) _changeMethod(v);
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: DropdownButtonFormField<String>(
          initialValue: PrayerSettings.asrMadhab,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.settingsAsrMadhab,
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
          items: [
            for (final m in PrayerSettings.asrMadhabs)
              DropdownMenuItem(
                  value: m,
                  child: Text(_asrMadhabLabel(l10n, m),
                      style: const TextStyle(fontSize: 13))),
          ],
          onChanged: (v) {
            if (v != null) _changeAsrMadhab(v);
          },
        ),
      ),
      const Divider(height: 18),
      Text(
        l10n.settingsManualOffset,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: thalabMuted(context),
        ),
      ),
      const SizedBox(height: 4),
      for (final k in PrayerSettings.offsetKeys) _offsetRow(k),
      const SizedBox(height: 4),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: PrayerSettings.hasCustomisation
              ? () async {
                  await PrayerSettings.resetAll();
                  if (!mounted) return;
                  setState(() {});
                  await RafiqNotificationsService.instance
                      .resyncFromSavedLocation();
                }
              : null,
          icon: const Icon(Icons.restart_alt_rounded, size: 18),
          label: Text(l10n.settingsResetDefaults),
        ),
      ),
    ];
  }

  Widget _group(
    String emoji,
    String title,
    List<Widget> kids,
    int index, {
    SettingsAnchor? anchor,
  }) {
    final theme = Theme.of(context);
    return FadeSlideIn(
      key: anchor == null ? null : _anchorKeys[anchor],
      delay: Duration(milliseconds: 60 + index * 90),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Material(
          color: theme.cardColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: ThalabRadius.xxlAll,
            side: BorderSide(color: theme.dividerColor),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: _primaryText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...kids,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap, {
    String? badge,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    return PressableScale(
      onTap: onTap,
      semanticLabel:
          badge == null ? '$title. $subtitle' : '$title. $subtitle. $badge',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                  ),
                ],
              ),
            ),
            if (badge != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: ThalabSpacing.md,
                  vertical: ThalabSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: ThalabRadius.pillAll,
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: ThalabType.caption,
                    fontWeight: ThalabType.bold,
                    color: _primaryText,
                  ),
                ),
              ),
              const SizedBox(width: ThalabSpacing.sm),
            ],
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

  Widget _switchTile(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    final primary = Theme.of(context).colorScheme.primary;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeThumbColor: primary,
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _themeCard(
    String label,
    bool dark,
    bool selected,
    VoidCallback onTap,
  ) {
    final primary = Theme.of(context).colorScheme.primary;
    final bg = dark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground;
    final card = dark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;
    final line = dark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? primary : line,
            width: selected ? 2.2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 36,
                    height: 6,
                    decoration: BoxDecoration(
                      color: line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color:
                    dark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- خريطة الإعدادات
  String _sectionTitle(AppLocalizations l10n, SettingsSection section) =>
      switch (section) {
        SettingsSection.profile => l10n.settingsProfileGroup,
        SettingsSection.appearance => l10n.settingsAppearanceGroup,
        SettingsSection.language => l10n.settingsLanguageGroup,
        SettingsSection.notifications => l10n.settingsNotificationsGroup,
        SettingsSection.prayer => l10n.settingsPrayerTimesGroup,
        SettingsSection.dataPrivacy => l10n.settingsDataPrivacyGroup,
        SettingsSection.experience => l10n.settingsExperienceGroup,
        SettingsSection.aboutHelp => l10n.settingsAboutGroup,
      };

  /// عنوان الإدخال ووصفه من ARB — السجل في settings_map يحمل المعرّف
  /// وكلمات البحث فقط، فلا نص معروض مكرر خارج التوطين.
  (String, String) _entryText(
    AppLocalizations l10n,
    SettingsEntry e,
  ) =>
      switch (e.id) {
        'profile' => (l10n.settingsProfileTitle, l10n.settingsProfileSub),
        'theme_mode' => (
            l10n.settingsThemeModeTitle,
            l10n.settingsThemeModeSub
          ),
        'accent_color' => (l10n.settingsAccentTitle, l10n.settingsAccentSub),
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
        'muezzin_sound' => (l10n.settingsMuezzinTitle, l10n.settingsMuezzinSub),
        'reminder_times' => (
            l10n.settingsReminderTimesTitle,
            l10n.settingsReminderTimesSub,
          ),
        'calculation_method' => (
            l10n.settingsCalculationMethod,
            l10n.settingsPrayerTimesGroup,
          ),
        'manual_offset' => (
            l10n.settingsManualOffset,
            l10n.settingsPrayerTimesGroup,
          ),
        'prayer_location' => (
            l10n.settingsPrayerLocationTitle,
            l10n.settingsPrayerLocationSub,
          ),
        'hijri_offset' => (
            l10n.settingsHijriOffsetTitle,
            l10n.settingsHijriOffsetSub,
          ),
        'backup' => (l10n.settingsBackupTitle, l10n.settingsBackupSub),
        'vault_secure' => (
            l10n.settingsVaultSecure,
            l10n.settingsVaultSecureSub
          ),
        'haptics' => (l10n.settingsHaptics, l10n.settingsHapticsSub),
        'update_check' => (
            l10n.settingsUpdateCheck,
            l10n.settingsUpdateCheckSub
          ),
        'licenses' => (l10n.settingsLicensesTitle, l10n.settingsLicensesSub),
        'error_log' => (l10n.settingsErrorLogTitle, l10n.settingsErrorLogSub),
        'report_problem' => (l10n.settingsReportTitle, l10n.settingsReportSub),
        'about_developer' => (
            l10n.settingsAboutDeveloperTitle,
            l10n.settingsAboutDeveloperSub,
          ),
        _ => (e.id, ''),
      };

  IconData _entryIcon(SettingsEntry e) => switch (e.id) {
        'profile' => Icons.person_rounded,
        'theme_mode' => Icons.brightness_6_rounded,
        'accent_color' => Icons.palette_rounded,
        'language' => Icons.language_rounded,
        'all_notifications' => Icons.notifications_rounded,
        'follow_ringer' => Icons.volume_off_rounded,
        'notifications_center' => Icons.notifications_active_rounded,
        'muezzin_sound' => Icons.record_voice_over_rounded,
        'reminder_times' => Icons.schedule_rounded,
        'calculation_method' => Icons.calculate_rounded,
        'manual_offset' => Icons.more_time_rounded,
        'prayer_location' => Icons.place_rounded,
        'hijri_offset' => Icons.nightlight_round,
        'backup' => Icons.cloud_sync_rounded,
        'vault_secure' => Icons.lock_rounded,
        'haptics' => Icons.vibration_rounded,
        'update_check' => Icons.system_update_rounded,
        'licenses' => Icons.description_rounded,
        'error_log' => Icons.bug_report_rounded,
        'report_problem' => Icons.support_agent_rounded,
        'about_developer' => Icons.code_rounded,
        _ => Icons.settings_rounded,
      };

  /// فتح إدخال من نتيجة بحث: تمرير لموضعه هنا، أو رابط عميق لشاشته
  /// الأصلية — بلا نسخ أي حالة إعداد إلى هذه الشاشة.
  void _openEntry(SettingsEntry e) {
    switch (e.destination) {
      case SettingsDestination.inPlace:
        setState(() {
          _query = '';
          _searchCtrl.clear();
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
      case SettingsDestination.profile:
        AppRoutes.push(context, AppRoute.profile);
      case SettingsDestination.notificationsHub:
        AppRoutes.push(context, AppRoute.notificationsHub);
      case SettingsDestination.prayerTimes:
        AppRoutes.push(context, AppRoute.prayerTimes);
      case SettingsDestination.hijriEvents:
        AppRoutes.push(context, AppRoute.hijriEvents);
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
    }
  }

  Widget _searchField(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.only(bottom: ThalabSpacing.xxl),
      child: TextField(
        controller: _searchCtrl,
        textInputAction: TextInputAction.search,
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: l10n.settingsSearchHint,
          prefixIcon: const Icon(Icons.search_rounded),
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
          border: OutlineInputBorder(
            borderRadius: ThalabRadius.lgAll,
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  /// نتائج البحث مجمّعة على أقسام الخريطة، والأقسام الفارغة لا تظهر.
  List<Widget> _searchResults(AppLocalizations l10n) {
    final results = searchSettingsMap(
      _query,
      displayTextOf: (e) {
        final (title, sub) = _entryText(l10n, e);
        return '$title $sub';
      },
      sectionTextOf: (s) => _sectionTitle(l10n, s),
    );
    if (results.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: ThalabSpacing.hero),
          child: FoxEmptyState(
            mood: FoxMood.sleepy,
            title: l10n.settingsNoResultsTitle,
            subtitle: l10n.settingsNoResultsSub,
          ),
        ),
      ];
    }
    return [
      for (final (section, entries) in groupSettingsEntries(results))
        _group(
            '🔎',
            _sectionTitle(l10n, section),
            [
              for (final e in entries) ...[
                _navTile(
                  _entryIcon(e),
                  _entryText(l10n, e).$1,
                  _entryText(l10n, e).$2,
                  () => _openEntry(e),
                  badge: e.destination == SettingsDestination.inPlace
                      ? l10n.settingsHereBadge
                      : null,
                ),
                if (e != entries.last) const Divider(height: 1),
              ],
            ],
            0),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searching = _query.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        controller: _scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          _searchField(l10n),
          AnimatedSwitcher(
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
        ],
      ),
    );
  }

  List<Widget> _allGroups(AppLocalizations l10n) {
    return [
      _group(
          '👤',
          l10n.settingsProfileGroup,
          [
            _navTile(
              Icons.person_rounded,
              l10n.settingsProfileTitle,
              l10n.settingsProfileSub,
              () => AppRoutes.push(context, AppRoute.profile),
            ),
          ],
          0),
      _group(
        '🎨',
        l10n.settingsAppearanceGroup,
        [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (_, mode, __) => Row(
              children: [
                Expanded(
                  child: _themeCard(
                    l10n.themeLight,
                    false,
                    mode == ThemeMode.light,
                    () => ThemeController.instance.setTheme(ThemeMode.light),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _themeCard(
                    l10n.themeDark,
                    true,
                    mode == ThemeMode.dark,
                    () => ThemeController.instance.setTheme(ThemeMode.dark),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _themeCard(
                    l10n.themeSystem,
                    ThemeController.instance.isDark,
                    mode == ThemeMode.system,
                    () => ThemeController.instance.setTheme(ThemeMode.system),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.settingsAccentLabel,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<ThalabAccentPreset>(
            valueListenable: ThemeController.instance.accent,
            builder: (_, currentAccent, __) => Wrap(
              spacing: 10,
              runSpacing: 10,
              children: ThalabAccentPreset.values.map((preset) {
                final active = currentAccent == preset;
                return PressableScale(
                  onTap: () {
                    Haptics.selectionClick();
                    ThemeController.instance.setAccent(preset);
                  },
                  semanticLabel: _accentLabel(l10n, preset),
                  selected: active,
                  child: AnimatedContainer(
                    duration: ThalabMotion.effective(
                      context,
                      ThalabMotion.navItem,
                    ),
                    constraints:
                        const BoxConstraints(minHeight: ThalabTouch.min),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? preset.primary.withValues(alpha: 0.16)
                          : Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active
                            ? preset.primary
                            : Theme.of(context).dividerColor,
                        width: active ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: preset.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _accentLabel(l10n, preset),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: active
                                ? preset.primaryOnSurface(
                                    Theme.of(context).brightness ==
                                        Brightness.dark)
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        1,
        anchor: SettingsAnchor.appearance,
      ),
      _group(
        '🌐',
        l10n.settingsLanguageGroup,
        [_languageTiles(l10n)],
        2,
        anchor: SettingsAnchor.language,
      ),
      _group(
        '🔔',
        l10n.settingsNotificationsGroup,
        [
          _switchTile(
            l10n.settingsAllNotifications,
            l10n.settingsAllNotificationsSub,
            _notifMaster,
            _setMaster,
          ),
          const Divider(height: 1),
          _switchTile(
            l10n.settingsFollowRinger,
            l10n.settingsFollowRingerSub,
            _followRinger,
            _setFollowRinger,
          ),
          const Divider(height: 1),
          _navTile(
            Icons.notifications_active_rounded,
            l10n.settingsNotificationsCenter,
            l10n.settingsNotificationsCenterSub,
            () {
              AppRoutes.push(context, AppRoute.notificationsHub);
            },
          ),
          const Divider(height: 1),
          _navTile(
            Icons.record_voice_over_rounded,
            l10n.settingsMuezzinTitle,
            l10n.settingsMuezzinSub,
            () {
              AppRoutes.push(context, AppRoute.notificationsHub);
            },
          ),
          const Divider(height: 1),
          _navTile(
            Icons.schedule_rounded,
            l10n.settingsReminderTimesTitle,
            l10n.settingsReminderTimesSub,
            () {
              AppRoutes.push(context, AppRoute.notificationsHub);
            },
          ),
        ],
        3,
        anchor: SettingsAnchor.notifications,
      ),
      _group(
        '🕌',
        l10n.settingsPrayerTimesGroup,
        [
          ..._prayerSettingsTiles(),
          const Divider(height: 1),
          _navTile(
            Icons.place_rounded,
            l10n.settingsPrayerLocationTitle,
            l10n.settingsPrayerLocationSub,
            () => AppRoutes.push(context, AppRoute.prayerTimes),
          ),
          const Divider(height: 1),
          _navTile(
            Icons.nightlight_round,
            l10n.settingsHijriOffsetTitle,
            l10n.settingsHijriOffsetSub,
            () => AppRoutes.push(context, AppRoute.hijriEvents),
          ),
        ],
        4,
        anchor: SettingsAnchor.prayer,
      ),
      _group(
        '💾',
        l10n.settingsDataPrivacyGroup,
        [
          _navTile(
            Icons.cloud_sync_rounded,
            l10n.settingsBackupTitle,
            l10n.settingsBackupSub,
            () => AppRoutes.push(context, AppRoute.backup),
          ),
          const Divider(height: 1),
          _switchTile(
            l10n.settingsVaultSecure,
            l10n.settingsVaultSecureSub,
            _vaultSecure,
            _setVaultSecure,
          ),
        ],
        5,
        anchor: SettingsAnchor.dataPrivacy,
      ),
      _group(
        '🎯',
        l10n.settingsExperienceGroup,
        [
          _switchTile(
            l10n.settingsHaptics,
            l10n.settingsHapticsSub,
            _haptic,
            _setHaptic,
          ),
          const Divider(height: 1),
          _switchTile(
            l10n.settingsUpdateCheck,
            l10n.settingsUpdateCheckSub,
            _updateCheck,
            _setUpdateCheck,
          ),
          _updateCheckRow(l10n),
        ],
        6,
        anchor: SettingsAnchor.experience,
      ),
      _group(
          'ℹ️',
          l10n.settingsAboutGroup,
          [
            _navTile(
              Icons.description_rounded,
              l10n.settingsLicensesTitle,
              l10n.settingsLicensesSub,
              () => showThalabLicenses(context),
            ),
            const Divider(height: 1),
            _navTile(
              Icons.bug_report_rounded,
              l10n.settingsErrorLogTitle,
              l10n.settingsErrorLogSub,
              () => AppRoutes.push(context, AppRoute.errorLog),
            ),
            const Divider(height: 1),
            _navTile(
              Icons.support_agent_rounded,
              l10n.settingsReportTitle,
              l10n.settingsReportSub,
              () => showReportProblemSheet(context),
            ),
            const Divider(height: 1),
            _navTile(
              Icons.code_rounded,
              l10n.settingsAboutDeveloperTitle,
              l10n.settingsAboutDeveloperSub,
              () => showDeveloperSheet(context),
            ),
            const Divider(height: 1),
            _navTile(
              Icons.restart_alt_rounded,
              l10n.settingsReplayOnboarding,
              l10n.settingsReplayOnboardingSub,
              () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OnboardingScreen(
                      replay: true,
                      homeBuilder: (_) => const AppSettingsScreen(),
                    ),
                  ),
                );
              },
            ),
            const Divider(height: 1),
            _navTile(
              Icons.info_outline_rounded,
              l10n.settingsVersionTitle,
              AppInfo.display,
              () => showDeveloperSheet(context),
            ),
          ],
          7),
    ];
  }
}
