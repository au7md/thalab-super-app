part of 'pomodoro_screen.dart';

// جزء من نفس مكتبة pomodoro_screen.dart، فالدوال دي أعضاء في
// _PomodoroProScreenState، والنداءات على `setState`/`notifyListeners` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// بطل المؤقت (الحلقة والنبض) وأزرار التحكم.
/// اتقصّ من pomodoro_screen.dart زي ما هو، بلا أي تغيير.

extension _PomodoroHero on _PomodoroProScreenState {
  /// بطل المؤقت: كارت مخصص بلون المرحلة وحلقة تقدم ووقت كبير
  /// ونقاط دورة الجلسات الأربع، بلا عناصر زائدة حوله.
  Widget _timerHero(
    BuildContext context,
    AppLocalizations l10n,
    Color active,
    String phaseLabel,
  ) {
    final readable = ThalabPalette.readable(context, active);
    final dark = ThalabPalette.isDark(context);
    return AnimatedContainer(
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      decoration: moreCornerCardDecoration(
        context,
        accent: active,
        emphasized: true,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Center(
        child: Semantics(
          container: true,
          label: l10n.focusTimerSemantics(phaseLabel, _mmss(_c.secondsLeft)),
          child: ExcludeSemantics(
            child: SizedBox(
              width: 238,
              height: 238,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 226,
                    height: 226,
                    child: CircularProgressIndicator(
                      value: _c.progress,
                      strokeWidth: 12,
                      strokeCap: StrokeCap.round,
                      backgroundColor: ThalabPalette.border(context),
                      color: active,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: active.withValues(alpha: dark ? 0.26 : 0.16),
                          borderRadius: BorderRadius.circular(
                            ThalabRadius.pill,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _c.isWork
                                  ? Icons.center_focus_strong_rounded
                                  : Icons.self_improvement_rounded,
                              size: 15,
                              color: readable,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              phaseLabel,
                              style: TextStyle(
                                color: readable,
                                fontWeight: ThalabType.heavy,
                                fontSize: ThalabType.body,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _mmss(_c.secondsLeft),
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: ThalabType.heavy,
                          color: ThalabPalette.text(context),
                          height: 1.1,
                        ),
                      ),
                      if (_c.sessionsThisRun > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          l10n.focusSessionsThisRun('${_c.sessionsThisRun}'),
                          style: TextStyle(
                            fontSize: ThalabType.captionLg,
                            color: ThalabPalette.muted(context),
                            fontWeight: ThalabType.semibold,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < _c.sessionsPerCycle; i++)
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 3.5,
                              ),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < _c.cycleFilled
                                    ? active
                                    : ThalabPalette.border(context),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.focusElapsedOfTotal(
                          _mmss(_c.elapsedSeconds),
                          _mmss(_c.totalSeconds),
                        ),
                        style: TextStyle(
                          fontSize: ThalabType.captionLg,
                          color: ThalabPalette.muted(context),
                          fontWeight: ThalabType.semibold,
                        ),
                      ),
                      if (_c.endsAt != null && _c.running)
                        Text(
                          l10n.focusEndsAt(
                            '${_c.endsAt!.hour.toString().padLeft(2, '0')}:'
                            '${_c.endsAt!.minute.toString().padLeft(2, '0')}',
                          ),
                          style: TextStyle(
                            fontSize: ThalabType.captionLg,
                            color: ThalabPalette.muted(context),
                            fontWeight: ThalabType.semibold,
                          ),
                        ),
                      if (_c.sessionGoal > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          _c.sessionGoalReached
                              ? l10n.focusSessionGoalReached
                              : l10n.focusSessionGoalProgress(
                                  '${_c.sessionsThisRun}',
                                  '${_c.sessionGoal}',
                                ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: ThalabType.captionLg,
                            fontWeight: ThalabType.heavy,
                            color: readable,
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        l10n.focusCycleProgress(
                          '${_c.cycleFilled}',
                          '${_c.sessionsPerCycle}',
                        ),
                        style: TextStyle(
                          fontSize: ThalabType.captionLg,
                          color: ThalabPalette.muted(context),
                          fontWeight: ThalabType.semibold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(BuildContext context, AppLocalizations l10n, Color active) {
    final readable = ThalabPalette.readable(context, active);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: active,
                  foregroundColor: ThalabPalette.ink,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.lg),
                  ),
                  textStyle: const TextStyle(
                    fontWeight: ThalabType.heavy,
                    fontSize: 16,
                  ),
                ),
                onPressed: _c.toggle,
                icon: Icon(
                  _c.running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 24,
                ),
                label: Text(
                  _c.running
                      ? l10n.focusPause
                      : (_c.started ? l10n.focusResume : l10n.focusStart),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: readable,
                side: BorderSide(color: active.withValues(alpha: 0.55)),
                padding: const EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.lg),
                ),
                textStyle: const TextStyle(fontWeight: ThalabType.heavy),
              ),
              onPressed: _c.reset,
              icon: const Icon(Icons.refresh_rounded, size: 19),
              label: Text(l10n.focusReset),
            ),
          ],
        ),
        if (_c.started || _c.running) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ThalabPalette.readable(
                  context,
                  ThalabPalette.accentReadable(context),
                ),
                backgroundColor: ThalabPalette.accentReadable(context)
                    .withValues(
                      alpha: ThalabPalette.isDark(context) ? 0.14 : 0.07,
                    ),
                side: BorderSide(
                  color: ThalabPalette.accentReadable(context)
                      .withValues(alpha: 0.45),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.lg),
                ),
                textStyle: const TextStyle(fontWeight: ThalabType.heavy),
              ),
              onPressed: _c.finishEarly,
              icon: const Icon(Icons.skip_next_rounded, size: 19),
              label: Text(
                _c.isWork ? l10n.focusFinishEarly : l10n.focusSkipBreak,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
