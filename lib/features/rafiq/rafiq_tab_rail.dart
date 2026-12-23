part of 'rafiq_tab.dart';

/// شريط المواقيت الستة واتجاه القبلة.
/// اتقصّ من rafiq_tab.dart زي ما هو، بلا أي تغيير.

extension _RafiqTabRail on _RafiqTabState {
  /// شريط المواقيت الستة تحت ويدجت الصلاة، والقادمة مميزة برتقاليًا.
  /// بعد العشاء القادمة فجر الغد: يُظلَّل الفجر كغيره ويعرض وقت
  /// الغد لا وقت فجر اليوم المنقضي (nextPrayer يرجع none حينها).
  Widget _timesRail(PrayerTimes? pt, Prayer nextPrayer) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final afterIsha =
        pt != null &&
        nextPrayer == Prayer.none &&
        DateTime.now().isAfter(pt.isha);
    final highlighted = afterIsha ? Prayer.fajr : nextPrayer;
    final entries = <(Prayer, DateTime?)>[
      (Prayer.fajr, afterIsha ? tomorrowFajr(pt, DateTime.now()) : pt?.fajr),
      (Prayer.sunrise, pt?.sunrise),
      (Prayer.dhuhr, pt?.dhuhr),
      (Prayer.asr, pt?.asr),
      (Prayer.maghrib, pt?.maghrib),
      (Prayer.isha, pt?.isha),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? ThalabPalette.card(context) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: const Color(0xFF50320A).withValues(alpha: 0.09),
                  blurRadius: 22,
                  offset: const Offset(0, 9),
                ),
              ],
      ),
      child: Row(
        children: [
          for (final e in entries)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 6),
                decoration: BoxDecoration(
                  color: e.$1 == highlighted
                      ? ThalabPalette.accent(context)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _prayerName(e.$1),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: e.$1 == highlighted
                              ? const Color(0xFFFFE3C2)
                              : const Color(0xFF8A6A4F),
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _formatTime(e.$2, withPeriod: false),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.35,
                          fontWeight: FontWeight.w900,
                          color: e.$1 == highlighted
                              ? Colors.white
                              : (isDark
                                    ? FoxBrand.nightInk
                                    : const Color(0xFF241A12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// اتجاه القبلة بالعربي (8 جهات) من الزاوية بالدرجات عن الشمال.
  String _cardinalArabic(double deg) {
    final l10n = AppLocalizations.of(context);
    final names = [
      l10n.rafiqHomeDirN,
      l10n.rafiqHomeDirNE,
      l10n.rafiqHomeDirE,
      l10n.rafiqHomeDirSE,
      l10n.rafiqHomeDirS,
      l10n.rafiqHomeDirSW,
      l10n.rafiqHomeDirW,
      l10n.rafiqHomeDirNW,
    ];
    final norm = ((deg % 360) + 360) % 360;
    return names[((norm + 22.5) / 45).floor() % 8];
  }
}
