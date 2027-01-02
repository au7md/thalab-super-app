import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/labelled_switch.dart';

import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/error_log.dart';
import '../../../core/prayer_calc.dart';
import '../../../core/prayer_settings.dart';
import '../../../core/transitions.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'alarm_design.dart';
import 'alarm_models.dart';
import 'alarm_service.dart';
import 'alarm_sounds.dart';

/// اسم يوم كامل بترتيب الأسبوع المصري: السبت أولًا.
String alarmWeekdayName(AppLocalizations l10n, int day) => switch (day) {
  DateTime.saturday => l10n.alarmWeekdaySat,
  DateTime.sunday => l10n.alarmWeekdaySun,
  DateTime.monday => l10n.alarmWeekdayMon,
  DateTime.tuesday => l10n.alarmWeekdayTue,
  DateTime.wednesday => l10n.alarmWeekdayWed,
  DateTime.thursday => l10n.alarmWeekdayThu,
  _ => l10n.alarmWeekdayFri,
};

/// ملخص أيام مخصصة: مدى متصل «السبت – الخميس»، وكل الأيام
/// «كل يوم»، وغير المتصل بأسمائه، ويوم الإجازة الوحيد يُذكر.
String alarmDaysSummary(AppLocalizations l10n, Set<int> weekdays) {
  const order = [6, 7, 1, 2, 3, 4, 5]; // السبت..الجمعة
  final picked = [
    for (final d in order)
      if (weekdays.contains(d)) d,
  ];
  if (picked.isEmpty) return l10n.alarmRepeatCustom;
  if (picked.length == 7) return l10n.alarmRepeatDaily;
  final indexes = [for (final d in picked) order.indexOf(d)];
  final contiguous = indexes.last - indexes.first == indexes.length - 1;
  final base = contiguous && picked.length > 1
      ? '${alarmWeekdayName(l10n, picked.first)} – '
            '${alarmWeekdayName(l10n, picked.last)}'
      : picked
            .map((d) => alarmWeekdayName(l10n, d))
            .join(l10n.commonSemanticSeparator);
  final off = [
    for (final d in order)
      if (!weekdays.contains(d)) d,
  ];
  if (off.length == 1) {
    return '$base · ${l10n.alarmDayOff(alarmWeekdayName(l10n, off.single))}';
  }
  return base;
}

