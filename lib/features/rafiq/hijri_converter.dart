part of 'hijri_events_screen.dart';

// جزء من نفس مكتبة hijri_events_screen.dart، فالدوال دي أعضاء في
// _HijriEventsScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب المحوّل: اسم القمر، مزامنة الحقول، والاتجاه.
/// اتقصّ من hijri_events_screen.dart زي ما هو، بلا أي تغيير.

extension _HijriConverter on _HijriEventsScreenState {
  String _moonPhaseName(AppLocalizations l10n, int day) => switch (day) {
    <= 2 => l10n.calendarMoonCrescent,
    <= 6 => l10n.calendarMoonWaxingCrescent,
    <= 9 => l10n.calendarMoonFirstQuarter,
    <= 13 => l10n.calendarMoonWaxingGibbous,
    <= 16 => l10n.calendarMoonFull,
    <= 20 => l10n.calendarMoonWaningGibbous,
    <= 23 => l10n.calendarMoonLastQuarter,
    <= 27 => l10n.calendarMoonWaningCrescent,
    _ => l10n.calendarMoonNew,
  };

  void _syncConverterFields() {
    if (_convertFromGregorian) {
      _converterDayController.text = '${_converterGregorian.day}';
      _converterMonthController.text = '${_converterGregorian.month}';
      _converterYearController.text = '${_converterGregorian.year}';
    } else {
      _converterDayController.text = '$_converterHijriDay';
      _converterMonthController.text = '$_converterHijriMonth';
      _converterYearController.text = '$_converterHijriYear';
    }
  }

  void _setConverterDirection(bool fromGregorian) {
    if (_convertFromGregorian == fromGregorian) return;
    Haptics.selectionClick();
    setState(() {
      _convertFromGregorian = fromGregorian;
      _syncConverterFields();
    });
  }

  /// محوّل ميلادي ⇄ هجري بجدول أم القرى كما هو، دون فرق الهلال
  /// اليدوي (ومذكور ذلك صراحة في الواجهة).
  Widget _buildConverterTab() {
    final l10n = AppLocalizations.of(context);
    String formatHijri(int y, int m, int d) =>
        l10n.rafiqHomeHijriDate(d, LocaleFormat.hijriMonthName(l10n, m), y);

    final day = int.tryParse(_converterDayController.text.trim());
    final month = int.tryParse(_converterMonthController.text.trim());
    final year = int.tryParse(_converterYearController.text.trim());
    String? resultMain;
    String? resultSub;
    var valid = day != null && month != null && year != null;
    if (valid && _convertFromGregorian) {
      final date = DateTime(year, month, day);
      valid = date.year == year && date.month == month && date.day == day;
      final h = valid ? HijriDates.gregorianToHijri(date) : null;
      if (h != null) {
        resultMain =
            '${LocaleFormat.weekdayName(l10n, date.weekday)} ${formatHijri(h.year, h.month, h.day)}';
        resultSub = l10n.calendarConverterCorresponds(
          '${LocaleFormat.weekdayName(l10n, date.weekday)} ${_formatGregorian(l10n, date)}',
        );
      } else {
        valid = false;
      }
    } else if (valid) {
      final length = HijriDates.daysInMonth(year, month);
      valid = length != null && day >= 1 && day <= length;
      final g = valid ? HijriDates.hijriToGregorian(year, month, day) : null;
      if (g != null) {
        resultMain =
            '${LocaleFormat.weekdayName(l10n, g.weekday)} ${_formatGregorian(l10n, g)}';
        resultSub = l10n.calendarConverterCorresponds(
          formatHijri(year, month, day),
        );
      } else {
        valid = false;
      }
    }

    Widget dirButton(bool fromGregorian, String label) {
      final selected = _convertFromGregorian == fromGregorian;
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => _setConverterDirection(fromGregorian),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? ThalabPalette.accent(context)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Center(
              child: Text(
                label,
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

    Widget field(String label, TextEditingController controller, int flex) {
      return Expanded(
        flex: flex,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 2, bottom: 6),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: thalabMuted(context),
                ),
              ),
            ),
            SizedBox(
              height: 54,
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: _cardBg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide(
                      color: _isDark ? _borderColor : const Color(0xFFEAD9BD),
                      width: 1.5,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide(
                      color: ThalabPalette.accent(context),
                      width: 1.5,
                    ),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _isDark ? _innerBg : const Color(0xFFF3E7D2),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                dirButton(false, l10n.calendarConverterFromHijri),
                dirButton(true, l10n.calendarConverterFromGregorian),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            field(l10n.hijriConverterDay, _converterDayController, 20),
            const SizedBox(width: 9),
            field(l10n.calendarConverterMonth, _converterMonthController, 25),
            const SizedBox(width: 9),
            field(
              _convertFromGregorian
                  ? l10n.calendarConverterGregorianYear
                  : l10n.hijriConverterYear,
              _converterYearController,
              31,
            ),
          ],
        ),
        const SizedBox(height: 15),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          onPressed: () {
            Haptics.selectionClick();
            setState(() {});
            if (!valid) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.calendarConverterInvalid)),
              );
            }
          },
          child: Text(l10n.calendarConverterConvert),
        ),
        const SizedBox(height: 15),
        Semantics(
          liveRegion: true,
          label: l10n.hijriConverterResult(resultMain ?? '—'),
          child: AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            child: Container(
              key: ValueKey(resultMain),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2E5A45), Color(0xFF17352A)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Text(
                    l10n.calendarConverterResultLabel,
                    style: const TextStyle(
                      color: Color(0xFFCFE3D4),
                      fontSize: 12.5,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      resultMain ?? '—',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        height: 1.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (resultSub != null)
                    Text(
                      resultSub,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFE8F2E9),
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 13),
          child: Text(
            l10n.calendarConverterNote,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.8,
              color: thalabMuted(context),
            ),
          ),
        ),
      ],
    );
  }
}
