import 'dart:math' as math;

/// أحجام صفحات تحميل المعرض (GAL-03، تدقيق 2026-12-27).
///
/// صفحة التمرير صغيرة عمدًا: أول رسم سريع وجلب خفيف عند الاقتراب
/// من نهاية الشبكة. أما التحميل الكلي — فرز غير «الأحدث» أو فلترة
/// أو وسوم أو ذكريات، حيث لا تكتمل النتيجة إلا بالمكتبة كلها —
/// فكان يمشي بصفحات التمرير نفسها: مكتبة 20 ألفًا نحو 84 جلبًا
/// و84 إعادة بناء كاملة للشبكة. صفحته أكبر بكثير فتنخفض الجلبات
/// وإعادات البناء إلى نحو العُشر، وتبقى كل دفعة محدودة الحجم
/// حتى لا يتحول جلب واحد ضخم إلى تجميد أو ذروة ذاكرة.
const int galleryScrollPageSize = 240;
const int galleryBulkPageSize = 2000;

/// نهاية الصفحة التالية: لا تتجاوز الإجمالي ولا ترجع للخلف.
int galleryNextPageEnd({
  required int have,
  required int total,
  required int pageSize,
}) {
  if (have >= total) return total;
  return math.min(total, have + pageSize);
}

/// نهايات صفحات التحميل الكلي من [have] حتى [total] بالترتيب،
/// فارغة إن كان المحمل مكتملًا أصلًا.
List<int> galleryBulkPageEnds({required int have, required int total}) {
  final ends = <int>[];
  var cursor = have;
  while (cursor < total) {
    cursor = galleryNextPageEnd(
      have: cursor,
      total: total,
      pageSize: galleryBulkPageSize,
    );
    ends.add(cursor);
  }
  return ends;
}
