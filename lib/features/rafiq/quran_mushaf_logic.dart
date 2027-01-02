part of 'quran_screen.dart';

// منطق المصحف القابل للاختبار وحده: مضلعات الآيات بصيغتيها
// الحقيقيتين، نطاقات تنزيل السورة/الجزء، وحساب صفحات الورد
// التي مرّ بها القارئ قبل ضغط علامة الصح.

const String kMushafPolygonsBaseUrl =
    'https://cdn.quran.ws/svg/pages/v1.1.1/hafs-kfqc';
const String kMushafPolygonsDirName = 'mushaf_polygons_v1';

/// مضلع آية واحد كما يأتي من المصدر: حلقة نقاط واحدة لصفحتي
/// الافتتاح، أو حلقات مستطيلة متعددة الأسطر لباقي الصفحات.
/// الاحتفاظ بالنقاط نفسها (لا مستطيل شامل) هو ما يجعل اللمس
/// والتظليل على الآية لا على جاراتها المتداخلة معها.
class MushafVersePolygon {
  final int surah;
  final int verse;
  final List<List<Offset>> rings;

  const MushafVersePolygon(this.surah, this.verse, this.rings);

  Rect get bounds {
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final ring in rings) {
      for (final point in ring) {
        if (point.dx < left) left = point.dx;
        if (point.dy < top) top = point.dy;
        if (point.dx > right) right = point.dx;
        if (point.dy > bottom) bottom = point.dy;
      }
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  bool contains(Offset point) {
    for (final ring in rings) {
      if (_ringContains(ring, point)) return true;
      // حدّ المضلع نفسه جزء من الآية، لا فراغ بين آيتين.
      for (var i = 0; i < ring.length; i++) {
        final a = ring[i];
        final b = ring[(i + 1) % ring.length];
        if (_distanceToSegment(point, a, b) <= 1.5) return true;
      }
    }
    return false;
  }

  double distanceTo(Offset point) {
    if (contains(point)) return 0;
    var best = double.infinity;
    for (final ring in rings) {
      for (var i = 0; i < ring.length; i++) {
        final d = _distanceToSegment(
          point,
          ring[i],
          ring[(i + 1) % ring.length],
        );
        if (d < best) best = d;
      }
    }
    return best;
  }

  static bool _ringContains(List<Offset> ring, Offset point) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i];
      final b = ring[j];
      final crosses =
          (a.dy > point.dy) != (b.dy > point.dy) &&
          point.dx < (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx;
      if (crosses) inside = !inside;
    }
    return inside;
  }

  static double _distanceToSegment(Offset point, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lengthSquared == 0) return (point - a).distance;
    final t =
        (((point.dx - a.dx) * ab.dx + (point.dy - a.dy) * ab.dy) /
                lengthSquared)
            .clamp(0.0, 1.0);
    return (point - Offset(a.dx + ab.dx * t, a.dy + ab.dy * t)).distance;
  }
}

/// سقف كاش مضلعات المصحف في الذاكرة (R-04): يكفي للتقليب
/// ذهابًا وإيابًا حول الصفحة المعروضة وجاراتها في PageView،
/// والمطرود يُعاد من ملفه المحلي أو مضلعات الافتتاح
/// المحزومة، فلا حاجة للاحتفاظ بصفحات المصحف كلها.
const int kMushafPolygonCacheCapacity = 24;

/// كاش مضلعات صفحات بسقف LRU: كان `Map` ثابتًا بلا حد،
/// فتصفح المصحف كله يُبقي مضلعات ٦٠٤ صفحات في الذاكرة
/// طوال عمر العملية. القراءة والكتابة ترقّيان الصفحة،
/// وتجاوز السقف يطرد الأقل استعمالًا أخيرًا — والصفحة
/// المعروضة تحتفظ بنسختها في حالتها فلا يتأثر عرضها.
class MushafPolygonCache {
  MushafPolygonCache([this.capacity = kMushafPolygonCacheCapacity])
    : assert(capacity > 0);

  final int capacity;

  /// ترتيب الإدخال هو ترتيب الاستعمال: الأول الأقدم.
  final Map<int, List<MushafVersePolygon>> _entries = {};

  int get length => _entries.length;

  List<MushafVersePolygon>? operator [](int page) {
    final polygons = _entries.remove(page);
    if (polygons == null) return null;
    _entries[page] = polygons;
    return polygons;
  }

  void operator []=(int page, List<MushafVersePolygon> polygons) {
    // الفارغ ليس مضلعات حقيقية: لا يُخزَّن ولا يطرد غيره.
    if (polygons.isEmpty) return;
    _entries.remove(page);
    _entries[page] = polygons;
    while (_entries.length > capacity) {
      _entries.remove(_entries.keys.first);
    }
  }
}

/// يفك مضلعات صفحة بصيغتي المصدر:
/// - صفحات عادية: `M x y L x y ... Z M ... Z` حلقة لكل سطر.
/// - صفحتا الافتتاح: نقاط `x,y x,y ...` بلا M/Z، حلقة واحدة
///   متعرجة تتبع أسطر الآية.
/// الصيغة الثانية كانت تُقرأ مستطيلًا شاملًا واحدًا، فتتداخل
/// الآيات متعددة الأسطر ويختار اللمس أولها لا المضغوطة.
List<MushafVersePolygon> parseMushafVersePolygons(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } catch (e) {
    ErrorLog.recordSwallowed(e, where: 'mushaf');
    return const [];
  }
  if (decoded is! List) return const [];
  final out = <MushafVersePolygon>[];
  for (final item in decoded) {
    if (item is! Map) continue;
    final surah = item['surahNumber'];
    final verse = item['ayahNumber'];
    final polygon = item['polygon'];
    if (surah is! int || verse is! int || polygon is! String) continue;
    final rings = <List<Offset>>[];
    for (final chunk in polygon.split('Z')) {
      final nums = RegExp(r'-?\d+(?:\.\d+)?')
          .allMatches(chunk)
          .map((match) => double.parse(match.group(0)!))
          .toList();
      if (nums.length < 6) continue;
      rings.add([
        for (var i = 0; i + 1 < nums.length; i += 2)
          Offset(nums[i], nums[i + 1]),
      ]);
    }
    if (rings.isNotEmpty) out.add(MushafVersePolygon(surah, verse, rings));
  }
  return out;
}

