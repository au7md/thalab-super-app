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

/// فكّ بايتات ملف M3U بترتيب الكشف: UTF-16 بعلامة BOM (تصدير
/// ويندوز الشائع)، ثم UTF-16 بلا BOM (نمط وحدات معقولة فيه سطر
/// جديد — بايتاته NUL صالحة شكليًا في UTF-8 فلا بد أن يسبقه)، ثم
/// UTF-8 (M3U8)، فإذا فشل وكان المحتوى كلمات عربية متصلة بترميز
/// Windows-1256 القديم فُكّ به (وإلا تشوّه العنوان واسم الملف
/// العربي معًا في Latin-1 وسقطت المطابقة بهما)، وإلا Latin-1
/// كملاذ أخير يحفظ الأسماء الغربية المشكّلة ومسارات ASCII.
String decodeM3uBytes(List<int> bytes) {
  if (bytes.length >= 2 &&
      ((bytes[0] == 0xFF && bytes[1] == 0xFE) ||
          (bytes[0] == 0xFE && bytes[1] == 0xFF))) {
    return _decodeUtf16(bytes, littleEndian: bytes[0] == 0xFF, offset: 2);
  }
  final utf16NoBom = _detectUtf16NoBom(bytes);
  if (utf16NoBom != null) {
    return _decodeUtf16(bytes, littleEndian: utf16NoBom, offset: 0);
  }
  try {
    return utf8.decode(bytes);
  } catch (e) {
    final cp1256 = _looksLikeCp1256Arabic(bytes);
    ErrorLog.instance.record(
      cp1256
          ? 'music: playlist is not UTF-8, used windows-1256'
          : 'music: playlist is not UTF-8, used latin1',
      StackTrace.current,
      kind: 'music',
      where: 'music:m3u-utf8-fallback',
      errorType: '${e.runtimeType}',
    );
    return cp1256 ? _decodeCp1256(bytes) : latin1.decode(bytes);
  }
}

String _decodeUtf16(
  List<int> bytes, {
  required bool littleEndian,
  required int offset,
}) {
  final units = <int>[];
  for (var i = offset; i + 1 < bytes.length; i += 2) {
    units.add(
      littleEndian
          ? bytes[i] | (bytes[i + 1] << 8)
          : (bytes[i] << 8) | bytes[i + 1],
    );
  }
  return String.fromCharCodes(units);
}

/// كشف UTF-16 بلا BOM: تُقرأ البايتات وحداتٍ بالاتجاهين، ولا يُقبل
/// اتجاه إلا إن كانت ٩٠٪ على الأقل من وحداته حروفًا معقولة في قائمة
/// تشغيل (ASCII مطبوع/سطر جديد/عربي/لاتيني ممتد/ترقيم عام/بدائل
/// إيموجي) وفيه وحدة سطر جديد، وتفوّق على الاتجاه الآخر. بايتات
/// ترميز أحادي (UTF-8/CP1256/Latin-1) مقروءة وحداتٍ تقع أغلبها
/// خارج هذه النطاقات فلا تُسرق من مسارها.
bool? _detectUtf16NoBom(List<int> bytes) {
  final pairs = bytes.length ~/ 2;
  if (pairs < 4) return null;
  bool plausible(int unit) =>
      unit == 0x09 ||
      unit == 0x0A ||
      unit == 0x0D ||
      (unit >= 0x20 && unit <= 0x7E) ||
      (unit >= 0x00A0 && unit <= 0x024F) ||
      (unit >= 0x0600 && unit <= 0x06FF) ||
      (unit >= 0x2000 && unit <= 0x206F) ||
      (unit >= 0xD800 && unit <= 0xDFFF) ||
      (unit >= 0xFB50 && unit <= 0xFDFF) ||
      (unit >= 0xFE70 && unit <= 0xFEFF);
  int score(bool littleEndian) {
    var ok = 0;
    var hasNewline = false;
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      final unit = littleEndian
          ? bytes[i] | (bytes[i + 1] << 8)
          : (bytes[i] << 8) | bytes[i + 1];
      if (plausible(unit)) ok++;
      if (unit == 0x0A || unit == 0x0D) hasNewline = true;
    }
    return hasNewline ? ok : 0;
  }

  final le = score(true);
  final be = score(false);
  final threshold = (pairs * 9 + 9) ~/ 10; // ٩٠٪ مقربًا لأعلى
  if (le >= threshold && le > be) return true;
  if (be >= threshold && be > le) return false;
  return null;
}

