// نواة البحث الشامل: مستندات مسطّحة + مطابقة عربية موحّدة + ترتيب.
//
// القواعد اللي الكود ده ملتزم بها:
// - نواة نقية: مفيش Flutter ولا واجهة ولا قراءة ملفات. الشاشة هي اللي
//   بتغذّيه بالمستندات من مصادرها (آيات، أذكار، ملاحظات، أدوات)،
//   فالخصوصية (كلمة سر، كبسولة مقفولة) تُحسم عند التغذية لا هنا.
// - التطبيع العربي من `normalizeArabic` في `arabic_text.dart` — مصدر
//   واحد، بزيادة واحدة موثّقة: ٱ (ألف الوصل) → ا لأن نص المصحف بيها.
// - الترتيب: تطابق العنوان الكامل، ثم بداية العنوان، ثم العنوان، ثم
//   الكلمات المفتاحية، ثم النص. والتعادل بالترتيب الأصلي (مستقر).

import 'arabic_text.dart';

/// تصنيف النتيجة. الترتيب هنا هو ترتيب العرض في الشاشة.
enum UnifiedSearchKind { ayah, dhikr, note, tool }

/// مستند واحد قابل للبحث.
class UnifiedSearchDoc {
  /// مفتاح يفتحه صاحبه: رقم آية، معرّف ذكر/ملاحظة/أداة.
  final String id;
  final UnifiedSearchKind kind;

  /// العنوان الظاهر في النتيجة.
  final String title;

  /// النص اللي بيتعرض كمقتطف وبيتُبحث فيه.
  final String body;

  /// كلمات إضافية للبحث فقط (بدائل، تصنيف، وسوم).
  final String keywords;

  const UnifiedSearchDoc({
    required this.id,
    required this.kind,
    required this.title,
    this.body = '',
    this.keywords = '',
  });
}

/// نتيجة واحدة جاهزة للعرض.
class UnifiedSearchHit {
  final UnifiedSearchDoc doc;
  final int score;

  /// مقتطف حول أول مطابقة في النص (أو أول النص لو المطابقة في العنوان).
  final String snippet;

  /// موضع المطابقة داخل [snippet] للتظليل، أو null لو المطابقة في العنوان.
  final UnifiedMatchRange? snippetMatch;

  const UnifiedSearchHit({
    required this.doc,
    required this.score,
    required this.snippet,
    this.snippetMatch,
  });
}

/// مدى [start, end) داخل نص خام.
class UnifiedMatchRange {
  final int start;
  final int end;
  const UnifiedMatchRange(this.start, this.end);

  @override
  bool operator ==(Object other) =>
      other is UnifiedMatchRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'UnifiedMatchRange($start, $end)';
}

/// تطبيع البحث الشامل: نفس `normalizeArabic` + ألف الوصل.
///
/// `ٱ` مش من ضمن قواعد `normalizeArabic` لأنها نادرة في غير نص
/// المصحف، ونص المصحف مليان بيها؛ فبنطابق «الرحمن» مع «ٱلرَّحۡمَٰنِ».
String unifiedNormalize(String input) =>
    normalizeArabic(input)
        .replaceAll(_alefWasla, _alef)
        // التطويل (ـ) زخرفة كتابة لا حرف: «الرحــمن» و«الرحمن» واحد،
        // فيُشال من الطرفين (استعلام ونص) حتى لا يكسر المطابقة ولا التظليل.
        .replaceAll(_tatweel, '')
        // فراغات متعددة/أسطر في الاستعلام لا تكسر مطابقة العبارة.
        .replaceAll(_whitespace, ' ')
        .trim();

// بلا حروف عربية مكتوبة في الكود: نفس القيمتين بيونيكود.
const String _alefWasla = '\u0671';
const String _alef = '\u0627';
const String _tatweel = '\u0640';
final RegExp _whitespace = RegExp(r'\s+');

/// طول المقتطف الافتراضي حول المطابقة.
const int kUnifiedSnippetLength = 110;

/// أول مطابقة لـ[query] داخل [raw] بغضّ النظر عن التشكيل والهمزات،
/// مع موضعها في **النص الخام** نفسه عشان التظليل يقع على الحروف
/// الصحيحة. بيرجّع null لو مفيش مطابقة.
UnifiedMatchRange? findUnifiedMatch(String raw, String query) {
  final needle = unifiedNormalize(query);
  if (needle.isEmpty || raw.isEmpty) return null;
  final whole = _findNormalized(raw, needle);
  if (whole != null) return whole;
  // استعلام متعدد الكلمات قد يطابق بكلمات متفرقة في النص (لا عبارة
  // واحدة): التظليل يقع على أول كلمة موجودة فعلًا بدل لا شيء.
  for (final token in needle.split(' ')) {
    if (token.isEmpty) continue;
    final hit = _findNormalized(raw, token);
    if (hit != null) return hit;
  }
  return null;
}

