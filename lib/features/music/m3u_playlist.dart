import 'dart:convert';

import '../../core/error_log.dart';

/// تصدير/استيراد قوائم التشغيل بصيغة M3U — منطق نقي بلا واجهة ولا
/// مشغّل، عشان يبقى قابلًا للاختبار وحده (نفس نمط playlist_logic.dart).
///
/// صدق المسارات: ملف M3U يحمل مسارات ملفات كما هي على الجهاز الذي
/// صدّره، وقد لا تُحلّ على جهاز آخر (بطاقة ذاكرة مختلفة، مجلد منقول).
/// لذلك الاستيراد لا يصمت أبدًا: يطابق بما يستطيع (مسار كامل، ثم
/// لاحقة مسار، ثم اسم ملف فريد، ثم عنوان فريد) ويُرجع عدّادات
/// المطابَق وغير المطابَق والملتبس والمكرر ليُعرض كلٌّ منها للمستخدم.

/// سطر واحد في ملف M3U: موقع (مسار أو رابط) وعنوان/مدة اختياريان
/// من سطر ‎#EXTINF‎ السابق له إن وُجد.
class M3uEntry {
  final String location;
  final String? title;
  final int? durationSeconds;

  const M3uEntry(this.location, {this.title, this.durationSeconds});
}

class M3uParseResult {
  final List<M3uEntry> entries;

  /// اسم القائمة من ‎#PLAYLIST:‎ إن وُجد.
  final String? playlistName;

  /// أسطر تعليق/توجيهات غير معروفة تُخطّيت (لا تُخفى عن العدّ).
  final int ignoredDirectives;

  /// مداخل زائدة عن السقف تُخطّيت حمايةً من ملف ضخم/مشوّه.
  final int truncatedEntries;

  const M3uParseResult({
    required this.entries,
    this.playlistName,
    this.ignoredDirectives = 0,
    this.truncatedEntries = 0,
  });
}

/// مرجع مقطع من مكتبة الجهاز لأغراض التصدير والمطابقة.
class M3uTrackRef {
  final String id;
  final String path;
  final String title;
  final String artist;
  final int durationSeconds;

  const M3uTrackRef({
    required this.id,
    required this.path,
    required this.title,
    this.artist = '',
    this.durationSeconds = 0,
  });
}

class M3uExportResult {
  final String content;

  /// مقاطع كُتبت فعلًا في الملف.
  final int exportedCount;

  /// مقاطع تُخطّيت لأنها غير متاحة في المكتبة الحالية (لا مسار لها
  /// نكتبه) أو مسارها فارغ — تُعرض للمستخدم ولا تُخفى.
  final int skippedCount;

  const M3uExportResult({
    required this.content,
    required this.exportedCount,
    required this.skippedCount,
  });
}

class M3uMatchResult {
  /// معرّفات مكتبة مطابَقة بترتيب ظهورها في الملف، بلا تكرار.
  final List<String> matchedIds;

  /// مواقع لم تُطابَق بأي مقطع في المكتبة (بما فيها الروابط).
  final List<String> unmatchedLocations;

  /// مواقع التبست بين أكثر من مقطع (نفس اسم الملف مثلًا) فلم نختر
  /// عن المستخدم عشوائيًا.
  final List<String> ambiguousLocations;

  /// مداخل طابَقت مقطعًا موجودًا أصلًا في نتيجة الاستيراد.
  final int duplicateCount;

  /// إجمالي مداخل الملف. دائمًا:
  /// matched + unmatched + ambiguous + duplicates == total.
  final int totalEntries;

  const M3uMatchResult({
    required this.matchedIds,
    required this.unmatchedLocations,
    required this.ambiguousLocations,
    required this.duplicateCount,
    required this.totalEntries,
  });

  int get matchedCount => matchedIds.length;
}

