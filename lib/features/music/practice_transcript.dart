import 'dart:convert';

import 'music_models.dart';

/// «استوديو التدريب» (Mu1) و«مكتب التفريغ اليدوي» (Mu5): منطق نقي
/// بلا واجهة ولا مشغّل، حتى يُختبر وحده.
///
/// Mu1: مقاطع تدريب A–B مسماة لأي أغنية/تسجيل، سرعة تشغيل من
/// المشغّل القائم (just_audio `setSpeed` — لا وعد بثبات الطبقة
/// الصوتية فوق ما يفعله المشغّل فعلًا)، ومترونوم بنبضة مولّدة
/// محليًا (صوت نظام + اهتزاز + وميض مرئي، بلا ملف صوتي).
/// فصول المسجل نقاط A/B جاهزة في الشاشة.
///
/// Mu5: تفريغ بيد المستخدم صراحة — لا تفريغ تلقائي ولا STT مدّعى
/// (لا حزمة). تشغيل مبطّأ، ختم زمني بضغطة، قفز بالنقر على السطر،
/// تصدير نص/SRT عبر المشاركة القائمة، وتحويل أسطر إلى بطاقات
/// مراجعة في ركن الطلاب (`thalab_flashcards_json` القائم).
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر في backup_prefs_test):
/// المفتاحان [practiceSegmentsPrefsKey] و[transcriptsPrefsKey]
/// يدخلان النسخة عمدًا بلا تنقية — تعريفات مقاطع ونصوص كتبها
/// المستخدم، بمفاتيح اسم/مدة فقط ([practiceTrackKeyOf]) بلا
/// مسارات جهاز وبلا معرّفات MediaStore، مثل رفّ الصوتيات الطويلة.
/// الصوت نفسه لا يدخل أبدًا. عنصر لا يوجد ملفه على الجهاز الجديد
/// يبقى ظاهرًا بصدق ولا يُحذف صامتًا.
const String practiceSegmentsPrefsKey = 'audio_practice_segments_v1';
const String transcriptsPrefsKey = 'audio_transcripts_v1';

/// مفتاح بطاقات مراجعة ركن الطلاب القائم (academic_hub).
const String flashcardsPrefsKey = 'thalab_flashcards_json';

const int practiceSegmentsCap = 200;
const int transcriptsCap = 100;
const int transcriptLinesCap = 2000;
const int practiceNameMaxChars = 80;
const int transcriptLineMaxChars = 500;

/// سرعات التدريب/التفريغ المسموحة — أبطأ من سرعات الرف لأن
/// الغرض تعلّم وتفريغ، وكلها داخل ما يقبله المشغّل القائم.
const List<double> practiceSpeeds = <double>[0.5, 0.75, 0.9, 1.0, 1.25];

const int metronomeMinBpm = 30;
const int metronomeMaxBpm = 240;

int clampBpm(int bpm) => bpm.clamp(metronomeMinBpm, metronomeMaxBpm).toInt();

/// فترة النبضة بالميللي ثانية لسرعة [bpm] (بعد القصّ للمدى).
int metronomeIntervalMs(int bpm) => (60000 / clampBpm(bpm)).round();

/// نبضة أولى في ميزان 4/4 تُبرز بصريًا/اهتزازيًا عن باقي النبضات.
bool metronomeIsAccent(int beatIndex) => beatIndex % 4 == 0;

double _clampSpeed(double speed) {
  if (!speed.isFinite || speed <= 0) return 1.0;
  return speed.clamp(0.5, 1.25).toDouble();
}

/// مفتاح مقطع بمفردات الاسم/المدة فقط — نفس صيغة رفّ الصوتيات
/// الطويلة، بلا مسار وبلا معرّف جهاز.
String practiceTrackKeyOf(String title, int durationSeconds) =>
    '${normalizeArabic(cleanAudioTitle(title))}|$durationSeconds';

/// مقطع تدريب مسمى: نطاق A–B وسرعة ونبضة اختيارية (0 = بلا
/// مترونوم) لمقطع يُعرَّف بمفتاح اسم/مدة.
class PracticeSegment {
  final String id;
  final String name;
  final String trackKey;
  final String trackTitle;
  final int durationSeconds;
  final int startSeconds;
  final int endSeconds;
  final double speed;
  final int bpm;
  final int createdMs;

