// مكوّنات مشتركة لرفيق وكل الأقسام. الشاشات بتبني من هنا بدل تكرار الأشكال.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import 'tokens.dart';

/// بطاقة قياسية: سطح + خط + نصف قطر البطاقة + ظل خفيف.
///
/// لو اتبعت `kind` الكارت بياخد بصمة قسمه: تدرّج خفيف من لون القسم، حد
/// شعري بلونه، وحرف فاتح على الحرف العلوي — فالواحد يعرف نوع الكارت من
/// شكله قبل ما يقرا عنوانه، من غير ما الأقسام تتخانق على الألوان.
class ThalabCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final Color? borderColor;
  final bool elevated;
  final VoidCallback? onTap;
  final CardKind? kind;

  /// بصمة لون جاهزة لما الكارت مش تابع لنطاق ثابت (زي كارت صلاة بلونه).
  final Color? signature;

  const ThalabCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ThalabSpace.x4),
    this.radius = ThalabRadius.card,
    this.tint,
    this.borderColor,
    this.elevated = true,
    this.onTap,
    this.kind,
    this.signature,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sig = kind?.color(context) ?? signature ?? tint;
    final surface = ThalabPalette.surface(context);
    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: sig == null ? surface : null,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ??
              (sig == null
                  ? ThalabPalette.line(context)
                  : sig.withValues(alpha: dark ? 0.34 : 0.20)),
        ),
        boxShadow: elevated
            ? (sig == null
                ? ThalabShadow.card
                : ThalabShadow.signature(sig, dark: dark))
            : null,
        gradient: sig == null
            ? null
            : LinearGradient(
                begin: AlignmentDirectional.topEnd,
                end: AlignmentDirectional.bottomStart,
                // من لون القسم على السطح، مش من لون لنفسه بشفافية صفر:
                // التدرّج لشفاف أسود هو اللي بيطلّع أسطح طينية.
                colors: [
                  Color.alphaBlend(
                      sig.withValues(alpha: dark ? 0.20 : 0.13), surface),
                  Color.alphaBlend(
                      sig.withValues(alpha: dark ? 0.05 : 0.03), surface),
                ],
              ),
      ),
      child: sig == null
          ? child
          : Stack(
              children: [
                child,
                // حرف فاتح رفيع فوق: البطاقة تبان مرتفعة عن الخلفية.
                Positioned(
                  top: 0,
                  left: radius * 0.6,
                  right: radius * 0.6,
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: dark ? 0.10 : 0.55),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
    if (onTap == null) return body;
    return ThalabPressable(onTap: onTap!, child: body);
  }
}

/// ضغطة موحّدة: تصغير 0.97 في 120ms، بلا اهتزاز افتراضيًا.
class ThalabPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  const ThalabPressable({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
  });

  @override
  State<ThalabPressable> createState() => _ThalabPressableState();
}

class _ThalabPressableState extends State<ThalabPressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _set(true),
      onTapUp: widget.onTap == null ? null : (_) => _set(false),
      onTapCancel: widget.onTap == null ? null : () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1,
        duration: ThalabMotion.respect(context, ThalabMotion.fast),
        curve: ThalabMotion.standard,
        child: widget.child,
      ),
    );
  }
}

/// دخول بتتابع: تلاشي + صعود 16px، والتأخير 40ms لكل عنصر (بحد أقصى 6).
class ThalabEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final bool animate;
  const ThalabEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.animate = true,
  });

  @override
  State<ThalabEntrance> createState() => _ThalabEntranceState();
}

class _ThalabEntranceState extends State<ThalabEntrance> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    if (!widget.animate) {
      _shown = true;
      return;
    }
    Future<void>.delayed(ThalabMotion.delayFor(widget.index), () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = ThalabMotion.respect(context, ThalabMotion.enter);
    return AnimatedOpacity(
      opacity: _shown ? 1 : 0,
      duration: d,
      curve: ThalabMotion.decelerate,
      child: AnimatedSlide(
        offset: _shown ? Offset.zero : const Offset(0, 0.04),
        duration: d,
        curve: ThalabMotion.decelerate,
        child: widget.child,
      ),
    );
  }
}

/// شيبس أيقونة مربّع بحواف ناعمة.
class ThalabIconChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final Color? background;

  /// لما تكون true الشيبس بيتلوّن بالكامل بلون المجال وأيقونته تبقى بيضاء:
  /// علامة إن الحاجة دي اتخلصت، مش زينة.
  final bool filled;
  const ThalabIconChip({
    super.key,
    required this.icon,
    required this.color,
    this.size = 34,
    this.background,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? (filled ? color : color.withValues(alpha: 0.14)),
        borderRadius: BorderRadius.circular(size * 0.33),
      ),
      child: Icon(icon,
          color: filled ? ThalabPalette.on(color) : color, size: size * 0.53),
    );
  }
}