/// فكّ بايتات ملف M3U: UTF-8 أولًا (M3U8)، ثم UTF-16 بعلامة BOM
/// (تصدير ويندوز الشائع)، وإلا Latin-1 كملاذ أخير — مسارات ASCII
/// تبقى سليمة حتى لو تشوّهت عناوين عربية بترميز قديم، والمطابقة
/// تعتمد المسار/اسم الملف قبل العنوان أصلًا.
String decodeM3uBytes(List<int> bytes) {
  if (bytes.length >= 2 &&
      ((bytes[0] == 0xFF && bytes[1] == 0xFE) ||
          (bytes[0] == 0xFE && bytes[1] == 0xFF))) {
    final littleEndian = bytes[0] == 0xFF;
    final units = <int>[];
    for (var i = 2; i + 1 < bytes.length; i += 2) {
      units.add(
        littleEndian
            ? bytes[i] | (bytes[i + 1] << 8)
            : (bytes[i] << 8) | bytes[i + 1],
      );
    }
    return String.fromCharCodes(units);
  }
  try {
    return utf8.decode(bytes);
  } catch (e) {
    ErrorLog.instance.record(
      'music: playlist is not UTF-8, used latin1',
      StackTrace.current,
      kind: 'music',
      where: 'music:m3u-utf8-fallback',
      errorType: '${e.runtimeType}',
    );
    return latin1.decode(bytes);
  }
}

/// تحليل محتوى M3U بتسامح: BOM، نهايات CRLF/CR/LF، تعليقات ‎#‎،
/// ‎#EXTM3U‎، ‎#EXTINF‎ بخصائص مقتبسة ومدد عشرية/سالبة، ‎#PLAYLIST‎،
/// مسارات نسبية ومطلقة وروابط ‎file://‎ مرمّزة بالنسبة المئوية.
/// سطر ‎#EXTINF‎ بلا موقع بعده يُسقط ولا يلتصق بمدخل لاحق بعيد.
M3uParseResult parseM3u(String raw, {int maxEntries = 10000}) {
  var text = raw;
  while (text.startsWith('\uFEFF')) {
    text = text.substring(1);
  }
  final entries = <M3uEntry>[];
  String? playlistName;
  var ignored = 0;
  var truncated = 0;
  String? pendingTitle;
  int? pendingDuration;

  for (final rawLine in text.split(RegExp(r'\r\n|\r|\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#')) {
      final upper = line.toUpperCase();
      if (upper.startsWith('#EXTINF:')) {
        final parsed = _parseExtInf(line.substring('#EXTINF:'.length));
        pendingDuration = parsed.$1;
        pendingTitle = parsed.$2;
      } else if (upper.startsWith('#PLAYLIST:')) {
        final name = line.substring('#PLAYLIST:'.length).trim();
        if (name.isNotEmpty) playlistName ??= name;
        // توجيه لا يخص المدخل التالي: لا يمسح EXTINF معلّقًا.
      } else {
        // ‎#EXTM3U‎ وتعليقات وتوجيهات أخرى (EXTGRP/EXTVLCOPT…).
        ignored++;
        if (!upper.startsWith('#EXTM3U')) {
          // تعليق بين EXTINF وموقعه يقطع الارتباط بدل إلصاق عنوان
          // بمقطع لا يخصه.
          pendingTitle = null;
          pendingDuration = null;
        }
      }
      continue;
    }
    if (entries.length >= maxEntries) {
      truncated++;
    } else {
      entries.add(
        M3uEntry(
          _normalizeLocation(line),
          title: pendingTitle,
          durationSeconds: pendingDuration,
        ),
      );
    }
    pendingTitle = null;
    pendingDuration = null;
  }
  return M3uParseResult(
    entries: entries,
    playlistName: playlistName,
    ignoredDirectives: ignored,
    truncatedEntries: truncated,
  );
}

/// ‎#EXTINF:<مدة> [خصائص],<عنوان>‎ — الفاصلة الفاصلة هي أول فاصلة
/// خارج علامات الاقتباس، والعنوان نفسه قد يحوي فواصل. مدة سالبة أو
/// غير رقمية تعني «غير معروفة» فترجع null لا رقمًا مخترعًا.
(int?, String?) _parseExtInf(String rest) {
  var inQuotes = false;
  var comma = -1;
  for (var i = 0; i < rest.length; i++) {
    final ch = rest[i];
    if (ch == '"') inQuotes = !inQuotes;
    if (ch == ',' && !inQuotes) {
      comma = i;
      break;
    }
  }
  final head = (comma < 0 ? rest : rest.substring(0, comma)).trim();
  final title = comma < 0 ? null : rest.substring(comma + 1).trim();
  final firstToken = head.split(RegExp(r'\s+')).first;
  final seconds = double.tryParse(firstToken);
  return (
    (seconds == null || !seconds.isFinite || seconds < 0)
        ? null
        : seconds.round(),
    (title == null || title.isEmpty) ? null : title,
  );
}

