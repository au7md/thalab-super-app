// نظام تصميم ثعلب الموحّد: المصدر الوحيد للتوكنز واللوحات.
//
// قبل التوحيد كانت الهوية المشمسة نفسها مكررة في خمسة ملفات
// (gallery_sunny / music_sunny / more_sunny / fox_brand ولوحة
// RafiqV6) زائد sunny_tokens وdesign_tokens. كلها الآن هنا بنفس
// القيم حرفيًا — لا إعادة تصميم ولا تغيير لون — والأسماء القديمة
// باقية كأسماء مستعارة (typedef) حتى لا تتغير مواقع الاستعمال.
//
// المحتويات:
//  1. [ThalabPalette] — اللوحة المشمسة المعتمدة (برتقالي/جمر/عاجي/
//     حبر/مريمية/ذهبي هادئ، وليلي دافئ) + الدخول المتتابع.
//  2. [FoxBrand] — لوحات الأقسام الأربعة من هوية الشعار.
//  3. رموز Thalab* العامة: مسافات وزوايا وطباعة وظلال ولمس وزجاج.
//
// طبقة «نهاري مشمس» الزيتونية (SunnyPalette ومكونات sunny/ الثمانية)
// حُذفت في إعادة التأسيس: لم تستعملها أي شاشة قط.
//
// القاعدة: مفيش لون خام جديد في أي ويدجت؛ كل لون أو تدرّج أو ظل
// يجي من هنا، عشان تغيير الهوية يبقى في ملف واحد.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// اللوحة المشمسة الموحّدة لكل الأقسام (التصور البصري الكامل):
/// برتقالي وجمر وعاجي وحبر ومريمية وذهبي هادئ، وليلي دافئ بدل
/// البنفسجي والأزرق والزمردي والوردي والأسود البارد.
///
/// قواعد التباين المحسوبة والمختبَرة: الحبر فوق البرتقالي
/// 5.91:1 وفوق الخوخي 7.19:1، والعاجي فوق الجمر 5.41:1،
/// و[goldDeep] فوق العاجي 5.57:1، و[sageDeep] فوق العاجي
/// 9.27:1. البرتقالي والمريمية والذهبي الخام لا تحمل نصًا
/// صغيرًا فوق العاجي أبدًا؛ تُستخدم خلفياتٍ بمقدمة حبر أو
/// أيقوناتٍ كبيرة، والنص الصغير بلون [readable].
abstract final class ThalabPalette {
  static const orange = Color(0xFFF36B21);
  static const ember = Color(0xFFB83A18);
  static const emberDeep = Color(0xFF8A2E14);
  static const clay = Color(0xFF9A4A2F);
  static const peach = Color(0xFFF18A3C);
  static const ivory = Color(0xFFFFF7ED);
  static const cardLight = Color(0xFFFFFFFF);
  static const ink = Color(0xFF191714);
  static const sage = Color(0xFF78836A);
  static const sageDeep = Color(0xFF3E4636);
  static const gold = Color(0xFFD59A2A);
  static const goldDeep = Color(0xFF8A5A12);

  // الوضع الداكن الهادئ المعتمد (معاينة thalab-dark-widgets-splash):
  // أسطح داكنة ناعمة بين #12100E و#211C18، لمسة مشمشي خفيفة
  // بشفافية 6–11% فقط، نشط بني دافئ، حدود فاتحة شفافة، وظلال
  // سوداء هادئة — بلا برتقالي صارخ ولا توهّج يوجع العين ليلًا.
  // الفاتح كما هو (تدرّج سماوي) لم يتغير.
  static const night = Color(0xFF12100E);
  static const nightCard = Color(0xFF1E1915);
  static const nightSoft = Color(0xFF211C18);
  static const nightText = Color(0xFFF2EBE2);
  static const apricot = Color(0xFFD9A06B);
  static const apricotLight = Color(0xFFE0AA74);
  static const warmBrown = Color(0xFF8A5A33);
  static const warmBrownLight = Color(0xFFA06A3C);
  static const mutedLight = Color(0xFF65594D);
  static const mutedDark = Color(0xFFB8AA99);
  static const borderLight = Color(0xFFF0E4D8);

