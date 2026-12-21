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

/// إعدادات متكاملة بلغة «لوحة حية»: كارت مستقل لكل إعداد
/// بأيقونة موحدة وسهم فتح، ومعاينة ثيم مصغّرة تعرض شاشة
/// تطبيق بكل لون قبل تفعيله.
///
/// بلا مواقيت صلاة وبلا فرق هلال (مكانهما رفيق/التقويم)
/// وبلا ملف شخصي مكرر (مدخله الواحد في «المزيد») — حتى بحث
/// الإعدادات لا يعرضها. لكل إعداد مصدر حقيقة واحد: ما يعيش
/// هنا يُضبط هنا، وما يعيش في شاشة أخرى يوصَل إليه برابط.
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
  UpdateCheckResult? _updateResult;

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

  // ---------------------------------------------------------- المظهر
  /// معاينة مصغّرة لشاشة تطبيق: ترويسة وكروت وشريط تنقل،
  /// مرسومة بلون الثيم ووضع الإضاءة قبل التفعيل فعليًا.
  /// بطاقة خط: الاسم والمعاينة بخطّه نفسه، فالفرق يُرى قبل الاختيار.
  Widget _fontCard(AppLocalizations l10n, ThalabFont font, bool selected) {
    final accent = ThemeController.instance.accent.value;
    final dark = ThalabPalette.isDark(context);
    final primary = accent.primaryOnSurface(dark);
    return PressableScale(
      onTap: () => ThemeController.instance.setFont(font),
      semanticLabel: font.family,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? accent.primary.withValues(alpha: 0.12)
              : Theme.of(context).cardColor,
          borderRadius: ThalabRadius.xlAll,
          border: Border.all(
            color: selected ? accent.primary : ThalabPalette.border(context),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        font.family,
                        style: TextStyle(
                          fontFamily: font.family,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: ThalabPalette.text(context),
                        ),
                      ),
                      if (font == ThalabFont.cairo) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accent.primary.withValues(alpha: 0.16),
                            borderRadius: ThalabRadius.pillAll,
                          ),
                          child: Text(
                            l10n.settingsFontOfficial,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.settingsFontPreview,
                    style: TextStyle(
                      fontFamily: font.family,
                      fontSize: 13.5,
                      color: ThalabPalette.muted(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? primary : ThalabPalette.muted(context),
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniAppPreview({
    required ThalabAccentPreset preset,
    required bool dark,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    // المعاينة بنفس أسطح الثيم الفعلية (خلفية/كارت/حد/نص مشتقة
    // من اللون) فما يراه المستخدم هنا هو ما سيُطبق حرفيًا.
    // المعاينة الداكنة تعرض الداكن الهادئ الفعلي: نشط بني
    // دافئ ولمسة مشمشية، لا الخام الصارخ.
    final accent = preset.primaryFor(dark);
    final touch = dark ? preset.darkSecondary : preset.primary;
    final surfaces = preset.surfaces(dark);
    final bg = surfaces.background;
    final card = surfaces.card;
    final line = surfaces.border;
    final text = surfaces.text;
    final muted = surfaces.muted;
    // خطوط نسبية العرض حتى لا تفيض المعاينة في أضيق كارت.
    Widget bar(double factor, Color c, {double h = 5}) => FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: factor,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        curve: ThalabMotion.enter,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(ThalabRadius.xl),
          border: Border.all(
            color: selected ? accent : ThalabPalette.border(context),
            width: selected ? 2.2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: dark
                  ? Colors.black.withValues(alpha: selected ? 0.34 : 0.22)
                  : accent.withValues(alpha: selected ? 0.22 : 0.07),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            // ترويسة الشاشة المصغّرة: نقطة الثعلب بلون الثيم واسم التطبيق.
            Row(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.pets_rounded,
                    size: 11,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(child: bar(0.55, text, h: 6)),
                const SizedBox(width: 6),
                Icon(Icons.notifications_none_rounded, size: 13, color: muted),
              ],
            ),
            const SizedBox(height: 8),
            // كارت مميز بلون الثيم.
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topEnd,
                  end: AlignmentDirectional.bottomStart,
                  colors: [
                    accent,
                    dark ? preset.darkGradientEnd : preset.gradientEnd,
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: touch.withValues(alpha: dark ? 0.11 : 0.22),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.mosque_rounded, size: 13, color: touch),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(0.85, text, h: 6),
                        const SizedBox(height: 4),
                        bar(0.6, muted),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: card,
                      shape: BoxShape.circle,
                      border: Border.all(color: line),
                    ),
                    child: Icon(
                      Icons.chevron_left_rounded,
                      size: 12,
                      color: touch,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            // كارت عادي.
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: touch.withValues(alpha: dark ? 0.11 : 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.photo_library_rounded,
                      size: 13,
                      color: touch,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(0.65, text, h: 6),
                        const SizedBox(height: 4),
                        bar(0.9, muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // شريط تنقل سفلي: النقطة المفعّلة بلون الثيم.
            Container(
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var i = 0; i < 4; i++)
                    Container(
                      width: i == 0 ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == 0 ? accent : line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(Icons.check_circle_rounded, size: 15, color: accent),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.heavy,
                      color: text,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _appearanceCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.settings,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.settingsThemeModeTitle,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.heavy,
              color: ThalabPalette.text(context),
            ),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (_, mode, __) =>
                ValueListenableBuilder<ThalabAccentPreset>(
                  valueListenable: ThemeController.instance.accent,
                  // بطاقات الوضع تعاين بلون التمييز المعلّق نفسه، فتُرى
                  // التركيبة كاملة (وضع + لون) قبل تفعيل أيٍّ منهما.
                  builder: (_, accent, __) => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _miniAppPreview(
                          preset: _pendingAccent ?? accent,
                          dark: false,
                          label: _plainLabel(l10n.themeLight),
                          selected: mode == ThemeMode.light,
                          onTap: () => ThemeController.instance.setTheme(
                            ThemeMode.light,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _miniAppPreview(
                          preset: _pendingAccent ?? accent,
                          dark: true,
                          label: _plainLabel(l10n.themeDark),
                          selected: mode == ThemeMode.dark,
                          onTap: () =>
                              ThemeController.instance.setTheme(ThemeMode.dark),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _miniAppPreview(
                          preset: _pendingAccent ?? accent,
                          dark: ThemeController.instance.isDark,
                          label: _plainLabel(l10n.themeSystem),
                          selected: mode == ThemeMode.system,
                          onTap: () => ThemeController.instance.setTheme(
                            ThemeMode.system,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.settingsFontTitle,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.heavy,
              color: ThalabPalette.text(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            l10n.settingsFontSub,
            style: TextStyle(
              fontSize: ThalabType.bodySm,
              color: ThalabPalette.muted(context),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<ThalabFont>(
            valueListenable: ThemeController.instance.font,
            builder: (_, currentFont, __) => Column(
              children: [
                for (final font in ThalabFont.values) ...[
                  _fontCard(l10n, font, currentFont == font),
                  if (font != ThalabFont.values.last)
                    const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.settingsAccentTitle,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.heavy,
              color: ThalabPalette.text(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            l10n.settingsAccentSub,
            style: TextStyle(
              fontSize: ThalabType.bodySm,
              color: ThalabPalette.muted(context),
            ),
          ),
          const SizedBox(height: 10),
          // كل لون يعرض شاشة التطبيق المصغّرة به قبل التفعيل:
          // النقر يعاين فقط (لون معلّق)، وزر التفعيل وحده يطبّق.
          ValueListenableBuilder<ThalabAccentPreset>(
            valueListenable: ThemeController.instance.accent,
            builder: (_, currentAccent, __) {
              final pending = _pendingAccent ?? currentAccent;
              final dark = ThalabPalette.isDark(context);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final w = (constraints.maxWidth - 20) / 3;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final preset in ThalabAccentPreset.values)
                            SizedBox(
                              width: w,
                              child: _miniAppPreview(
                                preset: preset,
                                dark: dark,
                                label: _accentLabel(l10n, preset),
                                selected: pending == preset,
                                onTap: () {
                                  Haptics.selectionClick();
                                  setState(() => _pendingAccent = preset);
                                },
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  if (pending == currentAccent)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: pending.primary.withValues(alpha: 0.14),
                          borderRadius: ThalabRadius.pillAll,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 17,
                              color: pending.primaryOnSurface(dark),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.settingsAccentActive,
                              style: TextStyle(
                                fontWeight: ThalabType.heavy,
                                fontSize: ThalabType.bodySm,
                                color: pending.primaryOnSurface(dark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: pending.primary,
                        foregroundColor: pending.onAccent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(ThalabRadius.lg),
                        ),
                      ),
                      onPressed: () {
                        ThemeController.instance.setAccent(pending);
                        setState(() => _pendingAccent = null);
                      },
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        '${l10n.settingsAccentApply} — '
                        '${_accentLabel(l10n, pending)}',
                        style: const TextStyle(fontWeight: ThalabType.heavy),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- اللغة
  Widget _languageCard(AppLocalizations l10n) {
    return ValueListenableBuilder<Locale>(
      valueListenable: LocaleController.instance.locale,
      builder: (_, current, __) => Row(
        children: [
          Expanded(
            child: _languageChoice(
              l10n.settingsLanguageArabic,
              current.languageCode != 'en',
              () async {
                await LocaleController.instance.setLocale(
                  LocaleController.arabic,
                );
                // نصوص الإشعارات تُخبز وقت الجدولة: إعادة جدولة
                // حتى تصل باللغة الجديدة لا القديمة.
                RafiqNotificationsService.instance
                    .requestResyncFromSavedLocation();
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _languageChoice(
              l10n.settingsLanguageEnglish,
              current.languageCode == 'en',
              () async {
                await LocaleController.instance.setLocale(
                  LocaleController.english,
                );
                RafiqNotificationsService.instance
                    .requestResyncFromSavedLocation();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _languageChoice(String label, bool selected, VoidCallback onTap) {
    const accent = MoreCornerColors.settings;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        curve: ThalabMotion.enter,
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: moreCornerCardDecoration(
          context,
          accent: accent,
          emphasized: selected,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            MoreCornerIcon(
              icon: Icons.language_rounded,
              accent: accent,
              size: 36,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.heavy,
                  color: ThalabPalette.text(context),
                ),
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: ThalabPalette.readable(context, accent),
              ),
            ],
          ],
        ),
      ),
    );
  }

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

  Widget _sectionTitle(String title, IconData icon, {SettingsAnchor? anchor}) {
    final titleWidget = MoreCornerSectionTitle(title: title, icon: icon);
    if (anchor == null) return titleWidget;
    return KeyedSubtree(key: _anchorKeys[anchor], child: titleWidget);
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

  List<Widget> _allGroups(AppLocalizations l10n) {
    return [
      _sectionTitle(
        l10n.settingsAppearanceGroup,
        Icons.palette_rounded,
        anchor: SettingsAnchor.appearance,
      ),
      _appearanceCard(l10n),
      _sectionTitle(
        l10n.settingsLanguageGroup,
        Icons.language_rounded,
        anchor: SettingsAnchor.language,
      ),
      _languageCard(l10n),
      _sectionTitle(
        l10n.settingsNotificationsGroup,
        Icons.notifications_rounded,
        anchor: SettingsAnchor.notifications,
      ),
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
      _sectionTitle(
        l10n.settingsDataPrivacyGroup,
        Icons.shield_rounded,
        anchor: SettingsAnchor.dataPrivacy,
      ),
      _navRow(
        Icons.cloud_sync_rounded,
        MoreCornerColors.backup,
        l10n.settingsBackupTitle,
        l10n.settingsBackupSub,
        () => AppRoutes.push(context, AppRoute.backup),
      ),
      moreCornerGap,
      _switchRow(
        Icons.lock_rounded,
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
      _sectionTitle(
        l10n.settingsExperienceGroup,
        Icons.tune_rounded,
        anchor: SettingsAnchor.experience,
      ),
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
      _switchRow(
        Icons.system_update_rounded,
        ThalabPalette.sage,
        l10n.settingsUpdateCheck,
        l10n.settingsUpdateCheckSub,
        _updateCheck,
        _setUpdateCheck,
      ),
      _updateCheckRow(l10n),
      _sectionTitle(l10n.settingsAboutGroup, Icons.info_outline_rounded),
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
