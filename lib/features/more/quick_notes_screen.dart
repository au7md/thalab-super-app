// «دفتر الثعلب» المعتمد من أحمد 2026-12-26: دفتر أوراق بفهارس
// بعدّاداتها، وكل ملاحظة ورقة بعمود ملوّن ككعب كتاب. الأنواع:
// نص مسطّر، قائمة مهام تُشطب، صورة من الجهاز أو الكاميرا، رسم
// باليد، وصوت بموجة وكلام مكتوب قابل للبحث. قوالب جاهزة وأدراج
// (كل الأوراق/المثبّتة/التذكيرات/الأرشيف/السلة/الوسوم) وضغطة
// طويلة بلون سريع وكل الإجراءات.
// الحفظ محلي بمفتاح more_quick_notes_v1 (في قائمة سماح النسخ
// الاحتياطي لأنه محتوى المستخدم نفسه)، وملفات الصور والصوت في
// مجلد التطبيق الخاص fox_notebook_media ويشير إليها JSON بالاسم
// فقط. البيانات القديمة {id,text,pinned,createdAtMs,updatedAtMs}
// تُقرأ كما هي وتُرحّل بإضافة حقول اختيارية بلا أي فقد.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/arabic_text.dart';
import '../../core/corrupt_json_quarantine.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/haptics.dart';
import '../../core/transitions.dart';
import '../../l10n/app_localizations.dart';
import '../music/audio_channel_hub.dart';
import '../music/recording_logic.dart';
import 'more_corner_design.dart';
import 'vault2/vault2_picker.dart';

part 'quick_notes_media_part.dart';

/// مفتاح حفظ الملاحظات (JSON) وحدود حماية التخزين.
const quickNotesPrefsKey = 'more_quick_notes_v1';
const quickNotesMaxCount = 500;
const quickNotesMaxChars = 4000;
const quickNotesMaxTitleChars = 200;
const quickNotesMaxItems = 200;
const quickNotesMaxItemChars = 500;
const quickNotesMaxLabels = 10;
const quickNotesMaxLabelChars = 30;
const quickNotesMaxImages = 12;
const quickNotesMaxImageBytes = 15 * 1024 * 1024;
const quickNotesMaxStrokes = 400;
const quickNotesMaxStrokePoints = 24000;
const quickNotesTrashDays = 30;

/// نوع الورقة في الدفتر. القيم النصية ثابتة على القرص.
enum QuickNoteKind { text, checklist, image, drawing, audio }

/// خط رسم واحد: نقاط طبيعية 0..1 من مساحة اللوحة حتى يبقى
/// الرسم نفسه على أي مقاس شاشة، ولون وسمك وأداة (قلم/فرشة/ممحاة).
class QuickNoteStroke {
  const QuickNoteStroke({
    required this.colorValue,
    required this.width,
    required this.points,
    this.erase = false,
  });

  final int colorValue;
  final double width;
  final List<Offset> points;
  final bool erase;

  Map<String, Object?> toJson() => {
    'c': colorValue,
    'w': width,
    if (erase) 'e': true,
    'p': [
      for (final point in points)
        [
          double.parse(point.dx.toStringAsFixed(3)),
          double.parse(point.dy.toStringAsFixed(3)),
        ],
    ],
  };

  static QuickNoteStroke? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final rawPoints = raw['p'];
    if (rawPoints is! List || rawPoints.isEmpty) return null;
    final points = <Offset>[];
    for (final entry in rawPoints) {
      if (entry is List && entry.length >= 2) {
        final x = entry[0];
        final y = entry[1];
        if (x is num && y is num) {
          points.add(
            Offset(x.toDouble().clamp(0, 1), y.toDouble().clamp(0, 1)),
          );
        }
      }
    }
    if (points.isEmpty) return null;
    final color = raw['c'];
    final width = raw['w'];
    return QuickNoteStroke(
      colorValue: color is num ? color.toInt() : 0xFF2B2118,
      width: width is num ? width.toDouble().clamp(1, 40) : 3,
      points: points,
      erase: raw['e'] == true,
    );
  }
}

/// عنصر واحد في قائمة مهام ملاحظة.
class QuickNoteItem {
  const QuickNoteItem({required this.text, this.done = false});

  final String text;
  final bool done;

  QuickNoteItem copyWith({String? text, bool? done}) =>
      QuickNoteItem(text: text ?? this.text, done: done ?? this.done);

  Map<String, Object?> toJson() => {'text': text, 'done': done};

  static QuickNoteItem? fromJson(Object? raw) {
    if (raw is String) {
      final t = raw.trim();
      return t.isEmpty ? null : QuickNoteItem(text: t);
    }
    if (raw is! Map) return null;
    final text = raw['text'];
    if (text is! String || text.trim().isEmpty) return null;
    return QuickNoteItem(text: text, done: raw['done'] == true);
  }
}

const _unset = Object();

/// ملاحظة واحدة محفوظة محليًا. الحقول الأصلية (id/text/pinned/
/// createdAtMs/updatedAtMs) كما هي، والباقي اختياري بقيم افتراضية
/// حتى تُقرأ البيانات القديمة وتُكتب موسّعة بلا فقد.
class QuickNote {
  const QuickNote({
    required this.id,
    required this.text,
    required this.pinned,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.title = '',
    this.colorIndex = 0,
    this.archived = false,
    this.labels = const [],
    this.reminderAtMs,
    this.isChecklist = false,
    this.items = const [],
    this.kind = QuickNoteKind.text,
    this.imageNames = const [],
    this.strokes = const [],
    this.audioName,
    this.audioDurationMs = 0,
    this.audioWave = const [],
    this.transcript = '',
    this.trashedAtMs,
  });

  final String id;
  final String text;
  final bool pinned;
  final int createdAtMs;
  final int updatedAtMs;

  /// عنوان اختياري فوق النص.
  final String title;

  /// فهرس لون الملاحظة في [quickNoteColors] (0 = الافتراضي).
  final int colorIndex;
  final bool archived;
  final List<String> labels;

  /// موعد التذكير (epoch ms) أو null بلا تذكير.
  final int? reminderAtMs;

  /// قائمة مهام بدل نص حر؛ [items] هي المحتوى حينها.
  final bool isChecklist;
  final List<QuickNoteItem> items;

  /// نوع الورقة الأساسي؛ المحتوى المختلط يبقى ممكنًا (صورة مع
  /// نص، صوت مع كلام مكتوب) والنوع يوجّه العرض والإنشاء فقط.
  final QuickNoteKind kind;

  /// أسماء ملفات الصور داخل مجلد وسائط الدفتر (لا مسارات كاملة
  /// حتى يبقى JSON صالحًا لو تغيّر مسار التطبيق).
  final List<String> imageNames;

  /// خطوط الرسم باليد.
  final List<QuickNoteStroke> strokes;

  /// اسم ملف التسجيل الصوتي ومدته وموجته (مستويات 0..1) وكلامه
  /// المكتوب بالإملاء أو يدويًا، قابل للبحث.
  final String? audioName;
  final int audioDurationMs;
  final List<double> audioWave;
  final String transcript;

  /// وقت النقل للسلة؛ تُحذف نهائيًا بعد [quickNotesTrashDays].
  final int? trashedAtMs;

  bool get trashed => trashedAtMs != null;
  bool get hasMedia =>
      imageNames.isNotEmpty || strokes.isNotEmpty || audioName != null;

  bool get isEmpty =>
      title.trim().isEmpty &&
      text.trim().isEmpty &&
      transcript.trim().isEmpty &&
      !hasMedia &&
      items.every((i) => i.text.trim().isEmpty);

  /// نص المشاركة/الإشعار: العنوان ثم النص أو عناصر المهام.
  String get shareText {
    final parts = <String>[
      if (isChecklist)
        items
            .where((i) => i.text.trim().isNotEmpty)
            .map((i) => '${i.done ? '☑' : '☐'} ${i.text.trim()}')
            .join('\n')
      else
        text.trim(),
      if (transcript.trim().isNotEmpty) transcript.trim(),
    ].where((part) => part.isNotEmpty).toList();
    final body = parts.join('\n');
    final t = title.trim();
    if (t.isEmpty) return body;
    return body.isEmpty ? t : '$t\n$body';
  }

