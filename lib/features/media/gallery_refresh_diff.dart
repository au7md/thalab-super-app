/// تحديث المعرض الصامت التفاضلي (GAL-04، تدقيق 2026-12-27).
///
/// كان كل تحديث صامت (تغير وسائط، حفظ، حذف، سحب للتحديث)
/// يجلب كل المحمل دفعة واحدة: مكتبة محملة 20 ألفًا تُجلب
/// كاملة عند كل تغير. هنا تحسم نافذة رأس صغيرة وفرق الإجمالي
/// الحالات الشائعة بلا جلب كامل:
/// - إجمالي ثابت ورأس مطابق: لا تغير، القائمة بهويتها كما هي.
/// - زيادة والرأس الجديد يبدأ بالجديد ثم يطابق الرأس القديم:
///   إلحاق الجديد فقط فوق المحمل.
/// - نقصان: حذف يُلصق من القائمة المحملة ببحث ثنائي بمجسات
///   مفردة (عنصر واحد لكل مجس) لا بجلب المكتبة.
/// وأي التباس — إضافة ليست في الرأس، رأس متغير بلا فرق،
/// محمل صغير أصلًا — يرجع للجلب الكامل القديم كما هو،
/// فلا نتيجة ناقصة بصمت.
const int galleryHeadWindowSize = 240;

enum GalleryDiffAction { unchanged, prepend, spliceDeleted, refetch }

/// خطة التحديث من فرق الإجمالي ونافذة الرأس وحدها.
/// [newHeadIds] طولها نافذة الرأس زائد الزيادة إن وجدت.
GalleryDiffAction galleryPlanRefresh({
  required int oldTotal,
  required int newTotal,
  required int loaded,
  required List<String> oldHeadIds,
  required List<String> newHeadIds,
}) {
  // محمل بحجم النافذة أو أقل: الجلب القديم رخيص، لا تفاضلي.
  if (loaded <= galleryHeadWindowSize || oldHeadIds.isEmpty) {
    return GalleryDiffAction.refetch;
  }
  final delta = newTotal - oldTotal;
  if (delta == 0) {
    return _idsEqual(oldHeadIds, newHeadIds)
        ? GalleryDiffAction.unchanged
        : GalleryDiffAction.refetch;
  }
  if (delta > 0) {
    // زيادة ضخمة دفعة واحدة (استيراد جماعي): الجلب القديم
    // بسقفه المحمل أرخص من نافذة رأس عملاقة.
    if (delta > galleryHeadWindowSize * 8) return GalleryDiffAction.refetch;
    if (newHeadIds.length < delta + oldHeadIds.length) {
      return GalleryDiffAction.refetch;
    }
    for (var i = 0; i < oldHeadIds.length; i++) {
      if (newHeadIds[delta + i] != oldHeadIds[i]) {
        return GalleryDiffAction.refetch;
      }
    }
    return GalleryDiffAction.prepend;
  }
  return GalleryDiffAction.spliceDeleted;
}

bool _idsEqual(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// مجس مفرد: معرّف العنصر عند [index] في الترتيب الجديد،
/// أو null إن كان خارج الإجمالي الجديد.
typedef GalleryIdProbe = Future<String?> Function(int index);

/// لصق الحذوف من [oldIds] (المحمل الحالي بترتيبه) بلا جلب
/// المكتبة: بحث ثنائي عن أول موضع يختلف فيه الترتيب الجديد
/// عن المحمل — المعرّفات فريدة فالمطابقة بادئة ثم اختلاف
/// دائم — وحذف العنصر عند ذلك الموضع، وتكرار بعدد النقصان.
/// حذف خارج المحمل يترك القائمة كما هي، وحذف ذيلها يقلّمها
/// للإجمالي الجديد. يعيد null عند تجاوز سقف المجسات أو أي
/// التباس، فيرجع النداء للجلب الكامل القديم.
Future<List<String>?> gallerySpliceDeleted({
  required List<String> oldIds,
  required int oldTotal,
  required int newTotal,
  required GalleryIdProbe probe,
  int maxProbes = 96,
}) async {
  var remaining = oldTotal - newTotal;
  if (remaining <= 0) return null;
  final ids = [...oldIds];
  var probes = 0;
  Future<String?> countedProbe(int i) async {
    probes++;
    return probe(i);
  }

  while (remaining > 0) {
    if (probes > maxProbes) return null;
    // أول اختلاف في [0, hi]: ما قبل hi يطابق أو لا.
    final hi = ids.length < newTotal ? ids.length : newTotal;
    var lo = 0;
    var end = hi;
    while (lo < end) {
      final mid = (lo + end) ~/ 2;
      if (await countedProbe(mid) == ids[mid]) {
        lo = mid + 1;
      } else {
        end = mid;
      }
      if (probes > maxProbes) return null;
    }
    if (lo >= hi) {
      // البادئة كلها مطابقة: الحذوف خارج المحمل، أو ذيله
      // بعد الإجمالي الجديد فيُقلَّم.
      if (ids.length > newTotal) ids.length = newTotal;
      break;
    }
    ids.removeAt(lo);
    remaining--;
  }
  return ids;
}