  const PracticeSegment({
    required this.id,
    required this.name,
    required this.trackKey,
    required this.trackTitle,
    required this.durationSeconds,
    required this.startSeconds,
    required this.endSeconds,
    this.speed = 1.0,
    this.bpm = 0,
    this.createdMs = 0,
  });

  int get lengthSeconds => endSeconds - startSeconds;

  /// هل النطاق صالح للتشغيل المكرر؟ بداية قبل نهاية، وداخل مدة
  /// المقطع إن عُرفت.
  bool get isValid =>
      name.trim().isNotEmpty &&
      startSeconds >= 0 &&
      endSeconds > startSeconds &&
      (durationSeconds <= 0 || endSeconds <= durationSeconds);

  /// هل بلغ الموضع نهاية المقطع فيجب الرجوع لبدايته (A–B)؟
  bool shouldLoopBack(int positionSeconds) =>
      isValid && positionSeconds >= endSeconds;

  PracticeSegment copyWith({String? name, double? speed, int? bpm}) =>
      PracticeSegment(
        id: id,
        name: name ?? this.name,
        trackKey: trackKey,
        trackTitle: trackTitle,
        durationSeconds: durationSeconds,
        startSeconds: startSeconds,
        endSeconds: endSeconds,
        speed: speed ?? this.speed,
        bpm: bpm ?? this.bpm,
        createdMs: createdMs,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'n': name,
        'k': trackKey,
        't': trackTitle,
        'd': durationSeconds,
        'a': startSeconds,
        'b': endSeconds,
        if (speed != 1.0) 's': speed,
        if (bpm > 0) 'bpm': bpm,
        if (createdMs > 0) 'c': createdMs,
      };

  static PracticeSegment? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['n'];
    final key = raw['k'];
    final title = raw['t'];
    final a = raw['a'];
    final b = raw['b'];
    if (name is! String || name.trim().isEmpty) return null;
    if (key is! String || key.isEmpty) return null;
    if (a is! num || b is! num) return null;
    final duration = raw['d'] is num ? (raw['d'] as num).toInt() : 0;
    final seg = PracticeSegment(
      id: raw['id'] is String && (raw['id'] as String).isNotEmpty
          ? raw['id'] as String
          : '$key|${a.toInt()}|${b.toInt()}|${name.trim()}',
      name: name.trim().length > practiceNameMaxChars
          ? name.trim().substring(0, practiceNameMaxChars)
          : name.trim(),
      trackKey: key,
      trackTitle: title is String ? title.trim() : '',
      durationSeconds: duration < 0 ? 0 : duration,
      startSeconds: a.toInt(),
      endSeconds: b.toInt(),
      speed: _clampSpeed(raw['s'] is num ? (raw['s'] as num).toDouble() : 1.0),
      bpm: raw['bpm'] is num && (raw['bpm'] as num).toInt() > 0
          ? clampBpm((raw['bpm'] as num).toInt())
          : 0,
      createdMs: raw['c'] is num ? (raw['c'] as num).toInt() : 0,
    );
    return seg.isValid ? seg : null;
  }
}

/// يبني مقطعًا من مقطع صوتي ونطاق، أو null إن النطاق غير صالح.
/// [idSeed] يجعل المعرّف ثابتًا في الاختبارات؛ في التطبيق وقت الإنشاء.
PracticeSegment? buildPracticeSegment({
  required ThalabAudioTrack track,
  required String displayTitle,
  required String name,
  required int startSeconds,
  required int endSeconds,
  double speed = 1.0,
  int bpm = 0,
  int nowMs = 0,
}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return null;
  final seg = PracticeSegment(
    id: '${practiceTrackKeyOf(displayTitle, track.durationSeconds)}'
        '|$startSeconds|$endSeconds|$nowMs',
    name: trimmed.length > practiceNameMaxChars
        ? trimmed.substring(0, practiceNameMaxChars)
        : trimmed,
    trackKey: practiceTrackKeyOf(displayTitle, track.durationSeconds),
    trackTitle: displayTitle.trim(),
    durationSeconds: track.durationSeconds,
    startSeconds: startSeconds,
    endSeconds: endSeconds,
    speed: _clampSpeed(speed),
    bpm: bpm > 0 ? clampBpm(bpm) : 0,
    createdMs: nowMs,
  );
  return seg.isValid ? seg : null;
}

