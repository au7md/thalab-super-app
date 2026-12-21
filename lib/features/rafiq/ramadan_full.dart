part of 'ramadan_mode_screen.dart';

// جزء من نفس مكتبة ramadan_mode_screen.dart، فالدوال دي أعضاء في
// _RamadanModeScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// وضع رمضان الكامل: البطل وتفاصيل اليوم.
/// اتقصّ من ramadan_mode_screen.dart زي ما هو، بلا أي تغيير.

extension _RamadanFull on _RamadanModeScreenState {
  Widget _fullMode(AppLocalizations l10n, HijriCalendar h) {
    final dayNo = h.hDay;
    final monthLength = ramadanMonthLength(h.hYear);
    final params = _params;
    final pt = params == null
        ? null
        : PrayerTimes(
            Coordinates(_lat, _lng),
            DateComponents.from(_now()),
            params,
          );
    final tabs = [
      l10n.ramadanTabCrescent,
      l10n.ramadanTabDay,
      l10n.ramadanTabKhatma,
      l10n.ramadanTabLastTen,
    ];
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  _roundBackButton(),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          l10n.ramadanGateTitle,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          l10n.ramadanHeroSub,
                          style: TextStyle(
                            fontSize: 12,
                            color: thalabMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _isDark
                    ? ThalabPalette.nightCard
                    : const Color(0xFFF3E4C8),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: _tab == i,
                        label: tabs[i],
                        child: InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => setState(() => _tab = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _tab == i ? _cardBg : Colors.transparent,
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: _tab == i
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF965F19)
                                            .withValues(alpha: 0.15),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              tabs[i],
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _tab == i
                                    ? const Color(0xFFC96A12)
                                    : thalabMuted(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
                children: switch (_tab) {
                  0 => _crescentTab(l10n, dayNo, monthLength, pt),
                  1 => _dayTab(l10n, dayNo, pt),
                  2 => _khatmaTab(l10n),
                  _ => _lastTenTab(l10n, dayNo, monthLength),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundBackButton() {
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.maybePop(context),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _cardBg,
            border: Border.all(color: _borderColor),
          ),
          child: Icon(
            thalabBackChevron(context),
            color: Color(0xFF8A5A1D),
            size: 22,
          ),
        ),
      ),
    );
  }

  Widget _hero({
    required IconData icon,
    required String title,
    required String sub,
    Widget? child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D2440), Color(0xFF3B2A5E), Color(0xFF5A3468)],
          stops: [0, 0.6, 1],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF231946).withValues(alpha: 0.28),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 44,
            color: const Color(0xFFF5C86B),
            shadows: [
              Shadow(
                color: const Color(0xFFF5C86B).withValues(alpha: 0.55),
                blurRadius: 22,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFFDF3DF),
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFE8D9BD), fontSize: 12.5),
          ),
          if (child != null) ...[const SizedBox(height: 14), child],
        ],
      ),
    );
  }

  Widget _heroCountCells(List<(int, String, bool)> cells) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _countCell(cells[i].$1, cells[i].$2, pad: cells[i].$3),
          ],
        ],
      ),
    );
  }

  // تبويب الهلال
}