/// هل تغطي المضلعات آيات الصفحة فعلًا؟ بوابة القبول
/// الوحيدة لأي مضلعات «حقيقية» — محفوظة على الجهاز أو
/// مجلوبة للتو (R-03): فجوة داخلية أو اقتطاع كبير أو
/// مضلعات صفحة أخرى ليست حقيقية، فآيتها الغائبة لا
/// تُضغط أو تُختار أقرب حاضرة مكانها. يستعملها محرك
/// التنزيل والقارئ معًا حتى لا يقبل أحدهما ما يرفضه الآخر.
///
/// لكن التطابق الحرفي مع `quran.getPageData` مرفوض
/// كشرط: حدود صفحات مصدر المضلعات (نفس طبعة صور
/// الصفحات) تزاح أحيانًا بآية أو آيتين عند طرف الصفحة
/// عن حدود الحزمة — مثبتًا في 587 (المصدر ينتهي عند
/// المطففين 4 والحزمة تقول 6) و588 و589، فكانت
/// المضلعات الحقيقية تُرفض ولا تُحفظ أبدًا ويُحسب
/// تنزيل الصفحات الثلاث ناقصًا رغم صورها العاملة دون
/// اتصال. المقبول إذن إزاحة حدود فقط: نافذة آيات
/// متصلة بلا فجوة، تغطي غالب آيات الصفحة، ونقصها
/// وزيادتها عند الطرفين وحدهما وبقدر صغير.
bool mushafPolygonsCoverPage(List<MushafVersePolygon> polygons, int page) {
  if (polygons.isEmpty) return false;
  final expected = <(int, int)>[
    for (final segment in quran.getPageData(page))
      for (
        var verse = segment['start'] as int;
        verse <= (segment['end'] as int);
        verse++
      )
        (segment['surah'] as int, verse),
  ];
  if (expected.isEmpty) return false;
  final found = {for (final p in polygons) (p.surah, p.verse)};

  // مواضع آيات الصفحة الحاضرة: الغائب مسموح عند الطرفين
  // فقط، فأي غياب بين أول حاضر وآخر حاضر فجوة داخلية.
  var first = -1;
  var last = -1;
  var present = 0;
  for (var i = 0; i < expected.length; i++) {
    if (!found.contains(expected[i])) continue;
    if (first < 0) first = i;
    last = i;
    present++;
  }
  if (present == 0 || present != last - first + 1) return false;

  // قدر الإزاحة المقبول: آيتان على الأقل، وربع آيات
  // الصفحة على الأكثر — اقتطاع أكبر من ذلك نقص حقيقي.
  final edgeAllowance = expected.length ~/ 4 < 2 ? 2 : expected.length ~/ 4;
  if (expected.length - present > edgeAllowance) return false;

  // الزيادة ملاصقة لطرفي الصفحة في ترتيب الآيات العام
  // وحسب، والمجموعة كلها نافذة متصلة بلا فجوة: مضلعات
  // صفحة بعيدة أو خليط غريب لا يمرّان من هنا.
  final firstOrdinal = _verseOrdinal(expected.first);
  final lastOrdinal = _verseOrdinal(expected.last);
  var minOrdinal = 1 << 30;
  var maxOrdinal = -1;
  var extra = 0;
  for (final verse in found) {
    final ordinal = _verseOrdinal(verse);
    if (ordinal < 0) return false;
    if (ordinal < minOrdinal) minOrdinal = ordinal;
    if (ordinal > maxOrdinal) maxOrdinal = ordinal;
    if (ordinal < firstOrdinal || ordinal > lastOrdinal) extra++;
  }
  if (extra > edgeAllowance) return false;
  if (minOrdinal < firstOrdinal - edgeAllowance ||
      maxOrdinal > lastOrdinal + edgeAllowance) {
    return false;
  }
  return found.length == maxOrdinal - minOrdinal + 1;
}

/// ترتيب آية في المصحف كله (0-based)، أو -1 لآية غير
/// موجودة أصلًا.
int _verseOrdinal((int, int) verse) {
  final (surah, number) = verse;
  if (surah < 1 || surah > 114) return -1;
  if (number < 1 || number > quran.getVerseCount(surah)) return -1;
  var ordinal = number - 1;
  for (var s = 1; s < surah; s++) {
    ordinal += quran.getVerseCount(s);
  }
  return ordinal;
}

/// فضاء إحداثيات مضلعات الصفحة في المصدر.
Size mushafPolygonSpace(int pageNum) =>
    pageNum <= 2 ? const Size(242, 242) : const Size(337.75, 548.72);

/// مستطيل عرض فضاء المضلعات داخل منطقة القراءة. الصفحات
/// العادية تملأ المنطقة، أما صفحتا الافتتاح فكتلة نصهما في
/// الصورة المصوّرة وسط الصفحة لا ملء الشاشة (كما في لقطة
/// الفاتحة: النص بين ١٧٪–٨٤٪ عرضًا و٣٦٪–٨٠٪ ارتفاعًا)،
/// فمطابقتهما على المنطقة كلها كانت تنقل اللمس والتظليل
/// بعيدًا عن الآية المضغوطة.
Rect mushafPolygonDisplayRect(int pageNum, Size display, [Rect? imageRect]) {
  final base = imageRect ?? (Offset.zero & display);
  if (pageNum > 2) return base;
  return Rect.fromLTWH(
    base.left + base.width * 0.171,
    base.top + base.height * 0.359,
    base.width * 0.668,
    base.height * 0.437,
  );
}

/// مستطيل صورة الصفحة المعروضة فعلًا داخل منطقة القراءة:
/// نسبة أبعاد الصورة الحقيقية (1024×1633) بتمدد رأسي محدود
/// وإطار ورق حولها، لا ملء مشوّه للمنطقة كلها. اللمس
/// والتظليل يُحسبان على هذا المستطيل نفسه فلا ينزاحان عن
/// الحروف على أي مقاس شاشة.
Rect mushafPageImageRect(Size display) {
  final fill = computeMushafPageFill(
    area: display,
    imageAspectRatio: 1024 / 1633,
  );
  return Rect.fromLTWH(
    (display.width - fill.width) / 2,
    kMushafPageMargin + fill.frameTop,
    fill.width,
    fill.height,
  );
}

/// الآية عند نقطة لمس داخل منطقة القراءة: داخل مضلعها فعلًا،
/// أو أقرب آية بهامش صغير فقط حتى لا تختار ضغطة الفراغ آية
/// بعيدة. عند تداخل الحدود تُختار الأصغر مساحة (الأدق).
MushafVersePolygon? mushafVerseAtPoint(
  List<MushafVersePolygon> polygons,
  int pageNum,
  Offset local,
  Size display, [
  Rect? imageRect,
]) {
  if (polygons.isEmpty || display.isEmpty) return null;
  final rect = mushafPolygonDisplayRect(pageNum, display, imageRect);
  final space = mushafPolygonSpace(pageNum);
  final point = Offset(
    (local.dx - rect.left) / rect.width * space.width,
    (local.dy - rect.top) / rect.height * space.height,
  );
  MushafVersePolygon? containing;
  var containingArea = double.infinity;
  MushafVersePolygon? nearest;
  var nearestDistance = double.infinity;
  for (final polygon in polygons) {
    if (polygon.contains(point)) {
      final bounds = polygon.bounds;
      final area = bounds.width * bounds.height;
      if (area < containingArea) {
        containingArea = area;
        containing = polygon;
      }
      continue;
    }
    final distance = polygon.distanceTo(point);
    if (distance < nearestDistance) {
      nearestDistance = distance;
      nearest = polygon;
    }
  }
  if (containing != null) return containing;
  // هامش نصف سطر تقريبًا: ضغطة بين سطرين تختار أقرب آية
  // بدل أن تموت صامتة، وضغطة الفراغ البعيد لا تختار شيئًا.
  return nearestDistance <= (pageNum <= 2 ? 12 : 16) ? nearest : null;
}

