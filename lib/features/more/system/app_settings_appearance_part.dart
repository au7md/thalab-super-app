part of 'app_settings_screen.dart';

// جزء من مكتبة app_settings_screen.dart، فالدوال دي أعضاء في
// _AppSettingsScreenState وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// كروت المظهر واللغة: كل اختيار معلّق بمعاينته ولا يُفعَّل
/// إلا بزر تأكيد، وبلا «حسب الجهاز».
extension _AppSettingsAppearancePart on _AppSettingsScreenState {
  /// صف التأكيد الموحد: الاختيار المعلّق لا يُفعَّل إلا بهذا
  /// الزر، وإن كان هو الحالي ظهرت شارة «الحالي» بدل الزر.
  Widget _confirmRow(
    AppLocalizations l10n, {
    required bool isCurrent,
    required VoidCallback onApply,
  }) {
    if (isCurrent) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: MoreCornerColors.settings.withValues(alpha: 0.14),
            borderRadius: ThalabRadius.pillAll,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_rounded,
                size: 17,
                color: ThalabPalette.readable(
                  context,
                  MoreCornerColors.settings,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                l10n.settingsCurrentChoice,
                style: TextStyle(
                  fontWeight: ThalabType.heavy,
                  fontSize: ThalabType.bodySm,
                  color: ThalabPalette.readable(
                    context,
                    MoreCornerColors.settings,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return FilledButton.icon(
      onPressed: onApply,
      icon: const Icon(Icons.check_rounded, size: 18),
      label: Text(
        l10n.settingsConfirmApply,
        style: const TextStyle(fontWeight: ThalabType.heavy),
      ),
    );
  }

  Widget _pendingHint(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Text(
      l10n.settingsPendingHint,
      style: TextStyle(
        fontSize: ThalabType.bodySm,
        color: ThalabPalette.muted(context),
      ),
    ),
  );
  // ---------------------------------------------------------- المظهر
  /// معاينة مصغّرة لشاشة تطبيق: ترويسة وكروت وشريط تنقل،
  /// مرسومة بلون الثيم ووضع الإضاءة قبل التفعيل فعليًا.
  /// بطاقة خط: الاسم والمعاينة بخطّه نفسه، فالفرق يُرى قبل الاختيار.
  Widget _fontCard(AppLocalizations l10n, ThalabFont font, bool selected) {
    final accent = ThemeController.instance.accent.value;
    final dark = ThalabPalette.isDark(context);
    final primary = accent.primaryOnSurface(dark);
    return PressableScale(
      onTap: () {
        Haptics.selectionClick();
        setState(() => _pendingFont = font);
      },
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
          _pendingHint(l10n),
          const SizedBox(height: 10),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (_, mode, __) =>
                ValueListenableBuilder<ThalabAccentPreset>(
                  valueListenable: ThemeController.instance.accent,
                  // بطاقتا الوضع تعاينان بلون التمييز المعلّق نفسه،
                  // فتُرى التركيبة كاملة قبل تأكيد أيٍّ منهما.
                  // وضعان صريحان فقط، بلا «حسب الجهاز».
                  builder: (_, accent, __) {
                    final pending = _pendingMode ?? mode;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _miniAppPreview(
                                preset: _pendingAccent ?? accent,
                                dark: false,
                                label: _plainLabel(l10n.themeLight),
                                selected: pending == ThemeMode.light,
                                onTap: () {
                                  Haptics.selectionClick();
                                  setState(
                                    () => _pendingMode = ThemeMode.light,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _miniAppPreview(
                                preset: _pendingAccent ?? accent,
                                dark: true,
                                label: _plainLabel(l10n.themeDark),
                                selected: pending == ThemeMode.dark,
                                onTap: () {
                                  Haptics.selectionClick();
                                  setState(() => _pendingMode = ThemeMode.dark);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _confirmRow(
                          l10n,
                          isCurrent: pending == mode,
                          onApply: () {
                            ThemeController.instance.setTheme(pending);
                            setState(() => _pendingMode = null);
                          },
                        ),
                      ],
                    );
                  },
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
            builder: (_, currentFont, __) {
              final pending = _pendingFont ?? currentFont;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final font in ThalabFont.values) ...[
                    _fontCard(l10n, font, pending == font),
                    const SizedBox(height: 10),
                  ],
                  _confirmRow(
                    l10n,
                    isCurrent: pending == currentFont,
                    onApply: () {
                      ThemeController.instance.setFont(pending);
                      setState(() => _pendingFont = null);
                    },
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          Text(
            l10n.settingsTextSizeTitle,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.heavy,
              color: ThalabPalette.text(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            l10n.settingsTextSizeSub,
            style: TextStyle(
              fontSize: ThalabType.bodySm,
              color: ThalabPalette.muted(context),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<double>(
            valueListenable: ThemeController.instance.textScale,
            builder: (_, currentScale, __) {
              final pending = _pendingTextScale ?? currentScale;
              final labels = [
                l10n.settingsTextSizeSmall,
                l10n.settingsTextSizeNormal,
                l10n.settingsTextSizeLarge,
                l10n.settingsTextSizeLargest,
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      for (
                        var i = 0;
                        i < ThemeController.textScaleChoices.length;
                        i++
                      ) ...[
                        Expanded(
                          child: PressableScale(
                            onTap: () {
                              Haptics.selectionClick();
                              setState(
                                () => _pendingTextScale =
                                    ThemeController.textScaleChoices[i],
                              );
                            },
                            semanticLabel: labels[i],
                            selected:
                                pending == ThemeController.textScaleChoices[i],
                            child: AnimatedContainer(
                              duration: ThalabMotion.effective(
                                context,
                                ThalabMotion.navItem,
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    pending ==
                                        ThemeController.textScaleChoices[i]
                                    ? MoreCornerColors.settings.withValues(
                                        alpha: 0.16,
                                      )
                                    : Theme.of(context).cardColor,
                                borderRadius: ThalabRadius.xlAll,
                                border: Border.all(
                                  color:
                                      pending ==
                                          ThemeController.textScaleChoices[i]
                                      ? MoreCornerColors.settings
                                      : ThalabPalette.border(context),
                                  width:
                                      pending ==
                                          ThemeController.textScaleChoices[i]
                                      ? 2
                                      : 1,
                                ),
                              ),
                              child: Text(
                                labels[i],
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize:
                                      13 * ThemeController.textScaleChoices[i],
                                  fontWeight: ThalabType.heavy,
                                  color: ThalabPalette.text(context),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (i != ThemeController.textScaleChoices.length - 1)
                          const SizedBox(width: 8),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  _confirmRow(
                    l10n,
                    isCurrent: pending == currentScale,
                    onApply: () {
                      ThemeController.instance.setTextScale(pending);
                      setState(() => _pendingTextScale = null);
                    },
                  ),
                ],
              );
            },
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
      builder: (_, current, __) {
        final pending = _pendingLocale ?? current;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _languageChoice(
                    l10n.settingsLanguageArabic,
                    pending.languageCode != 'en',
                    () {
                      Haptics.selectionClick();
                      setState(() => _pendingLocale = LocaleController.arabic);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _languageChoice(
                    l10n.settingsLanguageEnglish,
                    pending.languageCode == 'en',
                    () {
                      Haptics.selectionClick();
                      setState(() => _pendingLocale = LocaleController.english);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _pendingHint(l10n),
            const SizedBox(height: 12),
            _confirmRow(
              l10n,
              isCurrent: pending.languageCode == current.languageCode,
              onApply: () async {
                await LocaleController.instance.setLocale(pending);
                if (mounted) setState(() => _pendingLocale = null);
                // نصوص الإشعارات تُخبز وقت الجدولة: إعادة جدولة
                // حتى تصل باللغة الجديدة لا القديمة.
                RafiqNotificationsService.instance
                    .requestResyncFromSavedLocation();
              },
            ),
          ],
        );
      },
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
}
