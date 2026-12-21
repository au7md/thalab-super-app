part of 'ramadan_mode_screen.dart';

// جزء من نفس مكتبة ramadan_mode_screen.dart، فالدوال دي أعضاء في
// _RamadanModeScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب الختمة: الأجزاء والخطة.
/// اتقصّ من ramadan_mode_screen.dart زي ما هو، بلا أي تغيير.

extension _RamadanKhatma on _RamadanModeScreenState {
  List<Widget> _khatmaTab(AppLocalizations l10n) {
    final done = _juzDone.length;
    final remaining = 30 - done;
    final percent = (done * 100 / 30).round();
    final daysToFinish = remaining == 0 ? 0 : (remaining / _planPerDay).ceil();
    final currentJuz = () {
      for (var j = 1; j <= 30; j++) {
        if (!_juzDone.contains(j)) return j;
      }
      return 30;
    }();
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration,
        child: Column(
          children: [
            const Icon(
              Icons.menu_book_rounded,
              color: Color(0xFFC96A12),
              size: 30,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.ramadanEntryKhatma,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              '${l10n.ramadanKhatmaProgress(done, 30)} • '
              '${l10n.ramadanKhatmaRemaining(remaining)}',
              style: TextStyle(color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: done / 30,
                minHeight: 9,
                backgroundColor: ThalabPalette.border(context),
                valueColor: const AlwaysStoppedAnimation(Color(0xFFE86A17)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.ramadanKhatmaPercent(percent),
              style: const TextStyle(fontWeight: FontWeight.w800),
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
              l10n.ramadanJuzGridTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.ramadanKhatmaTapHint,
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 6,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 7,
              crossAxisSpacing: 7,
              children: [
                for (var j = 1; j <= 30; j++)
                  Semantics(
                    button: true,
                    selected: _juzDone.contains(j),
                    label: l10n.mushafJuzTitle(j),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _toggleJuz(j),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: _juzDone.contains(j)
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFF2E9E62),
                                    Color(0xFF1F7A49),
                                  ],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                )
                              : null,
                          color: _juzDone.contains(j) ? null : _cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: j == currentJuz && !_juzDone.contains(j)
                                ? ThalabPalette.readable(
                                    context,
                                    ThalabPalette.accent(context),
                                  )
                                : _borderColor,
                            width: j == currentJuz && !_juzDone.contains(j)
                                ? 2
                                : 1,
                          ),
                        ),
                        child: _juzDone.contains(j)
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 18,
                              )
                            : Text(
                                '$j',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: j == currentJuz
                                      ? const Color(0xFFC96A12)
                                      : thalabMuted(context),
                                ),
                              ),
                      ),
                    ),
                  ),
              ],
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
              l10n.ramadanPlanTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.ramadanPlanLine(
                _planPerDay == 1 ? l10n.ramadanPlanOne : l10n.ramadanPlanTwo,
                daysToFinish,
              ),
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _planChip(l10n.ramadanPlanOne, 1)),
                const SizedBox(width: 8),
                Expanded(child: _planChip(l10n.ramadanPlanTwo, 2)),
              ],
            ),
            const SizedBox(height: 8),
            _alertRow(
              l10n.ramadanWirdReminder,
              l10n.ramadanWirdReminderSub(
                _fmt(DateTime(2026, 1, 1, _wirdHour, _wirdMin)),
              ),
              _wirdReminder,
              (v) async {
                setState(() => _wirdReminder = v);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('notif_quran_wird', v);
                // لا نكتب فوق وقت ورد اختاره المستخدم في مركز
                // الإشعارات؛ التفعيل هنا يبدّل المفتاح فقط.
                RafiqNotificationsService.instance
                    .requestResyncFromSavedLocation();
              },
              divider: false,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
            minimumSize: const Size(0, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: _openMushaf,
          child: Text(
            l10n.ramadanCompleteWird,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    ];
  }

  Widget _planChip(String label, int perDay) {
    final selected = _planPerDay == perDay;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: () => _setPlan(perDay),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? ThalabPalette.accent(context) : _cardBg,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? Colors.transparent : _borderColor,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: selected
                  ? ThalabPalette.onAccent(context)
                  : thalabMuted(context),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleJuz(int juz) async {
    final year = _hijriNow(_hijriOffset).hYear;
    setState(() {
      if (!_juzDone.remove(juz)) _juzDone.add(juz);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'ramadan_juz_done_$year',
      _juzDone.map((j) => '$j').toList()..sort(),
    );
  }

  Future<void> _setPlan(int perDay) async {
    setState(() => _planPerDay = perDay);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('ramadan_khatma_plan', perDay);
  }

  // تبويب العشر الأواخر
}
