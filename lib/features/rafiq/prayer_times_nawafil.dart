part of 'prayer_times_screen.dart';

// جزء من نفس مكتبة prayer_times_screen.dart، فالدوال دي أعضاء في
// _PrayerTimesScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// كارت النوافل وكارت النفل الواحد.
/// اتقصّت من prayer_times_screen.dart زي ما هي، بلا أي تغيير.

extension _PrayerTimesNawafil on _PrayerTimesScreenState {
  /// نوافل ملوّنة لا بيضاء: ضحى ذهبية ووتر كحلي جنب بعض، وقيام ليل بنفسجي عريض.
  Widget _buildNawafil(PrayerTimes? pt) {
    final l10n = AppLocalizations.of(context);
    final duhaStart = pt?.sunrise.add(const Duration(minutes: 20));
    final duhaEnd = pt?.dhuhr.subtract(const Duration(minutes: 15));
    DateTime? lastThirdNight;
    if (pt != null) {
      final nextFajr = tomorrowFajr(pt, DateTime.now());
      final nightDuration = nextFajr.difference(pt.maghrib);
      lastThirdNight = nextFajr.subtract(
        Duration(minutes: (nightDuration.inMinutes / 3).round()),
      );
    }
    return FadeSlideIn(
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _naflCard(
                    l10n.prayerNaflDuha,
                    l10n.prayerNaflDuhaSub,
                    '${formatPrayerTime(l10n, duhaStart)} – '
                    '${formatPrayerTime(l10n, duhaEnd)}',
                    Icons.wb_sunny_rounded,
                    const [Color(0xFFFFE3B3), Color(0xFFFFF3D6)],
                    const Color(0xFF9A6A12),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _naflCard(
                    l10n.prayerNaflWitr,
                    l10n.prayerNaflWitrSub,
                    '${formatPrayerTime(l10n, pt?.isha)} – '
                    '${formatPrayerTime(l10n, pt == null ? null : tomorrowFajr(pt, DateTime.now()))}',
                    Icons.bedtime_rounded,
                    const [Color(0xFF101A33), Color(0xFF1E2A4A)],
                    const Color(0xFFBFD3FF),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _naflCard(
            l10n.prayerNaflQiyam,
            l10n.prayerNaflQiyamSub,
            l10n.prayerNaflStartsAt(formatPrayerTime(l10n, lastThirdNight)),
            Icons.nights_stay_rounded,
            const [Color(0xFF3B2A5C), Color(0xFF5B3A8A)],
            const Color(0xFFE3D6FF),
            wide: true,
          ),
        ],
      ),
    );
  }

  Widget _naflCard(
    String title,
    String subtitle,
    String window,
    IconData icon,
    List<Color> gradient,
    Color accent, {
    bool wide = false,
  }) {
    final dark = gradient.first.computeLuminance() < 0.25;
    final fg = dark ? Colors.white : const Color(0xFF241A12);
    return Container(
      width: wide ? double.infinity : null,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: fg,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            window,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.45,
              color: dark ? Colors.white70 : const Color(0xFF6B5540),
            ),
          ),
        ],
      ),
    );
  }
}
