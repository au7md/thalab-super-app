// material_ui migration is blocked: flutter_localizations still returns
// package:flutter/material types, so the two TextTheme/localizations
// classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'design/thalab_design.dart';
import 'error_log.dart';
import 'haptics.dart';

export 'design/thalab_design.dart'
    show ThalabCardSurface, ThalabGlass, ThalabPalette, ThalabTouch;
import 'page_transitions.dart';

/// يضبط [color] حتى يجتاز [minRatio] فوق كل أسطح الثيم التي قد
/// يجلس عليها فعلًا: خلفية الصفحة، سطح البطاقة، وصبغته هو نفسه
/// (alpha 0.14 فوق البطاقة — نمط أيقونات الأدوات). تدقيق مرحلة 5:
/// فحص الخلفية وحدها كان يترك الزمردي الداكن عند 4.4:1 فوق
/// البطاقة، و27 من 41 أيقونة أداة تحت 3:1 في أحد الوضعين.
/// يُغمَّق فاتحًا ويُفتَّح داكنًا بخطوات ثابتة مع بقاء الهوية.
Color thalabColorOnSurface(
  Color color,
  bool isDark,
  double minRatio, {
  ThalabSurfaces? surfaces,
}) {
  final bg =
      surfaces?.background ??
      (isDark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground);
  final card =
      surfaces?.card ??
      (isDark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface);
  // حد فحص أشد من رقع الداكن الهادئ الفعلية (0.11): صبغة
  // 0.22 فوق البطاقة، فما يجتاز هنا يجتاز على الشاشة بهامش.
  final tint = Color.alphaBlend(color.withValues(alpha: 0.22), card);
  double ratio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    return l1 > l2 ? (l1 + 0.05) / (l2 + 0.05) : (l2 + 0.05) / (l1 + 0.05);
  }

  var adjusted = color;
  for (var i = 0; i < 40; i++) {
    if (ratio(adjusted, bg) >= minRatio &&
        ratio(adjusted, card) >= minRatio &&
        ratio(adjusted, tint) >= minRatio) {
      return adjusted;
    }
    adjusted = Color.lerp(
      adjusted,
      isDark ? Colors.white : Colors.black,
      0.08,
    )!;
  }
  return adjusted;
}

/// ألوان التمييز القابلة للاختيار، مع لون المقدمة الصحيح فوق كلٍّ منها.
///
/// [onAccent] هو لون النص/الأيقونة فوق سطح بلون [primary]، و
/// [onAccentSecondary] فوق سطح بلون [secondary]. اختير كلٌّ منهما ليحقق
/// تباين WCAG AA للنص العادي (≥ 4.5:1) مقابل لونه — الأبيض وحده لا
/// يكفي: تباينه فوق البرتقالي 3.23:1 وفوق الزمردي 3.77:1 وفوق كل
/// الألوان الثانوية الفاتحة أقل من 2.8:1، لذا المقدمة الداكنة
/// (0xFF121316) هي الصحيحة هناك. يحرس ذلك اختبار
/// `test/accent_contrast_test.dart`.
///
/// ملحوظة التدرّجات: سطح متدرّج من [primary] إلى [secondary] لا يوجد
/// لون مقدمة واحد يحقق 4.5:1 فوق طرفيه معًا في الأزرق والبنفسجي
/// والياقوتي (الأبيض ينهار فوق الطرف الفاتح، والداكن ينخفض فوق
/// الأساسي إلى 3.3–4.0:1). لذا أسطح التدرّج التي تحمل نصًا/أيقونة
/// تستخدم [gradientEnd] طرفًا ثانيًا بدل [secondary] مباشرة، فيبقى
/// [onAccent] محققًا AA فوق الطرفين معًا (يحرسه اختبار شريط التنقل).
enum ThalabAccentPreset {
  foxOrange(
    ThalabPalette.orange,
    ThalabPalette.peach,
    ThalabPalette.ink,
    ThalabPalette.ink,
  ),
  royalBlue(
    Color(0xFF2563EB),
    Color(0xFF60A5FA),
    Color(0xFFFFFFFF),
    Color(0xFF121316),
  ),
  emerald(
    Color(0xFF059669),
    Color(0xFF34D399),
    Color(0xFF121316),
    Color(0xFF121316),
  ),
  amethyst(
    Color(0xFF7C3AED),
    Color(0xFFA78BFA),
    Color(0xFFFFFFFF),
    Color(0xFF121316),
  ),
  crimson(
    Color(0xFFE11D48),
    Color(0xFFFB7185),
    Color(0xFFFFFFFF),
    Color(0xFF121316),
  );

  /// اسم اللون بلغة الواجهة (مفاتيح accent* في ARB).
  String labelFor(AppLocalizations l10n) => switch (this) {
    ThalabAccentPreset.foxOrange => l10n.accentFoxOrange,
    ThalabAccentPreset.royalBlue => l10n.accentRoyalBlue,
    ThalabAccentPreset.emerald => l10n.accentEmerald,
    ThalabAccentPreset.amethyst => l10n.accentAmethyst,
    ThalabAccentPreset.crimson => l10n.accentCrimson,
  };
  final Color primary;
  final Color secondary;

  /// لون النص/الأيقونة فوق سطح بلون [primary] (تباين ≥ 4.5:1).
  final Color onAccent;

  /// لون النص/الأيقونة فوق سطح بلون [secondary] (تباين ≥ 4.5:1).
  final Color onAccentSecondary;

  const ThalabAccentPreset(
    this.primary,
    this.secondary,
    this.onAccent,
    this.onAccentSecondary,
  );

  /// الطرف الثاني لتدرّج يحمل نصًا/أيقونة بلون [onAccent].
  ///
  /// مقدمة داكنة (برتقالي/زمردي): [secondary] الفاتح آمن كما هو.
  /// مقدمة بيضاء (أزرق/بنفسجي/ياقوتي): [secondary] الفاتح يهبط
  /// بالأبيض تحت 2.8:1، فيُغمَّق [primary] نفسه نحو الأسود بدلًا
  /// منه — يبقى التدرّج ظاهرًا ويظل الأبيض فوق AA عند الطرفين.
  Color get gradientEnd => onAccent == Colors.white
      ? Color.lerp(primary, Colors.black, 0.30)!
      : secondary;

