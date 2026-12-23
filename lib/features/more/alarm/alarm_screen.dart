// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'alarm_editor.dart';
import 'alarm_models.dart';
import 'alarm_service.dart';
import 'alarm_sounds.dart';

class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key});
  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  static const _accent = Color(0xFF2C4470);
  List<FoxAlarm> _alarms = const [];
  AlarmSettings _settings = const AlarmSettings();
  List<AlarmHistoryEvent> _history = const [];
  AlarmProfile? _profile;
  Map<String, String> _importedNames = const {};

  /// أصوات مختارة غير موجودة على الجهاز (تنزيل لم يتم/ملف
  /// هاتف لم يسافر مع النسخة الاحتياطية): يرنّ المدمج
  /// ويُقال ذلك في صف المنبّه بدل الرنين به صامتًا عن السبب.
  Set<String> _unavailableSoundIds = const {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bundle = await AlarmService.load();
    final imported = await AlarmSounds.imported();
    if (!mounted) return;
    setState(() {
      _alarms = bundle.alarms;
      _settings = bundle.settings;
      _history = bundle.history;
      _importedNames = {for (final s in imported) s.id: s.name};
      _loaded = true;
    });
    await AlarmService.syncNative(alarms: _alarms, settings: _settings);
    // فحص توفّر الأصوات (قراءة ملفات وبصمات) لا يحجب الشاشة:
    // يصل بعده ويُظهر غياب الصوت في الصف.
    final unavailable = await _unavailableSounds(_alarms);
    if (mounted) setState(() => _unavailableSoundIds = unavailable);
  }

  Future<Set<String>> _unavailableSounds(List<FoxAlarm> alarms) async {
    final unavailable = <String>{};
    for (final soundId in alarms.map((a) => a.soundId).toSet()) {
      if (await AlarmSounds.availability(soundId) !=
          AlarmSoundAvailability.available) {
        unavailable.add(soundId);
      }
    }
    return unavailable;
  }

  Future<void> _save({Set<String> cancelTransientIds = const {}}) async {
    _alarms = await AlarmService.save(
      alarms: _alarms,
      settings: _settings,
      cancelTransientIds: cancelTransientIds,
    );
    if (mounted) setState(() {});
  }

  /// بلا إذن إشعارات يرنّ الصوت ولا تظهر شاشة الرنين فوق
  /// القفل؛ لحظة حفظ منبّه مفعّل هي لحظة الطلب الصحيحة.
  Future<void> _ensureNotificationPermission() async {
    final service = RafiqNotificationsService.instance;
    if (!await service.notificationsEnabled()) {
      await service.requestPermissionsFromUi();
    }
  }

  Future<void> _edit([FoxAlarm? alarm]) async {
    final result = await Navigator.push<FoxAlarm>(
      context,
      MaterialPageRoute(builder: (_) => AlarmEditorScreen(initial: alarm)),
    );
    if (result == null || !mounted) return;
    final index = _alarms.indexWhere((a) => a.id == result.id);
    _alarms = index >= 0
        ? [for (final a in _alarms) a.id == result.id ? result : a]
        : [..._alarms, result];
    final imported = await AlarmSounds.imported();
    _importedNames = {for (final s in imported) s.id: s.name};
    _unavailableSoundIds = await _unavailableSounds(_alarms);
    await _save();
    if (result.enabled) await _ensureNotificationPermission();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).alarmSaved)),
      );
    }
  }

  Future<void> _delete(FoxAlarm alarm) async {
    final index = _alarms.indexWhere((a) => a.id == alarm.id);
    _alarms = _alarms.where((a) => a.id != alarm.id).toList();
    // حذف منبّه له غفوة/تأكيد جارٍ يلغيهما أيضًا.
    await _save(cancelTransientIds: {alarm.id});
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.alarmDeleted),
        action: SnackBarAction(
          label: l10n.alarmUndo,
          onPressed: () async {
            _alarms = [..._alarms]
              ..insert(index.clamp(0, _alarms.length), alarm);
            await _save();
          },
        ),
      ),
    );
  }

  Future<void> _longPress(FoxAlarm alarm) async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.skip_next_rounded),
              title: Text(l10n.alarmSkipNext),
              onTap: () => Navigator.pop(context, 'skip'),
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text(l10n.alarmDuplicate),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: Text(l10n.commonDelete),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'skip':
        final next = nextAlarmOccurrence(alarm, _settings);
        if (next != null) {
          _alarms = [
            for (final a in _alarms)
              a.id == alarm.id ? a.copyWith(skipNextDate: next) : a,
          ];
          await _save();
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(l10n.alarmSkippedNext)));
          }
        }
      case 'copy':
        _alarms = [
          ..._alarms,
          alarm.copyWith(
            id: 'alarm_${DateTime.now().millisecondsSinceEpoch}',
            clearSkipNext: true,
          ),
        ];
        await _save();
      case 'delete':
        await _delete(alarm);
    }
  }

  (FoxAlarm, DateTime)? get _next {
    (FoxAlarm, DateTime)? best;
    for (final alarm in _alarms) {
      final when = nextAlarmOccurrence(alarm, _settings);
      if (when != null && (best == null || when.isBefore(best.$2))) {
        best = (alarm, when);
      }
    }
    return best;
  }

  String _repeatLabel(
    AppLocalizations l10n,
    FoxAlarm alarm,
  ) => switch (alarm.repeat) {
    AlarmRepeat.once => l10n.alarmRepeatOnce,
    AlarmRepeat.daily => l10n.alarmRepeatDaily,
    AlarmRepeat.weekdays => l10n.alarmRepeatWeekdays,
    AlarmRepeat.custom => l10n.alarmRepeatCustom,
    AlarmRepeat.interval => l10n.alarmEveryDaysShort(
      alarm.intervalDays.toString(),
    ),
    AlarmRepeat.date =>
      alarm.specificDate == null
          ? l10n.alarmRepeatDate
          : '${alarm.specificDate!.day}/${alarm.specificDate!.month}/${alarm.specificDate!.year}',
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final next = _next;
    final visible = _profile == null
        ? _alarms
        : _alarms.where((a) => a.profile == _profile).toList();
    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      floatingActionButton: FloatingActionButton(
        key: const ValueKey('alarm-add'),
        onPressed: () => _edit(),
        backgroundColor: ThalabPalette.orange,
        foregroundColor: ThalabPalette.ink,
        child: const Icon(Icons.add_rounded, size: 30),
      ),
      body: SafeArea(
        child: Column(
          children: [
            MoreCornerHeader(
              title: l10n.alarmTitle,
              subtitle: l10n.moreToolAlarmSubtitle,
              action: IconButton(
                tooltip: l10n.alarmSystem,
                onPressed: () async {
                  final settings = await Navigator.push<AlarmSettings>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AlarmSystemScreen(
                        settings: _settings,
                        history: _history,
                      ),
                    ),
                  );
                  if (settings != null && mounted) {
                    _settings = settings;
                    await _save();
                  }
                },
                icon: const Icon(Icons.tune_rounded),
              ),
            ),
            Expanded(
              child: !_loaded
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1D2C4D), Color(0xFF2C4470)],
                              begin: AlignmentDirectional.topEnd,
                              end: AlignmentDirectional.bottomStart,
                            ),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: next == null
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.alarmNoNext,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      l10n.alarmNoNextSub,
                                      style: const TextStyle(
                                        color: Color(0xFFDCE6F5),
                                      ),
                                    ),
                                  ],
                                )
                              : Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${l10n.alarmNext} · ${next.$1.label.isEmpty ? alarmProfileName(l10n, next.$1.profile) : next.$1.label}',
                                            style: const TextStyle(
                                              color: Color(0xFFDCE6F5),
                                            ),
                                          ),
                                          Text(
                                            alarmTimeLabel(
                                              context,
                                              next.$2.hour,
                                              next.$2.minute,
                                            ),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 40,
                                              fontWeight: FontWeight.w900,
                                              height: 1.15,
                                            ),
                                          ),
                                          Text(
                                            '${next.$2.day}/${next.$2.month}/${next.$2.year} · ${alarmSoundName(l10n, next.$1.soundId, importedNames: _importedNames)}',
                                            style: const TextStyle(
                                              color: Color(0xFFDCE6F5),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Chip(
                                      label: Text(_inLabel(l10n, next.$2)),
                                      backgroundColor: const Color(0xFFF2A65A),
                                      labelStyle: const TextStyle(
                                        color: Color(0xFF3A2408),
                                        fontWeight: FontWeight.w900,
                                      ),
                                      side: BorderSide.none,
                                    ),
                                  ],
                                ),
                        ),
                        MoreCornerSectionTitle(
                          title: l10n.alarmProfiles,
                          icon: Icons.folder_rounded,
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(l10n.alarmProfileAll),
                              selected: _profile == null,
                              onSelected: (_) =>
                                  setState(() => _profile = null),
                            ),
                            for (final profile in AlarmProfile.values)
                              ChoiceChip(
                                label: Text(alarmProfileName(l10n, profile)),
                                selected: _profile == profile,
                                onSelected: (_) =>
                                    setState(() => _profile = profile),
                              ),
                          ],
                        ),
                        MoreCornerSectionTitle(
                          title: l10n.alarmMyAlarms,
                          icon: Icons.alarm_rounded,
                        ),
                        if (visible.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.alarm_off_rounded,
                                  size: 44,
                                  color: ThalabPalette.muted(context),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  l10n.alarmEmpty,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  l10n.alarmEmptySub,
                                  style: TextStyle(
                                    color: ThalabPalette.muted(context),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          for (final alarm in visible)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 11),
                              child: InkWell(
                                onTap: () => _edit(alarm),
                                onLongPress: () => _longPress(alarm),
                                borderRadius: BorderRadius.circular(24),
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    10,
                                    14,
                                  ),
                                  decoration: moreCornerCardDecoration(
                                    context,
                                    accent: _accent,
                                    emphasized: alarm.enabled,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              alarmTimeLabel(
                                                context,
                                                alarm.hour,
                                                alarm.minute,
                                              ),
                                              style: TextStyle(
                                                fontSize: 27,
                                                fontWeight: FontWeight.w900,
                                                color: alarm.enabled
                                                    ? ThalabPalette.text(
                                                        context,
                                                      )
                                                    : ThalabPalette.muted(
                                                        context,
                                                      ),
                                              ),
                                            ),
                                            Text(
                                              [
                                                if (alarm.label.isNotEmpty)
                                                  alarm.label,
                                                alarmProfileName(
                                                  l10n,
                                                  alarm.profile,
                                                ),
                                                _repeatLabel(l10n, alarm),
                                              ].join(' · '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: ThalabPalette.muted(
                                                  context,
                                                ),
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.music_note_rounded,
                                                  size: 14,
                                                  color: ThalabPalette.muted(
                                                    context,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    [
                                                      alarmSoundName(
                                                        l10n,
                                                        alarm.soundId,
                                                        importedNames:
                                                            _importedNames,
                                                      ),
                                                      if (_unavailableSoundIds
                                                          .contains(
                                                            alarm.soundId,
                                                          ))
                                                        l10n.alarmSoundUnavailableFallback,
                                                    ].join(' · '),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color:
                                                          ThalabPalette.muted(
                                                            context,
                                                          ),
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Switch(
                                        value: alarm.enabled,
                                        onChanged: (value) async {
                                          _alarms = [
                                            for (final a in _alarms)
                                              a.id == alarm.id
                                                  ? a.copyWith(
                                                      enabled: value,
                                                      // إعادة تفعيل
                                                      // «مرة واحدة»
                                                      // منتهية صراحة:
                                                      // مرساة جديدة
                                                      // من الآن، لا
                                                      // موعد ماضٍ لا
                                                      // يرنّ أبدًا.
                                                      clearAnchor:
                                                          value &&
                                                          a.repeat ==
                                                              AlarmRepeat
                                                                  .once &&
                                                          isOneShotAlarmFinished(
                                                            a,
                                                            now: DateTime.now(),
                                                          ),
                                                    )
                                                  : a,
                                          ];
                                          await _save(
                                            cancelTransientIds: value
                                                ? const {}
                                                : {alarm.id},
                                          );
                                          if (value) {
                                            await _ensureNotificationPermission();
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.alarmPermissionNote,
                          style: TextStyle(
                            color: ThalabPalette.muted(context),
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _inLabel(AppLocalizations l10n, DateTime when) {
    final diff = when.difference(DateTime.now());
    if (diff.inHours <= 0) {
      return l10n.alarmInMinutes(diff.inMinutes.clamp(1, 59).toString());
    }
    return l10n.alarmIn(
      diff.inHours.toString(),
      (diff.inMinutes % 60).toString(),
    );
  }
}

class AlarmSystemScreen extends StatefulWidget {
  const AlarmSystemScreen({
    super.key,
    required this.settings,
    required this.history,
  });
  final AlarmSettings settings;
  final List<AlarmHistoryEvent> history;
  @override
  State<AlarmSystemScreen> createState() => _AlarmSystemScreenState();
}

class _AlarmSystemScreenState extends State<AlarmSystemScreen> {
  late AlarmSettings _settings;
  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
  }

  Future<void> _pickVacation() async {
    final now = DateTime.now();
    final first = alarmDateOnly(now);
    final last = DateTime(now.year, now.month, now.day + 730);
    final picked = await showDatePicker(
      context: context,
      // إجازة منتهية/بعيدة مستعادة تُحصر داخل النطاق، وإلا
      // انهار المنتقي بتأكيد قبل أن يفتح.
      initialDate: clampAlarmPickerDate(
        _settings.vacationUntil,
        first: first,
        last: last,
        fallback: DateTime(now.year, now.month, now.day + 7),
      ),
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) {
      setState(() => _settings = _settings.copyWith(vacationUntil: picked));
    }
  }

  Future<void> _addSkipDay() async {
    final now = DateTime.now();
    final first = alarmDateOnly(now);
    final last = DateTime(now.year, now.month, now.day + 730);
    final picked = await showDatePicker(
      context: context,
      initialDate: clampAlarmPickerDate(
        null,
        first: first,
        last: last,
        fallback: DateTime(now.year, now.month, now.day + 1),
      ),
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) {
      setState(
        () => _settings = _settings.copyWith(
          customSkipDates: {..._settings.customSkipDates, alarmDayKey(picked)},
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final weekAgo = DateTime.now()
        .subtract(const Duration(days: 7))
        .millisecondsSinceEpoch;
    final week = widget.history.where((e) => e.atMs >= weekAgo).toList();
    // الإيقاف وحده يُحسب: التأكيد بعده بعشر دقائق ليس استيقاظًا
    // ثانيًا، والفائت ليس إيقافًا.
    final stops = week.where((e) => e.action == 'stopped').length;
    final snoozes = week.where((e) => e.action == 'snoozed').length;
    final stopped = widget.history.where((e) => e.action == 'stopped').toList();
    final streak = _noSnoozeStreak();
    final average = stopped.isEmpty
        ? '--:--'
        : _averageTime(stopped.take(14).toList());
    return MoreCornerScaffold(
      title: l10n.alarmSystem,
      bottomBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 14),
        child: FilledButton(
          onPressed: () => Navigator.pop(context, _settings),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: ThalabPalette.orange,
            foregroundColor: ThalabPalette.ink,
          ),
          child: Text(l10n.commonSave),
        ),
      ),
      children: [
        MoreCornerSettingRow(
          icon: Icons.beach_access_rounded,
          accent: const Color(0xFF2C4470),
          title: l10n.alarmVacation,
          subtitle: _settings.vacationUntil == null
              ? l10n.alarmVacationSub
              : l10n.alarmVacationUntil(
                  '${_settings.vacationUntil!.day}/${_settings.vacationUntil!.month}/${_settings.vacationUntil!.year}',
                ),
          trailing: Switch(
            value: _settings.vacationUntil != null,
            onChanged: (value) async {
              if (value) {
                await _pickVacation();
              } else {
                setState(
                  () => _settings = _settings.copyWith(clearVacation: true),
                );
              }
            },
          ),
        ),
        const SizedBox(height: 10),
        MoreCornerSettingRow(
          icon: Icons.bedtime_rounded,
          accent: const Color(0xFF2C4470),
          title: l10n.alarmBedtime,
          subtitle: l10n.alarmBedtimeSub(_settings.bedtimeHours.toString()),
          trailing: Switch(
            value: _settings.bedtimeEnabled,
            onChanged: (value) => setState(
              () => _settings = _settings.copyWith(bedtimeEnabled: value),
            ),
          ),
        ),
        if (_settings.bedtimeEnabled) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final hours in [6, 7, 8, 9])
                ChoiceChip(
                  label: Text('$hours.5'),
                  selected: _settings.bedtimeHours == hours,
                  onSelected: (_) => setState(
                    () => _settings = _settings.copyWith(bedtimeHours: hours),
                  ),
                ),
            ],
          ),
        ],
        MoreCornerSectionTitle(
          title: l10n.alarmCustomSkipDays,
          icon: Icons.event_busy_rounded,
        ),
        if (_settings.customSkipDates.isEmpty)
          Text(
            l10n.alarmNoSkipDays,
            style: TextStyle(color: ThalabPalette.muted(context)),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final day in _settings.customSkipDates.toList()..sort())
                InputChip(
                  label: Text(day),
                  onDeleted: () => setState(
                    () => _settings = _settings.copyWith(
                      customSkipDates: {..._settings.customSkipDates}
                        ..remove(day),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _addSkipDay,
          icon: const Icon(Icons.add_rounded),
          label: Text(l10n.alarmAddSkipDay),
        ),
        MoreCornerSectionTitle(
          title: l10n.alarmStats,
          icon: Icons.insights_rounded,
        ),
        if (widget.history.isEmpty)
          Text(
            l10n.alarmNoStats,
            style: TextStyle(color: ThalabPalette.muted(context)),
          )
        else
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.45,
            children: [
              _stat(
                l10n.alarmStatStreak,
                l10n.alarmDaysUnit(streak.toString()),
              ),
              _stat(l10n.alarmStatAverage, average),
              _stat(l10n.alarmStatWeek, '$stops'),
              _stat(l10n.alarmStatSnoozes, '$snoozes'),
            ],
          ),
        const SizedBox(height: 16),
        Text(
          l10n.alarmSourceNote,
          style: TextStyle(color: ThalabPalette.muted(context), height: 1.6),
        ),
      ],
    );
  }

  Widget _stat(String title, String value) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: moreCornerCardDecoration(
        context,
        accent: const Color(0xFF2C4470),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
          Text(title, style: TextStyle(color: ThalabPalette.muted(context))),
        ],
      ),
    );
  }

  int _noSnoozeStreak() {
    final days = <String, bool>{};
    for (final event in widget.history) {
      final day = alarmDayKey(DateTime.fromMillisecondsSinceEpoch(event.atMs));
      if (event.action == 'snoozed' || event.action == 'missed') {
        days[day] = false;
      } else if (event.action == 'stopped') {
        days.putIfAbsent(day, () => event.snoozeCount == 0);
      }
    }
    var streak = 0;
    var day = alarmDateOnly(DateTime.now());
    if (!days.containsKey(alarmDayKey(day))) {
      day = day.subtract(const Duration(days: 1));
    }
    while (days[alarmDayKey(day)] == true) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  String _averageTime(List<AlarmHistoryEvent> events) {
    var total = 0;
    for (final event in events) {
      final at = DateTime.fromMillisecondsSinceEpoch(event.atMs);
      total += at.hour * 60 + at.minute;
    }
    final avg = total ~/ events.length;
    return '${(avg ~/ 60).toString().padLeft(2, '0')}:${(avg % 60).toString().padLeft(2, '0')}';
  }
}
