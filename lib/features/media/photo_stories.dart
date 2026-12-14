import 'dart:convert';
import 'dart:math' as math;

import '../../core/arabic_text.dart';

/// «قصصي» (G3): عرض شرائح من ألبوم/وسم/ذكرى/مفضلة المعرض مع مقطع
/// من مكتبة الموسيقى — جسر حقيقي بين المعرض والموسيقى.
///
/// القصة تُحفظ «وصفة» لا ملفًا: مصدر بالاسم + مقطع بالعنوان/المدة +
/// إيقاع العرض. لا معرّفات MediaStore ولا مسارات جهاز في الوصفة،
/// فتُحلّ على أي جهاز بمطابقة مكتبته هو (ألبوم/وسم بالاسم، مقطع
/// بالعنوان والمدة مثل رفّ الصوتيات الطويلة). ما لا يوجد عند
/// الاستعادة يظهر في تقرير صريح ولا يُحذف صامتًا.
///
/// قرار النسخة الاحتياطية: مفتاح [photoStoriesPrefsKey] يدخل النسخة
/// عمدًا — وصفات اختارها المستخدم بأسماء ألبومات/وسوم وعناوين
/// مقاطع فقط، بلا وسائط وبلا معرّفات جهاز وبلا إحداثيات. ملاحظة
/// صادقة: اسم الوسم نفسه يخرج داخل نسخة المستخدم التي يصدّرها
/// بنفسه (الوسوم نفسها لا تدخل — قرار gallery_organize)، فعلى جهاز
/// جديد قد تشير وصفة وسم إلى وسم غير موجود بعد وتُعلن مفقودة حتى
/// يعيد المستخدم وسم صوره. مختبَر في backup_prefs_test.
///
/// صدق التصدير: العرض داخل التطبيق ومشاركة إطار مختار كصورة
/// حقيقية. لا تصدير فيديو — مرحلة لاحقة تحتاج ترميزًا وتجربة
/// جهاز، ولا يُوعد به في الواجهة.
const String photoStoriesPrefsKey = 'gallery_photo_stories_v1';

const int photoStoriesCap = 50;
const int photoStoryNameMaxLength = 60;

/// إيقاع العرض المسموح (ثوانٍ لكل صورة).
const int photoStoryIntervalMinSec = 2;
const int photoStoryIntervalMaxSec = 15;
const int photoStoryIntervalDefaultSec = 4;

/// سقف صور العرض الواحد: عرض شرائح لا أرشيف — يحمي الذاكرة
/// والمؤقّت من ألبوم بعشرة آلاف صورة، والواجهة تعلن السقف بصدق.
const int photoStorySlidesCap = 300;

int clampPhotoStoryInterval(int seconds) =>
    seconds.clamp(photoStoryIntervalMinSec, photoStoryIntervalMaxSec);

/// مصدر صور القصة. الرموز المخزّنة ثابتة لا تتغير بتغيّر الواجهة.
enum StorySourceKind {
  album('album'),
  tag('tag'),
  memory('memory'),
  favorites('favorites');

  final String code;
  const StorySourceKind(this.code);

  static StorySourceKind? fromCode(Object? raw) {
    for (final k in values) {
      if (k.code == raw) return k;
    }
    return null;
  }
}

/// مفتاح مقطع القصة: عنوان مطبّع + مدة بالثواني، بلا مسار ولا
/// معرّف جهاز — نفس فكرة مفتاح رفّ الصوتيات الطويلة.
String storyTrackKeyOf(String title, int durationSeconds) =>
    '${normalizeArabic(title.trim())}|$durationSeconds';

class PhotoStoryRecipe {
  final String id;
  final String name;
  final StorySourceKind sourceKind;

  /// اسم الألبوم/الوسم كما يعرفه المستخدم؛ فارغ للمفضلة والذكرى
  /// (الذكرى تُحسب «في مثل هذا اليوم» عند كل عرض، لا تُجمّد بتاريخ).
  final String sourceName;

