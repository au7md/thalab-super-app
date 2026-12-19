import '../../core/arabic_text.dart';
import '../../core/locale_format.dart';
import '../../l10n/app_localizations.dart';

/// تنظيم المعرض: تجميع زمني (يوم/شهر/بدون) وترتيب الألبومات.
///
/// منطق نقي بلا photo_manager ولا Flutter، حتى يُختبر وحده:
/// الشاشة تمرّر تواريخ العناصر المعروضة (بعد الترتيب) فتحصل على
/// مجموعات بمؤشراتها، وتترجم نوع المجموعة إلى نص عبر l10n.
/// أسماء الشهور وأيام الأسبوع من ARB المشترك عبر LocaleFormat
/// (U7) بدل مصفوفات صلبة مكررة أو DateFormat غير المهيأ.

/// طريقة تجميع شبكة الوسائط. ترتيب القيم ثابت: يُحفظ المؤشر في
/// `gallery_grouping`، فلا تُعاد تسمية/ترتيب القيم الموجودة.
enum GalleryGrouping { day, month, none }

/// ترتيب بطاقات الألبومات. يُحفظ المؤشر في `gallery_album_sort`.
enum GalleryAlbumSort { countDesc, nameAsc, recentFirst }

/// نوع عنوان المجموعة الزمنية؛ النص نفسه مسؤولية الشاشة (l10n).
enum GalleryGroupKind {
  today,
  yesterday,
  dayBeforeYesterday,

  /// خلال آخر ٦ أيام (غير اليوم/أمس/أول أمس): يُعرض اسم يوم الأسبوع.
  recentWeekday,

  /// يوم أقدم (أو مستقبلي بسبب اختلاف ساعة الجهاز): تاريخ صريح.
  date,
  thisMonth,
  lastMonth,
  month,
}

/// مجموعة عناصر متتالية في القائمة المعروضة تشترك في يوم أو شهر.
class GalleryDateGroup {
  final GalleryGroupKind kind;

  /// تاريخ مرجعي للمجموعة (يوم العنصر الأول فيها) لصياغة العنوان.
  final DateTime anchor;
  final List<int> indices;

  const GalleryDateGroup(this.kind, this.anchor, this.indices);
}

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

GalleryGroupKind _dayKind(DateTime day, DateTime today) {
  // فرق تقويمي بالأيام لا بالساعات، حتى لا يعبث التوقيت الصيفي بالحدود.
  final diff = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  if (diff == 0) return GalleryGroupKind.today;
  if (diff == 1) return GalleryGroupKind.yesterday;
  if (diff == 2) return GalleryGroupKind.dayBeforeYesterday;
  if (diff > 2 && diff < 7) return GalleryGroupKind.recentWeekday;
  // الأقدم من أسبوع، والمستقبلي (diff سالب)، بتاريخ صريح لا «منذ -٣ أيام».
  return GalleryGroupKind.date;
}

GalleryGroupKind _monthKind(DateTime d, DateTime now) {
  final diff = (now.year * 12 + now.month) - (d.year * 12 + d.month);
  if (diff == 0) return GalleryGroupKind.thisMonth;
  if (diff == 1) return GalleryGroupKind.lastMonth;
  return GalleryGroupKind.month;
}

/// يجمع مؤشرات [dates] المتتالية بحسب [grouping].
///
/// يفترض أن القائمة مرتبة زمنيًا (أحدث/أقدم أولًا)؛ التجميع متتالٍ
/// فلا يدمج يومًا تكرر بعد فاصل، ولا يعيد ترتيب أي عنصر.
/// [GalleryGrouping.none] يعيد قائمة فارغة: الشاشة تعرض شبكة مسطّحة.
List<GalleryDateGroup> groupGalleryIndices(
  List<DateTime> dates,
  GalleryGrouping grouping, {
  required DateTime now,
}) {
  if (grouping == GalleryGrouping.none || dates.isEmpty) {
    return const <GalleryDateGroup>[];
  }
  final today = _dayOf(now);
  final groups = <GalleryDateGroup>[];
  Object? lastKey;
  for (var i = 0; i < dates.length; i++) {
    final d = dates[i];
    final Object key = grouping == GalleryGrouping.day
        ? (d.year, d.month, d.day)
        : (d.year, d.month);
    if (key != lastKey) {
      final kind = grouping == GalleryGrouping.day
          ? _dayKind(_dayOf(d), today)
          : _monthKind(d, now);
      groups.add(GalleryDateGroup(kind, d, <int>[]));
      lastKey = key;
    }
    groups.last.indices.add(i);
  }
  return groups;
}