/// مضلعات صفحتي الافتتاح محزومة من المصدر نفسه (CC BY 4.0،
/// الإسناد في شاشة المصادر): ضغط الفاتحة وبداية البقرة يعمل
/// فورًا وبلا شبكة، لا ينتظر جلب ملف مضلعات من نطاق آخر.
const String _kOpeningPage1PolygonsJson =
    '[{"surahNumber":1,"ayahNumber":1,"polygon":"181.08,18.31 57.54,18.31 57.54,48.94 181.08,48.94"},'
    '{"surahNumber":1,"ayahNumber":2,"polygon":"203.87,49.07 36.74,49.07 36.74,76.22 203.87,76.22"},'
    '{"surahNumber":1,"ayahNumber":3,"polygon":"229.77,76.22 128.52,76.22 128.52,103.24 229.77,103.24"},'
    '{"surahNumber":1,"ayahNumber":4,"polygon":"128.52,76.22 12.95,76.22 12.59,103.24 128.52,103.24"},'
    '{"surahNumber":1,"ayahNumber":5,"polygon":"229.77,103.24 56.04,103.24 56.04,130.26 229.52,131.26"},'
    '{"surahNumber":1,"ayahNumber":6,"polygon":"56.04,103.24 8.09,103.24 8.09,129.77 229.52,131.26 229.52,160.65 114.20,160.65 114.20,130.39 55.79,130.02"},'
    '{"surahNumber":1,"ayahNumber":7,"polygon":"113.70,130.39 13.82,130.39 13.82,162.77 37.11,162.77 37.11,189.05 73.48,189.05 73.48,214.95 171.86,214.95 171.86,191.54 204.99,191.54 204.99,160.65 113.70,160.28 113.70,130.39"}]';
const String _kOpeningPage2PolygonsJson =
    '[{"surahNumber":2,"ayahNumber":1,"polygon":"206.48,46.08 172.36,46.08 172.36,72.23 206.48,72.23"},'
    '{"surahNumber":2,"ayahNumber":2,"polygon":"172.36,46.08 33.75,46.08 33.75,72.23 225.78,72.36 225.78,102.49 172.36,102.49 172.36,71.98 172.36,72.23"},'
    '{"surahNumber":2,"ayahNumber":3,"polygon":"172.36,72.23 12.08,72.23 12.08,101.66 113.95,101.66 113.95,133.88 228.16,133.88 228.16,103.66 172.36,103.66 172.36,72.36"},'
    '{"surahNumber":2,"ayahNumber":4,"polygon":"113.95,101.66 11.46,101.66 11.46,160.15 228.52,160.15 228.52,133.63 113.95,133.63 113.95,101.66"},'
    '{"surahNumber":2,"ayahNumber":5,"polygon":"200.01,158.53 37.73,158.53 37.73,187.05 69.37,187.05 69.37,216.20 168.87,216.20 168.87,188.17 200.01,188.17 200.01,158.53"}]';

List<MushafVersePolygon> mushafOpeningPolygons(int pageNum) =>
    switch (pageNum) {
      1 => parseMushafVersePolygons(_kOpeningPage1PolygonsJson),
      2 => parseMushafVersePolygons(_kOpeningPage2PolygonsJson),
      _ => const [],
    };

/// مضلعات بديلة مؤقتة لصفحة عادية لم تصل مضلعاتها بعد
/// (شبكة بطيئة/مقطوعة): أشرطة أفقية بارتفاع متناسب مع طول
/// نص كل آية في الصفحة، فيعمل ضغط الآية فورًا بدل موته
/// صامتًا، وتستبدلها المضلعات الحقيقية لحظة وصولها.
List<MushafVersePolygon> mushafFallbackPolygons(int pageNum) {
  if (pageNum <= 2) return mushafOpeningPolygons(pageNum);
  final verses = <(int, int, int)>[];
  for (final segment in quran.getPageData(pageNum)) {
    final surah = segment['surah'] as int;
    for (
      var verse = segment['start'] as int;
      verse <= (segment['end'] as int);
      verse++
    ) {
      verses.add((
        surah,
        verse,
        quran.getVerse(surah, verse, verseEndSymbol: false).length,
      ));
    }
  }
  if (verses.isEmpty) return const [];
  final space = mushafPolygonSpace(pageNum);
  final totalWeight = verses.fold<int>(0, (sum, v) => sum + v.$3 + 24);
  var top = 0.0;
  return [
    for (final (surah, verse, length) in verses)
      MushafVersePolygon(surah, verse, [
        [
          Offset(0, top),
          Offset(space.width, top),
          Offset(
            space.width,
            top += space.height * (length + 24) / totalWeight,
          ),
          Offset(0, top),
        ],
      ]),
  ];
}

/// أول وآخر صفحة فيها آية من السورة (الصفحة المشتركة مع
/// جارتها تُحسب للاثنتين، فعلامة التنزيل صادقة للسورة كلها).
(int, int) mushafSurahPageRange(int surah) {
  final pages = quran.getSurahPages(surah);
  return (pages.first, pages.last);
}

/// أول وآخر صفحة فيها آية من الجزء. قبلًا كانت تُحسب الصفحات
/// التي أول آيتها من الجزء فقط، فتسقط صفحة بدايته المشتركة
/// مع الجزء السابق ويُدّعى تنزيل جزء ناقص أوله.
(int, int) mushafJuzPageRange(int juz) {
  final verses = quran.getSurahAndVersesFromJuz(juz);
  final firstSurah = verses.keys.first;
  final lastSurah = verses.keys.last;
  return (
    quran.getPageNumber(firstSurah, verses[firstSurah]!.first),
    quran.getPageNumber(lastSurah, verses[lastSurah]!.last),
  );
}

int mushafDownloadedInRange(Set<int> localPages, int fromPage, int toPage) {
  var count = 0;
  for (var page = fromPage; page <= toPage; page++) {
    if (localPages.contains(page)) count++;
  }
  return count;
}

bool mushafRangeDownloaded(Set<int> localPages, int fromPage, int toPage) =>
    fromPage <= toPage &&
    mushafDownloadedInRange(localPages, fromPage, toPage) ==
        toPage - fromPage + 1;

bool mushafSurahDownloaded(Set<int> localPages, int surah) {
  final range = mushafSurahPageRange(surah);
  return mushafRangeDownloaded(localPages, range.$1, range.$2);
}

bool mushafJuzDownloaded(Set<int> localPages, int juz) {
  final range = mushafJuzPageRange(juz);
  return mushafRangeDownloaded(localPages, range.$1, range.$2);
}

/// نتيجة جولة تنزيل نطاق: ما اكتمل فعلًا وما نقص، بلا ادعاء
/// اكتمال المصحف عند تنزيل سورة أو جزء.
class MushafDownloadResult {
  final int fromPage;
  final int toPage;
  final int downloaded;
  final int missing;

