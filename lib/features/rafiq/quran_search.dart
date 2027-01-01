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
String normalizeQuranSearchText(String input) =>
    _normalize(input, expandDaggerAlif: false);

/// الصيغة الموسّعة: الألف الخنجرية (ٰ) تُكتب ألفًا صريحة بدل
/// حذفها، فتصير «يَنْهَىٰكُم» هي «ينهاكم» (الألف المقصورة
/// والخنجرية معًا ألف واحدة) و«الصٰبرين» هي «الصابرين» كما
/// يكتبها الباحث. الصيغتان معًا لازمتان: «الرحمن» و«على»
/// تطابقان الأساسية و«ينهاكم» تطابق الموسّعة، فالبحث يقارن
/// الاستعلام بالصيغتين ولا يخمّن بتتابع حروف.
String _normalize(String input, {required bool expandDaggerAlif}) {
  final buffer = StringBuffer();
  var lastWasSpace = true;
  for (final mapped in _mappedRunes(
    input,
    expandDaggerAlif: expandDaggerAlif,
  )) {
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
int? _mapRune(int rune, {bool expandDaggerAlif = false}) {
  // الألف الخنجرية ٰ: حذف في الأساسية، ألف صريحة في الموسّعة.
  if (rune == 0x0670) return expandDaggerAlif ? 0x0627 : null;
  // التشكيل وعلامات الضبط: ً-ٟ، التطويل ـ،
  // الهمزة العالية ٴ، وعلامات الوقف القرآنية ۖ-ۭ.
  if ((rune >= 0x064B && rune <= 0x065F) ||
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

/// الحرف المطبّع لكل حرف في [input] بالترتيب نفسه (null
/// للمحذوف). في الموسّعة: «ىٰ» ألف واحدة لا «يا»، فتُبتلع
/// الخنجرية بعد المقصورة («يَنْهَىٰكُم» ← «ينهاكم» لا
/// «ينهياكم»)، وباقي الخنجرية ألف صريحة.
List<int?> _mappedRunes(String input, {required bool expandDaggerAlif}) {
  final runes = input.runes.toList();
  return [
    for (var i = 0; i < runes.length; i++)
      if (expandDaggerAlif &&
          runes[i] == 0x0649 &&
          i + 1 < runes.length &&
          runes[i + 1] == 0x0670)
        0x0627
      else if (expandDaggerAlif &&
          runes[i] == 0x0670 &&
          i > 0 &&
          runes[i - 1] == 0x0649)
        null
      else
        _mapRune(runes[i], expandDaggerAlif: expandDaggerAlif),
  ];
}

/// خريطة مواضع: لكل حرف في النص المطبّع موضعه في النص الأصلي،
/// حتى يُظلَّل موضع المطابقة على المقتطف الأصلي بتشكيله.
/// تُحسب عند الحاجة لآية معروضة فقط، لا لكل الفهرس.
List<int> _normalizedIndexMap(
  String original, {
  bool expandDaggerAlif = false,
}) {
  final map = <int>[];
  var lastWasSpace = true;
  var index = 0;
  final runes = original.runes.toList();
  final mappedRunes = _mappedRunes(
    original,
    expandDaggerAlif: expandDaggerAlif,
  );
  for (var i = 0; i < runes.length; i++) {
    final rune = runes[i];
    final width = rune > 0xFFFF ? 2 : 1;
    final mapped = mappedRunes[i];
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
  final normalizedLength = _normalize(
    original,
    expandDaggerAlif: expandDaggerAlif,
  ).length;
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

  /// ٠ عبارة تامة مرتبطة (بأيٍّ من صيغتي الرسم)، ١ كل كلمات
  /// الاستعلام كلمات تامة في الآية، ٢ كل الكلمات بجوهرها أو
  /// برسم عثماني مكافئ أو ببداية كلمة، ٣ مطابقة جزئية داخل
  /// كلمة — والأخيرة لبحث الكلمة الواحدة فقط: عبارة متعددة
  /// الكلمات لا ترجع آية بكلمة واحدة منها أبدًا.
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

  /// النص نفسه بالألف الخنجرية مكتوبة ألفًا صريحة.
  final String expanded;

  /// كلمات الآية متناظرة: (الأساسية، الموسّعة، بداية الأساسية
  /// في النص المطبّع) — لمطابقة عبارة كلماتها متجاورة ولو
  /// اختلفت صيغة رسم كل كلمة («ذلك الكتاب»: الأولى بأساسيتها
  /// والثانية بموسّعتها).
  final List<(String, String, int)> words;

  const _VerseEntry(
    this.surah,
    this.verse,
    this.page,
    this.text,
    this.normalized,
    this.expanded,
    this.words,
  );
}

/// مدى مطابقة في نص مطبّع: (البداية، النهاية، هل هو في الصيغة
/// الموسّعة؟) — الصيغة لازمة لردّ التظليل للنص المشكّل.
typedef _MatchRange = (int, int, bool);

/// فهرس بحث الآيات دون اتصال. يُبنى مرة واحدة كسولًا عند أول
/// استخدام ([ensureLoaded]) من نص الآيات الموجود أصلًا؛ لا
/// يُحمَّل عند إقلاع التطبيق ولا يمس أي خدمة أخرى.
///
/// بنيته: نص مطبّع لكل آية بصيغتيه (الأساسية والموسّعة) +
/// فهرسان معكوسان من الكلمة التامة ومن جوهرها إلى مواضعهما،
/// فالبحث فوري دون مسح كلمات كل آية عند كل حرف.
class QuranSearchIndex {
  QuranSearchIndex._(
    this._entries,
    this._wordPostings,
    this._corePostings,
    this.buildMillis,
  );

  final List<_VerseEntry> _entries;

  /// كلمة تامة أو جوهرها ← مواضعها (رقم الآية في الفهرس،
  /// البداية والطول في النص المطبّع، وهل الموضع في الصيغة
  /// الموسّعة؟).
  final Map<String, List<(int, int, int, bool)>> _wordPostings;
  final Map<String, List<(int, int, int, bool)>> _corePostings;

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
    final wordPostings = <String, List<(int, int, int, bool)>>{};
    final corePostings = <String, List<(int, int, int, bool)>>{};
    for (final raw in quran_text.quranText) {
      final surah = raw['surah_number'] as int;
      final verse = raw['verse_number'] as int;
      final text = raw['content'] as String;
      final normalized = normalizeQuranSearchText(text);
      final expanded = _normalize(text, expandDaggerAlif: true);
      final entryIndex = entries.length;
      // كلمات الصيغتين متناظرة موضعًا بموضع (الفرق داخل الكلمة
      // فقط)، فتُفهرس الموسّعة حيث تختلف عن الأساسية فقط.
      final baseWords = normalized.split(' ');
      final expandedWords = expanded.split(' ');
      final words = <(String, String, int)>[];
      var wordOffset = 0;
      for (var w = 0; w < baseWords.length; w++) {
        words.add((
          baseWords[w],
          w < expandedWords.length ? expandedWords[w] : baseWords[w],
          wordOffset,
        ));
        wordOffset += baseWords[w].length + 1;
      }
      entries.add(
        _VerseEntry(
          surah,
          verse,
          pageOf[surah * 1000 + verse] ?? 1,
          text,
          normalized,
          expanded,
          words,
        ),
      );
      var baseOffset = 0;
      var expandedOffset = 0;
      for (var w = 0; w < baseWords.length; w++) {
        final forms = <(String, int, bool)>[
          (baseWords[w], baseOffset, false),
          if (w < expandedWords.length && expandedWords[w] != baseWords[w])
            (expandedWords[w], expandedOffset, true),
        ];
        for (final (word, offset, isExpanded) in forms) {
          if (word.isEmpty) continue;
          wordPostings.putIfAbsent(word, () => []).add((
            entryIndex,
            offset,
            word.length,
            isExpanded,
          ));
          final (core, coreOffset) = _wordCore(word);
          if (core.isNotEmpty) {
            corePostings.putIfAbsent(core, () => []).add((
              entryIndex,
              offset + coreOffset,
              core.length,
              isExpanded,
            ));
          }
        }
        baseOffset += baseWords[w].length + 1;
        if (w < expandedWords.length) {
          expandedOffset += expandedWords[w].length + 1;
        }
      }
    }
    watch.stop();
    return QuranSearchIndex._(
      entries,
      wordPostings,
      corePostings,
      watch.elapsedMilliseconds,
    );
  }

  /// بحث فوري محلي بترتيب صارم:
  /// ٠ العبارة التامة مرتبطة كما هي (بصيغة الرسم الأساسية أو
  /// الموسّعة، فـ«لا ينهاكم» تجد «لَا يَنْهٰكُمُ» في ٦٠:٨ أولًا)،
  /// ثم ١ آيات فيها كل كلمات الاستعلام كلمات تامة، ثم ٢ كل
  /// الكلمات بجوهرها/رسمها العثماني المكافئ/بداية كلمة، ثم ٣
  /// مطابقة جزئية داخل كلمة لبحث الكلمة الواحدة فقط.
  /// عبارة متعددة الكلمات لا ترجع أبدًا آية فيها كلمة واحدة
  /// منها دون الباقي. داخل كل رتبة بترتيب المصحف. بلا [cap]
  /// ترجع النتائج كاملة؛ وبـ[cap] و[offset] تُتصفح كلها على
  /// دفعات دون قطع صامت: مجموع الدفعات يساوي [total] دائمًا.
  ({List<QuranVerseHit> hits, int total}) search(
    String query, {
    int? cap,
    int offset = 0,
  }) {
    final normalizedQuery = normalizeQuranSearchText(query);
    if (normalizedQuery.isEmpty) return (hits: const [], total: 0);
    final expandedQuery = _normalize(query, expandDaggerAlif: true);
    final tokens = normalizedQuery.split(' ');
    final expandedTokens = expandedQuery.split(' ');
    final multiToken = tokens.length > 1;

    // عبارة تامة مرتبطة = الرتبة صفر: تتابعها في أي صيغة رسم،
    // أو كلماتها متجاورة كلٌّ بصيغتها («ذلك الكتاب لا ريب
    // فيه» و«الحياة الدنيا» برسم «الحيوة»).
    final phraseRanges = <int, _MatchRange>{};
    for (var i = 0; i < _entries.length; i++) {
      final entry = _entries[i];
      final range =
          _phraseRange(entry.normalized, normalizedQuery, multiToken, false) ??
          _phraseRange(entry.expanded, expandedQuery, multiToken, true) ??
          (multiToken
              ? _adjacentPhraseRange(entry, tokens, expandedTokens)
              : null);
      if (range != null) phraseRanges[i] = range;
    }

    // مرشحو كل كلمة على حدة؛ النتيجة لغير العبارة التامة
    // تشترط حضور كل كلمة في الآية نفسها.
    final perToken = [
      for (var t = 0; t < tokens.length; t++)
        _tokenCandidates(
          tokens[t],
          t < expandedTokens.length ? expandedTokens[t] : tokens[t],
          multiToken: multiToken,
        ),
    ];

    final scored = <(int, int, List<_MatchRange>)>[];
    // البدء من أضيق مجموعة مرشحين: تقاطع الكل لا اتحادهم.
    var narrowest = perToken.first;
    for (final candidates in perToken) {
      if (candidates.length < narrowest.length) narrowest = candidates;
    }
    final candidateEntries = <int>{...phraseRanges.keys, ...narrowest.keys};
    for (final i in candidateEntries) {
      final phrase = phraseRanges[i];
      if (phrase != null) {
        scored.add((0, i, [phrase]));
        continue;
      }
      var weakest = 0;
      final ranges = <_MatchRange>[];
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
      // رتبة النتيجة بأضعف كلماتها، فلا تزاحم آيةٌ كلماتها
      // بجوهرها فقط آيةً عبارتها تامة أو كلماتها تامة.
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

  /// موضع العبارة مرتبطة في [text]، أو null. لكلمة واحدة
  /// يُشترط حدّا كلمة (فلا تُعدّ «نور» داخل «منور» عبارة
  /// تامة) مع فحص كل المواضع لا أولها فقط؛ ولعبارة متعددة
  /// يكفي تتابعها كما هو ولو التصقت واو/فاء بأولها.
  _MatchRange? _phraseRange(
    String text,
    String phrase,
    bool multiToken,
    bool isExpanded,
  ) {
    var at = text.indexOf(phrase);
    while (at >= 0) {
      if (multiToken || _isWordBoundary(text, at, phrase.length)) {
        return (at, at + phrase.length, isExpanded);
      }
      at = text.indexOf(phrase, at + 1);
    }
    return null;
  }

  /// عبارة كلماتها متجاورة في الآية بالترتيب نفسه، كل كلمة
  /// تامة بصيغة رسمها (أساسية أو موسّعة أو مكافئ عثماني
  /// «اه/وه»). المدى بإحداثيات الصيغة الأساسية للتظليل.
  _MatchRange? _adjacentPhraseRange(
    _VerseEntry entry,
    List<String> tokens,
    List<String> expandedTokens,
  ) {
    final words = entry.words;
    for (var start = 0; start + tokens.length <= words.length; start++) {
      var matched = true;
      for (var t = 0; t < tokens.length; t++) {
        final (baseWord, expandedWord, _) = words[start + t];
        final token = tokens[t];
        final expandedToken = t < expandedTokens.length
            ? expandedTokens[t]
            : token;
        if (!_wordMatchesToken(token, expandedToken, baseWord, expandedWord)) {
          matched = false;
          break;
        }
      }
      if (matched) {
        final first = words[start];
        final last = words[start + tokens.length - 1];
        return (first.$3, last.$3 + last.$1.length, false);
      }
    }
    return null;
  }

  bool _wordMatchesToken(
    String token,
    String expandedToken,
    String baseWord,
    String expandedWord,
  ) {
    if (token == baseWord ||
        token == expandedWord ||
        expandedToken == baseWord ||
        expandedToken == expandedWord) {
      return true;
    }
    // واو/فاء عطف ملتصقة بأيٍّ من الطرفين لا تكسر العبارة:
    // «أقيموا الصلاة» في «وَأَقِيمُوا الصلوة» عبارة تامة.
    for (final clitic in const ['و', 'ف']) {
      if ('$clitic$token' == baseWord ||
          '$clitic$expandedToken' == expandedWord ||
          token == '$clitic$baseWord' ||
          expandedToken == '$clitic$expandedWord') {
        return true;
      }
    }
    // مكافئ عثماني على مستوى الكلمة بعد «ال» التعريف:
    // «الصلاة» و«الصلوة»، «الربا» و«الربوا» — بشرط اتفاق
    // وجود «ال» حتى لا تصير «حياة» عبارة مع «الحيوة».
    String stripClitic(String word) =>
        (word.startsWith('و') || word.startsWith('ف')) && word.length > 3
        ? word.substring(1)
        : word;
    String stripArticle(String word) =>
        word.startsWith('ال') ? word.substring(2) : word;

    final bareToken = stripClitic(token);
    final bareWord = stripClitic(baseWord);
    if (bareToken.startsWith('ال') != bareWord.startsWith('ال')) {
      return false;
    }
    return _uthmaniEquivalentCore(stripArticle(bareToken)) ==
        stripArticle(bareWord);
  }

  /// آيات تطابق كلمة واحدة، بقوة مطابقة:
  /// ٠ الكلمة تامة كما هي (بأي صيغة رسم)،
  /// ١ جوهرها تام («الصابرين» بحثًا و«صابرين» نصًّا أو العكس)
  /// أو كلمة بسابقة عطف/جر («ولا» لـ«لا»، «بالله» لـ«الله»)
  /// أو رسم عثماني مكافئ («الصلاة» و«الصلوة») أو بداية كلمة
  /// بعد سوابقها («صبر» في «بالصبر»، «ينهاك» في «ينهاكم»)،
  /// ٢ داخل كلمة بلا بداية («نور» في «منور») — لبحث الكلمة
  /// الواحدة فقط، فلا تتسلل لعبارة متعددة آيةٌ بكلمة شبيهة.
  /// لا تتابع حروف ولا تخمين: «ينهاكم» لا تطابق «ينهون» ولا
  /// «ينهى» ولا أي كلمة تشاركها حروفًا.
  Map<int, (_MatchRange, int)> _tokenCandidates(
    String token,
    String expandedToken, {
    required bool multiToken,
  }) {
    final result = <int, (_MatchRange, int)>{};
    void offer(int entry, _MatchRange range, int strength) {
      final existing = result[entry];
      if (existing == null || strength < existing.$2) {
        result[entry] = (range, strength);
      }
    }

    void offerPostings(
      Map<String, List<(int, int, int, bool)>> postings,
      String key,
      int strength,
    ) {
      for (final (entry, start, length, isExpanded)
          in postings[key] ?? const <(int, int, int, bool)>[]) {
        offer(entry, (start, start + length, isExpanded), strength);
      }
    }

    final forms = <String>{token, expandedToken};
    // كلمة تامة.
    for (final form in forms) {
      offerPostings(_wordPostings, form, 0);
    }
    // كلمة بسابقة: واو/فاء عطف للقصيرة («ولا»، «فما»)،
    // وواو/فاء/باء لغيرها («والله»، «بالله»، «والصابرين»).
    final clitics = token.length < 3 ? const ['و', 'ف'] : const ['و', 'ف', 'ب'];
    for (final form in forms) {
      for (final clitic in clitics) {
        offerPostings(_wordPostings, '$clitic$form', 1);
      }
    }
    // جوهر تام، ورسم عثماني مكافئ للجوهر.
    final cores = <String>{for (final form in forms) _wordCore(form).$1};
    for (final core in cores) {
      offerPostings(_corePostings, core, 1);
      final equivalent = _uthmaniEquivalentCore(core);
      if (equivalent != null) offerPostings(_corePostings, equivalent, 1);
    }
    // الكلمات القصيرة (أقل من ٣ حروف مثل «لا» و«مع») لا
    // تطابق إلا تامة أو بسابقتها، حتى لا تغرق النتائج.
    if (cores.every((core) => core.length < 3)) return result;
    // بداية كلمة (بعد سوابقها) بصيغ الكلمة: كما هي، ودون
    // «ال» إن بقي بعدها ٣ حروف على الأقل (فلا تصير «الله»
    // صيغتها «له» فتطابق كل «له» في المصحف).
    final variants = <String>{
      for (final form in forms) ...[
        form,
        if (form.startsWith('ال') && form.length - 2 >= 3) form.substring(2),
      ],
    };
    for (var i = 0; i < _entries.length; i++) {
      if (result[i]?.$2 == 0) continue;
      final entry = _entries[i];
      for (final (text, isExpanded) in [
        (entry.normalized, false),
        (entry.expanded, true),
      ]) {
        for (final variant in variants) {
          if (variant.length < 3) continue;
          var at = text.indexOf(variant);
          while (at >= 0) {
            if (_isWordStart(text, at, variant.length)) {
              offer(i, (at, at + variant.length, isExpanded), 1);
              break;
            }
            if (!multiToken) {
              offer(i, (at, at + variant.length, isExpanded), 2);
            }
            at = text.indexOf(variant, at + 1);
          }
        }
      }
    }
    return result;
  }

  /// هل الموضع بداية كلمة أو بعد سوابقها وحدها (و/ف/ب/ل/ك/ا
  /// كـ«بال» و«وال» و«لل»)؟ «صبر» بداية في «بالصبر» وليست
  /// بداية في «يستنصر» ولا «نور» في «منور».
  bool _isWordStart(String text, int at, int variantLength) {
    var start = at;
    while (start > 0 && text[start - 1] != ' ') {
      start--;
    }
    final prefix = text.substring(start, at);
    if (prefix.isEmpty) return true;
    if (prefix.length > 4) return false;
    if (!prefix.split('').every('وفبلكا'.contains)) return false;
    // ألف وحدها قبل الكلمة قد تكون همزة فعل («اصبروا» لـ«صبر»)
    // أو أول كلمة أخرى («أربابا» ليست «ربا»): تُقبل فقط إن
    // انتهت الكلمة عند المطابقة أو بلاحقة تصريف معروفة.
    if (prefix == 'ا') {
      var end = at + variantLength;
      final suffixStart = end;
      while (end < text.length && text[end] != ' ') {
        end++;
      }
      const inflections = {
        '',
        'وا',
        'ين',
        'ون',
        'ات',
        'ان',
        'ها',
        'هم',
        'كم',
        'نا',
        'ه',
        'ي',
        'ك',
        'ا',
      };
      return inflections.contains(text.substring(suffixStart, end));
    }
    return true;
  }

  /// جوهر الرسم العثماني المكافئ: «وه» آخر الجوهر مكان «اه»
  /// («الصلوة» و«الصلاة»، «الزكوة» و«الزكاة»، «الحيوة» و
  /// «الحياة») و«وا» مكان «ا» («الربوا» و«الربا»)، أو العكس.
  /// قاعدة مغلقة على آخر الكلمة فقط، فلا تخلط «نور» بـ«نار».
  String? _uthmaniEquivalentCore(String core) {
    if (core.endsWith('اه') && core.length >= 4) {
      return '${core.substring(0, core.length - 2)}وه';
    }
    if (core.endsWith('وه') && core.length >= 4) {
      return '${core.substring(0, core.length - 2)}اه';
    }
    if (core.endsWith('وا') && core.length >= 4) {
      return '${core.substring(0, core.length - 2)}ا';
    }
    if (core.endsWith('ا') && core.length >= 3) {
      return '${core.substring(0, core.length - 1)}وا';
    }
    return null;
  }

  bool _isWordBoundary(String text, int start, int length) {
    final beforeOk = start == 0 || text[start - 1] == ' ';
    final end = start + length;
    final afterOk = end >= text.length || text[end] == ' ';
    return beforeOk && afterOk;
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

  QuranVerseHit _hit(
    _VerseEntry entry,
    int rank,
    List<_MatchRange> normalizedRanges,
  ) {
    // خريطة كل صيغة تُحسب عند الحاجة فقط، ومدى الموسّعة يردّ
    // بخريطتها حتى يقع التظليل على «ينهٰكم» بتشكيلها كاملة.
    List<int>? baseMap;
    List<int>? expandedMap;
    List<int> mapFor(bool isExpanded) => isExpanded
        ? (expandedMap ??= _normalizedIndexMap(
            entry.text,
            expandDaggerAlif: true,
          ))
        : (baseMap ??= _normalizedIndexMap(entry.text));
    final originalRanges = <(int, int)>[
      for (final (start, end, isExpanded) in normalizedRanges)
        if (start < mapFor(isExpanded).length)
          (
            mapFor(isExpanded)[start],
            end - 1 < mapFor(isExpanded).length
                ? _originalEnd(entry.text, mapFor(isExpanded)[end - 1])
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
