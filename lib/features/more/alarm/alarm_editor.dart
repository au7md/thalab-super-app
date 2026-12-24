import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/error_log.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'alarm_models.dart';
import 'alarm_service.dart';
import 'alarm_sounds.dart';

String alarmProfileName(AppLocalizations l10n, AlarmProfile profile) =>
    switch (profile) {
      AlarmProfile.general => l10n.alarmProfileGeneral,
      AlarmProfile.study => l10n.alarmProfileStudy,
      AlarmProfile.work => l10n.alarmProfileWork,
      AlarmProfile.late => l10n.alarmProfileLate,
      AlarmProfile.travel => l10n.alarmProfileTravel,
    };

String alarmSoundName(
  AppLocalizations l10n,
  String id, {
  Map<String, String> importedNames = const {},
}) => switch (id) {
  'marimba_morning' => l10n.alarmSoundMarimbaMorning,
  'glass_bells' => l10n.alarmSoundGlassBells,
  'kalimba_walk' => l10n.alarmSoundKalimbaWalk,
  'music_box' => l10n.alarmSoundMusicBox,
  'classic_ring' => l10n.alarmSoundClassicRing,
  // صوت هاتف مستورد باسمه الحقيقي لا بمعرّفه الخام، وغيابه
  // (حُذف ملفه) يرجع للمدمج الذي سيرنّ فعلًا.
  _ => importedNames[id] ?? l10n.alarmSoundMarimbaMorning,
};

String alarmTimeLabel(BuildContext context, int hour, int minute) =>
    TimeOfDay(hour: hour, minute: minute).format(context);

class AlarmEditorScreen extends StatefulWidget {
  const AlarmEditorScreen({super.key, this.initial});
  final FoxAlarm? initial;
  @override
  State<AlarmEditorScreen> createState() => _AlarmEditorScreenState();
}

class _AlarmEditorScreenState extends State<AlarmEditorScreen> {
  static const _accent = Color(0xFF2C4470);
  late FoxAlarm _alarm;
  late final TextEditingController _label;
  List<ImportedAlarmSound> _imported = const [];
  final Set<String> _downloaded = {
    for (final sound in AlarmSounds.catalog)
      if (sound.bundled) sound.id,
  };
  String? _busySound;
  String? _previewing;
  Timer? _previewTimer;

