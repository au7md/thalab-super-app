// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/design/thalab_design.dart';
import '../core/fox_mascot.dart';
import '../core/ui_kit.dart';

/// اختصار سريع واحد في ورقة الضغط المطوّل على قسم بشريط التنقل.
class NavQuickAction {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const NavQuickAction(this.label, this.icon, this.color, this.onTap);
}

/// ورقة الاختصارات السريعة (ضغطة مطوّلة على أي قسم في الشريط السفلي).
class QuickActionsSheet extends StatelessWidget {
  final String title;
  final FoxMood mood;
  final List<NavQuickAction> actions;
  final ValueChanged<NavQuickAction> onPick;

  const QuickActionsSheet({
    super.key,
    required this.title,
    required this.mood,
    required this.actions,
    required this.onPick,
  });

  /// لون الأيقونة فوق خلفيتها الملوّنة الخفيفة (12% من لونها فوق
  /// البطاقة): يُغمَّق في الفاتح ويُفتَّح في الداكن حتى يتجاوز
  /// تباين العناصر الرسومية 3:1 في الوضعين — الألوان الخام كانت
  /// تهبط إلى 1.96:1 (كهرماني فاتح) و2.21:1 (بنفسجي داكن).
  static Color iconColor(Color color, bool isDark) => isDark
      ? Color.lerp(color, Colors.white, 0.38)!
      : Color.lerp(color, Colors.black, 0.22)!;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      margin: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottom),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: ThalabRadius.sheetAll,
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // مقبض السحب والثعلب زخرفة؛ العنوان هو المعلن كعنوان.
            ExcludeSemantics(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ExcludeSemantics(
                  child: FoxMascot(size: 40, mood: mood, showBadge: false),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, c) {
                final w = (c.maxWidth - 20) / 3;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final a in actions)
                      SizedBox(
                        width: w,
                        child: PressableScale(
                          semanticLabel: a.label,
                          onTap: () => onPick(a),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 76),
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 6,
                            ),
                            decoration: BoxDecoration(
                              color: a.color.withValues(alpha: 0.12),
                              borderRadius: ThalabRadius.xlAll,
                              border: Border.all(
                                color: a.color.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  a.icon,
                                  color: iconColor(a.color, isDark),
                                  size: ThalabIconSize.lg,
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  a.label,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