  /// عنوان المقطع المعروض ومدته؛ عنوان فارغ = عرض بلا موسيقى.
  final String trackTitle;
  final int trackDurationSeconds;

  final int intervalSeconds;
  final bool shuffle;
  final int createdAtMs;

  const PhotoStoryRecipe({
    required this.id,
    required this.name,
    required this.sourceKind,
    this.sourceName = '',
    this.trackTitle = '',
    this.trackDurationSeconds = 0,
    this.intervalSeconds = photoStoryIntervalDefaultSec,
    this.shuffle = false,
    this.createdAtMs = 0,
  });

  bool get hasTrack => trackTitle.trim().isNotEmpty;
  String get trackKey => storyTrackKeyOf(trackTitle, trackDurationSeconds);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'n': name,
        'k': sourceKind.code,
        if (sourceName.isNotEmpty) 's': sourceName,
        if (hasTrack) 't': trackTitle,
        if (hasTrack) 'd': trackDurationSeconds,
        'i': intervalSeconds,
        if (shuffle) 'sh': true,
        if (createdAtMs > 0) 'c': createdAtMs,
      };

  /// فكّ متسامح: وصفة مشوّهة تُسقط وحدها ولا تُسقط القصص كلها.
  static PhotoStoryRecipe? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['n'];
    final kind = StorySourceKind.fromCode(raw['k']);
    if (id is! String || id.trim().isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    if (kind == null) return null;
    final source = raw['s'];
    final sourceName = source is String ? source.trim() : '';
    // ألبوم/وسم بلا اسم مصدر وصفة لا تُحلّ أبدًا — تُسقط بصدق.
    if ((kind == StorySourceKind.album || kind == StorySourceKind.tag) &&
        sourceName.isEmpty) {
      return null;
    }
    final track = raw['t'];
    final trackTitle = track is String ? track.trim() : '';
    final dur = raw['d'];
    final interval = raw['i'];
    final created = raw['c'];
    return PhotoStoryRecipe(
      id: id.trim(),
      name: name.trim().length > photoStoryNameMaxLength
          ? name.trim().substring(0, photoStoryNameMaxLength).trimRight()
          : name.trim(),
      sourceKind: kind,
      sourceName: sourceName,
      trackTitle: trackTitle,
      trackDurationSeconds:
          trackTitle.isEmpty || dur is! num || dur < 0 ? 0 : dur.toInt(),
      intervalSeconds: clampPhotoStoryInterval(
        interval is num ? interval.toInt() : photoStoryIntervalDefaultSec,
      ),
      shuffle: raw['sh'] == true,
      createdAtMs: created is num && created > 0 ? created.toInt() : 0,
    );
  }
}

/// فكّ قائمة الوصفات المخزّنة بتسامح كامل مع حدّ وسقف وتكرار.
List<PhotoStoryRecipe> decodePhotoStories(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const <PhotoStoryRecipe>[];
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const <PhotoStoryRecipe>[];
  }
  if (decoded is! List) return const <PhotoStoryRecipe>[];
  final out = <PhotoStoryRecipe>[];
  final seen = <String>{};
  for (final item in decoded) {
    if (out.length >= photoStoriesCap) break;
    final recipe = PhotoStoryRecipe.fromJson(item);
    if (recipe == null || !seen.add(recipe.id)) continue;
    out.add(recipe);
  }
  return out;
}

String encodePhotoStories(List<PhotoStoryRecipe> stories) =>
    jsonEncode(<Map<String, dynamic>>[for (final s in stories) s.toJson()]);