  QuickNote copyWith({
    String? text,
    bool? pinned,
    int? updatedAtMs,
    String? title,
    int? colorIndex,
    bool? archived,
    List<String>? labels,
    Object? reminderAtMs = _unset,
    bool? isChecklist,
    List<QuickNoteItem>? items,
    QuickNoteKind? kind,
    List<String>? imageNames,
    List<QuickNoteStroke>? strokes,
    Object? audioName = _unset,
    int? audioDurationMs,
    List<double>? audioWave,
    String? transcript,
    Object? trashedAtMs = _unset,
  }) {
    return QuickNote(
      id: id,
      text: text ?? this.text,
      pinned: pinned ?? this.pinned,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      title: title ?? this.title,
      colorIndex: colorIndex ?? this.colorIndex,
      archived: archived ?? this.archived,
      labels: labels ?? this.labels,
      reminderAtMs: identical(reminderAtMs, _unset)
          ? this.reminderAtMs
          : reminderAtMs as int?,
      isChecklist: isChecklist ?? this.isChecklist,
      items: items ?? this.items,
      kind: kind ?? this.kind,
      imageNames: imageNames ?? this.imageNames,
      strokes: strokes ?? this.strokes,
      audioName: identical(audioName, _unset)
          ? this.audioName
          : audioName as String?,
      audioDurationMs: audioDurationMs ?? this.audioDurationMs,
      audioWave: audioWave ?? this.audioWave,
      transcript: transcript ?? this.transcript,
      trashedAtMs: identical(trashedAtMs, _unset)
          ? this.trashedAtMs
          : trashedAtMs as int?,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'pinned': pinned,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
    if (title.isNotEmpty) 'title': title,
    if (colorIndex != 0) 'color': colorIndex,
    if (archived) 'archived': true,
    if (labels.isNotEmpty) 'labels': labels,
    if (reminderAtMs != null) 'reminderAtMs': reminderAtMs,
    if (isChecklist) 'checklist': true,
    if (items.isNotEmpty) 'items': [for (final i in items) i.toJson()],
    if (kind != QuickNoteKind.text) 'kind': kind.name,
    if (imageNames.isNotEmpty) 'images': imageNames,
    if (strokes.isNotEmpty) 'strokes': [for (final st in strokes) st.toJson()],
    if (audioName != null) 'audio': audioName,
    if (audioDurationMs > 0) 'audioMs': audioDurationMs,
    if (audioWave.isNotEmpty)
      'wave': [for (final v in audioWave) double.parse(v.toStringAsFixed(2))],
    if (transcript.isNotEmpty) 'transcript': transcript,
    if (trashedAtMs != null) 'trashedAtMs': trashedAtMs,
  };

  /// قراءة متسامحة: أي عنصر تالف يُتخطى بدل إسقاط القائمة كلها،
  /// وملاحظات بلا createdAtMs (صيغة أقدم) تُقرأ بصفر لا تُحذف.
  /// الصيغة القديمة (text فقط) تُرحّل بحقول اختيارية افتراضية.
  static QuickNote? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    final text = raw['text'] is String ? raw['text'] as String : '';
    final title = raw['title'] is String ? raw['title'] as String : '';
    final items = <QuickNoteItem>[
      if (raw['items'] is List)
        for (final item in raw['items'] as List)
          if (QuickNoteItem.fromJson(item) case final parsed?) parsed,
    ];
    final imageNames = <String>[
      if (raw['images'] is List)
        for (final name in raw['images'] as List)
          if (name is String && name.isNotEmpty && !name.contains('/')) name,
    ].take(quickNotesMaxImages).toList();
    final strokes = <QuickNoteStroke>[
      if (raw['strokes'] is List)
        for (final stroke in raw['strokes'] as List)
          if (QuickNoteStroke.fromJson(stroke) case final parsed?) parsed,
    ].take(quickNotesMaxStrokes).toList();
    final audioName =
        raw['audio'] is String &&
            (raw['audio'] as String).isNotEmpty &&
            !(raw['audio'] as String).contains('/')
        ? raw['audio'] as String
        : null;
    final transcript = raw['transcript'] is String
        ? raw['transcript'] as String
        : '';
    if (text.trim().isEmpty &&
        title.trim().isEmpty &&
        items.isEmpty &&
        imageNames.isEmpty &&
        strokes.isEmpty &&
        audioName == null &&
        transcript.trim().isEmpty) {
      return null;
    }
    int ms(Object? v) => v is num ? v.toInt() : 0;
    final labels = <String>[];
    if (raw['labels'] is List) {
      for (final label in raw['labels'] as List) {
        if (label is String && label.trim().isNotEmpty) {
          final clean = label.trim();
          if (!labels.contains(clean)) labels.add(clean);
        }
      }
    }
    final color = raw['color'];
    final reminder = raw['reminderAtMs'];
    final audioMs = raw['audioMs'];
    final trashed = raw['trashedAtMs'];
    final wave = <double>[
      if (raw['wave'] is List)
        for (final v in raw['wave'] as List)
          if (v is num) v.toDouble().clamp(0, 1),
    ].take(160).toList();
    final kind = switch (raw['kind']) {
      'checklist' => QuickNoteKind.checklist,
      'image' => QuickNoteKind.image,
      'drawing' => QuickNoteKind.drawing,
      'audio' => QuickNoteKind.audio,
      _ =>
        (raw['checklist'] == true || items.isNotEmpty)
            ? QuickNoteKind.checklist
            : QuickNoteKind.text,
    };
    return QuickNote(
      id: id,
      text: text,
      pinned: raw['pinned'] == true,
      createdAtMs: ms(raw['createdAtMs']),
      updatedAtMs: ms(raw['updatedAtMs']),
      title: title,
      colorIndex: color is num
          ? color.toInt().clamp(0, quickNoteColors.length - 1)
          : 0,
      archived: raw['archived'] == true,
      labels: labels.take(quickNotesMaxLabels).toList(),
      reminderAtMs: reminder is num && reminder > 0 ? reminder.toInt() : null,
      isChecklist: raw['checklist'] == true || items.isNotEmpty,
      items: items.take(quickNotesMaxItems).toList(),
      kind: kind,
      imageNames: imageNames,
      strokes: strokes,
      audioName: audioName,
      audioDurationMs: audioMs is num ? audioMs.toInt() : 0,
      audioWave: wave,
      transcript: transcript,
      trashedAtMs: trashed is num && trashed > 0 ? trashed.toInt() : null,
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

/// لوحة ألوان ملاحظة هادية: خلفية فاتحة نهارًا ودرجة عميقة
/// دافئة ليلًا، والأول افتراضي (سطح البطاقة) بهوية صفراء الركن.
class QuickNoteColor {
  const QuickNoteColor(this.light, this.dark);
  final Color light;
  final Color dark;
  Color of(BuildContext context) =>
      ThalabPalette.isDark(context) ? dark : light;
}

const quickNoteColors = <QuickNoteColor>[
  QuickNoteColor(Color(0xFFFFFFFF), Color(0xFF1E1915)),
  QuickNoteColor(Color(0xFFFFF3C4), Color(0xFF4A3A14)),
  QuickNoteColor(Color(0xFFFFE3C2), Color(0xFF4A2E16)),
  QuickNoteColor(Color(0xFFFBDCE0), Color(0xFF47232A)),
  QuickNoteColor(Color(0xFFDFF0D8), Color(0xFF26391F)),
  QuickNoteColor(Color(0xFFD6EAF8), Color(0xFF1D3348)),
  QuickNoteColor(Color(0xFFE6DEF5), Color(0xFF322A4A)),
  QuickNoteColor(Color(0xFFF1E4D0), Color(0xFF3E3222)),
];

/// معرّف إشعار تذكير ثابت عبر الإقلاعات (FNV-1a لمعرّف الملاحظة)
/// في نطاق 20000..29999 بعيدًا عن نطاقات رفيق/التركيز/المنبّه.
int quickNoteReminderNotificationId(String noteId) {
  var hash = 0x811c9dc5;
  for (final unit in noteId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return 20000 + (hash % 10000);
}

enum _NotesFilter { all, pinned, reminders, labels, archive, trash }

enum _NotesSort { newest, oldest, reminder }

class QuickNotesScreen extends StatefulWidget {
  /// ملاحظة بعينها تُفتح للتحرير فور التحميل (نتيجة بحث).
  final String? initialNoteId;
  const QuickNotesScreen({super.key, this.initialNoteId});

  @override
  State<QuickNotesScreen> createState() => _QuickNotesScreenState();
}

class _QuickNotesScreenState extends State<QuickNotesScreen> {
  static const _accent = MoreCornerColors.notes;

  final _searchController = TextEditingController();
  final _notifications = FlutterLocalNotificationsPlugin();
  List<QuickNote> _notes = const [];
  String _query = '';
  _NotesFilter _filter = _NotesFilter.all;
  _NotesSort _sort = _NotesSort.newest;
  String? _selectedLabel;
  bool _loaded = false;
  bool _gridView = false;
  int _defaultColor = 1;

  List<String> get _allLabels {
    final labels = <String>{for (final n in _notes) ...n.labels}.toList()
      ..sort();
    return labels;
  }

  bool _matchesQuery(QuickNote n, String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    final haystack = normalizeArabic(
      [
        n.title,
        n.text,
        n.transcript,
        ...n.labels,
        for (final i in n.items) i.text,
      ].join(' '),
    );
    return haystack.contains(normalizedQuery);
  }

  List<QuickNote> get _visible {
    final q = normalizeArabic(_query.trim());
    final visible = [
      for (final n in _notes)
        if (_matchesQuery(n, q) &&
            switch (_filter) {
              _NotesFilter.all => !n.archived && !n.trashed,
              _NotesFilter.pinned => !n.archived && !n.trashed && n.pinned,
              _NotesFilter.reminders =>
                !n.archived && !n.trashed && n.reminderAtMs != null,
              _NotesFilter.labels =>
                !n.archived &&
                    !n.trashed &&
                    (_selectedLabel == null
                        ? n.labels.isNotEmpty
                        : n.labels.contains(_selectedLabel)),
              _NotesFilter.archive => n.archived && !n.trashed,
              _NotesFilter.trash => n.trashed,
            })
          n,
    ];
    visible.sort((a, b) {
      if (a.pinned != b.pinned && _filter == _NotesFilter.all) {
        return a.pinned ? -1 : 1;
      }
      return switch (_sort) {
        _NotesSort.newest => b.updatedAtMs.compareTo(a.updatedAtMs),
        _NotesSort.oldest => a.updatedAtMs.compareTo(b.updatedAtMs),
        _NotesSort.reminder => (a.reminderAtMs ?? 1 << 62).compareTo(
          b.reminderAtMs ?? 1 << 62,
        ),
      };
    });
    return visible;
  }

  int _countFor(_NotesFilter filter) => switch (filter) {
    _NotesFilter.all => _notes.where((n) => !n.archived && !n.trashed).length,
    _NotesFilter.pinned =>
      _notes.where((n) => !n.archived && !n.trashed && n.pinned).length,
    _NotesFilter.reminders =>
      _notes
          .where((n) => !n.archived && !n.trashed && n.reminderAtMs != null)
          .length,
    _NotesFilter.labels =>
      _notes
          .where((n) => !n.archived && !n.trashed && n.labels.isNotEmpty)
          .length,
    _NotesFilter.archive =>
      _notes.where((n) => n.archived && !n.trashed).length,
    _NotesFilter.trash => _notes.where((n) => n.trashed).length,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final decoded = quickNotesDecode(prefs.getString(quickNotesPrefsKey));
    // سلة أقدم من المهلة تُحذف نهائيًا مع ملفاتها عند الفتح.
    final cutoff =
        DateTime.now().millisecondsSinceEpoch -
        quickNotesTrashDays * Duration.millisecondsPerDay;
    final expired = [
      for (final n in decoded)
        if (n.trashedAtMs != null && n.trashedAtMs! < cutoff) n,
    ];
    if (expired.isNotEmpty) {
      for (final note in expired) {
        await _NoteMediaStore.deleteNames(_NoteMediaStore.namesOf(note));
      }
    }
    if (!mounted) return;
    setState(() {
      _notes = quickNotesSorted([
        for (final n in decoded)
          if (!expired.contains(n)) n,
      ]);
      _gridView = prefs.getBool('more_notes_grid_view') ?? false;
      _defaultColor = (prefs.getInt('more_notes_default_color') ?? 1).clamp(
        0,
        quickNoteColors.length - 1,
      );
      _sort = switch (prefs.getString('more_notes_sort')) {
        'oldest' => _NotesSort.oldest,
        'reminder' => _NotesSort.reminder,
        _ => _NotesSort.newest,
      };
      _loaded = true;
    });
    if (expired.isNotEmpty) _persist();
    // إعادة جدولة التذكيرات المستقبلية: الإلغاء ثم الجدولة بنفس
    // المعرّف الثابت عملية متماثلة تصلح أي جدولة ضاعت.
    for (final note in _notes) {
      if (!note.trashed &&
          note.reminderAtMs != null &&
          note.reminderAtMs! > DateTime.now().millisecondsSinceEpoch) {
        _scheduleReminder(note);
      }
    }
    final targetId = widget.initialNoteId;
    if (targetId != null) {
      for (final note in _notes) {
        if (note.id == targetId) {
          await _openEditor(note);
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

  // ---- تذكير بإشعار محلي (نفس بنية مؤقّت التركيز: الإضافة مهيأة
  // عند الإقلاع، لحظة مطلقة UTC، حمولة 'notes' تفتح هذا الركن) ----

  Future<void> _scheduleReminder(
    QuickNote note, {
    bool requestPermission = false,
  }) async {
    final atMs = note.reminderAtMs;
    final id = quickNoteReminderNotificationId(note.id);
    try {
      await _notifications.cancel(id);
      if (atMs == null || atMs <= DateTime.now().millisecondsSinceEpoch) {
        return;
      }
      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (requestPermission) {
        await android?.requestNotificationsPermission();
      }
      final exact = await android?.canScheduleExactNotifications() ?? false;
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      var body = note.shareText.replaceAll('\n', ' · ');
      if (body == note.title.trim()) body = '';
      await _notifications.zonedSchedule(
        id,
        note.title.trim().isEmpty
            ? l10n.moreNotesReminderTitle
            : note.title.trim(),
        body.length > 140 ? '${body.substring(0, 140)}…' : body,
        tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, atMs),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'quick_notes',
            l10n.moreNotesReminderChannel,
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
            autoCancel: true,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'notes',
      );
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:reminder-schedule');
    }
  }

  Future<void> _cancelReminder(QuickNote note) async {
    try {
      await _notifications.cancel(quickNoteReminderNotificationId(note.id));
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'notes:reminder-cancel');
    }
  }

  // ---- عمليات القائمة ----

  /// إدخال/تحديث ملاحظة وحفظها، وإعادة جدولة تذكيرها إن تغيّر.
  void _upsert(QuickNote note, {bool reminderJustSet = false}) {
    QuickNote? previous;
    for (final n in _notes) {
      if (n.id == note.id) previous = n;
    }
    setState(() {
      _notes = quickNotesSorted([
        note,
        for (final n in _notes)
          if (n.id != note.id) n,
      ]);
    });
    _persist();
    if (previous?.reminderAtMs != note.reminderAtMs || reminderJustSet) {
      _scheduleReminder(
        note,
        requestPermission: reminderJustSet || previous == null,
      );
    }
  }

  void _togglePin(QuickNote note) {
    Haptics.selectionClick();
    _upsert(note.copyWith(pinned: !note.pinned));
  }

  void _toggleArchive(QuickNote note) {
    Haptics.selectionClick();
    final l10n = AppLocalizations.of(context);
    final updated = note.copyWith(archived: !note.archived);
    _upsert(updated);
    _snack(
      updated.archived ? l10n.moreNotesArchived : l10n.moreNotesUnarchived,
      action: SnackBarAction(
        label: l10n.moreNotesUndo,
        onPressed: () => _upsert(note),
      ),
    );
  }

  /// الحذف من الدفتر نقل للسلة بتراجع؛ الحذف النهائي من السلة.
  void _deleteNote(QuickNote note) {
    Haptics.selectionClick();
    final l10n = AppLocalizations.of(context);
    final trashed = note.copyWith(
      trashedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _upsert(trashed);
    _cancelReminder(note);
    _snack(
      l10n.moreNotesTrashed,
      action: SnackBarAction(
        label: l10n.moreNotesUndo,
        onPressed: () {
          _upsert(note);
          _scheduleReminder(note);
        },
      ),
    );
  }

  void _restoreNote(QuickNote note) {
    Haptics.selectionClick();
    final restored = note.copyWith(trashedAtMs: null);
    _upsert(restored);
    _scheduleReminder(restored);
    _snack(AppLocalizations.of(context).moreNotesRestored);
  }

  Future<void> _deleteForever(QuickNote note) async {
    Haptics.selectionClick();
    setState(() {
      _notes = [
        for (final n in _notes)
          if (n.id != note.id) n,
      ];
    });
    _persist();
    _cancelReminder(note);
    await _NoteMediaStore.deleteNames(_NoteMediaStore.namesOf(note));
    if (mounted) _snack(AppLocalizations.of(context).moreNotesDeleted);
  }

  Future<void> _duplicateNote(QuickNote note) async {
    if (_notes.length >= quickNotesMaxCount) {
      _snack(AppLocalizations.of(context).moreNotesLimit(quickNotesMaxCount));
      return;
    }
    Haptics.selectionClick();
    final now = DateTime.now().millisecondsSinceEpoch;
    final copy = await _NoteMediaStore.duplicateMedia(
      note.copyWith(
        // معرّف ووقتان جديدان، وبلا تذكير ولا سلة في النسخة.
        updatedAtMs: now,
        reminderAtMs: null,
        trashedAtMs: null,
      ),
    );
    // copyWith لا يغيّر id/createdAtMs، فنبني النسخة صراحة.
    final duplicated = QuickNote(
      id: '$now-${math.Random().nextInt(1 << 32)}',
      text: copy.text,
      pinned: copy.pinned,
      createdAtMs: now,
      updatedAtMs: now,
      title: copy.title,
      colorIndex: copy.colorIndex,
      archived: copy.archived,
      labels: copy.labels,
      isChecklist: copy.isChecklist,
      items: copy.items,
      kind: copy.kind,
      imageNames: copy.imageNames,
      strokes: copy.strokes,
      audioName: copy.audioName,
      audioDurationMs: copy.audioDurationMs,
      audioWave: copy.audioWave,
      transcript: copy.transcript,
    );
    _upsert(duplicated);
    if (mounted) _snack(AppLocalizations.of(context).moreNotesDuplicated);
  }

  void _toggleItem(QuickNote note, int index) {
    Haptics.selectionClick();
    final items = [...note.items];
    if (index < 0 || index >= items.length) return;
    items[index] = items[index].copyWith(done: !items[index].done);
    _upsert(
      note.copyWith(
        items: items,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> _newNote({
    QuickNoteKind kind = QuickNoteKind.text,
    String title = '',
    String text = '',
    List<QuickNoteItem> items = const [],
  }) async {
    if (_notes.length >= quickNotesMaxCount) {
      _snack(AppLocalizations.of(context).moreNotesLimit(quickNotesMaxCount));
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final checklist = kind == QuickNoteKind.checklist;
    final note = QuickNote(
      id: '$now-${math.Random().nextInt(1 << 32)}',
      text: text,
      pinned: false,
      createdAtMs: now,
      updatedAtMs: now,
      title: title,
      colorIndex: _defaultColor,
      isChecklist: checklist,
      items: checklist
          ? (items.isEmpty ? const [QuickNoteItem(text: '')] : items)
          : const [],
      kind: kind,
    );
    await _openEditor(note, isNew: true);
  }

  /// ورقة جديدة: الأنواع الخمسة كأوراق مفرودة وقوالب جاهزة.
  Future<void> _newSheet() async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        Widget typeTile(
          IconData icon,
          String label,
          String hint,
          QuickNoteKind kind,
        ) {
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
              onTap: () {
                Navigator.pop(sheetContext);
                _newNote(kind: kind);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 6,
                ),
                decoration: moreCornerCardDecoration(
                  sheetContext,
                  accent: _accent,
                  radius: ThalabRadius.lg,
                ),
                child: Column(
                  children: [
                    Icon(
                      icon,
                      size: 27,
                      color: ThalabPalette.readable(sheetContext, _accent),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: ThalabType.body,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(sheetContext),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hint,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: ThalabType.captionLg,
                        fontWeight: ThalabType.medium,
                        color: ThalabPalette.muted(sheetContext),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        Widget templateChip(
          String label,
          QuickNoteKind kind, {
          String text = '',
          List<QuickNoteItem> items = const [],
        }) {
          return ActionChip(
            label: Text(label),
            onPressed: () {
              Navigator.pop(sheetContext);
              _newNote(kind: kind, title: label, text: text, items: items);
            },
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 2, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.moreNotesNewSheet,
                  style: TextStyle(
                    fontSize: ThalabType.title,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(sheetContext),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    typeTile(
                      Icons.edit_note_rounded,
                      l10n.moreNotesKindText,
                      l10n.moreNotesKindTextHint,
                      QuickNoteKind.text,
                    ),
                    const SizedBox(width: 8),
                    typeTile(
                      Icons.checklist_rounded,
                      l10n.moreNotesChecklist,
                      l10n.moreNotesKindChecklistHint,
                      QuickNoteKind.checklist,
                    ),
                    const SizedBox(width: 8),
                    typeTile(
                      Icons.image_outlined,
                      l10n.moreNotesKindImage,
                      l10n.moreNotesKindImageHint,
                      QuickNoteKind.image,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    typeTile(
                      Icons.draw_outlined,
                      l10n.moreNotesKindDrawing,
                      l10n.moreNotesKindDrawingHint,
                      QuickNoteKind.drawing,
                    ),
                    const SizedBox(width: 8),
                    typeTile(
                      Icons.mic_none_rounded,
                      l10n.moreNotesKindAudio,
                      l10n.moreNotesKindAudioHint,
                      QuickNoteKind.audio,
                    ),
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  l10n.moreNotesTemplates,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(sheetContext),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    templateChip(
                      l10n.moreNotesTemplateDiary,
                      QuickNoteKind.text,
                      text: l10n.moreNotesTemplateDiaryBody,
                    ),
                    templateChip(
                      l10n.moreNotesTemplateMeeting,
                      QuickNoteKind.text,
                      text: l10n.moreNotesTemplateMeetingBody,
                    ),
                    templateChip(
                      l10n.moreNotesTemplateRecipe,
                      QuickNoteKind.text,
                      text: l10n.moreNotesTemplateRecipeBody,
                    ),
                    templateChip(
                      l10n.moreNotesTemplateStudy,
                      QuickNoteKind.checklist,
                      items: [
                        QuickNoteItem(text: l10n.moreNotesTemplateStudy1),
                        QuickNoteItem(text: l10n.moreNotesTemplateStudy2),
                        QuickNoteItem(text: l10n.moreNotesTemplateStudy3),
                      ],
                    ),
                    templateChip(
                      l10n.moreNotesTemplateTravel,
                      QuickNoteKind.checklist,
                      items: [
                        QuickNoteItem(text: l10n.moreNotesTemplateTravel1),
                        QuickNoteItem(text: l10n.moreNotesTemplateTravel2),
                        QuickNoteItem(text: l10n.moreNotesTemplateTravel3),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openEditor(QuickNote note, {bool isNew = false}) async {
    Haptics.selectionClick();
    await Navigator.of(context).push(
      ThalabPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _NoteEditorScreen(
          note: note,
          isNew: isNew,
          allLabels: _allLabels,
          onChanged: (updated, {bool reminderJustSet = false}) {
            // ملاحظة جديدة فارغة لا تدخل القائمة حتى يصير لها محتوى.
            if (updated.isEmpty && !_notes.any((n) => n.id == updated.id)) {
              return;
            }
            _upsert(updated, reminderJustSet: reminderJustSet);
          },
          onDelete: _deleteNote,
          onToggleArchive: _toggleArchive,
          onEmptyClose: (draft) {
            // إفراغ ملاحظة موجودة ثم الخروج = حذف بتراجع كـKeep،
            // وجديدة فارغة تُنسى بصمت.
            final existed = _notes.any((n) => n.id == draft.id);
            if (existed) {
              final stored = _notes.firstWhere((n) => n.id == draft.id);
              _deleteNote(stored);
            }
          },
        ),
      ),
    );
  }

  // ---- الواجهة ----

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visible = _visible;
    final showSections = _filter == _NotesFilter.all && _query.isEmpty;
    final pinned = [
      for (final n in visible)
        if (n.pinned) n,
    ];
    final others = [
      for (final n in visible)
        if (!n.pinned) n,
    ];
    return MoreCornerScaffold(
      title: l10n.moreNotesTitle,
      subtitle: l10n.moreNotesSubtitle,
      accent: _accent,
      foxAsset: 'assets/images/onboarding/fox_read.webp',
      action: IconButton(
        tooltip: l10n.moreNotesDrawers,
        icon: const Icon(Icons.menu_book_rounded),
        onPressed: _loaded ? () => _drawersSheet(l10n) : null,
      ),
      bottomBar: _loaded ? _bottomBar(l10n) : null,
      children: [
        if (!_loaded)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _composerBar(l10n),
          if (_notes.where((n) => !n.trashed).isEmpty &&
              _filter != _NotesFilter.trash)
            _foxEmpty(l10n.moreNotesEmpty, l10n.moreNotesEmptyHint)
          else ...[
            moreCornerGap,
            _searchField(l10n),
            const SizedBox(height: 12),
            _filterChips(l10n),
            if (_filter == _NotesFilter.labels && _allLabels.isNotEmpty) ...[
              const SizedBox(height: 10),
              _labelChips(l10n),
            ],
            if (visible.isEmpty)
              _foxEmpty(
                _query.trim().isNotEmpty
                    ? l10n.moreNotesNoResults
                    : switch (_filter) {
                        _NotesFilter.pinned => l10n.moreNotesEmptyPinned,
                        _NotesFilter.reminders => l10n.moreNotesEmptyReminders,
                        _NotesFilter.labels => l10n.moreNotesEmptyLabels,
                        _NotesFilter.archive => l10n.moreNotesEmptyArchive,
                        _NotesFilter.trash => l10n.moreNotesEmptyTrash,
                        _NotesFilter.all => l10n.moreNotesEmpty,
                      },
                null,
              )
            else if (showSections &&
                pinned.isNotEmpty &&
                others.isNotEmpty) ...[
              MoreCornerSectionTitle(
                title: l10n.moreNotesPinnedSection,
                icon: Icons.pets_rounded,
              ),
              _papers(pinned, l10n),
              MoreCornerSectionTitle(
                title: l10n.moreNotesOthers,
                icon: Icons.sticky_note_2_rounded,
              ),
              _papers(others, l10n),
            ] else ...[
              const SizedBox(height: 16),
              _papers(visible, l10n),
            ],
          ],
        ],
      ],
    );
  }

  /// شريط إنشاء الدفتر: صورة ورسم و＋ ومهام وصوت، اختصارات
  /// متناسقة بأيقونة واسم صغير، وال＋ أوسطها وأبرزها.
  Widget _bottomBar(AppLocalizations l10n) {
    Widget tool(IconData icon, String label, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 23,
                  color: ThalabPalette.readable(context, _accent),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: ThalabType.captionLg,
                    fontWeight: ThalabType.bold,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final dark = ThalabPalette.isDark(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: moreCornerCardDecoration(
            context,
            accent: _accent,
            radius: ThalabRadius.xxl,
            emphasized: true,
          ),
          child: Row(
            children: [
              tool(
                Icons.image_outlined,
                l10n.moreNotesKindImage,
                () => _newNote(kind: QuickNoteKind.image),
              ),
              tool(
                Icons.draw_outlined,
                l10n.moreNotesKindDrawing,
                () => _newNote(kind: QuickNoteKind.drawing),
              ),
              Expanded(
                // heightFactor: الشريط السفلي ارتفاعه غير مقيّد،
                // وCenter العادي يتمدّد لملء الشاشة فيخنق القائمة.
                child: Center(
                  heightFactor: 1,
                  child: Semantics(
                    button: true,
                    label: l10n.moreNotesNewSheet,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _newSheet,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ThalabPalette.readable(context, _accent),
                          boxShadow: [
                            BoxShadow(
                              color: _accent.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 29,
                          color: dark ? ThalabPalette.ink : ThalabPalette.ivory,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              tool(
                Icons.checklist_rounded,
                l10n.moreNotesChecklist,
                () => _newNote(kind: QuickNoteKind.checklist),
              ),
              tool(
                Icons.mic_none_rounded,
                l10n.moreNotesKindAudio,
                () => _newNote(kind: QuickNoteKind.audio),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// شريط «خذ ملاحظة» كـKeep: ضغطة تفتح المحرر، وأيقونة المهام
  /// تفتح قائمة مهام مباشرة.
  Widget _composerBar(AppLocalizations l10n) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(ThalabRadius.xxl),
        onTap: _newSheet,
        child: Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: _accent,
            emphasized: true,
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 10),
          child: Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.edit_note_rounded,
                accent: _accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.moreNotesComposerHint,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.medium,
                    color: ThalabPalette.muted(context),
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.moreNotesChecklist,
                icon: Icon(
                  Icons.checklist_rounded,
                  color: ThalabPalette.readable(context, _accent),
                ),
                onPressed: () => _newNote(kind: QuickNoteKind.checklist),
              ),
            ],
          ),
        ),
      ),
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
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  color: ThalabPalette.muted(context),
                ),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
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

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    final readable = ThalabPalette.readable(context, _accent);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          Haptics.selectionClick();
          onTap();
        },
        showCheckmark: false,
        labelStyle: TextStyle(
          fontSize: ThalabType.body,
          fontWeight: ThalabType.bold,
          color: selected
              ? (ThalabPalette.isDark(context)
                    ? ThalabPalette.ink
                    : ThalabPalette.ivory)
              : ThalabPalette.text(context),
        ),
        selectedColor: readable,
        backgroundColor: ThalabPalette.card(context),
        side: BorderSide(
          color: selected ? readable : ThalabPalette.border(context),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.pill),
        ),
        visualDensity: VisualDensity.standard,
      ),
    );
  }

  Widget _filterChips(AppLocalizations l10n) {
    final entries = <(_NotesFilter, String)>[
      (_NotesFilter.all, l10n.moreNotesFilterAll),
      (_NotesFilter.pinned, l10n.moreNotesFilterPinned),
      (_NotesFilter.reminders, l10n.moreNotesFilterReminders),
      (_NotesFilter.labels, l10n.moreNotesFilterLabels),
      (_NotesFilter.archive, l10n.moreNotesFilterArchive),
      (_NotesFilter.trash, l10n.moreNotesFilterTrash),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (filter, label) in entries)
            _chip(
              '$label (${_countFor(filter)})',
              _filter == filter,
              () => setState(() {
                _filter = filter;
                if (filter != _NotesFilter.labels) _selectedLabel = null;
              }),
            ),
        ],
      ),
    );
  }

  Widget _labelChips(AppLocalizations l10n) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip(
            l10n.moreNotesFilterAll,
            _selectedLabel == null,
            () => setState(() => _selectedLabel = null),
          ),
          for (final label in _allLabels)
            _chip(
              label,
              _selectedLabel == label,
              () => setState(() => _selectedLabel = label),
            ),
        ],
      ),
    );
  }

  /// الثعلب يقرأ في الفراغ وغياب نتائج البحث.
  Widget _foxEmpty(String title, String? subtitle) {
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 12),
      child: Column(
        children: [
          Image.asset(
            'assets/images/onboarding/fox_read.webp',
            height: 150,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ThalabType.title,
              fontWeight: ThalabType.heavy,
              color: ThalabPalette.text(context),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: ThalabType.bodyLg,
                fontWeight: ThalabType.medium,
                color: ThalabPalette.muted(context),
                height: ThalabType.bodyLineHeight,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// أوراق الدفتر: قائمة واحدة افتراضيًا أو شبكة عمودين من
  /// أدراج الدفتر، وكل ورقة بعمود ملوّن على طرفها ككعب كتاب.
  Widget _papers(List<QuickNote> notes, AppLocalizations l10n) {
    if (!_gridView) {
      return Column(
        children: [
          for (var i = 0; i < notes.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _noteCard(notes[i], l10n),
          ],
        ],
      );
    }
    final columns = <List<QuickNote>>[[], []];
    for (var i = 0; i < notes.length; i++) {
      columns[i % 2].add(notes[i]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var c = 0; c < 2; c++) ...[
          if (c > 0) const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                for (var i = 0; i < columns[c].length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _noteCard(columns[c][i], l10n),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _dateLabel(int ms) {
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.yMMMd(locale)
        .format(DateTime.fromMillisecondsSinceEpoch(ms));
  }

  String _reminderLabel(int ms) {
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.MMMd(locale)
        .add_Hm()
        .format(DateTime.fromMillisecondsSinceEpoch(ms));
  }

  IconData _kindIcon(QuickNote note) => switch (note.kind) {
    QuickNoteKind.text => Icons.edit_note_rounded,
    QuickNoteKind.checklist => Icons.checklist_rounded,
    QuickNoteKind.image => Icons.image_outlined,
    QuickNoteKind.drawing => Icons.draw_outlined,
    QuickNoteKind.audio => Icons.graphic_eq_rounded,
  };

  Widget _noteCard(QuickNote note, AppLocalizations l10n) {
    final dark = ThalabPalette.isDark(context);
    final paper = quickNoteColors[note.colorIndex].of(context);
    final spine = note.colorIndex == 0
        ? ThalabPalette.readable(context, _accent)
        : Color.alphaBlend(
            ThalabPalette.readable(context, _accent).withValues(alpha: 0.35),
            paper,
          );
    final previewItems = [
      for (final item in note.items)
        if (item.text.trim().isNotEmpty) item,
    ];
    final doneCount = previewItems.where((i) => i.done).length;
    return Semantics(
      button: true,
      label: note.shareText.isEmpty ? l10n.moreNotesTitle : note.shareText,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.lg),
          onTap: () =>
              note.trashed ? _cardActions(note, l10n) : _openEditor(note),
          onLongPress: () => _cardActions(note, l10n),
          child: Container(
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
              border: Border.all(
                color: note.pinned && !note.trashed
                    ? ThalabPalette.readable(
                        context,
                        _accent,
                      ).withValues(alpha: 0.65)
                    : (dark
                          ? Colors.white.withValues(alpha: 0.10)
                          : Colors.black.withValues(alpha: 0.06)),
                width: note.pinned && !note.trashed ? 1.4 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.24 : 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 7, color: spine),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          12,
                          10,
                          8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  _kindIcon(note),
                                  size: 19,
                                  color: ThalabPalette.readable(
                                    context,
                                    _accent,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    note.title.trim().isEmpty
                                        ? (note.text.trim().isEmpty
                                              ? l10n.moreNotesUntitled
                                              : note.text.trim())
                                        : note.title.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: ThalabType.bodyLg,
                                      fontWeight: ThalabType.heavy,
                                      color: ThalabPalette.text(context),
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                                if (note.pinned && !note.trashed)
                                  const Text(
                                    '🐾',
                                    style: TextStyle(fontSize: 16),
                                  ),
                              ],
                            ),
                            if (note.imageNames.isNotEmpty) ...[
                              const SizedBox(height: 9),
                              _cardImages(note),
                            ],
                            if (note.strokes.isNotEmpty) ...[
                              const SizedBox(height: 9),
                              Container(
                                height: 92,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: dark
                                      ? const Color(0xFF241D16)
                                      : const Color(0xFFFFFBF2),
                                  borderRadius: BorderRadius.circular(
                                    ThalabRadius.md,
                                  ),
                                ),
                                child: CustomPaint(
                                  painter: _StrokesPainter(
                                    strokes: note.strokes,
                                    paperColor: dark
                                        ? const Color(0xFF241D16)
                                        : const Color(0xFFFFFBF2),
                                  ),
                                ),
                              ),
                            ],
                            if (note.audioName != null) ...[
                              const SizedBox(height: 9),
                              Row(
                                children: [
                                  Icon(
                                    Icons.play_circle_fill_rounded,
                                    size: 27,
                                    color: ThalabPalette.readable(
                                      context,
                                      _accent,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: SizedBox(
                                      height: 30,
                                      child: CustomPaint(
                                        painter: _WavePainter(
                                          levels: note.audioWave.isEmpty
                                              ? const [0.3, 0.6, 0.4, 0.75, 0.5]
                                              : note.audioWave,
                                          color: ThalabPalette.readable(
                                            context,
                                            _accent,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _audioClock(note.audioDurationMs),
                                    style: TextStyle(
                                      fontSize: ThalabType.body,
                                      fontWeight: ThalabType.bold,
                                      color: ThalabPalette.muted(context),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (note.isChecklist) ...[
                              const SizedBox(height: 7),
                              for (
                                var i = 0;
                                i < previewItems.length && i < 5;
                                i++
                              )
                                _cardItemRow(note, previewItems[i]),
                              if (previewItems.isNotEmpty) ...[
                                const SizedBox(height: 7),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    ThalabRadius.pill,
                                  ),
                                  child: LinearProgressIndicator(
                                    value: doneCount / previewItems.length,
                                    minHeight: 6,
                                    backgroundColor: ThalabPalette.border(
                                      context,
                                    ),
                                    color: ThalabPalette.readable(
                                      context,
                                      _accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.moreNotesChecklistProgress(
                                    doneCount,
                                    previewItems.length,
                                  ),
                                  style: TextStyle(
                                    fontSize: ThalabType.captionLg,
                                    fontWeight: ThalabType.bold,
                                    color: ThalabPalette.muted(context),
                                  ),
                                ),
                              ],
                            ] else if (note.title.trim().isNotEmpty &&
                                note.text.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                note.text.trim(),
                                maxLines: _gridView ? 6 : 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: ThalabType.bodyLg,
                                  fontWeight: ThalabType.medium,
                                  color: ThalabPalette.text(context),
                                  height: ThalabType.bodyLineHeight,
                                ),
                              ),
                            ],
                            if (note.transcript.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                note.transcript.trim(),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: ThalabType.body,
                                  fontWeight: ThalabType.medium,
                                  color: ThalabPalette.muted(context),
                                  height: ThalabType.bodyLineHeight,
                                ),
                              ),
                            ],
                            if (note.reminderAtMs != null && !note.trashed) ...[
                              const SizedBox(height: 10),
                              _reminderChip(note, l10n),
                            ],
                            if (note.labels.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final label in note.labels)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ThalabPalette.card(
                                          context,
                                        ).withValues(alpha: dark ? 0.55 : 0.75),
                                        borderRadius: BorderRadius.circular(
                                          ThalabRadius.pill,
                                        ),
                                        border: Border.all(
                                          color: ThalabPalette.border(context),
                                        ),
                                      ),
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          fontSize: ThalabType.captionLg,
                                          fontWeight: ThalabType.bold,
                                          color: ThalabPalette.text(context),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    note.trashed
                                        ? l10n.moreNotesTrashHint(
                                            quickNotesTrashDays,
                                          )
                                        : _dateLabel(note.updatedAtMs),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: ThalabType.captionLg,
                                      fontWeight: ThalabType.medium,
                                      color: ThalabPalette.muted(context),
                                    ),
                                  ),
                                ),
                                if (note.trashed) ...[
                                  _cardIconButton(
                                    tooltip: l10n.moreNotesRestore,
                                    icon: Icons.restore_from_trash_rounded,
                                    color: ThalabPalette.readable(
                                      context,
                                      _accent,
                                    ),
                                    onPressed: () => _restoreNote(note),
                                  ),
                                  _cardIconButton(
                                    tooltip: l10n.moreNotesDeleteForever,
                                    icon: Icons.delete_forever_rounded,
                                    color: ThalabPalette.muted(context),
                                    onPressed: () => _deleteForever(note),
                                  ),
                                ] else ...[
                                  _cardIconButton(
                                    tooltip: note.pinned
                                        ? l10n.moreNotesUnpin
                                        : l10n.moreNotesPin,
                                    icon: note.pinned
                                        ? Icons.push_pin_rounded
                                        : Icons.push_pin_outlined,
                                    color: ThalabPalette.readable(
                                      context,
                                      _accent,
                                    ),
                                    onPressed: () => _togglePin(note),
                                  ),
                                  _cardIconButton(
                                    tooltip: note.archived
                                        ? l10n.moreNotesUnarchive
                                        : l10n.moreNotesArchive,
                                    icon: note.archived
                                        ? Icons.unarchive_rounded
                                        : Icons.archive_outlined,
                                    color: ThalabPalette.muted(context),
                                    onPressed: () => _toggleArchive(note),
                                  ),
                                  _cardIconButton(
                                    tooltip: l10n.commonDelete,
                                    icon: Icons.delete_outline_rounded,
                                    color: ThalabPalette.muted(context),
                                    onPressed: () => _deleteNote(note),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardImages(QuickNote note) {
    return FutureBuilder<Directory>(
      future: _NoteMediaStore.dir(),
      builder: (context, snapshot) {
        final dir = snapshot.data;
        if (dir == null) return const SizedBox(height: 92);
        final shown = note.imageNames.take(3).toList();
        return Row(
          children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const SizedBox(width: 7),
              Expanded(
                flex: i == 0 ? 2 : 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                  child: Image.file(
                    File('${dir.path}/${shown[i]}'),
                    height: 104,
                    fit: BoxFit.cover,
                    cacheWidth: 480,
                    errorBuilder: (_, _, _) => Container(
                      height: 104,
                      color: ThalabPalette.card(context),
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (note.imageNames.length > 3)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 7),
                child: Text(
                  '+${note.imageNames.length - 3}',
                  style: TextStyle(
                    fontSize: ThalabType.body,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.muted(context),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _cardIconButton({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 19, color: color),
      onPressed: onPressed,
      visualDensity: VisualDensity.standard,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    );
  }

  Widget _cardItemRow(QuickNote note, QuickNoteItem item) {
    final index = note.items.indexOf(item);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => _toggleItem(note, index),
            child: Icon(
              item.done
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 19,
              color: item.done
                  ? ThalabPalette.readable(context, _accent)
                  : ThalabPalette.muted(context),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              item.text.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: ThalabType.body,
                fontWeight: ThalabType.medium,
                color: item.done
                    ? ThalabPalette.muted(context)
                    : ThalabPalette.text(context),
                decoration: item.done ? TextDecoration.lineThrough : null,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reminderChip(QuickNote note, AppLocalizations l10n) {
    final at = note.reminderAtMs!;
    final future = at > DateTime.now().millisecondsSinceEpoch;
    final color = future
        ? ThalabPalette.readable(context, _accent)
        : ThalabPalette.muted(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(ThalabRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            future
                ? Icons.notifications_active_rounded
                : Icons.notifications_none_rounded,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              _reminderLabel(at),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: ThalabType.captionLg,
                fontWeight: ThalabType.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// أدراج الدفتر: كل الأوراق والمثبّتة والتذكيرات والأرشيف
  /// والسلة والوسوم بعدّاداتها، والعرض والترتيب وإعدادات الدفتر.
  Future<void> _drawersSheet(AppLocalizations l10n) async {
    Haptics.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Widget drawer(IconData icon, String label, _NotesFilter filter) {
            final selected = _filter == filter;
            return ListTile(
              leading: Icon(
                icon,
                color: ThalabPalette.readable(sheetContext, _accent),
              ),
              title: Text(
                label,
                style: TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: selected ? ThalabType.heavy : ThalabType.bold,
                ),
              ),
              trailing: Text(
                '${_countFor(filter)}',
                style: TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.bold,
                  color: ThalabPalette.muted(sheetContext),
                ),
              ),
              selected: selected,
              onTap: () {
                setState(() {
                  _filter = filter;
                  if (filter != _NotesFilter.labels) _selectedLabel = null;
                });
                Navigator.pop(sheetContext);
              },
            );
          }

          Future<void> savePref(String key, Object value) async {
            final prefs = await SharedPreferences.getInstance();
            if (value is bool) await prefs.setBool(key, value);
            if (value is int) await prefs.setInt(key, value);
            if (value is String) await prefs.setString(key, value);
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 2, 8, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 6),
                    child: Text(
                      l10n.moreNotesDrawers,
                      style: TextStyle(
                        fontSize: ThalabType.title,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(sheetContext),
                      ),
                    ),
                  ),
                  drawer(
                    Icons.menu_book_rounded,
                    l10n.moreNotesAllPapers,
                    _NotesFilter.all,
                  ),
                  drawer(
                    Icons.pets_rounded,
                    l10n.moreNotesFilterPinned,
                    _NotesFilter.pinned,
                  ),
                  drawer(
                    Icons.notifications_none_rounded,
                    l10n.moreNotesFilterReminders,
                    _NotesFilter.reminders,
                  ),
                  drawer(
                    Icons.archive_outlined,
                    l10n.moreNotesFilterArchive,
                    _NotesFilter.archive,
                  ),
                  drawer(
                    Icons.delete_outline_rounded,
                    l10n.moreNotesFilterTrash,
                    _NotesFilter.trash,
                  ),
                  if (_allLabels.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        12,
                        16,
                        8,
                      ),
                      child: Text(
                        l10n.moreNotesFilterLabels,
                        style: TextStyle(
                          fontSize: ThalabType.bodyLg,
                          fontWeight: ThalabType.heavy,
                          color: ThalabPalette.text(sheetContext),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 16,
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final label in _allLabels)
                            ActionChip(
                              avatar: const Icon(
                                Icons.label_outline_rounded,
                                size: 16,
                              ),
                              label: Text(
                                '$label · ${_notes.where((n) => !n.trashed && n.labels.contains(label)).length}',
                              ),
                              onPressed: () {
                                setState(() {
                                  _filter = _NotesFilter.labels;
                                  _selectedLabel = label;
                                });
                                Navigator.pop(sheetContext);
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 28),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                    child: Text(
                      l10n.moreNotesNotebookSettings,
                      style: TextStyle(
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(sheetContext),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 16,
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          avatar: const Icon(Icons.view_list_rounded, size: 17),
                          label: Text(l10n.moreNotesViewList),
                          selected: !_gridView,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _gridView = false);
                            setSheetState(() {});
                            savePref('more_notes_grid_view', false);
                          },
                        ),
                        ChoiceChip(
                          avatar: const Icon(Icons.grid_view_rounded, size: 17),
                          label: Text(l10n.moreNotesViewGrid),
                          selected: _gridView,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _gridView = true);
                            setSheetState(() {});
                            savePref('more_notes_grid_view', true);
                          },
                        ),
                        ChoiceChip(
                          label: Text(l10n.moreNotesSortNewest),
                          selected: _sort == _NotesSort.newest,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _sort = _NotesSort.newest);
                            setSheetState(() {});
                            savePref('more_notes_sort', 'newest');
                          },
                        ),
                        ChoiceChip(
                          label: Text(l10n.moreNotesSortOldest),
                          selected: _sort == _NotesSort.oldest,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _sort = _NotesSort.oldest);
                            setSheetState(() {});
                            savePref('more_notes_sort', 'oldest');
                          },
                        ),
                        ChoiceChip(
                          label: Text(l10n.moreNotesSortReminder),
                          selected: _sort == _NotesSort.reminder,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _sort = _NotesSort.reminder);
                            setSheetState(() {});
                            savePref('more_notes_sort', 'reminder');
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 16,
                    ),
                    child: Text(
                      l10n.moreNotesDefaultColor,
                      style: TextStyle(
                        fontSize: ThalabType.body,
                        fontWeight: ThalabType.bold,
                        color: ThalabPalette.muted(sheetContext),
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 16,
                    ),
                    child: _colorRow(sheetContext, _defaultColor, (index) {
                      setState(() => _defaultColor = index);
                      setSheetState(() {});
                      savePref('more_notes_default_color', index);
                    }),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// إجراءات الورقة بالضغط المطوّل: لون سريع وكل الإجراءات.
  Future<void> _cardActions(QuickNote note, AppLocalizations l10n) async {
    Haptics.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget tile(IconData icon, String label, VoidCallback action) {
          return ListTile(
            leading: Icon(
              icon,
              color: ThalabPalette.readable(sheetContext, _accent),
            ),
            title: Text(
              label,
              style: const TextStyle(
                fontSize: ThalabType.bodyLg,
                fontWeight: ThalabType.bold,
              ),
            ),
            onTap: () {
              Navigator.pop(sheetContext);
              action();
            },
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _colorRow(sheetContext, note.colorIndex, (index) {
                  Navigator.pop(sheetContext);
                  _upsert(note.copyWith(colorIndex: index));
                }),
              ),
              const SizedBox(height: 8),
              tile(
                note.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                note.pinned ? l10n.moreNotesUnpin : l10n.moreNotesPin,
                () => _togglePin(note),
              ),
              tile(
                Icons.notifications_none_rounded,
                l10n.moreNotesReminder,
                () async {
                  final result = await _pickReminder(context, note);
                  if (result != null) {
                    _upsert(
                      note.copyWith(reminderAtMs: result < 0 ? null : result),
                      reminderJustSet: result >= 0,
                    );
                    if (result >= 0) _snack(l10n.moreNotesReminderSet);
                  }
                },
              ),
              tile(
                Icons.label_outline_rounded,
                l10n.moreNotesFilterLabels,
                () async {
                  final labels = await _pickLabels(context, note, _allLabels);
                  if (labels != null) {
                    _upsert(note.copyWith(labels: labels));
                  }
                },
              ),
              tile(
                note.archived
                    ? Icons.unarchive_rounded
                    : Icons.archive_outlined,
                note.archived ? l10n.moreNotesUnarchive : l10n.moreNotesArchive,
                () => _toggleArchive(note),
              ),
              tile(
                Icons.copy_rounded,
                l10n.moreNotesDuplicate,
                () => _duplicateNote(note),
              ),
              tile(
                Icons.share_rounded,
                l10n.commonShare,
                () => _shareNote(note),
              ),
              if (note.trashed) ...[
                tile(
                  Icons.restore_from_trash_rounded,
                  l10n.moreNotesRestore,
                  () => _restoreNote(note),
                ),
                tile(
                  Icons.delete_forever_rounded,
                  l10n.moreNotesDeleteForever,
                  () => _deleteForever(note),
                ),
              ] else
                tile(
                  Icons.delete_outline_rounded,
                  l10n.commonDelete,
                  () => _deleteNote(note),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

/// صف دوائر ألوان الملاحظة (المحرر وإجراءات الكارت معًا).
Widget _colorRow(BuildContext context, int selected, ValueChanged<int> onPick) {
  final dark = ThalabPalette.isDark(context);
  return Wrap(
    spacing: 12,
    runSpacing: 12,
    children: [
      for (var i = 0; i < quickNoteColors.length; i++)
        Semantics(
          button: true,
          selected: i == selected,
          label: AppLocalizations.of(context).moreNotesColor,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              Haptics.selectionClick();
              onPick(i);
            },
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: quickNoteColors[i].of(context),
                border: Border.all(
                  color: i == selected
                      ? ThalabPalette.readable(context, MoreCornerColors.notes)
                      : (dark
                            ? Colors.white.withValues(alpha: 0.22)
                            : Colors.black.withValues(alpha: 0.14)),
                  width: i == selected ? 2.4 : 1.2,
                ),
              ),
              child: i == selected
                  ? Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: ThalabPalette.readable(
                        context,
                        MoreCornerColors.notes,
                      ),
                    )
                  : (i == 0
                        ? Icon(
                            Icons.format_color_reset_rounded,
                            size: 18,
                            color: ThalabPalette.muted(context),
                          )
                        : null),
            ),
          ),
        ),
    ],
  );
}

/// اختيار وسوم الملاحظة من الموجود وإضافة وسم جديد.
Future<List<String>?> _pickLabels(
  BuildContext context,
  QuickNote note,
  List<String> allLabels,
) {
  final l10n = AppLocalizations.of(context);
  final selected = {...note.labels};
  final known = {...allLabels, ...note.labels}.toList()..sort();
  final controller = TextEditingController();
  return showModalBottomSheet<List<String>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheetState) {
        void addLabel() {
          final label = controller.text.trim();
          if (label.isEmpty) return;
          final clean = label.length > quickNotesMaxLabelChars
              ? label.substring(0, quickNotesMaxLabelChars)
              : label;
          setSheetState(() {
            if (!known.contains(clean)) known.add(clean);
            if (selected.length < quickNotesMaxLabels) {
              selected.add(clean);
            }
            controller.clear();
          });
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              20,
              4,
              20,
              20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.moreNotesFilterLabels,
                  style: TextStyle(
                    fontSize: ThalabType.title,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(sheetContext),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        maxLength: quickNotesMaxLabelChars,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => addLabel(),
                        decoration: InputDecoration(
                          hintText: l10n.moreNotesLabelHint,
                          counterText: '',
                          prefixIcon: const Icon(Icons.label_outline_rounded),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              ThalabRadius.md,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: addLabel,
                      child: Text(l10n.commonAdd),
                    ),
                  ],
                ),
                if (known.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final label in known)
                        FilterChip(
                          label: Text(label),
                          selected: selected.contains(label),
                          onSelected: (on) => setSheetState(() {
                            if (on) {
                              if (selected.length < quickNotesMaxLabels) {
                                selected.add(label);
                              }
                            } else {
                              selected.remove(label);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () =>
                        Navigator.pop(sheetContext, selected.toList()),
                    child: Text(l10n.commonSave),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  ).whenComplete(controller.dispose);
}

/// اختيار موعد تذكير: مواعيد جاهزة أو اختيار تاريخ ووقت.
/// يعيد epoch ms، أو -1 للإزالة، أو null للإلغاء.
Future<int?> _pickReminder(BuildContext context, QuickNote note) async {
  final l10n = AppLocalizations.of(context);
  final now = DateTime.now();
  DateTime atHour(DateTime day, int hour) =>
      DateTime(day.year, day.month, day.day, hour);
  var todayEvening = atHour(now, 18);
  if (!todayEvening.isAfter(now)) {
    todayEvening = todayEvening.add(const Duration(days: 1));
  }
  final tomorrowMorning = atHour(now.add(const Duration(days: 1)), 9);
  final nextWeek = atHour(now.add(const Duration(days: 7)), 9);
  final picked = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      Widget preset(IconData icon, String label, DateTime when) {
        return ListTile(
          leading: Icon(
            icon,
            color: ThalabPalette.readable(sheetContext, MoreCornerColors.notes),
          ),
          title: Text(
            label,
            style: const TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.bold,
            ),
          ),
          trailing: Text(
            DateFormat.MMMd(Localizations.localeOf(sheetContext).toString())
                .add_Hm()
                .format(when),
            style: TextStyle(color: ThalabPalette.muted(sheetContext)),
          ),
          onTap: () => Navigator.pop(sheetContext, when.millisecondsSinceEpoch),
        );
      }

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 2, 20, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l10n.moreNotesReminder,
                  style: TextStyle(
                    fontSize: ThalabType.title,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(sheetContext),
                  ),
                ),
              ),
            ),
            preset(
              Icons.wb_twilight_rounded,
              l10n.moreNotesReminderTodayEvening,
              todayEvening,
            ),
            preset(
              Icons.wb_sunny_outlined,
              l10n.moreNotesReminderTomorrowMorning,
              tomorrowMorning,
            ),
            preset(
              Icons.calendar_month_outlined,
              l10n.moreNotesReminderNextWeek,
              nextWeek,
            ),
            ListTile(
              leading: const Icon(Icons.schedule_rounded),
              title: Text(
                l10n.moreNotesReminderPick,
                style: const TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.bold,
                ),
              ),
              onTap: () => Navigator.pop(sheetContext, 'pick'),
            ),
            if (note.reminderAtMs != null)
              ListTile(
                leading: const Icon(Icons.notifications_off_rounded),
                title: Text(l10n.moreNotesReminderClear),
                onTap: () => Navigator.pop(sheetContext, -1),
              ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
  if (picked == null) return null;
  if (picked is int) return picked;
  if (!context.mounted) return null;
  final initial = note.reminderAtMs != null
      ? DateTime.fromMillisecondsSinceEpoch(note.reminderAtMs!)
      : now.add(const Duration(hours: 1));
  final date = await showDatePicker(
    context: context,
    initialDate: initial.isBefore(now) ? now : initial,
    firstDate: now.subtract(const Duration(days: 1)),
    lastDate: now.add(const Duration(days: 365 * 3)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  final at = DateTime(date.year, date.month, date.day, time.hour, time.minute);
  // موعد ماضٍ اليوم يعني غدًا بنفس الوقت، لا تذكيرًا ميتًا.
  final effective = at.isAfter(now) ? at : at.add(const Duration(days: 1));
  return effective.millisecondsSinceEpoch;
}

Future<void> _shareNote(QuickNote note) async {
  final text = note.shareText;
  try {
    final dir = await _NoteMediaStore.dir();
    final files = <XFile>[
      for (final name in _NoteMediaStore.namesOf(note))
        if (File('${dir.path}/$name').existsSync()) XFile('${dir.path}/$name'),
    ];
    if (files.isNotEmpty) {
      await Share.shareXFiles(
        files,
        text: text.trim().isEmpty ? null : text,
        subject: note.title.trim().isEmpty ? null : note.title.trim(),
      );
    } else if (text.trim().isNotEmpty) {
      await Share.share(
        text,
        subject: note.title.trim().isEmpty ? null : note.title.trim(),
      );
    }
  } catch (e) {
    ErrorLog.recordSwallowed(e, where: 'notes:share');
  }
}

/// محرر ملاحظة كامل الشاشة بأدوات Keep: حفظ تلقائي مع كل تغيير،
/// وشريط أدوات سفلي (لون/وسم/مهام/تذكير/أرشفة/مشاركة/حذف)
/// وتثبيت في الأعلى، وخلفية بلون الملاحظة نفسه.
class _NoteEditorScreen extends StatefulWidget {
  const _NoteEditorScreen({
    required this.note,
    required this.isNew,
    required this.allLabels,
    required this.onChanged,
    required this.onDelete,
    required this.onToggleArchive,
    required this.onEmptyClose,
  });

  final QuickNote note;
  final bool isNew;
  final List<String> allLabels;
  final void Function(QuickNote note, {bool reminderJustSet}) onChanged;
  final ValueChanged<QuickNote> onDelete;
  final ValueChanged<QuickNote> onToggleArchive;
  final ValueChanged<QuickNote> onEmptyClose;

  @override
  State<_NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<_NoteEditorScreen> {
  static const _accent = MoreCornerColors.notes;

  late QuickNote _draft;
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  late final TextEditingController _transcriptController;
  final _itemControllers = <TextEditingController>[];
  final _itemFocusNodes = <FocusNode>[];
  bool _closingWithAction = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.note;
    _titleController = TextEditingController(text: _draft.title);
    _bodyController = TextEditingController(text: _draft.text);
    _transcriptController = TextEditingController(text: _draft.transcript);
    _syncItemControllers();
    // ورقة رسم جديدة تفتح اللوحة فورًا، وورقة صورة تفتح الاختيار.
    if (widget.isNew && _draft.kind == QuickNoteKind.drawing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openDrawing();
      });
    } else if (widget.isNew && _draft.kind == QuickNoteKind.image) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _addImages();
      });
    }
  }

  void _syncItemControllers() {
    for (final c in _itemControllers) {
      c.dispose();
    }
    for (final f in _itemFocusNodes) {
      f.dispose();
    }
    _itemControllers
      ..clear()
      ..addAll([
        for (final item in _draft.items) TextEditingController(text: item.text),
      ]);
    _itemFocusNodes
      ..clear()
      ..addAll([for (final _ in _draft.items) FocusNode()]);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _transcriptController.dispose();
    for (final c in _itemControllers) {
      c.dispose();
    }
    for (final f in _itemFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _apply(QuickNote updated, {bool reminderJustSet = false}) {
    setState(() => _draft = updated);
    widget.onChanged(updated, reminderJustSet: reminderJustSet);
  }

  QuickNote _touched(QuickNote note) =>
      note.copyWith(updatedAtMs: DateTime.now().millisecondsSinceEpoch);

  void _onTitleChanged(String value) {
    _draft = _touched(_draft.copyWith(title: value));
    widget.onChanged(_draft);
  }

  void _onBodyChanged(String value) {
    _draft = _touched(_draft.copyWith(text: value));
    widget.onChanged(_draft);
  }

  void _onItemChanged(int index, String value) {
    final items = [..._draft.items];
    items[index] = items[index].copyWith(text: value);
    _draft = _touched(_draft.copyWith(items: items));
    widget.onChanged(_draft);
  }

  void _toggleItem(int index) {
    Haptics.selectionClick();
    final items = [..._draft.items];
    items[index] = items[index].copyWith(done: !items[index].done);
    _apply(_touched(_draft.copyWith(items: items)));
  }

  void _addItem({int? afterIndex}) {
    if (_draft.items.length >= quickNotesMaxItems) return;
    Haptics.selectionClick();
    final items = [..._draft.items];
    final at = afterIndex == null ? items.length : afterIndex + 1;
    items.insert(at, const QuickNoteItem(text: ''));
    _draft = _touched(_draft.copyWith(items: items));
    _itemControllers.insert(at, TextEditingController());
    _itemFocusNodes.insert(at, FocusNode());
    setState(() {});
    widget.onChanged(_draft);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && at < _itemFocusNodes.length) {
        _itemFocusNodes[at].requestFocus();
      }
    });
  }

  void _removeItem(int index) {
    Haptics.selectionClick();
    final items = [..._draft.items]..removeAt(index);
    _itemControllers.removeAt(index).dispose();
    _itemFocusNodes.removeAt(index).dispose();
    _apply(_touched(_draft.copyWith(items: items)));
  }

  /// تحويل نص حر إلى قائمة مهام (سطر لكل عنصر) والعكس.
  void _toggleChecklist() {
    Haptics.selectionClick();
    if (_draft.isChecklist) {
      final text = _draft.items
          .where((i) => i.text.trim().isNotEmpty)
          .map((i) => i.text.trim())
          .join('\n');
      _bodyController.text = text;
      _apply(
        _touched(
          _draft.copyWith(
            isChecklist: false,
            text: text,
            kind: QuickNoteKind.text,
          ),
        ),
      );
    } else {
      final items = <QuickNoteItem>[
        for (final line in _draft.text.split('\n'))
          if (line.trim().isNotEmpty)
            QuickNoteItem(
              text: line.trim().replaceFirst(RegExp(r'^[☐☑\-•*]\s*'), ''),
              done: line.trim().startsWith('☑'),
            ),
      ];
      if (items.isEmpty) items.add(const QuickNoteItem(text: ''));
      _draft = _touched(
        _draft.copyWith(
          isChecklist: true,
          items: items,
          kind: QuickNoteKind.checklist,
        ),
      );
      _syncItemControllers();
      setState(() {});
      widget.onChanged(_draft);
    }
  }

  void _onTranscriptChanged(String value) {
    _draft = _touched(_draft.copyWith(transcript: value));
    widget.onChanged(_draft);
  }

  void _dictated(String text) {
    final current = _transcriptController.text.trim();
    final merged = current.isEmpty ? text : '$current $text';
    _transcriptController.text = merged;
    _apply(
      _touched(
        _draft.copyWith(
          transcript: merged,
          kind: _draft.audioName == null ? _draft.kind : QuickNoteKind.audio,
        ),
      ),
    );
  }

  Future<void> _addImages({bool camera = false}) async {
    final l10n = AppLocalizations.of(context);
    if (_draft.imageNames.length >= quickNotesMaxImages) {
      _editorSnack(l10n.moreNotesImagesLimit(quickNotesMaxImages));
      return;
    }
    final paths = <String>[];
    if (camera) {
      final path = await _NoteNative.takePhoto();
      if (path != null) paths.add(path);
    } else {
      try {
        final picked = await Vault2Picker.pick(
          imagesOnly: true,
          multiple: true,
          maxBytes: quickNotesMaxImageBytes,
        );
        paths.addAll([for (final f in picked) f.path]);
        // النسخ المؤقتة تُحذف بعد الاستيراد لمجلد الدفتر.
        Future<void>.delayed(const Duration(seconds: 2), () {
          Vault2Picker.cleanup(picked);
        });
      } on Vault2PickerException catch (e) {
        if (mounted) {
          _editorSnack(
            e.code == 'too_large'
                ? l10n.moreNotesImageTooLarge
                : l10n.moreNotesImageFailed,
          );
        }
        return;
      }
    }
    if (paths.isEmpty || !mounted) return;
    final names = [..._draft.imageNames];
    for (final path in paths) {
      if (names.length >= quickNotesMaxImages) break;
      final name = await _NoteMediaStore.importFile(path, 'img');
      if (name != null) names.add(name);
    }
    if (!mounted) return;
    if (names.length == _draft.imageNames.length) {
      _editorSnack(l10n.moreNotesImageFailed);
      return;
    }
    _apply(
      _touched(_draft.copyWith(imageNames: names, kind: QuickNoteKind.image)),
    );
  }

  Future<void> _removeImage(String name) async {
    _apply(
      _touched(
        _draft.copyWith(
          imageNames: [
            for (final n in _draft.imageNames)
              if (n != name) n,
          ],
        ),
      ),
    );
    await _NoteMediaStore.deleteNames([name]);
  }

  Future<void> _openDrawing() async {
    final strokes = await Navigator.of(context).push<List<QuickNoteStroke>>(
      ThalabPageRoute<List<QuickNoteStroke>>(
        fullscreenDialog: true,
        builder: (_) => _DrawingScreen(initial: _draft.strokes),
      ),
    );
    if (strokes == null || !mounted) return;
    _apply(
      _touched(_draft.copyWith(strokes: strokes, kind: QuickNoteKind.drawing)),
    );
  }

  void _editorSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// إضافة للورقة: صورة من الجهاز أو الكاميرا أو رسم أو صوت.
  Future<void> _addMediaSheet() async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget tile(IconData icon, String label, VoidCallback action) {
          return ListTile(
            leading: Icon(
              icon,
              color: ThalabPalette.readable(sheetContext, _accent),
            ),
            title: Text(
              label,
              style: const TextStyle(
                fontSize: ThalabType.bodyLg,
                fontWeight: ThalabType.bold,
              ),
            ),
            onTap: () {
              Navigator.pop(sheetContext);
              action();
            },
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile(
                Icons.photo_library_outlined,
                l10n.moreNotesAddImage,
                () => _addImages(),
              ),
              tile(
                Icons.photo_camera_outlined,
                l10n.moreNotesTakePhoto,
                () => _addImages(camera: true),
              ),
              tile(
                Icons.draw_outlined,
                l10n.moreNotesKindDrawing,
                _openDrawing,
              ),
              tile(Icons.mic_none_rounded, l10n.moreNotesKindAudio, () {
                _apply(_draft.copyWith(kind: QuickNoteKind.audio));
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// تذكير ولون ووسوم في ورقة واحدة كما في التصميم المعتمد.
  Future<void> _organizeSheet() async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Widget row(IconData icon, String label, VoidCallback action) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                icon,
                color: ThalabPalette.readable(sheetContext, _accent),
              ),
              title: Text(
                label,
                style: const TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.bold,
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                action();
                setSheetState(() {});
              },
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 2, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.moreNotesOrganize,
                    style: TextStyle(
                      fontSize: ThalabType.title,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.text(sheetContext),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.moreNotesColor,
                    style: TextStyle(
                      fontSize: ThalabType.body,
                      fontWeight: ThalabType.bold,
                      color: ThalabPalette.muted(sheetContext),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _colorRow(sheetContext, _draft.colorIndex, (index) {
                    _apply(_draft.copyWith(colorIndex: index));
                    setSheetState(() {});
                  }),
                  const SizedBox(height: 8),
                  row(
                    Icons.notifications_none_rounded,
                    _draft.reminderAtMs == null
                        ? l10n.moreNotesReminder
                        : l10n.moreNotesReminderChange,
                    () async {
                      await _pickReminderAction();
                      setSheetState(() {});
                    },
                  ),
                  row(
                    Icons.label_outline_rounded,
                    l10n.moreNotesFilterLabels,
                    () async {
                      await _pickLabelsAction();
                      setSheetState(() {});
                    },
                  ),
                  row(
                    _draft.pinned
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    _draft.pinned ? l10n.moreNotesUnpin : l10n.moreNotesPin,
                    () {
                      _apply(_draft.copyWith(pinned: !_draft.pinned));
                      setSheetState(() {});
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// قائمة الورقة: أرشفة ومشاركة وحذف.
  Future<void> _moreSheet() async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        Widget tile(IconData icon, String label, VoidCallback action) {
          return ListTile(
            leading: Icon(
              icon,
              color: ThalabPalette.readable(sheetContext, _accent),
            ),
            title: Text(
              label,
              style: const TextStyle(
                fontSize: ThalabType.bodyLg,
                fontWeight: ThalabType.bold,
              ),
            ),
            onTap: () {
              Navigator.pop(sheetContext);
              action();
            },
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile(
                _draft.archived
                    ? Icons.unarchive_rounded
                    : Icons.archive_outlined,
                _draft.archived
                    ? l10n.moreNotesUnarchive
                    : l10n.moreNotesArchive,
                _archiveAndClose,
              ),
              tile(
                Icons.share_rounded,
                l10n.commonShare,
                () => _shareNote(_draft),
              ),
              tile(
                Icons.delete_outline_rounded,
                l10n.commonDelete,
                _deleteAndClose,
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickLabelsAction() async {
    final labels = await _pickLabels(context, _draft, widget.allLabels);
    if (labels != null && mounted) {
      _apply(_draft.copyWith(labels: labels));
    }
  }

  Future<void> _pickReminderAction() async {
    final l10n = AppLocalizations.of(context);
    final result = await _pickReminder(context, _draft);
    if (result == null || !mounted) return;
    _apply(
      _draft.copyWith(reminderAtMs: result < 0 ? null : result),
      reminderJustSet: result >= 0,
    );
    if (result >= 0 && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.moreNotesReminderSet)));
    }
  }

  void _archiveAndClose() {
    _closingWithAction = true;
    final draft = _draft;
    Navigator.pop(context);
    if (draft.isEmpty) {
      _NoteMediaStore.deleteNames(_NoteMediaStore.namesOf(draft));
      if (!widget.isNew) widget.onEmptyClose(draft);
    } else {
      widget.onToggleArchive(draft);
    }
  }

  void _deleteAndClose() {
    _closingWithAction = true;
    final draft = _draft;
    Navigator.pop(context);
    if (draft.isEmpty) {
      _NoteMediaStore.deleteNames(_NoteMediaStore.namesOf(draft));
      if (!widget.isNew) widget.onEmptyClose(draft);
    } else {
      widget.onDelete(draft);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = ThalabPalette.isDark(context);
    final bg = _draft.colorIndex == 0
        ? Colors.transparent
        : quickNoteColors[_draft.colorIndex].of(context);
    final locale = Localizations.localeOf(context).toString();
    final editedLabel = l10n.moreNotesEdited(
      DateFormat.yMMMd(locale)
          .add_Hm()
          .format(DateTime.fromMillisecondsSinceEpoch(_draft.updatedAtMs)),
    );
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_closingWithAction && _draft.isEmpty) {
          widget.onEmptyClose(_draft);
        }
      },
      child: Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: ThalabPalette.text(context),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: _draft.pinned
                        ? l10n.moreNotesUnpin
                        : l10n.moreNotesPin,
                    icon: Icon(
                      _draft.pinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      color: _draft.pinned
                          ? ThalabPalette.readable(context, _accent)
                          : ThalabPalette.muted(context),
                    ),
                    onPressed: () {
                      Haptics.selectionClick();
                      _apply(_draft.copyWith(pinned: !_draft.pinned));
                    },
                  ),
                ],
              ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RuledPaperPainter(
                          lineColor: ThalabPalette.border(context)
                              .withValues(alpha: dark ? 0.35 : 0.55),
                          marginColor: ThalabPalette.readable(
                            context,
                            _accent,
                          ).withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        20,
                        4,
                        20,
                        16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _titleController,
                            maxLength: quickNotesMaxTitleChars,
                            maxLines: null,
                            onChanged: _onTitleChanged,
                            style: TextStyle(
                              fontSize: ThalabType.headline,
                              fontWeight: ThalabType.heavy,
                              color: ThalabPalette.text(context),
                              height: 1.35,
                            ),
                            decoration: InputDecoration(
                              hintText: l10n.moreNotesTitleHint,
                              hintStyle: TextStyle(
                                color: ThalabPalette.muted(context),
                              ),
                              border: InputBorder.none,
                              counterText: '',
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          if (_draft.reminderAtMs != null ||
                              _draft.labels.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (_draft.reminderAtMs != null)
                                  InputChip(
                                    avatar: Icon(
                                      Icons.notifications_active_rounded,
                                      size: 16,
                                      color: ThalabPalette.readable(
                                        context,
                                        _accent,
                                      ),
                                    ),
                                    label: Text(
                                      DateFormat.MMMd(locale).add_Hm().format(
                                        DateTime.fromMillisecondsSinceEpoch(
                                          _draft.reminderAtMs!,
                                        ),
                                      ),
                                    ),
                                    onPressed: _pickReminderAction,
                                    onDeleted: () => _apply(
                                      _draft.copyWith(reminderAtMs: null),
                                    ),
                                  ),
                                for (final label in _draft.labels)
                                  InputChip(
                                    avatar: const Icon(
                                      Icons.label_outline_rounded,
                                      size: 16,
                                    ),
                                    label: Text(label),
                                    onPressed: _pickLabelsAction,
                                    onDeleted: () => _apply(
                                      _draft.copyWith(
                                        labels: [
                                          for (final l in _draft.labels)
                                            if (l != label) l,
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          if (_draft.isChecklist)
                            _checklistBody(l10n)
                          else
                            TextField(
                              controller: _bodyController,
                              autofocus: widget.isNew,
                              maxLength: quickNotesMaxChars,
                              maxLines: null,
                              minLines: 6,
                              onChanged: _onBodyChanged,
                              style: TextStyle(
                                fontSize: ThalabType.bodyLg,
                                fontWeight: ThalabType.medium,
                                color: ThalabPalette.text(context),
                                height: ThalabType.bodyLineHeight,
                              ),
                              decoration: InputDecoration(
                                hintText: l10n.moreNotesHint,
                                hintStyle: TextStyle(
                                  color: ThalabPalette.muted(context),
                                ),
                                border: InputBorder.none,
                                counterText: '',
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          if (_draft.imageNames.isNotEmpty ||
                              _draft.kind == QuickNoteKind.image) ...[
                            const SizedBox(height: 16),
                            _editorImages(l10n),
                          ],
                          if (_draft.strokes.isNotEmpty ||
                              _draft.kind == QuickNoteKind.drawing) ...[
                            const SizedBox(height: 16),
                            _editorDrawing(l10n, dark),
                          ],
                          if (_draft.audioName != null ||
                              _draft.kind == QuickNoteKind.audio) ...[
                            const SizedBox(height: 16),
                            _NoteAudioSection(
                              note: _draft,
                              onChanged: (updated) => _apply(updated),
                              onDictated: _dictated,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              l10n.moreNotesTranscript,
                              style: TextStyle(
                                fontSize: ThalabType.body,
                                fontWeight: ThalabType.heavy,
                                color: ThalabPalette.muted(context),
                              ),
                            ),
                            TextField(
                              controller: _transcriptController,
                              maxLength: quickNotesMaxChars,
                              maxLines: null,
                              minLines: 2,
                              onChanged: _onTranscriptChanged,
                              style: TextStyle(
                                fontSize: ThalabType.bodyLg,
                                fontWeight: ThalabType.medium,
                                color: ThalabPalette.text(context),
                                height: ThalabType.bodyLineHeight,
                              ),
                              decoration: InputDecoration(
                                hintText: l10n.moreNotesTranscriptHint,
                                hintStyle: TextStyle(
                                  color: ThalabPalette.muted(context),
                                ),
                                border: InputBorder.none,
                                counterText: '',
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    editedLabel,
                    style: TextStyle(
                      fontSize: ThalabType.captionLg,
                      fontWeight: ThalabType.medium,
                      color: ThalabPalette.muted(context),
                    ),
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: ThalabPalette.card(context)
                      .withValues(alpha: dark ? 0.55 : 0.8),
                  border: Border(
                    top: BorderSide(color: ThalabPalette.border(context)),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _toolButton(
                      tooltip: l10n.moreNotesAddToSheet,
                      icon: Icons.add_circle_outline_rounded,
                      onPressed: _addMediaSheet,
                    ),
                    _toolButton(
                      tooltip: l10n.moreNotesOrganize,
                      icon: Icons.palette_outlined,
                      onPressed: _organizeSheet,
                    ),
                    _toolButton(
                      tooltip: _draft.isChecklist
                          ? l10n.moreNotesToText
                          : l10n.moreNotesToChecklist,
                      icon: _draft.isChecklist
                          ? Icons.notes_rounded
                          : Icons.checklist_rounded,
                      onPressed: _toggleChecklist,
                    ),
                    _toolButton(
                      tooltip: l10n.moreNotesReminder,
                      icon: _draft.reminderAtMs != null
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      active: _draft.reminderAtMs != null,
                      onPressed: _pickReminderAction,
                    ),
                    _toolButton(
                      tooltip: l10n.moreNotesSheetOptions,
                      icon: Icons.more_horiz_rounded,
                      onPressed: _moreSheet,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _editorImages(AppLocalizations l10n) {
    return FutureBuilder<Directory>(
      future: _NoteMediaStore.dir(),
      builder: (context, snapshot) {
        final dir = snapshot.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_draft.imageNames.isNotEmpty && dir != null)
              SizedBox(
                height: 190,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _draft.imageNames.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final name = _draft.imageNames[index];
                    final file = File('${dir.path}/$name');
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(ThalabRadius.lg),
                          child: InkWell(
                            onTap: () => showDialog<void>(
                              context: context,
                              builder: (dialogContext) => Dialog(
                                insetPadding: const EdgeInsets.all(16),
                                child: InteractiveViewer(
                                  child: Image.file(file, fit: BoxFit.contain),
                                ),
                              ),
                            ),
                            child: Image.file(
                              file,
                              width: index == 0 ? 250 : 150,
                              height: 190,
                              fit: BoxFit.cover,
                              cacheWidth: 720,
                              errorBuilder: (_, _, _) => Container(
                                width: 150,
                                height: 190,
                                color: ThalabPalette.card(context),
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: ThalabPalette.muted(context),
                                ),
                              ),
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          top: 6,
                          end: 6,
                          child: IconButton(
                            tooltip: l10n.commonDelete,
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black.withValues(
                                alpha: 0.45,
                              ),
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.close_rounded, size: 19),
                            onPressed: () => _removeImage(name),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _addImages(),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(l10n.moreNotesAddImage),
                ),
                OutlinedButton.icon(
                  onPressed: () => _addImages(camera: true),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(l10n.moreNotesTakePhoto),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _editorDrawing(AppLocalizations l10n, bool dark) {
    final paper = dark ? const Color(0xFF241D16) : const Color(0xFFFFFBF2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.lg),
          onTap: _openDrawing,
          child: Container(
            height: 210,
            width: double.infinity,
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
              border: Border.all(color: ThalabPalette.border(context)),
            ),
            child: _draft.strokes.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.draw_outlined,
                          size: 34,
                          color: ThalabPalette.readable(context, _accent),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.moreNotesDrawHint,
                          style: TextStyle(
                            fontSize: ThalabType.bodyLg,
                            fontWeight: ThalabType.bold,
                            color: ThalabPalette.muted(context),
                          ),
                        ),
                      ],
                    ),
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(ThalabRadius.lg),
                    child: CustomPaint(
                      painter: _StrokesPainter(
                        strokes: _draft.strokes,
                        paperColor: paper,
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _openDrawing,
          icon: const Icon(Icons.edit_rounded),
          label: Text(l10n.moreNotesEditDrawing),
        ),
      ],
    );
  }

  Widget _toolButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
    bool active = false,
  }) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 23),
      color: active
          ? ThalabPalette.readable(context, _accent)
          : ThalabPalette.text(context),
      onPressed: onPressed,
    );
  }

  Widget _checklistBody(AppLocalizations l10n) {
    final filled = _draft.items.where((i) => i.text.trim().isNotEmpty).toList();
    final done = filled.where((i) => i.done).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (filled.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(ThalabRadius.pill),
            child: LinearProgressIndicator(
              value: done / filled.length,
              minHeight: 7,
              backgroundColor: ThalabPalette.border(context),
              color: ThalabPalette.readable(context, _accent),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            l10n.moreNotesChecklistProgress(done, filled.length),
            style: TextStyle(
              fontSize: ThalabType.captionLg,
              fontWeight: ThalabType.bold,
              color: ThalabPalette.muted(context),
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (var i = 0; i < _draft.items.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                visualDensity: VisualDensity.standard,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  _draft.items[i].done
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  size: 24,
                  color: _draft.items[i].done
                      ? ThalabPalette.readable(context, _accent)
                      : ThalabPalette.muted(context),
                ),
                onPressed: () => _toggleItem(i),
              ),
              Expanded(
                child: TextField(
                  controller: _itemControllers[i],
                  focusNode: _itemFocusNodes[i],
                  autofocus: widget.isNew && i == 0,
                  maxLength: quickNotesMaxItemChars,
                  maxLines: null,
                  textInputAction: TextInputAction.next,
                  onChanged: (value) => _onItemChanged(i, value),
                  onSubmitted: (_) => _addItem(afterIndex: i),
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.medium,
                    color: _draft.items[i].done
                        ? ThalabPalette.muted(context)
                        : ThalabPalette.text(context),
                    decoration: _draft.items[i].done
                        ? TextDecoration.lineThrough
                        : null,
                    height: ThalabType.bodyLineHeight,
                  ),
                  decoration: InputDecoration(
                    hintText: l10n.moreNotesChecklistItemHint,
                    hintStyle: TextStyle(color: ThalabPalette.muted(context)),
                    border: InputBorder.none,
                    counterText: '',
                    isDense: true,
                    contentPadding: const EdgeInsets.only(top: 8),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.standard,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: ThalabPalette.muted(context),
                ),
                onPressed: () => _removeItem(i),
              ),
            ],
          ),
        TextButton.icon(
          onPressed: () => _addItem(),
          icon: Icon(
            Icons.add_rounded,
            color: ThalabPalette.readable(context, _accent),
          ),
          label: Text(
            l10n.moreNotesChecklistAdd,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.bold,
              color: ThalabPalette.readable(context, _accent),
            ),
          ),
        ),
      ],
    );
  }
}
