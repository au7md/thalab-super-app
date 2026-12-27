// منطق سقف فك صور العارض (GAL-06) — نقي قابل للاختبار.
//
// العارض كان يفك الصورة الأصلية كاملة مع الجيران الذين يبنيهم
// PageView، فصورة 108 ميغابكسل تستهلك ~430MB مفكوكة وحدها.
// هنا: الفك بمقاس الشاشة الفيزيائي للعرض والجيران، وترقية
// طبقة الفك مع التكبير الفعلي للصفحة النشطة فقط، بسقف صلب
// للبكسلات والأبعاد حتى أقصى تكبير لا يعيد خطر OOM.

import 'dart:math' as math;

/// أقصى بكسلات مفكوكة لصورة واحدة (~80MB RGBA) ولو عند أقصى
/// تكبير لصورة ضخمة؛ العرض العادي والجار أقل من ذلك بكثير.
const int viewerDecodeMaxPixels = 20 * 1000 * 1000;

/// أقصى بُعد مفكوك؛ فوقه قد ترفض وحدات GPU النسيج أصلًا.
const int viewerDecodeMaxDimension = 8192;

/// طبقة فك التكبير: درجات ثابتة حتى لا يعاد الفك مع كل إطار
/// قرص، وكل درجة لا تقل عن التكبير الحالي فلا فقد حدة.
double viewerZoomDecodeTier(double scale) {
  if (scale <= 1.02) return 1;
  for (final tier in const [1.5, 2.0, 3.0, 4.0, 6.0]) {
    if (scale <= tier) return tier;
  }
  return 6;
}

/// مقاس الفك المستهدف لصورة العارض مع الحفاظ على نسبة الأبعاد.
///
/// [sourceWidth]/[sourceHeight] أبعاد الأصل الموجهة (orientated)
/// أو صفر إن جهلت. الجار ([isActivePage] false) يبقى دائمًا
/// بمقاس الشاشة مهما كانت حالة تكبيره المحفوظة، والصفحة
/// النشطة تترقى طبقتها مع [zoomScale]. لا تكبير فك فوق الأصل.
({int width, int height}) viewerDecodeSize({
  required int sourceWidth,
  required int sourceHeight,
  required double viewportWidthPx,
  required double viewportHeightPx,
  required double zoomScale,
  required bool isActivePage,
}) {
  final tier = isActivePage ? viewerZoomDecodeTier(zoomScale) : 1.0;
  final boxW = math.max(1.0, viewportWidthPx) * tier;
  final boxH = math.max(1.0, viewportHeightPx) * tier;

  double w;
  double h;
  if (sourceWidth > 0 && sourceHeight > 0) {
    final fit = math.min(
      1.0,
      math.min(boxW / sourceWidth, boxH / sourceHeight),
    );
    w = sourceWidth * fit;
    h = sourceHeight * fit;
  } else {
    // أبعاد مجهولة: صندوق الشاشة نفسه، وسياسة fit في محرك
    // الفك تحفظ نسبة الأبعاد الحقيقية داخل الصندوق.
    w = boxW;
    h = boxH;
  }

  var capped = false;
  final longest = math.max(w, h);
  if (longest > viewerDecodeMaxDimension) {
    final s = viewerDecodeMaxDimension / longest;
    w *= s;
    h *= s;
    capped = true;
  }
  if (w * h > viewerDecodeMaxPixels) {
    final s = math.sqrt(viewerDecodeMaxPixels / (w * h));
    w *= s;
    h *= s;
    capped = true;
  }

  // عند السقف نقصّ لأسفل حتى لا يتجاوز التقريب السقف نفسه.
  int dim(double v) => math.max(1, capped ? v.floor() : v.round());
  return (width: dim(w), height: dim(h));
}
