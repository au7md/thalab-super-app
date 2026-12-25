part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// خطوة الأذونات: مفاتيح تنوّر وبصمة ثعلب تختم، بلا كلمات
/// حالة — الحالة تُقرأ بصريًا، والثعلب يقفز ويتكلم بعد كل
/// مفتاح. كل مفتاح يطلب إذنه الحقيقي؛ الميكروفون اختياري
/// يُطلب وقت التسجيل فقط.
extension _OnboardingPermissions on _OnboardingScreenState {
  Widget _permissionsPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final bubble = _allPermsDone
        ? l10n.onboardingTourBubbleAllReady
        : (_permBubble ?? l10n.onboardingTourPermsBubble);
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _foxHead(
            'assets/images/onboarding/fox_key.webp',
            bubble,
            jump: _foxJump,
          ),
          const SizedBox(height: 18),
          _permKey(
            icon: Icons.notifications_rounded,
            title: l10n.onboardingPermNotificationsTitle,
            why: l10n.onboardingPermNotificationsWhy,
            done: _notifOk,
            onTap: () => _tapPerm(
              done: _notifOk,
              action: _askNotif,
              isDone: () => _notifOk,
              bubble: l10n.onboardingTourBubbleNotif,
            ),
          ),
          _permKey(
            icon: Icons.location_on_rounded,
            title: l10n.onboardingPermLocationTitle,
            why: _locationAppliedForChosen
                ? _appliedLocationLabel
                : l10n.onboardingPermLocationWhy,
            done:
                _locationAppliedForChosen &&
                (_locMethod == _LocationMethod.manual || _locationOk),
            onTap: _openLocationSheet,
          ),
          _permKey(
            icon: Icons.battery_charging_full_rounded,
            title: l10n.onboardingPermBatteryTitle,
            why: l10n.onboardingPermBatteryWhy,
            done: _batteryOk,
            onTap: () => _tapPerm(
              done: _batteryOk,
              action: _askBattery,
              isDone: () => _batteryOk,
              bubble: l10n.onboardingTourBubbleBattery,
            ),
          ),
          if (_needsAutoStart)
            _permKey(
              icon: Icons.rocket_launch_rounded,
              title: l10n.onboardingPermAutoStartTitle,
              why: l10n.onboardingPermAutoStartWhy,
              done: _autoStartDone,
              optional: true,
              onTap: () => _tapPerm(
                done: _autoStartDone,
                action: _askAutoStart,
                isDone: () => _autoStartDone,
                bubble: l10n.onboardingTourBubbleAutoStart,
              ),
            ),
          _permKey(
            icon: Icons.mic_rounded,
            title: l10n.onboardingTourMicTitle,
            why: l10n.onboardingTourMicWhy,
            done: _micAck,
            optional: true,
            onTap: () {
              setState(() {
                _micAck = !_micAck;
                _foxJump++;
                _permBubble = _micAck
                    ? l10n.onboardingTourBubbleMic
                    : l10n.onboardingTourBubbleLater;
              });
            },
          ),
          const SizedBox(height: 6),
          Text(
            l10n.onboardingTourPermsNote,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: muted, height: 1.7),
          ),
        ],
      ),
    );
  }

  /// مفتاح إذن واحد: دائرة منقّطة فيها المفتاح وشارة الإذن،
  /// تنوّر وتتوهج بشرارات عند التفعيل، وبصمة الثعلب تختم.
  Widget _permKey({
    required IconData icon,
    required String title,
    required String why,
    required bool done,
    required VoidCallback onTap,
    bool optional = false,
  }) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final muted = thalabMuted(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PressableScale(
        onTap: _enablingAll ? null : onTap,
        semanticLabel: title,
        selected: done,
        child: AnimatedContainer(
          duration: ThalabMotion.effective(context, ThalabMotion.navItem),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          decoration: BoxDecoration(
            color: dark
                ? const Color(0xFF22304A)
                      .withValues(alpha: optional ? 0.5 : 0.76)
                : Colors.white.withValues(alpha: optional ? 0.48 : 0.72),
            borderRadius: BorderRadius.circular(17),
            border: optional
                ? Border.all(
                    color: const Color(0xFFB25F22).withValues(alpha: 0.45),
                    width: 1.4,
                  )
                : null,
            boxShadow: done
                ? [
                    BoxShadow(
                      color: const Color(0xFFFFAA50).withValues(alpha: 0.28),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _keyBadge(done: done, icon: Icons.key_rounded),
                  PositionedDirectional(
                    bottom: -5,
                    end: -5,
                    child: Container(
                      width: 21,
                      height: 21,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dark
                            ? const Color(0xFF26365A)
                            : const Color(0xFFFFF8EC),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF5A3C14)
                                .withValues(alpha: 0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        icon,
                        size: 12,
                        color: const Color(0xFFB25F22),
                      ),
                    ),
                  ),
                  if (done)
                    const PositionedDirectional(
                      top: -8,
                      start: 0,
                      child: ExcludeSemantics(
                        child: Text(
                          '✦',
                          style: TextStyle(
                            color: Color(0xFFF5A83D),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: ThalabType.heavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      why,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: muted,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedScale(
                scale: done ? 1.15 : 0.85,
                duration: ThalabMotion.effective(context, ThalabMotion.navItem),
                curve: Curves.elasticOut,
                child: Transform.rotate(
                  angle: -0.24,
                  child: Icon(
                    Icons.pets_rounded,
                    size: 26,
                    color: const Color(0xFFC96F2E)
                        .withValues(alpha: done ? 1 : 0.16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// دوسة مفتاح: تطلب الإذن الحقيقي، والثعلب يقفز ويتكلم
  /// بالنتيجة الفعلية لا بوعد.
  Future<void> _tapPerm({
    required bool done,
    required Future<void> Function() action,
    required bool Function() isDone,
    required String bubble,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (!done) await action();
    await _refreshPerms();
    if (!mounted) return;
    setState(() {
      _foxJump++;
      _permBubble = isDone() ? bubble : l10n.onboardingTourBubbleLater;
    });
  }

  /// تبويب «فعّلهم كلهم مرة واحدة»: نفس الدفعة الآمنة، وبعدها
  /// الثعلب يحتفل إن اكتملت فعلًا أو يطمئن إن بقي شيء.
  Future<void> _enableAllWithBubble() async {
    final l10n = AppLocalizations.of(context);
    await _enableAll();
    if (!mounted) return;
    setState(() {
      _foxJump++;
      _permBubble = _allPermsDone
          ? l10n.onboardingTourBubbleAllReady
          : l10n.onboardingTourBubbleLater;
    });
  }

  /// مفتاح الموقع يفتح ورقة اختيار الطريقة والمدينة نفسها.
  Future<void> _openLocationSheet() async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SingleChildScrollView(
            child: _locationCard(
              thalabMuted(context),
              onChanged: () => setSheetState(() {}),
            ),
          ),
        ),
      ),
    );
    await _refreshPerms();
    if (!mounted) return;
    setState(() {
      _foxJump++;
      _permBubble = _locationAppliedForChosen
          ? l10n.onboardingTourBubbleLocation
          : l10n.onboardingTourBubbleLater;
    });
  }
}