  /// أوقفها المستخدم بزر الإلغاء: ليست فشل شبكة، وما اكتمل
  /// قبل الإلغاء يبقى محفوظًا والاستكمال يتخطاه.
  final bool cancelled;

  /// لم تبدأ أصلًا: المساحة الحرة أقل من الحجم التقريبي
  /// للنطاق الناقص، فلا تنزيل جزئي يمتلئ به الجهاز ثم يفشل.
  final bool insufficientSpace;

  const MushafDownloadResult({
    required this.fromPage,
    required this.toPage,
    required this.downloaded,
    required this.missing,
    this.cancelled = false,
    this.insufficientSpace = false,
  });

  int get total => toPage - fromPage + 1;
  bool get complete => missing == 0;
  bool get isFullMushaf => fromPage == 1 && toPage == 604;
}

/// الحجم الحقيقي لصور صفحات المصحف المستضافة كلها (٦٠٤
/// صفحات WebP في au7md/thalab): 88,916,808 بايت = 84.8
/// م.ب تقريبًا، لا التقدير القديم المضخم 300KiB × 604 =
/// 177 م.ب الذي عرضه التطبيق قبلًا. المضلعات ملفات JSON
/// صغيرة بجانب الصور، فالحساب تناسبي من الحجم الحقيقي
/// الكلي ويبقى معلنًا «تقريبًا» وبوابة مساحة لا وعدًا دقيقًا.
const int kMushafFullDownloadBytes = 88916808;

int mushafApproxDownloadBytes(int pages) => pages <= 0
    ? 0
    : (kMushafFullDownloadBytes * pages.clamp(0, 604) / 604).round();

/// هامش أمان فوق الحجم التقريبي قبل بدء التنزيل: المضلعات
/// وملفات `.part` المؤقتة وتفاوت الصفحات عن المتوسط تأكل
/// فوق التقدير، فبوابة على الرقم التقريبي وحده كانت تبدأ
/// تنزيلًا يمتلئ به الجهاز في المنتصف. الهامش 10% من
/// التقريبي وبحد أدنى 1MiB للنطاقات الصغيرة.
int mushafDownloadRequiredBytes(int approxBytes) => approxBytes <= 0
    ? 0
    : approxBytes +
          (approxBytes ~/ 10 > 1024 * 1024 ? approxBytes ~/ 10 : 1024 * 1024);

/// هل تكفي المساحة الحرة للحجم التقريبي وهامش أمانه؟
/// مساحة مجهولة (منصة بلا قناة) لا تمنع التنزيل: المنع عند
/// اليقين بالنقص فقط، والفشل الحقيقي يبقى نقصًا صريحًا.
bool mushafDownloadFits(int? freeBytes, int approxBytes) =>
    freeBytes == null || freeBytes >= mushafDownloadRequiredBytes(approxBytes);

/// تنسيق حجم بوحدات التطبيق القائمة (م.ب/ك.ب).
String mushafFormatSize(AppLocalizations l10n, int bytes) {
  if (bytes >= 1024 * 1024) {
    // منزلة عشرية واحدة: 84.8 م.ب لا 85، فالحجم الحقيقي
    // يظهر كما هو بلا تضخيم تقريب.
    final mb = (bytes / (1024 * 1024)).toStringAsFixed(1);
    return l10n.notifSizeMb(mb.endsWith('.0') ? mb.split('.').first : mb);
  }
  return l10n.notifSizeKb((bytes / 1024).toStringAsFixed(0));
}

/// رسالة نتيجة صادقة بنطاقها وسببها: إلغاء ومساحة وشبكة
/// واكتمال كلٌّ بنصه، والكامل وحده يُقال عنه «المصحف كاملًا».
String mushafDownloadResultMessage(
  AppLocalizations l10n,
  MushafDownloadResult result, {
  int localPages = 0,
}) {
  if (result.insufficientSpace) {
    return l10n.mushafDownloadNoSpace(
      mushafFormatSize(l10n, mushafApproxDownloadBytes(result.missing)),
    );
  }
  if (result.cancelled) return l10n.mushafDownloadCancelled;
  if (!result.complete) return l10n.mushafDownloadPartial(result.missing);
  if (result.isFullMushaf || localPages >= 604) {
    return l10n.mushafDownloadComplete;
  }
  return '${l10n.mushafDownloadByPart} ✓ • '
      '${l10n.mushafPagesRange(result.fromPage, result.toPage)}';
}

/// حالة التنزيل كما يحتفظ بها المحرك نفسه، لا لوحة عابرة:
/// إغلاق «المزيد» أو مغادرة القارئ لا يمحو تقدمًا جاريًا ولا
/// نتيجة أخيرة، وأي سطح يُفتح بعدها يقرأ الحالة نفسها.
class MushafDownloadStatus {
  final int done;
  final int total;
  final bool running;
  final MushafDownloadResult? result;

  const MushafDownloadStatus({
    required this.done,
    required this.total,
    required this.running,
    this.result,
  });
}

/// صفحات الورد التي مرّ بها القارئ حتى [page] بترتيب تسلسل
/// الختمة: داخل الورد حتى موضعه، وبعد نهايته الورد كله،
/// وقبل بدايته لا شيء. بهذا ضغطة صح واحدة بعد قلب صفحات
/// يدويًا تحسب ما مرّ به كله، لا صح لكل صفحة ولا رجوع للبداية.
List<int> mushafKhatmaPagesThrough({
  required List<int> sequence,
  required List<int> ward,
  required int page,
}) {
  if (ward.isEmpty) return const [];
  final pageIndex = sequence.indexOf(page);
  if (pageIndex < 0) return const [];
  final wardStart = sequence.indexOf(ward.first);
  final wardEnd = sequence.indexOf(ward.last);
  if (pageIndex < wardStart) return const [];
  if (pageIndex >= wardEnd) return List.of(ward);
  return ward.where((item) => sequence.indexOf(item) <= pageIndex).toList();
}

/// محرك تنزيل صفحات المصحف ومضلعات آياتها معًا: الصفحة لا
/// تُعدّ منزّلة للقراءة دون اتصال إلا بصورتها ومضلعاتها،
/// فلا يعمل ضغط الآية بالشبكة فوق صفحة «منزّلة». الجولات
/// متسلسلة (طلب أثناء جولة ينتظرها ثم يبدأ)، والاستكمال
/// يتخطى الصالح الموجود فلا يعيد تنزيله، والفشل يُعدّ نقصًا
/// صريحًا قابلًا لإعادة المحاولة بنفس النطاق.
abstract final class MushafDownloadEngine {
  static Future<void> _tail = Future<void>.value();
  static int _activeCount = 0;

  /// جيل الإلغاء: كل طلب يلتقط الجيل عند طلبه، والإلغاء
  /// يرفعه فيتوقف الجاري عند حد الصفحة التالية ويُرفض
  /// المُنتظِر في الطابور قبل أن يبدأ. طلب جديد بعد الإلغاء
  /// يلتقط الجيل الجديد فيعمل طبيعيًا.
  static int _generation = 0;