/// فكّ متسامح: JSON فاسد أو عناصر مشوّهة تُتخطى، والتكرار
/// بالمعرّف يُحذف، والسقف يحفظ الأحدث إنشاءً أولًا في القائمة.
List<PracticeSegment> decodePracticeSegments(String? raw) {
  if (raw == null || raw.isEmpty) return <PracticeSegment>[];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return <PracticeSegment>[];
    final seen = <String>{};
    final out = <PracticeSegment>[];
    for (final e in decoded) {
      final seg = PracticeSegment.fromJson(e);
      if (seg == null || !seen.add(seg.id)) continue;
      out.add(seg);
      if (out.length >= practiceSegmentsCap) break;
    }
    return out;
  } catch (_) {
    return <PracticeSegment>[];
  }
}

String encodePracticeSegments(List<PracticeSegment> segments) =>
    jsonEncode(<Map<String, dynamic>>[
      for (final s in segments.take(practiceSegmentsCap)) s.toJson(),
    ]);

/// إضافة مقطع: نفس المعرّف يُستبدل، والأحدث في المقدمة، والسقف
/// يقصّ الأقدم — لا نمو بلا حد.
List<PracticeSegment> upsertPracticeSegment(
  List<PracticeSegment> segments,
  PracticeSegment segment,
) {
  final next = <PracticeSegment>[
    segment,
    for (final s in segments)
      if (s.id != segment.id) s,
  ];
  return next.length <= practiceSegmentsCap
      ? next
      : next.sublist(0, practiceSegmentsCap);
}

/// حلّ مقطع التدريب على مكتبة الجهاز الحالي بمفتاح الاسم/المدة؛
/// null يعني الملف غير موجود هنا (يُعلن في الشاشة ولا يُحذف).
ThalabAudioTrack? resolvePracticeTrack(
  PracticeSegment segment,
  List<ThalabAudioTrack> tracks,
  String Function(ThalabAudioTrack) titleOf,
) {
  for (final t in tracks) {
    if (practiceTrackKeyOf(titleOf(t), t.durationSeconds) == segment.trackKey) {
      return t;
    }
  }
  return null;
}

// ---------------------------------------------------------------------
// مكتب التفريغ اليدوي
// ---------------------------------------------------------------------

/// سطر تفريغ كتبه المستخدم عند ختم زمني (ثوانٍ من بداية المقطع).
class TranscriptLine {
  final int startSeconds;
  final String text;

  const TranscriptLine({required this.startSeconds, required this.text});

  Map<String, dynamic> toJson() =>
      <String, dynamic>{'s': startSeconds, 't': text};

  static TranscriptLine? fromJson(Object? raw, int durationSeconds) {
    if (raw is! Map) return null;
    final s = raw['s'];
    final t = raw['t'];
    if (s is! num || t is! String || t.trim().isEmpty) return null;
    final sec = s.toInt();
    if (sec < 0) return null;
    if (durationSeconds > 0 && sec > durationSeconds) return null;
    final trimmed = t.trim();
    return TranscriptLine(
      startSeconds: sec,
      text: trimmed.length > transcriptLineMaxChars
          ? trimmed.substring(0, transcriptLineMaxChars)
          : trimmed,
    );
  }
}

/// تفريغ مقطع واحد بيد المستخدم، بمفتاح اسم/مدة كالمقاطع.
class TranscriptDoc {
  final String trackKey;
  final String trackTitle;
  final int durationSeconds;
  final List<TranscriptLine> lines;
  final int updatedMs;

  const TranscriptDoc({
    required this.trackKey,
    required this.trackTitle,
    required this.durationSeconds,
    this.lines = const <TranscriptLine>[],
    this.updatedMs = 0,
  });

  bool get isEmpty => lines.isEmpty;

