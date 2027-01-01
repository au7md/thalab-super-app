// بحث المصحف بالكلمة أو الآية (إصلاحات ٢ — المرحلة الثانية).
//
// يعيد استخدام نص الآيات المحفوظ أصلًا في التطبيق لخدمة بطاقة
// الآية والنسخ والمشاركة (حزمة quran)، فلا بيانات جديدة ولا
// مصحف نصي للقراءة: النتيجة تفتح صفحة القراءة المصوّرة مع
// بطاقة الآية. الفهرس المطبّع يُبنى كسولًا عند أول فتح للبحث
// فقط ويبقى في الذاكرة؛ البحث محلي بالكامل بلا شبكة ولا
// صلاحيات جديدة. التظليل على مقتطف النتيجة النصي فقط، لا على
// صورة الصفحة (لا إحداثيات آيات موثقة لطبعة الصور — لا تخمين).

import 'package:quran/page_data.dart' as quran_pages;
import 'package:quran/quran_text.dart' as quran_text;

/// تطبيع عربي لبحث الآيات: يحذف التشكيل وعلامات الضبط القرآنية
/// والتطويل والألف الخنجرية والهمزة المنفردة، ويوحّد الهمزات
/// والألفات (إ/أ/آ/ٱ ← ا، ؤ ← و، ئ ← ي) والتاء المربوطة
/// (ة ← ه) والألف المقصورة (ى ← ي)، حتى يجد «رحمه» آية
/// «رحمة» و«هدي» آية «هدى» و«الرحمن» آية «ٱلرَّحۡمَٰنِ».
String normalizeQuranSearchText(String input) {
  final buffer = StringBuffer();
  var lastWasSpace = true;
  for (final rune in input.runes) {
    final mapped = _mapRune(rune);
    if (mapped == null) continue;
    if (mapped == 0x20) {
      if (lastWasSpace) continue;
      lastWasSpace = true;
    } else {
      lastWasSpace = false;
    }
    buffer.writeCharCode(mapped);
  }
  return buffer.toString().trim().toLowerCase();
}

/// يرجع الحرف المطبّع، أو null لحرف يُحذف (تشكيل/ضبط/تطويل).
int? _mapRune(int rune) {
  // التشكيل وعلامات الضبط: ً-ٟ، الألف الخنجرية ٰ، التطويل ـ،
  // الهمزة العالية ٴ، وعلامات الوقف القرآنية ۖ-ۭ.
  if ((rune >= 0x064B && rune <= 0x065F) ||
      rune == 0x0670 ||
      rune == 0x0640 ||
      rune == 0x0674 ||
      (rune >= 0x06D6 && rune <= 0x06ED)) {
    return null;
  }
  return switch (rune) {
    0x0009 ||
    0x000A ||
    0x000D ||
    0x00A0 ||
    0x060C ||
    0x061B ||
    0x061F ||
    0x00AB ||
    0x00BB ||
    0x2013 ||
    0x2014 ||
    0x2026 ||
    >= 0x0021 && <= 0x002F ||
    >= 0x003A && <= 0x0040 ||
    >= 0x005B && <= 0x0060 ||
    >= 0x007B && <= 0x007E => 0x20, // فواصل البحث كالمسافات
    0x0625 || 0x0623 || 0x0622 || 0x0671 => 0x0627, // إ أ آ ٱ ← ا
    0x0624 => 0x0648, // ؤ ← و
    0x0626 => 0x064A, // ئ ← ي
    0x0629 => 0x0647, // ة ← ه
    0x0649 => 0x064A, // ى ← ي
    0x0621 => null, // ء منفردة تُحذف («القرءان» = «القرآن»)
    _ => rune,
  };
}

