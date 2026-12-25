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
            Semantics(
              liveRegion: true,
              label: l10n.onboardingStepProgress(
                _page + 1,
                _OnboardingScreenState._pages,
              ),
              child: ExcludeSemantics(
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
            const Spacer(),
            if (_page < 3)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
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

  /// شريط سفلي ثابت. في خطوة الأذونات يعلو زر الدخول تبويب
  /// جميل «فعّلهم كلهم مرة واحدة» بأمر أحمد: يفعّل الناقص
  /// بطلبات النظام بالترتيب الآمن نفسه، ولا يتجاوز الإتمام.
  Widget _bottomBar() {
    final l10n = AppLocalizations.of(context);
    final labels = [
      l10n.onboardingTourStart,
      l10n.commonNext,
      l10n.commonNext,
      l10n.onboardingTourEnter,
      l10n.onboardingTourEnterApp,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_page == 3) ...[_enableAllTab(), const SizedBox(height: 10)],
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
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: _enablingAll ? null : _next,
                  child: Text(
                    labels[_page],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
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

  /// تبويب تفعيل الأذونات مرة واحدة فوق زر «يلا ندخل»:
  /// مفاتيح صغيرة وبصمة ثعلب، وحالته تعكس الاكتمال الحقيقي.
  Widget _enableAllTab() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final done = _allPermsDone;
    return PressableScale(
      onTap: _enablingAll || done ? null : _enableAllWithBubble,
      semanticLabel: l10n.onboardingTourEnableAll,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: done
              ? const Color(0xFFFFC773).withValues(alpha: 0.35)
              : theme.cardColor.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFC96F2E).withValues(alpha: done ? 0.9 : 0.55),
            width: 1.6,
          ),
        ),
        child: Row(
          children: [
            _keyBadge(done: done, icon: Icons.key_rounded),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    done
                        ? l10n.onboardingTourBubbleAllReady
                        : l10n.onboardingTourEnableAll,
                    style: const TextStyle(
                      fontWeight: ThalabType.heavy,
                      fontSize: 15.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.onboardingTourEnableAllSub,
                    style: TextStyle(
                      color: thalabMuted(context),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            if (_enablingAll)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              )
            else
              Icon(
                Icons.pets_rounded,
                size: 24,
                color: const Color(0xFFC96F2E)
                    .withValues(alpha: done ? 1 : 0.35),
              ),
          ],
        ),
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
