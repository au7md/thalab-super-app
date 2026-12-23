part of 'pomodoro_screen.dart';

// جزء من نفس مكتبة pomodoro_screen.dart، فالدوال دي أعضاء في
// _PomodoroProScreenState، والنداءات على `setState`/`notifyListeners` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// كارت هدف اليوم والمادة وكارت المدد.
/// اتقصّت من pomodoro_screen.dart زي ما هي، بلا أي تغيير.

extension _PomodoroCards on _PomodoroProScreenState {
  Widget _todayGoalCard(BuildContext context, AppLocalizations l10n) {
    final goal = _hub.dailyFocusGoalMinutes;
    final today = _hub.focusTodayMinutes;
    final accent = MoreCornerColors.focus;
    final readable = ThalabPalette.readable(context, accent);
    final dark = ThalabPalette.isDark(context);
    return _panel(
      context,
      accent: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MoreCornerIcon(
                icon: Icons.flag_rounded,
                accent: accent,
                size: 42,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  l10n.focusTodayGoal('$today', '$goal'),
                  style: TextStyle(
                    fontWeight: ThalabType.bold,
                    fontSize: ThalabType.bodyLg,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: dark ? 0.26 : 0.16),
                  borderRadius: BorderRadius.circular(ThalabRadius.pill),
                ),
                child: Text(
                  '${(_hub.focusTodayProgress * 100).round()}%',
                  style: TextStyle(
                    color: readable,
                    fontWeight: ThalabType.heavy,
                    fontSize: ThalabType.body,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(ThalabRadius.pill),
            child: LinearProgressIndicator(
              value: _hub.focusTodayProgress,
              minHeight: 9,
              backgroundColor: ThalabPalette.border(context),
              color: accent,
            ),
          ),
          if (goal > 0 && today >= goal) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 17, color: readable),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    l10n.focusGoalReached,
                    style: TextStyle(
                      color: readable,
                      fontWeight: ThalabType.heavy,
                      fontSize: ThalabType.body,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _subjectCard(
    BuildContext context,
    AppLocalizations l10n,
    List<String> subjects,
  ) {
    final accent = ThalabPalette.accentClay(context);
    return _panel(
      context,
      accent: accent,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
      child: Row(
        children: [
          MoreCornerIcon(
            icon: Icons.menu_book_rounded,
            accent: accent,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                isExpanded: true,
                value: subjects.contains(_c.subject) ? _c.subject : null,
                hint: Text(l10n.focusGeneral),
                icon: Icon(
                  Icons.expand_more_rounded,
                  color: ThalabPalette.readable(context, accent),
                ),
                style: TextStyle(
                  fontWeight: ThalabType.bold,
                  fontSize: ThalabType.bodyLg,
                  color: ThalabPalette.text(context),
                ),
                dropdownColor: ThalabPalette.card(context),
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(l10n.focusGeneral),
                  ),
                  ...subjects.map(
                    (n) => DropdownMenuItem<String?>(
                      value: n,
                      child: Text(l10n.focusStudySubject(n)),
                    ),
                  ),
                ],
                onChanged: (_c.isWork && _c.phaseStarted)
                    ? null
                    : (v) => _c.setSubject(v),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _durationsCard(BuildContext context, AppLocalizations l10n) {
    return _panel(
      context,
      accent: MoreCornerColors.focus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _durationLabel(
            context,
            icon: Icons.timer_rounded,
            accent: MoreCornerColors.focus,
            text: l10n.focusWorkSession,
          ),
          const SizedBox(height: 10),
          _presetRow(
            context,
            l10n,
            _PomodoroProScreenState._workPresets,
            _c.workMin,
            true,
            MoreCornerColors.focus,
            (_c.isWork && _c.phaseStarted) ? null : _c.setWork,
            onCustom: (_c.isWork && _c.phaseStarted)
                ? null
                : () => _customMinutesDialog(
                    title: l10n.focusCustomWorkTitle,
                    current: _c.workMin,
                    min: 1,
                    max: 240,
                    onPick: _c.setWork,
                  ),
          ),
          const SizedBox(height: 18),
          _durationLabel(
            context,
            icon: Icons.self_improvement_rounded,
            accent: ThalabPalette.gold,
            text: l10n.focusBreak,
          ),
          const SizedBox(height: 10),
          _presetRow(
            context,
            l10n,
            _PomodoroProScreenState._breakPresets,
            _c.breakMin,
            !_c.isLongBreak,
            ThalabPalette.gold,
            (!_c.isWork && _c.phaseStarted) ? null : _c.setBreak,
            onCustom: (!_c.isWork && _c.phaseStarted)
                ? null
                : () => _customMinutesDialog(
                    title: l10n.focusCustomBreakTitle,
                    current: _c.breakMin,
                    min: 1,
                    max: 90,
                    onPick: _c.setBreak,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _durationLabel(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String text,
  }) {
    return Row(
      children: [
        Icon(icon, size: 19, color: ThalabPalette.readable(context, accent)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontWeight: ThalabType.bold,
              fontSize: ThalabType.bodyLg,
              color: ThalabPalette.text(context),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  /// خلايا مدد كاملة العرض: المختارة مظللة بلونها الخافت وحدها،
  /// والمقفلة أثناء مرحلتها باهتة بوضوح بدل اختفائها. رقاقة
  /// «مخصصة» واحدة فقط في نهاية الصف — كانت داخل حلقة المدد
  /// فتكررت بعد كل مدة وضاقت الخلايا حتى انكسرت الكلمات.
  /// كل رقاقة تعرض كلمتها كاملة في سطر واحد (تصغير لائم لا قص).
}
