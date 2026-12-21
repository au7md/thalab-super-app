part of 'hijri_events_screen.dart';

// جزء من نفس مكتبة hijri_events_screen.dart، فالدوال دي أعضاء في
// _HijriEventsScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// قائمة المناسبات وملاحظة المصدر.
/// اتقصّت من hijri_events_screen.dart زي ما هي، بلا أي تغيير.

extension _HijriEventsList on _HijriEventsScreenState {
  Widget _buildEventsList(
    HijriCalendar todayH,
    String todayMonthName,
    List<HijriEvent> sortedEvents,
  ) {
    final gToday = DateTime.now();
    final isWhiteDay =
        todayH.hDay == 13 || todayH.hDay == 14 || todayH.hDay == 15;
    final isMonOrThu =
        gToday.weekday == DateTime.monday ||
        gToday.weekday == DateTime.thursday;

    final white = HijriDates.whiteDays(
      hijriYear: todayH.hYear,
      hijriMonth: todayH.hMonth,
      hijriDay: todayH.hDay,
    );
    final daysToWhiteDays = white.daysUntilStart;
    final l10n = AppLocalizations.of(context);
    final whiteMonthName = LocaleFormat.hijriMonthName(
      l10n,
      white.startMonth.clamp(1, 12),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF3E4636), Color(0xFF5F6B52)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF3E4636).withValues(alpha: 0.25),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.nightlight_round,
                          color: Color(0xFFD59A2A),
                          size: 30,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            l10n.hijriTodayTitle,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _formatGregorian(l10n, gToday),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l10n.rafiqHomeHijriDate(
                  todayH.hDay,
                  todayMonthName,
                  todayH.hYear,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        l10n.hijriOffsetLabel,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _OffsetStepBtn(
                          icon: Icons.remove_rounded,
                          label: AppLocalizations.of(context)
                              .hijriOffsetDecrease,
                          onTap: () => _updateHijriOffset(_hijriOffset - 1),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            _hijriOffset == 0
                                ? l10n.hijriOffsetExact
                                : l10n.hijriOffsetValue(
                                    _hijriOffset > 0
                                        ? '+$_hijriOffset'
                                        : '$_hijriOffset',
                                    _hijriOffset.abs(),
                                  ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        _OffsetStepBtn(
                          icon: Icons.add_rounded,
                          label: AppLocalizations.of(context)
                              .hijriOffsetIncrease,
                          onTap: () => _updateHijriOffset(_hijriOffset + 1),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: ThalabPalette.accent(context).withValues(alpha: 0.35),
              width: 1.3,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.brightness_3_rounded,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isWhiteDay
                          ? l10n.hijriWhiteDaysToday(
                              todayH.hDay,
                              todayMonthName,
                            )
                          : l10n.hijriWhiteDaysUpcoming(whiteMonthName),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isMonOrThu
                          ? l10n.hijriFastMonThu
                          : l10n.hijriFastThreeDays,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  daysToWhiteDays == 0
                      ? l10n.hijriNow
                      : l10n.hijriAfterDays(daysToWhiteDays),
                  style: TextStyle(
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accent(context),
                    ),
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 8, start: 4),
          child: Text(
            l10n.hijriUpcomingEvents,
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
          ),
        ),
        ...sortedEvents.map((event) {
          final occurrence = _nextOccurrence(event);
          final daysLeft = occurrence.daysUntil;
          final isToday = daysLeft == 0;
          final badgeText = isToday
              ? l10n.ramadanToday
              : l10n.hijriAfterDays(daysLeft);
          final eventMonthName = LocaleFormat.hijriMonthName(
            l10n,
            event.month.clamp(1, 12),
          );
          final gTarget = occurrence.gregorian;

          return InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _openEventDetails(event),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isToday
                    ? ThalabPalette.accent(context).withValues(alpha: 0.08)
                    : _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isToday
                      ? ThalabPalette.readable(
                          context,
                          ThalabPalette.accent(context),
                        )
                      : _borderColor,
                  width: isToday ? 1.8 : 1.3,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: ThalabPalette.accent(context)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          event.icon,
                          color: ThalabPalette.readable(
                            context,
                            ThalabPalette.accent(context),
                          ),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.titleFor(l10n),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              l10n.hijriEventDateLine(
                                event.day,
                                eventMonthName,
                                _formatGregorian(l10n, gTarget),
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                color: thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isToday
                              ? ThalabPalette.readable(
                                  context,
                                  ThalabPalette.accent(context),
                                )
                              : (_isDark
                                    ? const Color(0xFF5F6B52)
                                          .withValues(alpha: 0.35)
                                    : const Color(0xFF3E4636)
                                          .withValues(alpha: 0.1)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            color: isToday
                                ? Colors.white
                                : (_isDark
                                      ? const Color(0xFFC9D2BC)
                                      : const Color(0xFF3E4636)),
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    event.descriptionFor(l10n),
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _innerBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      event.virtueFor(l10n),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        _buildSourceNote(),
      ],
    );
  }

  /// ملحوظة مصدر صادقة: جدول أم القرى لا رصد محلي، مع إمكان ضبط الفرق.
  Widget _buildSourceNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: thalabMuted(context),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppLocalizations.of(context).hijriSourceNote,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: thalabMuted(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
