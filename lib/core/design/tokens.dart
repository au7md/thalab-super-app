// نظام التصميم — «سكينة». كل لون/مقاس/مدة في التطبيق بيتاخد من هنا.
// القاعدة: مفيش Color(0x..) ولا Duration(..) مكتوبة بالإيد في الشاشات.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme.dart';

/// ألوان النطاقات (أقسام رفيق). لون واحد لكل نطاق، وبيستخدم في الشيبس والعداد بس.
enum DomainHue {
  quran(Color(0xFF1E6F63), Color(0xFF4FB3A2)),
  adhkar(Color(0xFFA36311), Color(0xFFE0A24A)),
  tasbih(Color(0xFF5F7A1A), Color(0xFFA9C46B)),
  qibla(Color(0xFF3B4FB0), Color(0xFF8A9BF0)),
  hisn(Color(0xFF7A3E8F), Color(0xFFC08AD8)),
  duas(Color(0xFF55607A), Color(0xFF9AA8C4)),
  calendar(Color(0xFF8A3B2A), Color(0xFFE09A85)),
  learn(Color(0xFF9C3D63), Color(0xFFD98BA8));

  final Color light;
  final Color dark;
  const DomainHue(this.light, this.dark);

  Color of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// بصمة كل نوع كارت: لون القسم + أيقونته. الكارت بياخد شخصيته من هنا،
/// مش من لون مكتوب بالإيد جوه الشاشة.
enum CardKind {
  wird,
  quran,
  qibla,
  hisn,
  calendar,
  duas,
  learn,
  tasbih,
  prayerLog;

  DomainHue? get _hue => switch (this) {
        CardKind.wird => null,
        CardKind.prayerLog => DomainHue.calendar,
        _ => DomainHue.values.byName(name),
      };

  /// لون الكارت: الورد بياخد لون التمييز لأنه عمود اليوم، والباقي لون نطاقه.
  Color color(BuildContext context) =>
      _hue?.of(context) ?? ThalabPalette.accent(context);

  IconData get icon => switch (this) {
        CardKind.wird => Icons.wb_twilight_rounded,
        CardKind.quran => Icons.menu_book_rounded,
        CardKind.qibla => Icons.explore_rounded,
        CardKind.hisn => Icons.auto_stories_rounded,
        CardKind.calendar => Icons.calendar_month_rounded,
        CardKind.duas => Icons.volunteer_activism_rounded,
        CardKind.learn => Icons.school_rounded,
        CardKind.tasbih => Icons.fingerprint_rounded,
        CardKind.prayerLog => Icons.event_available_rounded,
      };
}

/// أدوار الألوان. كل حاجة بترجع من هنا بدل hex متفرق.
class ThalabPalette {
  ThalabPalette._();

  static bool _dark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

  // خلفيات
  static Color bgTop(BuildContext c) =>
      _dark(c) ? const Color(0xFF111214) : const Color(0xFFFDF8F1);
  static Color bgBottom(BuildContext c) =>
      _dark(c) ? const Color(0xFF1A1512) : const Color(0xFFF6E9DA);

  // أسطح
  static Color surface(BuildContext c) =>
      _dark(c) ? const Color(0xFF1A1B1F) : const Color(0xFFFFFFFF);
  static Color surfaceSunken(BuildContext c) =>
      _dark(c) ? const Color(0xFF22242A) : const Color(0xFFFBF4EA);
  static Color line(BuildContext c) =>
      _dark(c) ? const Color(0xFF2C2E35) : const Color(0xFFEFE1D1);
  static Color lineStrong(BuildContext c) =>
      _dark(c) ? const Color(0xFF383B43) : const Color(0xFFE6D3BE);

  // نص
  static Color ink(BuildContext c) =>
      _dark(c) ? const Color(0xFFF4EFE9) : const Color(0xFF241F1B);
  static Color inkSecondary(BuildContext c) =>
      _dark(c) ? const Color(0xFFABA49C) : const Color(0xFF6F655B);

