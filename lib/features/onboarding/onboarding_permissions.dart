part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// صفحة الأذونات وصفوفها.
/// اتقصّ من onboarding_screen.dart زي ما هو، بلا أي تغيير.

extension _OnboardingPermissions on _OnboardingScreenState {
  Widget _permissionsPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: _keyLabel(l10n.onboardingKeyPerms)),
          const SizedBox(height: 8),
          _title(l10n.onboardingPermissionsTitle),
          const SizedBox(height: 8),
          _sub(l10n.onboardingPermissionsSubtitle, muted),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
              borderRadius: ThalabRadius.xlAll,
              border: Border.all(
                color: ThalabTheme.foxOrange.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _allPermsDone
                      ? Icons.check_circle_rounded
                      : Icons.key_rounded,
                  color: ThalabTheme.foxOrange,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _allPermsDone
                        ? l10n.onboardingEnableAllDone
                        : l10n.onboardingPermsRequired,
                    style: const TextStyle(
                      fontWeight: ThalabType.semibold,
                      height: 1.5,
                    ),
                  ),
                ),
                if (_enablingAll)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _permRow(
            emoji: '🔔',
            title: l10n.onboardingPermNotificationsTitle,
            why: l10n.onboardingPermNotificationsWhy,
            granted: _notifOk,
            button: l10n.commonEnable,
            onTap: _askNotif,
          ),
          _permRow(
            emoji: '🔋',
            title: l10n.onboardingPermBatteryTitle,
            why: l10n.onboardingPermBatteryWhy,
            granted: _batteryOk,
            button: l10n.onboardingPermBatteryButton,
            onTap: _askBattery,
          ),
          if (_needsAutoStart)
            _permRow(
              emoji: '🚀',
              title: l10n.onboardingPermAutoStartTitle,
              why: l10n.onboardingPermAutoStartWhy,
              granted: _autoStartDone,
              button: l10n.onboardingPermAutoStartButton,
              onTap: _askAutoStart,
            ),
          _locationCard(muted),
          const SizedBox(height: 8),
          Text(
            l10n.onboardingMicNote,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 12, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _permRow({
    required String emoji,
    required String title,
    required String why,
    required bool granted,
    required String button,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final muted = thalabMuted(context);
    final l10n = AppLocalizations.of(context);
    const green = Color(0xFF5F6B52);
    return AnimatedContainer(
      duration: ThalabMotion.effective(context, ThalabMotion.navIndicator),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: ThalabRadius.xlAll,
        border: Border.all(
          color: granted
              ? green.withValues(alpha: 0.6)
              : theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Text(emoji, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  why,
                  style: TextStyle(color: muted, fontSize: 12, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: ThalabMotion.effective(
              context,
              ThalabMotion.navIndicator,
            ),
            child: granted
                ? Semantics(
                    key: const ValueKey('ok'),
                    label: l10n.onboardingPermActionLabel(
                      l10n.onboardingPermGranted,
                      title,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: green,
                      size: 28,
                    ),
                  )
                : Semantics(
                    key: const ValueKey('btn'),
                    label: l10n.onboardingPermActionLabel(button, title),
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: onTap,
                      child: Text(
                        button,
                        style: const TextStyle(fontWeight: ThalabType.semibold),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
