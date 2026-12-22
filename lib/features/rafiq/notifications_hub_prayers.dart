part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب الصلوات: بطاقة كل صلاة وتطبيق إعداد صلاة على الكل.
/// اتقصّ من notifications_hub_screen.dart زي ما هو، بلا أي تغيير.

extension _NotificationsHubPrayers on _NotificationsHubScreenState {
  /// سطر صلاة داخل بطاقة الصلوات المجموعة: الصلوات الخمس
  /// بالحجم نفسه تمامًا (الفجر ليس أكبر ولا ملوّنًا أكثر)،
  /// أيقونة هادئة، الاسم والوقت، ملخص واحد (المؤذن • قبل •
  /// بعد، والفجر بلا «قبل»)، والمفتاح. الضغط على السطر نفسه
  /// يفتح التخصيص — بلا قلم وبلا زر إضافي يزحم السطر.
  Widget _prayerCard(AppLocalizations l10n, int index, _PrayerSpec p) {
    final on = _adhan[p.key] == true;
    final isNext = _nextPrayerKey() == p.key;
    final muezzins = _muezzinOptions(l10n, p.key);
    final currentMuezzin = muezzins.any((m) => m.id == _muezzin[p.key])
        ? _muezzin[p.key]!
        : muezzins.first.id;
    final before = _before[p.key] ?? 0;
    final after = _after[p.key] ?? 0;
    final time = _timesMap()?[p.key];
    final isFajr = p.key == 'fajr';

    return FadeSlideIn(
      delay: ThalabMotion.reduced(context)
          ? Duration.zero
          : Duration(milliseconds: 40 + index * 40),
      child: Semantics(
        button: true,
        label: l10n.notifSheetTitle(_prayerName(l10n, p.key)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            Haptics.selectionClick();
            _openPrayerSheet(l10n, p);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.color.withValues(alpha: on ? 0.16 : 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(p.icon, color: p.color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              time == null
                                  ? _prayerName(l10n, p.key)
                                  : '${_prayerName(l10n, p.key)} • '
                                        '${_timeLabel(l10n, time.hour, time.minute)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                          if (isNext && on) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: p.color,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                l10n.notifNextBadge,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_nameOf(currentMuezzin)} • '
                        '${isFajr
                            ? ''
                            : before > 0
                            ? '${l10n.notifChipBefore('$before')} • '
                            : '${l10n.notifChipBeforeOff} • '}'
                        '${after > 0 ? l10n.notifChipAfter('$after') : l10n.notifChipAfterOff}',
                        // سطران عند الحاجة بدل قصّ اسم المؤذن الطويل.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: thalabMuted(context),
                        ),
                      ),
                      if (isFajr) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(
                              Icons.alarm_rounded,
                              size: 14,
                              color: _fajrPre.enabled
                                  ? p.color
                                  : thalabMuted(context),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                !_fajrPre.enabled
                                    ? l10n.notifFajrPreSummaryOff
                                    : _fajrPre.sound.isEmpty
                                    ? l10n.notifFajrPreSummaryNoSound
                                    : l10n.notifFajrPreSummaryOn(
                                        '${_fajrPre.minutesBefore}',
                                        FajrPreAlarmSettings.displayNameFor(
                                          _fajrPre.sound,
                                          arabic: l10n.localeName.startsWith(
                                            'ar',
                                          ),
                                        ),
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _fajrPre.enabled
                                      ? p.color
                                      : thalabMuted(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                _labelledSwitch(
                  label: l10n.notifPrayerAdhanSemantics(
                    _prayerName(l10n, p.key),
                  ),
                  value: on,
                  notification: true,
                  onChanged: (v) {
                    setState(() => _adhan[p.key] = v);
                    _save('prayer_notif_${p.key}_adhan', v);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// تطبيق إعداد صلاة واحدة (المؤذن/قبل/بعد) على الكل، بفصل
  /// المجموعتين: مؤذن عام لا يُنسخ للفجر ومؤذن فجر لا يُنسخ
  /// لغيره (يبقى اختيار تلك الصلاة كما هو)، و«قبل» لا يُنسخ
  /// للفجر أبدًا.
  Future<void> _applyPrayerToAll(_PrayerSpec source) async {
    for (final p in _prayers) {
      if (p.key == source.key) continue;
      // لا نسخ بين المجموعتين في أي اتجاه؛ يبقى اختيارها كما هو.
      final sourceMuezzin =
          _muezzin[source.key] ?? AdhanSounds.defaultMuezzinFor(source.key);
      if (MuezzinCatalog.allowedFor(sourceMuezzin, p.key)) {
        _muezzin[p.key] = sourceMuezzin;
      }
      // الفجر بلا تنبيه قبل: لا يُنسخ إليه قبلُ غيره أبدًا.
      _before[p.key] = p.key == 'fajr' ? 0 : (_before[source.key] ?? 0);
      _after[p.key] = _after[source.key] ?? 0;
      await _save('prayer_muezzin_${p.key}', _muezzin[p.key]!, resync: false);
      await _save(
        'prayer_notif_${p.key}_before',
        _before[p.key]!,
        resync: false,
      );
      await _save('prayer_notif_${p.key}_after', _after[p.key]!, resync: false);
    }
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
    _diagStale = true;
    if (mounted) setState(() {});
  }

  Widget _prayersTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          l10n.notifPrayersSection,
          l10n.notifSummaryMuezzinBeforeAfter,
        ),
        // الخمس في بطاقة واحدة بسطور متساوية مفصولة بخطوط خفيفة.
        _groupedCard([
          for (var i = 0; i < _prayers.length; i++)
            _prayerCard(l10n, i, _prayers[i]),
        ]),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
              side: const BorderSide(color: Color(0xFFB83A18)),
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () => _applyPrayerToAll(
              _prayers.firstWhere((p) => p.key == 'maghrib'),
            ),
            child: Text(
              l10n.notifApplyMaghrib,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.notifPrayersHint,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: thalabMuted(context)),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.notifSoundsDesignNote,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: thalabMuted(context)),
        ),
      ],
    );
  }
}
