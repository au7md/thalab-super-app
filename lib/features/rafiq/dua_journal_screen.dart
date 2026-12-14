// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/dua_journal.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/locale_format.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

/// شاشة «دفتر دعائي» (R5): أدعية المستخدم نفسه، ربط اختياري بآية
/// أو ذكر موثّق، وسم «استُجيب» بتاريخ، قفل بوابة اختياري ببصمة
/// الجهاز، تذكير لطيف يومي بنص عام، وموافقة صريحة على دخول
/// النسخة المشفّرة فقط. [initialLink] من ورقة أفعال الآية أو من
/// ذكر موثّق في قارئ الأذكار فيفتح ورقة إنشاء مرتبطة به.
class DuaJournalScreen extends StatefulWidget {
  final DuaLink? initialLink;

  /// حقن للاختبار: بديل مصادقة الجهاز الحقيقية.
  final Future<bool> Function()? authenticateOverride;

  const DuaJournalScreen({
    super.key,
    this.initialLink,
    this.authenticateOverride,
  });

  @override
  State<DuaJournalScreen> createState() => _DuaJournalScreenState();
}

enum _DuaFilter { all, open, answered }

class _DuaJournalScreenState extends State<DuaJournalScreen> {
  List<DuaEntry> _entries = [];
  _DuaFilter _filter = _DuaFilter.all;
  bool _loading = true;
  bool _locked = false;
  bool _lockEnabled = false;
  bool _backupOptIn = false;
  int? _remindMinutes;
  bool _authBusy = false;

  @override
  void initState() {
    super.initState();
    _load().then((_) {
      if (mounted && !_locked && widget.initialLink != null) {
        _editSheet(link: widget.initialLink);
      }
    });
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = await DuaJournalStore.load();
    if (!mounted) return;
    final lockEnabled = prefs.getBool(DuaJournalStore.lockEnabledKey) ?? false;
    setState(() {
      _entries = entries;
      _lockEnabled = lockEnabled;
      _locked = lockEnabled;
      _backupOptIn = prefs.getBool(DuaJournalStore.backupOptInKey) ?? false;
      _remindMinutes = prefs.getInt(DuaJournalStore.remindMinutesKey);
      _loading = false;
    });
  }

