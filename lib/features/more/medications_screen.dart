// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/locale_format.dart';
import '../../core/medications.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

/// شاشة «أدويتي» (Mo4): مواعيد أدوية/قياسات يكتبها المستخدم،
/// تأكيد «أخذته/تخطيته» لجرعات اليوم، ملخص التزام هادئ، إيقاف
/// مؤقت، إخفاء الاسم من الإشعار، وموافقة صريحة على دخول النسخة
/// المشفّرة فقط. لا نصيحة طبية في أي مكان — تنبيه ثابت أعلى
/// الشاشة، وملاحظة الجرعة نص المستخدم كما كتبه.
class MedicationsScreen extends StatefulWidget {
  const MedicationsScreen({super.key});

  @override
  State<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends State<MedicationsScreen> {
  List<Medication> _meds = [];
  MedicationLog _log = MedicationLog.empty;
  bool _loading = true;
  bool _backupOptIn = false;
  bool _hideName = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final meds = await MedicationsStore.load();
    final log = await MedicationsStore.loadLog();
    if (!mounted) return;
    setState(() {
      _meds = meds;
      _log = log;
      _backupOptIn = prefs.getBool(MedicationsStore.backupOptInKey) ?? false;
      _hideName = prefs.getBool(MedicationsStore.hideNameKey) ?? false;
      _loading = false;
    });
  }

  void _resync() =>
      RafiqNotificationsService.instance.resyncFromSavedLocation();

  String _timeLabel(int minutes) => TimeOfDay(
        hour: minutes ~/ 60,
        minute: minutes % 60,
      ).format(context);

