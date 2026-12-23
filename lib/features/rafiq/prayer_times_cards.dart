part of 'prayer_times_screen.dart';

// جزء من نفس مكتبة prayer_times_screen.dart، فالدوال دي أعضاء في
// _PrayerTimesScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// كروت التاريخ والرواتب وعنوان القسم وسطر الموقع وكشف طريقة الحساب.
/// اتقصّت من prayer_times_screen.dart زي ما هي، بلا أي تغيير.

extension _PrayerTimesCards on _PrayerTimesScreenState {
  Widget _dateCard(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: ThalabPalette.readable(
              context,
              ThalabPalette.accent(context),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  /// السنن الرواتب: حلقة ١٢ ونقاط التوزيع، بلا سجل «صليت» (تحديث معتمد).
  Widget _rawatibCard(AppLocalizations l10n) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            height: 74,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: 1,
                    strokeWidth: 8,
                    backgroundColor: Color(0x26B83A18),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      ThalabPalette.accentReadable(context),
                    ),
                  ),
                ),
                // «١٢ ركعة» داخل الحلقة مضبوطة: حشو يتجاوز سمك
                // الحلقة وتصغير تلقائي فلا يخرج النص عن الدائرة.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      l10n.prayerRawatibCount,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.prayerRawatibTitle,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (var i = 0; i < 12; i++)
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: ThalabPalette.readable(
                            context,
                            ThalabPalette.accent(context),
                          ).withValues(alpha: 0.35 + (i % 4) * 0.15),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.prayerRawatibHadith,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.55,
                    color: thalabMuted(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon, {Key? key}) {
    return Padding(
      key: key,
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 12),
      child: Row(
        children: [
          Icon(
            icon,
            color: ThalabPalette.readable(
              context,
              ThalabPalette.accent(context),
            ),
            size: 18,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
                color: _textColor,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    ThalabPalette.accent(context).withValues(alpha: 0.35),
                    ThalabPalette.accent(context).withValues(alpha: 0.0),
                  ],
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------- الواجهة الجديدة -----------------------------

  Widget _locationRow() {
    final l10n = AppLocalizations.of(context);
    final displayLabel = resolveLocationLabel(l10n, _locationLabel);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: l10n.prayerPickLocationSemantics(displayLabel),
            child: GestureDetector(
              onTap: _openLocationSelectorSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      size: 18,
                      color: ThalabPalette.accentReadable(context),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      l10n.prayerChange,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: ThalabPalette.accentReadable(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
