part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// صفحة الترحيب وصفحة الأبواب.
/// اتقصّ من onboarding_screen.dart زي ما هو، بلا أي تغيير.

extension _OnboardingPages on _OnboardingScreenState {
  Widget _welcomePage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final reduced = ThalabMotion.reduced(context);
    return _scrollPage(
      Column(
        children: [
          const SizedBox(height: 8),
          // باب مقوس يُفتح بهدوء ليظهر الثعلب الشفاف خلفه؛ مع
          // تقليل الحركة يظهر مفتوحًا مباشرة بلا انتظار.
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduced ? 1 : 0, end: 1),
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 900),
            curve: ThalabMotion.enter,
            builder: (context, t, _) => SizedBox(
              width: 190,
              height: 240,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: 190,
                    height: 240,
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(95),
                      ),
                      border: Border.all(
                        color: ThalabTheme.foxOrange.withValues(alpha: 0.45),
                        width: 2,
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - t)),
                      child: const Padding(
                        padding: EdgeInsets.only(bottom: 18),
                        child: FoxMascot(
                          size: 150,
                          mood: FoxMood.happy,
                          showBadge: false,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FadeSlideIn(
            delay: const Duration(milliseconds: 150),
            child: _title(l10n.onboardingWelcomeTitle),
          ),
          const SizedBox(height: 10),
          FadeSlideIn(
            delay: const Duration(milliseconds: 300),
            child: _sub(l10n.onboardingWelcomeSubtitle, muted),
          ),
          const SizedBox(height: 20),
          FadeSlideIn(
            delay: const Duration(milliseconds: 450),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _promiseChip(
                  Icons.person_off_rounded,
                  l10n.onboardingPromiseNoAccount,
                ),
                _promiseChip(
                  Icons.cloud_off_rounded,
                  l10n.onboardingPromiseOffline,
                ),
                _promiseChip(
                  Icons.phone_android_rounded,
                  l10n.onboardingPromiseDataOnDevice,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _promiseChip(IconData icon, String label) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: ThalabTheme.foxOrange),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              fontWeight: ThalabType.semibold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // 1) جولة الأبواب الأربعة بمحتواها النهائي فقط.

  Widget _doorsPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final doors = [
      (
        '🕌',
        l10n.onboardingFeatureRafiqTitle,
        l10n.onboardingFeatureRafiqDesc,
        l10n.onboardingDoorRafiqDetail,
        const Color(0xFF6D4C9F),
      ),
      (
        '📸',
        l10n.onboardingFeatureGalleryTitle,
        l10n.onboardingFeatureGalleryDesc,
        l10n.onboardingDoorGalleryDetail,
        const Color(0xFF1F8A9E),
      ),
      (
        '🎧',
        l10n.onboardingFeatureAudioTitle,
        l10n.onboardingFeatureAudioDesc,
        l10n.onboardingDoorAudioDetail,
        const Color(0xFFE86A17),
      ),
      (
        '🧰',
        l10n.onboardingFeatureMoreTitle,
        l10n.onboardingFeatureMoreDesc,
        l10n.onboardingDoorMoreDetail,
        const Color(0xFF6FA544),
      ),
    ];
    final theme = Theme.of(context);
    return _scrollPage(
      Column(
        children: [
          _keyLabel(l10n.onboardingKeyDoors),
          const SizedBox(height: 8),
          _title(l10n.onboardingFeaturesTitle),
          const SizedBox(height: 6),
          _sub(l10n.onboardingDoorsSubtitle, muted),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.92,
            children: [
              for (var i = 0; i < doors.length; i++)
                _doorCard(i, doors[i], muted),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            child: Container(
              key: ValueKey(_door),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.dividerColor.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                doors[_door].$4,
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, height: 1.65, fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
