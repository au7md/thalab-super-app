// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
import '../more_corner_design.dart';
import 'widget_customization_screen.dart';
import '../../../core/transitions.dart';

part 'app_settings_appearance_part.dart';

/// شاشة «المظهر واللغة» بشكل ١ المعتمد (2026-12-26): لا ركن
/// إعدادات ولا قائمة مجموعات؛ هذه الشاشة للمظهر واللغة وويدجت
/// الشاشة الرئيسية وتقليل الحركة والاهتزاز وإعادة الضبط فقط.
/// باقي الإعدادات في أقسامها الأصلية بلا ضياع: الصلاة والأذان
/// والإشعارات في مركز الإشعارات، حماية/إخفاء الخزنة داخل
/// الخزنة، النسخ في بطاقته، وفحص التحديث داخل حول التطبيق.
/// كل تغيير كبير اختيار معلّق لا يُفعَّل إلا بالتأكيد.
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key, this.section});

  /// توافق مع مداخل قديمة: الشاشة دائمًا المظهر واللغة.
  final SettingsSection? section;

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  bool _haptic = true;

  /// لون التمييز المعروض في المعاينة ولم يُفعَّل بعد: النقر على
  /// مصغّرة يعاين فقط، وزر التفعيل وحده يطبّق — فلا يتغير التطبيق
  /// قبل أن يرى المستخدم شكله باللون الجديد.
  ThalabAccentPreset? _pendingAccent;
  ThemeMode? _pendingMode;
  ThalabFont? _pendingFont;
  Locale? _pendingLocale;
  double? _pendingTextScale;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _haptic = prefs.getBool('settings_haptic') ?? true;
    });
  }

  Future<void> _setMaster(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_master_enabled', v);
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
  }

  Future<void> _setFollowRinger(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adhan_follow_ringer', v);
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
  }

  Future<void> _setVaultSecure(bool v) => ScreenSecure.setEnabled(v);

  Future<void> _setVaultHidden(bool v) => VaultVisibility.setHidden(v);

  Future<void> _setUpdateCheck(bool v) => UpdateChecker.setEnabled(v);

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
  Color _sectionAccent(SettingsSection section) => const Color(0xFF5B3F8F);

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

  // ---------------------------------------------------------- المظهر واللغة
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

  List<Widget> _appearanceContent(AppLocalizations l10n) {
    final accent = _sectionAccent(SettingsSection.appearanceLanguage);
    return [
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
        _switchRow(
          Icons.vibration_rounded,
          accent,
          l10n.settingsHaptics,
          l10n.settingsHapticsSub,
          _haptic,
          _setHaptic,
          feedback: false,
        ),
        _navRow(
          Icons.restart_alt_rounded,
          accent,
          l10n.settingsResetDefaults,
          l10n.settingsResetDefaultsSub,
          () => _resetDefaults(l10n),
        ),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
                      l10n.settingsGroupAppearanceLanguage,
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
              for (final child in _appearanceContent(l10n)) ...[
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
