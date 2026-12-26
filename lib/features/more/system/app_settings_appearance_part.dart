part of 'app_settings_screen.dart';

// جزء من مكتبة app_settings_screen.dart، فالدوال دي أعضاء في
// _AppSettingsScreenState وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// كتل المظهر واللغة بتصميم الإعدادات المنظمة المعتمد: صف أيقونة
/// وحالة حالية، ثم اختيارات مدمجة، وكل تغيير معلّق لا يُفعَّل
/// إلا بزر تأكيد مع إلغاء صريح، وبلا «حسب الجهاز».
extension _AppSettingsAppearancePart on _AppSettingsScreenState {
  /// تأكيد/إلغاء موحدان: المعلّق المختلف عن الحالي ينتظر التأكيد،
  /// والمساوي له شارة «الحالي» فقط.
  Widget _confirmRow(
    AppLocalizations l10n, {
    required bool isCurrent,
    required VoidCallback onApply,
    required VoidCallback onCancel,
    Color? accent,
    Color foreground = Colors.white,
  }) {
    final color = ThalabPalette.identity(
      context,
      accent ?? MoreCornerColors.settings,
    );
    if (isCurrent) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: _valuePill('${l10n.settingsCurrentChoice} ✓', color),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            l10n.settingsAwaitingConfirmation,
            style: TextStyle(
              fontSize: ThalabType.caption,
              fontWeight: ThalabType.bold,
              color: ThalabPalette.readable(context, color),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: foreground,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onApply,
                child: Text(
                  l10n.settingsConfirmApply,
                  style: const TextStyle(fontWeight: ThalabType.heavy),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.border(context),
                  foregroundColor: ThalabPalette.text(context),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onCancel,
                child: Text(
                  l10n.commonCancel,
                  style: const TextStyle(fontWeight: ThalabType.heavy),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// كتلة إعداد واحدة كبطاقة مجموعة التصميم: عنوان ١٤ ثم
  /// أدوات الاختيار، على سطح شفاف بحدّ هادئ.
  Widget _settingBlock({
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required String currentLabel,
    required Widget child,
    double indent = 49,
  }) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFF16233F).withValues(alpha: 0.8)
            : Colors.white.withValues(alpha: 0.71),
        borderRadius: BorderRadius.circular(18),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: ThalabPalette.text(context),
                    height: 1.4,
                  ),
                ),
              ),
              _valuePill(currentLabel, accent),
            ],
          ),
          const SizedBox(height: 8),
          child,
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: ThalabPalette.text(context).withValues(alpha: 0.75),
                height: 1.6,
              ),
            ),
          ],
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

  /// اختيار مقسّم مدمج بارتفاع واحد ثابت: المعلّق مميز بحدّ
  /// أسمك وصبغة، وزرا التأكيد/الإلغاء تحته يقولان إنه بانتظار
  /// التأكيد فلا شارة داخل الزر تزحم الاسم وتقصّه.
  Widget _choiceButton({
    required String label,
    required bool isCurrent,
    required bool isPending,
    required Color accent,
    required VoidCallback onTap,
    IconData? icon,
    String? fontFamily,
    AppLocalizations? l10n,
    double fontSize = 13.5,
    String? sublabel,
  }) {
    accent = ThalabPalette.identity(context, accent);
    final dark = ThalabPalette.isDark(context);
    final readable = ThalabPalette.readable(context, accent);
    return PressableScale(
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      semanticLabel: label,
      selected: isPending,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        curve: ThalabMotion.enter,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        decoration: BoxDecoration(
          color: isPending
              ? (dark ? const Color(0xFFF2E9D8) : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: isPending
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.13),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 16,
                    color: isPending ? const Color(0xFF33261A) : readable,
                  ),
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
                        fontSize: fontSize,
                        fontWeight: ThalabType.heavy,
                        color: isPending
                            ? const Color(0xFF33261A)
                            : ThalabPalette.muted(context),
                      ),
                    ),
                  ),
                ),
                if (isCurrent) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: isPending ? const Color(0xFF33261A) : readable,
                  ),
                ],
              ],
            ),
            if (sublabel != null) ...[
              const SizedBox(height: 1),
              Text(
                sublabel,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: ThalabType.bold,
                  color: isPending
                      ? const Color(0xFF33261A).withValues(alpha: 0.85)
                      : readable.withValues(alpha: 0.85),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// بطاقة خط كما في التصميم: عيّنة «الثعلب» بخطّها، الاسم،
  /// ووصفه — والمختارة بحدّ ذهبي وصبغة هادئة.
  Widget _fontCard(
    AppLocalizations l10n, {
    required ThalabFont font,
    required bool isCurrent,
    required bool isPending,
    required VoidCallback onTap,
  }) {
    final dark = ThalabPalette.isDark(context);
    final label = _fontLabel(l10n, font);
    return PressableScale(
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      semanticLabel: label,
      selected: isPending,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        curve: ThalabMotion.enter,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isPending
              ? (dark ? const Color(0xFF2A3A5F) : const Color(0xFFFDF3DD))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isPending
                ? const Color(0xFFC98A2D)
                : Colors.black.withValues(alpha: dark ? 0.0 : 0.08),
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.settingsFontSample,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: font.family,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.text(context),
                      height: 1.35,
                    ),
                  ),
                ),
                if (isCurrent)
                  const Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: Color(0xFFC98A2D),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: font.family,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: ThalabPalette.text(context),
                height: 1.4,
              ),
            ),
            Text(
              font == ThalabFont.cairo
                  ? l10n.settingsFontOfficialClear
                  : l10n.settingsFontComfortable,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: ThalabPalette.text(context).withValues(alpha: 0.75),
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _appearanceCard(AppLocalizations l10n) {
    final accent = _sectionAccent(SettingsSection.appearanceLanguage);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // الوضع: فاتح/ليلي صريحان فقط، بلا «حسب الجهاز».
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.instance.mode,
          builder: (_, mode, __) {
            final pending = _pendingMode ?? mode;
            return _settingBlock(
              icon: Icons.light_mode_rounded,
              accent: accent,
              title: l10n.settingsThemeModeTitle,
              subtitle: l10n.settingsPendingHint,
              currentLabel: _plainLabel(
                mode == ThemeMode.dark ? l10n.themeDark : l10n.themeLight,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _seg(
                    Row(
                      children: [
                        Expanded(
                          child: _choiceButton(
                            label: _plainLabel(l10n.themeLight),
                            icon: Icons.light_mode_rounded,
                            isCurrent: mode == ThemeMode.light,
                            isPending: pending == ThemeMode.light,
                            accent: accent,
                            l10n: l10n,
                            onTap: () =>
                                setState(() => _pendingMode = ThemeMode.light),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _choiceButton(
                            label: _plainLabel(l10n.themeDark),
                            icon: Icons.dark_mode_rounded,
                            isCurrent: mode == ThemeMode.dark,
                            isPending: pending == ThemeMode.dark,
                            accent: accent,
                            l10n: l10n,
                            onTap: () =>
                                setState(() => _pendingMode = ThemeMode.dark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _confirmRow(
                    l10n,
                    isCurrent: pending == mode,
                    accent: accent,
                    onApply: () {
                      ThemeController.instance.setTheme(pending);
                      setState(() => _pendingMode = null);
                    },
                    onCancel: () => setState(() => _pendingMode = null),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        // لون الهوية: نقاط الألوان الخمسة الحقيقية، اختيارها
        // معاينة معلّقة والتأكيد وحده يفعّل.
        ValueListenableBuilder<ThalabAccentPreset>(
          valueListenable: ThemeController.instance.accent,
          builder: (_, currentAccent, __) {
            final pending = _pendingAccent ?? currentAccent;
            return _settingBlock(
              icon: Icons.palette_rounded,
              accent: accent,
              title: l10n.settingsAccentTitle,
              subtitle: l10n.settingsAccentSub,
              currentLabel: _accentLabel(l10n, currentAccent),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 16,
                    runSpacing: 10,
                    children: [
                      for (final preset in ThalabAccentPreset.values)
                        Semantics(
                          button: true,
                          selected: pending == preset,
                          label: _accentLabel(l10n, preset),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              Haptics.selectionClick();
                              setState(() => _pendingAccent = preset);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: pending == preset
                                      ? const Color(0xFFC98A2D)
                                      : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: preset.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.2,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: pending == preset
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
                    ],
                  ),
                  if (pending != currentAccent) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${_accentLabel(l10n, pending)} · '
                      '${l10n.settingsAwaitingConfirmation}',
                      style: TextStyle(
                        fontSize: ThalabType.captionLg,
                        fontWeight: ThalabType.bold,
                        color: ThalabPalette.readable(context, accent),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _confirmRow(
                    l10n,
                    isCurrent: pending == currentAccent,
                    accent: pending.primary,
                    foreground: pending.onAccent,
                    onApply: () async {
                      await ThemeController.instance.setAccent(pending);
                      // الويدجت تتلون بلون التطبيق المؤكد فورًا
                      // (الأخضر أخضر مائي) لا بلمستها القديمة.
                      await WidgetCustomization.syncAccentFromAppPreset(
                        pending.name,
                        force: true,
                      );
                      await WidgetSnapshotService.push();
                      if (mounted) setState(() => _pendingAccent = null);
                    },
                    onCancel: () => setState(() => _pendingAccent = null),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        // الخط: كل اسم بخطّه نفسه معاينة حية قبل التأكيد.
        ValueListenableBuilder<ThalabFont>(
          valueListenable: ThemeController.instance.font,
          builder: (_, currentFont, __) {
            final pending = _pendingFont ?? currentFont;
            return _settingBlock(
              icon: Icons.text_fields_rounded,
              accent: accent,
              title: l10n.settingsFontTitle,
              subtitle: l10n.settingsFontSub,
              currentLabel: _fontLabel(l10n, currentFont),
              indent: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // خطان في بطاقتين كما في التصور: الاسم المرح
                  // بخطّه نفسه ووصفه تحته، بلا خط الإسكندرية.
                  Row(
                    children: [
                      for (var i = 0; i < ThalabFont.values.length; i++) ...[
                        Expanded(
                          child: _fontCard(
                            l10n,
                            font: ThalabFont.values[i],
                            isCurrent: currentFont == ThalabFont.values[i],
                            isPending: pending == ThalabFont.values[i],
                            onTap: () => setState(
                              () => _pendingFont = ThalabFont.values[i],
                            ),
                          ),
                        ),
                        if (i != ThalabFont.values.length - 1)
                          const SizedBox(width: 9),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: ThalabPalette.identity(context, accent).withValues(
                        alpha: ThalabPalette.isDark(context) ? 0.16 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      l10n.settingsFontPreview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: pending.family,
                        fontSize: 13,
                        color: ThalabPalette.text(context),
                        height: ThalabType.captionLineHeight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _confirmRow(
                    l10n,
                    isCurrent: pending == currentFont,
                    accent: accent,
                    onApply: () {
                      ThemeController.instance.setFont(pending);
                      setState(() => _pendingFont = null);
                    },
                    onCancel: () => setState(() => _pendingFont = null),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        // حجم الخط: أربع درجات مدمجة فوق تكبير الجهاز.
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
            return _settingBlock(
              icon: Icons.format_size_rounded,
              accent: accent,
              title: l10n.settingsTextSizeTitle,
              subtitle: l10n.settingsTextSizeSub,
              currentLabel: _textSizeLabel(l10n, currentScale),
              indent: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _seg(
                    Row(
                      children: [
                        for (
                          var i = 0;
                          i < ThemeController.textScaleChoices.length;
                          i++
                        ) ...[
                          Expanded(
                            child: _choiceButton(
                              label: labels[i],
                              // كل درجة بحجمها الفعلي تقريبًا حتى
                              // تُرى قبل التأكيد بلا قصّ.
                              fontSize: const [11.5, 13.0, 14.5, 16.0][i],
                              isCurrent:
                                  currentScale ==
                                  ThemeController.textScaleChoices[i],
                              isPending:
                                  pending ==
                                  ThemeController.textScaleChoices[i],
                              accent: accent,
                              l10n: l10n,
                              onTap: () => setState(
                                () => _pendingTextScale =
                                    ThemeController.textScaleChoices[i],
                              ),
                            ),
                          ),
                          if (i != ThemeController.textScaleChoices.length - 1)
                            const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.settingsFontPreview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5 * pending,
                      color: ThalabPalette.muted(context),
                      height: ThalabType.captionLineHeight,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _confirmRow(
                    l10n,
                    isCurrent: pending == currentScale,
                    accent: accent,
                    onApply: () {
                      ThemeController.instance.setTextScale(pending);
                      setState(() => _pendingTextScale = null);
                    },
                    onCancel: () => setState(() => _pendingTextScale = null),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------- اللغة
  Widget _languageCard(AppLocalizations l10n) {
    final accent = _sectionAccent(SettingsSection.appearanceLanguage);
    return ValueListenableBuilder<Locale>(
      valueListenable: LocaleController.instance.locale,
      builder: (_, current, __) {
        final pending = _pendingLocale ?? current;
        final currentIsEnglish = current.languageCode == 'en';
        return _settingBlock(
          icon: Icons.translate_rounded,
          accent: accent,
          title: l10n.settingsLanguageTitle,
          subtitle: l10n.settingsLanguageSub,
          currentLabel: currentIsEnglish
              ? l10n.settingsLanguageEnglish
              : l10n.settingsLanguageArabic,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _seg(
                Row(
                  children: [
                    Expanded(
                      child: _choiceButton(
                        label: l10n.settingsLanguageArabic,
                        icon: Icons.language_rounded,
                        isCurrent: !currentIsEnglish,
                        isPending: pending.languageCode != 'en',
                        accent: accent,
                        l10n: l10n,
                        onTap: () => setState(
                          () => _pendingLocale = LocaleController.arabic,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _choiceButton(
                        label: l10n.settingsLanguageEnglish,
                        icon: Icons.language_rounded,
                        isCurrent: currentIsEnglish,
                        isPending: pending.languageCode == 'en',
                        accent: accent,
                        l10n: l10n,
                        onTap: () => setState(
                          () => _pendingLocale = LocaleController.english,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.settingsPendingHint,
                style: TextStyle(
                  fontSize: ThalabType.captionLg,
                  color: ThalabPalette.muted(context),
                  height: ThalabType.captionLineHeight,
                ),
              ),
              const SizedBox(height: 10),
              _confirmRow(
                l10n,
                isCurrent: pending.languageCode == current.languageCode,
                accent: accent,
                onApply: () async {
                  await LocaleController.instance.setLocale(pending);
                  if (mounted) setState(() => _pendingLocale = null);
                  // نصوص الإشعارات تُخبز وقت الجدولة: إعادة جدولة
                  // حتى تصل باللغة الجديدة لا القديمة.
                  RafiqNotificationsService.instance
                      .requestResyncFromSavedLocation();
                },
                onCancel: () => setState(() => _pendingLocale = null),
              ),
            ],
          ),
        );
      },
    );
  }
}
