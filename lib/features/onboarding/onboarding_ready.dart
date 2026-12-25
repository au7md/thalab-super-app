part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// خطوة الوصول: الثعلب يحتفل والأقسام الأربعة شرائح.
extension _OnboardingReady on _OnboardingScreenState {
  Widget _arrivalPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final chips = [
      l10n.onboardingFeatureRafiqTitle,
      l10n.onboardingFeatureGalleryTitle,
      l10n.onboardingFeatureAudioTitle,
      l10n.onboardingFeatureMoreTitle,
    ];
    return _scrollPage(
      Column(
        children: [
          const SizedBox(height: 36),
          _foxPose('assets/images/onboarding/fox_celebrate.webp', size: 200),
          const SizedBox(height: 22),
          Semantics(
            header: true,
            child: Text(
              l10n.onboardingTourArrivalTitle,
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
              l10n.onboardingTourArrivalSub,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: muted, height: 1.75),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final chip in chips)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC96F2E).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    chip,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFA85A20),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