  /// حد داكن فاتح شفاف (عاجي 10%) يذوب فوق أي سطح ليلي بدل
  /// خط بني صلب؛ مركّبًا فوق البطاقة يعطي نحو #342E29.
  static const borderDark = Color(0x1AFFEEDC);

  // أسماء رفيق التاريخية (كانت لوحة RafiqV6): القيم مشمسة،
  // والأسماء باقية حتى لا تتغير مواقع استعمالها.
  static const cream = ivory;
  static const purple = ember;
  static const purpleLight = orange;
  static const navy = ember;
  static const navyEnd = peach;

  /// تدرّج بطل نصي آمن: برتقالي ← خوخي، والحبر فوق طرفيه
  /// يجتاز 4.5:1 (5.91 و7.19).
  static const heroTextGradient = LinearGradient(
    colors: [orange, peach],
    begin: AlignmentDirectional.topEnd,
    end: AlignmentDirectional.bottomStart,
  );

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// أسطح الثيم المفعّل (مشتقة من لون التمييز المختار) إن وُجدت
  /// في الثيم، وإلا الأسطح المشمسة الثابتة — فتتلون الخلفية
  /// والكروت والحدود والنصوص كلها بلون الثيم لا عناصر صغيرة فقط.
  static ThalabSurfaces? surfacesOf(BuildContext context) =>
      Theme.of(context).extension<ThalabSurfaces>();

  static Color background(BuildContext context) =>
      surfacesOf(context)?.background ?? (isDark(context) ? night : ivory);

  static Color card(BuildContext context) =>
      surfacesOf(context)?.card ?? (isDark(context) ? nightCard : cardLight);

  static Color border(BuildContext context) =>
      surfacesOf(context)?.border ??
      (isDark(context) ? borderDark : borderLight);

  static Color text(BuildContext context) =>
      surfacesOf(context)?.text ?? (isDark(context) ? nightText : ink);

  static Color muted(BuildContext context) =>
      surfacesOf(context)?.muted ?? (isDark(context) ? mutedDark : mutedLight);

  /// تدرّج البطل بلون الثيم المفعّل ومقدمته المقروءة فوق طرفيه.
  static LinearGradient heroGradient(BuildContext context) =>
      surfacesOf(context)?.heroGradient ?? heroTextGradient;

  static Color onHero(BuildContext context) =>
      surfacesOf(context)?.onHero ?? ink;

