// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/design/thalab_design.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';

/// كحلي هوية المنبّه: نفس لون بطاقته في «المزيد».
const alarmAccent = MoreCornerColors.alarm;

/// برتقالي الشروق: زر الإضافة والحفظ والإيقاف.
const alarmOrange = Color(0xFFF2994A);
const alarmOrangeDeep = Color(0xFFE67E22);

LinearGradient get alarmOrangeGradient => const LinearGradient(
  begin: AlignmentDirectional.topStart,
  end: AlignmentDirectional.bottomEnd,
  colors: [Color(0xFFF6B26B), alarmOrangeDeep],
);

/// بطاقة بيضاء/كحلية واحدة تجمع صفوفًا بفواصل، كما التصور.
class AlarmCard extends StatelessWidget {
  const AlarmCard({super.key, required this.children, this.padding});
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 16),
      decoration: moreCornerCardDecoration(context, accent: alarmAccent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: ThalabPalette.border(context)),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// صف تفاصيل: بلاطة أيقونة وعنوان وقيمته الحالية ظاهرة
/// على حافة النهاية مباشرة بلا مكان فارغ محجوز بعدها؛
/// النقط ••• في الخانة الفارغة فقط، أو مفتاح تبديل
/// بجانب القيمة على الحافة نفسها.
class AlarmRow extends StatelessWidget {
  const AlarmRow({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
    this.value,
    this.onTap,
    this.onLongPress,
    this.titleColor,
  });
  final IconData icon;
  final String title;
  final Widget? trailing;

  /// القيمة الحالية مكتوبة بجانب النقط، بلا فتح الصف.
  final String? value;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final hasValue = !(value == null || value!.trim().isEmpty);
    final end = trailing ?? (hasValue ? null : const AlarmDots());
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          MoreCornerIcon(icon: icon, accent: alarmAccent, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: titleColor ?? ThalabPalette.text(context),
              ),
            ),
          ),
          if (hasValue) ...[
            Flexible(
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: ThalabPalette.muted(context),
                ),
              ),
            ),
            if (end != null) const SizedBox(width: 8),
          ],
          if (end != null) end,
        ],
      ),
    );
    if (onTap == null && onLongPress == null) return row;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(16),
      child: row,
    );
  }
}

/// عنوان مجموعة صغير فوق بطاقتها.
class AlarmSectionLabel extends StatelessWidget {
  const AlarmSectionLabel(this.title, {super.key, this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16, bottom: 8, start: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: TextStyle(
                fontSize: 12,
                color: ThalabPalette.muted(context),
              ),
            ),
        ],
      ),
    );
  }
}

/// زر برتقالي متدرج عريض: حفظ المنبّه وأنا صحيت.
class AlarmOrangeButton extends StatelessWidget {
  const AlarmOrangeButton({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: alarmOrangeGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: alarmOrange.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          // مقدمة حبر فوق التدرج البرتقالي: الأبيض كان
          // 1.8–2.9:1، والحبر فوق طرفيه فوق AA.
          foregroundColor: ThalabPalette.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
        ),
      ),
    );
  }
}

/// زر ＋ دائري برتقالي متدرج كما التطبيقات.
class AlarmPlusButton extends StatelessWidget {
  const AlarmPlusButton({super.key, required this.onPressed, this.size = 58});
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: alarmOrangeGradient,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: alarmOrange.withValues(alpha: 0.40),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: IconButton(
        onPressed: onPressed,
        // بلا تسمية كان زر الإضافة بلا اسم لقارئ الشاشة (أيقونة فقط).
        tooltip: AppLocalizations.of(context).alarmNew,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        iconSize: size * 0.52,
        constraints: BoxConstraints.tightFor(width: size, height: size),
        padding: EdgeInsets.zero,
      ),
    );
  }
}

/// نقط ••• برتقالية في دائرة هادئة: خيارات الصف أو الكارت،
/// بدل الأسهم في كل المنبّه.
class AlarmDots extends StatelessWidget {
  const AlarmDots({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: alarmOrange.withValues(alpha: dark ? 0.20 : 0.14),
      ),
      child: Icon(
        Icons.more_horiz_rounded,
        size: size * 0.62,
        color: dark ? const Color(0xFFF6B26B) : alarmOrangeDeep,
      ),
    );
  }
}