/// بيانات ترتيب ألبوم واحد، منفصلة عن AssetPathEntity حتى تبقى نقية.
class GalleryAlbumSortKey {
  final String name;
  final bool isAll;
  final int count;

  /// تاريخ أحدث عنصر في الألبوم (من الغلاف)، أو null إن تعذّر.
  final DateTime? latest;

  const GalleryAlbumSortKey({
    required this.name,
    required this.isAll,
    required this.count,
    required this.latest,
  });
}

/// مؤشرات [albums] مرتبة بحسب [sort]. ألبوم «كل الوسائط» أولًا دائمًا
/// (مدخل افتراضي لا ألبوم عادي)، والتعادل يُحسم بالاسم ثم العدد حتى
/// يكون الترتيب ثابتًا لا يتقلب بين إعادة بناء وأخرى.
List<int> sortedAlbumIndices(
  List<GalleryAlbumSortKey> albums,
  GalleryAlbumSort sort,
) {
  int byName(int a, int b) =>
      normalizeArabic(albums[a].name)
          .compareTo(normalizeArabic(albums[b].name));
  final order = List<int>.generate(albums.length, (i) => i);
  order.sort((a, b) {
    final x = albums[a];
    final y = albums[b];
    if (x.isAll != y.isAll) return x.isAll ? -1 : 1;
    final primary = switch (sort) {
      GalleryAlbumSort.countDesc => y.count.compareTo(x.count),
      GalleryAlbumSort.nameAsc => byName(a, b),
      GalleryAlbumSort.recentFirst => _compareLatestDesc(x.latest, y.latest),
    };
    if (primary != 0) return primary;
    final name = byName(a, b);
    if (name != 0) return name;
    return y.count.compareTo(x.count);
  });
  return order;
}

int _compareLatestDesc(DateTime? a, DateTime? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1; // بلا تاريخ معروف: في الذيل لا في الصدر
  if (b == null) return -1;
  return b.compareTo(a);
}

/// أسماء الشهور/الأيام من ARB المشترك (LocaleFormat) لا مصفوفات
/// صلبة مكررة؛ الاستثناء الوحيد الاثنين: إملاء المعرض الأصلي
/// «الاثنين» بلا همزة، فيبقى حرفيًا بمفتاح خاص بدل «الإثنين» المشتركة.
String galleryMonthName(AppLocalizations l10n, DateTime d) =>
    LocaleFormat.monthName(l10n, d.month);

String galleryWeekdayName(AppLocalizations l10n, DateTime d) =>
    d.weekday == DateTime.monday
    ? l10n.galleryWeekdayMonday
    : LocaleFormat.weekdayName(l10n, d.weekday);

/// «5 ديسمبر» داخل السنة الحالية، و«5 ديسمبر 2025» خارجها — بأرقام
/// غربية موافقة لعدّادات المعرض الحالية.
String galleryDayMonthLabel(
  AppLocalizations l10n,
  DateTime d, {
  required DateTime now,
}) {
  final base = '${d.day} ${galleryMonthName(l10n, d)}';
  return d.year == now.year ? base : '$base ${d.year}';
}

/// «ديسمبر 2026» — عنوان مجموعة شهر ليست هذا/الماضي.
String galleryMonthYearLabel(AppLocalizations l10n, DateTime d) =>
    '${galleryMonthName(l10n, d)} ${d.year}';