  // --- الوضع الداكن الهادئ المعتمد ---
  // البرتقالي الخام فوق أسطح ليلية صارخ ويوجع العين، فالنشط
  // ليلًا بني دافئ (#96653A داخل نطاق #8A5A33–#A06A3C، وعاجيه
  // فوقه 4.65:1) ولمسته مشمشي خفيف. باقي ألوان التمييز تُهدَّأ
  // بنفس الروح: الأساسي يغمق نحو قاعدة دافئة والثانوي يميل
  // للمشمشي، فيبقى لون الثيم معروفًا بلا صراخ. الفاتح لا يتغير.

  /// لون النشط/الأساسي في الداكن (أزرار/محدَّد/مؤشرات صلبة).
  Color get darkPrimary => this == ThalabAccentPreset.foxOrange
      ? const Color(0xFF96653A)
      : Color.lerp(primary, const Color(0xFF2A211B), 0.38)!;

  /// الطرف الأغمق لتدرّج النشط الداكن (عاجي فوقه 5.46:1).
  Color get darkGradientEnd => this == ThalabAccentPreset.foxOrange
      ? ThalabPalette.warmBrown
      : Color.lerp(darkPrimary, Colors.black, 0.18)!;

  /// لمسة الداكن الخفيفة: أيقونات/نص تمييز/رقع بشفافية 6–11%.
  Color get darkSecondary => this == ThalabAccentPreset.foxOrange
      ? ThalabPalette.apricot
      : Color.lerp(secondary, ThalabPalette.apricotLight, 0.30)!;

  /// مقدمة فوق [darkPrimary]: عاجي هادئ يجتاز 4.5:1 لكل الألوان.
  Color get onDarkPrimary => const Color(0xFFFFF6EA);

  /// مقدمة فوق [darkSecondary]: حبر دافئ يجتاز 4.5:1 لكل الألوان.
  Color get onDarkSecondary => const Color(0xFF241A12);

  /// الأساسي الفعلي لوضعٍ ما: خام فاتحًا وهادئ داكنًا.
  Color primaryFor(bool isDark) => isDark ? darkPrimary : primary;

  /// مقدمة الأساسي الفعلية لوضعٍ ما.
  Color onPrimaryFor(bool isDark) => isDark ? onDarkPrimary : onAccent;

  /// مقدمة الثانوي الفعلية لوضعٍ ما.
  Color onSecondaryFor(bool isDark) =>
      isDark ? onDarkSecondary : onAccentSecondary;

  /// لون التمييز كنص/رابط فوق سطح التطبيق (كريمي فاتح/فحمي داكن).
  ///
  /// [primary] الخام فوق الكريمي يهبط إلى 3.06:1 (برتقالي) و
  /// 3.58:1 (زمردي) — يصلح أيقونة كبيرة لا نص جسم. هذا المتغير
  /// يُغمَّق (فاتح) أو يُفتَّح (داكن) بخطوات ثابتة حتى يجتاز
  /// 4.5:1 فوق سطحي الثيم، مع بقاء الهوية اللونية نفسها.
  Color primaryOnSurface(bool isDark) => thalabColorOnSurface(
    // ليلًا المشمشي الهادئ نفسه نصًا (فوق البطاقة 7.6:1
    // للبرتقالي) بدل الخام الصارخ؛ الفاحص يبقيه إن اجتاز.
    isDark ? darkSecondary : primary,
    isDark,
    4.5,
    surfaces: surfaces(isDark),
  );

  /// أسطح «تدرّج سماوي» المعتمد (خلفية 2 المطوّرة): فاتح أبيض
  /// مصفرّ معتمد بلمسة ثيم خفيفة أعلى الشاشة تذوب قبل البطاقات،
  /// وداكن غامق بلون الثيم بلا نقط ولا نجوم. البطاقات ثابتة
  /// واضحة لا تتأثر بالتدرّج. [background] هنا القاعدة الصلبة
  /// (للأوراق والحقول) والتدرّج نفسه يرسمه ThalabBackground.
  ThalabSurfaces surfaces(bool isDark) {
    Color blend(Color c, double a, Color base) =>
        Color.alphaBlend(c.withValues(alpha: a), base);
    if (!isDark) {
      // برتقالي الثعلب بلمسته المعتمدة حرفيًا؛ أي لون آخر
      // مختار تظهر لمسته أوضح في الخلفية والحد والبطل حتى
      // يُرى الاختيار فعلًا لا في نقاط الإعدادات وحدها.
      final fox = this == ThalabAccentPreset.foxOrange;
      return ThalabSurfaces(
        background: blend(primary, fox ? 0.03 : 0.07, const Color(0xFFFAF3E7)),
        card: const Color(0xFFFFFDF7),
        border: blend(primary, fox ? 0.14 : 0.26, const Color(0xFFE8DCC8)),
        text: const Color(0xFF3A2C1B),
        // GEN-12: قاعدة الخافت غُمّقت خطوة (7A6A55 ← 70604B)؛
        // القديمة هبطت بالبرتقالي (4.28:1) والزمردي (4.26:1)
        // تحت AA فوق الخلفية، والجديدة ≥ 4.7:1 للخمسة فوق
        // الخلفية والبطاقة (muted_light_contrast_test).
        muted: blend(primary, fox ? 0.16 : 0.22, const Color(0xFF70604B)),
        // بطاقة بارزة هادئة على طريقة رفيق: لمسة لون خفيفة فوق
        // سطح كريمي بدل تدرج مشبع يوجع العين، ونص داكن مقروء.
        heroGradient: LinearGradient(
          colors: [
            blend(primary, fox ? 0.16 : 0.24, const Color(0xFFFFF8EC)),
            blend(secondary, fox ? 0.07 : 0.13, const Color(0xFFFFFDF7)),
          ],
          begin: AlignmentDirectional.topEnd,
          end: AlignmentDirectional.bottomStart,
        ),
        onHero: const Color(0xFF3A2C1B),
      );
    }
    // الداكن الهادئ المعتمد: أسطح ناعمة محايدة دافئة
    // (#12100E خلفية و#1E1915 بطاقة) بلا غمس صارخ بلون الثيم،
    // حد فاتح شفاف، نص #F2EBE2 وخافت #B8AA99 (فوق البطاقة
    // 14.7:1 و7.7:1)، وبطل سطح ليلي هادئ بلمسة تمييز 8% في
    // طرفه العلوي فقط كما المعاينة (#251E19 ← #171310).
    final heroA = blend(
      darkSecondary,
      this == ThalabAccentPreset.foxOrange ? 0.08 : 0.17,
      const Color(0xFF251E19),
    );
    return ThalabSurfaces(
      background: ThalabPalette.night,
      card: ThalabPalette.nightCard,
      border: ThalabPalette.borderDark,
      text: ThalabPalette.nightText,
      muted: ThalabPalette.mutedDark,
      heroGradient: LinearGradient(
        colors: [heroA, const Color(0xFF171310)],
        begin: AlignmentDirectional.topEnd,
        end: AlignmentDirectional.bottomStart,
      ),
      onHero: ThalabPalette.nightText,
    );
  }

