// ركن «ملاحظات سريعة» الموحّد بتصميم الأركان: إضافة وتعديل
// وتثبيت وحذف (مع تراجع) وبحث، وحفظ محلي كامل على الجهاز
// بمفتاح more_quick_notes_v1 وحده، وهو في قائمة سماح النسخ
// الاحتياطي لأنه محتوى المستخدم نفسه لا سر خزنة.
import 'dart:convert';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';
import 'more_corner_design.dart';
import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';
import '../../core/arabic_text.dart';

import 'dart:math' as math;

/// مفتاح حفظ الملاحظات (JSON) وحدود حماية التخزين.
const quickNotesPrefsKey = 'more_quick_notes_v1';
const quickNotesMaxCount = 500;
const quickNotesMaxChars = 4000;

/// ملاحظة واحدة محفوظة محليًا.
class QuickNote {
  const QuickNote({
    required this.id,
    required this.text,
    required this.pinned,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String text;
  final bool pinned;
  final int createdAtMs;
  final int updatedAtMs;

  QuickNote copyWith({String? text, bool? pinned, int? updatedAtMs}) {
    return QuickNote(
      id: id,
      text: text ?? this.text,
      pinned: pinned ?? this.pinned,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'pinned': pinned,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// قراءة متسامحة: أي عنصر تالف يُتخطى بدل إسقاط القائمة كلها،
  /// وملاحظات بلا createdAtMs (صيغة أقدم) تُقرأ بصفر لا تُحذف.
  static QuickNote? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final text = raw['text'];
    if (id is! String || id.isEmpty) return null;
    if (text is! String || text.trim().isEmpty) return null;
    int ms(Object? v) => v is num ? v.toInt() : 0;
    return QuickNote(
      id: id,
      text: text,
      pinned: raw['pinned'] == true,
      createdAtMs: ms(raw['createdAtMs']),
      updatedAtMs: ms(raw['updatedAtMs']),
    );
  }
}

/// فكّ قائمة الملاحظات من JSON محفوظ (تالف = قائمة فارغة، لا تعطل).
List<QuickNote> quickNotesDecode(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return [
      for (final item in decoded)
        if (QuickNote.fromJson(item) case final note?) note,
    ];
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'notes:decode', raw: raw);
    ErrorLog.instance.record(
      'notes: stored notes JSON unreadable',
      StackTrace.current,
      kind: 'notes',
      where: 'notes:decode',
      errorType: '${e.runtimeType}',
    );
    return const [];
  }
}

String quickNotesEncode(List<QuickNote> notes) =>
    jsonEncode([for (final n in notes) n.toJson()]);

/// ترتيب العرض: المثبّتة أولًا، وداخل كل مجموعة الأحدث تعديلًا أولًا.
List<QuickNote> quickNotesSorted(List<QuickNote> notes) {
  final sorted = [...notes];
  sorted.sort((a, b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    return b.updatedAtMs.compareTo(a.updatedAtMs);
  });
  return sorted;
}

class QuickNotesScreen extends StatefulWidget {
  /// ملاحظة بعينها تُفتح للتحرير فور التحميل (نتيجة بحث).
  final String? initialNoteId;
  const QuickNotesScreen({super.key, this.initialNoteId});

  @override
  State<QuickNotesScreen> createState() => _QuickNotesScreenState();
}

class _QuickNotesScreenState extends State<QuickNotesScreen> {
  static const _accent = MoreCornerColors.notes;

  final _composerController = TextEditingController();
  final _searchController = TextEditingController();
  List<QuickNote> _notes = const [];
  String _query = '';
  bool _loaded = false;

  List<QuickNote> get _visible {
    final q = _query.trim();
    if (q.isEmpty) return _notes;
    return [
      for (final n in _notes)
        if (normalizeArabic(n.text).contains(normalizeArabic(q))) n,
    ];
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _composerController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notes = quickNotesSorted(
        quickNotesDecode(prefs.getString(quickNotesPrefsKey)),
      );
      _loaded = true;
    });
    final targetId = widget.initialNoteId;
    if (targetId != null) {
      for (final note in _notes) {
        if (note.id == targetId) {
          await _editNote(note);
          break;
        }
      }
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(quickNotesPrefsKey, quickNotesEncode(_notes));
  }

  void _snack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _addNote() async {
    final text = _composerController.text.trim();
    if (text.isEmpty) return;
    if (_notes.length >= quickNotesMaxCount) {
      _snack(AppLocalizations.of(context).moreNotesLimit(quickNotesMaxCount));
      return;
    }
    Haptics.selectionClick();
    final now = DateTime.now().millisecondsSinceEpoch;
    final note = QuickNote(
      id: '$now-${math.Random().nextInt(1 << 32)}',
      text: text,
      pinned: false,
      createdAtMs: now,
      updatedAtMs: now,
    );
    setState(() {
      _notes = quickNotesSorted([note, ..._notes]);
      _composerController.clear();
    });
    await _persist();
  }

  Future<void> _togglePin(QuickNote note) async {
    Haptics.selectionClick();
    setState(() {
      _notes = quickNotesSorted([
        for (final n in _notes)
          if (n.id == note.id) n.copyWith(pinned: !n.pinned) else n,
      ]);
    });
    await _persist();
  }

  Future<void> _deleteNote(QuickNote note) async {
    Haptics.selectionClick();
    final l10n = AppLocalizations.of(context);
    final removed = note;
    setState(() {
      _notes = [
        for (final n in _notes)
          if (n.id != note.id) n,
      ];
    });
    await _persist();
    _snack(
      l10n.moreNotesDeleted,
      action: SnackBarAction(
        label: l10n.moreNotesUndo,
        onPressed: () async {
          if (!mounted) return;
          setState(() => _notes = quickNotesSorted([removed, ..._notes]));
          await _persist();
        },
      ),
    );
  }

