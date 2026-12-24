part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// الشريط العلوي والسفلي وعناصر النص المشتركة.
/// اتقصّ من onboarding_screen.dart زي ما هو، بلا أي تغيير.

extension _OnboardingChrome on _OnboardingScreenState {
  /// أعلى الشاشة: حلقة المفاتيح تمتلئ مع التقدم (أربعة مفاتيح
  /// لأربع خطوات إعداد)، وزر التخطي كبسولة — غائب في الأخيرة
  /// مع بقاء الارتفاع حتى لا يقفز التخطيط.
  Widget _topBar(Color muted) {
    final l10n = AppLocalizations.of(context);
    final keys = _page.clamp(0, 4);
    return SizedBox(
      height: 56,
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
                    for (var i = 0; i < 4; i++)
                      AnimatedContainer(
                        duration: ThalabMotion.effective(
                          context,
                          ThalabMotion.navItem,
                        ),
                        margin: const EdgeInsetsDirectional.only(end: 6),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < keys
                              ? ThalabTheme.foxOrange
                              : Colors.transparent,
                          border: Border.all(
                            color: i < keys
                                ? ThalabTheme.foxOrange
                                : muted.withValues(alpha: 0.45),
                            width: 1.6,
                          ),
                        ),
                        child: Icon(
                          Icons.key_rounded,
                          size: 17,
                          color: i < keys
                              ? ThalabTheme.onAccent
                              : muted.withValues(alpha: 0.55),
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

  /// شريط سفلي ثابت: رجوع 56×56 وزر أساسي بارتفاع 56 بمنطقة أمان.
  Widget _bottomBar() {
    final l10n = AppLocalizations.of(context);
    final isLast = _page == _OnboardingScreenState._pages - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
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
                    onPressed: () => _go(OnboardingState.previousPage(_page)),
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
                backgroundColor: ThalabTheme.foxOrange,
                foregroundColor: ThalabTheme.onAccent,
                minimumSize: const Size(48, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: _next,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      isLast ? l10n.onboardingStartNow : l10n.commonNext,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: ThalabType.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(String t) => Semantics(
    header: true,
    child: Text(
      t,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 26,
        fontWeight: ThalabType.heavy,
        height: 1.4,
      ),
    ),
  );

  Widget _keyLabel(String t) => Text(
    t,
    textAlign: TextAlign.center,
    style: TextStyle(
      color: ThalabTheme.foxOrange,
      fontWeight: ThalabType.bold,
      fontSize: 13,
    ),
  );

  Widget _sub(String t, Color muted) => Text(
    t,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: 14.5,
      color: muted,
      height: 1.7,
      fontWeight: FontWeight.w500,
    ),
  );

  Widget _scrollPage(Widget child) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
    child: child,
  );

  // 0) الافتتاحية: باب البيت يُفتح والثعلب الشفاف ووعود صادقة.
}
