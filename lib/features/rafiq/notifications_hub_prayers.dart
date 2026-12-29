part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب الصلوات: بطاقة مستقلة لكل صلاة (قلم بجوار المفتاح
/// وشرائح تعرض كل إعدادها) وتطبيق إعداد صلاة على الكل.
/// المنطق والمفاتيح كما هي؛ هذا تنظيم بصري فقط.

extension _NotificationsHubPrayers on _NotificationsHubScreenState {
  /// بطاقة صلاة مستقلة هادئة تعرض كل شيء من نظرة واحدة:
  /// الاسم والوقت وشارة «الجاي»، والقلم بجوار مفتاح التفعيل
  /// مباشرة لفتح تخصيصها، وشرائح المؤذن وتنبيهَي قبل/بعد
  /// (ومنبّه قبل الفجر للفجر بدل «قبل»). الضغط على البطاقة
  /// نفسها يفتح التخصيص أيضًا كما كان؛ المفتاح وحده يشغّل
  /// الأذان أو يوقفه دون دخول. الصلوات الخمس بالحجم نفسه.
  Widget _prayerCard(AppLocalizations l10n, int index, _PrayerSpec p) {
    final on = _adhan[p.key] == true;
    final isNext = _nextPrayerKey() == p.key;
    final muezzins = _muezzinOptions(l10n, p.key);
    final currentMuezzin = muezzins.any((m) => m.id == _muezzin[p.key])
        ? _muezzin[p.key]!
        : muezzins.first.id;
    final before = _before[p.key] ?? 0;
    final after = _after[p.key] ?? 0;
    final adhkarOn = _prayerAdhkar[p.key] ?? true;
    final adhkarMins =
        _prayerAdhkarMins[p.key] ??
        RafiqNotificationsService.afterPrayerDefaultMins;
    final time = _timesMap()?[p.key];
    final isFajr = p.key == 'fajr';
    final fajrPreLabel = !_fajrPre.enabled
        ? l10n.notifFajrPreSummaryOff
        : _fajrPre.sound.isEmpty
        ? l10n.notifFajrPreSummaryNoSound
        : l10n.notifFajrPreSummaryOn(
            '${_fajrPre.minutesBefore}',
            FajrPreAlarmSettings.displayNameFor(
              _fajrPre.sound,
              arabic: l10n.localeName.startsWith('ar'),
            ),
          );

    return FadeSlideIn(
      delay: ThalabMotion.reduced(context)
          ? Duration.zero
          : Duration(milliseconds: 40 + index * 40),
      child: _card(
        padding: EdgeInsets.zero,
        bottomMargin: 10,
        borderColor: isNext && on ? p.color.withValues(alpha: 0.45) : null,
        child: Semantics(
          button: true,
          label: l10n.notifSheetTitle(_prayerName(l10n, p.key)),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              Haptics.selectionClick();
              _openPrayerSheet(l10n, p);
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Opacity(
                        opacity: on ? 1 : 0.55,
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: p.color.withValues(alpha: on ? 0.16 : 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(p.icon, color: p.color, size: 21),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Opacity(
                          opacity: on ? 1 : 0.6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      _prayerName(l10n, p.key),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15.5,
                                        height: 1.35,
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
                              if (time != null)
                                Text(
                                  _timeLabel(l10n, time.hour, time.minute),
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    fontWeight: FontWeight.w800,
                                    color: thalabMuted(context),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      _pencilButton(
                        label: l10n.notifSheetTitle(_prayerName(l10n, p.key)),
                        color: p.color,
                        onTap: () {
                          Haptics.selectionClick();
                          _openPrayerSheet(l10n, p);
                        },
                      ),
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
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _infoChip(
                        icon: Icons.person_rounded,
                        label: _nameOf(currentMuezzin),
                        color: p.color,
                        muted: !on,
                      ),
                      if (!isFajr)
                        _infoChip(
                          icon: Icons.notifications_active_rounded,
                          label: before > 0
                              ? l10n.notifChipBefore('$before')
                              : l10n.notifChipBeforeOff,
                          color: p.color,
                          muted: !on || before == 0,
                        ),
                      _infoChip(
                        icon: Icons.timer_rounded,
                        label: after > 0
                            ? l10n.notifChipAfter('$after')
                            : l10n.notifChipAfterOff,
                        color: p.color,
                        muted: !on || after == 0,
                      ),
                      // أذكار بعد هذه الصلاة بحالها ودقائقها،
                      // وتُضبط من تخصيص الصلاة نفسها.
                      _infoChip(
                        icon: Icons.self_improvement_rounded,
                        label: adhkarOn
                            ? '${l10n.notifAfterPrayer} • '
                                  '${l10n.notifChipAfter('$adhkarMins')}'
                            : l10n.notifAfterPrayer,
                        color: p.color,
                        muted: !adhkarOn,
                      ),
                      if (isFajr)
                        _infoChip(
                          icon: Icons.alarm_rounded,
                          label: fajrPreLabel,
                          color: p.color,
                          muted: !on || !_fajrPre.enabled,
                        ),
                      if (!on)
                        _infoChip(
                          icon: Icons.volume_off_rounded,
                          label: l10n.notifAdhanOff,
                          color: p.color,
                          muted: true,
                        ),
                    ],
                  ),
                ],
              ),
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
      // أذكار بعد الصلاة تُنسخ لغير الفجر كما يقول الزر
      // «عدا الفجر»؛ إعداد الفجر يبقى كما ضبطه وحده.
      if (p.key != 'fajr') {
        _prayerAdhkar[p.key] = _prayerAdhkar[source.key] ?? true;
        _prayerAdhkarMins[p.key] =
            _prayerAdhkarMins[source.key] ??
            RafiqNotificationsService.afterPrayerDefaultMins;
      }
      await _save('prayer_muezzin_${p.key}', _muezzin[p.key]!, resync: false);
      await _save(
        'prayer_notif_${p.key}_before',
        _before[p.key]!,
        resync: false,
      );
      await _save('prayer_notif_${p.key}_after', _after[p.key]!, resync: false);
      if (p.key != 'fajr') {
        await _save(
          RafiqNotificationsService.afterPrayerEnabledKey(p.key),
          _prayerAdhkar[p.key]!,
          resync: false,
        );
        await _save(
          RafiqNotificationsService.afterPrayerMinsKey(p.key),
          _prayerAdhkarMins[p.key]!,
          resync: false,
        );
      }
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
        // كل صلاة بطاقتها المستقلة بالحجم نفسه، بلا بطاقة
        // مجموعة تخفي تفاصيلها في سطر واحد مزدحم.
        for (var i = 0; i < _prayers.length; i++)
          _prayerCard(l10n, i, _prayers[i]),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
              side: BorderSide(
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accent(context),
                ).withValues(alpha: 0.55),
              ),
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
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
