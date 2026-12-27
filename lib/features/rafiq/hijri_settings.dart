part of 'hijri_events_screen.dart';

// جزء من نفس مكتبة hijri_events_screen.dart، فالدوال دي أعضاء في
// _HijriEventsScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// إعدادات التقويم وشيت الانتقال لشهر.
/// اتقصّت من hijri_events_screen.dart زي ما هي، بلا أي تغيير.

extension _HijriSettings on _HijriEventsScreenState {
  void _openCalendarSettings() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.calendarSettings,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.calendar_view_week_rounded,
                  color: ThalabPalette.accentReadable(context),
                ),
                title: Text(l10n.calendarWeekStart),
                trailing: SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: DateTime.saturday,
                      label: Text(l10n.calendarWeekStartSaturday),
                    ),
                    ButtonSegment(
                      value: DateTime.sunday,
                      label: Text(l10n.calendarWeekStartSunday),
                    ),
                  ],
                  selected: {_weekStart},
                  onSelectionChanged: (sel) {
                    setState(() => _weekStart = sel.first);
                    setSheet(() {});
                    _saveCalendarPref('calendar_week_start', _weekStart);
                  },
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.nightlight_round,
                  color: ThalabPalette.accentReadable(context),
                ),
                title: Text(l10n.hijriOffsetLabel),
                subtitle: Text(
                  _hijriOffset == 0
                      ? l10n.hijriOffsetExact
                      : l10n.hijriOffsetValue(
                          _hijriOffset > 0 ? '+$_hijriOffset' : '$_hijriOffset',
                          _hijriOffset.abs(),
                        ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.hijriOffsetDecrease,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                      onPressed: () async {
                        await _updateHijriOffset(_hijriOffset - 1);
                        setSheet(() {});
                      },
                    ),
                    IconButton(
                      tooltip: l10n.hijriOffsetIncrease,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      onPressed: () async {
                        await _updateHijriOffset(_hijriOffset + 1);
                        setSheet(() {});
                      },
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.calendarShowWhiteDays),
                subtitle: Text(l10n.calendarShowWhiteDaysSub),
                value: _showWhite,
                onChanged: (v) {
                  setState(() => _showWhite = v);
                  setSheet(() {});
                  _saveCalendarPref('calendar_show_white', v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.calendarShowEvents),
                subtitle: Text(l10n.calendarShowEventsSub),
                value: _showEvents,
                onChanged: (v) {
                  setState(() => _showEvents = v);
                  setSheet(() {});
                  _saveCalendarPref('calendar_show_events', v);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.notifications_rounded,
                  color: ThalabPalette.accentReadable(context),
                ),
                title: Text(l10n.calendarEventNotifications),
                subtitle: Text(l10n.calendarEventNotificationsSub),
                trailing: Icon(thalabForwardChevron(context)),
                onTap: () {
                  Navigator.pop(ctx);
                  AppRoutes.pushNotifications(context, tab: 2);
                },
              ),
              const SizedBox(height: 8),
              Text(
                l10n.calendarNoPersonalNote,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: thalabMuted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openJumpMonth(HijriCalendar todayH) {
    final l10n = AppLocalizations.of(context);
    var year = HijriDates.clampYear(_viewHijriYear);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.calendarJumpMonth,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: l10n.commonPrevious,
                    icon: Icon(thalabBackChevron(context)),
                    onPressed: year <= HijriDates.minHijriYear
                        ? null
                        : () => setSheet(
                            () => year = HijriDates.clampYear(year - 1),
                          ),
                  ),
                  Text(
                    l10n.hijriMonthYear('', year).trim(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonNext,
                    icon: Icon(thalabForwardChevron(context)),
                    onPressed: year >= HijriDates.maxHijriYear
                        ? null
                        : () => setSheet(
                            () => year = HijriDates.clampYear(year + 1),
                          ),
                  ),
                ],
              ),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.1,
                children: [
                  for (var m = 1; m <= 12; m++)
                    ChoiceChip(
                      label: Text(
                        LocaleFormat.hijriMonthName(l10n, m),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: year == _viewHijriYear && m == _viewHijriMonth,
                      selectedColor: ThalabPalette.accent(context),
                      labelStyle: TextStyle(
                        color: year == _viewHijriYear && m == _viewHijriMonth
                            ? ThalabPalette.onAccent(context)
                            : _textColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      onSelected: (_) {
                        setState(() {
                          _viewHijriYear = HijriDates.clampYear(year);
                          _viewHijriMonth = m;
                          _selectedHijriDay = 1;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.today_rounded),
                      label: const SizedBox.shrink(),
                      onPressed: () {
                        setState(() {
                          _viewHijriYear = HijriDates.clampYear(todayH.hYear);
                          _viewHijriMonth = todayH.hMonth;
                          _selectedHijriDay = todayH.hDay;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.nightlight_round),
                      label: Text(l10n.ramadanTitle),
                      onPressed: () {
                        setState(() {
                          _viewHijriYear = HijriDates.clampYear(
                            ramadanTargetYear(todayH),
                          );
                          _viewHijriMonth = ramadanMonth;
                          _selectedHijriDay = 1;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