UnifiedMatchRange? _findNormalized(String raw, String needle) {
  // كل حرف في النص الخام له مقابل مطبّع (أو لا شيء لو اتشال).
  final normalized = StringBuffer();
  final origins = <int>[];
  for (var i = 0; i < raw.length; i++) {
    final mapped = _normalizeRune(raw.codeUnitAt(i));
    if (mapped == 0) continue;
    normalized.writeCharCode(mapped);
    origins.add(i);
  }
  final hay = normalized.toString();
  final at = hay.indexOf(needle);
  if (at < 0) return null;
  final start = origins[at];
  final lastNormalized = at + needle.length - 1;
  var end = origins[lastNormalized] + 1;
  // تشكيل/تطويل تابع لآخر حرف يدخل داخل التظليل لا خارجه.
  while (end < raw.length && _normalizeRune(raw.codeUnitAt(end)) == 0) {
    end++;
  }
  return UnifiedMatchRange(start, end);
}

/// تطبيع حرف واحد — لازم يطابق `unifiedNormalize` حرفًا بحرف.
int _normalizeRune(int c) {
  // تشكيل وعلامات ضبط قرآنية، والتطويل (ـ U+0640) مثلها: يُشال
  // حتى يطابق `unifiedNormalize` حرفًا بحرف.
  if ((c >= 0x064B && c <= 0x065F) ||
      c == 0x0640 ||
      c == 0x0670 ||
      (c >= 0x06D6 && c <= 0x06ED)) {
    return 0;
  }
  // `normalizeArabic` بيصغّر الحروف اللاتينية في الاستعلام، فلازم
  // النص الخام يتصغّر هنا كمان وإلا «vault» ما تظلّلش «Vault».
  if (c >= 0x41 && c <= 0x5A) return c + 0x20;
  if (c == 0x0623 || c == 0x0625 || c == 0x0622 || c == 0x0671) return 0x0627;
  if (c == 0x0649) return 0x064A;
  if (c == 0x0629) return 0x0647;
  if (c == 0x0624) return 0x0648;
  if (c == 0x0626) return 0x064A;
  return c;
}

/// فهرس البحث الشامل. بيتغذّى مرة واحدة عند أول فتح للشاشة، وبعدها
/// كل بحث مطابقة في الذاكرة بلا أي قراءة أو شبكة.
class UnifiedSearchIndex {
  final List<UnifiedSearchDoc> _docs = <UnifiedSearchDoc>[];
  final List<String> _titles = <String>[];
  final List<String> _bodies = <String>[];
  final List<String> _keywords = <String>[];

  int get length => _docs.length;

  bool get isEmpty => _docs.isEmpty;

  void add(UnifiedSearchDoc doc) {
    _docs.add(doc);
    _titles.add(unifiedNormalize(doc.title));
    _bodies.add(unifiedNormalize(doc.body));
    _keywords.add(unifiedNormalize(doc.keywords));
  }

  void addAll(Iterable<UnifiedSearchDoc> docs) {
    for (final doc in docs) {
      add(doc);
    }
  }

  /// مسح مستندات مطابقة من الفهرس نهائيًا (قفل الخزنة يمسح
  /// الملاحظات، وإخفاء الخزنة يمسح أداتها) — لا إخفاء عند العرض
  /// فقط، فالنص نفسه لا يبقى في الذاكرة بعد المسح.
  void removeWhere(bool Function(UnifiedSearchDoc doc) test) {
    for (var i = _docs.length - 1; i >= 0; i--) {
      if (!test(_docs[i])) continue;
      _docs.removeAt(i);
      _titles.removeAt(i);
      _bodies.removeAt(i);
      _keywords.removeAt(i);
    }
  }

  /// ترتيب الدرجات: العنوان الكامل، بداية العنوان، داخل العنوان،
  /// الكلمات المفتاحية، ثم النص.
  static const int _titleExact = 100;
  static const int _titlePrefix = 80;
  static const int _titleContains = 60;
  static const int _keywordContains = 40;
  static const int _bodyContains = 20;

