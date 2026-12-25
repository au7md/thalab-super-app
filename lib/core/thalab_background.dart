// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// خلفية التطبيق المعتمدة من أحمد (2026-12-25): صورتان مصنوعتان
/// بروح الثعلب — فاتحة «ظل ورقة على كريمي دافئ وقوس محراب باهت»
/// وليلية بنفس الفكرة والتكوين على جدار كحلي أغمق بإشعاع مخفّف —
/// حتى يتناسق الوضعان تمامًا. فوق الصورة حجاب تدرّج هادئ يحمي
/// تباين النصوص والبطاقات فلا تؤثر الخلفية على أي محتوى فوقها،
/// وتحتَها قاعدة صلبة بلون الوضع حتى لا يظهر فراغ قبل تحميل
/// الصورة أو عند فشلها. توضع خلف كل الشاشات من
/// MaterialApp.builder، والسقالات شفافة فتظهر في كل الأقسام
/// وكل الشاشات بتناسق واحد.
class ThalabBackground extends StatelessWidget {
  final Widget child;
  const ThalabBackground({super.key, required this.child});

  /// مسارا الخلفية المعتمدة لكل وضع (مضغوطتان 720×1280 WebP،
  /// أقل من 10KB للواحدة، فلا عبء على الحجم أو الأداء).
  static const lightAsset = 'assets/images/bg_light.webp';
  static const darkAsset = 'assets/images/bg_dark.webp';

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        // قاعدة صلبة بلون الوضع: لا قفزة ولا فراغ أبدًا.
        ColoredBox(
          color: dark ? const Color(0xFF0E1830) : const Color(0xFFFBF1E2),
        ),
        RepaintBoundary(
          child: Image.asset(
            dark ? darkAsset : lightAsset,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            // فك ترميز بعرض الشاشة تقريبًا لا بالحجم الكامل:
            // ذاكرة أقل وحركة أنعم، والصورة ناعمة أصلًا فلا فقد.
            cacheWidth: 720,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) =>
                const SizedBox.shrink(),
          ),
        ),
        // حجاب التدرّج: يهدّئ الصورة أكثر كلما نزلنا لمنطقة
        // البطاقات، فيبقى التباين سليمًا في الوضعين ولا تنافس
        // الخلفية المحتوى أبدًا.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? [
                      const Color(0xFF0B1428).withValues(alpha: 0.18),
                      const Color(0xFF0B1428).withValues(alpha: 0.34),
                      const Color(0xFF0B1428).withValues(alpha: 0.46),
                    ]
                  : [
                      const Color(0xFFFFF8EC).withValues(alpha: 0.10),
                      const Color(0xFFFFF8EC).withValues(alpha: 0.22),
                      const Color(0xFFFFF8EC).withValues(alpha: 0.34),
                    ],
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
        child,
      ],
    );
  }
}