/// خريطة مواضع: لكل حرف في النص المطبّع موضعه في النص الأصلي،
/// حتى يُظلَّل موضع المطابقة على المقتطف الأصلي بتشكيله.
/// تُحسب عند الحاجة لآية معروضة فقط، لا لكل الفهرس.
List<int> _normalizedIndexMap(String original) {
  final map = <int>[];
  var lastWasSpace = true;
  var index = 0;
  for (final rune in original.runes) {
    final width = rune > 0xFFFF ? 2 : 1;
    final mapped = _mapRune(rune);
    if (mapped != null) {
      if (mapped == 0x20) {
        if (!lastWasSpace) {
          map.add(index);
          lastWasSpace = true;
        }
      } else {
        map.add(index);
        lastWasSpace = false;
      }
    }
    index += width;
  }
  // التطبيع يقصّ المسافات الطرفية؛ الخريطة تحاذيه بحذف مسافة
  // أخيرة محتملة حتى تتطابق الأطوال.
  final normalizedLength = normalizeQuranSearchText(original).length;
  while (map.length > normalizedLength) {
    map.removeLast();
  }
  return map;
}

/// نتيجة بحث آية واحدة: مرجعها وصفحتها المصوّرة ومقتطفها
/// ومواضع التظليل داخل المقتطف (بإحداثيات المقتطف نفسه).
class QuranVerseHit {
  final int surah;
  final int verse;
  final int page;
  final String verseText;
  final String snippet;
  final List<(int, int)> snippetHighlights;

  /// ٠ عبارة/كلمة تامة، ١ كل الكلمات تامة الجوهر، ٢ مطابقة
  /// جزئية قوية (الكلمة داخل النص)، ٣ تتابع حروف ضعيف
  /// (اختلاف الرسم العثماني) — الأخير لا يزاحم ما قبله أبدًا.
  final int rank;

  const QuranVerseHit({
    required this.surah,
    required this.verse,
    required this.page,
    required this.verseText,
    required this.snippet,
    required this.snippetHighlights,
    required this.rank,
  });
}

class _VerseEntry {
  final int surah;
  final int verse;
  final int page;
  final String text;
  final String normalized;

  const _VerseEntry(
    this.surah,
    this.verse,
    this.page,
    this.text,
    this.normalized,
  );
}

/// فهرس بحث الآيات دون اتصال. يُبنى مرة واحدة كسولًا عند أول
/// استخدام ([ensureLoaded]) من نص الآيات الموجود أصلًا؛ لا
/// يُحمَّل عند إقلاع التطبيق ولا يمس أي خدمة أخرى.
///
/// بنيته: نص مطبّع لكل آية + فهرس معكوس من جوهر الكلمة إلى
/// مواضعها، فالبحث فوري دون مسح كلمات كل آية عند كل حرف.
class QuranSearchIndex {
  QuranSearchIndex._(this._entries, this._corePostings, this.buildMillis);

  final List<_VerseEntry> _entries;

  /// جوهر كلمة ← مواضعه (رقم الآية في الفهرس، بدايته وطوله في
  /// النص المطبّع).
  final Map<String, List<(int, int, int)>> _corePostings;

  /// حجم النص المطبّع في الذاكرة (UTF-8) — قياس فعلي للفهرس،
  /// يُحسب عند الطلب فقط حتى لا يبطئ بناء الفهرس.
  late final int normalizedBytes = _entries.fold(
    0,
    (sum, entry) =>
        sum +
        entry.normalized.runes.fold(
          0,
          (bytes, rune) => bytes + (rune < 0x80 ? 1 : (rune < 0x800 ? 2 : 3)),
        ),
  );

  /// زمن بناء الفهرس أول مرة بالمللي ثانية — قياس فعلي.
  final int buildMillis;

  int get verseCount => _entries.length;

  static QuranSearchIndex? _cached;

  /// هل بُني الفهرس فعلًا؟ للاختبار وإثبات الكسل.
  static bool get isLoaded => _cached != null;

  static QuranSearchIndex ensureLoaded() => _cached ??= _build();