/// هل البايتات عربي Windows-1256؟ العربي فيه كلمات متصلة من بايتات
/// عالية أغلبها حروف/حركات عربية، أما Latin-1 الغربي فحروف مشكّلة
/// معزولة وسط ASCII (ö وü وñ بايتاتها حركات عربية في CP1256 لكنها
/// لا تتصل كلمةً). فلا يُختار CP1256 إلا بسلسلة ٣ بايتات عالية
/// متصلة على الأقل ونصف البايتات العالية عربيًا على الأقل.
bool _looksLikeCp1256Arabic(List<int> bytes) {
  var high = 0;
  var arabic = 0;
  var run = 0;
  var longestRun = 0;
  for (final b in bytes) {
    if (b < 0x80) {
      run = 0;
      continue;
    }
    high++;
    run++;
    if (run > longestRun) longestRun = run;
    if (_isCp1256ArabicByte(b)) arabic++;
  }
  return arabic >= 3 && longestRun >= 3 && arabic * 2 >= high;
}

/// بايتات CP1256 التي تقابل حرفًا أو حركة أو ترقيمًا عربيًا.
bool _isCp1256ArabicByte(int b) =>
    (b >= 0xC1 && b <= 0xD6) || // ء..ض
    (b >= 0xD8 && b <= 0xDF) || // ط..ك وبينهما التطويل
    b == 0xE1 || // ل
    (b >= 0xE3 && b <= 0xE6) || // م ن ه و
    b == 0xEC || // ى
    b == 0xED || // ي
    (b >= 0xF0 && b <= 0xF3) || // ً ٌ ٍ َ
    b == 0xF5 || // ُ
    b == 0xF6 || // ِ
    b == 0xF8 || // ّ
    b == 0xFA || // ْ
    b == 0xA1 || // ،
    b == 0xBA || // ؛
    b == 0xBF || // ؟
    b == 0xC0 || // ہ
    b == 0xFF || // ے
    b == 0x81 || // پ
    b == 0x8A || // ٹ
    b == 0x8D || // چ
    b == 0x8E || // ژ
    b == 0x8F || // ڈ
    b == 0x90 || // گ
    b == 0x98 || // ک
    b == 0x9A || // ڑ
    b == 0x9F || // ں
    b == 0xAA; // ھ

String _decodeCp1256(List<int> bytes) =>
    String.fromCharCodes(bytes.map(_cp1256CodePoint));