  /// بحث واحد بيرجّع نتائج مجمّعة بترتيب التصنيفات، وبحد أقصى
  /// [perKind] لكل تصنيف. النتائج داخل كل تصنيف مرتبة بالأعلى درجة،
  /// والتعادل بترتيب التغذية (مستقر).
  List<UnifiedSearchHit> search(
    String query, {
    int perKind = 3,
    int maxTotal = 40,
  }) {
    final needle = unifiedNormalize(query);
    if (needle.isEmpty) return const <UnifiedSearchHit>[];

    final best = <UnifiedSearchKind, List<UnifiedSearchHit>>{};
    for (var i = 0; i < _docs.length; i++) {
      final score = _scoreOf(i, needle);
      if (score == 0) continue;
      final doc = _docs[i];
      final bodyRange = findUnifiedMatch(doc.body, query);
      final snippet = bodyRange == null
          ? _head(doc.body)
          : _window(doc.body, bodyRange);
      final hit = UnifiedSearchHit(
        doc: doc,
        score: score,
        snippet: snippet.text,
        snippetMatch: snippet.match,
      );
      final bucket = best.putIfAbsent(doc.kind, () => <UnifiedSearchHit>[]);
      bucket.add(hit);
    }

    final out = <UnifiedSearchHit>[];
    for (final kind in UnifiedSearchKind.values) {
      final bucket = best[kind];
      if (bucket == null) continue;
      // ترتيب مستقر: الأعلى درجة الأول، والتعادل بترتيب التغذية.
      final ordered = bucket.asMap().entries.toList()
        ..sort((a, b) {
          final byScore = b.value.score.compareTo(a.value.score);
          return byScore != 0 ? byScore : a.key.compareTo(b.key);
        });
      var taken = 0;
      for (final entry in ordered) {
        if (taken >= perKind || out.length >= maxTotal) break;
        out.add(entry.value);
        taken++;
      }
    }
    return out;
  }

  int _scoreOf(int i, String needle) {
    final title = _titles[i];
    if (title == needle) return _titleExact;
    if (title.startsWith(needle)) return _titlePrefix;
    if (title.contains(needle)) return _titleContains;
    if (_keywords[i].contains(needle)) return _keywordContains;
    if (_bodies[i].contains(needle)) return _bodyContains;
    // متعدد الكلمات: العبارة كاملة مش موجودة، لكن كل كلمة موجودة
    // (متفرقة أو بترتيب مختلف) عبر حقول المستند — مطابقة أضعف من
    // العبارة الواحدة في نفس الحقل، وأقوى كلما اجتمعت في حقل أعلى.
    final tokens = needle.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.length < 2) return 0;
    bool allIn(String field) => tokens.every(field.contains);
    if (allIn(title)) return _titleContains - 10;
    if (allIn('$title ${_keywords[i]}')) return _keywordContains - 10;
    if (allIn('$title ${_keywords[i]} ${_bodies[i]}')) {
      return _bodyContains - 10;
    }
    return 0;
  }

  static _Snippet _head(String body) {
    final trimmed = body.trim();
    if (trimmed.length <= kUnifiedSnippetLength) {
      return _Snippet(trimmed, null);
    }
    return _Snippet('${trimmed.substring(0, kUnifiedSnippetLength)}…', null);
  }

  /// مقتطف حوالين المطابقة، مع إعادة حساب موضعها داخل المقتطف.
  static _Snippet _window(String body, UnifiedMatchRange match) {
    const span = kUnifiedSnippetLength;
    var start = match.start - (span ~/ 3);
    if (start < 0) start = 0;
    var end = start + span;
    if (end > body.length) {
      end = body.length;
      start = end - span;
      if (start < 0) start = 0;
    }
    final raw = body.substring(start, end);
    var trimStart = 0;
    while (trimStart < raw.length && raw.codeUnitAt(trimStart) == 0x20) {
      trimStart++;
    }
    var trimEnd = raw.length;
    while (trimEnd > trimStart && raw.codeUnitAt(trimEnd - 1) == 0x20) {
      trimEnd--;
    }
    final text = raw.substring(trimStart, trimEnd);
    final offset = start + trimStart;
    final from = (match.start - offset).clamp(0, text.length);
    final to = (match.end - offset).clamp(0, text.length);
    final prefix = offset > 0 ? '…' : '';
    final suffix = start + trimEnd < body.length ? '…' : '';
    return _Snippet(
      '$prefix$text$suffix',
      UnifiedMatchRange(from + prefix.length, to + prefix.length),
    );
  }
}

class _Snippet {
  final String text;
  final UnifiedMatchRange? match;
  const _Snippet(this.text, this.match);
}