/// ينظّف موقعًا مكتوبًا: يزيل اقتباسًا محيطًا، ويحوّل ‎file://‎ إلى
/// مسار حقيقي مفكوك الترميز النسبي. الروابط الأخرى تبقى كما هي
/// لتُبلَّغ غير مطابَقة بدل ادّعاء أنها ملفات محلية.
String _normalizeLocation(String line) {
  var loc = line.trim();
  if (loc.length >= 2 &&
      ((loc.startsWith('"') && loc.endsWith('"')) ||
          (loc.startsWith("'") && loc.endsWith("'")))) {
    loc = loc.substring(1, loc.length - 1).trim();
  }
  if (loc.toLowerCase().startsWith('file://')) {
    try {
      return Uri.parse(loc).toFilePath();
    } catch (e) {
      ErrorLog.instance.record(
        'music: playlist file URI unreadable',
        StackTrace.current,
        kind: 'music',
        where: 'music:m3u-file-uri',
        errorType: '${e.runtimeType}',
      );
      return loc;
    }
  }
  return loc;
}

String _oneLine(String s) => s.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();

String _basename(String path) {
  final normalized = path.replaceAll('\\', '/');
  final idx = normalized.lastIndexOf('/');
  return idx < 0 ? normalized : normalized.substring(idx + 1);
}

/// بناء محتوى M3U لقائمة: ‎#EXTM3U‎ ثم ‎#PLAYLIST‎ ثم لكل مقطع
/// ‎#EXTINF:<مدة أو -1>,<فنان - عنوان>‎ ومساره المطلق كما هو على
/// هذا الجهاز. [ids] ترتيب القائمة، و[library] مقاطع المكتبة
/// الحالية؛ معرّف غير موجود فيها يُعدّ متخطّى ولا يُخترع له مسار.
M3uExportResult buildM3uExport({
  required String playlistName,
  required List<String> ids,
  required List<M3uTrackRef> library,
}) {
  final byId = <String, M3uTrackRef>{for (final t in library) t.id: t};
  final buf = StringBuffer('#EXTM3U\n');
  final name = _oneLine(playlistName);
  if (name.isNotEmpty) buf.writeln('#PLAYLIST:$name');
  var exported = 0;
  var skipped = 0;
  for (final id in ids) {
    final track = byId[id];
    if (track == null || track.path.trim().isEmpty) {
      skipped++;
      continue;
    }
    final title = _oneLine(track.title);
    final artist = _oneLine(track.artist);
    final label = title.isEmpty
        ? _basename(track.path)
        : (artist.isNotEmpty && !title.startsWith(artist)
              ? '$artist - $title'
              : title);
    final duration = track.durationSeconds > 0 ? track.durationSeconds : -1;
    buf.writeln('#EXTINF:$duration,${_oneLine(label)}');
    buf.writeln(track.path.trim());
    exported++;
  }
  return M3uExportResult(
    content: buf.toString(),
    exportedCount: exported,
    skippedCount: skipped,
  );
}

/// أجزاء مسار للمقارنة: شرطات مائلة موحّدة، بلا ‎.‎ أو ‎..‎ بادئة
/// أو حرف محرك ويندوز — المسار النسبي من جهاز آخر يُطابَق بلاحقته.
List<String> _pathSegments(String path) {
  var p = path.trim().replaceAll('\\', '/');
  // مسار مرمّز بالنسبة المئوية بلا مخطط: جرّب فكّه، وإن فشل أبقِه.
  if (p.contains('%')) {
    try {
      p = Uri.decodeComponent(p);
    } catch (e) {
      ErrorLog.instance.record(
        'music: playlist path percent-decode failed',
        StackTrace.current,
        kind: 'music',
        where: 'music:m3u-percent-decode',
        errorType: '${e.runtimeType}',
      );
    }
  }
  final segments = p.split('/').where((s) => s.isNotEmpty && s != '.').toList();
  while (segments.isNotEmpty && segments.first == '..') {
    segments.removeAt(0);
  }
  if (segments.isNotEmpty && RegExp(r'^[A-Za-z]:$').hasMatch(segments.first)) {
    segments.removeAt(0);
  }
  return segments;
}