  Future<void> _editNote(QuickNote note) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: note.text);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(l10n.moreNotesEdit),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 6,
            minLines: 3,
            maxLength: quickNotesMaxChars,
            onChanged: (_) => setDialogState(() {}),
            decoration: InputDecoration(
              hintText: l10n.moreNotesHint,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: controller.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(ctx, controller.text.trim()),
              child: Text(l10n.commonSave),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (saved == null || saved == note.text || !mounted) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      _notes = quickNotesSorted([
        for (final n in _notes)
          if (n.id == note.id) n.copyWith(text: saved, updatedAtMs: now) else n,
      ]);
    });
    await _persist();
  }

  String _dateLabel(QuickNote note) {
    final locale = Localizations.localeOf(context).toString();
    final at = DateTime.fromMillisecondsSinceEpoch(note.updatedAtMs);
    return DateFormat.yMMMd(locale).add_Hm().format(at);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visible = _visible;
    return MoreCornerScaffold(
      title: l10n.moreNotesTitle,
      subtitle: l10n.moreNotesSubtitle,
      children: [
        if (!_loaded)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _composerCard(l10n),
          if (_notes.isEmpty) ...[
            moreCornerGap,
            MoreCornerCard(
              icon: Icons.sticky_note_2_rounded,
              accent: _accent,
              title: l10n.moreNotesEmpty,
              subtitle: l10n.moreNotesEmptyHint,
              trailing: const SizedBox.shrink(),
            ),
          ] else ...[
            moreCornerGap,
            _searchField(l10n),
            MoreCornerSectionTitle(
              title: l10n.moreNotesCount(visible.length),
              icon: Icons.sticky_note_2_rounded,
            ),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  l10n.moreNotesNoResults,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.medium,
                    color: ThalabPalette.muted(context),
                  ),
                ),
              ),
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) moreCornerGap,
              _noteCard(visible[i], l10n),
            ],
          ],
        ],
      ],
    );
  }

  Widget _searchField(AppLocalizations l10n) {
    return TextField(
      controller: _searchController,
      onChanged: (v) => setState(() => _query = v),
      style: TextStyle(
        fontSize: ThalabType.bodyLg,
        color: ThalabPalette.text(context),
      ),
      decoration: InputDecoration(
        hintText: l10n.moreNotesSearchHint,
        hintStyle: TextStyle(color: ThalabPalette.muted(context)),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: ThalabPalette.readable(context, _accent),
        ),
        filled: true,
        fillColor: ThalabPalette.background(context),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          borderSide: BorderSide(color: ThalabPalette.border(context)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          borderSide: BorderSide(color: ThalabPalette.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          borderSide: BorderSide(
            color: ThalabPalette.readable(context, _accent),
            width: 1.6,
          ),
        ),
      ),
    );
  }

  Widget _composerCard(AppLocalizations l10n) {
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: _accent,
        emphasized: true,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.edit_note_rounded,
                accent: _accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.moreNotesAdd,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _composerController,
            maxLines: 4,
            minLines: 2,
            maxLength: quickNotesMaxChars,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              color: ThalabPalette.text(context),
              height: ThalabType.bodyLineHeight,
            ),
            decoration: InputDecoration(
              hintText: l10n.moreNotesComposerHint,
              hintStyle: TextStyle(color: ThalabPalette.muted(context)),
              filled: true,
              fillColor: ThalabPalette.background(context),
              counterText: '',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(color: ThalabPalette.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(color: ThalabPalette.border(context)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(
                  color: ThalabPalette.readable(context, _accent),
                  width: 1.6,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _addNote,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.commonAdd),
              style: FilledButton.styleFrom(
                backgroundColor: ThalabPalette.readable(context, _accent),
                foregroundColor: ThalabPalette.isDark(context)
                    ? ThalabPalette.ink
                    : ThalabPalette.ivory,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                ),
                textStyle: const TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.heavy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _noteCard(QuickNote note, AppLocalizations l10n) {
    return Semantics(
      button: true,
      label: note.text,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.card),
          onTap: () => _editNote(note),
          child: Container(
            decoration: moreCornerCardDecoration(
              context,
              accent: _accent,
              emphasized: note.pinned,
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    MoreCornerIcon(
                      icon: note.pinned
                          ? Icons.push_pin_rounded
                          : Icons.sticky_note_2_rounded,
                      accent: _accent,
                      size: 40,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _dateLabel(note),
                        style: TextStyle(
                          fontSize: ThalabType.bodySm,
                          fontWeight: ThalabType.medium,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: note.pinned
                          ? l10n.moreNotesUnpin
                          : l10n.moreNotesPin,
                      icon: Icon(
                        note.pinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        color: ThalabPalette.readable(context, _accent),
                      ),
                      onPressed: () => _togglePin(note),
                    ),
                    IconButton(
                      tooltip: l10n.commonDelete,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: ThalabPalette.muted(context),
                      ),
                      onPressed: () => _deleteNote(note),
                    ),
                    const MoreCornerArrow(accent: _accent),
                    const SizedBox(width: 8),
                  ],
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Text(
                    note.text,
                    style: TextStyle(
                      fontSize: ThalabType.bodyLg,
                      fontWeight: ThalabType.medium,
                      color: ThalabPalette.text(context),
                      height: ThalabType.bodyLineHeight,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