  /// حبر ثالث للنص الصغير (تسميات توضيحية). لازم يعدّي 4.5 على السطح —
  /// كان #9A8F84 = 2.7 نهاري و#7E7871 = 3.94 ليلي، فاتصلح الاتنين.
  static Color inkTertiary(BuildContext c) =>
      _dark(c) ? const Color(0xFF9A938B) : const Color(0xFF74695F);

  /// لون التمييز الحالي (بيتبع اختيار المستخدم في الإعدادات).
  static Color accent(BuildContext c) => Theme.of(c).colorScheme.primary;
  static Color accentBright(BuildContext c) =>
      _dark(c) ? const Color(0xFFFFB078) : const Color(0xFFFF8A3D);
  static Color accentSoft(BuildContext c) =>
      accent(c).withValues(alpha: _dark(c) ? 0.14 : 0.10);

  /// سكافي المودال: بيغمّق اللي ورا الشيت عشان يقرأ كمودال مش كبانل ملزوق.
  static Color scrim(BuildContext c) =>
      _dark(c) ? const Color(0x99000000) : const Color(0x52241F1B);

  /// نسبة تباين WCAG بين لونين (1 لأقل، 21 لأعلى). 4.5 هو حد النص العادي.
  static double contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// أنسب لون نص فوق أي سطح مليان (لون تمييز، لون نطاق، أحمر تنبيه):
  /// بنقارن تباين الأبيض الدافي والحبر الغامق وناخد الأعلى فعليًا.
  /// مش بنفترض أبيض، لأن سطح فاتح زي السالمون في الوضع الليلي بيضيّع الأبيض.
  static Color on(Color fill) {
    const warmWhite = Color(0xFFFDFAF6);
    const ink = Color(0xFF241F1B);
    return contrastRatio(fill, warmWhite) >= contrastRatio(fill, ink)
        ? warmWhite
        : ink;
  }

  /// النص/الأيقونة فوق لون التمييز نفسه.
  static Color onAccent(BuildContext c) => on(accent(c));

  /// نص مخفّف فوق سطح مليان: الشفافية بتتحدّد بالحساب. لو الألفا المطلوبة
  /// بتكسر 4.5 بنرفعها لأقل قيمة عدّاية — فالشفافية ما بتكسرش التباين أبداً.
  static Color fadedInk(Color fill, double alpha, {double min = 4.5}) {
    final base = on(fill);
    var a = alpha.clamp(0.0, 1.0);
    while (a < 1.0) {
      final c = Color.alphaBlend(base.withValues(alpha: a), fill);
      if (contrastRatio(c, fill) >= min) return c;
      a = (a + 0.02).clamp(0.0, 1.0);
    }
    return base;
  }

  /// لون التمييز لما يبقى هو النص أو الأيقونة على سطح الصفحة.
  /// على الفاتح بنغمّقه لحد ما يبقى مقروء، وعلى الغامق بنفتّحه لو كان غامق.
  static Color accentInk(BuildContext c) {
    final a = accent(c);
    if (_dark(c)) {
      if (a.computeLuminance() >= 0.30) return a;
      return Color.lerp(a, Colors.white, 0.45)!;
    }
    var out = a;
    for (var i = 0; i < 12 && out.computeLuminance() > 0.20; i++) {
      out = Color.lerp(out, Colors.black, 0.10)!;
    }
    return out;
  }

  /// الذهبي: للنص القرآني والأذكار بس. مش للتفاعل.
  static Color gold(BuildContext c) =>
      _dark(c) ? const Color(0xFFD3A45E) : const Color(0xFFA97C36);
  static Color goldSoft(BuildContext c) =>
      gold(c).withValues(alpha: _dark(c) ? 0.13 : 0.10);

  /// تدرّج سطح نطاق: نفس الصيغة لكل الألوان.
  static Color domainTint(DomainHue hue, BuildContext c) =>
      hue.of(c).withValues(alpha: _dark(c) ? 0.30 : 0.12);