String _normTitle(String s) {
  var t = s.toLowerCase().trim();
  t = t.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
  t = t.replaceAll(RegExp(r'[إأآٱ]'), 'ا');
  t = t.replaceAll('ى', 'ي').replaceAll('ة', 'ه');
  t = t.replaceAll(RegExp(r'\s+'), ' ');
  return t;
}

String _stripExtension(String name) {
  final idx = name.lastIndexOf('.');
  return idx > 0 ? name.substring(0, idx) : name;
}

bool _isRemoteLocation(String loc) =>
    RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*://').hasMatch(loc);

/// مطابقة مداخل M3U بمكتبة الجهاز، بترتيب قوة الدليل:
/// 1. مسار كامل مطابق. 2. أطول لاحقة مسار مشتركة (مجلد+ملف على
/// الأقل) — تنقذ مسارات جهاز آخر ومسارات نسبية. 3. اسم ملف فريد.
/// 4. عنوان EXTINF فريد (أو فريد داخل المرشحين الملتبسين).
/// الالتباس لا يُحسم عشوائيًا؛ يُبلَّغ. الروابط لا تُطابَق أبدًا.
M3uMatchResult matchM3uEntries(
  List<M3uEntry> entries,
  List<M3uTrackRef> library,
) {
  final librarySegments = <String, List<String>>{
    for (final t in library) t.id: _pathSegments(t.path),
  };
  final byBasename = <String, List<M3uTrackRef>>{};
  for (final t in library) {
    final segs = librarySegments[t.id]!;
    if (segs.isEmpty) continue;
    byBasename.putIfAbsent(segs.last.toLowerCase(), () => []).add(t);
  }
  // عناوين قابلة للمطابقة: العنوان، «فنان - عنوان»، اسم الملف بلا لاحقة.
  final byTitle = <String, Set<String>>{};
  for (final t in library) {
    final keys = <String>{
      _normTitle(t.title),
      if (t.artist.trim().isNotEmpty) _normTitle('${t.artist} - ${t.title}'),
      _normTitle(_stripExtension(_basename(t.path))),
    }..remove('');
    for (final k in keys) {
      byTitle.putIfAbsent(k, () => <String>{}).add(t.id);
    }
  }

  final matchedIds = <String>[];
  final matchedSet = <String>{};
  final unmatched = <String>[];
  final ambiguous = <String>[];
  var duplicates = 0;

  for (final entry in entries) {
    final loc = entry.location;
    String? matchedId;
    var isAmbiguous = false;

    if (!_isRemoteLocation(loc)) {
      final segs = _pathSegments(loc);
      final candidates = segs.isEmpty
          ? const <M3uTrackRef>[]
          : (byBasename[segs.last.toLowerCase()] ?? const <M3uTrackRef>[]);
      if (candidates.length == 1) {
        // اسم ملف فريد في المكتبة كلها: دليل كافٍ وحده.
        matchedId = candidates.single.id;
      } else if (candidates.length > 1) {
        // جرّب أطول لاحقة مشتركة أولًا؛ أول طول له مرشحون يحسم:
        // واحد = مطابقة، أكثر = التباس (الأقصر لن يقلّلهم).
        List<M3uTrackRef>? suffixHits;
        for (var k = segs.length; k >= 2 && suffixHits == null; k--) {
          final tail = segs.sublist(segs.length - k);
          final hits = candidates.where((t) {
            final lib = librarySegments[t.id]!;
            if (lib.length < k) return false;
            for (var i = 0; i < k; i++) {
              if (lib[lib.length - k + i].toLowerCase() !=
                  tail[i].toLowerCase()) {
                return false;
              }
            }
            return true;
          }).toList();
          if (hits.isNotEmpty) suffixHits = hits;
        }
        if (suffixHits != null && suffixHits.length == 1) {
          matchedId = suffixHits.single.id;
        } else {
          // التباس مسار: العنوان قد يحسم داخل المرشحين فقط.
          final pool = (suffixHits ?? candidates).map((t) => t.id).toSet();
          matchedId = _titleMatch(entry.title, byTitle, restrictTo: pool);
          isAmbiguous = matchedId == null;
        }
      }
    }

    // لا مرشح مسار أصلًا: عنوان فريد في المكتبة كلها آخر ملاذ.
    if (matchedId == null && !isAmbiguous && !_isRemoteLocation(loc)) {
      matchedId = _titleMatch(entry.title, byTitle);
      if (matchedId == null &&
          entry.title != null &&
          _titleCandidates(entry.title!, byTitle).length > 1) {
        isAmbiguous = true;
      }
    }

    if (matchedId != null) {
      if (matchedSet.add(matchedId)) {
        matchedIds.add(matchedId);
      } else {
        duplicates++;
      }
    } else if (isAmbiguous) {
      ambiguous.add(loc);
    } else {
      unmatched.add(loc);
    }
  }

  return M3uMatchResult(
    matchedIds: matchedIds,
    unmatchedLocations: unmatched,
    ambiguousLocations: ambiguous,
    duplicateCount: duplicates,
    totalEntries: entries.length,
  );
}