  static bool get isDownloading => _activeCount > 0;

  /// آخر حالة معروفة (جارية أو منتهية بنتيجتها) لأي سطح.
  static final ValueNotifier<MushafDownloadStatus?> status =
      ValueNotifier<MushafDownloadStatus?>(null);

  static void cancelDownloads() {
    _generation++;
  }

  static bool _isCancelled(int generation) => generation != _generation;

  static File polygonFile(String docsPath, int page) =>
      File('$docsPath/$kMushafPolygonsDirName/page_$page.json');

  static File pageFile(String docsPath, int page) =>
      File('$docsPath/$kMushafPagesDirName/page_$page.webp');

  /// مضلعات محفوظة صالحة وتغطي آيات الصفحة كلها فعلًا، لا
  /// مجرد ملف موجود أو JSON ناقص الآيات.
  static Future<bool> hasValidPolygons(String docsPath, int page) async {
    if (page <= 2) return true;
    try {
      final file = polygonFile(docsPath, page);
      if (!await file.exists() || await file.length() > 512 * 1024) {
        return false;
      }
      return mushafPolygonsCoverPage(
        parseMushafVersePolygons(await file.readAsString()),
        page,
      );
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'mushaf');
      return false;
    }
  }

  /// يجلب مضلعات صفحة ويحفظها ذريًا إن لم تكن صالحة محليًا.
  static Future<bool> ensurePolygons(
    HttpClient client,
    String docsPath,
    int page,
  ) async {
    if (page <= 2) return true;
    if (await hasValidPolygons(docsPath, page)) return true;
    try {
      final name = page.toString().padLeft(3, '0');
      final request = await client
          .getUrl(Uri.parse('$kMushafPolygonsBaseUrl/$name.json'))
          .timeout(const Duration(seconds: 15));
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200) {
        await response.drain<void>().timeout(const Duration(seconds: 15));
        return false;
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        bytes.addAll(chunk);
        if (bytes.length > 512 * 1024) return false;
      }
      final text = utf8.decode(bytes);
      if (!mushafPolygonsCoverPage(parseMushafVersePolygons(text), page)) {
        return false;
      }
      final file = polygonFile(docsPath, page);
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.part');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(file.path);
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('mushaf polygons download $page: $e');
      return false;
    }
  }

  /// إصلاح صامت لمضلعات صفحات منزّلة من إصدار سابق (صورة
  /// بلا مضلعات): دفعات صغيرة بلا ادعاء حالة جديدة.
  static Future<void> repairPolygons(
    String docsPath,
    Iterable<int> pages,
  ) async {
    // فحص الغياب في عزلة خلفية بلا قراءة ٦٠٤ ملفات مضلعات
    // على خيط الواجهة عند كل فتح للقارئ.
    final missing = await compute(missingMushafPolygonPagesSync, (
      docsPath,
      pages.toList(),
    ));
    if (missing.isEmpty) return;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      for (var from = 0; from < missing.length; from += 6) {
        final batch = missing.sublist(
          from,
          (from + 6).clamp(0, missing.length),
        );
        await Future.wait([
          for (final page in batch) ensurePolygons(client, docsPath, page),
        ]);
      }
    } finally {
      client.close(force: true);
    }
  }

  static Future<MushafDownloadResult> downloadRange({
    required int fromPage,
    required int toPage,
    void Function(int done, int total)? onProgress,
  }) {
    final from = fromPage.clamp(1, 604);
    final to = toPage.clamp(from, 604);
    final generation = _generation;
    _activeCount++;
    status.value = MushafDownloadStatus(
      done: 0,
      total: to - from + 1,
      running: true,
    );
    final run = _tail.then(
      (_) => _downloadRange(
        from,
        to,
        generation: generation,
        onProgress: onProgress,
      ),
    );
    _tail = run.then<void>(
      (_) => _activeCount--,
      onError: (_) => _activeCount--,
    );
    return run;
  }

  static Future<MushafDownloadResult> _downloadRange(
    int fromPage,
    int toPage, {
    required int generation,
    void Function(int done, int total)? onProgress,
  }) async {
    final total = toPage - fromPage + 1;
    final verified = <int>{};
    var lastReported = -1;
    void report({bool force = false}) {
      final done = verified.length;
      if (!force && done != total && done % 10 != 0) return;
      if (done == lastReported) return;
      lastReported = done;
      status.value = MushafDownloadStatus(
        done: done,
        total: total,
        running: true,
      );
      onProgress?.call(done, total);
    }

    MushafDownloadResult finish(MushafDownloadResult result) {
      status.value = MushafDownloadStatus(
        done: result.downloaded,
        total: total,
        running: false,
        result: result,
      );
      return result;
    }

    report(force: true);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      // مُلغى وهو مُنتظِر: لا شبكة أصلًا، والتحقق المحلي
      // وحده يعدّ ما هو موجود فعلًا بصدق.
      final manifest = _isCancelled(generation)
          ? null
          : await fetchMushafManifest(client);
      final dir = await getApplicationDocumentsDirectory();
      final docsPath = dir.path;
      final quranDir = Directory('$docsPath/$kMushafPagesDirName');
      await quranDir.create(recursive: true);
      var consecutiveFailures = 0;
      for (var page = fromPage; page <= toPage; page++) {
        if (_isCancelled(generation)) break;
        final file = pageFile(docsPath, page);
        final imageOk = await isValidMushafPageFile(
          file,
          manifest: manifest,
          page: page,
        );
        // الصورة والمضلعات معًا: تنزيل سورة يجهّز ضغط آياتها
        // دون اتصال، وفشل أيٍّ منهما نقص صريح لا اكتمال مدّعى.
        final polygonsFuture = ensurePolygons(client, docsPath, page);
        final imageDownloaded =
            imageOk ||
            await _downloadPageImage(
              client,
              file,
              page,
              manifest,
              generation: generation,
            );
        final polygonsOk = await polygonsFuture;
        if (imageDownloaded && polygonsOk) {
          verified.add(page);
          consecutiveFailures = 0;
        } else {
          consecutiveFailures++;
          if (consecutiveFailures >= 5) break;
        }
        report();
      }
      // ما بعد كسر الحلقة أو فشلها قد يكون صالحًا أصلًا:
      // يُفحص فعليًا قبل عدّ النقص، فلا نقص مدّعى ولا اكتمال.
      var missing = 0;
      for (var page = fromPage; page <= toPage; page++) {
        if (verified.contains(page)) continue;
        final imageOk = await isValidMushafPageFile(
          pageFile(docsPath, page),
          manifest: manifest,
          page: page,
        );
        if (imageOk && await hasValidPolygons(docsPath, page)) {
          verified.add(page);
        } else {
          missing++;
        }
      }
      report(force: true);
      return finish(
        MushafDownloadResult(
          fromPage: fromPage,
          toPage: toPage,
          downloaded: total - missing,
          missing: missing,
          cancelled: _isCancelled(generation) && missing > 0,
        ),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('mushaf download range: $e');
      return finish(
        MushafDownloadResult(
          fromPage: fromPage,
          toPage: toPage,
          downloaded: verified.length,
          missing: total - verified.length,
          cancelled: _isCancelled(generation),
        ),
      );
    } finally {
      client.close(force: true);
    }
  }

  static Future<bool> _downloadPageImage(
    HttpClient client,
    File file,
    int page,
    Map<int, String>? manifest, {
    required int generation,
  }) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      if (_isCancelled(generation)) return false;
      try {
        final request = await client
            .getUrl(Uri.parse(_mushafPageUrl(page)))
            .timeout(const Duration(seconds: 15));
        final response = await request.close().timeout(
          const Duration(seconds: 30),
        );
        if (response.statusCode != 200) {
          await response.drain<void>().timeout(const Duration(seconds: 15));
        } else {
          final tmp = File('${file.path}.part');
          final sink = tmp.openWrite();
          var received = 0;
          var tooBig = false;
          try {
            await for (final chunk in response.timeout(
              const Duration(seconds: 30),
            )) {
              if (_isCancelled(generation)) {
                tooBig = true;
                break;
              }
              received += chunk.length;
              if (received > kMushafPageMaxBytes) {
                tooBig = true;
                break;
              }
              sink.add(chunk);
            }
          } finally {
            await sink.close();
          }
          final truncated =
              response.contentLength > 0 && received != response.contentLength;
          if (!tooBig &&
              !truncated &&
              await isValidMushafPageFile(
                tmp,
                manifest: manifest,
                page: page,
              )) {
            await tmp.rename(file.path);
            await FileImage(file).evict();
            return true;
          }
          if (await tmp.exists()) await tmp.delete();
        }
      } catch (e) {
        if (kDebugMode) debugPrint('quran download page $page: $e');
        final tmp = File('${file.path}.part');
        try {
          if (await tmp.exists()) await tmp.delete();
        } catch (e) {
          ErrorLog.recordSwallowed(e, where: 'mushaf:cleanup');
        }
      }
      if (attempt < 2) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    return false;
  }

  /// حذف صفحات منزّلة بصورها ومضلعاتها وبقاياها المؤقتة.
  /// يرجع عدد الصفحات التي حُذف ملف صورتها فعلًا.
  static Future<int> deletePages(String docsPath, Iterable<int> pages) async {
    final list = pages.toList();
    final deleted = await compute(deleteMushafPagesSync, (docsPath, list));
    await Future.wait([
      for (final page in list) FileImage(pageFile(docsPath, page)).evict(),
    ]);
    return deleted;
  }
}

