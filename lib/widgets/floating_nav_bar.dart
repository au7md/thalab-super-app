// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../core/design_tokens.dart';
import '../core/haptics.dart';
import '../core/motion.dart';
import '../core/locale_controller.dart';
import '../core/theme.dart';
import '../l10n/app_localizations.dart';

/// التبويب السفلي: شريط عائم بمؤشر منزلق يتحرك بسلاسة بين الأقسام الأربعة،
/// الأيقونة والاسم ظاهران دائماً (أسهل في التعلّم)، والضغط المطوّل يفتح اختصارات القسم.
///
/// تباين التبويب النشط: المقدمة [ThalabAccentPreset.onAccent] فوق تدرّج
/// [ThalabAccentPreset.primary] ← [ThalabAccentPreset.gradientEnd]،
/// فيتحقق WCAG AA (≥ 4.5:1) فوق طرفي التدرّج في كل ألوان التمييز —
/// الأبيض الثابت سابقًا كان يهبط إلى 3.23:1 فوق البرتقالي وأقل من
/// 2.8:1 فوق الأطراف الفاتحة. غير النشط أيضًا فوق AA مقابل تدرّج
/// الشريط نفسه في الوضعين. يحرس ذلك `test/floating_nav_bar_test.dart`.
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

  static const List<IconData> _icons = [
    Icons.pets_rounded,
    Icons.movie_creation_rounded,
    Icons.music_note_rounded,
    Icons.grid_view_rounded,
  ];

  /// أسماء الأقسام بلغة الواجهة؛ ولغة التطبيق المحفوظة احتياط إن
  /// غاب مندوب التوطين (اختبارات تعرض الشريط وحده) بدل نص صلب.
  static List<String> labelsOf(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
            lookupAppLocalizations(LocaleController.instance.locale.value);
    return [l10n.navRafiq, l10n.navGallery, l10n.navMusic, l10n.navMore];
  }

  /// طرفا تدرّج خلفية الشريط نفسه (لاختبار تباين غير النشط).
  static List<Color> barGradient(bool isDark) => isDark
      ? const [Color(0xFF1E2025), Color(0xFF16171B)]
      : const [Color(0xFFFFFFFF), Color(0xFFFFF8F0)];

  /// عتامة صبغة الزجاج؛ التباين العالي من النظام يعني معتمًا كاملًا
  /// (بديل تقليل الشفافية)، فلا يعتمد النص على ما يمر تحت الشريط.
  static double glassAlpha(bool isDark, {bool highContrast = false}) =>
      highContrast
          ? 1.0
          : (isDark ? ThalabGlass.tintAlphaDark : ThalabGlass.tintAlphaLight);

  /// لون أيقونة/اسم قسم غير نشط فوق [barGradient].
  static Color inactiveColor(bool isDark) =>
      isDark ? Colors.white70 : ThalabTheme.darkSlate.withValues(alpha: 0.78);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final idx = currentIndex.clamp(0, 3);
    final preset = ThemeController.instance.accent.value;
    final labels = labelsOf(context);
    final highContrast = MediaQuery.of(context).highContrast;
    final alpha = glassAlpha(isDark, highContrast: highContrast);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        ThalabSpacing.xxxl,
        0,
        ThalabSpacing.xxxl,
        ThalabSpacing.xl + bottomInset * 0.6,
      ),
      child: Container(
        // ارتفاع أدنى لا ثابت: يكبر الشريط مع تكبير النص بدل فيض الاسم.
        constraints: const BoxConstraints(minHeight: 68),
        decoration: BoxDecoration(
          borderRadius: ThalabRadius.navAll,
          boxShadow: ThalabElevation.floatingBar(preset.primary),
        ),
        // زجاج الطبقة الوظيفية: ضبابية خلفية + صبغة كثيفة + حافة لمعة،
        // والمحتوى يمر تحته. التباين العالي يلغي الضبابية والشفافية.
        child: ClipRRect(
          borderRadius: ThalabRadius.navAll,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(
              sigmaX: highContrast ? 0 : ThalabGlass.blurSigma,
              sigmaY: highContrast ? 0 : ThalabGlass.blurSigma,
            ),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    for (final c in barGradient(isDark))
                      c.withValues(alpha: alpha),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: ThalabRadius.navAll,
                border: Border.all(
                  color: Colors.white.withValues(
                    alpha: isDark
                        ? ThalabGlass.rimAlphaDark
                        : ThalabGlass.rimAlphaLight,
                  ),
                  width: 1,
                ),
              ),
              child: Stack(
                children: [
                  // المؤشر المنزلق (يحترم RTL: القسم الأول عند اليمين)
                  Positioned.fill(
                    child: AnimatedAlign(
                      duration: ThalabMotion.effective(
                          context, ThalabMotion.navIndicator),
                      curve: ThalabMotion.enter,
                      alignment: AlignmentDirectional(-1 + 2 * idx / 3, 0),
                      child: FractionallySizedBox(
                        widthFactor: 0.25,
                        heightFactor: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(ThalabSpacing.sm),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [preset.primary, preset.gradientEnd],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: ThalabRadius.cardAll,
                              boxShadow:
                                  ThalabElevation.accentGlow(preset.primary),
                            ),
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
                              child: _buildItem(
                                  context, i, isDark, preset, labels)),
                      ],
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

  Widget _buildItem(BuildContext context, int i, bool isDark,
      ThalabAccentPreset preset, List<String> labels) {
    final active = i == currentIndex;
    final color = active ? preset.onAccent : inactiveColor(isDark);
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

    Widget icon = Icon(_icons[i], color: color, size: ThalabIconSize.md);
    if (i == 0) {
      // رفيق: أثر الثعلب مع هلال صغير بلون المقدمة نفسه، فلا يهبط
      // تباينه فوق التدرّج كما كان اللون الكريمي السابق (1.88:1).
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
              color: active ? color : preset.primary,
            ),
          ),
        ],
      );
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
              padding: const EdgeInsets.symmetric(
                horizontal: ThalabSpacing.xs,
                vertical: ThalabSpacing.md,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    // تقليل الحركة: لا تكبير أصلًا، لا مجرد مدة صفر.
                    scale: active && !reduced ? 1.12 : 1.0,
                    duration:
                        ThalabMotion.effective(context, ThalabMotion.navItem),
                    curve: Curves.easeOutBack,
                    child: icon,
                  ),
                  const SizedBox(height: 3),
                  AnimatedDefaultTextStyle(
                    duration:
                        ThalabMotion.effective(context, ThalabMotion.navItem),
                    style: TextStyle(
                      color: color,
                      fontSize: ThalabType.captionLg,
                      fontWeight: active ? ThalabType.bold : ThalabType.medium,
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
