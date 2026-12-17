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

/// التبويب السفلي «حلقة رفيعة ب متوازنة» المعتمد من أحمد: بلا حاوية،
/// تدرّج عاجي (داكن ليلًا) يذوب في المحتوى بلا حد قاسٍ، وحلقة 44px
/// بتعبئة خوخية خافتة وحد رفيع ونقطة صغيرة حول أيقونة النشط تنزلق
/// بهدوء بين الأقسام الأربعة. الأسماء ظاهرة دائمًا، ورفيق برمز إسلامي
/// (قبة مسجد) بدل الثعلب، والضغط المطوّل يفتح اختصارات القسم كما كان.
///
/// تباين: اسم/أيقونة النشط بلون التمييز المضبوط على السطح
/// ([ThalabAccentPreset.primaryOnSurface] للنص AA و
/// [ThalabAccentPreset.primaryIconOnSurface] للأيقونة)، وغير النشط
/// فوق طرفي التدرّج الصلبين AA في الوضعين — يحرسه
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

  /// قطر حلقة النشط ومساحة أيقونته (درجة ب متوازنة).
  static const double ringSize = 44;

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

  /// لون قاعدة التدرّج الصلب أسفل الشريط (لاختبار التباين).
  static Color baseColor(bool isDark) =>
      isDark ? const Color(0xFF211E1A) : const Color(0xFFFFFAF3);

  /// طرفا قاعدة التدرّج الصلبة (لاختبار تباين غير النشط).
  static List<Color> barGradient(bool isDark) => isDark
      ? const [Color(0xFF2B2721), Color(0xFF211E1A)]
      : const [Color(0xFFFFF7ED), Color(0xFFFFFAF3)];

  /// لون أيقونة/اسم قسم غير نشط فوق [barGradient].
  static Color inactiveColor(bool isDark) => isDark
      ? const Color(0xFFFFF7ED).withValues(alpha: 0.78)
      : ThalabTheme.darkSlate.withValues(alpha: 0.78);

  /// تعبئة الحلقة الخوخية الخافتة وحدّها الرفيع من لون التمييز.
  static Color ringFill(ThalabAccentPreset preset, bool isDark) =>
      preset.primary.withValues(alpha: isDark ? 0.20 : 0.13);
  static Color ringBorder(ThalabAccentPreset preset, bool isDark) =>
      preset.primary.withValues(alpha: isDark ? 0.65 : 0.55);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final idx = currentIndex.clamp(0, 3);
    final preset = ThemeController.instance.accent.value;
    final labels = labelsOf(context);
    final highContrast = MediaQuery.of(context).highContrast;
    final base = baseColor(isDark);

    // تدرّج بثلاث مراحل يذوب في المحتوى؛ التباين العالي من النظام
    // يعني قاعدة معتمة كاملة فلا يعتمد النص على ما يمر تحت الشريط.
    final gradient = LinearGradient(
      colors: highContrast
          ? [base, base]
          : [
              base.withValues(alpha: 0),
              base.withValues(alpha: isDark ? 0.88 : 0.82),
              base,
            ],
      stops: highContrast ? null : const [0, 0.34, 0.62],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );

    return DecoratedBox(
      decoration: BoxDecoration(gradient: gradient),
      child: Padding(
        // حشوة علوية لمنطقة ذوبان التدرّج، وسفلية لمنطقة الأمان.
        padding: EdgeInsets.fromLTRB(10, 14, 10, 8 + bottomInset),
        child: Stack(
          children: [
            // الحلقة عنصر واحد منزلق (يحترم RTL: القسم الأول يمينًا)،
            // محاذاة لأعلى حتى تستقر حول الأيقونة لا الاسم.
            Positioned.fill(
              child: AnimatedAlign(
                duration:
                    ThalabMotion.effective(context, ThalabMotion.navIndicator),
                curve: ThalabMotion.enter,
                alignment: AlignmentDirectional(-1 + 2 * idx / 3, -1),
                child: FractionallySizedBox(
                  widthFactor: 0.25,
                  child: Center(
                    child: Container(
                      key: const ValueKey('navRing'),
                      width: ringSize,
                      height: ringSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ringFill(preset, isDark),
                        border: Border.all(
                          color: ringBorder(preset, isDark),
                          width: 1.5,
                        ),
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
                        child: _buildItem(context, i, isDark, preset, labels)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, int i, bool isDark,
      ThalabAccentPreset preset, List<String> labels) {
    final active = i == currentIndex;
    final iconColor =
        active ? preset.primaryIconOnSurface(isDark) : inactiveColor(isDark);
    final labelColor =
        active ? preset.primaryOnSurface(isDark) : inactiveColor(isDark);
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: ringSize,
                  height: ringSize,
                  child: Center(
                    child: AnimatedScale(
                      // تقليل الحركة: لا تكبير أصلًا، لا مجرد مدة صفر.
                      scale: active && !reduced ? 1.08 : 1.0,
                      duration:
                          ThalabMotion.effective(context, ThalabMotion.navItem),
                      curve: Curves.easeOutBack,
                      child: Icon(
                        active ? _activeIcons[i] : _inactiveIcons[i],
                        color: iconColor,
                        size: 23,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration:
                      ThalabMotion.effective(context, ThalabMotion.navItem),
                  style: TextStyle(
                    color: labelColor,
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
                // نقطة النشط الصغيرة؛ مساحتها محجوزة دائمًا فلا يقفز
                // التخطيط عند التبديل.
                const SizedBox(height: 3),
                AnimatedScale(
                  scale: reduced ? (active ? 1.0 : 0.0) : (active ? 1.0 : 0.4),
                  duration:
                      ThalabMotion.effective(context, ThalabMotion.navItem),
                  curve: Curves.easeOut,
                  child: AnimatedOpacity(
                    opacity: active ? 1 : 0,
                    duration:
                        ThalabMotion.effective(context, ThalabMotion.navItem),
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: preset.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