/// مسح الصفحات المنزّلة متزامنًا داخل عزلة خلفية عبر
/// [compute]: فحص ٦٠٤ ملفات لا يجري على خيط الواجهة ولا
/// يعلّق فتح القارئ أو تحديث حالة التنزيل.
Set<int> scanMushafLocalPagesSync(String docsPath) {
  final pages = <int>{};
  final dir = Directory('$docsPath/$kMushafPagesDirName');
  if (!dir.existsSync()) return pages;
  for (final entry in dir.listSync()) {
    if (entry is! File) continue;
    final name = entry.path.split('/').last;
    final match = RegExp(r'^page_(\d+)\.webp$').firstMatch(name);
    if (match == null) continue;
    final page = int.parse(match.group(1)!);
    if (page < 1 || page > 604) continue;
    try {
      final length = entry.lengthSync();
      if (length <= 1024 || length > kMushafPageMaxBytes) continue;
      final raf = entry.openSync();
      try {
        final head = raf.readSync(20);
        if (MushafPageIntegrity.isStructurallyCompleteWebp(head, length)) {
          pages.add(page);
        }
      } finally {
        raf.closeSync();
      }
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'mushaf');
      // ملف يختفي أو يفسد أثناء المسح لا يُحسب منزّلًا.
    }
  }
  return pages;
}

/// حذف صفحات منزّلة متزامنًا داخل عزلة خلفية عبر [compute].
int deleteMushafPagesSync((String, List<int>) args) {
  final (docsPath, pages) = args;
  var deleted = 0;
  for (final page in pages) {
    final image = MushafDownloadEngine.pageFile(docsPath, page);
    var removedImage = false;
    for (final file in [
      image,
      File('${image.path}.part'),
      MushafDownloadEngine.polygonFile(docsPath, page),
      File('${MushafDownloadEngine.polygonFile(docsPath, page).path}.part'),
    ]) {
      try {
        if (file.existsSync()) {
          file.deleteSync();
          if (file.path == image.path) removedImage = true;
        }
      } catch (e) {
        ErrorLog.recordSwallowed(e, where: 'mushaf:cleanup');
      }
    }
    if (removedImage) deleted++;
  }
  return deleted;
}

/// صفحات منزّلة بلا ملف مضلعات صالح الحجم، لاستكمالها في
/// الخلفية. فحص المحتوى الكامل يحدث عند الجلب/الضغط نفسه.
List<int> missingMushafPolygonPagesSync((String, List<int>) args) {
  final (docsPath, pages) = args;
  final missing = <int>[];
  for (final page in pages) {
    if (page <= 2) continue;
    final file = MushafDownloadEngine.polygonFile(docsPath, page);
    try {
      if (!file.existsSync() ||
          file.lengthSync() == 0 ||
          file.lengthSync() > 512 * 1024) {
        missing.add(page);
      }
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'mushaf');
      missing.add(page);
    }
  }
  return missing;
}