  /// لون الثيم المختار نفسه للعناصر التفاعلية (زر/محدَّد/أيقونة
  /// شريط/تقدم) بدل البرتقالي الثابت، ومقدمته الآمنة فوقه.
  static Color accent(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  static Color onAccent(BuildContext context) =>
      Theme.of(context).colorScheme.onPrimary;

  /// لون الثيم كأيقونة/نص صغير فوق سطح: الخام قد يهبط تحت
  /// 3:1 داكنًا مع الأزرق/البنفسجي/القرمزي، فهذا مضمون التباين.
  static Color accentIcon(BuildContext context) =>
      readable(context, accent(context));

  /// لون فئة/شارة قابل للقراءة نصًا صغيرًا في الوضعين. الألوان
  /// المشمسة المعروفة لها بدائل مدروسة، وأي لون آخر (لون الثيم
  /// المختار مثلًا) يُغمَّق فاتحًا ويُفتَّح داكنًا حتى يجتاز
  /// 4.5:1 فوق خلفية الثيم، فلا يفشل البرتقالي/الزمردي الخام.
  static Color readable(BuildContext context, Color sunny) {
    final known = switch (sunny) {
      // ليلًا المشمشي الهادئ بدل الخوخي/الجمر الصارخين:
      // apricotLight فوق البطاقة 8.4:1 وapricot فوقها 7.6:1.
      orange => isDark(context) ? apricotLight : ember,
      peach => isDark(context) ? apricotLight : ember,
      ember => isDark(context) ? apricot : ember,
      emberDeep => isDark(context) ? apricot : emberDeep,
      clay => isDark(context) ? apricot : clay,
      sage => isDark(context) ? const Color(0xFFA9B79A) : sageDeep,
      sageDeep => isDark(context) ? const Color(0xFFA9B79A) : sageDeep,
      gold => isDark(context) ? const Color(0xFFE9C37A) : goldDeep,
      goldDeep => isDark(context) ? const Color(0xFFE9C37A) : goldDeep,
      _ => null,
    };
    if (known != null) return known;
    final bg = background(context);
    double ratio(Color a, Color b) {
      final l1 = a.computeLuminance();
      final l2 = b.computeLuminance();
      return l1 > l2 ? (l1 + 0.05) / (l2 + 0.05) : (l2 + 0.05) / (l1 + 0.05);
    }

    var adjusted = sunny;
    for (var i = 0; i < 40 && ratio(adjusted, bg) < 4.5; i++) {
      adjusted = Color.lerp(
          adjusted, isDark(context) ? Colors.white : Colors.black, 0.08)!;
    }
    return adjusted;
  }
}

/// أسطح ثيم مشتقة من لون تمييز واحد: خلفية وكارت وحد ونص
/// وخافت وتدرّج بطل، محسوبة في theme.dart لكل لون من الخمسة
/// في الوضعين، وتقرأها اللوحة من الثيم فتتلون الشاشات كلها
/// بتناسق واحد بدل تلوين عناصر صغيرة فوق أسطح ثابتة.
@immutable
class ThalabSurfaces extends ThemeExtension<ThalabSurfaces> {
  const ThalabSurfaces({
    required this.background,
    required this.card,
    required this.border,
    required this.text,
    required this.muted,
    required this.heroGradient,
    required this.onHero,
  });

  final Color background;
  final Color card;
  final Color border;
  final Color text;
  final Color muted;
  final LinearGradient heroGradient;
  final Color onHero;

  @override
  ThalabSurfaces copyWith({
    Color? background,
    Color? card,
    Color? border,
    Color? text,
    Color? muted,
    LinearGradient? heroGradient,
    Color? onHero,
  }) =>
      ThalabSurfaces(
        background: background ?? this.background,
        card: card ?? this.card,
        border: border ?? this.border,
        text: text ?? this.text,
        muted: muted ?? this.muted,
        heroGradient: heroGradient ?? this.heroGradient,
        onHero: onHero ?? this.onHero,
      );

  @override
  ThalabSurfaces lerp(ThalabSurfaces? other, double t) {
    if (other == null) return this;
    return ThalabSurfaces(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      heroGradient: LinearGradient.lerp(heroGradient, other.heroGradient, t)!,
      onHero: Color.lerp(onHero, other.onHero, t)!,
    );
  }
}

/// أسماء الأقسام القديمة للوحة نفسها — قيم واحدة ومصدر واحد.
typedef GallerySunny = ThalabPalette;
typedef MusicSunny = ThalabPalette;
typedef MoreSunny = ThalabPalette;
typedef RafiqV6 = ThalabPalette;

/// الدخول المتتابع المميز: تلاشي وصعود خفيف وتكبير طفيف
/// (55ms بين العناصر كما في المواصفة)، ويتوقف كاملًا مع تقليل
/// حركة النظام فلا يبقى أي إزاحة أو شفافية.
class ThalabEntrance extends StatelessWidget {
  const ThalabEntrance({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 480 + index * 55),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - t)),
          child: Transform.scale(scale: 0.98 + 0.02 * t, child: child),
        ),
      ),
      child: child,
    );
  }
}

/// أسماء الدخول القديمة لكل قسم — نفس الويدجت ونفس التوقيت.
typedef GallerySunnyEntrance = ThalabEntrance;
typedef MusicSunnyEntrance = ThalabEntrance;

