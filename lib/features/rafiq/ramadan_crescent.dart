part of 'ramadan_mode_screen.dart';

// جزء من نفس مكتبة ramadan_mode_screen.dart، فالدوال دي أعضاء في
// _RamadanModeScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب الهلال: التوقيتات الصغيرة وكارت التنبيهات.
/// اتقصّ من ramadan_mode_screen.dart زي ما هو، بلا أي تغيير.

extension _RamadanCrescent on _RamadanModeScreenState {
  List<Widget> _crescentTab(
    AppLocalizations l10n,
    int dayNo,
    int monthLength,
    PrayerTimes? pt,
  ) {
    return [
      // البطل وحده يعاد بناؤه كل ثانية (العنوان والخلايا معًا
      // حتى لا يثبت «حتى الإفطار» بعد المغرب).
      ValueListenableBuilder<DateTime>(
        valueListenable: _tick,
        builder: (context, now, _) {
          final next = pt == null
              ? null
              : ramadanNextEvent(
                  now: now,
                  fajr: pt.fajr,
                  maghrib: pt.maghrib,
                  tomorrowFajrTime: tomorrowFajr(pt, now),
                );
          final parts = ramadanCountdownParts(
            next?.target.difference(now) ?? Duration.zero,
          );
          return _hero(
            icon: Icons.nightlight_round,
            title: next?.kind == RamadanEventKind.imsak
                ? l10n.ramadanUntilImsak
                : l10n.ramadanUntilIftar,
            sub: l10n.ramadanDayHeroSub(
              dayNo,
              pt == null ? '' : _fmt(pt.maghrib),
            ),
            child: _heroCountCells([
              (parts.hours + parts.days * 24, l10n.ramadanCountHour, true),
              (parts.minutes, l10n.ramadanCountMinute, true),
              (parts.seconds, l10n.ramadanCountSecond, true),
            ]),
          );
        },
      ),
      const SizedBox(height: 12),
      if (pt != null)
        Row(
          children: [
            Expanded(
              child: _miniTime(
                Icons.wb_twilight_rounded,
                l10n.ramadanIftarMaghrib,
                _fmt(pt.maghrib),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _miniTime(
                Icons.nightlight_round,
                l10n.ramadanSuhurEnds,
                _fmt(pt.fajr),
              ),
            ),
          ],
        ),
      const SizedBox(height: 10),
      _entry(
        Icons.schedule_rounded,
        const Color(0xFFFDEEDA),
        l10n.ramadanTabDay,
        l10n.ramadanEntryDaySub,
        () => setState(() => _tab = 1),
      ),
      _entry(
        Icons.menu_book_rounded,
        const Color(0xFFE3F2E7),
        l10n.ramadanEntryKhatma,
        l10n.ramadanKhatmaProgress(_juzDone.length, 30),
        () => setState(() => _tab = 2),
      ),
      _entry(
        Icons.nightlight_round,
        const Color(0xFFE9E4F6),
        l10n.ramadanTabLastTen,
        l10n.ramadanEntryTenSub,
        () => setState(() => _tab = 3),
      ),
      const SizedBox(height: 12),
      _alertsCard(l10n),
      const SizedBox(height: 12),
      _timetableCard(l10n, dayNo, monthLength),
      const SizedBox(height: 12),
      _sourceCard(l10n, monthLength),
      const SizedBox(height: 10),
      Text(
        l10n.ramadanTimesNote,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
      ),
    ];
  }

  Widget _miniTime(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration.copyWith(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFFC96A12), size: 24),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _entry(
    IconData icon,
    Color iconBg,
    String title,
    String sub,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDecoration.copyWith(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _isDark ? iconBg.withValues(alpha: 0.25) : iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: ThalabPalette.readable(context, ThalabPalette.gold),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      sub,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(thalabForwardChevron(context), size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _alertRow(
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged, {
    bool divider = true,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: divider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: _borderColor)),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  sub,
                  style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                ),
              ],
            ),
          ),
          LabelledSwitch(
            label: title,
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF2E9E62),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _alertsCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ramadanAlertsTitle,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          _alertRow(
            l10n.ramadanAlertWeekFull,
            l10n.ramadanAlertWeekSub,
            _alertWeek,
            (v) => _saveAlert('ramadan_alert_week', v, (x) => _alertWeek = x),
          ),
          _alertRow(
            l10n.ramadanAlertSightingFull,
            l10n.ramadanAlertSightingFullSub,
            _alertSighting,
            (v) => _saveAlert(
              'ramadan_alert_sighting',
              v,
              (x) => _alertSighting = x,
            ),
          ),
          _alertRow(
            l10n.ramadanAlertSuhoor,
            l10n.ramadanAlertSuhoorSub,
            _alertSuhoor,
            (v) =>
                _saveAlert('ramadan_alert_suhoor', v, (x) => _alertSuhoor = x),
          ),
          _alertRow(
            l10n.ramadanAlertIftar,
            l10n.ramadanAlertIftarSub,
            _alertIftar,
            (v) => _saveAlert('ramadan_alert_iftar', v, (x) => _alertIftar = x),
          ),
          _alertRow(
            l10n.ramadanAlertTaraweeh,
            l10n.ramadanAlertTaraweehSub,
            _alertTaraweeh,
            (v) => _saveAlert(
              'ramadan_alert_taraweeh',
              v,
              (x) => _alertTaraweeh = x,
            ),
            divider: false,
          ),
        ],
      ),
    );
  }

  // تبويب يوم الصائم
}
