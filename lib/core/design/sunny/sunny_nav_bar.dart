// شريط التنقل السفلي «نهاري مشمس»: شريط ثابت (مش عائم ومش زجاج)
// بأربعة عناصر، العنصر النشط ذهبي وفوقه شرطة قصيرة. أقل ارتفاع 58
// فكل عنصر بيعدّي حد اللمس 48.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'sunny_tokens.dart';

/// عنصر واحد في شريط التنقل.
@immutable
class SunnyNavItem {
  const SunnyNavItem({
    required this.icon,
    required this.label,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final bool active;
}

class SunnyNavBar extends StatelessWidget {
  const SunnyNavBar({
    super.key,
    required this.items,
    required this.onSelected,
    this.height = 58,
  });

  final List<SunnyNavItem> items;

  /// بيتنادى برقم العنصر اللي اتضغط.
  final ValueChanged<int> onSelected;

  final double height;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.edge)),
      ),
      child: Material(
        color: p.sheet,
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _SunnyNavCell(
                    item: items[i],
                    palette: p,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SunnyNavCell extends StatelessWidget {
  const _SunnyNavCell({
    required this.item,
    required this.palette,
    required this.onTap,
  });

  final SunnyNavItem item;
  final SunnyPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final color = item.active ? p.goldText : p.ink3;
    return Semantics(
      button: true,
      selected: item.active,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        splashColor: p.gold.withValues(alpha: 0.08),
        highlightColor: p.gold.withValues(alpha: 0.04),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 20,
              height: 1.5,
              margin: const EdgeInsets.only(bottom: SunnySpace.sm),
              color: item.active ? p.gold : Colors.transparent,
            ),
            Icon(item.icon, size: SunnyIcon.sm, color: color),
            const SizedBox(height: SunnySpace.xxs),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: SunnyType.label - 1.5,
                fontWeight: item.active
                    ? SunnyType.semibold
                    : SunnyType.regular,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
