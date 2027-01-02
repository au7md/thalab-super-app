part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// الشريط العلوي (آثار أقدام الثعلب) والسفلي وعناصر الجولة
/// المشتركة: الثعلب بأشكاله وفقاعة كلامه.
extension _OnboardingChrome on _OnboardingScreenState {
  /// أعلى الشاشة: آثار أقدام تمتلئ مع التقدم، وزر التخطي كبسولة
  /// قبل خطوة الأذونات فقط (بعدها الإتمام إجباري كما كان).
  Widget _topBar(Color muted) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Flexible(
              child: Semantics(
                liveRegion: true,
                label: l10n.onboardingStepProgress(
                  _page + 1,
                  _OnboardingScreenState._pages,
                ),
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(
                      children: [
                        for (var i = 0; i < _OnboardingScreenState._pages; i++)
                          AnimatedOpacity(
                            duration: ThalabMotion.effective(
                              context,
                              ThalabMotion.navItem,
                            ),
                            opacity: i <= _page ? 1 : 0.28,
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(end: 5),
                              child: Icon(
                                Icons.pets_rounded,
                                size: 15,
                                color: ThalabTheme.foxOrange,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _languageModeCapsule(muted),
            const SizedBox(width: 8),
            if (_page < 3)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  textStyle: const TextStyle(
                    inherit: false,
                    fontWeight: ThalabType.semibold,
                  ),
                  backgroundColor: Theme.of(context).cardColor
                      .withValues(alpha: 0.7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: _skip,
                child: Text(
                  l10n.commonSkip,
                  style: TextStyle(
                    inherit: false,
                    color: muted,
                    fontWeight: ThalabType.semibold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// كبسولة اللغة والوضع فوق بجانب التخطي: التطبيق يفتح بلغة
  /// ووضع جهاز المستخدم، ومن هنا يبدّلهما فورًا إن حابب.
  Widget _languageModeCapsule(Color muted) {
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: const Color(0xFFC96F2E).withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            container: true,
            button: true,
            excludeSemantics: true,
            label: l10n.settingsLanguageTitle,
            onTap: () => LocaleController.instance.setLocale(
              arabic ? LocaleController.english : LocaleController.arabic,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => LocaleController.instance.setLocale(
                arabic ? LocaleController.english : LocaleController.arabic,
              ),
              child: SizedBox(
                width: 88,
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.language_rounded,
                        size: 16,
                        color: Color(0xFFC96F2E),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          arabic
                              ? l10n.settingsLanguageEnglish
                              : l10n.settingsLanguageArabic,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: muted,
                            fontSize: 12.5,
                            fontWeight: ThalabType.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 16,
            color: const Color(0xFFC96F2E).withValues(alpha: 0.4),
          ),
          Semantics(
            container: true,
            button: true,
            excludeSemantics: true,
            label: dark ? l10n.themeLight : l10n.themeDark,
            onTap: () => ThemeController.instance.setTheme(
              dark ? ThemeMode.light : ThemeMode.dark,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => ThemeController.instance.setTheme(
                dark ? ThemeMode.light : ThemeMode.dark,
              ),
              child: SizedBox(
                width: 88,
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        dark ? Icons.wb_sunny_rounded : Icons.nightlight_round,
                        size: 16,
                        color: Color(0xFFC96F2E),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            dark
                                ? l10n.moreHubThemeLightTooltip
                                : l10n.moreHubThemeDarkTooltip,
                            maxLines: 1,
                            style: TextStyle(
                              color: muted,
                              fontSize: 12.5,
                              fontWeight: ThalabType.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// شريط سفلي ثابت. في خطوة الأذونات «التالي» نفسه يفعّل
  /// الناقص واحدًا ورا التاني بالترتيب الآمن، بلا زر إتمام
  /// دفعة واحدة، ولا يتجاوز الإتمام.
  Widget _bottomBar() {
    final l10n = AppLocalizations.of(context);
    final labels = [
      l10n.onboardingTourStart,
      l10n.commonNext,
      l10n.commonNext,
      l10n.onboardingTourEnter,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: _page > 0
                    ? OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: () =>
                            _go(OnboardingState.previousPage(_page)),
                        child: Semantics(
                          label: l10n.commonBack,
                          child: const Icon(Icons.arrow_back_rounded),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFC96F2E),
                    // مقدمة داكنة: الأبيض فوق هذا البرتقالي
                    // 3.6:1 والحبر 4.9:1 (AA).
                    foregroundColor: ThalabPalette.ink,
                    minimumSize: const Size(48, 56),
                    textStyle: const TextStyle(
                      inherit: false,
                      fontWeight: ThalabType.bold,
                      fontSize: 16.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: _enablingAll ? null : _next,
                  child: Text(
                    labels[_page],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      inherit: false,
                      fontWeight: ThalabType.bold,
                      fontSize: 16.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// دائرة المفتاح المنقّطة: تنوّر وتتوهج عند التفعيل الحقيقي.
  Widget _keyBadge({required bool done, required IconData icon}) {
    return AnimatedContainer(
      duration: ThalabMotion.effective(context, ThalabMotion.navItem),
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: done
            ? const RadialGradient(
                colors: [Color(0xFFFFC773), Color(0xFFFFAC52)],
              )
            : null,
        border: Border.all(
          color: const Color(0xFFB25F22).withValues(alpha: 0.65),
          width: 1.6,
        ),
        boxShadow: done
            ? [
                BoxShadow(
                  color: const Color(0xFFFFB45A).withValues(alpha: 0.8),
                  blurRadius: 18,
                ),
              ]
            : null,
      ),
      child: Icon(
        icon,
        size: 23,
        color: done ? const Color(0xFF7C4413) : const Color(0xFFB25F22),
      ),
    );
  }

  /// الثعلب بشكل مختلف لكل خطوة، بحركة اهتزاز خفيفة تحترم
  /// تقليل الحركة. [jump] قفزة فرح عند تفعيل مفتاح.
  Widget _foxPose(String asset, {double size = 104, int jump = 0}) {
    final reduced = ThalabMotion.reduced(context);
    final img = Image.asset(
      asset,
      width: size,
      height: size * 1.02,
      fit: BoxFit.contain,
      cacheWidth: 420,
      excludeFromSemantics: true,
    );
    if (reduced) return img;
    return TweenAnimationBuilder<double>(
      key: ValueKey('fox-jump-$jump'),
      tween: Tween(begin: 0, end: 1),
      duration: jump == 0
          ? const Duration(milliseconds: 3200)
          : const Duration(milliseconds: 650),
      curve: Curves.easeInOut,
      builder: (context, t, child) {
        final bob = jump == 0
            ? -6 * (t < 0.5 ? t * 2 : (1 - t) * 2)
            : -16 * (t < 0.35 ? t / 0.35 : (1 - t) / 0.65);
        return Transform.translate(offset: Offset(0, bob), child: child);
      },
      child: img,
      onEnd: () {},
    );
  }

  /// رأس الخطوة: الثعلب وفقاعة كلامه.
  Widget _foxHead(String asset, String text, {int jump = 0}) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _foxPose(asset, size: 100, jump: jump),
        const SizedBox(width: 12),
        Expanded(
          child: AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            child: Container(
              key: ValueKey(text),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: dark
                    ? const Color(0xFF1E2842).withValues(alpha: 0.88)
                    : Colors.white.withValues(alpha: 0.85),
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(18),
                  topEnd: Radius.circular(18),
                  bottomEnd: Radius.circular(18),
                  bottomStart: Radius.circular(6),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF5A3C14).withValues(alpha: 0.12),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Text(
                text,
                style: const TextStyle(fontSize: 15.5, height: 1.65),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _scrollPage(Widget child) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
    child: child,
  );
}