  Future<void> _editSheet({Medication? existing}) async {
    final l10n = AppLocalizations.of(context);
    final nameCtl = TextEditingController(text: existing?.name ?? '');
    final noteCtl = TextEditingController(text: existing?.doseNote ?? '');
    final intervalCtl = TextEditingController(
      text: '${existing?.intervalDays ?? 2}',
    );
    var kind = existing?.kind ?? MedicationKind.medication;
    var repeat = existing?.repeat ?? MedicationRepeat.daily;
    var times = <int>[
      ...(existing?.timesMinutes ?? const [8 * 60])
    ]..sort();
    var weekdays = <int>{...(existing?.weekdays ?? const <int>{})};
    String? error;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            20,
            22,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? l10n.medAdd : l10n.medEdit,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtl,
                  autofocus: existing == null,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: l10n.medNameLabel,
                    hintText: l10n.medNameHint,
                  ),
                ),
                TextField(
                  controller: noteCtl,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: l10n.medDoseNoteLabel,
                    hintText: l10n.medDoseNoteHint,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.medKindMedication),
                      selected: kind == MedicationKind.medication,
                      onSelected: (_) =>
                          setSheet(() => kind = MedicationKind.medication),
                    ),
                    ChoiceChip(
                      label: Text(l10n.medKindMeasurement),
                      selected: kind == MedicationKind.measurement,
                      onSelected: (_) =>
                          setSheet(() => kind = MedicationKind.measurement),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.medTimesLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final minutes in times)
                      InputChip(
                        label: Text(_timeLabel(minutes)),
                        tooltip: l10n.medRemoveTime(
                          _timeLabel(minutes),
                        ),
                        onDeleted: times.length <= 1
                            ? null
                            : () => setSheet(() => times.remove(minutes)),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: minutes ~/ 60,
                              minute: minutes % 60,
                            ),
                          );
                          if (picked == null) return;
                          setSheet(() {
                            times = <int>{
                              for (final t in times)
                                if (t != minutes) t,
                              picked.hour * 60 + picked.minute,
                            }.toList()
                              ..sort();
                          });
                        },
                      ),
                    if (times.length < 6)
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 18),
                        label: Text(l10n.medAddTime),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: const TimeOfDay(hour: 20, minute: 0),
                          );
                          if (picked == null) return;
                          setSheet(() {
                            times = <int>{
                              ...times,
                              picked.hour * 60 + picked.minute,
                            }.toList()
                              ..sort();
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.medRepeatLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (value, label) in [
                      (MedicationRepeat.daily, l10n.medRepeatDaily),
                      (MedicationRepeat.weekdays, l10n.medRepeatWeekdays),
                      (MedicationRepeat.interval, l10n.medRepeatInterval),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: repeat == value,
                        onSelected: (_) => setSheet(() => repeat = value),
                      ),
                  ],
                ),
                if (repeat == MedicationRepeat.weekdays) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (var day = 1; day <= 7; day++)
                        FilterChip(
                          label: Text(LocaleFormat.weekdayLetter(l10n, day)),
                          tooltip: LocaleFormat.weekdayName(l10n, day),
                          selected: weekdays.contains(day),
                          onSelected: (selected) => setSheet(() {
                            if (selected) {
                              weekdays.add(day);
                            } else {
                              weekdays.remove(day);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                if (repeat == MedicationRepeat.interval) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: intervalCtl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.medIntervalLabel,
                    ),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThalabTheme.foxOrange,
                      foregroundColor: ThalabTheme.onAccent,
                      minimumSize: const Size(0, 50),
                    ),
                    onPressed: () async {
                      final interval = int.tryParse(intervalCtl.text.trim());
                      final valid = nameCtl.text.trim().isNotEmpty &&
                          times.isNotEmpty &&
                          (repeat != MedicationRepeat.weekdays ||
                              weekdays.isNotEmpty) &&
                          (repeat != MedicationRepeat.interval ||
                              (interval != null &&
                                  interval >= 1 &&
                                  interval <= 90));
                      if (!valid) {
                        setSheet(() => error = l10n.medInvalid);
                        return;
                      }
                      final now = DateTime.now();
                      final med = existing?.copyWith(
                            name: nameCtl.text.trim(),
                            doseNote: noteCtl.text.trim(),
                            kind: kind,
                            timesMinutes: times,
                            repeat: repeat,
                            weekdays: weekdays,
                            intervalDays: interval ?? 2,
                            // تغيير نمط «كل عدة أيام» يعيد البدء من
                            // اليوم حتى لا تنزاح الجرعات بصمت.
                            startDayKey: repeat == MedicationRepeat.interval &&
                                    existing.repeat != MedicationRepeat.interval
                                ? medicationDayKey(now)
                                : existing.startDayKey,
                          ) ??
                          Medication(
                            id: 'med_${now.millisecondsSinceEpoch}',
                            name: nameCtl.text.trim(),
                            doseNote: noteCtl.text.trim(),
                            kind: kind,
                            timesMinutes: times,
                            repeat: repeat,
                            weekdays: weekdays,
                            intervalDays: interval ?? 2,
                            startDayKey: medicationDayKey(now),
                            createdAtMs: now.millisecondsSinceEpoch,
                          );
                      final meds = await MedicationsStore.load();
                      final index = meds.indexWhere((m) => m.id == med.id);
                      if (index >= 0) {
                        meds[index] = med;
                      } else {
                        meds.add(med);
                      }
                      await MedicationsStore.save(meds);
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext, true);
                      }
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(l10n.commonSave),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // التصريف بعد حركة إغلاق الورقة (انظر دفتر دعائي).
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      nameCtl.dispose();
      noteCtl.dispose();
      intervalCtl.dispose();
    });
    if (saved == true && mounted) {
      Haptics.selectionClick();
      await _load();
      _resync();
      if (!mounted) return;
      thalabToast(context, AppLocalizations.of(context).medSaved);
    }
  }

  Future<void> _mark(DoseOccurrence dose, DoseStatus? status) async {
    Haptics.selectionClick();
    final log = _log.withStatus(
      dose,
      status,
      DateTime.now().millisecondsSinceEpoch,
    );
    await MedicationsStore.saveLog(log);
    if (!mounted) return;
    setState(() => _log = log);
    // التأكيد يلغي تنبيه الفوات المجدول فعليًا بإعادة المزامنة.
    _resync();
  }

  Future<void> _toggleActive(Medication med) async {
    final meds = [
      for (final m in _meds)
        if (m.id == med.id) m.copyWith(active: !m.active) else m,
    ];
    await MedicationsStore.save(meds);
    if (!mounted) return;
    setState(() => _meds = meds);
    _resync();
  }

  Future<void> _delete(Medication med) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l10n.medDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final meds = _meds.where((m) => m.id != med.id).toList();
    final log = _log.withoutMedication(med.id);
    await MedicationsStore.save(meds);
    await MedicationsStore.saveLog(log);
    if (!mounted) return;
    setState(() {
      _meds = meds;
      _log = log;
    });
    _resync();
    thalabToast(context, AppLocalizations.of(context).medDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final todayDoses = dosesOn(_meds, now);
    final adherence = medicationAdherence(_meds, _log, now: now);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.medTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editSheet(),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.medAdd),
      ),
      body: _loading
          ? const ThalabLoading()
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
              children: [
                Text(
                  l10n.medSubtitle,
                  style: TextStyle(color: thalabMuted(context)),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.medical_information_rounded),
                        const SizedBox(width: 10),
                        Expanded(child: Text(l10n.medDisclaimer)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (_meds.isEmpty)
                  FoxEmptyState(
                    mood: FoxMood.happy,
                    title: l10n.medEmptyTitle,
                    subtitle: l10n.medEmptySubtitle,
                    action: ElevatedButton.icon(
                      onPressed: () => _editSheet(),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(l10n.medAdd),
                    ),
                  )
                else ...[
                  Text(
                    l10n.medTodayTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (todayDoses.isEmpty)
                    Text(
                      l10n.medNoDosesToday,
                      style: TextStyle(color: thalabMuted(context)),
                    )
                  else
                    for (final dose in todayDoses) _doseCard(l10n, dose, now),
                  const SizedBox(height: 18),
                  Text(
                    l10n.medAdherenceTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.medAdherenceBody(
                      adherence.scheduled,
                      adherence.taken,
                      adherence.skipped,
                      adherence.unconfirmed,
                    ),
                    style: TextStyle(color: thalabMuted(context)),
                  ),
                  const SizedBox(height: 18),
                  for (final med in _meds) _medTile(l10n, med),
                ],
                const SizedBox(height: 18),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.medHideNameTitle),
                  subtitle: Text(l10n.medHideNameSubtitle),
                  value: _hideName,
                  onChanged: (v) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool(MedicationsStore.hideNameKey, v);
                    if (!mounted) return;
                    setState(() => _hideName = v);
                    _resync();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.medBackupTitle),
                  subtitle: Text(l10n.medBackupSubtitle),
                  value: _backupOptIn,
                  onChanged: (v) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool(MedicationsStore.backupOptInKey, v);
                    if (mounted) setState(() => _backupOptIn = v);
                  },
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.medPrivacyNote,
                  style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                ),
              ],
            ),
    );
  }

  Widget _doseCard(AppLocalizations l10n, DoseOccurrence dose, DateTime now) {
    final status = _log.statusOf(dose);
    final overdue = status == null && dose.at.isBefore(now);
    final minutes = dose.at.hour * 60 + dose.at.minute;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  dose.medication.kind == MedicationKind.measurement
                      ? Icons.monitor_heart_rounded
                      : Icons.medication_rounded,
                  color: ThalabTheme.foxOrange,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dose.medication.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Chip(
                  label: Text(switch (status) {
                    DoseStatus.taken => l10n.medTaken,
                    DoseStatus.skipped => l10n.medSkipped,
                    null => overdue ? l10n.medOverdue : l10n.medUpcoming,
                  }),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                l10n.medDueAt(_timeLabel(minutes)),
                if (dose.medication.doseNote.isNotEmpty)
                  dose.medication.doseNote,
              ].join(' • '),
              style: TextStyle(color: thalabMuted(context)),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (status == null) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ThalabTheme.foxOrange,
                        foregroundColor: ThalabTheme.onAccent,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => _mark(dose, DoseStatus.taken),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(l10n.medMarkTaken),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => _mark(dose, DoseStatus.skipped),
                      child: Text(l10n.medMarkSkipped),
                    ),
                  ),
                ] else
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => _mark(dose, null),
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: Text(l10n.medUndoMark),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _medTile(AppLocalizations l10n, Medication med) {
    final repeatLabel = switch (med.repeat) {
      MedicationRepeat.daily => l10n.medRepeatDaily,
      MedicationRepeat.weekdays =>
        med.weekdays.map((d) => LocaleFormat.weekdayName(l10n, d)).join(' • '),
      MedicationRepeat.interval => l10n.medRepeatInterval,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        minTileHeight: 64,
        leading: Icon(
          med.kind == MedicationKind.measurement
              ? Icons.monitor_heart_rounded
              : Icons.medication_rounded,
          color: med.active ? ThalabTheme.foxOrange : thalabMuted(context),
        ),
        title: Text(med.name),
        subtitle: Text(
          [
            med.timesMinutes.map(_timeLabel).join(' • '),
            repeatLabel,
            if (!med.active) l10n.medPaused,
          ].join('\n'),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: med.active ? l10n.medPause : l10n.medResume,
              icon: Icon(
                med.active
                    ? Icons.pause_circle_outline_rounded
                    : Icons.play_circle_outline_rounded,
              ),
              onPressed: () => _toggleActive(med),
            ),
            IconButton(
              tooltip: l10n.medDelete,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _delete(med),
            ),
          ],
        ),
        onTap: () => _editSheet(existing: med),
      ),
    );
  }
}