  static QuranSearchIndex _build() {
    final watch = Stopwatch()..start();
    // رقم الصفحة المصوّرة لكل آية من بيانات الصفحات الموجودة.
    final pageOf = <int, int>{};
    for (var p = 0; p < quran_pages.pageData.length; p++) {
      for (final segment in quran_pages.pageData[p] as List) {
        final surah = segment['surah'] as int;
        final start = segment['start'] as int;
        final end = segment['end'] as int;
        for (var v = start; v <= end; v++) {
          pageOf[surah * 1000 + v] = p + 1;
        }
      }
    }
    final entries = <_VerseEntry>[];
    final postings = <String, List<(int, int, int)>>{};
    for (final raw in quran_text.quranText) {
      final surah = raw['surah_number'] as int;
      final verse = raw['verse_number'] as int;
      final text = raw['content'] as String;
      final normalized = normalizeQuranSearchText(text);
      final entryIndex = entries.length;
      entries.add(
        _VerseEntry(
          surah,
          verse,
          pageOf[surah * 1000 + verse] ?? 1,
          text,
          normalized,
        ),
      );
      var offset = 0;
      for (final word in normalized.split(' ')) {
        final (core, coreOffset) = _wordCore(word);
        if (core.isNotEmpty) {
          postings.putIfAbsent(core, () => []).add((
            entryIndex,
            offset + coreOffset,
            core.length,
          ));
        }
        offset += word.length + 1;
      }
    }
    watch.stop();
    return QuranSearchIndex._(entries, postings, watch.elapsedMilliseconds);
  }

  /// بحث فوري محلي: عبارة تامة أولًا، ثم كلمات تامة الجوهر، ثم
  /// مطابقة جزئية قوية، ثم تتابع حروف ضعيف — وداخل كل مجموعة
  /// بترتيب المصحف. بلا [cap] ترجع النتائج كاملة؛ وبـ[cap]
  /// و[offset] تُتصفح النتائج كلها على دفعات دون قطع صامت:
  /// مجموع الدفعات يساوي [total] دائمًا.
  ({List<QuranVerseHit> hits, int total}) search(
    String query, {
    int? cap,
    int offset = 0,
  }) {
    final normalizedQuery = normalizeQuranSearchText(query);
    if (normalizedQuery.isEmpty) return (hits: const [], total: 0);
    final tokens = normalizedQuery.split(' ');

    // عبارة تامة (أو كلمة تامة الحدود) = الرتبة صفر.
    final phraseRanges = <int, (int, int)>{};
    for (var i = 0; i < _entries.length; i++) {
      final text = _entries[i].normalized;
      final at = text.indexOf(normalizedQuery);
      if (at >= 0 &&
          (tokens.length > 1 ||
              _isWordBoundary(text, at, normalizedQuery.length))) {
        phraseRanges[i] = (at, at + normalizedQuery.length);
      }
    }

    // مرشحو كل كلمة: آية ← (موضع التظليل، هل المطابقة تامة؟)
    final perToken = [for (final token in tokens) _tokenCandidates(token)];

    final scored = <(int, int, List<(int, int)>)>[];
    final candidateEntries = <int>{
      ...phraseRanges.keys,
      if (perToken.isNotEmpty) ...perToken.first.keys,
    };
    for (final i in candidateEntries) {
      if (phraseRanges.containsKey(i)) {
        scored.add((0, i, [phraseRanges[i]!]));
        continue;
      }
      var weakest = 0;
      final ranges = <(int, int)>[];
      var matched = true;
      for (final candidates in perToken) {
        final hit = candidates[i];
        if (hit == null) {
          matched = false;
          break;
        }
        if (hit.$2 > weakest) weakest = hit.$2;
        ranges.add(hit.$1);
      }
      // رتبة النتيجة بأضعف كلماتها: كلمة واحدة بتتابع ضعيف
      // تنزل بالنتيجة كلها تحت المطابقات القوية، فلا تدفن
      // آية مقصودة كـ«لا ينهاكم» (٦٠:٨، رسمها «ينهٰكم»)
      // تحت عشرات المطابقات الضعيفة الأسبق في المصحف.
      if (matched) scored.add((weakest + 1, i, ranges));
    }
    scored.sort((a, b) {
      final byRank = a.$1.compareTo(b.$1);
      return byRank != 0 ? byRank : a.$2.compareTo(b.$2);
    });
    final page = cap == null
        ? scored.skip(offset)
        : scored.skip(offset).take(cap);
    return (
      hits: [for (final s in page) _hit(_entries[s.$2], s.$1, s.$3)],
      total: scored.length,
    );
  }

