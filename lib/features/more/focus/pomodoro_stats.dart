part of 'pomodoro_screen.dart';

// جزء من نفس مكتبة pomodoro_screen.dart، فالدوال دي أعضاء في
// _PomodoroProScreenState، والنداءات على `setState`/`notifyListeners` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// كارت الإحصاءات وبلاطاتها واللوح الخلفي.
/// اتقصّت من pomodoro_screen.dart زي ما هي، بلا أي تغيير.

extension _PomodoroStats on _PomodoroProScreenState {
  Widget _statsCard(BuildContext context, AppLocalizations l10n) {
    final days = _hub.focusLast7Days();
    final hasHistory = _hub.focusHistory.isNotEmpty;
    final maxMinutes = days.fold<int>(
      _hub.dailyFocusGoalMinutes,
      (m, e) => e.value.minutes > m ? e.value.minutes : m,
    );
    return _panel(
      context,
      accent: MoreCornerColors.focus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.insights_rounded,
                accent: MoreCornerColors.focus,
                size: 42,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  l10n.focusStatsTitle,
                  style: TextStyle(
                    fontWeight: ThalabType.heavy,
                    fontSize: ThalabType.title,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statTile(
                context,
                icon: Icons.event_available_rounded,
                accent: MoreCornerColors.focus,
                label: l10n.focusStatTodaySessions,
                value: '${_hub.focusSessionsToday}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.calendar_view_week_rounded,
                accent: ThalabPalette.gold,
                label: l10n.focusStatWeek,
                value: '${_hub.focusWeekMinutes}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.local_fire_department_rounded,
                accent: ThalabPalette.ember,
                label: l10n.focusStatStreak,
                value: '${_hub.focusStreakDays}',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statTile(
                context,
                icon: Icons.functions_rounded,
                accent: ThalabPalette.clay,
                label: l10n.focusStatTotal,
                value: '${_hub.pomodoroCount} / ${_hub.totalFocusMinutes}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.emoji_events_rounded,
                accent: ThalabPalette.gold,
                label: l10n.focusStatBestDay,
                value: '${_hub.focusBestDayMinutesValue}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.timeline_rounded,
                accent: ThalabPalette.peach,
                label: l10n.focusStatLongestStreak,
                value: '${_hub.focusLongestStreakDays}',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statTile(
                context,
                icon: Icons.calendar_month_rounded,
                accent: MoreCornerColors.focus,
                label: l10n.focusStatMonth,
                value:
                    '${focusMinutesLastDays(_hub.focusHistory, DateTime.now(), 30)}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.timer_outlined,
                accent: ThalabPalette.gold,
                label: l10n.focusStatAvgSession,
                value:
                    focusAverageSessionMinutes(
                          _hub.totalFocusMinutes,
                          _hub.pomodoroCount,
                        ) ==
                        null
                    ? '—'
                    : focusAverageSessionMinutes(
                        _hub.totalFocusMinutes,
                        _hub.pomodoroCount,
                      )!.toStringAsFixed(0),
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.insights_rounded,
                accent: ThalabPalette.clay,
                label: l10n.focusStatAvgActiveDay,
                value:
                    focusAveragePerActiveDayLastDays(
                          _hub.focusHistory,
                          DateTime.now(),
                          30,
                        ) ==
                        null
                    ? '—'
                    : focusAveragePerActiveDayLastDays(
                        _hub.focusHistory,
                        DateTime.now(),
                        30,
                      )!.toStringAsFixed(0),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statTile(
                context,
                icon: Icons.emoji_events_outlined,
                accent: ThalabPalette.ember,
                label: l10n.focusStatGoalDays,
                value:
                    '${focusGoalHitDaysLastDays(_hub.focusHistory, DateTime.now(), 7, _hub.dailyFocusGoalMinutes)}',
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    () {
                      final delta = focusWeekDeltaMinutes(
                        _hub.focusHistory,
                        DateTime.now(),
                      );
                      if (delta > 0) {
                        return l10n.focusStatWeekDeltaUp('$delta');
                      }
                      if (delta < 0) {
                        return l10n.focusStatWeekDeltaDown('${-delta}');
                      }
                      return l10n.focusStatWeekDeltaSame;
                    }(),
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.muted(context),
                      height: ThalabType.captionLineHeight,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            l10n.focusLast7Days,
            style: TextStyle(
              fontWeight: ThalabType.bold,
              fontSize: ThalabType.bodyLg,
              color: ThalabPalette.text(context),
            ),
          ),
          const SizedBox(height: 12),
          if (!hasHistory)
            Text(
              l10n.focusNoHistory,
              style: TextStyle(
                fontSize: ThalabType.body,
                color: ThalabPalette.muted(context),
                height: ThalabType.captionLineHeight,
              ),
            )
          else ...[
            SizedBox(
              height: 100,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < days.length; i++)
                    Expanded(
                      child: Semantics(
                        label: l10n.focusDayBarSemantics(
                          _weekday(l10n, days[i].key.weekday),
                          '${days[i].value.minutes}',
                        ),
                        child: ExcludeSemantics(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (days[i].value.minutes > 0)
                                Text(
                                  '${days[i].value.minutes}',
                                  style: TextStyle(
                                    fontSize: ThalabType.caption,
                                    fontWeight: ThalabType.heavy,
                                    color: i == days.length - 1
                                        ? ThalabPalette.readable(
                                            context,
                                            ThalabPalette.gold,
                                          )
                                        : ThalabPalette.muted(context),
                                  ),
                                ),
                              const SizedBox(height: 4),
                              AnimatedContainer(
                                duration: ThalabMotion.effective(
                                  context,
                                  ThalabMotion.entrance,
                                ),
                                curve: ThalabMotion.enter,
                                width: 20,
                                height: maxMinutes <= 0
                                    ? 4
                                    : 4 +
                                          54 *
                                              (days[i].value.minutes /
                                                  maxMinutes),
                                decoration: BoxDecoration(
                                  color: i == days.length - 1
                                      ? ThalabPalette.gold
                                      : MoreCornerColors.focus.withValues(
                                          alpha: 0.45,
                                        ),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _weekday(l10n, days[i].key.weekday),
                                  style: TextStyle(
                                    fontSize: ThalabType.caption,
                                    fontWeight: i == days.length - 1
                                        ? ThalabType.heavy
                                        : ThalabType.medium,
                                    color: ThalabPalette.muted(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.focusHistoryNote,
              style: TextStyle(
                fontSize: ThalabType.captionLg,
                color: ThalabPalette.muted(context),
                height: ThalabType.captionLineHeight,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// بلاطة إحصاء صغيرة مخصصة اللون داخل كارت الإحصاء.

  /// بلاطة إحصاء صغيرة مخصصة اللون داخل كارت الإحصاء.
  Widget _statTile(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String label,
    required String value,
  }) {
    final dark = ThalabPalette.isDark(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: dark ? 0.16 : 0.09),
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 17,
              color: ThalabPalette.readable(context, accent),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: ThalabType.heavy,
                color: ThalabPalette.text(context),
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: ThalabType.captionLg,
                color: ThalabPalette.muted(context),
                fontWeight: ThalabType.medium,
                height: ThalabType.captionLineHeight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panel(
    BuildContext context, {
    required Color accent,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  }) {
    return Container(
      decoration: moreCornerCardDecoration(context, accent: accent),
      padding: padding,
      child: child,
    );
  }
}
