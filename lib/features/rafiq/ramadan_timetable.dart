part of 'ramadan_mode_screen.dart';

// جزء من نفس مكتبة ramadan_mode_screen.dart، فالدوال دي أعضاء في
// _RamadanModeScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// كارت الجدول وصفوفه وكارت المصدر.
/// اتقصّ من ramadan_mode_screen.dart زي ما هو، بلا أي تغيير.

extension _RamadanTimetable on _RamadanModeScreenState {
  /// إمساكية الشهر كاملة من حساب المواقيت نفسه.
  Widget _timetableCard(AppLocalizations l10n, int dayNo, int monthLength) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => setState(() => _showTimetable = !_showTimetable),
              icon: Icon(
                _showTimetable
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
              ),
              label: Text(
                _showTimetable
                    ? l10n.ramadanTimetableHide
                    : l10n.ramadanTimetableShow(monthLength),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          if (_showTimetable) ...[
            const SizedBox(height: 8),
            for (final row in _timetable)
              _timetableRow(l10n, row, row.day == dayNo),
          ],
        ],
      ),
    );
  }

  Widget _timetableRow(AppLocalizations l10n, RamadanDayRow row, bool isToday) {
    final imsak = _fmt(row.imsak);
    final iftar = _fmt(row.iftar);
    return Semantics(
      label: l10n.ramadanRowSemantics(
        row.day,
        _fmtDate(row.date),
        imsak,
        iftar,
      ),
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            color: isToday
                ? ThalabPalette.accent(context).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.ramadanTimetableDay(row.day, _fmtDate(row.date)) +
                      (isToday ? ' • ${l10n.ramadanToday}' : ''),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isToday ? FontWeight.w900 : FontWeight.w600,
                  ),
                ),
              ),
              Text(
                imsak,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.accentReadable(context),
                ),
              ),
              const SizedBox(width: 14),
              Text(
                iftar,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.accentSecondary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// توثيق صريح للمستخدم: مصدر التاريخ والمواعيد وحدود دقّتهما.
  Widget _sourceCard(AppLocalizations l10n, int monthLength) {
    final offsetText = _hijriOffset > 0 ? '+$_hijriOffset' : '$_hijriOffset';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ramadanSourceTitle,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.ramadanSourceBody(monthLength, offsetText, _methodLabel(l10n)),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: thalabMuted(context),
            ),
          ),
          if (_usingDefaultLocation) ...[
            const SizedBox(height: 8),
            Text(
              l10n.ramadanSourceDefaultLocation,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                fontWeight: FontWeight.w700,
                color: ThalabPalette.accentReadable(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
