// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/hijri_personal.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

/// شاشة «تقويمي الهجري الشخصي»: مناسبات المستخدم مرتبة بالأقرب،
/// مع عدّاد وتذكير قبلها بيوم/أسبوع/في يومها عبر قناة المناسبات
/// الهجرية القائمة. [initialMonth]/[initialDay]/[initialYear] من
/// محوّل التقويم لحفظ التاريخ المحوَّل بضغطة.
class HijriPersonalScreen extends StatefulWidget {
  final int? initialMonth;
  final int? initialDay;
  final int? initialYear;

  const HijriPersonalScreen({
    super.key,
    this.initialMonth,
    this.initialDay,
    this.initialYear,
  });

  @override
  State<HijriPersonalScreen> createState() => _HijriPersonalScreenState();
}

class _HijriPersonalScreenState extends State<HijriPersonalScreen> {
  List<PersonalHijriEvent> _events = [];
  int _offset = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load().then((_) {
      if (mounted && widget.initialMonth != null) {
        _editSheet(
          prefillMonth: widget.initialMonth,
          prefillDay: widget.initialDay,
          prefillYear: widget.initialYear,
        );
      }
    });
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final events = await HijriPersonalStore.load();
    if (!mounted) return;
    setState(() {
      _events = events;
      _offset = prefs.getInt('hijri_day_offset') ?? 0;
      _loading = false;
    });
  }

  List<String> _monthNames(AppLocalizations l10n) =>
      l10n.hijriMonthNames.split(',');

  Future<void> _editSheet({
    PersonalHijriEvent? existing,
    int? prefillMonth,
    int? prefillDay,
    int? prefillYear,
  }) async {
    final l10n = AppLocalizations.of(context);
    final months = _monthNames(l10n);
    var month = existing?.month ?? prefillMonth ?? 1;
    var remind = existing?.remindDaysBefore ?? 1;
    final nameCtl = TextEditingController(text: existing?.title ?? '');
    final dayCtl = TextEditingController(
      text: '${existing?.day ?? prefillDay ?? 1}',
    );
    final yearCtl = TextEditingController(
      text: existing?.originYear != null
          ? '${existing!.originYear}'
          : (prefillYear != null ? '$prefillYear' : ''),
    );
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
                  existing == null
                      ? l10n.hijriPersonalAdd
                      : l10n.hijriPersonalEdit,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtl,
                  decoration: InputDecoration(
                    labelText: l10n.hijriPersonalName,
                    hintText: l10n.hijriPersonalNameHint,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: dayCtl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: l10n.hijriPersonalDay,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<int>(
                        initialValue: month,
                        decoration: InputDecoration(
                          labelText: l10n.hijriPersonalMonth,
                        ),
                        items: [
                          for (var m = 1; m <= 12; m++)
                            DropdownMenuItem(
                              value: m,
                              child: Text(months[m - 1]),
                            ),
                        ],
                        onChanged: (v) => setSheet(() => month = v ?? 1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: yearCtl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.hijriPersonalOriginYear,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.hijriPersonalRemind,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (value, label) in [
                      (0, l10n.hijriPersonalRemindSameDay),
                      (1, l10n.hijriPersonalRemindOneDay),
                      (7, l10n.hijriPersonalRemindWeek),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: remind == value,
                        onSelected: (_) => setSheet(() => remind = value),
                      ),
                  ],
                ),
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
                      backgroundColor: const Color(0xFFB83A18),
                      foregroundColor: ThalabTheme.onAccent,
                      minimumSize: const Size(0, 50),
                    ),
                    onPressed: () async {
                      final day = int.tryParse(dayCtl.text.trim());
                      if (nameCtl.text.trim().isEmpty ||
                          day == null ||
                          day < 1 ||
                          day > 30) {
                        setSheet(() => error = l10n.hijriPersonalInvalid);
                        return;
                      }
                      final year = int.tryParse(yearCtl.text.trim());
                      await HijriPersonalStore.upsert(
                        PersonalHijriEvent(
                          id: existing?.id ??
                              'hp_${DateTime.now().millisecondsSinceEpoch}',
                          title: nameCtl.text.trim(),
                          month: month,
                          day: day,
                          originYear:
                              year != null && year >= 1356 ? year : null,
                          remindDaysBefore: remind,
                        ),
                      );
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext, true);
                      }
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      existing == null
                          ? l10n.hijriPersonalAdd
                          : l10n.hijriPersonalEdit,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtl.dispose();
    dayCtl.dispose();
    yearCtl.dispose();
    if (saved == true && mounted) {
      Haptics.selectionClick();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).hijriPersonalSaved),
        ),
      );
    }
  }

  Future<void> _delete(PersonalHijriEvent event) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l10n.hijriPersonalDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              MaterialLocalizations.of(dialogContext).cancelButtonLabel,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.hijriPersonalDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await HijriPersonalStore.remove(event.id);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).hijriPersonalDeleted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final months = _monthNames(l10n);
    final now = DateTime.now();
    final rows = <(
      PersonalHijriEvent,
      ({
        DateTime gregorian,
        int hijriYear,
        int daysUntil,
        bool clamped,
      })?,
    )>[
      for (final e in _events)
        (e, nextPersonalOccurrence(e, today: now, offsetDays: _offset)),
    ]..sort((a, b) {
        final da = a.$2?.daysUntil ?? 1 << 30;
        final db = b.$2?.daysUntil ?? 1 << 30;
        return da.compareTo(db);
      });
    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(title: Text(l10n.hijriPersonalTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editSheet(),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.hijriPersonalAdd),
      ),
      body: V6Entrance(
          child: _loading
              ? const ThalabLoading()
              : _events.isEmpty
                  ? FoxEmptyState(
                      mood: FoxMood.happy,
                      title: l10n.hijriPersonalEmptyTitle,
                      subtitle: l10n.hijriPersonalEmptySubtitle,
                      action: ElevatedButton.icon(
                        onPressed: () => _editSheet(),
                        icon: const Icon(Icons.add_rounded),
                        label: Text(l10n.hijriPersonalAdd),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
                      children: [
                        Text(
                          l10n.hijriPersonalSubtitle,
                          style: TextStyle(color: thalabMuted(context)),
                        ),
                        const SizedBox(height: 16),
                        for (final (event, next) in rows)
                          Card(
                            child: ListTile(
                              minTileHeight: 64,
                              leading: Icon(
                                Icons.event_rounded,
                                color: const Color(0xFFB83A18),
                              ),
                              title: Text(event.title),
                              subtitle: Text(
                                [
                                  if (next != null)
                                    l10n.hijriPersonalDateLabel(
                                      next.clamped ? event.day - 1 : event.day,
                                      months[event.month - 1],
                                      next.hijriYear,
                                    ),
                                  if (next != null && next.clamped)
                                    l10n.hijriPersonalClamped,
                                  if (event.originYear != null && next != null)
                                    l10n.hijriPersonalTurning(
                                      next.hijriYear - event.originYear!,
                                    ),
                                ].join('\n'),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Chip(
                                    label: Text(
                                      next == null
                                          ? '—'
                                          : next.daysUntil == 0
                                              ? l10n.hijriPersonalToday
                                              : next.daysUntil == 1
                                                  ? l10n.hijriPersonalTomorrow
                                                  : l10n.hijriPersonalInDays(
                                                      next.daysUntil),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: l10n.hijriPersonalDelete,
                                    icon: const Icon(
                                        Icons.delete_outline_rounded),
                                    onPressed: () => _delete(event),
                                  ),
                                ],
                              ),
                              onTap: () => _editSheet(existing: event),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.hijriPersonalMoonNote,
                          style: TextStyle(
                              fontSize: 12, color: thalabMuted(context)),
                        ),
                      ],
                    )),
    );
  }
}
