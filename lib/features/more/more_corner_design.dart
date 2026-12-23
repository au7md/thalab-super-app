// لغة تصميم أركان «المزيد» المعتمدة «لوحة حية».
//
// كل ركن في الشاشة المعتمدة يتكلم اللغة نفسها: كروت مستقلة
// مخصصة بلون خافت وأيقونة موحدة وسهم فتح في الجنب الفاضي،
// مساحات تنفس ثابتة، فاتح عاجي وليلي دافئ، وحركة هادئة
// تتوقف مع تقليل حركة النظام. هذا الملف هو المرجع الوحيد
// لهذه اللغة داخل الأركان حتى لا تتفرق الشاشات من جديد.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import '../../core/haptics.dart';

/// ألوان الأركان الخافتة المتناسقة: لكل ركن لون واحد من اللوحة
/// المشمسة، ويُشتق منه تدرج الكارت ورقعة الأيقونة في الوضعين.
abstract final class MoreCornerColors {
  static const students = ThalabPalette.orange;
  static const focus = ThalabPalette.sage;
  static const vault = ThalabPalette.emberDeep;
  static const sadaqah = ThalabPalette.sageDeep;
  static const age = ThalabPalette.goldDeep;
  static const password = ThalabPalette.ember;
  static const qr = ThalabPalette.ink;
  static const backup = ThalabPalette.clay;
  static const notes = ThalabPalette.gold;
  static const share = ThalabPalette.peach;
  static const settings = ThalabPalette.ember;
}

/// لون لون الركن كنص/أيقونة مقروء في الوضعين. ضرورة ليلية:
/// ألوان الجيب (جمر عميق) والنسخ (طيني) وQR (حبري) غامقة
/// بطبيعتها، و[ThalabPalette.readable] لا يفتّحها ليلًا فتختفي
/// الأيقونات فوق الكارت الليلي؛ هنا تُفتَّح لدرجات دافئة مقروءة
/// مع بقاء لون الكارت نفسه كما هو نهارًا وليلًا.
Color moreCornerReadable(BuildContext context, Color accent) {
  if (!ThalabPalette.isFoxAccent(context)) {
    return ThalabPalette.readable(context, accent);
  }
  if (!ThalabPalette.isDark(context)) {
    return ThalabPalette.readable(context, accent);
  }
  return switch (accent) {
    MoreCornerColors.qr => ThalabPalette.ivory,
    MoreCornerColors.vault => const Color(0xFFF5A36D),
    MoreCornerColors.backup => ThalabPalette.peach,
    _ => ThalabPalette.readable(context, accent),
  };
}

/// خلفية كارت ركن: تدرج خافت من لون الركن فوق سطح الكارت،
/// أفتح نهارًا وأدفأ ليلًا بلا قفزات لونية.
BoxDecoration moreCornerCardDecoration(
  BuildContext context, {
  required Color accent,
  double radius = ThalabRadius.xxl,
  bool emphasized = false,
}) {
  final dark = ThalabPalette.isDark(context);
  // لون ركن من عائلة الهوية يتبع لون الثيم المختار فورًا.
  // نفس لون/حد/ظل سطح البطاقة الموحّد في كل الواجهات.
  final calm = ThalabCardSurface.calmColor(context, accent);
  final base = ThalabPalette.card(context);
  return BoxDecoration(
    gradient: LinearGradient(
      begin: AlignmentDirectional.topEnd,
      end: AlignmentDirectional.bottomStart,
      colors: [
        Color.alphaBlend(calm.withValues(alpha: dark ? 0.16 : 0.11), base),
        Color.alphaBlend(calm.withValues(alpha: dark ? 0.05 : 0.03), base),
      ],
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: emphasized
          ? calm.withValues(alpha: dark ? 0.55 : 0.40)
          : Color.alphaBlend(
              calm.withValues(alpha: dark ? 0.28 : 0.20),
              ThalabPalette.border(context),
            ),
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.24 : 0.05),
        blurRadius: 14,
        offset: const Offset(0, 5),
      ),
    ],
  );
}

/// رقعة أيقونة موحدة المقاس والاستدارة لكل الأركان.
class MoreCornerIcon extends StatelessWidget {
  const MoreCornerIcon({
    super.key,
    required this.icon,
    required this.accent,
    this.size = 44,
  });

  final IconData icon;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          ThalabCardSurface.calmColor(
            context,
            accent,
          ).withValues(alpha: dark ? 0.20 : 0.14),
          ThalabPalette.card(context),
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        icon,
        size: size * 0.52,
        color: moreCornerReadable(context, accent),
      ),
    );
  }
}