/// إضافة/استبدال وصفة مع احترام السقف: الجديد يُضاف أولًا
/// (الأحدث يظهر أولًا)، والاستبدال بنفس المعرّف يحفظ الموضع.
/// ترجع null إن امتلأ السقف بوصفة جديدة — الواجهة تعلن ذلك
/// بدل إسقاط قصة قديمة صامتًا.
List<PhotoStoryRecipe>? upsertPhotoStory(
  List<PhotoStoryRecipe> stories,
  PhotoStoryRecipe recipe,
) {
  final idx = stories.indexWhere((s) => s.id == recipe.id);
  if (idx >= 0) {
    final next = List<PhotoStoryRecipe>.of(stories);
    next[idx] = recipe;
    return next;
  }
  if (stories.length >= photoStoriesCap) return null;
  return <PhotoStoryRecipe>[recipe, ...stories];
}

List<PhotoStoryRecipe> removePhotoStory(
  List<PhotoStoryRecipe> stories,
  String id,
) =>
    stories.where((s) => s.id != id).toList();

/// نتيجة حلّ وصفة على مكتبة الجهاز الحالي: ما وُجد وما فُقد
/// صراحةً، حتى تعرض الواجهة تقريرًا صادقًا بدل عرض ناقص صامت.
class PhotoStoryResolution {
  final bool sourceFound;
  final bool trackFound;

  /// القصة بلا مقطع أصلًا لا تُعدّ فاقدة للموسيقى.
  final bool trackWanted;

  const PhotoStoryResolution({
    required this.sourceFound,
    required this.trackFound,
    required this.trackWanted,
  });

  bool get playable => sourceFound;
  bool get complete => sourceFound && (!trackWanted || trackFound);
}

/// حلّ وصفة ضد أسماء متاحة فعلًا على هذا الجهاز: ألبومات ووسوم
/// بالاسم المطبّع، ومفاتيح مقاطع [storyTrackKeyOf]. الذكرى
/// والمفضلة مصدران دائما الوجود كمفهوم (قد تكون صورهما فارغة
/// اليوم، وهذا تعلنه الشاشة بعدد الصور لا كفقد مصدر).
PhotoStoryResolution resolvePhotoStory(
  PhotoStoryRecipe recipe, {
  required Iterable<String> albumNames,
  required Iterable<String> tagNames,
  required Iterable<String> trackKeys,
}) {
  bool nameMatches(Iterable<String> names, String wanted) {
    final w = normalizeArabic(wanted.trim());
    return names.any((n) => normalizeArabic(n.trim()) == w);
  }

  final sourceFound = switch (recipe.sourceKind) {
    StorySourceKind.album => nameMatches(albumNames, recipe.sourceName),
    StorySourceKind.tag => nameMatches(tagNames, recipe.sourceName),
    StorySourceKind.memory || StorySourceKind.favorites => true,
  };
  return PhotoStoryResolution(
    sourceFound: sourceFound,
    trackFound: recipe.hasTrack && trackKeys.contains(recipe.trackKey),
    trackWanted: recipe.hasTrack,
  );
}

/// ترتيب عرض الشرائح: كما هي، أو خلط حتمي ببذرة (نفس البذرة =
/// نفس الترتيب، قابل للاختبار ولا يتغير أثناء العرض الواحد).
/// يطبّق [photoStorySlidesCap] ويعلن عبر [truncated] في النتيجة.
({List<T> slides, bool truncated}) orderStorySlides<T>(
  List<T> items, {
  required bool shuffle,
  int seed = 0,
}) {
  final truncated = items.length > photoStorySlidesCap;
  final capped =
      truncated ? items.sublist(0, photoStorySlidesCap) : List<T>.of(items);
  if (shuffle && capped.length > 1) {
    capped.shuffle(math.Random(seed));
  }
  return (slides: capped, truncated: truncated);
}

/// الفهرس التالي في العرض الدائري؛ -1 إن لا شرائح.
int nextStoryIndex(int current, int count, {bool forward = true}) {
  if (count <= 0) return -1;
  if (current < 0 || current >= count) return 0;
  return forward ? (current + 1) % count : (current - 1 + count) % count;
}
