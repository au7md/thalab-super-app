part of 'ramadan_mode_screen.dart';

// جزء من نفس مكتبة ramadan_mode_screen.dart، فالدوال دي أعضاء في
// _RamadanModeScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب اليوم: تفاصيل اليوم وفتح الأذكار والمصحف.
/// اتقصّ من ramadan_mode_screen.dart زي ما هو، بلا أي تغيير.

extension _RamadanDay on _RamadanModeScreenState {
  List<Widget> _dayTab(AppLocalizations l10n, int dayNo, PrayerTimes? pt) {
    if (pt == null) return const [];
    final stations = <(IconData, String, String, String, VoidCallback)>[
      (
        Icons.nightlight_round,
        l10n.ramadanStationSuhur,
        l10n.ramadanStationSuhurSub,
        _fmt(pt.fajr),
        () => _openAdhkar('istiqaz'),
      ),
      (
        Icons.wb_sunny_rounded,
        l10n.ramadanStationFajr,
        l10n.ramadanStationFajrSub,
        _fmt(pt.fajr),
        () => _openAdhkar('sabah'),
      ),
      (
        Icons.menu_book_rounded,
        l10n.ramadanStationDuha,
        l10n.ramadanStationDuhaSub,
        _fmt(pt.sunrise),
        _openMushaf,
      ),
      (
        Icons.wb_twilight_rounded,
        l10n.ramadanStationAsr,
        l10n.ramadanStationAsrSub,
        _fmt(pt.asr),
        () => _openAdhkar('masaa'),
      ),
      (
        Icons.restaurant_rounded,
        l10n.ramadanStationIftar,
        l10n.ramadanStationIftarSub,
        _fmt(pt.maghrib),
        () => _openAdhkar('masaa'),
      ),
      (
        Icons.mosque_rounded,
        l10n.ramadanStationTaraweeh,
        l10n.ramadanStationTaraweehSub,
        _fmt(pt.isha),
        _openMushaf,
      ),
      (
        Icons.star_rounded,
        l10n.ramadanStationWitr,
        l10n.ramadanStationWitrSub,
        _fmt(pt.isha),
        () => _openAdhkar('nawm'),
      ),
    ];
    return [
      ValueListenableBuilder<DateTime>(
        valueListenable: _tick,
        builder: (context, now, _) {
          final next = ramadanNextEvent(
            now: now,
            fajr: pt.fajr,
            maghrib: pt.maghrib,
            tomorrowFajrTime: tomorrowFajr(pt, now),
          );
          final parts = ramadanCountdownParts(next.target.difference(now));
          return _hero(
            icon: Icons.wb_twilight_rounded,
            title: next.kind == RamadanEventKind.imsak
                ? l10n.ramadanUntilImsak
                : l10n.ramadanUntilIftar,
            sub: l10n.ramadanDayHeroSub(dayNo, _fmt(pt.maghrib)),
            child: _heroCountCells([
              (parts.hours + parts.days * 24, l10n.ramadanCountHour, true),
              (parts.minutes, l10n.ramadanCountMinute, true),
              (parts.seconds, l10n.ramadanCountSecond, true),
            ]),
          );
        },
      ),
      const SizedBox(height: 16),
      // تمييز المحطة الحالية يتبع النبضة وحده، بلا إعادة الشاشة.
      ValueListenableBuilder<DateTime>(
        valueListenable: _tick,
        builder: (context, now, _) {
          final current = ramadanCurrentStation(
            now: now,
            fajr: pt.fajr,
            sunrise: pt.sunrise,
            asr: pt.asr,
            maghrib: pt.maghrib,
            isha: pt.isha,
          );
          return Padding(
            padding: const EdgeInsetsDirectional.only(start: 34),
            child: Column(
              children: [
                for (var i = 0; i < stations.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        PositionedDirectional(
                          start: -34,
                          top: 0,
                          bottom: i == stations.length - 1 ? 24 : -10,
                          child: Container(
                            width: 3,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFFF5C86B),
                                  Color(0xFFE86A17),
                                  Color(0xFF3B2A5E),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          start: -39,
                          top: 22,
                          child: Container(
                            width: 13,
                            height: 13,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == current
                                  ? ThalabPalette.readable(
                                      context,
                                      ThalabPalette.accent(context),
                                    )
                                  : _cardBg,
                              border: Border.all(
                                color: const Color(0xFFE8A33D),
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: stations[i].$5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: _cardDecoration.copyWith(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: i == current
                                    ? ThalabPalette.readable(
                                        context,
                                        ThalabPalette.accent(context),
                                      )
                                    : _borderColor,
                              ),
                              boxShadow: i == current
                                  ? [
                                      BoxShadow(
                                        color: ThalabPalette.readable(
                                          context,
                                          ThalabPalette.accent(context),
                                        ).withValues(alpha: 0.16),
                                        blurRadius: 20,
                                        offset: const Offset(0, 8),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  stations[i].$1,
                                  color: const Color(0xFFC96A12),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              stations[i].$2,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          if (i == current) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 9,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: ThalabPalette.accent(
                                                  context,
                                                ).withValues(alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                l10n.ramadanNowBadge,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: ThalabPalette.readable(
                                                    context,
                                                    ThalabPalette.accent(
                                                      context,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        stations[i].$3,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: thalabMuted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  stations[i].$4,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFC96A12),
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      Text(
        l10n.ramadanDayNote,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
      ),
    ];
  }

  void _openAdhkar(String key) => Navigator.push(
    context,
    ThalabPageRoute<void>(
      builder: (_) => AdhkarHubScreen(initialCategoryKey: key),
    ),
  );

  Future<void> _openMushaf() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final page = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
    await Navigator.push(
      context,
      ThalabPageRoute<void>(builder: (_) => QuranScreen(initialPage: page)),
    );
  }

  // تبويب الختمة
}