// ---------------------------------------------------------------------------
// هوية الثعلب: لوحات الأقسام الأربعة المستوحاة من الشعار نفسه.
// ---------------------------------------------------------------------------

enum FoxSection { rafiq, gallery, music, more }

@immutable
class FoxSectionPalette {
  const FoxSectionPalette({
    required this.accent,
    required this.tint,
    required this.surface,
    required this.surfaceNight,
    required this.ink,
    required this.inkNight,
  });

  final Color accent;
  final Color tint;
  final Color surface;
  final Color surfaceNight;
  final Color ink;
  final Color inkNight;

  Color backgroundFor(Brightness brightness) =>
      brightness == Brightness.dark ? ThalabPalette.night : tint;
  Color cardFor(Brightness brightness) =>
      brightness == Brightness.dark ? surfaceNight : surface;
}

abstract final class FoxBrand {
  static const Color orange = Color(0xFFF36B21);
  static const Color ember = Color(0xFFB83A18);
  static const Color ivory = Color(0xFFFFF7ED);
  static const Color charcoal = Color(0xFF191714);
  static const Color ink = Color(0xFF2B211B);
  static const Color muted = Color(0xFF76685D);

  static const Color nightBackground = ThalabPalette.night;
  static const Color nightInk = ThalabPalette.nightText;

  static const Map<FoxSection, FoxSectionPalette> sections = {
    FoxSection.rafiq: FoxSectionPalette(
      accent: Color(0xFFE96A25),
      tint: Color(0xFFFFF2E7),
      surface: Color(0xFFFFFCF8),
      surfaceNight: Color(0xFF211C18),
      ink: Color(0xFF39251A),
      inkNight: Color(0xFFFFE9D8),
    ),
    FoxSection.gallery: FoxSectionPalette(
      accent: Color(0xFFC65B3C),
      tint: Color(0xFFFFF0EB),
      surface: Color(0xFFFFFCFA),
      surfaceNight: Color(0xFF1F1A17),
      ink: Color(0xFF3B241F),
      inkNight: Color(0xFFFFE8E1),
    ),
    FoxSection.music: FoxSectionPalette(
      accent: Color(0xFFD59A2A),
      tint: Color(0xFFFFF7E5),
      surface: Color(0xFFFFFDF7),
      surfaceNight: Color(0xFF201B15),
      ink: Color(0xFF382B13),
      inkNight: Color(0xFFFFEFC8),
    ),
    FoxSection.more: FoxSectionPalette(
      accent: Color(0xFF78865A),
      tint: Color(0xFFF2F4EA),
      surface: Color(0xFFFCFDF9),
      surfaceNight: Color(0xFF1B1E17),
      ink: Color(0xFF29321F),
      inkNight: Color(0xFFEDF3DF),
    ),
  };

  static FoxSectionPalette forSection(FoxSection section) => sections[section]!;
}

// ---------------------------------------------------------------------------
// رموز Thalab* العامة: مسافات وزوايا وطباعة وظلال واحدة لكل الأقسام.
// القيم مأخوذة من التوزيع الفعلي في الكود (الأكثر استعمالًا)، لا من
// شبكة مثالية غريبة عن التطبيق — حتى تكون هجرة أي شاشة استبدالًا
// حرفيًا بلا فرق مرئي، ويبقى أي تعديل مستقبلي على إحساس التصميم في
// مكان واحد. أي واجهة جديدة تأخذ من هنا بدل أرقام مبعثرة.
// ---------------------------------------------------------------------------

/// سلّم المسافات (حشوات وفجوات).
abstract final class ThalabSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 10;
  static const double xl = 12;
  static const double xxl = 14;
  static const double xxxl = 16;
  static const double huge = 18;
  static const double mega = 20;
  static const double page = 24;
  static const double hero = 32;
}

