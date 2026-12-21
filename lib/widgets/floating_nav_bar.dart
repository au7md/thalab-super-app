// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/motion.dart';
import '../core/locale_controller.dart';
import '../core/theme.dart';
import '../l10n/app_localizations.dart';

/// التبويب السفلي «الدرج السفلي» المعتمد من أحمد بدل «حلقة رفيعة»
/// المرفوضة: ورقة مستديرة من الأعلى (نصف قطر 30) بمقبض سحب صغير
/// أعلى منتصفها وظل علوي هادئ، ورقعة دافئة مستديرة تنزلق بهدوء
/// خلف القسم النشط. الأسماء ظاهرة دائمًا، ورفيق برمز إسلامي
/// (قبة مسجد) بدل الثعلب، والضغط المطوّل يفتح اختصارات القسم كما كان.
///
/// تباين: اسم/أيقونة النشط بلون التمييز المضبوط على السطح فوق
/// الرقعة المركّبة على لون الدرج، وغير النشط فوق لون الدرج،
/// AA في الوضعين وكل ألوان التمييز — يحرسه
/// `test/floating_nav_bar_test.dart`.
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

  /// نصف قطر استدارة ورقة الدرج من الأعلى (كما المحاكاة المعتمدة).
  static const double drawerRadius = 30;

  /// نصف قطر استدارة رقعة النشط.
  static const double patchRadius = 19;

  /// أيقونات الأقسام: رفيق قبة مسجد، والباقي كما كان،
  /// ممتلئة للنشط ومخطّطة لغيره.
  static const List<IconData> _activeIcons = [
    Icons.mosque_rounded,
    Icons.photo_library_rounded,
    Icons.headphones_rounded,
    Icons.apps_rounded,
  ];
  static const List<IconData> _inactiveIcons = [
    Icons.mosque_outlined,
    Icons.photo_library_outlined,
    Icons.headphones_outlined,
    Icons.apps_outlined,
  ];

  /// أسماء الأقسام بلغة الواجهة؛ ولغة التطبيق المحفوظة احتياط إن
  /// غاب مندوب التوطين (اختبارات تعرض الشريط وحده) بدل نص صلب.
  static List<String> labelsOf(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        lookupAppLocalizations(LocaleController.instance.locale.value);
    return [l10n.navRafiq, l10n.navGallery, l10n.navMusic, l10n.navMore];
  }

  /// لون ورقة الدرج: سطح كارت الثيم المفعّل نفسه، فيتلون الدرج
  /// بلون الثيم المختار فاتحًا وليليًا بدل أبيض/بني ثابتين.
  static Color drawerColor(bool isDark, [ThalabAccentPreset? preset]) =>
      (preset ?? ThemeController.instance.accent.value).surfaces(isDark).card;

  /// رقعة النشط الدافئة فوق ورقة الدرج: ليلًا لمسة مشمشية
  /// هادئة 11% كما المعاينة، وفاتحًا كما كانت.
  static Color patchColor(ThalabAccentPreset preset, bool isDark) => isDark
      ? preset.darkSecondary.withValues(alpha: 0.11)
      : preset.primary.withValues(alpha: 0.12);

  /// لون مقبض السحب أعلى الدرج: حد الثيم المفعّل.
  static Color handleColor(bool isDark, [ThalabAccentPreset? preset]) =>
      (preset ?? ThemeController.instance.accent.value).surfaces(isDark).border;

  /// لون أيقونة/اسم قسم غير نشط فوق [drawerColor] (AA في الوضعين
  /// وكل الألوان): خافت سطح الثيم نفسه.
  static Color inactiveColor(bool isDark, [ThalabAccentPreset? preset]) =>
      (preset ?? ThemeController.instance.accent.value).surfaces(isDark).muted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final idx = currentIndex.clamp(0, 3);
    final preset = ThemeController.instance.accent.value;
    final labels = labelsOf(context);
    final highContrast = MediaQuery.of(context).highContrast;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: drawerColor(isDark),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(drawerRadius),
        ),
        // التباين العالي من النظام: حد علوي واضح بدل الاعتماد على الظل.
        border: highContrast
            ? Border(top: BorderSide(color: inactiveColor(isDark), width: 1.5))
            : null,
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.36)
                : const Color(0xFF5A3C14).withValues(alpha: 0.14),
            offset: const Offset(0, -10),
            blurRadius: 28,
          ),
        ],
      ),
      child: Padding(
        // حشوة المحاكاة: 9 أعلى و14 جانبًا، وسفلية لمنطقة الأمان.
        padding: EdgeInsets.fromLTRB(14, 9, 14, 10 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // مقبض السحب: زخرفة بصرية فقط، لا دلالة ولا لمس.
            ExcludeSemantics(
              child: Container(
                key: const ValueKey('navHandle'),
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: handleColor(isDark),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Stack(
              children: [
                // الرقعة عنصر واحد منزلق خلف النشط (يحترم RTL:
                // القسم الأول يمينًا)، بعرض ربع الشريط وارتفاعه كاملًا.
                Positioned.fill(
                  child: AnimatedAlign(
                    duration: ThalabMotion.effective(
                      context,
                      ThalabMotion.navIndicator,
                    ),
                    curve: ThalabMotion.enter,
                    alignment: AlignmentDirectional(-1 + 2 * idx / 3, 0),
                    child: FractionallySizedBox(
                      widthFactor: 0.25,
                      heightFactor: 1,
                      child: Container(
                        key: const ValueKey('navPatch'),
                        decoration: BoxDecoration(
                          color: patchColor(preset, isDark),
                          borderRadius: BorderRadius.circular(patchRadius),
                        ),
                      ),
                    ),
                  ),
                ),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < 4; i++)
                        Expanded(
                          child: _buildItem(context, i, isDark, preset, labels),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    int i,
    bool isDark,
    ThalabAccentPreset preset,
    List<String> labels,
  ) {
    final active = i == currentIndex;
    final iconColor = active
        ? preset.primaryIconOnSurface(isDark)
        : inactiveColor(isDark);
    final labelColor = active
        ? preset.primaryOnSurface(isDark)
        : inactiveColor(isDark);
    final reduced = ThalabMotion.reduced(context);
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);

    void handleTap() {
      Haptics.selectionClick();
      onTap(i);
    }

    void handleLongPress() {
      Haptics.mediumImpact();
      onLongPress!(i);
    }

    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            handleTap();
            return null;
          },
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) {
            handleTap();
            return null;
          },
        ),
      },
      child: Semantics(
        container: true,
        button: true,
        selected: active,
        label: labels[i],
        // يكتشف قارئ الشاشة الاختصارات بدل أن تبقى سرًا بصريًا.
        hint: onLongPress == null
            ? null
            : (l10n?.navLongPressHint ??
                  lookupAppLocalizations(LocaleController.instance.locale.value)
                      .navLongPressHint),
        onTap: handleTap,
        onLongPress: onLongPress == null ? null : handleLongPress,
        child: GestureDetector(
          // عقدة الزر الدلالية أعلاه هي المعلنة؛ عقدة GestureDetector
          // الخاصة كانت ستفصل التسمية/الحالة عن إجراءات التفعيل.
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: handleTap,
          onLongPress: onLongPress == null ? null : handleLongPress,
          child: ExcludeSemantics(
            child: Padding(
              // حشوة المحاكاة: 9 أعلى و7 أسفل، هدف لمس بعرض الربع.
              padding: const EdgeInsets.fromLTRB(2, 9, 2, 7),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    // تقليل الحركة: لا تكبير أصلًا، لا مجرد مدة صفر.
                    scale: active && !reduced ? 1.08 : 1.0,
                    duration: ThalabMotion.effective(
                      context,
                      ThalabMotion.navItem,
                    ),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      active ? _activeIcons[i] : _inactiveIcons[i],
                      color: iconColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 3),
                  AnimatedDefaultTextStyle(
                    duration: ThalabMotion.effective(
                      context,
                      ThalabMotion.navItem,
                    ),
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 12.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    ),
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
