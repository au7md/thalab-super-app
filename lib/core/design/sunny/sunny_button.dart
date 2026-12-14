// زر «نهاري مشمس» بثلاث نكهات: ذهبي (الإجراء الأساسي)، محيط
// (إجراء ثانوي)، ونص (إجراء خفيف). أقل ارتفاع 48 دايمًا.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'sunny_tokens.dart';

enum SunnyButtonTone {
  /// تدرّج ذهبي ونص زيتوني غامق: الإجراء الأساسي في الشاشة.
  gold,

  /// حافة ذهبية وخلفية شفافة: إجراء ثانوي.
  outline,

  /// نص ذهبي بلا خلفية: إجراء خفيف أو رابط.
  text,
}

class SunnyButton extends StatelessWidget {
  const SunnyButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.tone = SunnyButtonTone.gold,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final SunnyButtonTone tone;

  /// ياخد عرض الشاشة المتاح.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    final enabled = onPressed != null;
    var foreground = p.ink;
    Color? background = Colors.transparent;
    Gradient? gradient;
    Color? borderColor = p.edge;
    switch (tone) {
      case SunnyButtonTone.gold:
        foreground = p.onGold;
        background = null;
        gradient = p.goldGradient;
        borderColor = p.goldDeep;
      case SunnyButtonTone.outline:
        foreground = p.ink;
        background = Colors.transparent;
        gradient = null;
        borderColor = p.edge;
      case SunnyButtonTone.text:
        foreground = p.goldText;
        background = Colors.transparent;
        gradient = null;
        borderColor = null;
    }
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: SunnyIcon.sm, color: foreground),
          const SizedBox(width: SunnySpace.md),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: SunnyType.bodyLg,
              fontWeight: SunnyType.semibold,
              color: foreground,
            ),
          ),
        ),
      ],
    );
    final button = Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Container(
        constraints: const BoxConstraints(minHeight: SunnyTouch.min),
        padding: const EdgeInsets.symmetric(
          horizontal: SunnySpace.xxl,
          vertical: SunnySpace.lg,
        ),
        decoration: BoxDecoration(
          color: background,
          gradient: gradient,
          borderRadius: SunnyRadius.chipAll,
          border: borderColor == null ? null : Border.all(color: borderColor),
          boxShadow: tone == SunnyButtonTone.gold && enabled
              ? SunnyElevation.soft(p)
              : null,
        ),
        child: content,
      ),
    );
    if (!enabled) {
      return Semantics(
        button: true,
        enabled: false,
        label: label,
        child: button,
      );
    }
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: SunnyRadius.chipAll,
        child: InkWell(
          borderRadius: SunnyRadius.chipAll,
          onTap: onPressed,
          splashColor: p.gold.withValues(alpha: 0.10),
          highlightColor: p.gold.withValues(alpha: 0.05),
          child: button,
        ),
      ),
    );
  }
}
