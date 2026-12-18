import '../../core/arabic_text.dart';

/// بحث وفلترة وترتيب المعرض — منطق نقي بلا اعتماد على photo_manager،
/// حتى يُختبر مباشرة. الشاشة تحوّل كل AssetEntity إلى [GalleryMediaMeta]
/// من بيانات متاحة أصلًا بلا صلاحيات أو إضافات جديدة (الاسم، المجلد/
/// الألبوم، النوع، تاريخ الإنشاء، الأبعاد، مدة الفيديو، المفضلة).
///
/// ترتيب قيم [GallerySort] مهم: أول أربع قيم هي نفس ترتيب التفضيل
/// المحفوظ سابقًا (`gallery_sort_type`)، والجديد يُضاف في الآخر فقط.
enum GallerySort { newest, oldest, nameAsc, nameDesc, largest, longest }

enum GalleryTypeFilter { all, image, video }

enum GalleryPeriodFilter { all, today, lastWeek, thisMonth, thisYear }

enum GalleryOrientationFilter { all, portrait, landscape, square }

/// فلاتر سريعة تُركَّب مع نص البحث (و) لا بدلًا منه.
class GalleryFilter {
  final GalleryTypeFilter type;
  final GalleryPeriodFilter period;
  final GalleryOrientationFilter orientation;
  final bool favoritesOnly;

  const GalleryFilter({
    this.type = GalleryTypeFilter.all,
    this.period = GalleryPeriodFilter.all,
    this.orientation = GalleryOrientationFilter.all,
    this.favoritesOnly = false,
  });

  bool get isActive =>
      type != GalleryTypeFilter.all ||
      period != GalleryPeriodFilter.all ||
      orientation != GalleryOrientationFilter.all ||
      favoritesOnly;

  GalleryFilter copyWith({
    GalleryTypeFilter? type,
    GalleryPeriodFilter? period,
    GalleryOrientationFilter? orientation,
    bool? favoritesOnly,
  }) =>
      GalleryFilter(
        type: type ?? this.type,
        period: period ?? this.period,
        orientation: orientation ?? this.orientation,
        favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      );

  @override
  bool operator ==(Object other) =>
      other is GalleryFilter &&
      other.type == type &&
      other.period == period &&
      other.orientation == orientation &&
      other.favoritesOnly == favoritesOnly;

  @override
  int get hashCode => Object.hash(type, period, orientation, favoritesOnly);
}

/// لقطة بيانات وسيط واحد كما تحتاجها الفلترة فقط.
class GalleryMediaMeta {
  final String title;
  final String folder;
  final bool isVideo;
  final DateTime created;
  final int width;
  final int height;
  final int durationSeconds;
  final bool isFavorite;

  const GalleryMediaMeta({
    this.title = '',
    this.folder = '',
    this.isVideo = false,
    required this.created,
    this.width = 0,
    this.height = 0,
    this.durationSeconds = 0,
    this.isFavorite = false,
  });

  int get pixels => width * height;

  GalleryOrientationFilter get orientation {
    if (width <= 0 || height <= 0) return GalleryOrientationFilter.all;
    if (width == height) return GalleryOrientationFilter.square;
    return height > width
        ? GalleryOrientationFilter.portrait
        : GalleryOrientationFilter.landscape;
  }
}

// أسماء الشهور هنا كلمات بحث ثنائية اللغة (تُطابَق مهما كانت لغة
// الواجهة)، لا نص عرض — العرض من ARB عبر LocaleFormat.
const List<String> _monthsAr = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];
const List<String> _monthsEn = [
  'january',
  'february',
  'march',
  'april',
  'may',
  'june',
  'july',
  'august',
  'september',
  'october',
  'november',
  'december',
];

final RegExp _gallerySeparatorPattern = RegExp(r'[_\-./\\]+');
final RegExp _gallerySpacePattern = RegExp(r'\s+');