Set<String> _titleCandidates(String title, Map<String, Set<String>> byTitle) {
  final out = <String>{};
  final full = _normTitle(title);
  out.addAll(byTitle[full] ?? const <String>{});
  // «فنان - عنوان» من ملف آخر قد يقابل عنواننا وحده والعكس.
  final dash = title.lastIndexOf(' - ');
  if (dash > 0) {
    out.addAll(
      byTitle[_normTitle(title.substring(dash + 3))] ?? const <String>{},
    );
  }
  return out;
}

String? _titleMatch(
  String? title,
  Map<String, Set<String>> byTitle, {
  Set<String>? restrictTo,
}) {
  if (title == null || title.trim().isEmpty) return null;
  var candidates = _titleCandidates(title, byTitle);
  if (restrictTo != null) candidates = candidates.intersection(restrictTo);
  return candidates.length == 1 ? candidates.single : null;
}

/// اسم قائمة غير مستخدم: المطلوب بعد القص أو [fallback]، وعند
/// التعارض «الاسم (2)» فصاعدًا — الاستيراد لا يدهس قائمة موجودة
/// ولا يفشل صامتًا بسبب اسم مكرر؛ الاسم الفعلي يُبلَّغ للمستخدم.
String uniquePlaylistName(
  Map<String, List<String>> playlists,
  String desired,
  String fallback,
) {
  var base = desired.trim();
  if (base.isEmpty) base = fallback.trim();
  if (base.isEmpty) base = 'M3U';
  if (!playlists.containsKey(base)) return base;
  var n = 2;
  while (playlists.containsKey('$base ($n)')) {
    n++;
  }
  return '$base ($n)';
}

/// تطبيق استيراد على خريطة القوائم: لا مطابقة = لا قائمة فارغة
/// تُنشأ (يرجع null)؛ وإلا قائمة جديدة بالاسم الفعلي الفريد.
String? applyM3uImport(
  Map<String, List<String>> playlists, {
  required String desiredName,
  required String fallbackName,
  required M3uMatchResult match,
}) {
  if (match.matchedIds.isEmpty) return null;
  final name = uniquePlaylistName(playlists, desiredName, fallbackName);
  playlists[name] = List<String>.from(match.matchedIds);
  return name;
}

/// اسم ملف آمن للتصدير من اسم القائمة: بلا رموز مسارات/نظام،
/// بسقف طول، وبلاحقة ‎.m3u‎ دائمًا.
String m3uFileNameFor(String playlistName) {
  var base = playlistName
      .replaceAll(RegExp(r'[\\/:*?"<>|\u0000-\u001F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'^\.+|\.+$'), '')
      .trim();
  final runes = base.runes.toList();
  if (runes.length > 80) {
    base = String.fromCharCodes(runes.take(80)).trim();
  }
  if (base.isEmpty) base = 'playlist';
  return '$base.m3u';
}
