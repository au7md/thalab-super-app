part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// ورقة تخصيص الصلاة: رأس بالصلاة ووقتها، ثم المؤذن وقبل
/// وبعد في بطاقة مجمّعة منظمة، وقسم المنبه قبل الفجر للفجر
/// وحده. الحفظ يطبّق والإلغاء يرمي؛ المنطق والمفاتيح كما هي.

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
    // سطح هادئ واحد بتدرّج خفيف من لون الفجر، بلا إطار
    // سميك ينافس بطاقة الأقسام فوقه.
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: const Color(
          0xFF5B4A8A,
        ).withValues(alpha: theme.brightness == Brightness.dark ? 0.22 : 0.07),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFF5B4A8A).withValues(alpha: 0.25),
        ),
      ),
      // Material شفاف فوق السطح المزخرف: SwitchListTile تحتاج
      // سلف Material لرسم الحبر، وإلا assertion DecoratedBox.
      child: Material(
        type: MaterialType.transparency,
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
                          fontSize: 15.5,
                          height: 1.35,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        l10n.notifFajrPreSub,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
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
            const Divider(height: 18),
            if (sounds.isEmpty)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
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
                icon: Icons.library_music_outlined,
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
            // الدقائق بخطوات مدمجة: العنوان في سطر والخطوات
            // تحته متمركزة عند الضيق/الخط الكبير، وفي سطر
            // واحد عند الاتساع — نفس القيم والجدولة تمامًا.
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final idx = minuteOptions.indexOf(draft.minutesBefore);
                  final stepper = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: const ValueKey('fajr_pre_minutes_down'),
                        tooltip: l10n.notifFajrPreMinutes,
                        onPressed: idx <= 0
                            ? null
                            : () {
                                Haptics.selectionClick();
                                apply(
                                  draft.copyWith(
                                    minutesBefore: minuteOptions[idx - 1],
                                  ),
                                );
                              },
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      Container(
                        constraints: const BoxConstraints(minWidth: 92),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF5B4A8A),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.notifFajrPreMinutesValue(
                            '${draft.minutesBefore}',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('fajr_pre_minutes_up'),
                        tooltip: l10n.notifFajrPreMinutes,
                        onPressed: idx >= minuteOptions.length - 1
                            ? null
                            : () {
                                Haptics.selectionClick();
                                apply(
                                  draft.copyWith(
                                    minutesBefore: minuteOptions[idx + 1],
                                  ),
                                );
                              },
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  );
                  final title = Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 19,
                        color: Color(0xFF5B4A8A),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.notifFajrPreMinutes,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.35,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  );
                  final stacked =
                      constraints.maxWidth < 360 ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.15;
                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        title,
                        const SizedBox(height: 4),
                        Center(child: stepper),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: title),
                      stepper,
                    ],
                  );
                },
              ),
            ),
            // رأس خيارات إضافية مخصص داخل البطاقة بحواف
            // موحدة مع باقي الصفوف، لا ExpansionTile بحواف
            // صفرية كان عنوانه طالعًا بره البطاقة (حكم هاتف
            // أحمد 2027-01-01).
            StatefulBuilder(
              builder: (context, setAdvanced) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: 18),
                    InkWell(
                      key: const ValueKey('fajr_pre_advanced_options'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Haptics.selectionClick();
                        setAdvanced(
                          () => _fajrPreAdvancedOpen = !_fajrPreAdvancedOpen,
                        );
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF5B4A8A)
                                      .withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.tune_rounded,
                                  size: 18,
                                  color: Color(0xFF5B4A8A),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.notifFajrPreAdvanced,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 1.35,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              AnimatedRotation(
                                turns: _fajrPreAdvancedOpen ? 0.5 : 0,
                                duration: const Duration(milliseconds: 220),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 22,
                                  color: thalabMuted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 240),
                      crossFadeState: _fajrPreAdvancedOpen
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox(width: double.infinity),
                      secondChild: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          label(l10n.notifFajrPreRepeat),
                          chips<int>(
                            options: const [1, 2, 3, 4, 5],
                            selected: draft.repeatCount,
                            label: (v) => '$v×',
                            onPick: (v) =>
                                apply(draft.copyWith(repeatCount: v)),
                          ),
                          label(
                            '${l10n.notifFajrPreVolume} • ${draft.volumePct}%',
                          ),
                          Slider(
                            value: draft.volumePct.toDouble(),
                            min: 0,
                            max: 100,
                            divisions: 20,
                            activeColor: const Color(0xFF5B4A8A),
                            label: '${draft.volumePct}%',
                            onChanged: (v) =>
                                apply(draft.copyWith(volumePct: v.round())),
                          ),
                          _switchRow(
                            icon: Icons.vibration_rounded,
                            accentColor: const Color(0xFF5B4A8A),
                            title: l10n.notifFajrPreVibrate,
                            value: draft.vibrate,
                            onChanged: (v) => apply(draft.copyWith(vibrate: v)),
                          ),
                          _switchRow(
                            icon: Icons.volume_off_rounded,
                            accentColor: const Color(0xFF5B4A8A),
                            title: l10n.notifFajrPreRespectSilent,
                            subtitle: l10n.notifFajrPreRespectSilentSub,
                            value: draft.respectSilent,
                            onChanged: (v) =>
                                apply(draft.copyWith(respectSilent: v)),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// تخصيص صلاة واحدة منظم في أقسام واضحة: المؤذن وتنبيه
  /// قبل وتنبيه بعد في بطاقة مجمّعة، وكل اختيار في كارت
  /// منبثق. الفجر وحده بلا «قبل» وفيه تنبيهه الخاص وقسم
  /// منبّه قبل الفجر. الحفظ يطبّق والإلغاء يرمي التعديلات.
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
    var draftAdhkar = _prayerAdhkar[p.key] ?? true;
    var draftAdhkarMins =
        _prayerAdhkarMins[p.key] ??
        RafiqNotificationsService.afterPrayerDefaultMins;
    var draftFajrSpecial = _fajrSpecial;
    var draftFajrPre = _fajrPre;
    // قائمة أصوات قبل الفجر من موارد هذا البناء فعلًا؛ للفجر
    // فقط، وقبل فتح الورقة حتى تظهر حالتها من أول إطار.
    final fajrPreSounds = p.key == 'fajr'
        ? await RafiqNotificationsService.instance.listFajrPreSounds()
        : const <String>[];
    if (!mounted) return;
    final time = _timesMap()?[p.key];
    final timeText = time == null
        ? ''
        : '${_timeLabel(l10n, time.hour, time.minute)} • ';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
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
                    // رأس الورقة: أيقونة الصلاة بلونها، عنوان
                    // التخصيص، ووقتها وملحوظة الحفظ تحتها.
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: p.color.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(p.icon, color: p.color, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.notifSheetTitle(_prayerName(l10n, p.key)),
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.35,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                '$timeText${l10n.notifPrayersHint}',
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
                    ),
                    const SizedBox(height: 14),
                    // المؤذن وقبل وبعد أقسام واضحة في بطاقة
                    // مجمّعة واحدة، كل سطر بأيقونته وقيمته.
                    _groupedCard([
                      _choiceRow(
                        icon: Icons.person_rounded,
                        label: l10n.notifMuezzinLabel,
                        value: _nameOf(draftMuezzin),
                        onTap: () async {
                          final bundled = MuezzinCatalog.bundledForPrayer(
                            p.key,
                          );
                          final general = bundled
                              .where((e) => !e.fajrOnly)
                              .toList();
                          final fajr = bundled
                              .where((e) => e.fajrOnly)
                              .toList();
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
                      // الفجر بلا اختيار تنبيه قبل الأذان (قرار
                      // أحمد)؛ يبقى تنبيه بعد وتنبيه الفجر
                      // الخاص ومنبّه قبل الفجر.
                      if (p.key != 'fajr')
                        _choiceRow(
                          icon: Icons.notifications_active_rounded,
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
                      _choiceRow(
                        icon: Icons.timer_rounded,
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
                      // أذكار بعد هذه الصلاة: تفعيلها ودقائقها
                      // هنا داخل تخصيصها، لا في تبويب الأذكار.
                      _switchRow(
                        icon: Icons.self_improvement_rounded,
                        accentColor: p.color,
                        title: l10n.notifAfterPrayer,
                        value: draftAdhkar,
                        notification: true,
                        onChanged: (v) => setSheet(() => draftAdhkar = v),
                      ),
                      _choiceRow(
                        icon: Icons.schedule_rounded,
                        label: l10n.notifAfterPrayerMinsTitle,
                        value: l10n.notifChipAfter('$draftAdhkarMins'),
                        onTap: () async {
                          final chosen = await _popupChoice<int>(
                            title: l10n.notifAfterPrayerMinsTitle,
                            subtitle: _prayerName(l10n, p.key),
                            options: [
                              for (final v in _afterPrayerOptions)
                                (v, l10n.notifChipAfter('$v'), ''),
                            ],
                            selected: draftAdhkarMins,
                          );
                          if (chosen != null) {
                            setSheet(() => draftAdhkarMins = chosen);
                          }
                        },
                      ),
                      if (p.key == 'fajr')
                        _switchRow(
                          icon: Icons.alarm_rounded,
                          accentColor: p.color,
                          title: l10n.notifFajrSpecial,
                          subtitle: l10n.notifFajrSpecialSub,
                          value: draftFajrSpecial,
                          notification: true,
                          onChanged: (v) =>
                              setSheet(() => draftFajrSpecial = v),
                        ),
                    ]),
                    if (p.key == 'fajr')
                      _fajrPreSection(
                        l10n,
                        draft: draftFajrPre,
                        sounds: fajrPreSounds,
                        apply: (v) => setSheet(() => draftFajrPre = v),
                      ),
                    const SizedBox(height: 6),
                    // الحفظ والإلغاء في سطر واحد: الحفظ أوسع
                    // لأنه الفعل الأساسي، والإلغاء بجواره واضح.
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: FilledButton(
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
                                _before[p.key] = p.key == 'fajr'
                                    ? 0
                                    : draftBefore;
                                _after[p.key] = draftAfter;
                                _prayerAdhkar[p.key] = draftAdhkar;
                                _prayerAdhkarMins[p.key] = draftAdhkarMins;
                                _fajrSpecial = draftFajrSpecial;
                                if (p.key == 'fajr') {
                                  _fajrPre = draftFajrPre;
                                }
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
                              await _save(
                                RafiqNotificationsService.afterPrayerEnabledKey(
                                  p.key,
                                ),
                                draftAdhkar,
                                resync: false,
                              );
                              await _save(
                                RafiqNotificationsService.afterPrayerMinsKey(
                                  p.key,
                                ),
                                draftAdhkarMins,
                                resync: false,
                              );
                              if (p.key == 'fajr') {
                                // حفظ فعلي كامل ثم إعادة جدولة
                                // واحدة في الحفظ الأخير أدناه.
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await draftFajrPre.save(prefs);
                              }
                              await _save(
                                'notif_fajr_special',
                                draftFajrSpecial,
                              );
                              if (sheetCtx.mounted) {
                                Navigator.pop(sheetCtx);
                              }
                            },
                            child: Text(
                              l10n.notifSavePrayer(_prayerName(l10n, p.key)),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () => Navigator.pop(sheetCtx),
                            child: Text(
                              l10n.commonCancel,
                              textAlign: TextAlign.center,
                              style: const TextStyle(height: 1.4),
                            ),
                          ),
                        ),
                      ],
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
