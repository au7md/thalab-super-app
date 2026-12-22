part of 'pomodoro_screen.dart';

// جزء من نفس مكتبة pomodoro_screen.dart، فالدوال دي أعضاء في
// _PomodoroProScreenState، والنداءات على `setState`/`notifyListeners` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// صفوف الرقاقات الجاهزة وكارت التخصيص والتبديلات وصفوف الأرقام.
/// اتقصّت من pomodoro_screen.dart زي ما هي، بلا أي تغيير.

extension _PomodoroPresets on _PomodoroProScreenState {
  /// خلايا مدد كاملة العرض: المختارة مظللة بلونها الخافت وحدها،
  /// والمقفلة أثناء مرحلتها باهتة بوضوح بدل اختفائها. رقاقة
  /// «مخصصة» واحدة فقط في نهاية الصف — كانت داخل حلقة المدد
  /// فتكررت بعد كل مدة وضاقت الخلايا حتى انكسرت الكلمات.
  /// كل رقاقة تعرض كلمتها كاملة في سطر واحد (تصغير لائم لا قص).
  Widget _presetRow(
    BuildContext context,
    AppLocalizations l10n,
    List<int> presets,
    int selected,
    bool highlight,
    Color color,
    void Function(int)? onPick, {
    VoidCallback? onCustom,
  }) {
    final isCustom = highlight && !presets.contains(selected);
    Widget chip({
      required String label,
      required bool active,
      required bool enabled,
      required VoidCallback? onTap,
    }) {
      final dark = ThalabPalette.isDark(context);
      final reduceMotion = MediaQuery.of(context).disableAnimations;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(ThalabRadius.md),
              onTap: onTap == null
                  ? null
                  : () {
                      Haptics.selectionClick();
                      onTap();
                    },
              child: AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? color.withValues(alpha: dark ? 0.28 : 0.18)
                      : color.withValues(alpha: dark ? 0.10 : 0.06),
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                  border: Border.all(
                    color: active
                        ? color.withValues(alpha: dark ? 0.65 : 0.55)
                        : ThalabPalette.border(context),
                  ),
                ),
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontWeight: active
                            ? ThalabType.heavy
                            : ThalabType.semibold,
                        fontSize: ThalabType.bodyLg,
                        height: 1.35,
                        color: !enabled
                            ? ThalabPalette.muted(context)
                            : active
                            ? ThalabPalette.readable(context, color)
                            : ThalabPalette.text(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        for (var i = 0; i < presets.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          chip(
            label: l10n.focusMinutesShort('${presets[i]}'),
            active: highlight && selected == presets[i],
            enabled: onPick != null,
            onTap: onPick == null ? null : () => onPick(presets[i]),
          ),
        ],
        if (onCustom != null) ...[
          const SizedBox(width: 8),
          chip(
            label: isCustom
                ? l10n.focusMinutesShort('$selected')
                : l10n.focusCustomMinutes,
            active: isCustom,
            enabled: true,
            onTap: onCustom,
          ),
        ],
      ],
    );
  }

  /// تخصيص الجلسة كاملًا داخل تصميم الأركان: استراحة طويلة،
  /// جلسات الدورة، هدف جلسات الجولة، هدف اليوم، بدء تلقائي،
  /// صوت واهتزاز الانتهاء، شاشة مضيئة، وكتم إشعارات حقيقي.

  /// تخصيص الجلسة كاملًا داخل تصميم الأركان: استراحة طويلة،
  /// جلسات الدورة، هدف جلسات الجولة، هدف اليوم، بدء تلقائي،
  /// صوت واهتزاز الانتهاء، شاشة مضيئة، وكتم إشعارات حقيقي.
  Widget _customizeCard(BuildContext context, AppLocalizations l10n) {
    final dndGranted = _dndStatus.available && _dndStatus.granted;
    return _panel(
      context,
      accent: MoreCornerColors.focus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _groupLabel(context, l10n.focusGroupTimeCycle),
          const SizedBox(height: 14),
          _durationLabel(
            context,
            icon: Icons.weekend_rounded,
            accent: ThalabPalette.gold,
            text: l10n.focusLongBreak,
          ),
          const SizedBox(height: 10),
          _presetRow(
            context,
            l10n,
            _PomodoroProScreenState._longBreakPresets,
            _c.longBreakMin,
            true,
            ThalabPalette.gold,
            (!_c.isWork && _c.isLongBreak && _c.phaseStarted)
                ? null
                : _c.setLongBreak,
            onCustom: (!_c.isWork && _c.isLongBreak && _c.phaseStarted)
                ? null
                : () => _customMinutesDialog(
                    title: l10n.focusLongBreak,
                    current: _c.longBreakMin,
                    min: 1,
                    max: 120,
                    onPick: _c.setLongBreak,
                  ),
          ),
          const SizedBox(height: 18),
          _durationLabel(
            context,
            icon: Icons.repeat_rounded,
            accent: MoreCornerColors.focus,
            text: l10n.focusSessionsPerCycle,
          ),
          const SizedBox(height: 10),
          _numberRow(
            context,
            [2, 3, 4, 5, 6],
            _c.sessionsPerCycle,
            MoreCornerColors.focus,
            _c.setSessionsPerCycle,
          ),
          const SizedBox(height: 18),
          _durationLabel(
            context,
            icon: Icons.flag_rounded,
            accent: MoreCornerColors.focus,
            text: l10n.focusSessionGoal,
          ),
          const SizedBox(height: 10),
          _numberRow(
            context,
            [0, 2, 4, 6, 8],
            _c.sessionGoal,
            MoreCornerColors.focus,
            _c.setSessionGoal,
            zeroLabel: l10n.focusSessionGoalNone,
          ),
          const SizedBox(height: 18),
          _durationLabel(
            context,
            icon: Icons.today_rounded,
            accent: MoreCornerColors.focus,
            text: l10n.focusDailyGoalEdit,
          ),
          const SizedBox(height: 10),
          _presetRow(
            context,
            l10n,
            _PomodoroProScreenState._dailyGoalPresets,
            _hub.dailyFocusGoalMinutes,
            true,
            MoreCornerColors.focus,
            _setDailyGoal,
            onCustom: () => _customMinutesDialog(
              title: l10n.focusDailyGoalEdit,
              current: _hub.dailyFocusGoalMinutes,
              min: 15,
              max: 480,
              onPick: _setDailyGoal,
            ),
          ),
          const SizedBox(height: 20),
          _groupLabel(context, l10n.focusGroupAutoStart),
          const SizedBox(height: 6),
          _toggleRow(
            context,
            l10n.focusAutoStartBreak,
            _c.autoStartBreak,
            _c.setAutoStartBreak,
          ),
          _toggleRow(
            context,
            l10n.focusAutoStartWork,
            _c.autoStartWork,
            _c.setAutoStartWork,
          ),
          const SizedBox(height: 14),
          _groupLabel(context, l10n.focusGroupAlertsCalm),
          const SizedBox(height: 6),
          _toggleRow(
            context,
            l10n.focusFinishSound,
            _c.finishSound,
            _c.setFinishSound,
          ),
          _toggleRow(
            context,
            l10n.focusFinishVibration,
            _c.finishVibration,
            _c.setFinishVibration,
          ),
          _toggleRow(context, l10n.focusKeepAwake, _c.keepAwake, (v) {
            _c.setKeepAwake(v);
            _applyKeepAwake();
          }),
          _toggleRow(
            context,
            l10n.focusDndTitle,
            _c.dndEnabled,
            (v) async {
              await _c.setDndEnabled(v);
              await _refreshDndStatus();
            },
            subtitle: !_dndStatus.available
                ? l10n.focusDndUnavailable
                : _c.dndActiveNow
                ? l10n.focusDndActiveNow
                : l10n.focusDndNote,
          ),
          if (_dndStatus.available && !dndGranted)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () async {
                  await FocusDnd.openPolicySettings();
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: Text(
                  '${l10n.focusDndNeedsAccess} — '
                  '${l10n.focusDndOpenSettings}',
                ),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 16,
                color: ThalabPalette.muted(context),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  l10n.focusTimerNote,
                  style: TextStyle(
                    fontSize: ThalabType.captionLg,
                    color: ThalabPalette.muted(context),
                    height: ThalabType.captionLineHeight,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _groupLabel(BuildContext context, String text) {
    return Text(
      text,
      style: TextStyle(
        fontWeight: ThalabType.heavy,
        fontSize: ThalabType.bodyLg,
        color: ThalabPalette.readable(context, MoreCornerColors.focus),
        height: 1.35,
      ),
    );
  }

  Widget _toggleRow(
    BuildContext context,
    String title,
    bool value,
    void Function(bool) onChanged, {
    String? subtitle,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        title,
        style: TextStyle(
          fontSize: ThalabType.bodyLg,
          fontWeight: ThalabType.semibold,
          color: ThalabPalette.text(context),
          height: 1.4,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: TextStyle(
                fontSize: ThalabType.bodySm,
                color: ThalabPalette.muted(context),
                height: ThalabType.captionLineHeight,
              ),
            ),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _numberRow(
    BuildContext context,
    List<int> values,
    int selected,
    Color color,
    void Function(int) onPick, {
    String? zeroLabel,
  }) {
    final dark = ThalabPalette.isDark(context);
    return Row(
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              selected: selected == values[i],
              label: values[i] == 0 && zeroLabel != null
                  ? zeroLabel
                  : '${values[i]}',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                  onTap: () {
                    Haptics.selectionClick();
                    onPick(values[i]);
                  },
                  child: AnimatedContainer(
                    duration: MediaQuery.of(context).disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected == values[i]
                          ? color.withValues(alpha: dark ? 0.28 : 0.18)
                          : color.withValues(alpha: dark ? 0.10 : 0.06),
                      borderRadius: BorderRadius.circular(ThalabRadius.md),
                      border: Border.all(
                        color: selected == values[i]
                            ? color.withValues(alpha: dark ? 0.65 : 0.55)
                            : ThalabPalette.border(context),
                      ),
                    ),
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          values[i] == 0 && zeroLabel != null
                              ? zeroLabel
                              : '${values[i]}',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontWeight: selected == values[i]
                                ? ThalabType.heavy
                                : ThalabType.semibold,
                            fontSize: ThalabType.bodyLg,
                            height: 1.35,
                            color: selected == values[i]
                                ? ThalabPalette.readable(context, color)
                                : ThalabPalette.text(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