/// عنوان قسم: نص + خط رفيع يمتد للطرف. بلا إيموجي.
class ThalabSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  const ThalabSectionHeader(
    this.title, {
    super.key,
    this.trailing,
    this.padding =
        const EdgeInsets.only(top: ThalabSpace.x4, bottom: ThalabSpace.x2),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Text(title,
              style: ThalabType.h2
                  .copyWith(fontSize: 15, color: ThalabPalette.ink(context))),
          const SizedBox(width: ThalabSpace.x2),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    ThalabPalette.lineStrong(context),
                    ThalabPalette.lineStrong(context).withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: ThalabSpace.x2),
            trailing!
          ],
        ],
      ),
    );
  }
}

/// هيدر شاشة موحّد: عنوان في النص، رجوع على اليمين، أدوات على الشمال.
class ThalabScreenHeader extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  final bool showBack;
  const ThalabScreenHeader({
    super.key,
    required this.title,
    this.actions = const [],
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    // Row مش Stack: الرجوع على اليمين والأدوات على الشمال بمساحة محفوظة،
    // فالعنوان في النص ومفيش حاجة بتتقص لو الأدوات كتير.
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          if (showBack)
            IconButton(
              tooltip: 'رجوع',
              icon: Icon(Icons.arrow_forward_rounded,
                  color: ThalabPalette.ink(context)),
              onPressed: () => Navigator.maybePop(context),
            )
          else
            const SizedBox(width: 48),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ThalabType.h2.copyWith(color: ThalabPalette.ink(context)),
            ),
          ),
          if (actions.isEmpty)
            const SizedBox(width: 48)
          else
            Row(mainAxisSize: MainAxisSize.min, children: actions),
        ],
      ),
    );
  }
}

/// مبدّل ثنائي/ثلاثي موحّد (السور/الأجزاء، حبات/رقمي، المناسبات/التقويم).
class ThalabSegment extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const ThalabSegment({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ThalabPalette.surfaceSunken(context),
        borderRadius: BorderRadius.circular(ThalabRadius.inner + 2),
        border: Border.all(color: ThalabPalette.line(context)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: ThalabMotion.respect(context, ThalabMotion.base),
                  curve: ThalabMotion.standard,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: i == index
                        ? ThalabPalette.accent(context)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(ThalabRadius.inner - 2),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: ThalabType.bodySm.copyWith(
                      fontWeight: FontWeight.w800,
                      color: i == index
                          ? ThalabPalette.onAccent(context)
                          : ThalabPalette.inkSecondary(context),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// شيت سفلي موحّد: مقبض سحب، زوايا hero، عنوان، وحشوة واحدة.
/// كل شيتات رفيق بتتبني منه عشان ما يبقاش كل شيت بمقاسه.
class ThalabSheet extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget child;
  final EdgeInsetsGeometry padding;
  const ThalabSheet({
    super.key,
    this.title,
    this.subtitle,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 8, 18, 24),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ThalabPalette.surface(context),
        borderRadius: const BorderRadius.vertical(
            top: Radius.circular(ThalabRadius.hero)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(top: 8, bottom: 12),
                  decoration: BoxDecoration(
                    color: ThalabPalette.line(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (title != null)
                Text(title!,
                    style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: ThalabPalette.ink(context))),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!,
                    style: TextStyle(
                        fontSize: 11.5,
                        color: ThalabPalette.inkTertiary(context))),
              ],
              if (title != null) const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط تقدّم رفيع بلون النطاق.
class ThalabProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const ThalabProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: ThalabMotion.respect(context, ThalabMotion.hero),
        curve: ThalabMotion.decelerate,
        builder: (_, v, __) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          backgroundColor: ThalabPalette.surfaceSunken(context),
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ),
    );
  }
}

/// كبسولة صغيرة (حالة أو وسم).
class ThalabPill extends StatelessWidget {
  final String text;
  final Color color;
  final Color? background;
  const ThalabPill({
    super.key,
    required this.text,
    required this.color,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(ThalabRadius.pill),
      ),
      child: Text(text,
          style: ThalabType.label.copyWith(color: color, fontSize: 11)),
    );
  }
}

/// سطر «عنوان + قيمة» جوه بطاقة (إحصاءات).
class ThalabStatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const ThalabStatRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: ThalabType.bodySm.copyWith(
                    color: ThalabPalette.inkSecondary(context),
                    fontWeight: FontWeight.w700)),
          ),
          Text(value,
              style: ThalabType.bodySm.copyWith(
                  color: valueColor ?? ThalabPalette.ink(context),
                  fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}