  /// سطر جديد عند ختمه مرتبًا؛ نفس الثانية تُستبدل (تصحيح سطر)
  /// بدل التكرار، والسقف يرفض الإضافة الصامتة فوقه.
  TranscriptDoc withLine(TranscriptLine line, {int nowMs = 0}) {
    final trimmed = line.text.trim();
    if (trimmed.isEmpty || line.startSeconds < 0) return this;
    if (durationSeconds > 0 && line.startSeconds > durationSeconds) {
      return this;
    }
    final exists = lines.any((l) => l.startSeconds == line.startSeconds);
    if (!exists && lines.length >= transcriptLinesCap) return this;
    final next = <TranscriptLine>[
      for (final l in lines)
        if (l.startSeconds != line.startSeconds) l,
      TranscriptLine(
        startSeconds: line.startSeconds,
        text: trimmed.length > transcriptLineMaxChars
            ? trimmed.substring(0, transcriptLineMaxChars)
            : trimmed,
      ),
    ]..sort((a, b) => a.startSeconds.compareTo(b.startSeconds));
    return TranscriptDoc(
      trackKey: trackKey,
      trackTitle: trackTitle,
      durationSeconds: durationSeconds,
      lines: next,
      updatedMs: nowMs > 0 ? nowMs : updatedMs,
    );
  }

  TranscriptDoc withoutLine(int startSeconds, {int nowMs = 0}) => TranscriptDoc(
        trackKey: trackKey,
        trackTitle: trackTitle,
        durationSeconds: durationSeconds,
        lines: <TranscriptLine>[
          for (final l in lines)
            if (l.startSeconds != startSeconds) l,
        ],
        updatedMs: nowMs > 0 ? nowMs : updatedMs,
      );

  /// رقم السطر الحالي عند موضع التشغيل (آخر سطر بدأ قبله أو
  /// عنده)، أو ‎-1 قبل أول سطر — لتظليل السطر الجاري.
  int lineIndexAt(int positionSeconds) {
    var idx = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].startSeconds <= positionSeconds) {
        idx = i;
      } else {
        break;
      }
    }
    return idx;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'k': trackKey,
        't': trackTitle,
        'd': durationSeconds,
        'lines': <Map<String, dynamic>>[for (final l in lines) l.toJson()],
        if (updatedMs > 0) 'u': updatedMs,
      };

  static TranscriptDoc? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final key = raw['k'];
    if (key is! String || key.isEmpty) return null;
    final duration = raw['d'] is num ? (raw['d'] as num).toInt() : 0;
    final rawLines = raw['lines'];
    final bySec = <int, TranscriptLine>{};
    if (rawLines is List) {
      for (final e in rawLines) {
        final line = TranscriptLine.fromJson(e, duration);
        if (line != null) bySec[line.startSeconds] = line;
        if (bySec.length >= transcriptLinesCap) break;
      }
    }
    final lines = bySec.values.toList()
      ..sort((a, b) => a.startSeconds.compareTo(b.startSeconds));
    return TranscriptDoc(
      trackKey: key,
      trackTitle: raw['t'] is String ? (raw['t'] as String).trim() : '',
      durationSeconds: duration < 0 ? 0 : duration,
      lines: lines,
      updatedMs: raw['u'] is num ? (raw['u'] as num).toInt() : 0,
    );
  }
}

List<TranscriptDoc> decodeTranscripts(String? raw) {
  if (raw == null || raw.isEmpty) return <TranscriptDoc>[];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return <TranscriptDoc>[];
    final seen = <String>{};
    final out = <TranscriptDoc>[];
    for (final e in decoded) {
      final doc = TranscriptDoc.fromJson(e);
      // وثيقة فارغة الأسطر لا تُحفظ: لا معنى لتفريغ بلا نص.
      if (doc == null || doc.isEmpty || !seen.add(doc.trackKey)) continue;
      out.add(doc);
      if (out.length >= transcriptsCap) break;
    }
    return out;
  } catch (_) {
    return <TranscriptDoc>[];
  }
}

String encodeTranscripts(List<TranscriptDoc> docs) =>
    jsonEncode(<Map<String, dynamic>>[
      for (final d in docs.where((d) => !d.isEmpty).take(transcriptsCap))
        d.toJson(),
    ]);

