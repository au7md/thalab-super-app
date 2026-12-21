part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// كارت الباب وصفحة «عن التطبيق» وكروت الاختيار والثيم.
/// اتقصّ من onboarding_screen.dart زي ما هو، بلا أي تغيير.

extension _OnboardingAbout on _OnboardingScreenState {
  Widget _doorCard(
    int i,
    (String, String, String, String, Color) door,
    Color muted,
  ) {
    final selected = _door == i;
    return PressableScale(
      onTap: () => setState(() => _door = i),
      semanticLabel: door.$2,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        padding: const EdgeInsets.fromLTRB(12, 22, 12, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [door.$5, door.$5.withValues(alpha: 0.82)],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(72)),
          border: Border.all(
            color: selected ? Colors.white : Colors.transparent,
            width: 2.4,
          ),
        ),
        // تمرير داخلي: مع تكبير النص يتمدد المحتوى بدل فيض الباب.
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Text(door.$1, style: const TextStyle(fontSize: 34)),
              ),
              const SizedBox(height: 10),
              Text(
                door.$2,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: ThalabType.heavy,
                  fontSize: 19,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                door.$3,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 2) الاسم واللغة والمظهر — كل اختيار ينعكس فعليًا فورًا.

  Widget _aboutPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: _keyLabel(l10n.onboardingKeyName)),
          const SizedBox(height: 8),
          Center(child: _title(l10n.onboardingAboutTitle)),
          const SizedBox(height: 8),
          _sub(l10n.onboardingAboutSubtitle, muted),
          const SizedBox(height: 22),
          Text(
            l10n.onboardingNameQuestion,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: l10n.onboardingNameQuestion,
            child: TextField(
              controller: _name,
              onChanged: (_) => setState(() => _nameTouched = true),
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                hintText: l10n.onboardingNameHint,
                filled: true,
                fillColor: theme.cardColor,
                prefixIcon: Icon(
                  Icons.person_rounded,
                  color: ThalabTheme.foxOrange,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: ThalabRadius.lgAll,
                  borderSide: BorderSide(
                    color: ThalabTheme.foxOrange,
                    width: 1.6,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.onboardingLanguageQuestion,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<Locale>(
            valueListenable: LocaleController.instance.locale,
            builder: (_, current, __) => Row(
              children: [
                Expanded(
                  child: _choiceCard(
                    l10n.settingsLanguageArabic,
                    current.languageCode != 'en',
                    () => LocaleController.instance.setLocale(
                      LocaleController.arabic,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _choiceCard(
                    l10n.settingsLanguageEnglish,
                    current.languageCode == 'en',
                    () => LocaleController.instance.setLocale(
                      LocaleController.english,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.onboardingAppearance,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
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
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.onboardingChoicesNote,
            style: TextStyle(color: muted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _choiceCard(String label, bool selected, VoidCallback onTap) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        constraints: const BoxConstraints(minHeight: 52),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withValues(alpha: 0.16)
              : theme.cardColor,
          borderRadius: ThalabRadius.lgAll,
          border: Border.all(
            color: selected
                ? ThalabTheme.foxOrange
                : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: ThalabType.bold,
            color: selected ? ThalabTheme.foxOrange : null,
          ),
        ),
      ),
    );
  }

  Widget _themeCard(
    String label,
    bool dark,
    bool selected,
    VoidCallback onTap,
  ) {
    final bg = dark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground;
    final card = dark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;
    final line = dark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: ThalabRadius.xlAll,
          border: Border.all(
            color: selected ? ThalabTheme.foxOrange : line,
            width: selected ? 2.2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 44,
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
                      color: ThalabTheme.foxOrange,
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
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: ThalabType.bold,
                fontSize: 13,
                color: dark
                    ? ThalabTheme.darkTextPrimary
                    : ThalabTheme.darkSlate,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 3) الأذونات الإجبارية بلا دفعة واحدة، وموقع يدوي/فعلي ظاهر.
}
