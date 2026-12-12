// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/haptics.dart';
import '../core/theme.dart';

/// التبويب السفلي: شريط عائم بمؤشر منزلق يتحرك بسلاسة بين الأقسام الأربعة،
/// الأيقونة والاسم ظاهران دائماً (أسهل في التعلّم)، والضغط المطوّل يفتح اختصارات القسم.
class ThalabFloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// ضغطة مطوّلة على قسم (لفتح اختصاراته السريعة).
  final ValueChanged<int>? onLongPress;

  const ThalabFloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.onLongPress,
  });

  static const List<String> _labels = ['رفيق', 'المعرض', 'الموسيقى', 'المزيد'];
  static const List<IconData> _icons = [
    Icons.pets_rounded,
    Icons.movie_creation_rounded,
    Icons.music_note_rounded,
    Icons.grid_view_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final idx = currentIndex.clamp(0, 3);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottomInset * 0.6),
      child: Container(
        height: 68,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [Color(0xFF1E2025), Color(0xFF16171B)]
                : const [Color(0xFFFFFFFF), Color(0xFFFFF8F0)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: ThalabTheme.foxOrange.withValues(alpha: 0.14),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
          border: Border.all(
            color: isDark ? ThalabTheme.darkBorder : Colors.white,
            width: 2,
          ),
        ),
        child: Stack(
          children: [
            // المؤشر المنزلق (يحترم RTL: القسم الأول عند اليمين)
            AnimatedAlign(
              duration: const Duration(milliseconds: 340),
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional(-1 + 2 * idx / 3, 0),
              child: FractionallySizedBox(
                widthFactor: 0.25,
                heightFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          ThalabTheme.foxOrange,
                          ThalabTheme.foxOrangeLight
                        ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: ThalabTheme.foxOrange.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(child: _buildItem(context, i, isDark)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, int i, bool isDark) {
    final active = i == currentIndex;
    final inactive =
        isDark ? Colors.white70 : ThalabTheme.darkSlate.withValues(alpha: 0.78);
    final color = active ? Colors.white : inactive;

    Widget icon = Icon(_icons[i], color: color, size: 23);
    if (i == 0) {
      // رفيق: أثر الثعلب مع هلال صغير
      icon = Stack(
        clipBehavior: Clip.none,
        children: [
          icon,
          PositionedDirectional(
            top: -4,
            end: -5,
            child: Icon(
              Icons.brightness_3_rounded,
              size: 11,
              color: active ? const Color(0xFFFFE4B5) : ThalabTheme.foxOrange,
            ),
          ),
        ],
      );
    }

    return Semantics(
      button: true,
      selected: active,
      label: _labels[i],
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.selectionClick();
          onTap(i);
        },
        onLongPress: onLongPress == null
            ? null
            : () {
                Haptics.mediumImpact();
                onLongPress!(i);
              },
        child: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: active ? 1.12 : 1.0,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutBack,
                child: icon,
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 240),
                // الستايل بيتبني من ثيم التطبيق مش من TextStyle فاضي، عشان
                // الخط يبقى نفس خط باقي الشاشة (من غير كده النص بيقع على
                // خط النظام ويبان مختلف).
                style: (Theme.of(context).textTheme.labelMedium ??
                        const TextStyle())
                    .copyWith(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
                child: Text(_labels[i], maxLines: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
