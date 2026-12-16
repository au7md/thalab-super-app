// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import 'dart:async';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'design/thalab_design.dart';
import 'fox_mascot.dart';
import 'haptics.dart';
import 'motion.dart';
import '../l10n/app_localizations.dart';
import 'locale_controller.dart';
import 'theme.dart';

/// سهم «للأمام»: أيقونات chevron تحمل matchTextDirection فتنعكس
/// تلقائيًا في RTL (يمين في الإنجليزية، يسار في العربية). تبديل
/// الأيقونة يدويًا حسب الاتجاه كان يقلبها مرتين فتظهر عكس معناها.
IconData thalabForwardChevron(BuildContext context) =>
    Icons.chevron_right_rounded;

/// سهم «للخلف/السابق» (ينعكس تلقائيًا في RTL كسابقه).
IconData thalabBackChevron(BuildContext context) => Icons.chevron_left_rounded;

/// لون النص الفرعي المتوافق مع الوضعين.
Color thalabMuted(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? ThalabTheme.darkTextMuted
        : ThalabTheme.mutedSlate;

/// أي لون هوية/فئة كنص أو أيقونة فوق سطح التطبيق: يُغمَّق في
/// الفاتح ويُفتَّح في الداكن بخطوات ثابتة حتى يجتاز 4.5:1 فوق
/// سطحي الثيم (كريمي/فحمي زمردي) بهدف 5.0 لا 4.5: الهامش
/// يغطي الأسطح الأفتح/الأغمق قليلًا (بطاقة داكنة، شارات alpha)
/// فيبقى فوق 4.5 هناك أيضًا. نفس فكرة `primaryOnSurface` في الثيم لكن
/// لألوان ثابتة خارج ألوان التمييز (فئات المعرض، أحكام المكررات).
Color thalabReadableOnSurface(Color color, {required bool isDark}) {
  final surface =
      isDark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground;
  var result = color;
  for (var i = 0; i < 24; i++) {
    final l1 = result.computeLuminance();
    final l2 = surface.computeLuminance();
    final ratio =
        (l1 > l2 ? (l1 + 0.05) / (l2 + 0.05) : (l2 + 0.05) / (l1 + 0.05));
    if (ratio >= 5.0) return result;
    result = Color.lerp(result, isDark ? Colors.white : Colors.black, 0.08)!;
  }
  return result;
}

/// لون الخطر/الحذف كنص أو أيقونة: `redAccent` الخام 3.03:1 فوق
/// الكريمي فيفشل AA للنص؛ هذا المتغير يغمّقه فاتحًا ويبقيه داكنًا.
Color thalabDangerOnSurface({required bool isDark}) =>
    thalabReadableOnSurface(Colors.redAccent, isDark: isDark);

/// لون التمييز المختار كنص/أيقونة صغيرة فوق سطح التطبيق: النسخة
/// المضبوطة التباين (≥4.5:1) لا الخام — الخام للأيقونات الكبيرة
/// والأسطح فقط (انظر docs/DESIGN_FOUNDATIONS.md).
Color thalabAccentText(BuildContext context) =>
    ThemeController.instance.accent.value
        .primaryOnSurface(Theme.of(context).brightness == Brightness.dark);

/// زجاج الطبقة الوظيفية للتحكمات العائمة فقط (مشغّل مصغّر، شريط
/// نقل عائم) — أبدًا بطاقات محتوى. صبغة كثيفة + ضبابية خلفية +
/// حافة لمعة، والتباين العالي من النظام يلغي الشفافية والضبابية
/// (معتم كامل) كبديل تقليل الشفافية المتاح في Flutter.
///
/// [dark] سطح داكن بنص فاتح (المشغّل المصغّر) فيبقى التباين
/// عاليًا في الوضعين؛ وبدونه يتبع ثيم الشاشة.
class ThalabGlassBar extends StatelessWidget {
  final Widget child;
  final bool dark;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;

  const ThalabGlassBar({
    super.key,
    required this.child,
    this.dark = false,
    this.borderRadius = ThalabRadius.xxlAll,
    this.padding = const EdgeInsets.symmetric(
      horizontal: ThalabSpacing.xl,
      vertical: ThalabSpacing.md,
    ),
  });

  /// عتامة الصبغة؛ التباين العالي يعني معتمًا كاملًا.
  static double glassAlpha(bool isDark, {bool highContrast = false}) =>
      highContrast
          ? 1.0
          : (isDark ? ThalabGlass.tintAlphaDark : ThalabGlass.tintAlphaLight);

  @override
  Widget build(BuildContext context) {
    final themeDark = Theme.of(context).brightness == Brightness.dark;
    final highContrast = MediaQuery.of(context).highContrast;
    final base = dark
        ? ThalabTheme.darkCardSurface
        : (themeDark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface);
    final alpha = glassAlpha(dark || themeDark, highContrast: highContrast);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: ThalabElevation.floatingBar(
          ThemeController.instance.accent.value.primary,
        ),
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(
            sigmaX: highContrast ? 0 : ThalabGlass.blurSigma,
            sigmaY: highContrast ? 0 : ThalabGlass.blurSigma,
          ),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: base.withValues(alpha: alpha),
              borderRadius: borderRadius,
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: (dark || themeDark)
                      ? ThalabGlass.rimAlphaDark
                      : ThalabGlass.rimAlphaLight,
                ),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// انتقال تلاشي + تكبير خفيف (للانتقال من الافتتاحية).
Route<T> fadeScaleRoute<T>(WidgetBuilder builder) {
  return PageRouteBuilder<T>(
    transitionDuration: ThalabMotion.page,
    pageBuilder: (context, _, __) => builder(context),
    transitionsBuilder: (context, anim, __, child) {
      // تقليل الحركة: ظهور فوري بلا تلاشٍ/تكبير (كان الانتقال يتجاهله).
      if (ThalabMotion.reduced(context)) return child;
      final curved = CurvedAnimation(parent: anim, curve: ThalabMotion.enter);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// يضيف ضغطة "ارتداد" لأي عنصر قابل للنقر.
///
/// دلاليًا هو زر: TalkBack وSwitch Access يعلنانه زرًا ويفعّلانه من
/// إجراء النقر الدلالي، ولوحة المفاتيح تصل إليه بالتنقل وتفعّله بـ
/// Enter/Space (ActivateIntent). بلا [semanticLabel] تُدمج نصوص [child]
/// في تسمية الزر؛ ومعه تصبح التسمية هي المعلنة وحدها (للمحتوى
/// الأيقوني/المصوّر الذي لا نص له). غياب [onTap] و[onLongPress] معًا
/// يعني زرًا معطّلًا معلنًا كذلك.
class PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool haptic;

  /// تسمية قارئ الشاشة الصريحة؛ عند غيابها تُستخرج من نصوص [child].
  final String? semanticLabel;

  /// حالة الاختيار لعناصر الاختيار (لغة/مظهر/جنس): عند تمريرها تُعلن
  /// لقارئ الشاشة («محدد»)، وغيابها يعني زرًا عاديًا بلا حالة اختيار.
  final bool? selected;

  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.95,
    this.haptic = true,
    this.semanticLabel,
    this.selected,
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _handleTap() {
    if (widget.haptic) Haptics.selectionClick();
    widget.onTap?.call();
  }

  /// تفعيل لوحة المفاتيح: النقر إن وجد، وإلا الضغط المطوّل وحده.
  void _activate() {
    if (widget.onTap != null) {
      _handleTap();
    } else {
      widget.onLongPress?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget result = Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      onTap: widget.onTap == null ? null : _handleTap,
      onLongPress: widget.onLongPress,
      child: GestureDetector(
        // عقدة الزر الدلالية أعلاه هي المعلنة؛ عقدة GestureDetector
        // الخاصة كانت ستفصل التسمية عن الزر.
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        // بلا onTap لا نركّب معالجات لمس أصلًا، وإلا ظهر إجراء نقر
        // دلالي مضلل لزر معطّل أو ضغط مطوّل فقط.
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: widget.onTap == null ? null : (_) => _set(false),
        onTapCancel: widget.onTap == null ? null : () => _set(false),
        onTap: widget.onTap == null ? null : _handleTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? widget.pressedScale : 1.0,
          duration: ThalabMotion.effective(context, ThalabMotion.press),
          curve: ThalabMotion.micro,
          // مع تسمية صريحة لا تُقرأ نصوص المحتوى مرة ثانية بجانبها.
          child: widget.semanticLabel == null
              ? widget.child
              : ExcludeSemantics(child: widget.child),
        ),
      ),
    );
    return FocusableActionDetector(
      enabled: _enabled,
      mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
      },
      child: result,
    );
  }
}

/// ظهور تدريجي مع انزلاق لأعلى بعد تأخير (لتتابع ظهور العناصر).
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset from;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = ThalabMotion.entrance,
    this.from = const Offset(0, 0.10),
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> {
  bool _show = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // سقف مركزي للتتابع: تأخيرات القوائم الطويلة (55ms×فهرس
    // ونحوها) لا تتجاوز staggerCap مهما كان موضع العنصر.
    final delay = widget.delay > ThalabMotion.staggerCap
        ? ThalabMotion.staggerCap
        : widget.delay;
    _timer = Timer(delay, () {
      if (mounted) setState(() => _show = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = ThalabMotion.reduced(context);
    final duration = ThalabMotion.effective(context, widget.duration);
    return AnimatedOpacity(
      opacity: (_show || reduced) ? 1 : 0,
      duration: duration,
      curve: ThalabMotion.micro,
      child: AnimatedSlide(
        offset: (_show || reduced) ? Offset.zero : widget.from,
        duration: duration,
        curve: ThalabMotion.enter,
        child: widget.child,
      ),
    );
  }
}

/// حالة فارغة موحّدة: الثعلب + عنوان + وصف (+ زر اختياري).
class FoxEmptyState extends StatelessWidget {
  final FoxMood mood;
  final String title;
  final String subtitle;
  final Widget? action;

  const FoxEmptyState({
    super.key,
    required this.mood,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    // قابلة للتمرير عند ضيق الارتفاع/تكبير الخط: عمود ثابت كان
    // يفيض 32px على 320×480 بخط 2× (تدقيق مرحلة 5). داخل حاوية
    // غير محدودة الارتفاع تبقى عمودًا عاديًا بلا تمرير داخلي.
    return LayoutBuilder(
      builder: (context, constraints) {
        final content = Padding(
          padding: const EdgeInsets.symmetric(horizontal: ThalabSpacing.hero),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeSlideIn(
                child: Container(
                  padding: const EdgeInsets.all(ThalabSpacing.xl),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFE3CC), Color(0xFFFFF7ED)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    border: Border.all(color: const Color(0xFFF0E4D8)),
                  ),
                  child: FoxMascot(size: 96, mood: mood),
                ),
              ),
              const SizedBox(height: ThalabSpacing.huge),
              FadeSlideIn(
                delay: ThalabMotion.stagger,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: ThalabType.title,
                    fontWeight: ThalabType.bold,
                  ),
                ),
              ),
              const SizedBox(height: ThalabSpacing.sm),
              FadeSlideIn(
                delay: ThalabMotion.stagger * 2,
                child: Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: ThalabType.body,
                    height: 1.6,
                    color: thalabMuted(context),
                  ),
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: ThalabSpacing.xxxl),
                FadeSlideIn(delay: ThalabMotion.stagger * 3, child: action!),
              ],
            ],
          ),
        );
        if (!constraints.hasBoundedHeight) return content;
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: content),
          ),
        );
      },
    );
  }
}

