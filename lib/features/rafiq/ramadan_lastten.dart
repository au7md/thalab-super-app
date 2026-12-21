part of 'ramadan_mode_screen.dart';

// جزء من نفس مكتبة ramadan_mode_screen.dart، فالدوال دي أعضاء في
// _RamadanModeScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب العشر الأواخر وبرنامج الليالي.
/// اتقصّ من ramadan_mode_screen.dart زي ما هو، بلا أي تغيير.

extension _RamadanLastTen on _RamadanModeScreenState {
  List<Widget> _lastTenTab(AppLocalizations l10n, int dayNo, int monthLength) {
    final inTen = dayNo >= 21;
    final nightDesc = _selectedNight == 21
        ? l10n.ramadanNightFirst
        : _selectedNight.isOdd
        ? l10n.ramadanNightOddDesc
        : l10n.ramadanNightEvenDesc;
    return [
      _hero(
        icon: Icons.nightlight_round,
        title: l10n.ramadanTabLastTen,
        sub: inTen
            ? l10n.ramadanLastTenNow(dayNo)
            : l10n.ramadanLastTenStartsIn(21 - dayNo),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.ramadanNightsTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.ramadanLastTenSub,
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 5,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.82,
              children: [
                for (var night = 21; night <= monthLength; night++)
                  Semantics(
                    button: true,
                    selected: _selectedNight == night,
                    label: l10n.ramadanNightLabel(night),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => _selectedNight = night),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: night.isOdd
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFF2A2F52),
                                    Color(0xFF4A3568),
                                  ],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                )
                              : null,
                          color: night.isOdd ? null : _cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _selectedNight == night
                                ? ThalabPalette.readable(
                                    context,
                                    ThalabPalette.accent(context),
                                  )
                                : _borderColor,
                            width: _selectedNight == night ? 2.5 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$night',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: night.isOdd
                                    ? const Color(0xFFFFE9B8)
                                    : thalabMuted(context),
                              ),
                            ),
                            Text(
                              night == monthLength
                                  ? l10n.ramadanNightFinal
                                  : night.isOdd
                                  ? l10n.ramadanNightOdd
                                  : l10n.ramadanNightEven,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: night.isOdd
                                    ? const Color(0xFFE8D9BD)
                                    : thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              nightDesc,
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration,
        child: Column(
          children: [
            Text(
              l10n.ramadanQadrDuaTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Text(
              '«${l10n.ramadanQadrDua}»',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.ramadanQadrDuaSource,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: const Color(0xFF8A5A1D),
                  side: BorderSide(color: _borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: l10n.ramadanQadrDua),
                  );
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.ramadanDuaCopied)),
                  );
                },
                child: Text(
                  l10n.ramadanCopyDua,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.ramadanNightProgram,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            for (final (key, title) in <(String, String)>[
              ('qiyam', l10n.ramadanProgramQiyam),
              ('wird', l10n.ramadanProgramWird),
              ('dua', l10n.ramadanProgramDua),
              ('sadaqa', l10n.ramadanProgramSadaqa),
            ])
              _programCheck(key, title),
            const SizedBox(height: 6),
            _alertRow(
              l10n.ramadanSadaqaReminder,
              l10n.ramadanSadaqaReminderSub(_fmt(DateTime(2026, 1, 1, 21))),
              _sadaqaReminder,
              (v) => _saveAlert(
                'ramadan_sadaqa_reminder',
                v,
                (x) => _sadaqaReminder = x,
              ),
              divider: false,
            ),
          ],
        ),
      ),
    ];
  }

  Widget _programCheck(String key, String title) {
    final done = _programDone.contains(key);
    return Semantics(
      button: true,
      selected: done,
      label: title,
      child: InkWell(
        onTap: () async {
          // التعليم لليلة المختارة نفسها لا ليوم اليوم مهما كانت.
          final night = _selectedNight;
          setState(() {
            final done = _programByNight.putIfAbsent(night, () => {});
            if (!done.remove(key)) done.add(key);
          });
          final prefs = await SharedPreferences.getInstance();
          await prefs.setStringList(
            'ramadan_program_${_programYear}_$night',
            (_programByNight[night] ?? const <String>{}).toList()..sort(),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: _borderColor)),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: done ? const Color(0xFF2E9E62) : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: done ? Colors.transparent : const Color(0xFFD8BE8E),
                    width: 2,
                  ),
                ),
                child: done
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 17,
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