  /// آيات تطابق كلمة واحدة: جوهر تام (رتبة الكلمة التامة)، أو
  /// جزئيًا داخل كلمة/بتتابع حروف الجوهر («صبر» تجد «الصابرين»
  /// و«بالصبر» و«الصٰبرين» بالرسم العثماني). الكلمات القصيرة
  /// (أقل من ٣ حروف مثل «مع») لا تطابق إلا تامة، حتى لا تغرق
  /// النتائج بمطابقات داخل كلمات أخرى.
  /// قوة مطابقة الكلمة: ٠ جوهر تام، ١ جزئية داخل النص،
  /// ٢ تتابع حروف الجوهر (رسم عثماني مختلف).
  Map<int, ((int, int), int)> _tokenCandidates(String token) {
    final result = <int, ((int, int), int)>{};
    final (core, _) = _wordCore(token);
    // جوهر تام من الفهرس المعكوس.
    for (final (entry, start, length)
        in _corePostings[core] ?? const <(int, int, int)>[]) {
      result.putIfAbsent(entry, () => ((start, start + length), 0));
    }
    if (core.length < 3) return result;
    // جزئي داخل النص بأي صيغة من صيغ الكلمة.
    final variants = _tokenVariants(token);
    for (var i = 0; i < _entries.length; i++) {
      if (result.containsKey(i)) continue;
      final range = _substringRange(_entries[i].normalized, variants);
      if (range != null) result[i] = (range, 1);
    }
    // تتابع حروف الجوهر داخل جوهر كلمة أو العكس بفارق حرفين
    // على الأكثر (اختلاف الرسم العثماني: «الصابرين» بحثًا
    // و«الصبرين» نصًّا بعد حذف الألف الخنجرية).
    for (final posting in _corePostings.entries) {
      final wordCore = posting.key;
      if (wordCore.length < 3 || wordCore == core) continue;
      // جوهر النص أقصر من جوهر البحث بحرفين على الأكثر وهو
      // تتابع داخله = نفس الكلمة برسم عثماني («ينهٰكم» نصًّا
      // و«ينهاكم» بحثًا): مطابقة قوية. أما جوهر البحث تتابع
      // داخل كلمة أطول فمطابقة ضعيفة لا تزاحم القوية.
      var commonPrefix = 0;
      while (commonPrefix < core.length &&
          commonPrefix < wordCore.length &&
          core[commonPrefix] == wordCore[commonPrefix]) {
        commonPrefix++;
      }
      // اختلاف رسم عثماني: بادئة مشتركة طويلة وذيل قصير
      // مختلف («ينها» بحثًا و«ينهي» نصًّا من «ينهٰكم»).
      final uthmaniSpelling =
          (commonPrefix >= 3 &&
              core.length - commonPrefix <= 2 &&
              wordCore.length - commonPrefix <= 2) ||
          // حذف ألف داخلية واحدة بالرسم العثماني
          // («صابر» بحثًا و«صبر» نصًّا من «الصٰبرين»).
          ((core.length - wordCore.length).abs() == 1 &&
              core[0] == wordCore[0] &&
              (_isSubsequence(wordCore, core) ||
                  _isSubsequence(core, wordCore)));
      if (!uthmaniSpelling && !_isSubsequence(core, wordCore)) {
        continue;
      }
      final strength = uthmaniSpelling ? 1 : 2;
      for (final (entry, start, length) in posting.value) {
        final existing = result[entry];
        if (existing == null || existing.$2 > strength) {
          result[entry] = ((start, start + length), strength);
        }
      }
    }
    return result;
  }

  bool _isWordBoundary(String text, int start, int length) {
    final beforeOk = start == 0 || text[start - 1] == ' ';
    final end = start + length;
    final afterOk = end >= text.length || text[end] == ' ';
    return beforeOk && afterOk;
  }

  /// صيغ الكلمة للمطابقة: كما هي، ودون «ال» التعريف إن وجدت.
  List<String> _tokenVariants(String token) => [
    token,
    if (token.startsWith('ال') && token.length > 3) token.substring(2),
  ];

