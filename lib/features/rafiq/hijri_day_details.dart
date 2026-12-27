part of 'hijri_events_screen.dart';

// جزء من نفس مكتبة hijri_events_screen.dart، فالدوال دي أعضاء في
// _HijriEventsScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// نص المشاركة وشيت تفاصيل اليوم وشيت تفاصيل المناسبة.
/// اتقصّ من hijri_events_screen.dart زي ما هو، بلا أي تغيير.

extension _HijriDayDetails on _HijriEventsScreenState {
  String _dateShareText(
    AppLocalizations l10n,
    int hDay,
    int hMonth,
    int hYear,
    DateTime gregorian,
  ) =>
      '${l10n.rafiqHomeHijriDate(hDay, LocaleFormat.hijriMonthName(l10n, hMonth), hYear)}'
      ' • ${_formatGregorian(l10n, gregorian)}';

  void _openDayDetails(int hDay, DateTime gregorian) {
    final l10n = AppLocalizations.of(context);
    final monthName = LocaleFormat.hijriMonthName(l10n, _viewHijriMonth);
    final shareText = _dateShareText(
      l10n,
      hDay,
      _viewHijriMonth,
      _viewHijriYear,
      gregorian,
    );
    final events = _HijriEventsScreenState._events
        .where((e) => e.month == _viewHijriMonth && e.day == hDay)
        .toList();
    // مواقيت اليوم تُحسب مرة واحدة قبل الورقة؛ إنشاء الـFuture
    // داخل build كان يعيد قراءة التفضيلات والحساب مع كل إعادة بناء.
    final prayerFuture = () async {
      final prefs = await SharedPreferences.getInstance();
      final lat =
          prefs.getDouble('saved_lat') ??
          prefs.getDouble('prayer_lat') ??
          30.0444;
      final lng =
          prefs.getDouble('saved_lng') ??
          prefs.getDouble('prayer_lng') ??
          31.2357;
      return PrayerTimes(
        Coordinates(lat, lng),
        DateComponents.from(gregorian),
        prayerParamsFor(lat, lng),
      );
    }();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.calendarDayDetails,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: thalabMuted(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${LocaleFormat.weekdayName(l10n, gregorian.weekday)} '
              '${l10n.rafiqHomeHijriDate(hDay, monthName, _viewHijriYear)}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            Text(
              _formatGregorian(l10n, gregorian),
              style: TextStyle(color: thalabMuted(context)),
            ),
            for (final ev in events)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  '${ev.titleFor(l10n)} — ${ev.descriptionFor(l10n)}',
                  style: const TextStyle(height: 1.55),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              l10n.calendarPrayerTimesDay,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            FutureBuilder<PrayerTimes>(
              future: prayerFuture,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final pt = snap.data!;
                final rows = [
                  (l10n.prayerFajr, pt.fajr),
                  (l10n.prayerSunrise, pt.sunrise),
                  (l10n.prayerDhuhr, pt.dhuhr),
                  (l10n.prayerAsr, pt.asr),
                  (l10n.prayerMaghrib, pt.maghrib),
                  (l10n.prayerIsha, pt.isha),
                ];
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (name, time) in rows)
                      Container(
                        width: 100,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _innerBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: thalabMuted(context),
                              ),
                            ),
                            Text(
                              MaterialLocalizations.of(
                                context,
                              ).formatTimeOfDay(TimeOfDay.fromDateTime(time)),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              l10n.calendarPrayerTimesNote,
              style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            if (gregorian.weekday == DateTime.friday)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.menu_book_rounded,
                  color: ThalabPalette.accentReadable(context),
                ),
                title: Text(l10n.calendarKahf),
                subtitle: Text(l10n.calendarKahfSub),
                trailing: Icon(thalabForwardChevron(context)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    ThalabPageRoute<void>(
                      builder: (_) => QuranScreen(
                        initialPage: quran.getSurahPages(18).first,
                      ),
                    ),
                  );
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.nights_stay_rounded,
                color: ThalabPalette.accentReadable(context),
              ),
              title: Text(l10n.adhkarCatMasaaTitle),
              subtitle: Text(l10n.calendarEveningAdhkarSub),
              trailing: Icon(thalabForwardChevron(context)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  ThalabPageRoute<void>(
                    builder: (_) =>
                        const AdhkarHubScreen(initialCategoryKey: 'masaa'),
                  ),
                );
              },
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.share_rounded),
                    label: Text(l10n.calendarShareDate),
                    onPressed: () => Share.share(shareText),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(l10n.calendarCopyDate),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: shareText));
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(l10n.calendarDateCopied)),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openEventDetails(HijriEvent event) {
    final l10n = AppLocalizations.of(context);
    final occ = _nextOccurrence(event);
    final shareText = _dateShareText(
      l10n,
      event.day,
      event.month,
      occ.hijriYear,
      occ.gregorian,
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              event.icon,
              color: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
              size: 34,
            ),
            const SizedBox(height: 10),
            Text(
              event.titleFor(l10n),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(shareText, style: TextStyle(color: thalabMuted(context))),
            Text(
              occ.daysUntil == 0
                  ? l10n.ramadanToday
                  : l10n.hijriAfterDays(occ.daysUntil),
              style: TextStyle(
                color: ThalabPalette.accentReadable(context),
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              event.descriptionFor(l10n),
              style: const TextStyle(height: 1.6),
            ),
            const SizedBox(height: 6),
            Text(
              event.virtueFor(l10n),
              style: TextStyle(height: 1.6, color: thalabMuted(context)),
            ),
            const SizedBox(height: 14),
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
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.calendar_month_rounded,
                color: ThalabPalette.accentReadable(context),
              ),
              title: Text(l10n.calendarShowInCalendar),
              trailing: Icon(thalabForwardChevron(context)),
              onTap: () {
                setState(() {
                  _viewHijriYear = HijriDates.clampYear(occ.hijriYear);
                  _viewHijriMonth = event.month;
                  _selectedHijriDay = event.day;
                });
                _tabController.animateTo(1);
                Navigator.pop(ctx);
              },
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.share_rounded),
                    label: Text(l10n.commonShare),
                    onPressed: () =>
                        Share.share('${event.titleFor(l10n)}\n$shareText'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(l10n.calendarCopyDate),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: shareText));
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(l10n.calendarDateCopied)),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              l10n.calendarMoonSightingNote,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: thalabMuted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