/// أسماء السور بالتشكيل في صيغة الإضافة بعد «سُورَةُ»،
/// للشريط العلوي وإطار اسم السورة المزخرف داخل الصفحة.
const List<String> _kVocalizedSurahNames = [
  'الْفَاتِحَةِ',
  'الْبَقَرَةِ',
  'آلِ عِمْرَانَ',
  'النِّسَاءِ',
  'الْمَائِدَةِ',
  'الْأَنْعَامِ',
  'الْأَعْرَافِ',
  'الْأَنْفَالِ',
  'التَّوْبَةِ',
  'يُونُسَ',
  'هُودٍ',
  'يُوسُفَ',
  'الرَّعْدِ',
  'إِبْرَاهِيمَ',
  'الْحِجْرِ',
  'النَّحْلِ',
  'الْإِسْرَاءِ',
  'الْكَهْفِ',
  'مَرْيَمَ',
  'طه',
  'الْأَنْبِيَاءِ',
  'الْحَجِّ',
  'الْمُؤْمِنِينَ',
  'النُّورِ',
  'الْفُرْقَانِ',
  'الشُّعَرَاءِ',
  'النَّمْلِ',
  'الْقَصَصِ',
  'الْعَنْكَبُوتِ',
  'الرُّومِ',
  'لُقْمَانَ',
  'السَّجْدَةِ',
  'الْأَحْزَابِ',
  'سَبَأٍ',
  'فَاطِرٍ',
  'يس',
  'الصَّافَّاتِ',
  'ص',
  'الزُّمَرِ',
  'غَافِرٍ',
  'فُصِّلَتِ',
  'الشُّورَى',
  'الزُّخْرُفِ',
  'الدُّخَانِ',
  'الْجَاثِيَةِ',
  'الْأَحْقَافِ',
  'مُحَمَّدٍ',
  'الْفَتْحِ',
  'الْحُجُرَاتِ',
  'ق',
  'الذَّارِيَاتِ',
  'الطُّورِ',
  'النَّجْمِ',
  'الْقَمَرِ',
  'الرَّحْمَٰنِ',
  'الْوَاقِعَةِ',
  'الْحَدِيدِ',
  'الْمُجَادِلَةِ',
  'الْحَشْرِ',
  'الْمُمْتَحَنَةِ',
  'الصَّفِّ',
  'الْجُمُعَةِ',
  'الْمُنَافِقِينَ',
  'التَّغَابُنِ',
  'الطَّلَاقِ',
  'التَّحْرِيمِ',
  'الْمُلْكِ',
  'الْقَلَمِ',
  'الْحَاقَّةِ',
  'الْمَعَارِجِ',
  'نُوحٍ',
  'الْجِنِّ',
  'الْمُزَّمِّلِ',
  'الْمُدَّثِّرِ',
  'الْقِيَامَةِ',
  'الْإِنْسَانِ',
  'الْمُرْسَلَاتِ',
  'النَّبَإِ',
  'النَّازِعَاتِ',
  'عَبَسَ',
  'التَّكْوِيرِ',
  'الْاِنْفِطَارِ',
  'الْمُطَفِّفِينَ',
  'الْاِنْشِقَاقِ',
  'الْبُرُوجِ',
  'الطَّارِقِ',
  'الْأَعْلَى',
  'الْغَاشِيَةِ',
  'الْفَجْرِ',
  'الْبَلَدِ',
  'الشَّمْسِ',
  'اللَّيْلِ',
  'الضُّحَى',
  'الشَّرْحِ',
  'التِّينِ',
  'الْعَلَقِ',
  'الْقَدْرِ',
  'الْبَيِّنَةِ',
  'الزَّلْزَلَةِ',
  'الْعَادِيَاتِ',
  'الْقَارِعَةِ',
  'التَّكَاثُرِ',
  'الْعَصْرِ',
  'الْهُمَزَةِ',
  'الْفِيلِ',
  'قُرَيْشٍ',
  'الْمَاعُونِ',
  'الْكَوْثَرِ',
  'الْكَافِرِينَ',
  'النَّصْرِ',
  'الْمَسَدِ',
  'الْإِخْلَاصِ',
  'الْفَلَقِ',
  'النَّاسِ',
];

String mushafVocalizedSurahTitle(int surah) =>
    'سُورَةُ ${mushafVocalizedSurahName(surah)}';

String mushafVocalizedJuzTitle(int juz) => 'اَلْجُزْءُ $juz';

String mushafVocalizedSurahName(int surah) => surah >= 1 && surah <= 114
    ? _kVocalizedSurahNames[surah - 1]
    : quran.getSurahNameArabic(surah);

/// مستطيل إطار اسم السورة داخل فجوة العنوان نفسها بين آخر
/// آية قبلها وأول آية فيها (وفيها البسملة تحت العنوان إلا
/// التوبة)، فلا يركب الإطار فوق آية ولا فوق البسملة. إن
/// ضاقت الفجوة عن حد آمن يرجع null ويبقى عنوان الصورة
/// كما هو، بدل تغطية أي حرف.
///
/// الإطار أوسع قليلًا بأمر أحمد (٩٦٪ من عرض الصورة وارتفاع
/// أكبر)، لكن حدّه السفلي مع البسملة لا يتجاوز منتصف الفجوة
/// أبدًا — البسملة في نصفها السفلي — مهما صغرت الفجوة؛
/// قبلًا كان حدّ الارتفاع الأدنى (٢٨) يفرض نفسه في الفجوات
/// الصغيرة فيدخل الإطار نصف البسملة. وإن صار الارتفاع
/// الآمن أصغر من أن يحمل الاسم داخل الإطار (٢٦) يرجع null.
Rect? mushafSurahBannerRect({
  required Rect imageRect,
  required double previousVerseBottom,
  required double firstVerseTop,
  required bool hasBasmala,
}) {
  final gap = firstVerseTop - previousVerseBottom;
  if (gap < 30) return null;
  final topOffset = (gap * 0.03).clamp(1.0, 4.0);
  var height = (gap * (hasBasmala ? 0.48 : 0.86)).clamp(30.0, 44.0);
  // سقف صلب: فوق منتصف الفجوة بهامش أمان مع البسملة،
  // وداخل الفجوة بهامشها بلا بسملة (التوبة).
  final maxHeight = hasBasmala ? gap * 0.5 - topOffset - 1 : gap - 4;
  if (height > maxHeight) height = maxHeight;
  if (height < 26) return null;
  final width = imageRect.width * 0.96;
  return Rect.fromLTWH(
    imageRect.left + (imageRect.width - width) / 2,
    previousVerseBottom + topOffset,
    width,
    height,
  );
}