/// سهم الفتح الدائري في الجنب الفاضي من الكارت، كما في التصميم
/// المعتمد. اتجاهه يتبع اتجاه النص تلقائيًا.
class MoreCornerArrow extends StatelessWidget {
  const MoreCornerArrow({super.key, required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      width: 31,
      height: 31,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ThalabPalette.card(context),
        border: Border.all(color: ThalabPalette.border(context)),
        boxShadow: [
          BoxShadow(
            color: ThalabPalette.identity(
              context,
              accent,
            ).withValues(alpha: dark ? 0.12 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(
        Icons.chevron_left_rounded,
        size: 18,
        color: moreCornerReadable(context, accent),
      ),
    );
  }
}

/// كارت ركن مستقل: أيقونة وعنوان ووصف وسهم فتح، بضغطة هادئة
/// واهتزاز نقر، ودلالة قارئ شاشة كزر واحد.
class MoreCornerCard extends StatelessWidget {
  const MoreCornerCard({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.emphasized = false,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// بديل سهم الفتح عند الحاجة (مفتاح تبديل أو قيمة).
  final Widget? trailing;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final content = Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: accent,
        emphasized: emphasized,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 14, 14),
      child: Row(
        children: [
          MoreCornerIcon(icon: icon, accent: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                    height: 1.42,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.medium,
                      color: ThalabPalette.muted(context),
                      height: ThalabType.captionLineHeight,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing ?? MoreCornerArrow(accent: accent),
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: subtitle == null ? title : '$title · $subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.xxl),
          onTap: () {
            Haptics.selectionClick();
            onTap!();
          },
          child: AnimatedScale(
            scale: 1,
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 140),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// عنوان مجموعة داخل ركن: اسم واضح وخط فاصل خافت، بلا شكليات.
class MoreCornerSectionTitle extends StatelessWidget {
  const MoreCornerSectionTitle({super.key, required this.title, this.icon});

  final String title;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 22, bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 19,
              color: ThalabPalette.readable(context, ThalabPalette.ember),
            ),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              title,
              softWrap: true,
              style: TextStyle(
                fontSize: ThalabType.title,
                fontWeight: ThalabType.heavy,
                color: ThalabPalette.text(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Divider(height: 1, color: ThalabPalette.border(context)),
          ),
        ],
      ),
    );
  }
}

/// ترويسة ركن موحدة: زر رجوع دائري وعنوان ووصف قصير،
/// واختصار اختياري في الجنب المقابل.
class MoreCornerHeader extends StatelessWidget {
  const MoreCornerHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: ThalabType.headline,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                    height: 1.25,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.medium,
                      color: ThalabPalette.muted(context),
                      height: ThalabType.captionLineHeight,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) action!,
          const SizedBox(width: 10),
          Material(
            color: ThalabPalette.card(context),
            shape: CircleBorder(
              side: BorderSide(color: ThalabPalette.border(context)),
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_forward_rounded),
              color: ThalabPalette.text(context),
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// هيكل شاشة ركن: خلفية اللوحة وترويسة وقائمة كروت بمساحات
/// تنفس ثابتة ودخول متتابع هادئ يحترم تقليل الحركة.
class MoreCornerScaffold extends StatelessWidget {
  const MoreCornerScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    required this.children,
    this.bottomBar,
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final List<Widget> children;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // شفاف: خلفية التطبيق الموحّدة خلف كل الشاشات.
      backgroundColor: Colors.transparent,
      bottomNavigationBar: bottomBar,
      body: SafeArea(
        child: Column(
          children: [
            MoreCornerHeader(title: title, subtitle: subtitle, action: action),
            Expanded(
              child: ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 28),
                children: [
                  for (var i = 0; i < children.length; i++)
                    ThalabEntrance(index: i, child: children[i]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صف إعداد داخل كارت: أيقونة موحدة وعنوان ووصف وعنصر تحكم،
/// لفصل كل إعداد في كارت مستقل بدل الالتصاق.
class MoreCornerSettingRow extends StatelessWidget {
  const MoreCornerSettingRow({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return MoreCornerCard(
      icon: icon,
      accent: accent,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      trailing: trailing ?? (onTap == null ? const SizedBox.shrink() : null),
    );
  }
}

/// فاصل تنفس ثابت بين كروت الركن.
const moreCornerGap = SizedBox(height: 12);