  /// تعبئة سطح نطاق للبطاقات. في النهار بنحتاج نسبة أعلى شوية لأن الخلفية
  /// كريمي والبطاقة بيضاء، فالتعبئة الخفيفة كانت بتذوب والحدود لوحدها كانت
  /// شايلة الشكل كله.
  static Color domainSurface(DomainHue hue, BuildContext c) =>
      hue.of(c).withValues(alpha: _dark(c) ? 0.22 : 0.14);

  /// حدّ سطح نطاق، مربوط بنفس درجة التعبئة.
  static Color domainBorder(DomainHue hue, BuildContext c) =>
      hue.of(c).withValues(alpha: _dark(c) ? 0.34 : 0.32);

  /// خلفية شيبس الأيقونة داخل البطاقات.
  static Color domainChip(DomainHue hue, BuildContext c) =>
      hue.of(c).withValues(alpha: _dark(c) ? 0.22 : 0.14);

  // ألوان الحالة
  static Color success(BuildContext c) =>
      _dark(c) ? const Color(0xFF6FBF92) : const Color(0xFF2E6B4F);
  static Color warning(BuildContext c) =>
      _dark(c) ? const Color(0xFFE0A24A) : const Color(0xFFC07414);
  static Color danger(BuildContext c) =>
      _dark(c) ? const Color(0xFFF08A8A) : const Color(0xFFB3261E);

  /// تدرّج السماء لهيرو الصلاة: نفس البنية (قمة غامقة، جسم، أفق دافئ).
  static List<Color> skyGradient(PrayerPhase phase) => phase.gradient;

  /// الخلفية العامة للشاشة.
  static LinearGradient background(BuildContext c) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [bgTop(c), bgBottom(c)],
      );
}

/// وقت الصلاة كما يظهر في الهيرو. كل حالة ليها ثلاث درجات بنفس الترتيب.
enum PrayerPhase {
  fajr([Color(0xFF14314F), Color(0xFF2F5E86), Color(0xFFE0A063)]),
  sunrise([Color(0xFF1F5B8C), Color(0xFF4E92B8), Color(0xFFF3C08A)]),
  dhuhr([Color(0xFF1B6CA8), Color(0xFF3E93C4), Color(0xFF8FC7DE)]),
  asr([Color(0xFFA85E1C), Color(0xFFD98A33), Color(0xFFF0B96B)]),
  maghrib([Color(0xFF4A2456), Color(0xFF9C3A5C), Color(0xFFE8804A)]),
  isha([Color(0xFF121A2C), Color(0xFF22304A), Color(0xFF3B4A66)]);

  final List<Color> gradient;
  const PrayerPhase(this.gradient);

  /// لون النص الثانوي فوق هذا التدرّج.
  Color get onSurfaceMuted => Colors.white.withValues(alpha: 0.85);
}

/// مقاسات الخط: 8 درجات بس، بلا كسور.
class ThalabType {
  ThalabType._();

  static const TextStyle display = TextStyle(
      fontSize: 28,
      height: 34 / 28,
      fontWeight: FontWeight.w900,
      letterSpacing: -0.4);
  static const TextStyle h1 = TextStyle(
      fontSize: 22,
      height: 30 / 22,
      fontWeight: FontWeight.w900,
      letterSpacing: -0.3);
  static const TextStyle h2 =
      TextStyle(fontSize: 17, height: 26 / 17, fontWeight: FontWeight.w900);
  static const TextStyle body =
      TextStyle(fontSize: 14, height: 24 / 14, fontWeight: FontWeight.w500);
  static const TextStyle bodySm =
      TextStyle(fontSize: 12.5, height: 20 / 12.5, fontWeight: FontWeight.w500);
  static const TextStyle label =
      TextStyle(fontSize: 11.5, height: 16 / 11.5, fontWeight: FontWeight.w700);
  static const TextStyle caption =
      TextStyle(fontSize: 11, height: 15 / 11, fontWeight: FontWeight.w500);
  static const TextStyle number = TextStyle(
      fontSize: 20,
      height: 24 / 20,
      fontWeight: FontWeight.w900,
      fontFeatures: [FontFeature.tabularFigures()]);