  (int, int)? _substringRange(String text, List<String> variants) {
    (int, int)? best;
    for (final variant in variants) {
      final at = text.indexOf(variant);
      if (at >= 0 && (best == null || at < best.$1)) {
        best = (at, at + variant.length);
      }
    }
    return best;
  }

  static const _prefixes = ['وال', 'فال', 'بال', 'كال', 'لل', 'ال'];
  static const _suffixes = [
    'ين',
    'ون',
    'ات',
    'ان',
    'ها',
    'هم',
    'هن',
    'كم',
    'نا',
  ];

  /// جوهر الكلمة بعد نزع سابقة/لاحقة شائعة واحدة، وموضع الجوهر
  /// داخلها. لا يُنزع ما يترك أقل من ثلاثة حروف، فلا يصير
  /// «الله» جوهره «له» ولا «الذي» جوهره «ذي».
  static (String, int) _wordCore(String word) {
    var core = word;
    var offset = 0;
    for (final prefix in _prefixes) {
      if (core.startsWith(prefix) && core.length - prefix.length >= 3) {
        core = core.substring(prefix.length);
        offset += prefix.length;
        break;
      }
    }
    for (final suffix in _suffixes) {
      if (core.endsWith(suffix) && core.length - suffix.length >= 3) {
        core = core.substring(0, core.length - suffix.length);
        break;
      }
    }
    return (core, offset);
  }

  /// هل حروف [needle] تتابع مرتب داخل [haystack]؟
  bool _isSubsequence(String needle, String haystack) {
    var i = 0;
    for (var j = 0; j < haystack.length && i < needle.length; j++) {
      if (haystack[j] == needle[i]) i++;
    }
    return i == needle.length;
  }

  QuranVerseHit _hit(
    _VerseEntry entry,
    int rank,
    List<(int, int)> normalizedRanges,
  ) {
    final map = _normalizedIndexMap(entry.text);
    final originalRanges = <(int, int)>[
      for (final (start, end) in normalizedRanges)
        if (start < map.length)
          (
            map[start],
            end - 1 < map.length
                ? _originalEnd(entry.text, map[end - 1])
                : entry.text.length,
          ),
    ];
    // مقتطف حول أول مطابقة للآيات الطويلة، والآية كاملة إن قصيرة.
    var snippetStart = 0;
    var snippetEnd = entry.text.length;
    const window = 90;
    if (entry.text.length > window * 2 && originalRanges.isNotEmpty) {
      final first = originalRanges.first;
      snippetStart = (first.$1 - window).clamp(0, entry.text.length);
      snippetEnd = (first.$2 + window).clamp(0, entry.text.length);
      // لا نقطع كلمة في المنتصف عند حدّي المقتطف قدر الإمكان.
      if (snippetStart > 0) {
        final space = entry.text.indexOf(' ', snippetStart);
        if (space >= 0 && space < first.$1) snippetStart = space + 1;
      }
      if (snippetEnd < entry.text.length) {
        final space = entry.text.lastIndexOf(' ', snippetEnd);
        if (space > first.$2) snippetEnd = space;
      }
    }
    final prefix = snippetStart > 0 ? '… ' : '';
    final suffix = snippetEnd < entry.text.length ? ' …' : '';
    final snippet =
        '$prefix${entry.text.substring(snippetStart, snippetEnd)}$suffix';
    final shift = prefix.length - snippetStart;
    return QuranVerseHit(
      surah: entry.surah,
      verse: entry.verse,
      page: entry.page,
      verseText: entry.text,
      snippet: snippet,
      snippetHighlights: [
        for (final (start, end) in originalRanges)
          if (end > snippetStart && start < snippetEnd)
            (
              (start + shift).clamp(prefix.length, snippet.length),
              (end + shift).clamp(prefix.length, snippet.length),
            ),
      ],
      rank: rank,
    );
  }

  /// نهاية الحرف الأصلي عند [index] شاملة علامات تشكيله التابعة،
  /// حتى يدخل التشكيل داخل التظليل لا خارجه.
  int _originalEnd(String text, int index) {
    var end = index + 1;
    while (end < text.length && _mapRune(text.codeUnitAt(end)) == null) {
      end++;
    }
    return end;
  }
}