/// حالة تحميل موحدة: مؤشر بلون التمييز + نص اختياري، بدل مؤشرات عارية
/// مبعثرة في كل شاشة.
class ThalabLoading extends StatelessWidget {
  final String? label;

  const ThalabLoading({super.key, this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // معلنة لقارئ الشاشة كمنطقة حية بنصها؛ المؤشر بلون أيقونة آمن
    // التباين (الخام يهبط بالبنفسجي الداكن تحت 3:1 فوق البطاقة).
    return Semantics(
      liveRegion: true,
      label: label,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: ThemeController.instance.accent.value
                  .primaryIconOnSurface(isDark),
            ),
            if (label != null) ...[
              const SizedBox(height: ThalabSpacing.xxxl),
              ExcludeSemantics(
                child: Text(
                  label!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: ThalabType.body,
                    color: thalabMuted(context),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// حالة خطأ موحدة: الثعلب + رسالة + زر إعادة محاولة اختياري.
class FoxErrorState extends StatelessWidget {
  /// عنوان صريح؛ غيابه يعني عنوان الخطأ العام بلغة الواجهة.
  final String? title;
  final String subtitle;
  final VoidCallback? onRetry;

  const FoxErrorState({
    super.key,
    this.title,
    required this.subtitle,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    // احتياط لغة التطبيق المحفوظة إن غاب مندوب التوطين (اختبارات
    // تعرض الحالة وحدها) بدل نص عربي صلب.
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
            lookupAppLocalizations(LocaleController.instance.locale.value);
    return FoxEmptyState(
      mood: FoxMood.sleepy,
      title: title ?? l10n.commonErrorTitle,
      subtitle: subtitle,
      action: onRetry == null
          ? null
          : ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.commonRetry),
            ),
    );
  }
}

/// تنبيه قصير موحّد (بدل دوال _toast المكررة في الشاشات).
void thalabToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