  static TextStyle muted(BuildContext c) =>
      bodySm.copyWith(color: ThalabPalette.inkSecondary(c));
  static TextStyle dim(BuildContext c) =>
      caption.copyWith(color: ThalabPalette.inkTertiary(c));
}

/// شبكة المسافات: 4 بكسلات.
class ThalabSpace {
  ThalabSpace._();
  static const double x1 = 4;
  static const double x2 = 8;
  static const double x3 = 12;
  static const double x4 = 16;
  static const double x5 = 20;
  static const double x6 = 24;
  static const double x8 = 32;

  /// حشو الشاشة الأفقي الموحّد.
  static const EdgeInsets screen = EdgeInsets.symmetric(horizontal: x4);
}

/// أنصاف الأقطار: ثلاث درجات بس + حبة.
class ThalabRadius {
  ThalabRadius._();
  static const double inner = 12;
  static const double card = 20;
  static const double hero = 28;
  static const double pill = 999;

  static BorderRadius get innerR => BorderRadius.circular(inner);
  static BorderRadius get cardR => BorderRadius.circular(card);
  static BorderRadius get heroR => BorderRadius.circular(hero);
}

/// الظلال: درجتين. البطاقة العادية مسطّحة تقريبًا.
class ThalabShadow {
  ThalabShadow._();
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x0D462D14), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0E462D14), blurRadius: 20, offset: Offset(0, 8)),
  ];

  /// ظل أعمق شوية للكارت اللي ليه بصمة قسم: يبان مرتفع مش ملزوق.
  static List<BoxShadow> signature(Color base, {bool dark = false}) => [
        BoxShadow(
            color: base.withValues(alpha: dark ? 0.20 : 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8)),
        BoxShadow(
            color: Color(dark ? 0x33000000 : 0x0D462D14),
            blurRadius: 3,
            offset: const Offset(0, 1)),
      ];
  static List<BoxShadow> hero(Color base) => [
        BoxShadow(
            color: base.withValues(alpha: 0.26),
            blurRadius: 26,
            offset: const Offset(0, 10)),
      ];
}

/// نظام الحركة: 4 مدد، 3 منحنيات. مفيش أرقام غير كده في الشاشات.
class ThalabMotion {
  ThalabMotion._();

  /// ضغطة أو تبديل حالة صغير.
  static const Duration fast = Duration(milliseconds: 120);

  /// تغيّر حالة داخل الشاشة (رقم، شريحة، تقدّم).
  static const Duration base = Duration(milliseconds: 200);

  /// دخول محتوى أو انتقال صفحة.
  static const Duration enter = Duration(milliseconds: 320);

  /// تحوّل كبير: عنصر مشترك، تدرّج الهيرو.
  static const Duration hero = Duration(milliseconds: 480);

  /// المسافة بين عناصر القائمة أثناء الدخول.
  static const Duration stagger = Duration(milliseconds: 40);

  /// أقصى عدد عناصر بتتتابع؛ الباقي بيظهر مع بعضه.
  static const int staggerLimit = 6;

  static const Curve standard = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve decelerate = Cubic(0.0, 0.0, 0.2, 1.0);
  static const Curve accelerate = Cubic(0.4, 0.0, 1.0, 1.0);

  /// بيستخدم في القبلة ومؤشر التنقّل بس.
  static const Curve spring = Curves.easeOutBack;

  static Duration delayFor(int index) {
    final i =
        index < 0 ? 0 : (index >= staggerLimit ? staggerLimit - 1 : index);
    return stagger * i;
  }

  /// لو المستخدم طالب تقليل الحركة، المدة تبقى صفر.
  static Duration respect(BuildContext context, Duration d) {
    final disable = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return disable ? Duration.zero : d;
  }
}

/// اختصار: هل التطبيق في الوضع الليلي.
bool thalabIsDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

/// لون التمييز الحالي من الثيم (نفس مصدر ThemeController).
Color thalabAccent(BuildContext c) => ThalabTheme.foxOrange;
