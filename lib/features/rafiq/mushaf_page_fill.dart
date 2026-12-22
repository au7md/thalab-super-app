// ملء صفحة المصحف المصوّرة لمنطقة القراءة (إصلاحات ٢ —
// المرحلة الثانية): هامش ٦px فقط من كل جهة، وتمدد رأسي لصورة
// الصفحة بسقف أمان ≤ ٦٪ حتى لا تتشوه الحروف، وما تبقى من
// المساحة يمتصه امتداد إطار بلون الورق أعلى الصفحة وأسفلها
// فيختفي الفراغ بصريًّا. لا قصّ لأي حرف أبدًا: على الشاشات
// القصيرة تُصغَّر الصفحة بنسبة أبعادها لتناسب الارتفاع.

// material_ui migration is blocked: google_fonts and
// flutter_localizations still return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// هامش منطقة الصفحة من كل جهة.
const double kMushafPageMargin = 6;

/// سقف التمدد الرأسي لصورة الصفحة فوق ارتفاعها الطبيعي.
const double kMushafPageMaxStretch = 1.06;

/// نتيجة حساب ملء الصفحة داخل منطقة متاحة.
class MushafPageFill {
  /// عرض الصفحة المعروض.
  final double width;

  /// ارتفاع الصفحة المعروض (بعد التمدد المحدود إن وجد).
  final double height;

  /// امتداد إطار الورق أعلى الصفحة (نصف الباقي).
  final double frameTop;

  /// امتداد إطار الورق أسفل الصفحة (نصف الباقي).
  final double frameBottom;

  /// نسبة التمدد الرأسي الفعلية (١ = بلا تمدد، لا تتجاوز ١٫٠٦).
  final double stretch;

  const MushafPageFill({
    required this.width,
    required this.height,
    required this.frameTop,
    required this.frameBottom,
    required this.stretch,
  });
}

/// يحسب ملء صفحة بنسبة أبعاد [imageAspectRatio] (العرض/الارتفاع)
/// داخل [area] بهامش [kMushafPageMargin] وسقف تمدد
/// [kMushafPageMaxStretch].
MushafPageFill computeMushafPageFill({
  required Size area,
  required double imageAspectRatio,
}) {
  final targetWidth = (area.width - kMushafPageMargin * 2).clamp(
    0.0,
    area.width,
  );
  final targetHeight = (area.height - kMushafPageMargin * 2).clamp(
    0.0,
    area.height,
  );
  if (targetWidth <= 0 || targetHeight <= 0 || imageAspectRatio <= 0) {
    return const MushafPageFill(
      width: 0,
      height: 0,
      frameTop: 0,
      frameBottom: 0,
      stretch: 1,
    );
  }
  final naturalHeight = targetWidth / imageAspectRatio;
  if (naturalHeight >= targetHeight) {
    // شاشة قصيرة/عريضة: الصفحة تناسب الارتفاع بنسبة أبعادها
    // دون قصّ ودون تمدد، والفراغ الجانبي بلون الورق.
    return MushafPageFill(
      width: targetHeight * imageAspectRatio,
      height: targetHeight,
      frameTop: 0,
      frameBottom: 0,
      stretch: 1,
    );
  }
  final stretchedHeight = (naturalHeight * kMushafPageMaxStretch).clamp(
    0.0,
    targetHeight,
  );
  final remainder = targetHeight - stretchedHeight;
  return MushafPageFill(
    width: targetWidth,
    height: stretchedHeight,
    frameTop: remainder / 2,
    frameBottom: remainder / 2,
    stretch: stretchedHeight / naturalHeight,
  );
}

/// يعرض [child] (صورة الصفحة) مملوءًا لمنطقته وفق
/// [computeMushafPageFill]، مع امتداد إطار بلون الورق
/// [paperColor] أعلى الصفحة وأسفلها. إن لم تُعرف نسبة أبعاد
/// الصورة بعد ([imageAspectRatio] = null، أثناء التحميل أو
/// الخطأ) يملأ الطفل المنطقة كما هي حتى لا يقفز التخطيط.
class MushafPageFillView extends StatelessWidget {
  final double? imageAspectRatio;
  final Color paperColor;

  /// حدّ هادئ حول الصفحة المصوّرة نفسها يفصل إطارها الأصلي
  /// عن امتداد الورق حولها؛ null يبقي العرض بلا حدّ كما كان.
  final Color? frameBorderColor;
  final Widget child;

  const MushafPageFillView({
    super.key,
    required this.imageAspectRatio,
    required this.paperColor,
    this.frameBorderColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final aspect = imageAspectRatio;
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = Size(constraints.maxWidth, constraints.maxHeight);
        if (aspect == null || !area.isFinite) {
          return ColoredBox(
            color: paperColor,
            child: Padding(
              padding: const EdgeInsets.all(kMushafPageMargin),
              child: SizedBox.expand(child: child),
            ),
          );
        }
        final fill = computeMushafPageFill(
          area: area,
          imageAspectRatio: aspect,
        );
        // امتداد الورق يغطي المنطقة كلها (أعلى/أسفل/جوانب)
        // بلون واحد، فلا تظهر فراغات بلون الشاشة حول الصفحة
        // على الشاشات القصيرة أو العريضة، وإطارها الأصلي كامل
        // بلا قصّ داخل حدّه الهادئ.
        return ColoredBox(
          color: paperColor,
          child: Padding(
            padding: const EdgeInsets.all(kMushafPageMargin),
            child: Column(
              children: [
                Container(
                  key: const ValueKey('mushaf-frame-top'),
                  width: double.infinity,
                  height: fill.frameTop,
                  color: paperColor,
                ),
                Center(
                  child: Container(
                    key: const ValueKey('mushaf-page-frame'),
                    width: fill.width,
                    height: fill.height,
                    decoration: frameBorderColor == null
                        ? null
                        : BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(
                              color: frameBorderColor!,
                              width: 1.4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: SizedBox.expand(
                        key: const ValueKey('mushaf-page-image-box'),
                        child: child,
                      ),
                    ),
                  ),
                ),
                Container(
                  key: const ValueKey('mushaf-frame-bottom'),
                  width: double.infinity,
                  height: fill.frameBottom,
                  color: paperColor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