  /// الصوت المختار غير موجود على الجهاز (تنزيل لم يتم/ملف
  /// هاتف لم يسافر مع النسخة): يرنّ المدمج ويُقال ذلك هنا.
  bool _soundUnavailable = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().add(const Duration(hours: 8));
    _alarm =
        widget.initial ??
        FoxAlarm(
          id: 'alarm_${DateTime.now().millisecondsSinceEpoch}',
          hour: now.hour,
          minute: (now.minute ~/ 5) * 5,
          anchorDate: alarmDateOnly(now),
        );
    _label = TextEditingController(text: _alarm.label);
    _loadSounds();
  }

  @override
  void dispose() {
    _label.dispose();
    _previewTimer?.cancel();
    AlarmService.stopPreview();
    super.dispose();
  }

  Future<void> _loadSounds() async {
    final imported = await AlarmSounds.imported();
    final downloaded = <String>{};
    for (final sound in AlarmSounds.catalog) {
      if (await AlarmSounds.isDownloaded(sound)) downloaded.add(sound.id);
    }
    final availability = await AlarmSounds.availability(_alarm.soundId);
    if (!mounted) return;
    setState(() {
      _imported = imported;
      _downloaded
        ..clear()
        ..addAll(downloaded);
      _soundUnavailable = availability != AlarmSoundAvailability.available;
    });
  }

  Future<void> _refreshSoundAvailability() async {
    final availability = await AlarmSounds.availability(_alarm.soundId);
    if (!mounted) return;
    setState(
      () =>
          _soundUnavailable = availability != AlarmSoundAvailability.available,
    );
  }

  void _update(FoxAlarm alarm) => setState(() => _alarm = alarm);

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _alarm.hour, minute: _alarm.minute),
    );
    if (picked != null) {
      // وقت جديد لموعد «مرة واحدة» يعيد حساب يومه من الآن.
      _update(
        _alarm.copyWith(
          hour: picked.hour,
          minute: picked.minute,
          clearAnchor: _alarm.repeat == AlarmRepeat.once,
        ),
      );
    }
  }

  Future<void> _pickDate({required bool specific}) async {
    final now = DateTime.now();
    final first = alarmDateOnly(now);
    final last = DateTime(now.year, now.month, now.day + 730);
    final picked = await showDatePicker(
      context: context,
      // تاريخ ماضٍ/بعيد (منبّه منتهٍ أو نسخة مستعادة) يُحصر
      // داخل النطاق: خارجَه كان المنتقي ينهار بتأكيد.
      initialDate: clampAlarmPickerDate(
        specific ? _alarm.specificDate : _alarm.anchorDate,
        first: first,
        last: last,
        fallback: specific ? DateTime(now.year, now.month, now.day + 1) : first,
      ),
      firstDate: first,
      lastDate: last,
    );
    if (picked == null) return;
    _update(
      specific
          ? _alarm.copyWith(specificDate: picked, repeat: AlarmRepeat.date)
          : _alarm.copyWith(anchorDate: picked),
    );
  }

  Future<void> _chooseSound(String id) async {
    final info = AlarmSounds.byId(id);
    if (info != null && !_downloaded.contains(id)) {
      setState(() => _busySound = id);
      final ok = await AlarmSounds.download(info);
      if (!mounted) return;
      setState(() => _busySound = null);
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).alarmSoundDownloadFailed,
            ),
          ),
        );
        return;
      }
      _downloaded.add(id);
    }
    _update(_alarm.copyWith(soundId: id));
    await _refreshSoundAvailability();
  }

  Future<void> _preview(String id) async {
    if (_previewing == id) {
      _previewTimer?.cancel();
      await AlarmService.stopPreview();
      if (mounted) setState(() => _previewing = null);
      return;
    }
    await _chooseSound(id);
    if (!mounted || _alarm.soundId != id) return;
    final accepted = await AlarmService.preview(id);
    if (!mounted) return;
    if (!accepted) {
      // رنين فعلي جارٍ: المعاينة منفصلة عنه ولا تقتحمه.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).alarmPreviewWhileRinging),
        ),
      );
      return;
    }
    setState(() => _previewing = id);
    // المعاينة الأصلية تقف بعد ٨ ثوانٍ؛ الأيقونة يجب أن تعود
    // «تشغيل» معها لا أن تبقى «إيقاف» لصوت صامت.
    _previewTimer?.cancel();
    _previewTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _previewing = null);
    });
  }

  Future<void> _importPhone() async {
    setState(() => _busySound = 'phone');
    try {
      final sound = await AlarmSounds.pickFromPhone();
      if (!mounted) return;
      if (sound != null) {
        _imported = [..._imported, sound];
        _update(_alarm.copyWith(soundId: sound.id));
        await _refreshSoundAvailability();
      }
    } catch (e) {
      ErrorLog.instance.record(
        'alarm: phone sound import failed',
        StackTrace.current,
        kind: 'alarm',
        where: 'alarm:import-phone',
        errorType: '${e.runtimeType}',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).alarmSoundImportFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busySound = null);
    }
  }

  Widget _chips<T>(
    List<(T, String)> options,
    T selected,
    ValueChanged<T> onPick,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          ChoiceChip(
            label: Text(option.$2),
            selected: option.$1 == selected,
            onSelected: (_) => onPick(option.$1),
            selectedColor: _accent,
            labelStyle: TextStyle(
              color: option.$1 == selected
                  ? Colors.white
                  : ThalabPalette.text(context),
              fontWeight: FontWeight.w700,
            ),
            backgroundColor: ThalabPalette.card(context),
            side: BorderSide(color: ThalabPalette.border(context)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }

  Widget _switchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 21, color: ThalabPalette.muted(context)),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  /// مجموعة محرر واحدة ملمومة: عنوان وصفوف، بلا بطاقات متداخلة.
  Widget _group(String title, IconData icon, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: moreCornerCardDecoration(context, accent: _accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: ThalabPalette.muted(context)),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _soundRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
    required Widget trailing,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Icon(icon, size: 21, color: ThalabPalette.muted(context)),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: ThalabPalette.muted(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            trailing,
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: selected
                  ? ThalabPalette.accent(context)
                  : ThalabPalette.muted(context),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final next = nextAlarmOccurrence(
      anchorOnceAlarm(
        _alarm.copyWith(label: _label.text.trim(), enabled: true),
      ),
      const AlarmSettings(),
    );
    return MoreCornerScaffold(
      title: widget.initial == null ? l10n.alarmNew : l10n.alarmEdit,
      subtitle: next == null
          ? l10n.alarmNoNextSub
          : '${l10n.alarmNext}: ${alarmTimeLabel(context, next.hour, next.minute)}',
      bottomBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 14),
        child: FilledButton.icon(
          key: const ValueKey('alarm-save'),
          onPressed: () async {
            await AlarmService.stopPreview();
            if (!context.mounted) return;
            Navigator.pop(
              context,
              _alarm.copyWith(
                label: _label.text.trim(),
                // تعديل منبّه مطفأ لا يعيد تفعيله بصمت؛ الجديد فقط
                // يبدأ مفعّلًا.
                enabled: widget.initial == null ? true : _alarm.enabled,
              ),
            );
          },
          icon: const Icon(Icons.alarm_on_rounded),
          label: Text(l10n.alarmSave),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
      ),
      children: [
        InkWell(
          key: const ValueKey('alarm-time-picker'),
          onTap: _pickTime,
          borderRadius: BorderRadius.circular(28),
          child: ThalabCardSurface(
            color: _accent,
            seed: 'alarm-editor-hero',
            pattern: 3,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
            child: Column(
              children: [
                Text(
                  alarmTimeLabel(context, _alarm.hour, _alarm.minute),
                  style: TextStyle(
                    color: ThalabPalette.text(context),
                    fontSize: 54,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  next == null
                      ? l10n.alarmNoNext
                      : '${next.day}/${next.month}/${next.year}',
                  style: TextStyle(
                    color: ThalabPalette.readable(context, _accent),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _label,
          maxLength: 60,
          decoration: InputDecoration(
            labelText: l10n.alarmLabel,
            hintText: l10n.alarmLabelHint,
            prefixIcon: const Icon(Icons.label_rounded),
            filled: true,
            fillColor: ThalabPalette.card(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(color: ThalabPalette.border(context)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _group(l10n.alarmRepeat, Icons.repeat_rounded, [
          Text(
            l10n.alarmProfiles,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          _chips(
            [
              for (final profile in AlarmProfile.values)
                (profile, alarmProfileName(l10n, profile)),
            ],
            _alarm.profile,
            (v) => _update(_alarm.copyWith(profile: v)),
          ),
          const SizedBox(height: 14),
          _chips(
            [
              (AlarmRepeat.once, l10n.alarmRepeatOnce),
              (AlarmRepeat.weekdays, l10n.alarmRepeatWeekdays),
              (AlarmRepeat.daily, l10n.alarmRepeatDaily),
              (AlarmRepeat.custom, l10n.alarmRepeatCustom),
              (
                AlarmRepeat.interval,
                l10n.alarmRepeatInterval(_alarm.intervalDays.toString()),
              ),
              (AlarmRepeat.date, l10n.alarmRepeatDate),
            ],
            _alarm.repeat,
            (v) => _update(
              _alarm.copyWith(
                repeat: v,
                weekdays: v == AlarmRepeat.weekdays
                    ? const {7, 1, 2, 3, 4}
                    : _alarm.weekdays,
                anchorDate: _alarm.anchorDate ?? alarmDateOnly(DateTime.now()),
                clearAnchor:
                    v == AlarmRepeat.once && _alarm.repeat != AlarmRepeat.once,
                specificDate:
                    _alarm.specificDate ??
                    alarmDateOnly(DateTime.now().add(const Duration(days: 1))),
              ),
            ),
          ),
          if (_alarm.repeat == AlarmRepeat.custom ||
              _alarm.repeat == AlarmRepeat.weekdays) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 7,
              children: [
                for (final day in [6, 7, 1, 2, 3, 4, 5])
                  FilterChip(
                    label: Text(_weekdayShort(l10n, day)),
                    selected: _alarm.weekdays.contains(day),
                    onSelected: (selected) {
                      final days = {..._alarm.weekdays};
                      selected ? days.add(day) : days.remove(day);
                      if (days.isNotEmpty) {
                        _update(
                          _alarm.copyWith(
                            weekdays: days,
                            repeat: AlarmRepeat.custom,
                          ),
                        );
                      }
                    },
                  ),
              ],
            ),
          ],
          if (_alarm.repeat == AlarmRepeat.interval) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text(l10n.alarmIntervalDays)),
                IconButton(
                  tooltip: l10n.commonDecrease,
                  onPressed: _alarm.intervalDays > 2
                      ? () => _update(
                          _alarm.copyWith(
                            intervalDays: _alarm.intervalDays - 1,
                          ),
                        )
                      : null,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
                Text(
                  '${_alarm.intervalDays}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonIncrease,
                  onPressed: _alarm.intervalDays < 30
                      ? () => _update(
                          _alarm.copyWith(
                            intervalDays: _alarm.intervalDays + 1,
                          ),
                        )
                      : null,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
              ],
            ),
          ],
          if (_alarm.repeat == AlarmRepeat.date) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _pickDate(specific: true),
              icon: const Icon(Icons.calendar_month_rounded),
              label: Text(
                _alarm.specificDate == null
                    ? l10n.alarmPickDate
                    : '${_alarm.specificDate!.day}/${_alarm.specificDate!.month}/${_alarm.specificDate!.year}',
              ),
            ),
          ],
        ]),
        _group(l10n.alarmWake, Icons.wb_sunny_rounded, [
          Text(
            l10n.alarmSound,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          Text(
            l10n.alarmSoundSub,
            style: TextStyle(color: ThalabPalette.muted(context), fontSize: 12),
          ),
          if (_soundUnavailable) ...[
            const SizedBox(height: 6),
            Text(
              l10n.alarmSoundUnavailableFallback,
              style: TextStyle(
                color: ThalabPalette.readable(context, const Color(0xFFB45309)),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          const SizedBox(height: 4),
          for (final sound in AlarmSounds.catalog)
            _soundRow(
              icon: sound.bundled
                  ? Icons.alarm_rounded
                  : Icons.cloud_download_rounded,
              title: alarmSoundName(l10n, sound.id),
              subtitle: sound.bundled
                  ? l10n.alarmSoundBundled
                  : _downloaded.contains(sound.id)
                  ? l10n.alarmSoundDownloaded
                  : l10n.alarmSoundDownload,
              selected: _alarm.soundId == sound.id,
              onTap: () => _chooseSound(sound.id),
              trailing: _busySound == sound.id
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      tooltip: l10n.alarmSoundPreview,
                      onPressed: () => _preview(sound.id),
                      icon: Icon(
                        _previewing == sound.id
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_rounded,
                      ),
                    ),
            ),
          for (final sound in _imported)
            _soundRow(
              icon: Icons.phone_android_rounded,
              title: sound.name,
              subtitle: l10n.alarmSoundImported,
              selected: _alarm.soundId == sound.id,
              onTap: () async {
                _update(_alarm.copyWith(soundId: sound.id));
                await _refreshSoundAvailability();
              },
              trailing: IconButton(
                tooltip: l10n.alarmSoundPreview,
                onPressed: () => _preview(sound.id),
                icon: Icon(
                  _previewing == sound.id
                      ? Icons.stop_circle_rounded
                      : Icons.play_circle_rounded,
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('alarm-import-phone'),
            onPressed: _busySound == 'phone' ? null : _importPhone,
            icon: const Icon(Icons.library_music_rounded),
            label: Text(l10n.alarmSoundFromPhone),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _switchRow(
            icon: Icons.volume_up_rounded,
            title: l10n.alarmGradual,
            subtitle: l10n.alarmGradualSub,
            value: _alarm.gradualVolume,
            onChanged: (v) => _update(_alarm.copyWith(gradualVolume: v)),
          ),
          _switchRow(
            icon: Icons.wb_twilight_rounded,
            title: l10n.alarmSunrise,
            subtitle: l10n.alarmSunriseSub,
            value: _alarm.sunrise,
            onChanged: (v) => _update(_alarm.copyWith(sunrise: v)),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.alarmVibration,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          _chips(
            [
              (AlarmVibration.off, l10n.alarmVibrationOff),
              (AlarmVibration.light, l10n.alarmVibrationLight),
              (AlarmVibration.pulse, l10n.alarmVibrationPulse),
              (AlarmVibration.strong, l10n.alarmVibrationStrong),
            ],
            _alarm.vibration,
            (v) => _update(_alarm.copyWith(vibration: v)),
          ),
        ]),
        _group(l10n.alarmSnoozeChallenge, Icons.snooze_rounded, [
          _chips(
            [
              (0, l10n.alarmNoSnooze),
              (5, l10n.alarmSnoozeMinutes('5')),
              (10, l10n.alarmSnoozeMinutes('10')),
              (15, l10n.alarmSnoozeMinutes('15')),
            ],
            _alarm.snoozeMax == 0 ? 0 : _alarm.snoozeMinutes,
            (v) => _update(
              _alarm.copyWith(
                snoozeMinutes: v == 0 ? _alarm.snoozeMinutes : v,
                snoozeMax: v == 0
                    ? 0
                    : (_alarm.snoozeMax == 0 ? 3 : _alarm.snoozeMax),
              ),
            ),
          ),
          if (_alarm.snoozeMax > 0) ...[
            const SizedBox(height: 10),
            _chips(
              [
                for (final count in [1, 2, 3, 5])
                  (count, l10n.alarmSnoozeMax(count.toString())),
              ],
              _alarm.snoozeMax,
              (v) => _update(_alarm.copyWith(snoozeMax: v)),
            ),
          ],
          const SizedBox(height: 14),
          _chips(
            [
              (AlarmChallenge.none, l10n.alarmChallengeNone),
              (AlarmChallenge.math, l10n.alarmChallengeMath),
              (AlarmChallenge.typing, l10n.alarmChallengeTyping),
              (AlarmChallenge.memory, l10n.alarmChallengeMemory),
            ],
            _alarm.challenge,
            (v) => _update(_alarm.copyWith(challenge: v)),
          ),
          const SizedBox(height: 8),
          _switchRow(
            icon: Icons.how_to_reg_rounded,
            title: l10n.alarmWakeConfirm,
            subtitle: l10n.alarmWakeConfirmSub,
            value: _alarm.wakeConfirmation,
            onChanged: (v) => _update(_alarm.copyWith(wakeConfirmation: v)),
          ),
          _switchRow(
            icon: Icons.celebration_rounded,
            title: l10n.alarmSkipHolidays,
            subtitle: l10n.alarmSkipHolidaysSub,
            value: _alarm.skipHolidays,
            onChanged: (v) => _update(_alarm.copyWith(skipHolidays: v)),
          ),
        ]),
      ],
    );
  }

  String _weekdayShort(AppLocalizations l10n, int day) => switch (day) {
    DateTime.saturday => l10n.alarmWeekdayShortSat,
    DateTime.sunday => l10n.alarmWeekdayShortSun,
    DateTime.monday => l10n.alarmWeekdayShortMon,
    DateTime.tuesday => l10n.alarmWeekdayShortTue,
    DateTime.wednesday => l10n.alarmWeekdayShortWed,
    DateTime.thursday => l10n.alarmWeekdayShortThu,
    _ => l10n.alarmWeekdayShortFri,
  };
}