/// نقطة ترميز بايت Windows-1256. الحروف العربية نطاقات متصلة في
/// الجدول، وما عداها (ترقيم ويندوز وحروف لاتينية محفوظة كـ é وü)
/// خريطة صريحة، فلا dependency جديد لفكّ ترميز واحد.
int _cp1256CodePoint(int b) {
  if (b < 0x80) return b;
  if (b >= 0xC1 && b <= 0xD6) return 0x0621 + (b - 0xC1); // ء..ض
  if (b >= 0xD8 && b <= 0xDB) return 0x0637 + (b - 0xD8); // ط..غ
  if (b == 0xDC) return 0x0640; // ـ
  if (b >= 0xDD && b <= 0xDF) return 0x0641 + (b - 0xDD); // ف..ك
  if (b == 0xE1) return 0x0644; // ل
  if (b >= 0xE3 && b <= 0xE6) return 0x0645 + (b - 0xE3); // م..و
  if (b == 0xEC) return 0x0649; // ى
  if (b == 0xED) return 0x064A; // ي
  if (b >= 0xF0 && b <= 0xF3) return 0x064B + (b - 0xF0); // ً..َ
  if (b == 0xF5) return 0x064F; // ُ
  if (b == 0xF6) return 0x0650; // ِ
  if (b == 0xF8) return 0x0651; // ّ
  if (b == 0xFA) return 0x0652; // ْ
  // نطاقات Latin-1 المحفوظة كما هي في CP1256.
  if (b >= 0xA0 && b <= 0xA9) return b == 0xA1 ? 0x060C : b; // ،
  if (b >= 0xAB && b <= 0xB9) return b == 0xBA ? 0x061B : b; // ؛ (BA خارج)
  return switch (b) {
    0x80 => 0x20AC, // €
    0x81 => 0x067E, // پ
    0x82 => 0x201A, // ‚
    0x83 => 0x0192, // ƒ
    0x84 => 0x201E, // „
    0x85 => 0x2026, // …
    0x86 => 0x2020, // †
    0x87 => 0x2021, // ‡
    0x88 => 0x02C6, // ˆ
    0x89 => 0x2030, // ‰
    0x8A => 0x0679, // ٹ
    0x8B => 0x2039, // ‹
    0x8C => 0x0152, // Œ
    0x8D => 0x0686, // چ
    0x8E => 0x0698, // ژ
    0x8F => 0x0688, // ڈ
    0x90 => 0x06AF, // گ
    0x91 => 0x2018, // ‘
    0x92 => 0x2019, // ’
    0x93 => 0x201C, // “
    0x94 => 0x201D, // ”
    0x95 => 0x2022, // •
    0x96 => 0x2013, // –
    0x97 => 0x2014, // —
    0x98 => 0x06A9, // ک
    0x99 => 0x2122, // ™
    0x9A => 0x0691, // ڑ
    0x9B => 0x203A, // ›
    0x9C => 0x0153, // œ
    0x9D => 0x200C, // ZWNJ
    0x9E => 0x200D, // ZWJ
    0x9F => 0x06BA, // ں
    0xAA => 0x06BE, // ھ
    0xBA => 0x061B, // ؛
    0xBB => 0x00BB, // »
    0xBC => 0x00BC, // ¼
    0xBD => 0x00BD, // ½
    0xBE => 0x00BE, // ¾
    0xBF => 0x061F, // ؟
    0xC0 => 0x06C1, // ہ
    0xD7 => 0x00D7, // ×
    0xE0 => 0x00E0, // à
    0xE2 => 0x00E2, // â
    0xE7 => 0x00E7, // ç
    0xE8 => 0x00E8, // è
    0xE9 => 0x00E9, // é
    0xEA => 0x00EA, // ê
    0xEB => 0x00EB, // ë
    0xEE => 0x00EE, // î
    0xEF => 0x00EF, // ï
    0xF4 => 0x00F4, // ô
    0xF7 => 0x00F7, // ÷
    0xF9 => 0x00F9, // ù
    0xFB => 0x00FB, // û
    0xFC => 0x00FC, // ü
    0xFD => 0x200E, // LRM
    0xFE => 0x200F, // RLM
    0xFF => 0x06D2, // ے
    _ => b,
  };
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

/// بناء محتوى M3U8 لقائمة: BOM ثم ‎#EXTM3U‎ ثم ‎#PLAYLIST‎ ثم لكل مقطع
/// — الـBOM مع لاحقة ‎.m3u8‎ يعلنان UTF-8 صراحةً فلا تتشوّه العناوين
/// العربية عند مشغّلات تقرأ ‎.m3u‎ بترميز محلي قديم.
/// ‎#EXTINF:<مدة أو -1>,<فنان - عنوان>‎ ومساره المطلق كما هو على
/// هذا الجهاز. [ids] ترتيب القائمة، و[library] مقاطع المكتبة
/// الحالية؛ معرّف غير موجود فيها يُعدّ متخطّى ولا يُخترع له مسار.
M3uExportResult buildM3uExport({
  required String playlistName,
  required List<String> ids,
  required List<M3uTrackRef> library,
}) {
  final byId = <String, M3uTrackRef>{for (final t in library) t.id: t};
  final buf = StringBuffer('\uFEFF#EXTM3U\n');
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
  // المسار المطلق حرفي كما كتبه مصدِّره (وتصديرنا مطلق دائمًا):
  // لا فكّ ترميز نسبي له، وإلا صدم ملفٌ اسمه الحرفي «100%20song»
  // ملفَ «100 song» وضاع في الالتباس. الفكّ للنسبي فقط، حيث
  // مصدِّرات أخرى ترمّز فعلًا؛ وإن فشل الفكّ أبقِ المسار كما هو.
  final isAbsolute = p.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(p);
  if (!isAbsolute && p.contains('%')) {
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
/// الأقل) — تنقذ مسارات جهاز آخر ومسارات نسبية. 3. اسم ملف فريد
/// لا تخالفه مدة EXTINF مخالفة صريحة (الاسم العام وحده — ‎01.mp3‎ —
/// قد يكون مقطعًا آخر تمامًا، والمدة المعروفة عند الطرفين شاهد).
/// 4. عند التباس المسار أو غيابه: العنوان والمدة معًا — عنوان فريد
/// لا تخالفه المدة، أو عنوان مكرر تحسمه مدة متوافقة مع واحد وحده
/// ومخالفة للباقين صراحة. المدة وحدها لا تطابق أبدًا بلا مرشح مسار
/// أو عنوان، والمجهولة عند أي طرف لا تحسم ولا تمنع.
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

  final byId = <String, M3uTrackRef>{for (final t in library) t.id: t};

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
        final candidate = candidates.single;
        // لاحقة مجلد+ملف مشتركة دليل مسار قائم وحده. أما اسم الملف
        // وحده فلا يكفي إن خالفته المدة صراحة ولم يؤكده العنوان:
        // يُترك المدخل لمطابقة العنوان أسفله أو يُبلَّغ غير مطابَق.
        final shared = _sharedSuffixLength(
          segs,
          librarySegments[candidate.id]!,
        );
        final titleAffirms =
            entry.title != null &&
            _titleCandidates(entry.title!, byTitle).contains(candidate.id);
        if (shared >= 2 ||
            titleAffirms ||
            _durationCompatible(entry, candidate) != false) {
          matchedId = candidate.id;
        }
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
          // التباس مسار: العنوان والمدة قد يحسمان داخل المرشحين فقط.
          final pool = (suffixHits ?? candidates).map((t) => t.id).toSet();
          matchedId = _decideAmong(
            entry,
            pool,
            byTitle,
            byId,
            durationMayDecideAlone: true,
          );
          isAmbiguous = matchedId == null;
        }
      }
    }

    // لا مرشح مسار حسم: العنوان والمدة معًا آخر ملاذ. عنوان فريد
    // تخالفه المدة صراحة غير مطابَق لا ملتبس، وعنوان مكرر لا تحسمه
    // المدة ملتبس.
    if (matchedId == null && !isAmbiguous && !_isRemoteLocation(loc)) {
      final titleIds = entry.title == null
          ? const <String>{}
          : _titleCandidates(entry.title!, byTitle);
      if (titleIds.isNotEmpty) {
        matchedId = _decideAmong(
          entry,
          titleIds,
          byTitle,
          byId,
          durationMayDecideAlone: false,
        );
        isAmbiguous = matchedId == null && titleIds.length > 1;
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

/// توافق مدة EXTINF مع مدة مقطع المكتبة: true متوافقة بهامش تقريب
/// (ثانيتان أو ٢٪ أيهما أكبر بسقف ١٠ ثوانٍ)، false مخالفة صريحة،
/// null مجهولة عند أي طرف فلا تحسم ولا تمنع.
bool? _durationCompatible(M3uEntry entry, M3uTrackRef track) {
  final seconds = entry.durationSeconds;
  if (seconds == null || seconds <= 0 || track.durationSeconds <= 0) {
    return null;
  }
  var tolerance = (seconds * 0.02).ceil();
  if (tolerance < 2) tolerance = 2;
  if (tolerance > 10) tolerance = 10;
  return (seconds - track.durationSeconds).abs() <= tolerance;
}

int _sharedSuffixLength(List<String> a, List<String> b) {
  var shared = 0;
  while (shared < a.length &&
      shared < b.length &&
      a[a.length - 1 - shared].toLowerCase() ==
          b[b.length - 1 - shared].toLowerCase()) {
    shared++;
  }
  return shared;
}

/// المدة تحسم وحدها بين مرشحين قائمين بدليل آخر (مسار ملتبس أو
/// عنوان مكرر): متوافقة مع واحد وحده ومخالفة صراحة لكل الباقين.
/// مجهولة عند باقٍ تعني أنه قد يكون هو فلا حسم.
String? _durationDecides(
  M3uEntry entry,
  Set<String> pool,
  Map<String, M3uTrackRef> byId,
) {
  String? compatible;
  for (final id in pool) {
    final verdict = _durationCompatible(entry, byId[id]!);
    if (verdict == true) {
      if (compatible != null) return null;
      compatible = id;
    } else if (verdict == null) {
      return null;
    }
  }
  return compatible;
}

/// حسم داخل مجموعة مرشحين بالعنوان والمدة: عنوان فريد داخلها لا
/// تخالفه المدة، فإن تكرر العنوان حسمته المدة، فإن غاب العنوان
/// حسمت المدة وحدها بين مرشحي مسار فقط لا بين مكتبة كاملة.
String? _decideAmong(
  M3uEntry entry,
  Set<String> pool,
  Map<String, Set<String>> byTitle,
  Map<String, M3uTrackRef> byId, {
  required bool durationMayDecideAlone,
}) {
  final titleIdsAll = entry.title == null || entry.title!.trim().isEmpty
      ? const <String>{}
      : _titleCandidates(entry.title!, byTitle);
  final titleIds = titleIdsAll.intersection(pool);
  // عنوان يشير صراحة لمقطع خارج المرشحين تعارض لا تحسمه المدة وحدها.
  if (titleIds.isEmpty && titleIdsAll.isNotEmpty) return null;
  if (titleIds.length == 1) {
    final id = titleIds.single;
    return _durationCompatible(entry, byId[id]!) == false ? null : id;
  }
  if (titleIds.length > 1) return _durationDecides(entry, titleIds, byId);
  return durationMayDecideAlone ? _durationDecides(entry, pool, byId) : null;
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
/// بسقف طول، وبلاحقة ‎.m3u8‎ دائمًا (المحتوى UTF-8 بـBOM).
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
  return '$base.m3u8';
}
