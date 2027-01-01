part of 'app_settings_screen.dart';

// جزء من مكتبة app_settings_screen.dart، فالدوال دي أعضاء في
// _AppSettingsScreenState وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// «أدراج ذوقك» المعتمدة (2026-12-26): اللغة أولًا، ثم وضع
/// المظهر، فلون الثيم، فخط التطبيق، فحجم الخط أصغر/عادي/أكبر
/// (عادي في النص بأمر أحمد 2027-01-01)، وتحت درج مقسوم:
/// الويدجت وتقليل الحركة. كل اختيار يتطبق فورًا بلا أي تأكيد
/// أو إلغاء نهائيًا، وبلا «حسب الجهاز».
extension _AppSettingsAppearancePart on _AppSettingsScreenState {
  /// درج واحد: مقبض صغير فوق، أيقونة في رقاقة، عنوان وشرح
  /// فوري، ثم أداة الاختيار تحتهما.
  Widget _drawer({
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final dark = ThalabPalette.isDark(context);
    final identity = ThalabPalette.identity(context, accent);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            dark
                ? const Color(0xFF16233F).withValues(alpha: 0.8)
                : Colors.white.withValues(alpha: 0.71),
            identity.withValues(alpha: dark ? 0.14 : 0.07),
          ],
        ),
        borderRadius: BorderRadius.circular(19),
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
      child: Stack(
        children: [
          Positioned(
            top: -8,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: identity.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: identity.withValues(alpha: dark ? 0.24 : 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 17,
                      color: ThalabPalette.readable(context, accent),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: ThalabPalette.text(context),
                            height: 1.35,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: ThalabPalette.muted(context),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              child,
            ],
          ),
        ],
      ),
    );
  }

  /// حاوية الاختيار المقسّم كما في التصميم.
  Widget _seg(Widget child) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }

  /// اختيار مقسّم: الحالي مميز بسطح فاتح وعلامة ✓، والدوس
  /// يطبّقه فورًا.
  Widget _choiceButton({
    required String label,
    required bool isCurrent,
    required Color accent,
    required VoidCallback onTap,
    IconData? icon,
    String? fontFamily,
  }) {
    accent = ThalabPalette.identity(context, accent);
    final dark = ThalabPalette.isDark(context);
    final readable = ThalabPalette.readable(context, accent);
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: isCurrent,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        curve: ThalabMotion.enter,
        // هدف لمس لا يقل عن ٤٨ في كل أدراج الاختيار.
        constraints: const BoxConstraints(minHeight: ThalabTouch.min),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        decoration: BoxDecoration(
          color: isCurrent
              ? accent.withValues(alpha: dark ? 0.28 : 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: isCurrent ? accent : Colors.transparent,
            width: 1.2,
          ),
          boxShadow: isCurrent
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.13),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isCurrent) ...[
              Icon(Icons.check_rounded, size: 15, color: readable),
              const SizedBox(width: 4),
            ],
            if (icon != null) ...[
              Icon(icon, size: 16, color: readable),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 13.5,
                    fontWeight: ThalabType.heavy,
                    color: isCurrent ? readable : ThalabPalette.muted(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// درج اللغة أولًا: تتبدل فورًا، ونصوص الإشعارات تُخبز وقت
  /// الجدولة فتُعاد جدولتها باللغة الجديدة لا القديمة.
  Widget _languageDrawer(AppLocalizations l10n, Color accent) {
    return ValueListenableBuilder<Locale>(
      valueListenable: LocaleController.instance.locale,
      builder: (_, current, __) {
        final currentIsEnglish = current.languageCode == 'en';
        return _drawer(
          icon: Icons.language_rounded,
          accent: accent,
          title: l10n.settingsLanguageTitle,
          subtitle: l10n.settingsLanguageSub,
          child: _seg(
            Row(
              children: [
                Expanded(
                  child: _choiceButton(
                    label: l10n.settingsLanguageArabic,
                    isCurrent: !currentIsEnglish,
                    accent: accent,
                    onTap: () => _applyLocale(LocaleController.arabic),
                  ),
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: _choiceButton(
                    label: l10n.settingsLanguageEnglish,
                    isCurrent: currentIsEnglish,
                    accent: accent,
                    onTap: () => _applyLocale(LocaleController.english),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _applyLocale(Locale locale) async {
    if (LocaleController.instance.locale.value.languageCode ==
        locale.languageCode) {
      return;
    }
    await LocaleController.instance.setLocale(locale);
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
  }

  /// درج وضع المظهر: فاتح/ليلي صريحان فقط، يتغير فورًا.
  Widget _modeDrawer(AppLocalizations l10n, Color accent) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance.mode,
      builder: (_, mode, __) => _drawer(
        icon: Icons.light_mode_rounded,
        accent: accent,
        title: l10n.settingsThemeModeTitle,
        subtitle: l10n.settingsThemeModeSub,
        child: _seg(
          Row(
            children: [
              Expanded(
                child: _choiceButton(
                  label: _plainLabel(l10n.themeLight),
                  icon: Icons.light_mode_rounded,
                  isCurrent: mode == ThemeMode.light,
                  accent: accent,
                  onTap: () =>
                      ThemeController.instance.setTheme(ThemeMode.light),
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: _choiceButton(
                  label: _plainLabel(l10n.themeDark),
                  icon: Icons.dark_mode_rounded,
                  isCurrent: mode == ThemeMode.dark,
                  accent: accent,
                  onTap: () =>
                      ThemeController.instance.setTheme(ThemeMode.dark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// درج لون الثيم: خمس نقاط، دوس اللون فيتطبق على طول
  /// وتتلون الويدجت بلونه وتُدفع لقطتها فورًا.
  Widget _accentDrawer(AppLocalizations l10n, Color accent) {
    return ValueListenableBuilder<ThalabAccentPreset>(
      valueListenable: ThemeController.instance.accent,
      builder: (_, currentAccent, __) => _drawer(
        icon: Icons.palette_rounded,
        accent: accent,
        title: l10n.settingsAccentTitle,
        subtitle: l10n.settingsAccentSub,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final preset in ThalabAccentPreset.values) ...[
              Semantics(
                button: true,
                selected: currentAccent == preset,
                label: _accentLabel(l10n, preset),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _applyAccent(preset),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: currentAccent == preset
                            ? preset.primary
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: preset.primary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.8),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: currentAccent == preset
                          ? Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: preset.onAccent,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
              if (preset != ThalabAccentPreset.values.last)
                const SizedBox(width: 14),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _applyAccent(ThalabAccentPreset preset) async {
    await ThemeController.instance.setAccent(preset);
    // الويدجت تتلون بلون التطبيق فورًا (الأخضر أخضر مائي)
    // لا بلمستها القديمة.
    await WidgetCustomization.syncAccentFromAppPreset(preset.name, force: true);
    await WidgetSnapshotService.push();
  }

  /// درج خط التطبيق: الأصيل/الورقة، كل اسم بخطّه نفسه.
  Widget _fontDrawer(AppLocalizations l10n, Color accent) {
    return ValueListenableBuilder<ThalabFont>(
      valueListenable: ThemeController.instance.font,
      builder: (_, currentFont, __) => _drawer(
        icon: Icons.text_fields_rounded,
        accent: accent,
        title: l10n.settingsFontTitle,
        subtitle: l10n.settingsFontSub,
        child: _seg(
          Row(
            children: [
              for (var i = 0; i < ThalabFont.values.length; i++) ...[
                Expanded(
                  child: _choiceButton(
                    label: _fontLabel(l10n, ThalabFont.values[i]),
                    fontFamily: ThalabFont.values[i].family,
                    isCurrent: currentFont == ThalabFont.values[i],
                    accent: accent,
                    onTap: () =>
                        ThemeController.instance.setFont(ThalabFont.values[i]),
                  ),
                ),
                if (i != ThalabFont.values.length - 1) const SizedBox(width: 3),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// درج حجم الخط: أصغر/عادي/أكبر، وعادي (١٫٠ الافتراضي
  /// الطبيعي) في النص بينهما صريحًا بأمر أحمد 2027-01-01،
  /// فالرجوع للطبيعي دوسة واحدة معلّمة لا إعادة دوس على
  /// المختار. كل دوسة تطبّق وتحفظ فورًا، ودوس الحالي نفسه
  /// يبقيه كما هو. بلا أيقونات داخل الأزرار حتى لا تضيق
  /// التسميات الثلاث أو تخرج حروفها في العرض الضيق؛ علامة
  /// ✓ والسطح المميز يكفيان لتعليم الحالي كسائر الأدراج.
  Widget _textSizeDrawer(AppLocalizations l10n, Color accent) {
    final smaller = ThemeController.textScaleChoices.first;
    final normal = ThemeController.textScaleChoices[1];
    final larger = ThemeController.textScaleChoices[2];
    return ValueListenableBuilder<double>(
      valueListenable: ThemeController.instance.textScale,
      builder: (_, currentScale, __) => _drawer(
        icon: Icons.format_size_rounded,
        accent: accent,
        title: l10n.settingsTextSizeTitle,
        subtitle: l10n.settingsTextSizeSub,
        child: _seg(
          Row(
            children: [
              Expanded(
                child: _choiceButton(
                  label: l10n.settingsTextSizeSmall,
                  isCurrent: currentScale == smaller,
                  accent: accent,
                  onTap: () => ThemeController.instance.setTextScale(smaller),
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: _choiceButton(
                  label: l10n.settingsTextSizeNormal,
                  isCurrent: currentScale == normal,
                  accent: accent,
                  onTap: () => ThemeController.instance.setTextScale(normal),
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: _choiceButton(
                  label: l10n.settingsTextSizeLarge,
                  isCurrent: currentScale == larger,
                  accent: accent,
                  onTap: () => ThemeController.instance.setTextScale(larger),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// الدرج المقسوم تحت: الويدجت ينقل لشاشة تخصيصها،
  /// وتقليل الحركة بمفتاحه.
  Widget _splitDrawer(AppLocalizations l10n, Color accent) {
    final dark = ThalabPalette.isDark(context);
    final identity = ThalabPalette.identity(context, accent);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget halfIcon(IconData icon) => Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: identity.withValues(alpha: dark ? 0.24 : 0.15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        size: 17,
        color: ThalabPalette.readable(context, accent),
      ),
    );
    TextStyle halfLabel() => TextStyle(
      fontSize: 13,
      fontWeight: ThalabType.heavy,
      color: ThalabPalette.text(context),
      height: 1.35,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFF16233F).withValues(alpha: 0.8)
            : Colors.white.withValues(alpha: 0.71),
        borderRadius: BorderRadius.circular(19),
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
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: l10n.widgetCustomTitle,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Haptics.selectionClick();
                      Navigator.of(context).push(
                        ThalabPageRoute<void>(
                          builder: (_) => const WidgetCustomizationScreen(),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          halfIcon(Icons.widgets_rounded),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.settingsWidgetsShort,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: halfLabel(),
                            ),
                          ),
                          Icon(
                            rtl
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            size: 20,
                            color: ThalabPalette.muted(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: dark
                  ? Colors.white.withValues(alpha: 0.1)
                  : Colors.black.withValues(alpha: 0.07),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    halfIcon(Icons.motion_photos_off_rounded),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.settingsReduceMotion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: halfLabel(),
                      ),
                    ),
                    ValueListenableBuilder<bool>(
                      valueListenable: ThemeController.instance.reduceMotion,
                      builder: (_, reduceMotion, __) => Switch(
                        value: reduceMotion,
                        onChanged: (v) {
                          Haptics.selectionClick();
                          ThemeController.instance.setReduceMotion(v);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
