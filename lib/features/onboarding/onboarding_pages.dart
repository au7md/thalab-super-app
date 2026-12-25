part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// خطوتا الترحيب والأقسام الأربعة في «جولة الثعلب».
extension _OnboardingPages on _OnboardingScreenState {
  Widget _welcomePage(Color muted) {
    final l10n = AppLocalizations.of(context);
    return _scrollPage(
      Column(
        children: [
          const SizedBox(height: 36),
          _foxPose('assets/images/onboarding/fox_wave.webp', size: 200),
          const SizedBox(height: 22),
          Semantics(
            header: true,
            child: Text(
              l10n.onboardingTourWelcomeTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: ThalabType.heavy,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              l10n.onboardingTourWelcomeSub,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: muted, height: 1.75),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionsPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final sections = [
      (
        Icons.menu_book_rounded,
        l10n.onboardingFeatureRafiqTitle,
        l10n.onboardingTourRafiqDesc,
      ),
      (
        Icons.photo_library_rounded,
        l10n.onboardingFeatureGalleryTitle,
        l10n.onboardingTourGalleryDesc,
      ),
      (
        Icons.headphones_rounded,
        l10n.onboardingFeatureAudioTitle,
        l10n.onboardingTourAudioDesc,
      ),
      (
        Icons.grid_view_rounded,
        l10n.onboardingFeatureMoreTitle,
        l10n.onboardingTourMoreDesc,
      ),
    ];
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _foxHead(
            'assets/images/onboarding/fox_point.webp',
            l10n.onboardingTourSectionsBubble,
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < sections.length; i++) ...[
            Row(
              textDirection: i.isOdd ? TextDirection.rtl : null,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dark
                        ? const Color(0xFF22304A).withValues(alpha: 0.85)
                        : Colors.white.withValues(alpha: 0.78),
                    border: Border.all(
                      color: const Color(0xFFB25F22).withValues(alpha: 0.65),
                      width: 1.6,
                    ),
                  ),
                  child: Icon(
                    sections[i].$1,
                    size: 20,
                    color: const Color(0xFFB25F22),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF22304A).withValues(alpha: 0.76)
                          : Colors.white.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF5A3C14)
                              .withValues(alpha: 0.10),
                          blurRadius: 17,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sections[i].$2,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: ThalabType.heavy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sections[i].$3,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 6),
          Text(
            l10n.onboardingTourSectionsHint,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: muted, height: 1.7),
          ),
        ],
      ),
    );
  }
}