/// سلّم زوايا الانحناء.
abstract final class ThalabRadius {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 18;
  static const double xl = 20;
  static const double xxl = 22;
  static const double card = 24;
  static const double sheet = 28;
  static const double nav = 30;
  static const double pill = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius xxlAll = BorderRadius.all(Radius.circular(xxl));
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius sheetAll = BorderRadius.all(Radius.circular(sheet));
  static const BorderRadius navAll = BorderRadius.all(Radius.circular(nav));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
}

/// أحجام وأوزان الطباعة (بلا ألوان — اللون من الثيم حتى لا تنكسر
/// في الوضع الداكن).
abstract final class ThalabType {
  static const double caption = 11;
  static const double captionLg = 11.5;
  static const double bodySm = 12.5;
  static const double body = 13;
  static const double bodyLg = 15;
  static const double title = 17;
  static const double headline = 22;

  /// ارتفاع سطر الجسم العربي (النسخ يحتاج تنفسًا أكثر من اللاتيني).
  static const double bodyLineHeight = 1.6;
  static const double captionLineHeight = 1.45;

  static const FontWeight medium = FontWeight.w600;
  static const FontWeight semibold = FontWeight.w700;
  static const FontWeight bold = FontWeight.w800;
  static const FontWeight heavy = FontWeight.w900;
}

/// أحجام الأيقونات الشائعة.
abstract final class ThalabIconSize {
  static const double sm = 18;
  static const double md = 23;
  static const double lg = 26;
}

/// الظلال الجاهزة الأكثر تكرارًا في التطبيق.
abstract final class ThalabElevation {
  /// ظل بطاقة ناعم؛ ليلًا أسود هادئ بدل صبغة اللون.
  static List<BoxShadow> card(Color color, {bool dark = false}) => [
        BoxShadow(
          color: dark
              ? Colors.black.withValues(alpha: 0.34)
              : color.withValues(alpha: 0.10),
          blurRadius: dark ? 20 : 16,
          offset: Offset(0, dark ? 7 : 4),
        ),
      ];

  /// توهّج بلون التمييز (مؤشر التنقل والأزرار البارزة) فاتحًا؛
  /// ليلًا ظل أسود هادئ فقط — لا توهّج ملوّن في الداكن المعتمد.
  static List<BoxShadow> accentGlow(Color color, {bool dark = false}) => dark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ]
      : [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ];

  /// ظل الشريط العائم المزدوج؛ ليلًا أسود هادئ بلا صبغة تمييز.
  static List<BoxShadow> floatingBar(Color accent, {bool dark = false}) => dark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.36),
            blurRadius: 26,
            offset: const Offset(0, 9),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ]
      : [
          BoxShadow(
            color: accent.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ];
}

/// أصغر هدف لمس مقبول (Material 48، وأعلى من حد Apple 44).
abstract final class ThalabTouch {
  static const double min = 48;
}

/// زجاج الطبقة الوظيفية فقط (تنقل/تحكمات عائمة) — أبدًا بطاقات محتوى.
///
/// الاتجاه المعتمد من أحمد 2026-12-14: هادئ روحاني زمردي/رملي،
/// والزجاج السائل على شريط التنقل والتحكمات العائمة فقط. صبغة
/// كثيفة (لا شفافية رقيقة) حتى يبقى نص غير النشط فوق AA حتى لو
/// مرّ تحته محتوى أسود/أبيض خالص — يحرسه اختبار الأساسيات.
/// عند التباين العالي من النظام يُستبدل بمعتم كامل (بديل تقليل
/// الشفافية المتاح في Flutter)، والحركة تتبع [ThalabMotion].
abstract final class ThalabGlass {
  /// قوة ضبابية الخلفية (sigma).
  static const double blurSigma = 18;

  /// عتامة صبغة الزجاج فاتح/داكن.
  static const double tintAlphaLight = 0.82;
  static const double tintAlphaDark = 0.80;

  /// عتامة حافة اللمعة العلوية (rim) فاتح/داكن.
  static const double rimAlphaLight = 0.55;

  /// ليلًا حافة فاتحة شفافة خفيفة كحدود الداكن الهادئ (نحو 10%).
  static const double rimAlphaDark = 0.10;
}
