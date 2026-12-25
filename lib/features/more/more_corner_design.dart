// لغة تصميم أركان «المزيد» المعتمدة (تصور 2026-12-25).
//
// كل قسم له لون هوية واحد من [MoreCornerColors]: بطاقته في
// رئيسية «المزيد» مرسومة المشهد بلونه، وترويسة شاشته من
// الداخل ملوّنة باللون نفسه مع الثعلب في مكانه المناسب.
// كروت مستقلة، مساحات تنفس ثابتة، فاتح وليلي متناسقان،
// وحركة هادئة (طفو/نبض خفيف) تقف مع تقليل حركة النظام.
// هذا الملف هو المرجع الوحيد لهذه اللغة داخل الأقسام.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import '../../core/haptics.dart';

/// ألوان الأركان الخافتة المتناسقة: لكل ركن لون واحد من اللوحة
/// المشمسة، ويُشتق منه تدرج الكارت ورقعة الأيقونة في الوضعين.
abstract final class MoreCornerColors {
  /// كحلي المنبّه (مشهد الشروق في بطاقته).
  static const alarm = Color(0xFF46598C);

  /// أصفر الملاحظات السريعة.
  static const notes = Color(0xFFD9A514);

  /// بنفسجي خزنة الثعلب السرية.
  static const vault = Color(0xFF5B4396);

  /// ذهبي حاسبة العمر.
  static const age = Color(0xFFC98A2D);

  /// فيروزي كلمات المرور.
  static const password = Color(0xFF2C8A80);

  /// سماوي النسخ الاحتياطي.
  static const backup = Color(0xFF4A90C4);

  /// أخضر عن المطوّر.
  static const developer = Color(0xFF4A9A5C);

  static const sadaqah = ThalabPalette.sageDeep;
  static const share = ThalabPalette.peach;
  static const settings = ThalabPalette.ember;
}

/// لون الركن كنص/أيقونة مقروء في الوضعين: يُغمَّق فاتحًا
/// ويُفتَّح داكنًا مع بقاء هوية لون البطاقة نفسها.
Color moreCornerReadable(BuildContext context, Color accent) =>
    ThalabPalette.readable(context, accent);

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
          child: content,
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

/// طفو/نبض هادئ موحّد لعناصر هوية الأقسام (ثعلب الترويسة
/// وبطاقة الخزنة): إزاحة رأسية خفيفة ونبض مقاس طفيف،
/// ويقف تمامًا مع تقليل حركة النظام.
class MoreCalmFloat extends StatefulWidget {
  const MoreCalmFloat({
    super.key,
    required this.child,
    this.amplitude = 2.5,
    this.pulse = false,
    this.phase = 0,
  });

  final Widget child;
  final double amplitude;
  final bool pulse;

  /// إزاحة طور 0..1 حتى لا تتحرك العناصر المتجاورة معًا.
  final double phase;

  @override
  State<MoreCalmFloat> createState() => _MoreCalmFloatState();
}

class _MoreCalmFloatState extends State<MoreCalmFloat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2300),
  );
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduced) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.value = widget.phase.clamp(0.0, 1.0);
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduced) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Transform.translate(
          offset: Offset(0, (t - 0.5) * 2 * widget.amplitude),
          child: widget.pulse
              ? Transform.scale(scale: 1 + t * 0.035, child: child)
              : child,
        );
      },
      child: widget.child,
    );
  }
}

/// ترويسة ركن موحدة: زر رجوع دائري وعنوان ووصف قصير،
/// واختصار اختياري في الجنب المقابل. عند تمرير [accent]
/// تتلوّن الترويسة بهوية القسم (نفس لون بطاقته في «المزيد»)
/// ويحضر الثعلب اختياريًا بـ[foxAsset] في مكانه المناسب.
class MoreCornerHeader extends StatelessWidget {
  const MoreCornerHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.accent,
    this.foxAsset,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  /// لون هوية القسم؛ غيابه يبقي الترويسة محايدة كما كانت.
  final Color? accent;

  /// صورة ثعلب شفافة من assets/images/onboarding/ (اختيارية).
  final String? foxAsset;

  @override
  Widget build(BuildContext context) {
    final dark = ThalabPalette.isDark(context);
    final accent = this.accent;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
        if (foxAsset != null) ...[
          const SizedBox(width: 6),
          ExcludeSemantics(
            child: MoreCalmFloat(
              pulse: true,
              child: Image.asset(
                foxAsset!,
                width: 48,
                height: 48,
                fit: BoxFit.contain,
                cacheWidth: (48 * MediaQuery.devicePixelRatioOf(context))
                    .ceil()
                    .clamp(1, 256),
              ),
            ),
          ),
        ],
        if (action != null) action!,
        const SizedBox(width: 10),
        Material(
          color: accent == null
              ? ThalabPalette.card(context)
              : Color.alphaBlend(
                  accent.withValues(alpha: dark ? 0.30 : 0.16),
                  ThalabPalette.card(context),
                ),
          shape: CircleBorder(
            side: BorderSide(
              color: accent == null
                  ? ThalabPalette.border(context)
                  : accent.withValues(alpha: dark ? 0.45 : 0.35),
            ),
          ),
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back_rounded),
            color: accent == null
                ? ThalabPalette.text(context)
                : moreCornerReadable(context, accent),
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
      ],
    );
    if (accent == null) {
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 6),
        child: row,
      );
    }
    final calm = ThalabCardSurface.calmColor(context, accent);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 6),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              Color.alphaBlend(
                calm.withValues(alpha: dark ? 0.34 : 0.30),
                ThalabPalette.card(context),
              ),
              Color.alphaBlend(
                calm.withValues(alpha: dark ? 0.14 : 0.12),
                ThalabPalette.card(context),
              ),
            ],
          ),
          borderRadius: BorderRadius.circular(ThalabRadius.xxl),
          border: Border.all(
            color: Color.alphaBlend(
              calm.withValues(alpha: dark ? 0.40 : 0.32),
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
        ),
        child: row,
      ),
    );
  }
}

/// هيكل شاشة ركن: خلفية اللوحة وترويسة ملوّنة بهوية القسم
/// عند تمرير [accent]/[foxAsset]، وقائمة كروت بمساحات تنفس
/// ثابتة ودخول متتابع هادئ يحترم تقليل الحركة.
class MoreCornerScaffold extends StatelessWidget {
  const MoreCornerScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.accent,
    this.foxAsset,
    required this.children,
    this.bottomBar,
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final Color? accent;
  final String? foxAsset;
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
            MoreCornerHeader(
              title: title,
              subtitle: subtitle,
              action: action,
              accent: accent,
              foxAsset: foxAsset,
            ),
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