/// سطر تكرار المنبّه على كارته: مرة واحدة بيومها، أو مخصص
/// بأيامه أو فاصله — بلا مسميات مكررة.
String alarmRepeatSummary(AppLocalizations l10n, FoxAlarm alarm) {
  if (alarm.repeat == AlarmRepeat.once) {
    final anchor = alarm.anchorDate;
    if (anchor == null) return l10n.alarmRepeatOnce;
    final today = alarmDateOnly(DateTime.now());
    final day = alarmDateOnly(anchor);
    final when = day == today
        ? l10n.alarmToday
        : day == DateTime(today.year, today.month, today.day + 1)
        ? l10n.alarmTomorrow
        : '${anchor.day}/${anchor.month}/${anchor.year}';
    return '${l10n.alarmRepeatOnce} · $when';
  }
  return switch (alarm.customMode) {
    AlarmCustomMode.days =>
      '${l10n.alarmRepeatCustom} · ${alarmDaysSummary(l10n, alarm.weekdays)}',
    AlarmCustomMode.interval =>
      '${l10n.alarmRepeatCustom} · '
          '${l10n.alarmEveryDaysShort(alarm.intervalDays.toString())}',
  };
}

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
  late FoxAlarm _alarm;
  late final TextEditingController _label;

  /// الصوت المختار غير موجود على الجهاز (تنزيل لم يتم/ملف
  /// هاتف لم يسافر مع النسخة): يرنّ المدمج ويُقال ذلك هنا.
  bool _soundUnavailable = false;

  /// شروق اليوم من موقع المستخدم المحفوظ، يظهر تحت عجلة
  /// الوقت كما التصور؛ بلا موقع محفوظ لا يُخترع وقت.
  DateTime? _sunrise;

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
    _loadSunrise();
  }

  @override
  void dispose() {
    _label.dispose();
    AlarmService.stopPreview();
    super.dispose();
  }

  Future<void> _loadSounds() async {
    final availability = await AlarmSounds.availability(_alarm.soundId);
    if (!mounted) return;
    setState(
      () =>
          _soundUnavailable = availability != AlarmSoundAvailability.available,
    );
  }

  void _update(FoxAlarm alarm) => setState(() => _alarm = alarm);

  Future<void> _loadSunrise() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat');
    final lng = prefs.getDouble('saved_lng');
    if (lat == null || lng == null) return;
    await PrayerSettings.load();
    final now = DateTime.now();
    final sunrise = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(DateTime(now.year, now.month, now.day)),
      prayerParamsFor(lat, lng),
    ).sunrise;
    if (mounted) setState(() => _sunrise = sunrise);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = alarmDateOnly(now);
    final last = DateTime(now.year, now.month, now.day + 730);
    final picked = await showDatePicker(
      context: context,
      // تاريخ ماضٍ/بعيد (منبّه منتهٍ أو نسخة مستعادة) يُحصر
      // داخل النطاق: خارجَه كان المنتقي ينهار بتأكيد.
      initialDate: clampAlarmPickerDate(
        _alarm.anchorDate,
        first: first,
        last: last,
        fallback: first,
      ),
      firstDate: first,
      lastDate: last,
    );
    if (picked == null) return;
    _update(_alarm.copyWith(anchorDate: picked));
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

  /// ورقة الاسم: يكتبه بنفسه أو يختار جاهزًا، ويبان على
  /// كارت المنبّه من بره كما طلب أحمد.
  Future<void> _editName() async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: _label.text);
    final presets = [
      l10n.alarmPresetFajrLong,
      l10n.alarmWake,
      l10n.alarmPresetWork,
      l10n.alarmPresetMedicine,
      l10n.alarmPresetQiyam,
    ];
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              16 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.alarmLabel,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        maxLength: 60,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: l10n.alarmLabelHint,
                          counterText: '',
                          filled: true,
                          fillColor: ThalabPalette.card(context),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: alarmOrange.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: alarmOrangeDeep,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(l10n.commonSave),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in presets)
                      ChoiceChip(
                        label: Text(preset),
                        selected: controller.text.trim() == preset,
                        onSelected: (_) {
                          controller.text = preset;
                          setSheetState(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.alarmNameOnCard,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      _label.text = controller.text.trim();
      setState(() {});
    }
    controller.dispose();
  }

  Future<void> _openSound() async {
    final result = await Navigator.push<FoxAlarm>(
      context,
      ThalabPageRoute(builder: (_) => AlarmSoundScreen(initial: _alarm)),
    );
    if (result != null && mounted) {
      _update(result);
      await _loadSounds();
    }
  }

  Future<void> _openWake() async {
    final result = await Navigator.push<FoxAlarm>(
      context,
      ThalabPageRoute(builder: (_) => AlarmWakeScreen(initial: _alarm)),
    );
    if (result != null && mounted) _update(result);
  }

  Future<void> _snoozeSheet() async {
    final result = await showAlarmSnoozeSheet(context, _alarm);
    if (result != null && mounted) _update(result);
  }

  Future<void> _vibrationSheet() async {
    final result = await showAlarmVibrationSheet(context, _alarm);
    if (result != null && mounted) _update(result);
  }

  /// شريط التكرار: مرة واحدة / مخصص فقط، والمختار كحلي.
  Widget _segmented(AppLocalizations l10n) {
    final options = <(AlarmRepeat, String)>[
      (AlarmRepeat.once, l10n.alarmRepeatOnce),
      (AlarmRepeat.custom, l10n.alarmRepeatCustom),
    ];
    final dark = ThalabPalette.isDark(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ThalabPalette.card(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ThalabPalette.border(context)),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: InkWell(
                onTap: () => _update(
                  _alarm.copyWith(
                    repeat: option.$1,
                    // الرجوع لمرة واحدة يبدأ موعدها من الغد
                    // لا من مرساة فاصل قديمة ماضية.
                    anchorDate: option.$1 == AlarmRepeat.once
                        ? alarmDateOnly(
                            DateTime.now().add(const Duration(days: 1)),
                          )
                        : _alarm.anchorDate,
                  ),
                ),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _alarm.repeat == option.$1
                        ? (dark
                              ? const Color(0xFF8FB4E8)
                              : const Color(0xFF2E4A7D))
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    option.$2,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _alarm.repeat == option.$1
                          ? (dark ? const Color(0xFF14213D) : Colors.white)
                          : ThalabPalette.text(context),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// لوح مرة واحدة: جملة الموعد وصف التاريخ بنقطه.
  Widget _oncePanel(AppLocalizations l10n) {
    final anchor =
        _alarm.anchorDate ??
        alarmDateOnly(DateTime.now().add(const Duration(days: 1)));
    final today = alarmDateOnly(DateTime.now());
    final relative = anchor == today
        ? l10n.alarmToday
        : anchor == DateTime(today.year, today.month, today.day + 1)
        ? l10n.alarmTomorrow
        : alarmWeekdayName(l10n, anchor.weekday);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            '${l10n.alarmOnceRings} $relative '
            '${alarmWeekdayName(l10n, anchor.weekday)} '
            '${anchor.day}/${anchor.month}/${anchor.year} · '
            '${alarmTimeLabel(context, _alarm.hour, _alarm.minute)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        Divider(height: 1, color: ThalabPalette.border(context)),
        AlarmRow(
          icon: Icons.calendar_month_rounded,
          title: l10n.alarmDate,
          value: '${anchor.day}/${anchor.month}/${anchor.year}',
          onTap: _pickDate,
        ),
      ],
    );
  }

  /// لوح مخصص: أيام محددة أو كل كام يوم، والمختار برتقالي.
  Widget _customPanel(AppLocalizations l10n) {
    final options = <(AlarmCustomMode, String)>[
      (AlarmCustomMode.days, l10n.alarmCustomDays),
      (AlarmCustomMode.interval, l10n.alarmCustomInterval),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final option in options) ...[
              if (option != options.first) const SizedBox(width: 8),
              InkWell(
                onTap: () => _update(
                  _alarm.copyWith(
                    customMode: option.$1,
                    // فاصل جديد يبدأ من الغد كما التصور،
                    // وفاصل قائم بمرساته لا يُزحزح.
                    anchorDate:
                        option.$1 == AlarmCustomMode.interval &&
                            _alarm.customMode != AlarmCustomMode.interval
                        ? alarmDateOnly(
                            DateTime.now().add(const Duration(days: 1)),
                          )
                        : _alarm.anchorDate,
                  ),
                ),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _alarm.customMode == option.$1
                        ? alarmOrangeDeep
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _alarm.customMode == option.$1
                          ? alarmOrangeDeep
                          : alarmOrange.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    option.$2,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _alarm.customMode == option.$1
                          ? Colors.white
                          : ThalabPalette.text(context),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        if (_alarm.customMode == AlarmCustomMode.days) ...[
          _weekdayCircles(l10n),
          const SizedBox(height: 9),
          Text(
            alarmDaysSummary(l10n, _alarm.weekdays),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ] else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _stepButton(
                icon: Icons.add_rounded,
                tooltip: l10n.commonIncrease,
                onPressed: _alarm.intervalDays < 30
                    ? () => _update(
                        _alarm.copyWith(intervalDays: _alarm.intervalDays + 1),
                      )
                    : null,
              ),
              const SizedBox(width: 18),
              Text(
                l10n.alarmEveryDaysShort(_alarm.intervalDays.toString()),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 18),
              _stepButton(
                icon: Icons.remove_rounded,
                tooltip: l10n.commonDecrease,
                onPressed: _alarm.intervalDays > 2
                    ? () => _update(
                        _alarm.copyWith(intervalDays: _alarm.intervalDays - 1),
                      )
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            l10n.alarmIntervalSummary,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }

  Widget _stepButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: Colors.white),
      style: IconButton.styleFrom(
        backgroundColor: alarmOrangeDeep,
        disabledBackgroundColor: alarmOrange.withValues(alpha: 0.35),
        minimumSize: const Size(44, 44),
      ),
    );
  }

  Widget _weekdayCircles(AppLocalizations l10n) {
    return Row(
      children: [
        for (final day in [6, 7, 1, 2, 3, 4, 5]) ...[
          if (day != 6) const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              onTap: () {
                final days = {..._alarm.weekdays};
                days.contains(day) ? days.remove(day) : days.add(day);
                if (days.isNotEmpty) {
                  _update(_alarm.copyWith(weekdays: days));
                }
              },
              customBorder: const CircleBorder(),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _alarm.weekdays.contains(day)
                      ? alarmOrangeDeep
                      : Colors.transparent,
                  border: Border.all(
                    color: _alarm.weekdays.contains(day)
                        ? alarmOrangeDeep
                        : ThalabPalette.border(context),
                    width: 1.5,
                  ),
                ),
                child: Text(
                  _weekdayShort(l10n, day),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: _alarm.weekdays.contains(day)
                        ? Colors.white
                        : ThalabPalette.muted(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: widget.initial == null ? l10n.alarmNew : l10n.alarmEdit,
      accent: alarmAccent,
      foxAsset: 'assets/images/onboarding/fox_wave.webp',
      bottomBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 14),
        child: AlarmOrangeButton(
          key: const ValueKey('alarm-save'),
          label: l10n.alarmSave,
          onPressed: () async {
            await AlarmService.stopPreview();
            if (!context.mounted) return;
            var result = _alarm.copyWith(
              label: _label.text.trim(),
              // تعديل منبّه مطفأ لا يعيد تفعيله بصمت؛ الجديد فقط
              // يبدأ مفعّلًا.
              enabled: widget.initial == null ? true : _alarm.enabled,
            );
            // مرة واحدة بموعد مرّ اليوم ترنّ غدًا بنفس الوقت،
            // لا تنتهي صامتة قبل أن تبدأ.
            if (result.repeat == AlarmRepeat.once &&
                result.anchorDate != null) {
              final intended = DateTime(
                result.anchorDate!.year,
                result.anchorDate!.month,
                result.anchorDate!.day,
                result.hour,
                result.minute,
              );
              if (!intended.isAfter(DateTime.now())) {
                result = result.copyWith(
                  anchorDate: DateTime(
                    intended.year,
                    intended.month,
                    intended.day + 1,
                  ),
                );
              }
            }
            Navigator.pop(context, result);
          },
        ),
      ),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: moreCornerCardDecoration(context, accent: alarmAccent),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AlarmTimeWheel(
                hour: _alarm.hour,
                minute: _alarm.minute,
                onChanged: (hour, minute) =>
                    _update(_alarm.copyWith(hour: hour, minute: minute)),
              ),
              if (_sunrise != null)
                Text(
                  '${l10n.prayerSunrise} '
                  '${alarmTimeLabel(context, _sunrise!.hour, _sunrise!.minute)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: moreCornerCardDecoration(context, accent: alarmAccent),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.alarmRepeat,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              _segmented(l10n),
              if (_alarm.repeat == AlarmRepeat.once)
                _oncePanel(l10n)
              else
                _customPanel(l10n),
            ],
          ),
        ),
        AlarmSectionLabel(l10n.alarmDetails),
        AlarmCard(
          children: [
            AlarmRow(
              icon: Icons.edit_rounded,
              title: l10n.alarmNameShort,
              value: _label.text.trim().isEmpty ? null : _label.text.trim(),
              onTap: _editName,
            ),
            AlarmRow(
              icon: Icons.music_note_rounded,
              title: l10n.alarmSound,
              value: alarmSoundName(l10n, _alarm.soundId),
              onTap: _openSound,
            ),
            AlarmRow(
              icon: Icons.vibration_rounded,
              title: l10n.alarmVibration,
              value: switch (_alarm.vibration) {
                AlarmVibration.off => l10n.alarmVibrationOff,
                AlarmVibration.light => l10n.alarmVibrationLight,
                AlarmVibration.pulse => l10n.alarmVibrationPulse,
                AlarmVibration.strong => l10n.alarmVibrationStrong,
              },
              onTap: _vibrationSheet,
              trailing: LabelledSwitch(
                label: l10n.alarmVibration,
                value: _alarm.vibration != AlarmVibration.off,
                onChanged: (value) => _update(
                  _alarm.copyWith(
                    vibration: value
                        ? AlarmVibration.pulse
                        : AlarmVibration.off,
                  ),
                ),
              ),
            ),
            AlarmRow(
              icon: Icons.snooze_rounded,
              title: l10n.alarmSnoozeShort,
              value: _alarm.snoozeMax == 0
                  ? l10n.alarmNoSnooze
                  : l10n.alarmSnooze(_alarm.snoozeMinutes.toString()),
              onTap: _snoozeSheet,
            ),
            AlarmRow(
              icon: Icons.wb_sunny_rounded,
              title: l10n.alarmWake,
              value: _alarm.gradualVolume
                  ? l10n.alarmGradualShort
                  : l10n.alarmSunriseShort,
              onTap: _openWake,
            ),
          ],
        ),
        if (_soundUnavailable) ...[
          const SizedBox(height: 10),
          Text(
            l10n.alarmSoundUnavailableFallback,
            style: TextStyle(
              color: ThalabPalette.readable(context, const Color(0xFFB45309)),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ],
    );
  }
}

/// عدّاد اختيار الوقت: عجلة ساعة ودقيقة وص/م كما التصور.
class AlarmTimeWheel extends StatefulWidget {
  const AlarmTimeWheel({
    super.key,
    required this.hour,
    required this.minute,
    required this.onChanged,
  });
  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  @override
  State<AlarmTimeWheel> createState() => _AlarmTimeWheelState();
}

class _AlarmTimeWheelState extends State<AlarmTimeWheel> {
  late final FixedExtentScrollController _hourController;
  late final FixedExtentScrollController _minuteController;
  late int _hour12;
  late int _minute;
  late bool _pm;

  @override
  void initState() {
    super.initState();
    _pm = widget.hour >= 12;
    _hour12 = widget.hour % 12 == 0 ? 12 : widget.hour % 12;
    _minute = widget.minute;
    _hourController = FixedExtentScrollController(initialItem: _hour12 - 1);
    _minuteController = FixedExtentScrollController(initialItem: _minute);
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  void _emit() {
    final hour = (_hour12 % 12) + (_pm ? 12 : 0);
    widget.onChanged(hour, _minute);
  }

  Widget _wheel({
    required FixedExtentScrollController controller,
    required int count,
    required int selected,
    required String Function(int index) label,
    required ValueChanged<int> onPick,
  }) {
    return SizedBox(
      width: 74,
      height: 132,
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: 44,
        diameterRatio: 2.2,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: onPick,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: count,
          builder: (context, index) {
            final isSelected = index == selected;
            return Center(
              child: Text(
                label(index),
                style: TextStyle(
                  fontSize: isSelected ? 34 : 21,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                  color: isSelected
                      ? ThalabPalette.text(context)
                      : ThalabPalette.muted(context).withValues(alpha: 0.55),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = ThalabPalette.isDark(context);
    // الحبة بصريًا 52x34 كما هي، ومنطقة لمسها 52x48 (GEN-14):
    // الخانتان 48+48 بلا فاصل، والبصري مزاح داخل خانته (ص: 10،
    // م: 4) فيبقى موضعه والفجوة البصرية 8 بين الحبتين كما كانا،
    // وحدّ اللمس بينهما منتصف الفجوة بالضبط.
    Widget periodPill(String label, bool pm, {required double visualTop}) {
      final selected = _pm == pm;
      void select() {
        setState(() => _pm = pm);
        _emit();
      }

      return Semantics(
        button: true,
        selected: selected,
        label: label,
        onTap: select,
        child: ExcludeSemantics(
          child: SizedBox(
            width: 52,
            height: 48,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: select,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: visualTop,
                  height: 34,
                  child: InkWell(
                    onTap: select,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 52,
                      height: 34,
                      alignment: Alignment.center,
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
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: selected
                              ? (dark ? const Color(0xFF14213D) : Colors.white)
                              : ThalabPalette.muted(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 44,
            left: 24,
            right: 24,
            child: Divider(height: 1, color: ThalabPalette.border(context)),
          ),
          Positioned(
            top: 88,
            left: 24,
            right: 24,
            child: Divider(height: 1, color: ThalabPalette.border(context)),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _wheel(
                controller: _hourController,
                count: 12,
                selected: _hour12 - 1,
                label: (i) => '${i + 1}',
                onPick: (i) {
                  setState(() => _hour12 = i + 1);
                  _emit();
                },
              ),
              Text(
                ':',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: ThalabPalette.text(context),
                ),
              ),
              _wheel(
                controller: _minuteController,
                count: 60,
                selected: _minute,
                label: (i) => i.toString().padLeft(2, '0'),
                onPick: (i) {
                  setState(() => _minute = i);
                  _emit();
                },
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  periodPill(
                    AppLocalizations.of(context).commonAm,
                    false,
                    visualTop: 10,
                  ),
                  periodPill(
                    AppLocalizations.of(context).commonPm,
                    true,
                    visualTop: 4,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ورقة الغفوة: الدقائق والحد الأقصى شرائح.
Future<FoxAlarm?> showAlarmSnoozeSheet(
  BuildContext context,
  FoxAlarm alarm,
) async {
  final l10n = AppLocalizations.of(context);
  var current = alarm;
  return showModalBottomSheet<FoxAlarm>(
    context: context,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.alarmSnoozeShort,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final minutes in [0, 5, 10, 15])
                    ChoiceChip(
                      label: Text(
                        minutes == 0
                            ? l10n.alarmNoSnooze
                            : l10n.alarmSnooze('$minutes'),
                      ),
                      selected:
                          (current.snoozeMax == 0
                              ? 0
                              : current.snoozeMinutes) ==
                          minutes,
                      onSelected: (_) {
                        current = current.copyWith(
                          snoozeMinutes: minutes == 0
                              ? current.snoozeMinutes
                              : minutes,
                          snoozeMax: minutes == 0
                              ? 0
                              : (current.snoozeMax == 0
                                    ? 3
                                    : current.snoozeMax),
                        );
                        setSheetState(() {});
                      },
                    ),
                ],
              ),
              if (current.snoozeMax > 0) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final count in [1, 2, 3, 5])
                      ChoiceChip(
                        label: Text(l10n.alarmSnoozeMax('$count')),
                        selected: current.snoozeMax == count,
                        onSelected: (_) {
                          current = current.copyWith(snoozeMax: count);
                          setSheetState(() {});
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              AlarmOrangeButton(
                label: l10n.commonSave,
                onPressed: () => Navigator.pop(context, current),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// ورقة مستويات الاهتزاز.
Future<FoxAlarm?> showAlarmVibrationSheet(
  BuildContext context,
  FoxAlarm alarm,
) async {
  final l10n = AppLocalizations.of(context);
  final options = <(AlarmVibration, String)>[
    (AlarmVibration.off, l10n.alarmVibrationOff),
    (AlarmVibration.light, l10n.alarmVibrationLight),
    (AlarmVibration.pulse, l10n.alarmVibrationPulse),
    (AlarmVibration.strong, l10n.alarmVibrationStrong),
  ];
  final picked = await showModalBottomSheet<AlarmVibration>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: AlarmCard(
          children: [
            for (final option in options)
              AlarmRow(
                icon: Icons.vibration_rounded,
                title: option.$2,
                trailing: alarm.vibration == option.$1
                    ? Icon(
                        Icons.check_circle_rounded,
                        color: ThalabPalette.accent(context),
                      )
                    : const SizedBox.shrink(),
                onTap: () => Navigator.pop(context, option.$1),
              ),
          ],
        ),
      ),
    ),
  );
  return picked == null ? null : alarm.copyWith(vibration: picked);
}

/// صوت المنبّه: المختار فوق بتشغيله، والقائمة، ومستوى الصوت.
class AlarmSoundScreen extends StatefulWidget {
  const AlarmSoundScreen({super.key, required this.initial});
  final FoxAlarm initial;
  @override
  State<AlarmSoundScreen> createState() => _AlarmSoundScreenState();
}

class _AlarmSoundScreenState extends State<AlarmSoundScreen> {
  late FoxAlarm _alarm;
  List<ImportedAlarmSound> _imported = const [];
  final Set<String> _downloaded = {
    for (final sound in AlarmSounds.catalog)
      if (sound.bundled) sound.id,
  };
  String? _busySound;
  String? _previewing;
  Timer? _previewTimer;
  bool _soundUnavailable = false;

  @override
  void initState() {
    super.initState();
    _alarm = widget.initial;
    _load();
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    AlarmService.stopPreview();
    super.dispose();
  }

  Future<void> _load() async {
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

  Future<void> _choose(String id) async {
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
    setState(() => _alarm = _alarm.copyWith(soundId: id));
    final availability = await AlarmSounds.availability(id);
    if (mounted) {
      setState(
        () => _soundUnavailable =
            availability != AlarmSoundAvailability.available,
      );
    }
  }

  Future<void> _preview(String id) async {
    if (_previewing == id) {
      _previewTimer?.cancel();
      await AlarmService.stopPreview();
      if (mounted) setState(() => _previewing = null);
      return;
    }
    await _choose(id);
    if (!mounted || _alarm.soundId != id) return;
    final accepted = await AlarmService.preview(id);
    if (!mounted) return;
    if (!accepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).alarmPreviewWhileRinging),
        ),
      );
      return;
    }
    setState(() => _previewing = id);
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
        setState(() => _alarm = _alarm.copyWith(soundId: sound.id));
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

  Widget _soundRow({
    required String id,
    required String title,
    required bool downloaded,
  }) {
    final selected = _alarm.soundId == id;
    return AlarmRow(
      icon: Icons.music_note_rounded,
      title: title,
      onTap: () => _choose(id),
      trailing: _busySound == id
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : selected
          ? Icon(
              Icons.check_circle_rounded,
              color: ThalabPalette.accent(context),
            )
          : downloaded
          ? const SizedBox.shrink()
          : Icon(
              Icons.download_rounded,
              size: 20,
              color: ThalabPalette.muted(context),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final importedNames = {for (final s in _imported) s.id: s.name};
    final dark = ThalabPalette.isDark(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _alarm);
      },
      child: MoreCornerScaffold(
        title: l10n.alarmSoundTitle,
        accent: alarmAccent,
        foxAsset: 'assets/images/onboarding/fox_wave.webp',
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: dark
                      ? const [Color(0xFF1D2C4D), Color(0xFF2C4470)]
                      : const [Color(0xFFDCE9F7), Color(0xFFF7E3C8)],
                ),
              ),
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: alarmOrangeGradient,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      tooltip: l10n.alarmSoundPreview,
                      onPressed: () => _preview(_alarm.soundId),
                      icon: Icon(
                        _previewing == _alarm.soundId
                            ? Icons.stop_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      alarmSoundName(
                        l10n,
                        _alarm.soundId,
                        importedNames: importedNames,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final height in [10.0, 18.0, 26.0, 14.0, 22.0])
                        Container(
                          width: 4,
                          height: height,
                          margin: const EdgeInsetsDirectional.only(start: 3),
                          decoration: BoxDecoration(
                            color: alarmOrange,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          AlarmCard(
            children: [
              for (final sound in AlarmSounds.catalog)
                _soundRow(
                  id: sound.id,
                  title: alarmSoundName(l10n, sound.id),
                  downloaded: _downloaded.contains(sound.id),
                ),
              for (final sound in _imported)
                _soundRow(id: sound.id, title: sound.name, downloaded: true),
              AlarmRow(
                key: const ValueKey('alarm-import-phone'),
                icon: Icons.download_rounded,
                title: l10n.alarmSoundFromPhone,
                trailing: _busySound == 'phone'
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.download_rounded,
                        size: 20,
                        color: ThalabPalette.muted(context),
                      ),
                onTap: _busySound == 'phone' ? null : _importPhone,
              ),
            ],
          ),
          if (_soundUnavailable) ...[
            const SizedBox(height: 10),
            Text(
              l10n.alarmSoundUnavailableFallback,
              style: TextStyle(
                color: ThalabPalette.readable(context, const Color(0xFFB45309)),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          const SizedBox(height: 14),
          AlarmCard(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        MoreCornerIcon(
                          icon: Icons.volume_up_rounded,
                          accent: alarmAccent,
                          size: 40,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.alarmVolumeLevel,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _alarm.volumePct.toDouble(),
                      min: 10,
                      max: 100,
                      divisions: 18,
                      activeColor: alarmOrange,
                      onChanged: (value) => setState(
                        () =>
                            _alarm = _alarm.copyWith(volumePct: value.round()),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// الاستيقاظ: يصحّيك إزاي، وبعد ما يرن.
class AlarmWakeScreen extends StatefulWidget {
  const AlarmWakeScreen({super.key, required this.initial});
  final FoxAlarm initial;
  @override
  State<AlarmWakeScreen> createState() => _AlarmWakeScreenState();
}

class _AlarmWakeScreenState extends State<AlarmWakeScreen> {
  late FoxAlarm _alarm;

  @override
  void initState() {
    super.initState();
    _alarm = widget.initial;
  }

  Future<void> _challengeSheet() async {
    final l10n = AppLocalizations.of(context);
    final options = <(AlarmChallenge, String)>[
      (AlarmChallenge.none, l10n.alarmChallengeNone),
      (AlarmChallenge.math, l10n.alarmChallengeMath),
      (AlarmChallenge.typing, l10n.alarmChallengeTyping),
      (AlarmChallenge.memory, l10n.alarmChallengeMemory),
    ];
    final picked = await showModalBottomSheet<AlarmChallenge>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: AlarmCard(
            children: [
              for (final option in options)
                AlarmRow(
                  icon: Icons.extension_rounded,
                  title: option.$2,
                  trailing: _alarm.challenge == option.$1
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: ThalabPalette.accent(context),
                        )
                      : const SizedBox.shrink(),
                  onTap: () => Navigator.pop(context, option.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _alarm = _alarm.copyWith(challenge: picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _alarm);
      },
      child: MoreCornerScaffold(
        title: l10n.alarmWake,
        accent: alarmAccent,
        foxAsset: 'assets/images/onboarding/fox_wave.webp',
        children: [
          AlarmSectionLabel(l10n.alarmWakeHow),
          AlarmCard(
            children: [
              AlarmRow(
                icon: Icons.trending_up_rounded,
                title: l10n.alarmGradualShort,
                trailing: LabelledSwitch(
                  label: l10n.alarmGradualShort,
                  value: _alarm.gradualVolume,
                  onChanged: (value) => setState(
                    () => _alarm = _alarm.copyWith(gradualVolume: value),
                  ),
                ),
              ),
              AlarmRow(
                icon: Icons.wb_sunny_rounded,
                title: l10n.alarmSunriseShort,
                trailing: LabelledSwitch(
                  label: l10n.alarmSunriseShort,
                  value: _alarm.sunrise,
                  onChanged: (value) =>
                      setState(() => _alarm = _alarm.copyWith(sunrise: value)),
                ),
              ),
            ],
          ),
          AlarmSectionLabel(l10n.alarmAfterRing),
          AlarmCard(
            children: [
              AlarmRow(
                icon: Icons.extension_rounded,
                title: l10n.alarmChallengeStop,
                value: switch (_alarm.challenge) {
                  AlarmChallenge.none => l10n.alarmChallengeNone,
                  AlarmChallenge.math => l10n.alarmChallengeMath,
                  AlarmChallenge.typing => l10n.alarmChallengeTyping,
                  AlarmChallenge.memory => l10n.alarmChallengeMemory,
                },
                onTap: _challengeSheet,
              ),
              AlarmRow(
                icon: Icons.how_to_reg_rounded,
                title: l10n.alarmWakeConfirm,
                trailing: LabelledSwitch(
                  label: l10n.alarmWakeConfirm,
                  value: _alarm.wakeConfirmation,
                  onChanged: (value) => setState(
                    () => _alarm = _alarm.copyWith(wakeConfirmation: value),
                  ),
                ),
              ),
              AlarmRow(
                icon: Icons.celebration_rounded,
                title: l10n.alarmSkipHolidaysShort,
                trailing: LabelledSwitch(
                  label: l10n.alarmSkipHolidaysShort,
                  value: _alarm.skipHolidays,
                  onChanged: (value) => setState(
                    () => _alarm = _alarm.copyWith(skipHolidays: value),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
