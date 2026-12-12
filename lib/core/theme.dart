// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'page_transitions.dart';

enum ThalabAccentPreset {
  foxOrange('برتقالي الثعلب', Color(0xFFE86A17), Color(0xFFFF8C3B)),
  royalBlue('الأزرق الملكي', Color(0xFF2563EB), Color(0xFF60A5FA)),
  emerald('الأخضر الزمردي', Color(0xFF059669), Color(0xFF34D399)),
  amethyst('البنفسجي الفاخر', Color(0xFF7C3AED), Color(0xFFA78BFA)),
  crimson('الياقوتي الدافئ', Color(0xFFE11D48), Color(0xFFFB7185));

  final String label;
  final Color primary;
  final Color secondary;
  const ThalabAccentPreset(this.label, this.primary, this.secondary);
}

class ThemeController {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.light);
  final ValueNotifier<ThalabAccentPreset> accent =
      ValueNotifier(ThalabAccentPreset.foxOrange);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('app_theme_mode') ?? 'light';
    mode.value = saved == 'dark' ? ThemeMode.dark : ThemeMode.light;

    final savedAccent = prefs.getString('app_accent_preset') ?? 'foxOrange';
    accent.value = ThalabAccentPreset.values.firstWhere(
      (e) => e.name == savedAccent,
      orElse: () => ThalabAccentPreset.foxOrange,
    );
  }

  Future<void> setTheme(ThemeMode newMode) async {
    mode.value = newMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'app_theme_mode',
      newMode == ThemeMode.dark ? 'dark' : 'light',
    );
  }

  Future<void> setAccent(ThalabAccentPreset preset) async {
    accent.value = preset;
    _rebuildAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_accent_preset', preset.name);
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

  bool get isDark => mode.value == ThemeMode.dark;
  Color get primaryColor => accent.value.primary;
  Color get secondaryColor => accent.value.secondary;
}

class ThalabTheme {
  static const Color creamBackground = Color(0xFFFFF8F0);
  static const Color cardSurface = Color(0xFFFFFFFF);

  /// لون التمييز الحالي (يتبع الأكسنت الذي اختاره المستخدم في الإعدادات).
  static Color get foxOrange => ThemeController.instance.accent.value.primary;
  static Color get foxOrangeLight =>
      ThemeController.instance.accent.value.secondary;
  static const Color darkSlate = Color(0xFF22252A);
  static const Color mutedSlate = Color(0xFF6B7280);
  static const Color softBorder = Color(0xFFF2E6D8);

  // ألوان الوضع الليلي
  static const Color darkBackground = Color(0xFF121316);
  static const Color darkCardSurface = Color(0xFF1C1E22);
  static const Color darkBorder = Color(0xFF2C2F36);
  static const Color darkTextPrimary = Color(0xFFF3F4F6);
  static const Color darkTextMuted = Color(0xFF9CA3AF);

  static Color dynamicPrimary(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  static ThemeData get lightTheme =>
      buildLightTheme(ThemeController.instance.accent.value);
  static ThemeData get darkTheme =>
      buildDarkTheme(ThemeController.instance.accent.value);

  static ThemeData buildLightTheme(ThalabAccentPreset preset) {
    final baseTextTheme = GoogleFonts.readexProTextTheme();

    return ThemeData(
      useMaterial3: true,
      // الخط الافتراضي لكل نص مش محدد بخط صريح (شريط التنقّل، أزرار، تلميحات).
      // من غيره النص ده بيقع على خط النظام فيبان مختلف عن باقي التطبيق.
      fontFamily: 'ReadexPro',
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ThalabPageTransitionsBuilder(),
          TargetPlatform.iOS: ThalabPageTransitionsBuilder(),
        },
      ),
      brightness: Brightness.light,
      scaffoldBackgroundColor: creamBackground,
      cardColor: cardSurface,
      dividerColor: softBorder,
      primaryColor: preset.primary,
      colorScheme: ColorScheme.fromSeed(
        seedColor: preset.primary,
        primary: preset.primary,
        secondary: preset.secondary,
        brightness: Brightness.light,
        surface: creamBackground,
        onSurface: darkSlate,
      ),
      textTheme: baseTextTheme.copyWith(
        bodyLarge:
            baseTextTheme.bodyLarge?.copyWith(color: darkSlate, height: 1.6),
        bodyMedium:
            baseTextTheme.bodyMedium?.copyWith(color: darkSlate, height: 1.5),
        titleLarge: baseTextTheme.titleLarge?.copyWith(
          color: darkSlate,
          fontWeight: FontWeight.bold,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: creamBackground,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        titleTextStyle: GoogleFonts.readexPro(
          color: darkSlate,
          fontSize: 19,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: darkSlate),
      ),
    );
  }

  static ThemeData buildDarkTheme(ThalabAccentPreset preset) {
    final baseTextTheme =
        GoogleFonts.readexProTextTheme(ThemeData.dark().textTheme);

    return ThemeData(
      useMaterial3: true,
      // الخط الافتراضي لكل نص مش محدد بخط صريح (شريط التنقّل، أزرار، تلميحات).
      // من غيره النص ده بيقع على خط النظام فيبان مختلف عن باقي التطبيق.
      fontFamily: 'ReadexPro',
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ThalabPageTransitionsBuilder(),
          TargetPlatform.iOS: ThalabPageTransitionsBuilder(),
        },
      ),
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBackground,
      cardColor: darkCardSurface,
      dividerColor: darkBorder,
      primaryColor: preset.primary,
      colorScheme: ColorScheme.fromSeed(
        seedColor: preset.primary,
        primary: preset.primary,
        secondary: preset.secondary,
        brightness: Brightness.dark,
        surface: darkBackground,
        onSurface: darkTextPrimary,
      ),
      textTheme: baseTextTheme.copyWith(
        bodyLarge: baseTextTheme.bodyLarge
            ?.copyWith(color: darkTextPrimary, height: 1.6),
        bodyMedium: baseTextTheme.bodyMedium
            ?.copyWith(color: darkTextPrimary, height: 1.5),
        titleLarge: baseTextTheme.titleLarge?.copyWith(
          color: darkTextPrimary,
          fontWeight: FontWeight.bold,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: darkBackground,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        titleTextStyle: GoogleFonts.readexPro(
          color: darkTextPrimary,
          fontSize: 19,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: darkTextPrimary),
      ),
    );
  }
}