/// تطبيع بحث المعرض فوق [normalizeArabic]: أرقام عربية مشرقية إلى
/// غربية، وفواصل الاسم/المسار إلى مسافات حتى تنجح كلمات متعددة.
String normalizeGalleryText(String input) {
  final buf = StringBuffer();
  for (final rune in normalizeArabic(input).runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      buf.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      buf.writeCharCode(0x30 + rune - 0x06F0);
    } else if (rune == 0xD7) {
      buf.write('x'); // ×
    } else {
      buf.writeCharCode(rune);
    }
  }
  return buf
      .toString()
      .replaceAll(_gallerySeparatorPattern, ' ')
      .replaceAll(_gallerySpacePattern, ' ')
      .trim();
}

/// نص قابل للبحث يصف الوسيط بما يعرفه المستخدم عنه، لا باسمه فقط:
/// المجلد، النوع، الشهر والسنة، الأبعاد والاتجاه، المفضلة، لقطة
/// الشاشة، تعديلات الثعلب، ومدة الفيديو.
String gallerySearchHaystack(GalleryMediaMeta m, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final day = DateTime(m.created.year, m.created.month, m.created.day);
  final title = m.title.toLowerCase();
  final isScreenshot = title.contains('screenshot') ||
      title.contains('screen_shot') ||
      m.title.contains('لقطة');
  final parts = <String>[
    m.title,
    m.folder,
    if (m.isVideo) 'فيديو مقطع video' else 'صورة صور image photo',
    _monthsAr[m.created.month - 1],
    _monthsEn[m.created.month - 1],
    '${m.created.year}',
    '${m.created.day} ${m.created.month} ${m.created.year}',
    if (m.width > 0 && m.height > 0) '${m.width}x${m.height}',
    switch (m.orientation) {
      GalleryOrientationFilter.portrait => 'طولية عمودية portrait',
      GalleryOrientationFilter.landscape => 'عرضية أفقية landscape',
      GalleryOrientationFilter.square => 'مربعة square',
      GalleryOrientationFilter.all => '',
    },
    if (m.isFavorite) 'مفضلة favorite',
    if (isScreenshot) 'لقطة شاشة screenshot',
    if (m.title.startsWith('Thalab_')) 'تعديلات الثعلب thalab',
    if (m.isVideo && m.durationSeconds > 0)
      '${m.durationSeconds ~/ 60}:${(m.durationSeconds % 60).toString().padLeft(2, '0')}',
    if (day == today) 'اليوم today',
    if (day == today.subtract(const Duration(days: 1))) 'أمس yesterday',
  ];
  return normalizeGalleryText(parts.join(' '));
}

/// كل كلمة في الاستعلام يجب أن تطابق (و)، بأي ترتيب:
/// «فيديو ديسمبر»، «لقطة ٢٠٢٦»، «صور عرضية كاميرا».
bool galleryMatchesQuery(GalleryMediaMeta m, String query, {DateTime? now}) {
  final q = normalizeGalleryText(query);
  if (q.isEmpty) return true;
  final haystack = gallerySearchHaystack(m, now: now);
  return q.split(' ').every(haystack.contains);
}

bool galleryMatchesFilter(
  GalleryMediaMeta m,
  GalleryFilter f, {
  DateTime? now,
}) {
  if (f.favoritesOnly && !m.isFavorite) return false;
  switch (f.type) {
    case GalleryTypeFilter.image:
      if (m.isVideo) return false;
    case GalleryTypeFilter.video:
      if (!m.isVideo) return false;
    case GalleryTypeFilter.all:
      break;
  }
  if (f.orientation != GalleryOrientationFilter.all &&
      m.orientation != f.orientation) {
    return false;
  }
  if (f.period == GalleryPeriodFilter.all) return true;
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final day = DateTime(m.created.year, m.created.month, m.created.day);
  switch (f.period) {
    case GalleryPeriodFilter.today:
      if (day != today) return false;
    case GalleryPeriodFilter.lastWeek:
      if (day.isBefore(today.subtract(const Duration(days: 6))) ||
          day.isAfter(today)) {
        return false;
      }
    case GalleryPeriodFilter.thisMonth:
      if (m.created.year != ref.year || m.created.month != ref.month) {
        return false;
      }
    case GalleryPeriodFilter.thisYear:
      if (m.created.year != ref.year) return false;
    case GalleryPeriodFilter.all:
      break;
  }
  return true;
}

