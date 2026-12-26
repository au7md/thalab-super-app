// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'alarm_design.dart';
import 'alarm_editor.dart';
import 'alarm_models.dart';
import 'alarm_service.dart';
import 'alarm_sounds.dart';
import '../../../core/transitions.dart';

class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key});
  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  /// كحلي هوية المنبّه: نفس لون بطاقته في «المزيد».
  static const _accent = MoreCornerColors.alarm;
  List<FoxAlarm> _alarms = const [];
  AlarmSettings _settings = const AlarmSettings();
  List<AlarmHistoryEvent> _history = const [];
  AlarmProfile? _profile;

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
    if (!mounted) return;
    setState(() {
      _alarms = bundle.alarms;
      _settings = bundle.settings;
      _history = bundle.history;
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
      ThalabPageRoute(builder: (_) => AlarmEditorScreen(initial: alarm)),
    );
    if (result == null || !mounted) return;
    final index = _alarms.indexWhere((a) => a.id == result.id);
    _alarms = index >= 0
        ? [for (final a in _alarms) a.id == result.id ? result : a]
        : [..._alarms, result];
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 2, bottom: 10),
                child: Text(
                  '${alarmTimeLabel(context, alarm.hour, alarm.minute)}'
                  '${alarm.label.isEmpty ? '' : ' · ${alarm.label}'}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              AlarmCard(
                children: [
                  AlarmRow(
                    icon: Icons.skip_next_rounded,
                    title: l10n.alarmSkipNext,
                    onTap: () => Navigator.pop(context, 'skip'),
                  ),
                  AlarmRow(
                    icon: Icons.copy_rounded,
                    title: l10n.alarmDuplicateLong,
                    onTap: () => Navigator.pop(context, 'copy'),
                  ),
                  AlarmRow(
                    icon: Icons.delete_outline_rounded,
                    title: l10n.commonDelete,
                    titleColor: const Color(0xFFD64545),
                    trailing: const SizedBox.shrink(),
                    onTap: () => Navigator.pop(context, 'delete'),
                  ),
                ],
              ),
            ],
          ),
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

  Future<void> _openSystem() async {
    final settings = await Navigator.push<AlarmSettings>(
      context,
      ThalabPageRoute(
        builder: (_) =>
            AlarmSystemScreen(settings: _settings, history: _history),
      ),
    );
    if (settings != null && mounted) {
      _settings = settings;
      await _save();
    }
  }

  String _relativeDay(AppLocalizations l10n, DateTime when) {
    final today = alarmDateOnly(DateTime.now());
    final day = alarmDateOnly(when);
    if (day == today) return l10n.alarmToday;
    if (day == today.add(const Duration(days: 1))) return l10n.alarmTomorrow;
    return '${when.day}/${when.month}/${when.year}';
  }

  Widget _profileChip(String label, bool selected, VoidCallback onTap) {
    final dark = ThalabPalette.isDark(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 38,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: selected
                ? (dark ? const Color(0xFF8FB4E8) : alarmAccent)
                : ThalabPalette.card(context),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? Colors.transparent
                  : ThalabPalette.border(context),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                color: selected
                    ? (dark ? const Color(0xFF14213D) : Colors.white)
                    : ThalabPalette.text(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// بطاقة الشروق: القادم بطل الشاشة بشمس طالعة من تحت.
  Widget _hero(AppLocalizations l10n, (FoxAlarm, DateTime)? next) {
    final dark = ThalabPalette.isDark(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: dark
                ? const [Color(0xFF1D2C4D), Color(0xFF2C4470)]
                : const [Color(0xFFDCE9F7), Color(0xFFF7E3C8)],
          ),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -34,
              bottom: -52,
              child: Container(
                width: 128,
                height: 128,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0xFFF6C177), Color(0xFFF2994A)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: next == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.alarmNoNext,
                          style: TextStyle(
                            color: ThalabPalette.text(context),
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.alarmNoNextSub,
                          style: TextStyle(color: ThalabPalette.muted(context)),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (dark ? Colors.white : alarmAccent)
                                .withValues(alpha: dark ? 0.14 : 0.10),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${l10n.alarmNextShort} · ${_relativeDay(l10n, next.$2)}',
                            style: TextStyle(
                              color: ThalabPalette.text(context),
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          alarmTimeLabel(context, next.$2.hour, next.$2.minute),
                          style: TextStyle(
                            color: ThalabPalette.text(context),
                            fontSize: 52,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          _inLabel(l10n, next.$2),
                          style: TextStyle(
                            color: ThalabPalette.muted(context),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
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

  Widget _alarmRow(AppLocalizations l10n, FoxAlarm alarm) {
    return Opacity(
      opacity: alarm.enabled ? 1 : 0.55,
      child: InkWell(
        onTap: () => _edit(alarm),
        onLongPress: () => _longPress(alarm),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alarmTimeLabel(context, alarm.hour, alarm.minute),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        height: 1.15,
                        color: alarm.enabled
                            ? ThalabPalette.text(context)
                            : ThalabPalette.muted(context),
                      ),
                    ),
                    Text(
                      _repeatLabel(l10n, alarm),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ThalabPalette.muted(context),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_unavailableSoundIds.contains(alarm.soundId))
                      Text(
                        l10n.alarmSoundUnavailableFallback,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ThalabPalette.readable(
                            context,
                            const Color(0xFFB45309),
                          ),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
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
                              // إعادة تفعيل «مرة واحدة» منتهية صراحة:
                              // مرساة جديدة من الآن، لا موعد ماضٍ
                              // لا يرنّ أبدًا.
                              clearAnchor:
                                  value &&
                                  a.repeat == AlarmRepeat.once &&
                                  isOneShotAlarmFinished(
                                    a,
                                    now: DateTime.now(),
                                  ),
                            )
                          : a,
                  ];
                  await _save(
                    cancelTransientIds: value ? const {} : {alarm.id},
                  );
                  if (value) await _ensureNotificationPermission();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// أول مرة: الثعلب ومنبّهات جاهزة للبدء وزائد كبير.
  Widget _empty(AppLocalizations l10n) {
    final presets = <(int, int, String, AlarmProfile)>[
      (5, 30, l10n.alarmPresetFajr, AlarmProfile.general),
      (7, 0, l10n.alarmProfileStudy, AlarmProfile.study),
      (9, 0, l10n.alarmProfileWork, AlarmProfile.work),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        const SizedBox(height: 90),
        Center(
          child: Image.asset(
            'assets/images/onboarding/fox_wave.webp',
            width: 120,
            height: 120,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.alarmNoAlarmsYet,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            for (final preset in presets) ...[
              if (preset != presets.first) const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => _edit(
                    FoxAlarm(
                      id: 'alarm_${DateTime.now().millisecondsSinceEpoch}',
                      hour: preset.$1,
                      minute: preset.$2,
                      label: preset.$3,
                      profile: preset.$4,
                      repeat: AlarmRepeat.daily,
                    ),
                  ),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: moreCornerCardDecoration(
                      context,
                      accent: _accent,
                    ),
                    child: Column(
                      children: [
                        Text(
                          alarmTimeLabel(context, preset.$1, preset.$2),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          preset.$3,
                          style: TextStyle(
                            color: ThalabPalette.muted(context),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 26),
        Center(
          child: AlarmPlusButton(
            key: const ValueKey('alarm-add'),
            size: 72,
            onPressed: () => _edit(),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final next = _next;
    final visible = _profile == null
        ? _alarms
        : _alarms.where((a) => a.profile == _profile).toList();
    return Scaffold(
      backgroundColor: Colors.transparent, // خلفية التطبيق الموحّدة
      floatingActionButton: _loaded && _alarms.isNotEmpty
          ? AlarmPlusButton(
              key: const ValueKey('alarm-add'),
              onPressed: () => _edit(),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            MoreCornerHeader(
              title: l10n.alarmTitle,
              accent: _accent,
              foxAsset: 'assets/images/onboarding/fox_wave.webp',
            ),
            Expanded(
              child: !_loaded
                  ? const Center(child: CircularProgressIndicator())
                  : _alarms.isEmpty
                  ? _empty(l10n)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                      children: [
                        _hero(l10n, next),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            _profileChip(
                              l10n.alarmProfileAll,
                              _profile == null,
                              () => setState(() => _profile = null),
                            ),
                            for (final profile in [
                              AlarmProfile.study,
                              AlarmProfile.work,
                              AlarmProfile.late,
                              AlarmProfile.travel,
                              AlarmProfile.general,
                            ]) ...[
                              const SizedBox(width: 6),
                              _profileChip(
                                alarmProfileName(l10n, profile),
                                _profile == profile,
                                () => setState(() => _profile = profile),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 14),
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
                              ],
                            ),
                          )
                        else
                          AlarmCard(
                            children: [
                              for (final alarm in visible)
                                _alarmRow(l10n, alarm),
                            ],
                          ),
                        const SizedBox(height: 14),
                        AlarmCard(
                          children: [
                            AlarmRow(
                              icon: Icons.bedtime_rounded,
                              title: l10n.alarmSleepVacation,
                              onTap: _openSystem,
                            ),
                          ],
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

int alarmNoSnoozeStreak(List<AlarmHistoryEvent> history) {
  final days = <String, bool>{};
  for (final event in history) {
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

/// النوم والإجازة: متوسط الاستيقاظ الحقيقي، وصفوف نظيفة،
/// وهدف النوم شرائح — بلا زر حفظ، الرجوع يحفظ.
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

  Future<void> _skipDaysSheet() async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.alarmCustomSkipShort,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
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
                      for (final day
                          in _settings.customSkipDates.toList()..sort())
                        InputChip(
                          label: Text(day),
                          onDeleted: () {
                            setState(
                              () => _settings = _settings.copyWith(
                                customSkipDates: {..._settings.customSkipDates}
                                  ..remove(day),
                              ),
                            );
                            setSheetState(() {});
                          },
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    await _addSkipDay();
                    setSheetState(() {});
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.alarmAddSkipDay),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _averageWake() {
    final stopped = widget.history
        .where((e) => e.action == 'stopped')
        .take(14)
        .toList();
    if (stopped.isEmpty) return '--:--';
    var total = 0;
    for (final event in stopped) {
      final at = DateTime.fromMillisecondsSinceEpoch(event.atMs);
      total += at.hour * 60 + at.minute;
    }
    final avg = total ~/ stopped.length;
    return alarmTimeLabel(context, avg ~/ 60, avg % 60);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _settings);
      },
      child: MoreCornerScaffold(
        title: l10n.alarmSleepVacation,
        accent: MoreCornerColors.alarm,
        foxAsset: 'assets/images/onboarding/fox_wave.webp',
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.alarm,
            ),
            child: Column(
              children: [
                Text(
                  _averageWake(),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.alarmStatAverage,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AlarmCard(
            children: [
              AlarmRow(
                icon: Icons.beach_access_rounded,
                title: l10n.alarmVacation,
                trailing: Switch(
                  value: _settings.vacationUntil != null,
                  onChanged: (value) async {
                    if (value) {
                      await _pickVacation();
                    } else {
                      setState(
                        () =>
                            _settings = _settings.copyWith(clearVacation: true),
                      );
                    }
                  },
                ),
              ),
              AlarmRow(
                icon: Icons.bedtime_rounded,
                title: l10n.alarmBedtime,
                trailing: Switch(
                  value: _settings.bedtimeEnabled,
                  onChanged: (value) => setState(
                    () => _settings = _settings.copyWith(bedtimeEnabled: value),
                  ),
                ),
              ),
              AlarmRow(
                icon: Icons.event_busy_rounded,
                title: l10n.alarmCustomSkipShort,
                onTap: _skipDaysSheet,
              ),
              AlarmRow(
                icon: Icons.celebration_rounded,
                title: l10n.alarmSkipHolidaysShort,
                trailing: Switch(
                  value: _settings.skipHolidays,
                  onChanged: (value) => setState(
                    () => _settings = _settings.copyWith(skipHolidays: value),
                  ),
                ),
              ),
            ],
          ),
          AlarmSectionLabel(
            l10n.alarmSleepGoal,
            trailing: l10n.alarmEveryNight,
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.alarm,
            ),
            child: Row(
              children: [
                for (final hours in [6.5, 7.0, 7.5, 8.0, 8.5]) ...[
                  if (hours > 6.5) const SizedBox(width: 6),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(
                        () => _settings = _settings.copyWith(
                          bedtimeHours: hours,
                          bedtimeEnabled: true,
                        ),
                      ),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _settings.bedtimeHours == hours
                              ? (ThalabPalette.isDark(context)
                                    ? const Color(0xFF8FB4E8)
                                    : alarmAccent)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.alarmHoursShort(
                            hours % 1 == 0 ? '${hours.toInt()}' : '$hours',
                          ),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: _settings.bedtimeHours == hours
                                ? (ThalabPalette.isDark(context)
                                      ? const Color(0xFF14213D)
                                      : Colors.white)
                                : ThalabPalette.text(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