/// حفظ/استبدال وثيقة بمفتاحها؛ الفارغة تحذف وثيقتها.
List<TranscriptDoc> upsertTranscript(
  List<TranscriptDoc> docs,
  TranscriptDoc doc,
) {
  final next = <TranscriptDoc>[
    if (!doc.isEmpty) doc,
    for (final d in docs)
      if (d.trackKey != doc.trackKey) d,
  ];
  return next.length <= transcriptsCap ? next : next.sublist(0, transcriptsCap);
}

/// ختم SRT: `HH:MM:SS,mmm` — الساعات خانتان على الأقل وتكبر.
String srtTimestamp(int totalSeconds) {
  final s = totalSeconds < 0 ? 0 : totalSeconds;
  final h = (s ~/ 3600).toString().padLeft(2, '0');
  final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
  final sec = (s % 60).toString().padLeft(2, '0');
  return '$h:$m:$sec,000';
}

/// نهاية سطر SRT: بداية السطر التالي، أو +3 ثوانٍ للسطر الأخير،
/// مقصوصة بمدة المقطع إن عُرفت ولا تنزل عن ثانية بعد البداية.
int transcriptLineEndSeconds(TranscriptDoc doc, int index) {
  final start = doc.lines[index].startSeconds;
  var end = index + 1 < doc.lines.length
      ? doc.lines[index + 1].startSeconds
      : start + 3;
  if (doc.durationSeconds > 0 && end > doc.durationSeconds) {
    end = doc.durationSeconds;
  }
  return end > start ? end : start + 1;
}

/// تصدير SRT قياسي: ترقيم من 1، نطاق زمني، نص السطر كما كتبه
/// المستخدم حرفيًا.
String transcriptToSrt(TranscriptDoc doc) {
  final buf = StringBuffer();
  for (var i = 0; i < doc.lines.length; i++) {
    final line = doc.lines[i];
    buf
      ..writeln(i + 1)
      ..writeln(
          '${srtTimestamp(line.startSeconds)} --> ${srtTimestamp(transcriptLineEndSeconds(doc, i))}')
      ..writeln(line.text)
      ..writeln();
  }
  return buf.toString().trimRight();
}

/// تصدير نص عادي بأختام `[mm:ss]` قبل كل سطر.
String transcriptToPlainText(TranscriptDoc doc) => <String>[
      for (final l in doc.lines)
        '[${fmtClockSeconds(l.startSeconds)}] ${l.text}',
    ].join('\n');

/// أسطر التفريغ كبطاقات مراجعة: الوجه عنوان المقطع وختمه
/// (يُمرَّر [frontOf] من الواجهة بلغة المستخدم)، والظهر نص
/// السطر. الدمج في بطاقات الطلاب القائمة بلا تكرار وجه+ظهر،
/// ويرجع (القيمة الجديدة للتخزين، عدد المضاف فعلًا).
({String encoded, int added}) mergeTranscriptFlashcards(
  String? existingRaw,
  TranscriptDoc doc, {
  required String Function(TranscriptLine line) frontOf,
}) {
  final cards = <Map<String, dynamic>>[];
  final seen = <String>{};
  try {
    final decoded = existingRaw == null || existingRaw.isEmpty
        ? null
        : jsonDecode(existingRaw);
    if (decoded is List) {
      for (final e in decoded) {
        if (e is! Map) continue;
        final front = e['front']?.toString().trim() ?? '';
        final back = e['back']?.toString().trim() ?? '';
        if (front.isEmpty || back.isEmpty) continue;
        if (!seen.add('$front\u0000$back')) continue;
        cards.add(<String, dynamic>{
          'front': front,
          'back': back,
          'known': e['known'] == true,
        });
      }
    }
  } catch (_) {
    // بطاقات مشوّهة: لا نمسحها صامتًا بكتابة جديدة فوقها.
    return (encoded: existingRaw ?? '[]', added: 0);
  }
  var added = 0;
  for (final line in doc.lines) {
    final front = frontOf(line).trim();
    final back = line.text.trim();
    if (front.isEmpty || back.isEmpty) continue;
    if (!seen.add('$front\u0000$back')) continue;
    cards.add(<String, dynamic>{'front': front, 'back': back, 'known': false});
    added++;
  }
  return (encoded: jsonEncode(cards), added: added);
}
