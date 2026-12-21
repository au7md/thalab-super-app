part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// صفحة الجهوزية وصفوف الملخص.
/// اتقصّ من onboarding_screen.dart زي ما هو، بلا أي تغيير.

extension _OnboardingReady on _OnboardingScreenState {
  Widget _readyPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = _name.text.trim().isEmpty
        ? l10n.onboardingReadyDefaultName
        : _name.text.trim();
    final perms = <bool>[
      _notifOk,
      _batteryOk,
      _locationApplied,
      if (_needsAutoStart) _autoStartDone,
    ];
    final done = perms.where((e) => e).length;
    final isEnglish =
        LocaleController.instance.locale.value.languageCode == 'en';
    final mode = ThemeController.instance.mode.value;
    final appearance = switch (mode) {
      ThemeMode.light => l10n.themeLight,
      ThemeMode.dark => l10n.themeDark,
      ThemeMode.system => l10n.themeSystem,
    };
    return _scrollPage(
      Column(
        children: [
          const FoxMascot(size: 128, mood: FoxMood.happy),
          const SizedBox(height: 16),
          _keyLabel(l10n.onboardingKeyReady),
          const SizedBox(height: 8),
          _title(l10n.onboardingReadyTitle(name)),
          const SizedBox(height: 8),
          _sub(l10n.onboardingReadySummary, muted),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              children: [
                _summaryRow(
                  Icons.key_rounded,
                  l10n.onboardingSummaryName,
                  _name.text.trim().isEmpty
                      ? l10n.onboardingSummaryNotSet
                      : _name.text.trim(),
                  muted,
                ),
                _summaryRow(
                  Icons.key_rounded,
                  l10n.onboardingSummaryLanguageAppearance,
                  '${isEnglish ? l10n.settingsLanguageEnglish : l10n.settingsLanguageArabic} · $appearance',
                  muted,
                ),
                _summaryRow(
                  Icons.key_rounded,
                  l10n.onboardingSummaryPerms,
                  l10n.onboardingPermsCount(done, perms.length),
                  muted,
                ),
                _summaryRow(
                  Icons.key_rounded,
                  l10n.onboardingSummaryLocation,
                  _locationApplied
                      ? '${_appliedMethod == _LocationMethod.gps ? l10n.onboardingLocationGps : l10n.onboardingLocationManual} · $_appliedLocationLabel'
                      : l10n.onboardingSummaryNotSet,
                  muted,
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2E211A), Color(0xFF4A2E1B)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.onboardingGreetingPreview(name),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: ThalabType.heavy,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.onboardingGreetingSub,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const FoxMascot(
                  size: 56,
                  mood: FoxMood.happy,
                  showBadge: false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    IconData icon,
    String label,
    String value,
    Color muted, {
    bool last = false,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(
                  color: theme.dividerColor.withValues(alpha: 0.45),
                ),
              ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: ThalabTheme.foxOrange),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: ThalabType.semibold),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
