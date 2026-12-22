part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// ورقة تخصيص الصلاة (المؤذن/قبل/بعد) وقسم المنبه قبل الفجر.
/// اتقصّ من notifications_hub_screen.dart زي ما هو، بلا أي تغيير.

extension _NotificationsHubPrayerSheet on _NotificationsHubScreenState {
  /// قسم «منبه قبل الفجر» داخل تحرير الفجر فقط: تفعيل، صوت من
  /// ملفات fajr_pre_* الموجودة فعلًا في هذا البناء (قائمة
  /// ديناميكية؛ فارغة بحالة صادقة قبل وصول أي ملف)، قبل الفجر
  /// بكام دقيقة، تكرار ١–٥، مستوى صوت، اهتزاز، احترام الصامت.
  Widget _fajrPreSection(
    AppLocalizations l10n, {
    required FajrPreAlarmSettings draft,
    required List<String> sounds,
    required ValueChanged<FajrPreAlarmSettings> apply,
  }) {
    final theme = Theme.of(context);
    Widget chips<T>({
      required List<T> options,
      required T selected,
      required String Function(T) label,
      required ValueChanged<T> onPick,
    }) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            ChoiceChip(
              label: Text(label(o)),
              selected: o == selected,
              showCheckmark: false,
              selectedColor: const Color(0xFF5B4A8A),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w800,
                color: o == selected ? Colors.white : null,
              ),
              onSelected: (_) {
                Haptics.selectionClick();
                onPick(o);
              },
            ),
        ],
      );
    }

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
      ),
    );

    final minuteOptions = <int>{
      ...FajrPreAlarmSettings.minuteOptions,
      draft.minutesBefore,
    }.toList()..sort();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF5B4A8A).withValues(
              alpha: theme.brightness == Brightness.dark ? 0.32 : 0.12,
            ),
            const Color(0xFFF18A3C).withValues(
              alpha: theme.brightness == Brightness.dark ? 0.20 : 0.10,
            ),
          ],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFF5B4A8A).withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF5B4A8A).withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.alarm_rounded,
                  color: Color(0xFF5B4A8A),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.notifFajrPreTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      l10n.notifFajrPreSub,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              _labelledSwitch(
                label: l10n.notifFajrPreTitle,
                value: draft.enabled,
                notification: true,
                onChanged: (v) => apply(draft.copyWith(enabled: v)),
              ),
            ],
          ),
          const Divider(height: 24),
          if (sounds.isEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.library_music_outlined,
                  size: 18,
                  color: thalabMuted(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.notifFajrPreSound,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.notifFajrPreEmpty,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: thalabMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            _choiceRow(
              label: l10n.notifFajrPreSound,
              value: draft.sound.isEmpty
                  ? l10n.notifFajrPreNoSound
                  : FajrPreAlarmSettings.displayNameFor(
                      draft.sound,
                      arabic: l10n.localeName.startsWith('ar'),
                    ),
              onTap: () async {
                final chosen = await _popupChoice<String>(
                  title: l10n.notifFajrPreChooseSound,
                  subtitle: l10n.notifFajrPreSub,
                  options: [
                    for (final name in sounds)
                      (
                        name,
                        FajrPreAlarmSettings.displayNameFor(
                          name,
                          arabic: l10n.localeName.startsWith('ar'),
                        ),
                        '',
                      ),
                  ],
                  selected: draft.sound,
                  searchable: sounds.length > 6,
                  searchHint: l10n.notifSearchMuezzin,
                  trailingFor: (name) => IconButton(
                    tooltip: _previewing == name
                        ? l10n.notifPreviewStop
                        : l10n.notifPreviewListen,
                    onPressed: () async {
                      await _previewFajrPre(name, draft.volumePct);
                      apply(draft);
                    },
                    icon: Icon(
                      _previewing == name
                          ? Icons.stop_circle_rounded
                          : Icons.play_circle_outline_rounded,
                    ),
                  ),
                );
                if (chosen != null) apply(draft.copyWith(sound: chosen));
              },
            ),
          label(l10n.notifFajrPreMinutes),
          chips<int>(
            options: minuteOptions,
            selected: draft.minutesBefore,
            label: (v) => l10n.notifFajrPreMinutesValue('$v'),
            onPick: (v) => apply(draft.copyWith(minutesBefore: v)),
          ),
          label(l10n.notifFajrPreRepeat),
          chips<int>(
            options: const [1, 2, 3, 4, 5],
            selected: draft.repeatCount,
            label: (v) => '$v×',
            onPick: (v) => apply(draft.copyWith(repeatCount: v)),
          ),
          label('${l10n.notifFajrPreVolume} • ${draft.volumePct}%'),
          Slider(
            value: draft.volumePct.toDouble(),
            min: 0,
            max: 100,
            divisions: 20,
            activeColor: const Color(0xFF5B4A8A),
            label: '${draft.volumePct}%',
            onChanged: (v) => apply(draft.copyWith(volumePct: v.round())),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.notifFajrPreVibrate),
            value: draft.vibrate,
            onChanged: (v) => apply(draft.copyWith(vibrate: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.notifFajrPreRespectSilent),
            subtitle: Text(l10n.notifFajrPreRespectSilentSub),
            value: draft.respectSilent,
            onChanged: (v) => apply(draft.copyWith(respectSilent: v)),
          ),
        ],
      ),
    );
  }

  /// تخصيص صلاة بالمحاكاة v3: ٣ حاجات بس — اختيار المؤذن، تنبيه
  /// قبل الأذان، تنبيه بعد الأذان — وكل اختيار في كارت منبثق.
  /// الحفظ يطبّق، والإلغاء يرمي التعديلات. الفجر وحده فيه تكرار
  /// التنبيه بعد ٥ دقائق.
  Future<void> _openPrayerSheet(AppLocalizations l10n, _PrayerSpec p) async {
    var draftMuezzin = _muezzin[p.key] ?? AdhanSounds.defaultMuezzinFor(p.key);
    // اختيار من مجموعة الفرض الآخر لا يدخل الورقة أصلًا:
    // الفجر يبدأ بمؤذن فجر، وغيره بمؤذن عام (أو الافتراضي).
    if (!MuezzinCatalog.allowedFor(draftMuezzin, p.key)) {
      draftMuezzin = AdhanSounds.defaultMuezzinFor(p.key);
    }
    var draftBefore =
        _before[p.key] ??
        (p.key == 'fajr'
            ? 0
            : RafiqNotificationsService.beforePrayerDefaultMins);
    var draftAfter = _after[p.key] ?? 0;
    var draftFajrSpecial = _fajrSpecial;
    var draftFajrPre = _fajrPre;
    // قائمة أصوات قبل الفجر من موارد هذا البناء فعلًا؛ للفجر
    // فقط، وقبل فتح الورقة حتى تظهر حالتها من أول إطار.
    final fajrPreSounds = p.key == 'fajr'
        ? await RafiqNotificationsService.instance.listFajrPreSounds()
        : const <String>[];
    if (!mounted) return;
    final time = _timesMap()?[p.key];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final arabic = l10n.localeName.startsWith('ar');
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                4,
                18,
                18 + MediaQuery.of(sheetCtx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.notifSheetTitle(_prayerName(l10n, p.key)),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${time == null ? '' : '${_timeLabel(l10n, time.hour, time.minute)} • '}'
                      '${l10n.notifPrayersHint}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _choiceRow(
                      label: l10n.notifMuezzinLabel,
                      value: _nameOf(draftMuezzin),
                      onTap: () async {
                        final bundled = MuezzinCatalog.bundledForPrayer(p.key);
                        final general = bundled
                            .where((e) => !e.fajrOnly)
                            .toList();
                        final fajr = bundled.where((e) => e.fajrOnly).toList();
                        final chosen = await _popupChoice<String>(
                          title: l10n.notifChooseMuezzin,
                          subtitle: l10n.notifChooseMuezzinSub,
                          options: const [],
                          selected: draftMuezzin,
                          searchable: true,
                          searchHint: l10n.notifSearchMuezzin,
                          trailingFor: (id) => IconButton(
                            tooltip: _previewing == id
                                ? l10n.notifPreviewStop
                                : l10n.notifPreviewListen,
                            onPressed: () async {
                              await _previewMuezzin(p.key, id);
                              setSheet(() {});
                            },
                            icon: Icon(
                              _previewing == id
                                  ? Icons.stop_circle_rounded
                                  : Icons.play_circle_outline_rounded,
                            ),
                          ),
                          // فصل تام: للفجر مجموعة مؤذنَي الفجر
                          // فقط (لا مجموعة عامين فارغة ولا
                          // عام واحد)، ولغيره العامون فقط.
                          groups: [
                            if (general.isNotEmpty)
                              (
                                l10n.notifBundledSheikhs,
                                [
                                  for (final e in general)
                                    (
                                      e.id,
                                      e.nameFor(arabic),
                                      e.countryFor(arabic),
                                    ),
                                ],
                              ),
                            if (fajr.isNotEmpty)
                              (
                                l10n.notifFajrSheikhs,
                                [
                                  for (final e in fajr)
                                    (
                                      e.id,
                                      e.nameFor(arabic),
                                      e.countryFor(arabic),
                                    ),
                                ],
                              ),
                            (
                              l10n.notifOwnSound,
                              [
                                (
                                  AdhanSounds.defaultId,
                                  l10n.notifMuezzinDefaultName,
                                  l10n.notifMuezzinDefaultNote,
                                ),
                                for (final u in _userSounds)
                                  (
                                    u.id,
                                    u.name,
                                    l10n.notifUserSoundOptionNote(
                                      _formatSize(l10n, u.bytes),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                        if (chosen != null) {
                          setSheet(() => draftMuezzin = chosen);
                        }
                      },
                    ),
                    // الفجر بلا اختيار تنبيه قبل الأذان (قرار أحمد)؛
                    // يبقى تنبيه بعد وتنبيه الفجر الخاص ومنبّه قبل الفجر.
                    if (p.key != 'fajr') ...[
                      const Divider(height: 1),
                      _choiceRow(
                        label: l10n.notifBeforeLabel,
                        value: draftBefore > 0
                            ? l10n.notifChipBefore('$draftBefore')
                            : l10n.notifChipBeforeOff,
                        onTap: () async {
                          final chosen = await _popupChoice<int>(
                            title: l10n.notifBeforeLabel,
                            subtitle: _prayerName(l10n, p.key),
                            options: [
                              for (final v in _beforeOptions)
                                (
                                  v,
                                  v == 0
                                      ? l10n.notifChipBeforeOff
                                      : l10n.notifChipBefore('$v'),
                                  '',
                                ),
                            ],
                            selected: draftBefore,
                          );
                          if (chosen != null) {
                            setSheet(() => draftBefore = chosen);
                          }
                        },
                      ),
                    ],
                    const Divider(height: 1),
                    _choiceRow(
                      label: l10n.notifAfterLabel,
                      value: draftAfter > 0
                          ? l10n.notifChipAfter('$draftAfter')
                          : l10n.notifChipAfterOff,
                      onTap: () async {
                        final chosen = await _popupChoice<int>(
                          title: l10n.notifAfterLabel,
                          subtitle: _prayerName(l10n, p.key),
                          options: [
                            for (final v in _afterOptions)
                              (
                                v,
                                v == 0
                                    ? l10n.notifChipAfterOff
                                    : l10n.notifChipAfter('$v'),
                                '',
                              ),
                          ],
                          selected: draftAfter,
                        );
                        if (chosen != null) {
                          setSheet(() => draftAfter = chosen);
                        }
                      },
                    ),
                    if (p.key == 'fajr') ...[
                      const Divider(height: 1),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.notifFajrSpecial),
                        subtitle: Text(l10n.notifFajrSpecialSub),
                        // كسائر مفاتيح الإشعارات: الظاهر هو التفضيل
                        // وإذن أندرويد معًا، والتفعيل بلا إذن يطلبه/
                        // يوجّه للإعدادات ولا يُطبَّق قبل المنح.
                        value: _effectiveNotifValue(draftFajrSpecial),
                        onChanged: (v) {
                          if (!v || (_permChecked && _permOk)) {
                            setSheet(() => draftFajrSpecial = v);
                            return;
                          }
                          unawaited(() async {
                            if (await _ensureNotificationPermission()) {
                              setSheet(() => draftFajrSpecial = true);
                            }
                          }());
                        },
                      ),
                      _fajrPreSection(
                        l10n,
                        draft: draftFajrPre,
                        sounds: fajrPreSounds,
                        apply: (v) => setSheet(() => draftFajrPre = v),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ThalabPalette.accent(context),
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () async {
                        setState(() {
                          _muezzin[p.key] = draftMuezzin;
                          _before[p.key] = p.key == 'fajr' ? 0 : draftBefore;
                          _after[p.key] = draftAfter;
                          _fajrSpecial = draftFajrSpecial;
                          if (p.key == 'fajr') _fajrPre = draftFajrPre;
                        });
                        await _save(
                          'prayer_muezzin_${p.key}',
                          draftMuezzin,
                          resync: false,
                        );
                        await _save(
                          'prayer_notif_${p.key}_before',
                          p.key == 'fajr' ? 0 : draftBefore,
                          resync: false,
                        );
                        await _save(
                          'prayer_notif_${p.key}_after',
                          draftAfter,
                          resync: false,
                        );
                        if (p.key == 'fajr') {
                          // حفظ فعلي كامل ثم إعادة جدولة واحدة في
                          // الحفظ الأخير أدناه (resync).
                          final prefs = await SharedPreferences.getInstance();
                          await draftFajrPre.save(prefs);
                        }
                        await _save('notif_fajr_special', draftFajrSpecial);
                        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      },
                      child: Text(
                        l10n.notifSavePrayer(_prayerName(l10n, p.key)),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => Navigator.pop(sheetCtx),
                      child: Text(l10n.commonCancel),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }
}