  /// لون التمييز كأيقونة/مؤشر غير نصي فوق أسطح الثيم (≥ 3.2:1،
  /// هامش فوق حد 3:1): الخام يهبط بالبنفسجي الداكن إلى 2.91:1
  /// فوق البطاقة، فيفشل مؤشر تقدم/مفتاح/أيقونة قائمة.
  Color primaryIconOnSurface(bool isDark) => thalabColorOnSurface(
    isDark ? darkSecondary : primary,
    isDark,
    3.2,
    surfaces: surfaces(isDark),
  );
}

/// خطا واجهة التطبيق المعتمدان: Cairo «خط الأصيل» رسميًا،
/// وReadex Pro «خط الورقة» خيارًا في الإعدادات. خط الإسكندرية
/// حُذف نهائيًا بأمر أحمد 2026-12-25. آيات المصحف والأذكار تبقى
/// على خطوطها القرآنية الصريحة ولا تتبع هذا الاختيار.
enum ThalabFont {
  cairo('Cairo'),
  readexPro('Readex Pro');

  const ThalabFont(this.family);
  final String family;
}

class ThemeController {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.light);
  final ValueNotifier<ThalabAccentPreset> accent = ValueNotifier(
    ThalabAccentPreset.foxOrange,
  );
  final ValueNotifier<ThalabFont> font = ValueNotifier(ThalabFont.cairo);

  /// حجم خط الواجهة الذي اختاره المستخدم (يُضرب في تكبير النظام
  /// ثم يُحصر بسقف التطبيق): ٠٫٨٥ أصغر / ١ عادي / ١٫١٥ أكبر.
  final ValueNotifier<double> textScale = ValueNotifier(1.0);

  /// تقليل الحركة من داخل التطبيق، فوق تقليل حركة النظام.
  final ValueNotifier<bool> reduceMotion = ValueNotifier(false);

  /// الدرجات المعروضة فقط؛ درجة ١٫٣ القديمة لم تعد معروضة،
  /// ومن خزّنها يُرحَّل عند التحميل إلى «أكبر» ١٫١٥ ويُحفظ.
  static const List<double> textScaleChoices = [0.85, 1.0, 1.15];

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    // وضعان صريحان فقط، بلا «حسب الجهاز» الدائم. قرار أحمد
    // 2026-12-25: أول فتح بوضع جهاز المستخدم كما هو ويُحفظ
    // صريحًا فيعلو اختياره بعدها؛ من أكمل البداية قبل القرار
    // بلا اختيار محفوظ يبقى فاتحًا كما كان. ومن كان على النظام
    // يُرحَّل لما يراه الآن فعلًا فلا يقفز مظهره بلا سبب.
    final firstLaunch = prefs.getBool('first_launch_v1.7') ?? true;
    final saved =
        prefs.getString('app_theme_mode') ?? (firstLaunch ? 'system' : 'light');
    mode.value = switch (saved) {
      'dark' => ThemeMode.dark,
      'system' =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
      _ => ThemeMode.light,
    };
    if (saved == 'system') {
      await prefs.setString(
        'app_theme_mode',
        mode.value == ThemeMode.dark ? 'dark' : 'light',
      );
    }
    final savedScale = prefs.getDouble('app_text_scale') ?? 1.0;
    textScale.value = textScaleChoices.reduce(
      (a, b) => (savedScale - a).abs() <= (savedScale - b).abs() ? a : b,
    );
    // ترحيل درجة ١٫٣ اليتيمة (وكل قيمة خارج الدرجات) إلى أقرب
    // درجة معروضة وحفظها، فلا تبقى قيمة شبح تعيد نفسها كل فتح.
    if (savedScale != textScale.value) {
      await prefs.setDouble('app_text_scale', textScale.value);
    }
    reduceMotion.value = prefs.getBool('settings_reduce_motion') ?? false;

    final savedAccent = prefs.getString('app_accent_preset') ?? 'foxOrange';
    accent.value = ThalabAccentPreset.values.firstWhere(
      (e) => e.name == savedAccent,
      orElse: () => ThalabAccentPreset.foxOrange,
    );

    final savedFont = prefs.getString('app_font_family') ?? 'cairo';
    font.value = ThalabFont.values.firstWhere(
      (e) => e.name == savedFont,
      orElse: () => ThalabFont.cairo,
    );
    // ترحيل من اختار خط الإسكندرية المحذوف إلى الأصيل وحفظه،
    // فلا يبقى اختيار شبح يعيد نفسه كل فتح.
    if (savedFont != font.value.name) {
      await prefs.setString('app_font_family', font.value.name);
    }
  }

  Future<void> setFont(ThalabFont newFont) async {
    Haptics.selectionClick();
    font.value = newFont;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_font_family', newFont.name);
  }

  Future<void> setTheme(ThemeMode newMode) async {
    Haptics.selectionClick();
    // أي نداء قديم بوضع النظام يُحسم لما يراه المستخدم الآن.
    mode.value = switch (newMode) {
      ThemeMode.dark => ThemeMode.dark,
      ThemeMode.light => ThemeMode.light,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'app_theme_mode',
      mode.value == ThemeMode.dark ? 'dark' : 'light',
    );
    _refreshWidgets();
  }

  Future<void> setTextScale(double scale) async {
    Haptics.selectionClick();
    textScale.value = textScaleChoices.reduce(
      (a, b) => (scale - a).abs() <= (scale - b).abs() ? a : b,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('app_text_scale', textScale.value);
  }

  Future<void> setReduceMotion(bool value) async {
    reduceMotion.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_reduce_motion', value);
  }

  Future<void> setAccent(ThalabAccentPreset preset) async {
    Haptics.mediumImpact();
    accent.value = preset;
    _rebuildAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_accent_preset', preset.name);
    _refreshWidgets();
  }

  /// الويدجت تتبع وضع التطبيق ولونه: تُعاد رسمها فورًا بعد حفظ
  /// الاختيار بدل انتظار نبضة الدقيقة.
  void _refreshWidgets() {
    // بلا انتظار: تبديل الثيم لا يتعلق بقناة الويدجت أبدًا،
    // وإن لم تكن جاهزة تلحقها نبضة الدقيقة.
    const MethodChannel('com.au7md.thalab_app/widgets')
        .invokeMethod('refresh')
        .catchError((Object e) {
          ErrorLog.recordSwallowed(e, where: 'theme:widget-refresh');
          return null;
        });
  }

  /// يعيد بناء كل العناصر الحالية كي يظهر لون التمييز الجديد فوراً حتى في
  /// الويدجتات الثابتة (const) دون إعادة تشغيل التطبيق.
  void _rebuildAll() {
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.rootElement?.visitChildren(visit);
    });
  }

  Future<void> toggle() async {
    await setTheme(
      mode.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  /// الداكن فعليًا الآن: وضع صريح واحد من اثنين.
  bool get isDark => mode.value == ThemeMode.dark;
}

class ThalabTheme {
  static const Color creamBackground = ThalabPalette.ivory;
  static const Color cardSurface = ThalabPalette.cardLight;

  /// لون التمييز الحالي الفعلي (يتبع الأكسنت الذي اختاره
  /// المستخدم، وهادئًا بنيًا/مشمشيًا في الداكن المعتمد بدل
  /// الخام الصارخ — فكل مستعمليه القدامى يهدأون ليلًا تلقائيًا).
  static Color get foxOrange => ThemeController.instance.accent.value
      .primaryFor(ThemeController.instance.isDark);

  /// لون النص/الأيقونة فوق سطح بلون التمييز الحالي [foxOrange].
  /// استخدمه بدل `Colors.white` فوق الأكسنت: الأبيض يفشل في تباين
  /// AA فوق البرتقالي والزمردي (انظر [ThalabAccentPreset]).
  static Color get onAccent => ThemeController.instance.accent.value
      .onPrimaryFor(ThemeController.instance.isDark);

  /// لون النص/الأيقونة فوق سطح بلون التمييز الثانوي الحالي.
  static Color get onAccentSecondary => ThemeController.instance.accent.value
      .onSecondaryFor(ThemeController.instance.isDark);
  static const Color darkSlate = ThalabPalette.ink;
  static const Color mutedSlate = ThalabPalette.mutedLight;
  static const Color softBorder = ThalabPalette.borderLight;

  // ألوان الوضع الليلي
  /// ليلي دافئ من عائلة الهوية المشمسة، والبطاقة أفتح منه بوضوح
  /// — قاعدة/مرتفع متمايزان لا أسود واحد مسطح.
  static const Color darkBackground = ThalabPalette.night;
  static const Color darkCardSurface = ThalabPalette.nightCard;
  static const Color darkBorder = ThalabPalette.borderDark;
  static const Color darkTextPrimary = ThalabPalette.nightText;
  static const Color darkTextMuted = ThalabPalette.mutedDark;

  static ThemeData get lightTheme =>
      buildLightTheme(ThemeController.instance.accent.value);
  static ThemeData get darkTheme =>
      buildDarkTheme(ThemeController.instance.accent.value);

  /// مخطط ألوان كامل صريح لكل الواجهات: لا حاوية ولا خطأ ولا
  /// سطح عكسي يرجع لافتراضيات بذرة Material المشبعة. كل
  /// درجة مشتقة بهدوء من أسطح الثيم ولون التمييز المختار،
  /// فاتحًا وداكنًا، ومقدماتها مقروءة فوقها.
  static ColorScheme _calmScheme(
    ThalabAccentPreset preset,
    bool isDark,
    ThalabSurfaces surfaces,
  ) {
    Color blend(Color c, double a, Color base) =>
        Color.alphaBlend(c.withValues(alpha: a), base);
    final primary = preset.primaryFor(isDark);
    final secondary = isDark ? preset.darkSecondary : preset.secondary;
    final error = isDark ? const Color(0xFFE8A49C) : const Color(0xFFB3261E);
    return ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: primary,
      onPrimary: preset.onPrimaryFor(isDark),
      primaryContainer: blend(
        isDark ? preset.darkSecondary : primary,
        isDark ? 0.18 : 0.13,
        surfaces.card,
      ),
      onPrimaryContainer: preset.primaryOnSurface(isDark),
      secondary: secondary,
      onSecondary: preset.onSecondaryFor(isDark),
      secondaryContainer: blend(secondary, isDark ? 0.16 : 0.18, surfaces.card),
      onSecondaryContainer: surfaces.text,
      tertiary: isDark ? ThalabPalette.apricot : ThalabPalette.sageDeep,
      onTertiary: isDark ? const Color(0xFF241A12) : const Color(0xFFFFF7ED),
      tertiaryContainer: blend(
        isDark ? ThalabPalette.apricot : ThalabPalette.sage,
        isDark ? 0.16 : 0.18,
        surfaces.card,
      ),
      onTertiaryContainer: surfaces.text,
      error: error,
      onError: isDark ? const Color(0xFF3A1712) : Colors.white,
      errorContainer: blend(error, isDark ? 0.20 : 0.11, surfaces.card),
      onErrorContainer: isDark
          ? const Color(0xFFF6D9D4)
          : const Color(0xFF7A1A12),
      surface: surfaces.background,
      onSurface: surfaces.text,
      surfaceDim: isDark
          ? ThalabPalette.night
          : blend(surfaces.border, 0.45, surfaces.background),
      surfaceBright: surfaces.card,
      surfaceContainerLowest: surfaces.card,
      surfaceContainerLow: surfaces.card,
      surfaceContainer: surfaces.background,
      surfaceContainerHigh: blend(
        surfaces.border,
        isDark ? 0.55 : 0.40,
        surfaces.card,
      ),
      surfaceContainerHighest: blend(
        surfaces.border,
        isDark ? 0.85 : 0.65,
        surfaces.card,
      ),
      onSurfaceVariant: surfaces.muted,
      outline: blend(surfaces.muted, 0.55, surfaces.border),
      outlineVariant: surfaces.border,
      inverseSurface: surfaces.text,
      onInverseSurface: surfaces.background,
      inversePrimary: secondary,
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: Colors.transparent,
    );
  }

  /// الاحتياط الآمن لأي عائلة واجهة: الخط المحزوم الآخر فقط،
  /// فلا يسقط النص لخط منصة إن تعذّر تحميل المختار. لا خط جديد:
  /// العائلتان محزومتان أصلًا في pubspec (Cairo وReadex Pro).
  static List<String> _safeFallback(String family) => [
    for (final font in ThalabFont.values)
      if (font.family != family) font.family,
  ];

  /// الثيم النصي الأساسي مثبّت على Readex Pro المحزوم نفسه
  /// (عائلة `Readex Pro` في pubspec) لا عبر google_fonts: الحزمة
  /// تبحث عن `ReadexPro-*.ttf` في assets/google_fonts غير
  /// الموجودة، والتنزيل وقت التشغيل معطّل، فكانت العائلة
  /// `ReadexPro_regular` واحتياطها `ReadexPro` لا يُحمَّلان
  /// أبدًا ويسقط النص لخط المنصة صامتًا أينما استُعمل الثيم
  /// الأساسي بلا [applyFontFamily]، مع خطأ تحميل مطبوع كل
  /// بناء. المقاسات والأوزان من TextTheme الافتراضي كما كانت
  /// (هو نفسه ما كان readexProTextTheme يغلّفه).
  static TextTheme _pinnedBaseTextTheme(TextTheme base) => base.apply(
    fontFamily: ThalabFont.readexPro.family,
    fontFamilyFallback: _safeFallback(ThalabFont.readexPro.family),
  );

  static ThemeData buildLightTheme(ThalabAccentPreset preset) {
    final baseTextTheme = _pinnedBaseTextTheme(ThemeData.light().textTheme);
    final surfaces = preset.surfaces(false);

    return _withComponentThemes(
      ThemeData(
        useMaterial3: true,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: ThalabPageTransitionsBuilder(),
            TargetPlatform.iOS: ThalabPageTransitionsBuilder(),
          },
        ),
        brightness: Brightness.light,
        // شفاف: تدرّج «سماوي» خلف كل الشاشات من MaterialApp.builder.
        scaffoldBackgroundColor: Colors.transparent,
        cardColor: surfaces.card,
        dividerColor: surfaces.border,
        extensions: [surfaces],
        primaryColor: preset.primary,
        colorScheme: _calmScheme(preset, false, surfaces),
        textTheme: baseTextTheme.copyWith(
          bodyLarge: baseTextTheme.bodyLarge?.copyWith(
            color: surfaces.text,
            height: 1.6,
          ),
          bodyMedium: baseTextTheme.bodyMedium?.copyWith(
            color: surfaces.text,
            height: 1.5,
          ),
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            color: surfaces.text,
            fontWeight: FontWeight.bold,
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: surfaces.card,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          titleTextStyle: TextStyle(
            fontFamily: ThalabFont.readexPro.family,
            fontFamilyFallback: _safeFallback(ThalabFont.readexPro.family),
            color: surfaces.text,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: IconThemeData(color: surfaces.text),
        ),
      ),
      preset,
    );
  }

  static ThemeData buildDarkTheme(ThalabAccentPreset preset) {
    final baseTextTheme = _pinnedBaseTextTheme(ThemeData.dark().textTheme);
    final surfaces = preset.surfaces(true);

    return _withComponentThemes(
      ThemeData(
        useMaterial3: true,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: ThalabPageTransitionsBuilder(),
            TargetPlatform.iOS: ThalabPageTransitionsBuilder(),
          },
        ),
        brightness: Brightness.dark,
        // شفاف: خلفية الداكن الهادئ خلف كل الشاشات من
        // MaterialApp.builder (ThalabBackground).
        scaffoldBackgroundColor: Colors.transparent,
        cardColor: surfaces.card,
        dividerColor: surfaces.border,
        extensions: [surfaces],
        // الأساسي/الثانوي الهادئان ليلًا (بني دافئ/مشمشي
        // للبرتقالي) وبذرة منهما حتى لا تولّد الحاويات صراخًا.
        primaryColor: preset.darkPrimary,
        colorScheme: _calmScheme(preset, true, surfaces),
        textTheme: baseTextTheme.copyWith(
          bodyLarge: baseTextTheme.bodyLarge?.copyWith(
            color: surfaces.text,
            height: 1.6,
          ),
          bodyMedium: baseTextTheme.bodyMedium?.copyWith(
            color: surfaces.text,
            height: 1.5,
          ),
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            color: surfaces.text,
            fontWeight: FontWeight.bold,
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: surfaces.card,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
          titleTextStyle: TextStyle(
            fontFamily: ThalabFont.readexPro.family,
            fontFamilyFallback: _safeFallback(ThalabFont.readexPro.family),
            color: surfaces.text,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: IconThemeData(color: surfaces.text),
        ),
      ),
      preset,
    );
  }

  /// يطبّق عائلة خط الواجهة المختارة على كل نصوص الثيم.
  ///
  /// `TextTheme.apply` وحدها لا تكفي: ثيمات المكونات تحدد أحجامًا
  /// وأوزانًا بلا عائلة (القوائم والأزرار والخانات والحوارات
  /// والتلميحات والمنتقيات والتنقل والبحث…)، فكانت تأخذ خط المنصة
  /// بدل خط التطبيق. هنا تُضاف العائلة فقط؛ لا يتغير لون أو حجم
  /// أو وزن أو تباعد، وتبقى حالات WidgetState كما هي.
  static ThemeData applyFontFamily(ThemeData theme, String family) {
    // العائلة واحتياطها الآمن (الخط المحزوم الآخر) معًا دائمًا:
    // الاحتياط القديم القادم مع النمط لا يبقى، فلا اسم عائلة
    // غير محزوم يتسرّب لأي نص في الثيم.
    final fallback = _safeFallback(family);
    TextStyle? withFamily(TextStyle? style) =>
        style?.copyWith(fontFamily: family, fontFamilyFallback: fallback);

    WidgetStateProperty<TextStyle?>? stateText(
      WidgetStateProperty<TextStyle?>? property,
    ) {
      if (property == null) return null;
      return WidgetStateProperty.resolveWith(
        (states) => withFamily(property.resolve(states)),
      );
    }

    ButtonStyle? buttonStyle(ButtonStyle? style) =>
        style?.copyWith(textStyle: stateText(style.textStyle));

    final input = theme.inputDecorationTheme;
    final chip = theme.chipTheme;
    final datePicker = theme.datePickerTheme;
    final timePicker = theme.timePickerTheme;

    return theme.copyWith(
      textTheme: theme.textTheme.apply(
        fontFamily: family,
        fontFamilyFallback: fallback,
      ),
      primaryTextTheme: theme.primaryTextTheme.apply(
        fontFamily: family,
        fontFamilyFallback: fallback,
      ),
      appBarTheme: theme.appBarTheme.copyWith(
        titleTextStyle: withFamily(theme.appBarTheme.titleTextStyle),
        toolbarTextStyle: withFamily(theme.appBarTheme.toolbarTextStyle),
      ),
      badgeTheme: theme.badgeTheme.copyWith(
        textStyle: withFamily(theme.badgeTheme.textStyle),
      ),
      bannerTheme: theme.bannerTheme.copyWith(
        contentTextStyle: withFamily(theme.bannerTheme.contentTextStyle),
      ),
      bottomNavigationBarTheme: theme.bottomNavigationBarTheme.copyWith(
        selectedLabelStyle: withFamily(
          theme.bottomNavigationBarTheme.selectedLabelStyle,
        ),
        unselectedLabelStyle: withFamily(
          theme.bottomNavigationBarTheme.unselectedLabelStyle,
        ),
      ),
      chipTheme: chip.copyWith(
        labelStyle: withFamily(chip.labelStyle),
        secondaryLabelStyle: withFamily(chip.secondaryLabelStyle),
      ),
      dataTableTheme: theme.dataTableTheme.copyWith(
        dataTextStyle: withFamily(theme.dataTableTheme.dataTextStyle),
        headingTextStyle: withFamily(theme.dataTableTheme.headingTextStyle),
      ),
      datePickerTheme: datePicker.copyWith(
        headerHeadlineStyle: withFamily(datePicker.headerHeadlineStyle),
        headerHelpStyle: withFamily(datePicker.headerHelpStyle),
        weekdayStyle: withFamily(datePicker.weekdayStyle),
        dayStyle: withFamily(datePicker.dayStyle),
        yearStyle: withFamily(datePicker.yearStyle),
        rangePickerHeaderHeadlineStyle: withFamily(
          datePicker.rangePickerHeaderHeadlineStyle,
        ),
        rangePickerHeaderHelpStyle: withFamily(
          datePicker.rangePickerHeaderHelpStyle,
        ),
        cancelButtonStyle: buttonStyle(datePicker.cancelButtonStyle),
        confirmButtonStyle: buttonStyle(datePicker.confirmButtonStyle),
        toggleButtonTextStyle: withFamily(datePicker.toggleButtonTextStyle),
      ),
      dialogTheme: theme.dialogTheme.copyWith(
        titleTextStyle: withFamily(theme.dialogTheme.titleTextStyle),
        contentTextStyle: withFamily(theme.dialogTheme.contentTextStyle),
      ),
      dropdownMenuTheme: theme.dropdownMenuTheme.copyWith(
        textStyle: withFamily(theme.dropdownMenuTheme.textStyle),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: buttonStyle(theme.elevatedButtonTheme.style),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: buttonStyle(theme.filledButtonTheme.style),
      ),
      floatingActionButtonTheme: theme.floatingActionButtonTheme.copyWith(
        extendedTextStyle: withFamily(
          theme.floatingActionButtonTheme.extendedTextStyle,
        ),
      ),
      inputDecorationTheme: input.copyWith(
        labelStyle: withFamily(input.labelStyle),
        floatingLabelStyle: withFamily(input.floatingLabelStyle),
        helperStyle: withFamily(input.helperStyle),
        hintStyle: withFamily(input.hintStyle),
        errorStyle: withFamily(input.errorStyle),
        prefixStyle: withFamily(input.prefixStyle),
        suffixStyle: withFamily(input.suffixStyle),
        counterStyle: withFamily(input.counterStyle),
      ),
      listTileTheme: theme.listTileTheme.copyWith(
        titleTextStyle: withFamily(theme.listTileTheme.titleTextStyle),
        subtitleTextStyle: withFamily(theme.listTileTheme.subtitleTextStyle),
        leadingAndTrailingTextStyle: withFamily(
          theme.listTileTheme.leadingAndTrailingTextStyle,
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: buttonStyle(theme.menuButtonTheme.style),
      ),
      navigationBarTheme: theme.navigationBarTheme.copyWith(
        labelTextStyle: stateText(theme.navigationBarTheme.labelTextStyle),
      ),
      navigationDrawerTheme: theme.navigationDrawerTheme.copyWith(
        labelTextStyle: stateText(theme.navigationDrawerTheme.labelTextStyle),
      ),
      navigationRailTheme: theme.navigationRailTheme.copyWith(
        selectedLabelTextStyle: withFamily(
          theme.navigationRailTheme.selectedLabelTextStyle,
        ),
        unselectedLabelTextStyle: withFamily(
          theme.navigationRailTheme.unselectedLabelTextStyle,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttonStyle(theme.outlinedButtonTheme.style),
      ),
      popupMenuTheme: theme.popupMenuTheme.copyWith(
        textStyle: withFamily(theme.popupMenuTheme.textStyle),
        labelTextStyle: stateText(theme.popupMenuTheme.labelTextStyle),
      ),
      searchBarTheme: theme.searchBarTheme.copyWith(
        textStyle: stateText(theme.searchBarTheme.textStyle),
        hintStyle: stateText(theme.searchBarTheme.hintStyle),
      ),
      searchViewTheme: theme.searchViewTheme.copyWith(
        headerTextStyle: withFamily(theme.searchViewTheme.headerTextStyle),
        headerHintStyle: withFamily(theme.searchViewTheme.headerHintStyle),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: buttonStyle(theme.segmentedButtonTheme.style),
      ),
      sliderTheme: theme.sliderTheme.copyWith(
        valueIndicatorTextStyle: withFamily(
          theme.sliderTheme.valueIndicatorTextStyle,
        ),
      ),
      snackBarTheme: theme.snackBarTheme.copyWith(
        contentTextStyle: withFamily(theme.snackBarTheme.contentTextStyle),
      ),
      tabBarTheme: theme.tabBarTheme.copyWith(
        labelStyle: withFamily(theme.tabBarTheme.labelStyle),
        unselectedLabelStyle: withFamily(
          theme.tabBarTheme.unselectedLabelStyle,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: buttonStyle(theme.textButtonTheme.style),
      ),
      timePickerTheme: timePicker.copyWith(
        cancelButtonStyle: buttonStyle(timePicker.cancelButtonStyle),
        confirmButtonStyle: buttonStyle(timePicker.confirmButtonStyle),
        dayPeriodTextStyle: withFamily(timePicker.dayPeriodTextStyle),
        dialTextStyle: withFamily(timePicker.dialTextStyle),
        helpTextStyle: withFamily(timePicker.helpTextStyle),
        hourMinuteTextStyle: withFamily(timePicker.hourMinuteTextStyle),
        timeSelectorSeparatorTextStyle: stateText(
          timePicker.timeSelectorSeparatorTextStyle,
        ),
      ),
      toggleButtonsTheme: theme.toggleButtonsTheme.copyWith(
        textStyle: withFamily(theme.toggleButtonsTheme.textStyle),
      ),
      tooltipTheme: theme.tooltipTheme.copyWith(
        textStyle: withFamily(theme.tooltipTheme.textStyle),
      ),
    );
  }

  /// ثيمات مكونات موحدة من رموز التصميم: قبلها كانت البطاقات والأزرار
  /// والحوارات والحقول تأخذ افتراضيات Material من لون البذرة، فتبدو
  /// كل شاشة ترقّع شكلها يدويًا. القيم من الأسلوب الغالب فعليًا في
  /// التطبيق (زوايا 16–28، زر أساسي بلون التمييز ومقدمة onAccent).
  static ThemeData _withComponentThemes(
    ThemeData base,
    ThalabAccentPreset preset,
  ) {
    final isDark = base.brightness == Brightness.dark;
    final surfaces = preset.surfaces(isDark);
    final cardBg = surfaces.card;
    final border = surfaces.border;
    final text = surfaces.text;
    final muted = surfaces.muted;
    // النشط الفعلي: خام فاتحًا وبني دافئ هادئ داكنًا، ولمسته
    // مشمشية خفيفة ليلًا — كل مكونات Material من هنا.
    final active = preset.primaryFor(isDark);
    final onActive = preset.onPrimaryFor(isDark);
    final touch = isDark ? preset.darkSecondary : preset.primary;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ThalabRadius.md),
    );
    return base.copyWith(
      cardTheme: CardThemeData(
        // زجاجية خفيفة جدًا فوق خلفية التطبيق المعتمدة: تلمح
        // الخلفية دون أن يتأثر تباين النص فوق البطاقة.
        color: cardBg.withValues(alpha: isDark ? 0.92 : 0.94),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: ThalabRadius.cardAll,
          side: BorderSide(color: border),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: active,
          foregroundColor: onActive,
          minimumSize: const Size(0, 48),
          shape: buttonShape,
          textStyle: const TextStyle(
            fontSize: ThalabType.bodyLg,
            fontWeight: ThalabType.bold,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: active,
          foregroundColor: onActive,
          minimumSize: const Size(0, 48),
          shape: buttonShape,
          textStyle: const TextStyle(
            fontSize: ThalabType.bodyLg,
            fontWeight: ThalabType.bold,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: preset.primaryOnSurface(isDark),
          minimumSize: const Size(0, ThalabTouch.min),
          side: BorderSide(
            color: Color.alphaBlend(
              touch.withValues(alpha: isDark ? 0.32 : 0.38),
              border,
            ),
          ),
          shape: buttonShape,
          textStyle: const TextStyle(
            fontSize: ThalabType.body,
            fontWeight: ThalabType.bold,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: preset.primaryOnSurface(isDark),
          minimumSize: const Size(0, ThalabTouch.min),
          textStyle: const TextStyle(
            inherit: false,
            fontSize: ThalabType.body,
            fontWeight: ThalabType.bold,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaces.background,
        hintStyle: TextStyle(color: muted, fontSize: ThalabType.body),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          borderSide: BorderSide(
            color: preset.primaryIconOnSurface(isDark),
            width: 1.6,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: ThalabRadius.cardAll),
        titleTextStyle: TextStyle(
          color: text,
          fontSize: ThalabType.title,
          fontWeight: ThalabType.heavy,
        ),
        contentTextStyle: TextStyle(
          color: text,
          fontSize: ThalabType.body,
          height: 1.6,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(ThalabRadius.sheet),
          ),
        ),
        showDragHandle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? surfaces.card : surfaces.text,
        contentTextStyle: TextStyle(
          color: isDark ? surfaces.text : surfaces.background,
          fontSize: ThalabType.body,
          fontWeight: ThalabType.medium,
        ),
        shape: RoundedRectangleBorder(borderRadius: ThalabRadius.mdAll),
        behavior: SnackBarBehavior.floating,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: cardBg,
        selectedColor: touch.withValues(alpha: isDark ? 0.11 : 0.20),
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: ThalabRadius.pillAll),
        labelStyle: TextStyle(
          color: text,
          fontSize: ThalabType.bodySm,
          fontWeight: ThalabType.bold,
        ),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: preset.primaryIconOnSurface(isDark),
        thumbColor: preset.primaryIconOnSurface(isDark),
        inactiveTrackColor: touch.withValues(alpha: isDark ? 0.18 : 0.2),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onActive : muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              // ليلًا مسار بني دافئ بمقبض عاجي، لا مشمشي فاتح
              // يبتلع المقبض؛ فاتحًا كما كان.
              ? (isDark ? active : preset.primaryIconOnSurface(isDark))
              : border,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: preset.primaryIconOnSurface(isDark),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 0.8),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(ThalabTouch.min, ThalabTouch.min),
        ),
      ),
      // قوائم/منتقيات/تلميحات/خانات من أسطح الثيم نفسها:
      // لا ترجع لافتراضيات البذرة في الداكن أو مع لون آخر.
      popupMenuTheme: PopupMenuThemeData(
        color: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          side: BorderSide(color: border),
        ),
        textStyle: TextStyle(color: text, fontSize: ThalabType.body),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(color: text, fontSize: ThalabType.body),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: cardBg,
          foregroundColor: text,
          selectedBackgroundColor: active,
          selectedForegroundColor: onActive,
          side: BorderSide(color: border),
          textStyle: const TextStyle(
            fontSize: ThalabType.bodySm,
            fontWeight: ThalabType.bold,
          ),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: active,
        headerForegroundColor: onActive,
        dayForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onActive : text,
        ),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? active : null,
        ),
        todayForegroundColor: WidgetStatePropertyAll(
          preset.primaryOnSurface(isDark),
        ),
        todayBorder: BorderSide(color: preset.primaryIconOnSurface(isDark)),
        yearForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onActive : text,
        ),
        yearBackgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? active : null,
        ),
        shape: RoundedRectangleBorder(borderRadius: ThalabRadius.cardAll),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: cardBg,
        hourMinuteTextColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onActive : text,
        ),
        hourMinuteColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? active
              : surfaces.background,
        ),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onActive : text,
        ),
        dayPeriodColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? active
              : surfaces.background,
        ),
        dialHandColor: preset.primaryIconOnSurface(isDark),
        dialBackgroundColor: surfaces.background,
        dialTextColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onActive : text,
        ),
        entryModeIconColor: preset.primaryIconOnSurface(isDark),
        shape: RoundedRectangleBorder(borderRadius: ThalabRadius.cardAll),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? surfaces.card : surfaces.text,
          borderRadius: BorderRadius.circular(ThalabRadius.sm),
          border: Border.all(color: border),
        ),
        textStyle: TextStyle(
          color: isDark ? surfaces.text : surfaces.background,
          fontSize: ThalabType.bodySm,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? active : null,
        ),
        checkColor: WidgetStatePropertyAll(onActive),
        side: BorderSide(color: muted),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? preset.primaryIconOnSurface(isDark)
              : muted,
        ),
      ),
      // بقية مكونات Material من الأسطح نفسها، حتى لا تظهر
      // أي واجهة بلون بذرة غريب عن بقية التطبيق.
      iconTheme: IconThemeData(color: text),
      primaryIconTheme: IconThemeData(color: text),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: active,
        foregroundColor: onActive,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.lg),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        indicatorColor: touch.withValues(alpha: isDark ? 0.16 : 0.20),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? preset.primaryOnSurface(isDark)
                : muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected) ? text : muted,
            fontSize: ThalabType.caption,
            fontWeight: ThalabType.bold,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: preset.primaryOnSurface(isDark),
        unselectedLabelColor: muted,
        indicatorColor: preset.primaryIconOnSurface(isDark),
        dividerColor: border,
        labelStyle: const TextStyle(
          fontSize: ThalabType.body,
          fontWeight: ThalabType.bold,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: ThalabType.body,
          fontWeight: ThalabType.medium,
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: active,
        textColor: onActive,
        textStyle: const TextStyle(
          fontSize: ThalabType.caption,
          fontWeight: ThalabType.bold,
        ),
      ),
      bannerTheme: MaterialBannerThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        contentTextStyle: TextStyle(color: text, fontSize: ThalabType.body),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadiusDirectional.horizontal(
            end: Radius.circular(ThalabRadius.sheet),
          ),
        ),
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(surfaces.background),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStatePropertyAll(BorderSide(color: border)),
        hintStyle: WidgetStatePropertyAll(
          TextStyle(color: muted, fontSize: ThalabType.body),
        ),
        textStyle: WidgetStatePropertyAll(
          TextStyle(color: text, fontSize: ThalabType.body),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ThalabRadius.md),
          ),
        ),
      ),
      searchViewTheme: SearchViewThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        headerHintStyle: TextStyle(color: muted, fontSize: ThalabType.body),
        headerTextStyle: TextStyle(color: text, fontSize: ThalabType.body),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: cardBg,
        collapsedBackgroundColor: cardBg,
        iconColor: preset.primaryIconOnSurface(isDark),
        collapsedIconColor: muted,
        textColor: text,
        collapsedTextColor: text,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          side: BorderSide(color: border),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          side: BorderSide(color: border),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: preset.primaryIconOnSurface(isDark),
        selectionColor: touch.withValues(alpha: isDark ? 0.28 : 0.24),
        selectionHandleColor: preset.primaryIconOnSurface(isDark),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          muted.withValues(alpha: isDark ? 0.45 : 0.40),
        ),
        trackColor: const WidgetStatePropertyAll(Colors.transparent),
        radius: const Radius.circular(ThalabRadius.pill),
        thickness: const WidgetStatePropertyAll(4),
      ),
      listTileTheme: ListTileThemeData(
        minTileHeight: 56,
        iconColor: preset.primaryIconOnSurface(isDark),
        titleTextStyle: TextStyle(
          color: text,
          fontSize: ThalabType.bodyLg,
          fontWeight: ThalabType.bold,
        ),
        subtitleTextStyle: TextStyle(color: muted, fontSize: ThalabType.bodySm),
      ),
    );
  }
}