/// مقارنة ترتيب حتمية: عند التعادل الأحدث ثم الاسم، حتى لا تقفز
/// العناصر بين إعادة بناء وأخرى.
int compareGallery(GallerySort sort, GalleryMediaMeta a, GalleryMediaMeta b) {
  int primary;
  switch (sort) {
    case GallerySort.newest:
      primary = b.created.compareTo(a.created);
    case GallerySort.oldest:
      primary = a.created.compareTo(b.created);
    case GallerySort.nameAsc:
      primary = normalizeGalleryText(a.title)
          .compareTo(normalizeGalleryText(b.title));
    case GallerySort.nameDesc:
      primary = normalizeGalleryText(b.title)
          .compareTo(normalizeGalleryText(a.title));
    case GallerySort.largest:
      primary = b.pixels.compareTo(a.pixels);
    case GallerySort.longest:
      primary = b.durationSeconds.compareTo(a.durationSeconds);
  }
  if (primary != 0) return primary;
  final byDate = b.created.compareTo(a.created);
  if (byDate != 0) return byDate;
  return normalizeGalleryText(a.title).compareTo(normalizeGalleryText(b.title));
}

/// تطبيق البحث والفلتر والترتيب على أي قائمة عبر محوّل بيانات.
List<T> applyGallery<T>(
  List<T> items,
  GalleryMediaMeta Function(T) metaOf, {
  String query = '',
  GalleryFilter filter = const GalleryFilter(),
  GallerySort sort = GallerySort.newest,
  DateTime? now,
}) {
  // العنوان المطبّع يُحسب مرة لكل عنصر مارّ، لا مرتين في كل
  // مقارنة فرز (ترتيب الاسم، وكاسر تعادل التاريخ في بقية
  // الترتيبات): مكتبة بعشرة آلاف كانت تطبّع مئات آلاف المرات
  // في كل إعادة بناء. منطق المقارنة هو compareGallery نفسه.
  // الاستعلام يُطبَّع مرة واحدة لا مع كل عنصر (والمطابقة الفارغة
  // لا تبني أي نص بحث أصلًا).
  final queryTokens = normalizeGalleryText(query).split(' ')
    ..removeWhere((t) => t.isEmpty);
  final decorated = <(int, T, GalleryMediaMeta)>[];
  var index = 0;
  for (final item in items) {
    final meta = metaOf(item);
    if (galleryMatchesFilter(meta, filter, now: now) &&
        (queryTokens.isEmpty ||
            queryTokens
                .every(gallerySearchHaystack(meta, now: now).contains))) {
      decorated.add((index, item, meta));
    }
    index++;
  }
  // كسول: ترتيب الأحدث بلا تعادل تاريخ لا يطبّع أي عنوان أصلًا.
  final normTitles = <int, String>{};
  String normTitle((int, T, GalleryMediaMeta) e) =>
      normTitles.putIfAbsent(e.$1, () => normalizeGalleryText(e.$3.title));
  decorated.sort((a, b) {
    final ma = a.$3;
    final mb = b.$3;
    final primary = switch (sort) {
      GallerySort.newest => mb.created.compareTo(ma.created),
      GallerySort.oldest => ma.created.compareTo(mb.created),
      GallerySort.nameAsc => normTitle(a).compareTo(normTitle(b)),
      GallerySort.nameDesc => normTitle(b).compareTo(normTitle(a)),
      GallerySort.largest => mb.pixels.compareTo(ma.pixels),
      GallerySort.longest => mb.durationSeconds.compareTo(ma.durationSeconds),
    };
    if (primary != 0) return primary;
    final byDate = mb.created.compareTo(ma.created);
    if (byDate != 0) return byDate;
    final byTitle = normTitle(a).compareTo(normTitle(b));
    return byTitle != 0 ? byTitle : a.$1.compareTo(b.$1);
  });
  return [for (final e in decorated) e.$2];
}
