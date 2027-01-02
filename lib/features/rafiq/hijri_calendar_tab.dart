part of 'hijri_events_screen.dart';

// جزء من نفس مكتبة hijri_events_screen.dart، فالدوال دي أعضاء في
// _HijriEventsScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب التقويم التفاعلي.
/// اتقصّ من hijri_events_screen.dart زي ما هو، بلا أي تغيير.

extension _HijriCalendarTab on _HijriEventsScreenState {
  Widget _buildInteractiveCalendarTab(HijriCalendar todayH) {
    final l10n = AppLocalizations.of(context);
    // قصّ دفاعي: مهما وصلت حالة العرض (تنقّل، قفز، مناسبة)، لا
    // تُبنى الشبكة بسنة خارج جدول أم القرى 1356–1500 فترمي الحزمة.
    final viewYear = HijriDates.clampYear(_viewHijriYear);
    final viewMonth = _viewHijriMonth.clamp(1, 12);
    final atFirstMonth = viewYear == HijriDates.minHijriYear && viewMonth == 1;
    final atLastMonth = viewYear == HijriDates.maxHijriYear && viewMonth == 12;
    final monthName = LocaleFormat.hijriMonthName(l10n, viewMonth);
    final daysInMonth = HijriCalendar().getDaysInMonth(viewYear, viewMonth);
    // أول يوم معروض بعد إزاحة الرؤية، حتى تصطف الأعمدة مع أيام الأسبوع.
    final firstDayGregorian = HijriCalendar()
        .hijriToGregorian(viewYear, viewMonth, 1)
        .subtract(Duration(days: _hijriOffset));
    final int startOffset = (firstDayGregorian.weekday - _weekStart + 7) % 7;
    final selectedDaySafe = (_selectedHijriDay ?? 1).clamp(1, daysInMonth);
    final selectedGregorian = HijriCalendar()
        .hijriToGregorian(viewYear, viewMonth, selectedDaySafe)
        .subtract(Duration(days: _hijriOffset));
    final matchingEvents = _HijriEventsScreenState._events
        .where((e) => e.month == viewMonth && e.day == selectedDaySafe)
        .toList();
    final gToday = DateTime.now();
    final nextMonth = viewMonth == 12 ? 1 : viewMonth + 1;
    final daysToNextMonth = daysInMonth - selectedDaySafe;

    Widget segButton(bool gregorian, String label) {
      final selected = _gregorianMode == gregorian;
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () {
            Haptics.selectionClick();
            setState(() => _gregorianMode = gregorian);
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? ThalabPalette.accent(context)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Center(
              child: Text(
                selected ? '$label ✓' : label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? ThalabPalette.onAccent(context)
                      : thalabMuted(context),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget arrowButton(IconData icon, String tooltip, VoidCallback? onTap) {
      return IconButton(
        tooltip: tooltip,
        style: IconButton.styleFrom(
          backgroundColor: _cardBg,
          side: BorderSide(color: _borderColor),
          shape: const CircleBorder(),
          fixedSize: const Size(38, 38),
          minimumSize: const Size(48, 48),
        ),
        icon: Icon(
          icon,
          color: onTap == null
              ? thalabMuted(context).withValues(alpha: 0.4)
              : const Color(0xFFD85412),
          size: 20,
        ),
        onPressed: onTap,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE4CFA6).withValues(alpha: 0.33),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.hijriTodayTitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: thalabMuted(context),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '${LocaleFormat.weekdayName(l10n, gToday.weekday)} '
                        '${l10n.rafiqHomeHijriDate(todayH.hDay, LocaleFormat.hijriMonthName(l10n, todayH.hMonth), todayH.hYear)}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      _formatGregorian(l10n, gToday),
                      style: TextStyle(
                        fontSize: 13,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF2E4A3E), Color(0xFF17352A)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: const Icon(
                  Icons.nightlight_round,
                  color: Color(0xFFF6DFAE),
                  size: 27,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: _isDark ? _innerBg : const Color(0xFFF3E7D2),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  segButton(false, l10n.calendarHijriMode),
                  segButton(true, l10n.calendarGregorianMode),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            arrowButton(
              thalabBackChevron(context),
              l10n.hijriPrevMonth,
              atFirstMonth
                  ? null
                  : () {
                      final target = HijriDates.shiftMonth(
                        viewYear,
                        viewMonth,
                        -1,
                      );
                      setState(() {
                        _viewHijriYear = target.year;
                        _viewHijriMonth = target.month;
                        _selectedHijriDay = 1;
                      });
                    },
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openJumpMonth(todayH),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        Text(
                          _gregorianMode
                              ? l10n.calendarGregorianMonthYear(
                                  LocaleFormat.monthName(
                                    l10n,
                                    firstDayGregorian.month,
                                  ),
                                  firstDayGregorian.year,
                                )
                              : l10n.hijriMonthYear(monthName, viewYear),
                          key: const ValueKey('hijri_calendar_month_title'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          _gregorianMode
                              ? l10n.hijriMonthYear(monthName, viewYear)
                              : l10n.hijriCorrespondsMonth(
                                  LocaleFormat.monthName(
                                    l10n,
                                    firstDayGregorian.month,
                                  ),
                                  firstDayGregorian.year,
                                ),
                          style: TextStyle(
                            fontSize: 12,
                            color: thalabMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            arrowButton(
              thalabForwardChevron(context),
              l10n.hijriNextMonth,
              atLastMonth
                  ? null
                  : () {
                      final target = HijriDates.shiftMonth(
                        viewYear,
                        viewMonth,
                        1,
                      );
                      setState(() {
                        _viewHijriYear = target.year;
                        _viewHijriMonth = target.month;
                        _selectedHijriDay = 1;
                      });
                    },
            ),
          ],
        ),
        // العودة لليوم شريحة مدمجة تحت تنقّل الشهور: هادئة
        // وأنت في الشهر الحالي، وتبرز بلون التطبيق أول ما
        // تبتعد عنه حتى تجدها عينك فورًا.
        Builder(
          builder: (context) {
            final awayFromToday =
                viewYear != todayH.hYear || viewMonth != todayH.hMonth;
            return Align(
              alignment: AlignmentDirectional.center,
              child: Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 2),
                child: ActionChip(
                  key: const ValueKey('hijri_calendar_back_to_today'),
                  avatar: Icon(
                    Icons.today_rounded,
                    size: 17,
                    color: awayFromToday
                        ? ThalabPalette.onAccent(context)
                        : thalabMuted(context),
                  ),
                  label: Text(l10n.calendarBackToToday),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: awayFromToday
                        ? ThalabPalette.onAccent(context)
                        : thalabMuted(context),
                  ),
                  backgroundColor: awayFromToday
                      ? ThalabPalette.accent(context)
                      : (_isDark ? _innerBg : const Color(0xFFF3E7D2)),
                  side: BorderSide.none,
                  onPressed: () {
                    Haptics.selectionClick();
                    setState(() {
                      _viewHijriYear = todayH.hYear;
                      _viewHijriMonth = todayH.hMonth;
                      _selectedHijriDay = todayH.hDay;
                    });
                  },
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(9, 12, 9, 10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE4CFA6).withValues(alpha: 0.25),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Text(
                            LocaleFormat.weekdayName(
                              l10n,
                              (_weekStart - 1 + i) % 7 + 1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: thalabMuted(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: startOffset + daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                  childAspectRatio: 0.88,
                ),
                itemBuilder: (context, index) {
                  if (index < startOffset) return const SizedBox.shrink();
                  final hDay = index - startOffset + 1;
                  final gDate = HijriCalendar()
                      .hijriToGregorian(viewYear, viewMonth, hDay)
                      .subtract(Duration(days: _hijriOffset));
                  final isToday =
                      viewYear == todayH.hYear &&
                      viewMonth == todayH.hMonth &&
                      hDay == todayH.hDay;
                  final isSelected = hDay == selectedDaySafe;
                  final isWhite =
                      _showWhite && (hDay == 13 || hDay == 14 || hDay == 15);
                  final isFriday = gDate.weekday == DateTime.friday;
                  final hasEvent =
                      _showEvents &&
                      _HijriEventsScreenState._events.any(
                        (e) => e.month == viewMonth && e.day == hDay,
                      );
                  final cellLabel =
                      l10n.hijriCellSemantic(
                        hDay,
                        monthName,
                        viewYear,
                        _formatGregorian(l10n, gDate),
                      ) +
                      (isToday ? l10n.hijriCellTodaySuffix : '') +
                      (hasEvent ? l10n.hijriCellEventSuffix : '') +
                      (isWhite ? l10n.hijriCellWhiteSuffix : '');
                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: cellLabel,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Haptics.selectionClick();
                        setState(() => _selectedHijriDay = hDay);
                        _openDayDetails(hDay, gDate);
                      },
                      child: AnimatedContainer(
                        duration: ThalabMotion.effective(
                          context,
                          const Duration(milliseconds: 220),
                        ),
                        curve: Curves.easeOut,
                        decoration: BoxDecoration(
                          color: isToday
                              ? ThalabPalette.accent(context)
                              : isFriday
                              ? ThalabPalette.sage.withValues(
                                  alpha: _isDark ? 0.30 : 0.16,
                                )
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected && !isToday
                                ? const Color(0xFFD85412)
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        // خط نظام كبير (1.6) كان يفيض بالخلية 13px؛
                        // التصغير عند الحاجة فقط، بلا تغيير بالمقاس العادي.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _gregorianMode ? '${gDate.day}' : '$hDay',
                                style: TextStyle(
                                  fontSize: 16,
                                  height: 1.1,
                                  fontWeight: FontWeight.w800,
                                  color: isToday
                                      ? ThalabPalette.onAccent(context)
                                      : _textColor,
                                ),
                              ),
                              Text(
                                _gregorianMode ? '$hDay' : '${gDate.day}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isToday
                                      ? ThalabPalette.onAccent(context)
                                            .withValues(alpha: 0.85)
                                      : thalabMuted(context),
                                ),
                              ),
                              // نقطة صغيرة متناسقة تحت الرقم:
                              // لليوم نقطة بلون النص فوق خلفيته،
                              // وللمناسبة خضراء وللبيض ذهبية كما
                              // في الدليل أسفل الشبكة بالضبط،
                              // ونقطتان إن اجتمعت مناسبة وبيض.
                              SizedBox(
                                height: 7,
                                child: Center(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isToday)
                                        Container(
                                          key: ValueKey(
                                            'hijri_day_marker_${viewYear}_'
                                            '${viewMonth}_$hDay',
                                          ),
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: ThalabPalette.onAccent(
                                              context,
                                            ),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      if (!isToday && hasEvent)
                                        Container(
                                          key: ValueKey(
                                            'hijri_day_marker_${viewYear}_'
                                            '${viewMonth}_$hDay',
                                          ),
                                          width: 5,
                                          height: 5,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF4C7A57),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      if (!isToday && hasEvent && isWhite)
                                        const SizedBox(width: 3),
                                      if (!isToday && isWhite)
                                        Container(
                                          key: hasEvent
                                              ? null
                                              : ValueKey(
                                                  'hijri_day_marker_${viewYear}_'
                                                  '${viewMonth}_$hDay',
                                                ),
                                          width: 5,
                                          height: 5,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFC9A24B),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              Container(
                margin: const EdgeInsets.only(top: 9),
                padding: const EdgeInsets.only(top: 9),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: _isDark ? _borderColor : const Color(0xFFF3E7D2),
                    ),
                  ),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    _LegendDot(
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accent(context),
                      ),
                      label: l10n.ramadanToday,
                    ),
                    _LegendDot(
                      color: const Color(0xFFC9A24B),
                      label: l10n.hijriLegendWhiteDays,
                    ),
                    _LegendDot(
                      color: const Color(0xFF4C7A57),
                      label: l10n.hijriLegendEvent,
                    ),
                    _LegendDot(
                      color: ThalabPalette.sage.withValues(
                        alpha: _isDark ? 0.55 : 0.35,
                      ),
                      label: l10n.calendarFriday,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.rafiqHomeHijriDate(
                      selectedDaySafe,
                      monthName,
                      viewYear,
                    ),
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${LocaleFormat.weekdayName(l10n, selectedGregorian.weekday)} '
                    '${_formatGregorian(l10n, selectedGregorian)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                matchingEvents.isNotEmpty
                    ? '${matchingEvents.first.titleFor(l10n)} — '
                          '${matchingEvents.first.descriptionFor(l10n)}'
                    : (selectedDaySafe == 13 ||
                          selectedDaySafe == 14 ||
                          selectedDaySafe == 15)
                    ? l10n.hijriSelectedWhiteDay
                    : l10n.hijriSelectedOrdinaryDay,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.7,
                  color: thalabMuted(context),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _CalendarChip(
                    label: l10n.calendarMoonPhase(
                      _moonPhaseName(l10n, selectedDaySafe),
                    ),
                  ),
                  _CalendarChip(
                    label: daysToNextMonth == 0
                        ? l10n.calendarLastDayOfMonth
                        : l10n.calendarDaysToNextMonth(
                            LocaleFormat.hijriMonthName(l10n, nextMonth),
                            daysToNextMonth,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