/// مواضع بدايات السور الحقيقية من مضلعات المصدر نفسها
/// (cdn.quran.ws v1.1.1): سورة ← (صفحة، أسفل آخر آية قبلها،
/// أعلى أول آية فيها) بوحدات فضاء المضلعات (ارتفاعه 548.72).
/// مضمّنة في التطبيق لأن ربط إطار اسم السورة بوصول مضلعات
/// الصفحة المنزّلة كان يخفي الزخرفة كلما تأخر الجلب أو غاب
/// الاتصال (لقطات أحمد: الشورى ٤٨٣، الإسراء ٢٨٢، و٦٠٤ بلا
/// زخرفة رغم سلامة الفجوات). الخريطة للسور ٣–١١٤ فقط لأن
/// فضاء مضلعات صفحتي الافتتاح مختلف (٢٤٢×٢٤٢ وكتلة نص
/// وسط الصورة)؛ الفاتحة والبقرة تُحسبان وحدهما في
/// [mushafSurahBannersForPage] بقياس حبر صورتيهما. قبلًا
/// استُثنيتا بافتراض أن صورتي الافتتاح مزخرفتان أصلًا،
/// وهو غير صحيح في مجموعة الصور المنشورة: الاسم مطبوع
/// صغيرًا بلا إطار (لقطتا أحمد ١٨:٣٧)، فظهرتا وحدهما
/// بلا زخرفة.
const Map<int, (int, double, double)> kMushafSurahStartGaps = {
  3: (50, 0.0, 74.75),
  4: (77, 0.0, 74.25),
  5: (106, 183.75, 253.75),
  6: (128, 0.0, 74.25),
  7: (151, 0.0, 74.25),
  8: (177, 0.0, 74.0),
  9: (187, 0.0, 39.5),
  10: (208, 0.0, 74.0),
  11: (221, 217.25, 286.75),
  12: (235, 292.75, 362.0),
  13: (249, 0.0, 74.0),
  14: (255, 74.25, 145.5),
  15: (262, 0.0, 74.0),
  16: (267, 217.25, 287.75),
  17: (282, 0.0, 74.25),
  18: (293, 331.5, 401.0),
  19: (305, 0.0, 74.0),
  20: (312, 148.0, 216.0),
  21: (322, 0.0, 74.25),
  22: (332, 0.0, 73.75),
  23: (342, 0.0, 74.25),
  24: (350, 0.0, 74.25),
  25: (359, 363.5, 433.25),
  26: (367, 0.0, 74.25),
  27: (377, 0.0, 74.25),
  28: (385, 256.25, 325.0),
  29: (396, 255.0, 324.75),
  30: (404, 330.75, 400.0),
  31: (411, 0.0, 74.25),
  32: (415, 0.0, 74.25),
  33: (418, 0.0, 73.75),
  34: (428, 0.0, 73.75),
  35: (434, 259.0, 326.25),
  36: (440, 109.5, 179.75),
  37: (446, 0.0, 74.25),
  38: (453, 0.0, 73.75),
  39: (458, 114.5, 182.5),
  40: (467, 79.0, 148.0),
  41: (477, 0.0, 74.25),
  42: (483, 0.0, 74.25),
  43: (489, 151.25, 221.5),
  44: (496, 0.0, 74.25),
  45: (499, 0.0, 74.25),
  46: (502, 219.5, 289.25),
  47: (507, 0.0, 74.25),
  48: (511, 0.0, 73.5),
  49: (515, 223.5, 293.25),
  50: (518, 0.0, 74.25),
  51: (520, 399.5, 469.75),
  52: (523, 253.5, 324.0),
  53: (526, 0.0, 74.25),
  54: (528, 326.5, 397.0),
  55: (531, 151.25, 219.75),
  56: (534, 219.25, 287.25),
  57: (537, 365.5, 433.5),
  58: (542, 0.0, 74.25),
  59: (545, 219.0, 289.0),
  60: (549, 0.0, 74.0),
  61: (551, 220.5, 290.25),
  62: (553, 0.0, 74.25),
  63: (554, 219.75, 289.25),
  64: (556, 0.0, 74.25),
  65: (558, 0.0, 74.25),
  66: (560, 0.0, 74.0),
  67: (562, 0.0, 74.25),
  68: (564, 189.0, 257.0),
  69: (566, 328.25, 398.25),
  70: (568, 294.25, 364.25),
  71: (570, 149.0, 219.0),
  72: (572, 0.0, 74.0),
  73: (574, 0.0, 74.0),
  74: (575, 256.25, 325.0),
  75: (577, 181.25, 251.25),
  76: (578, 326.5, 396.25),
  77: (580, 220.25, 290.25),
  78: (582, 0.0, 73.75),
  79: (583, 257.5, 326.75),
  80: (585, 0.0, 74.25),
  81: (586, 42.25, 112.75),
  82: (587, 0.0, 73.75),
  83: (587, 399.75, 468.0),
  84: (589, 76.5, 147.5),
  85: (590, 42.25, 111.75),
  86: (591, 0.0, 73.75),
  87: (591, 327.25, 396.75),
  88: (592, 145.75, 216.0),
  89: (593, 77.25, 147.75),
  90: (594, 186.0, 255.5),
  91: (595, 41.75, 112.0),
  92: (595, 364.0, 433.75),
  93: (596, 182.25, 251.75),
  94: (596, 431.75, 501.25),
  95: (597, 78.5, 148.75),
  96: (597, 291.25, 362.25),
  97: (598, 113.25, 183.0),
  98: (598, 296.0, 363.75),
  99: (599, 185.0, 253.75),
  100: (599, 400.0, 470.0),
  101: (600, 111.75, 181.5),
  102: (600, 361.25, 431.25),
  103: (601, 0.0, 74.0),
  104: (601, 148.5, 218.25),
  105: (601, 365.75, 434.5),
  106: (602, 0.0, 74.25),
  107: (602, 187.5, 256.5),
  108: (602, 399.75, 469.5),
  109: (603, 0.0, 74.25),
  110: (603, 184.5, 254.75),
  111: (603, 363.5, 433.5),
  112: (604, 0.0, 74.25),
  113: (604, 148.25, 218.5),
  114: (604, 329.5, 398.5),
};

/// إطارات أسماء السور لصفحة من المواضع المضمّنة، بلا انتظار
/// مضلعات منزّلة: نفس حساب الفجوة الآمن، فلا يركب إطار فوق
/// بسملة أو آية. البدايات الـ١١٤ كلها: ٣–١١٤ من الخريطة،
/// والفاتحة والبقرة من قياس صورتي الافتتاح.
///
/// صفحتا الافتتاح (قياس بكسلات الصورتين المنشورتين
/// ١٠٢٤×١٦٣٣، والصفحتان متماثلتان): حبر الاسم المطبوع بين
/// ٢٥٫٠٪ و٢٨٫٤٪ من ارتفاع الصورة، وحبر البسملة يبدأ عند
/// ٣٩٫٦٪. الإطار متمركز على الاسم المطبوع فيغطيه بخلفيته
/// الورقية ويحلّ محله بالاسم نفسه مشكولًا، وحدّه السفلي
/// حول ٣٠٫٣٪ — فوق البسملة بهامش واسع — وعرضه عرض كتلة
/// النص الوسطى نفسها (١٧٫١٪–٨٣٫٩٪) لا عرض الصورة كله،
/// فيلتحم بالصفحة كإطارات باقي السور مع نصها.
List<(int, Rect)> mushafSurahBannersForPage(int pageNum, Rect imageRect) {
  if (pageNum == 1 || pageNum == 2) {
    final textBlock = mushafPolygonDisplayRect(
      pageNum,
      imageRect.size,
      imageRect,
    );
    var height = (imageRect.height * 0.07).clamp(30.0, 56.0);
    // سقف صلب مهما صغرت الصورة: الحد السفلي لا يتجاوز
    // ٣٧٫٥٪ من الارتفاع، قبل حبر البسملة (٣٩٫٦٪) بهامش.
    final maxHeight = imageRect.height * 0.215;
    if (height > maxHeight) height = maxHeight;
    final centerY = imageRect.top + imageRect.height * 0.2675;
    return [
      (
        pageNum,
        Rect.fromLTWH(
          textBlock.left,
          centerY - height / 2,
          textBlock.width,
          height,
        ),
      ),
    ];
  }
  final banners = <(int, Rect)>[];
  final scale = imageRect.height / 548.72;
  for (final entry in kMushafSurahStartGaps.entries) {
    final (page, previousBottom, firstTop) = entry.value;
    if (page != pageNum) continue;
    final rect = mushafSurahBannerRect(
      imageRect: imageRect,
      previousVerseBottom: previousBottom == 0
          ? imageRect.top + 2
          : imageRect.top + previousBottom * scale,
      firstVerseTop: imageRect.top + firstTop * scale,
      hasBasmala: entry.key != 9,
    );
    if (rect != null) banners.add((entry.key, rect));
  }
  return banners;
}