  Future<bool> _authenticate() async {
    if (widget.authenticateOverride != null) {
      return widget.authenticateOverride!();
    }
    final l10n = AppLocalizations.of(context);
    final auth = LocalAuthentication();
    try {
      final can =
          await auth.canCheckBiometrics || await auth.isDeviceSupported();
      if (!can) return false;
      return await auth.authenticate(
        localizedReason: l10n.duaAuthReason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _unlock() async {
    if (_authBusy) return;
    _authBusy = true;
    final ok = await _authenticate();
    _authBusy = false;
    if (!mounted) return;
    if (ok) {
      Haptics.selectionClick();
      setState(() => _locked = false);
      if (widget.initialLink != null) {
        _editSheet(link: widget.initialLink);
      }
    } else {
      thalabToast(context, AppLocalizations.of(context).duaUnlockFailed);
    }
  }

  Future<void> _setLock(bool enabled) async {
    final l10n = AppLocalizations.of(context);
    if (enabled && widget.authenticateOverride == null) {
      // لا قفل وهمي: بلا بصمة/رمز جهاز لا يمكن فتحه أصلًا.
      final auth = LocalAuthentication();
      var can = false;
      try {
        can = await auth.canCheckBiometrics || await auth.isDeviceSupported();
      } catch (_) {}
      if (!can) {
        if (mounted) thalabToast(context, l10n.duaLockUnavailable);
        return;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(DuaJournalStore.lockEnabledKey, enabled);
    if (!mounted) return;
    setState(() => _lockEnabled = enabled);
  }

  String _dateLabel(AppLocalizations l10n, int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day} ${LocaleFormat.monthName(l10n, d.month)} ${d.year}';
  }

  String? _linkLabel(AppLocalizations l10n, DuaLink? link) {
    if (link == null) return null;
    return switch (link.kind) {
      DuaLinkKind.verse => l10n.duaLinkedVerse(
          link.surahName.isEmpty ? '${link.surah}' : link.surahName,
          link.verse ?? 0,
        ),
      DuaLinkKind.adhkar =>
        l10n.duaLinkedAdhkar(link.adhkarReference, link.adhkarSource),
    };
  }

  Future<void> _editSheet({DuaEntry? existing, DuaLink? link}) async {
    final l10n = AppLocalizations.of(context);
    final textCtl = TextEditingController(text: existing?.text ?? '');
    final effectiveLink = existing?.link ?? link;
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
                  existing == null ? l10n.duaAdd : l10n.duaEdit,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_linkLabel(l10n, effectiveLink) != null) ...[
                  const SizedBox(height: 8),
                  Chip(
                    avatar: const Icon(Icons.link_rounded, size: 16),
                    label: Text(_linkLabel(l10n, effectiveLink)!),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: textCtl,
                  autofocus: true,
                  minLines: 3,
                  maxLines: 8,
                  maxLength: DuaEntry.maxTextLength,
                  decoration: InputDecoration(
                    labelText: l10n.duaTextLabel,
                    hintText: l10n.duaTextHint,
                    alignLabelWithHint: true,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 6),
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
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4B2A85),
                      foregroundColor: ThalabTheme.onAccent,
                      minimumSize: const Size(0, 50),
                    ),
                    onPressed: () async {
                      if (textCtl.text.trim().isEmpty) {
                        setSheet(() => error = l10n.duaInvalid);
                        return;
                      }
                      final now = DateTime.now().millisecondsSinceEpoch;
                      await DuaJournalStore.upsert(
                        existing?.copyWith(text: textCtl.text.trim()) ??
                            DuaEntry(
                              id: 'dua_$now',
                              text: textCtl.text.trim(),
                              createdAtMs: now,
                              link: effectiveLink,
                            ),
                      );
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
    // التصريف بعد حركة إغلاق الورقة: فوريًا كان يعيد بناء الحقل
    // بمتحكم ميت أثناء الخروج.
    Future<void>.delayed(const Duration(milliseconds: 400), textCtl.dispose);
    if (saved == true && mounted) {
      Haptics.selectionClick();
      await _load();
      if (!mounted) return;
      // أول دعاء مفتوح قد يُفعّل التذكير اللطيف المجدول.
      RafiqNotificationsService.instance.resyncFromSavedLocation();
      thalabToast(context, AppLocalizations.of(context).duaSaved);
    }
  }

  Future<void> _toggleAnswered(DuaEntry entry) async {
    Haptics.selectionClick();
    await DuaJournalStore.upsert(
      entry.answered
          ? entry.copyWith(clearAnswered: true)
          : entry.copyWith(
              answeredAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
    );
    await _load();
    RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _delete(DuaEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l10n.duaDeleteConfirm),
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
    await DuaJournalStore.remove(entry.id);
    await _load();
    if (!mounted) return;
    RafiqNotificationsService.instance.resyncFromSavedLocation();
    thalabToast(context, AppLocalizations.of(context).duaDeleted);
  }

  Future<void> _pickReminder() async {
    final l10n = AppLocalizations.of(context);
    final initial = _remindMinutes == null
        ? const TimeOfDay(hour: 21, minute: 0)
        : TimeOfDay(
            hour: _remindMinutes! ~/ 60,
            minute: _remindMinutes! % 60,
          );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: l10n.duaRemindPick,
    );
    if (picked == null) return;
    final prefs = await SharedPreferences.getInstance();
    final minutes = picked.hour * 60 + picked.minute;
    await prefs.setInt(DuaJournalStore.remindMinutesKey, minutes);
    if (!mounted) return;
    setState(() => _remindMinutes = minutes);
    RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _clearReminder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(DuaJournalStore.remindMinutesKey);
    if (!mounted) return;
    setState(() => _remindMinutes = null);
    RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.duaTitle)),
        body: const ThalabLoading(),
      );
    }
    if (_locked) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.duaTitle)),
        body: FoxEmptyState(
          mood: FoxMood.sleepy,
          title: l10n.duaLockedTitle,
          subtitle: l10n.duaLockedSubtitle,
          action: ElevatedButton.icon(
            onPressed: _unlock,
            icon: const Icon(Icons.lock_open_rounded),
            label: Text(l10n.duaUnlock),
          ),
        ),
      );
    }
    final visible = _entries
        .where((e) => switch (_filter) {
              _DuaFilter.all => true,
              _DuaFilter.open => !e.answered,
              _DuaFilter.answered => e.answered,
            })
        .toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF100C1E) : const Color(0xFFFBF6EC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(l10n.duaTitle,
            style: TextStyle(
                color:
                    isDark ? const Color(0xFFE3D7FA) : const Color(0xFF4B2A85),
                fontWeight: FontWeight.w900)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF4B2A85),
        foregroundColor: Colors.white,
        onPressed: () => _editSheet(),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.duaAdd),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
        children: [
          Text(
            l10n.duaSubtitle,
            style: TextStyle(color: thalabMuted(context)),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              for (final (filter, label) in [
                (_DuaFilter.all, l10n.duaFilterAll),
                (_DuaFilter.open, l10n.duaFilterOpen),
                (_DuaFilter.answered, l10n.duaFilterAnswered),
              ])
                ChoiceChip(
                  label: Text(label),
                  selectedColor: const Color(0xFF4B2A85),
                  labelStyle: TextStyle(
                      color: _filter == filter ? Colors.white : null,
                      fontWeight: FontWeight.w800),
                  selected: _filter == filter,
                  onSelected: (_) => setState(() => _filter = filter),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_entries.isEmpty)
            FoxEmptyState(
              mood: FoxMood.happy,
              title: l10n.duaEmptyTitle,
              subtitle: l10n.duaEmptySubtitle,
              action: ElevatedButton.icon(
                onPressed: () => _editSheet(),
                icon: const Icon(Icons.add_rounded),
                label: Text(l10n.duaAdd),
              ),
            )
          else if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(
                l10n.duaFilterEmpty,
                textAlign: TextAlign.center,
                style: TextStyle(color: thalabMuted(context)),
              ),
            )
          else
            for (final entry in visible) _entryCard(l10n, entry),
          const SizedBox(height: 18),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.duaLockTitle),
            subtitle: Text(l10n.duaLockSubtitle),
            value: _lockEnabled,
            onChanged: _setLock,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 56,
            leading: const Icon(Icons.notifications_none_rounded),
            title: Text(l10n.duaRemindTitle),
            subtitle: Text(
              _remindMinutes == null
                  ? l10n.duaRemindOff
                  : l10n.duaRemindAt(
                      TimeOfDay(
                        hour: _remindMinutes! ~/ 60,
                        minute: _remindMinutes! % 60,
                      ).format(context),
                    ),
            ),
            trailing: _remindMinutes == null
                ? null
                : IconButton(
                    tooltip: l10n.duaRemindOff,
                    icon: const Icon(Icons.notifications_off_rounded),
                    onPressed: _clearReminder,
                  ),
            onTap: _pickReminder,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.duaBackupTitle),
            subtitle: Text(l10n.duaBackupSubtitle),
            value: _backupOptIn,
            onChanged: (v) async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool(DuaJournalStore.backupOptInKey, v);
              if (mounted) setState(() => _backupOptIn = v);
            },
          ),
          const SizedBox(height: 10),
          Text(
            l10n.duaPrivacyNote,
            style: TextStyle(fontSize: 12, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _entryCard(AppLocalizations l10n, DuaEntry entry) {
    final linkLabel = _linkLabel(l10n, entry.link);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FadeSlideIn(
      child: Card(
        color: isDark ? const Color(0xFF1B1530) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: entry.answered
                ? const Color(0xFFC9A24B).withValues(alpha: 0.7)
                : const Color(0xFF4B2A85).withValues(alpha: 0.25),
            width: 1.2,
          ),
        ),
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Chip(
                    avatar: const Icon(Icons.person_rounded, size: 16),
                    label: Text(l10n.duaYours),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (entry.answered) ...[
                    const SizedBox(width: 8),
                    Chip(
                      avatar: const Icon(Icons.check_circle_rounded, size: 16),
                      label: Text(l10n.duaAnswered),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    tooltip: l10n.duaEdit,
                    icon: const Icon(Icons.edit_rounded),
                    onPressed: () => _editSheet(existing: entry),
                  ),
                  IconButton(
                    tooltip: l10n.duaDelete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => _delete(entry),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(entry.text,
                  style: const TextStyle(fontSize: 16, height: 1.6)),
              if (linkLabel != null) ...[
                const SizedBox(height: 8),
                Text(
                  linkLabel,
                  style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                entry.answered
                    ? l10n.duaAnsweredOn(_dateLabel(l10n, entry.answeredAtMs!))
                    : l10n.duaCreatedOn(_dateLabel(l10n, entry.createdAtMs)),
                style: TextStyle(fontSize: 12, color: thalabMuted(context)),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () => _toggleAnswered(entry),
                  icon: Icon(
                    entry.answered
                        ? Icons.undo_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 18,
                  ),
                  label: Text(
                    entry.answered
                        ? l10n.duaUnmarkAnswered
                        : l10n.duaMarkAnswered,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
