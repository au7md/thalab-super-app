// هوية «نهاري مشمس»: كريمي دافئ + زيتوني + ذهبي، بنسخة نهار ونسخة ليل.
//
// اتجاه اختاره أحمد في 2026-12-14 (بعد ما رفض اتجاهات الهادئ الروحاني
// والزجاج والبنفسجي V6). القيم هنا منقولة من توكنز الموك-أب نفسه:
// خلفية كريمي FCF4E3، أسطح بيضاء، حبر زيتوني 2E3A1C، زيتوني 5E6B34،
// ذهبي B5811F وE0B14E، وليل 0E1609 بأسطح 1B2713 و141F0E.
//
// القاعدة: مفيش لون خام في أي ويدجت. كل لون أو تدرّج أو ظل يجي من هنا،
// عشان تغيير الهوية يبقى في ملف واحد بدل 655 لون صلب في الشاشات.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// لوحة ألوان الهوية. نسختان ثابتتان، والاختيار بحسب سطوع الثيم.
@immutable
class SunnyPalette {
  const SunnyPalette({
    required this.isNight,
    required this.background,
    required this.card,
    required this.sheet,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.olive,
    required this.oliveDeep,
    required this.gold,
    required this.goldLight,
    required this.goldDeep,
    required this.onGold,
    required this.ok,
    required this.edge,
    required this.edgeSoft,
    required this.shadow,
    required this.skyStart,
    required this.skyEnd,
    required this.groundStart,
    required this.groundEnd,
    required this.diamondLight,
    required this.diamondMid,
    required this.diamondDeep,
    required this.bloomStart,
    required this.bloomEnd,
    required this.fadeStart,
    required this.fadeEnd,
    required this.scrim,
    required this.patternOpacity,
  });

  /// تختار اللوحة حسب سطوع الثيم الحالي.
  static SunnyPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : day;

  final bool isNight;
  final Color background;
  final Color card;
  final Color sheet;

  /// حبر أساسي وثانوي وثالث، الثلاثة يمرّون فوق [background] و[card].
  final Color ink;
  final Color ink2;
  final Color ink3;

  final Color olive;
  final Color oliveDeep;
  final Color gold;
  final Color goldLight;
  final Color goldDeep;

  /// النص فوق التدرّج الذهبي. غامق كفاية لـAA (4.5:1) فوق أغمق
  /// درجة في التدرّج، بخلاف [oliveDeep] اللي بيقف عند 3:1.
  final Color onGold;
  final Color ok;

  /// حافة ذهبية رفيعة للبطاقات، ونسختها الأهدأ للفواصل.
  final Color edge;
  final Color edgeSoft;

  /// ظل ملوّن (بني دافئ نهارًا، أسود ليليًا) بدل الرمادي المسطّح.
  final Color shadow;

  final Color skyStart;
  final Color skyEnd;
  final Color groundStart;
  final Color groundEnd;
  final Color diamondLight;
  final Color diamondMid;
  final Color diamondDeep;
  final Color bloomStart;
  final Color bloomEnd;
  final Color fadeStart;
  final Color fadeEnd;
  final Color scrim;

  /// شدة النقشة الهندسية فوق الخلفية (0.08 نهارًا، 0.20 ليليًا).
  final double patternOpacity;

  /// الذهبي كنص: النهار يغمّق لحد ما يعدّي AA فوق الأسطح البيضاء،
  /// والليل الذهبي نفسه فاتح كفاية. الأسطح والأيقونات تاخد [gold].
  Color get goldText => isNight ? gold : goldDeep;

  /// تدرّج سماء الهيرو.
  LinearGradient get skyGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [skyStart, skyEnd],
  );

  /// تدرّج أرض الهيرو (تحت السماء مباشرة).
  LinearGradient get groundGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [groundStart, groundEnd],
  );

  /// تدرّج توهّج الشمس.
  RadialGradient get bloomGradient =>
      RadialGradient(colors: [bloomEnd, bloomStart]);

  /// تدرّج علامة المعيّن اللي قبل عناوين الأقسام.
  LinearGradient get diamondGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [diamondLight, diamondMid, diamondDeep],
  );

  /// تدرّج البلاطات الذهبية (الأدوات).
  LinearGradient get goldGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldLight, gold],
  );

  /// تدرّج تفتيح آخر الهيرو لحد لون الشيت، عشان الانتقال مايبقاش خط.
  LinearGradient get fadeGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [fadeStart, fadeEnd],
  );

  static const SunnyPalette day = SunnyPalette(
    isNight: false,
    background: Color(0xFFFCF4E3),
    card: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFCF4),
    ink: Color(0xFF2E3A1C),
    ink2: Color(0xB82E3A1C),
    ink3: Color(0x9E2E3A1C),
    olive: Color(0xFF5E6B34),
    oliveDeep: Color(0xFF39461C),
    gold: Color(0xFFB5811F),
    goldLight: Color(0xFFE0B14E),
    goldDeep: Color(0xFF8A6414),
    onGold: Color(0xFF1E2410),
    ok: Color(0xFF2E7D5B),
    edge: Color(0x4DB5811F),
    edgeSoft: Color(0x26B5811F),
    shadow: Color(0x735A4014),
    skyStart: Color(0xFFF7E5C0),
    skyEnd: Color(0xFFECD3A4),
    groundStart: Color(0xFFE8D3A6),
    groundEnd: Color(0xFFDBC290),
    diamondLight: Color(0xFFFFF3CB),
    diamondMid: Color(0xFFE2B54C),
    diamondDeep: Color(0xFFA9741F),
    bloomStart: Color(0x00FFD682),
    bloomEnd: Color(0x8CFFD682),
    fadeStart: Color(0x00FFFAF2),
    fadeEnd: Color(0xFFFFFAF2),
    scrim: Color(0x8CFFFAF2),
    patternOpacity: 0.08,
  );

  static const SunnyPalette night = SunnyPalette(
    isNight: true,
    background: Color(0xFF0E1609),
    card: Color(0xFF1B2713),
    sheet: Color(0xFF141F0E),
    ink: Color(0xFFF7F2DD),
    ink2: Color(0xBDF7F2DD),
    ink3: Color(0x7AF7F2DD),
    olive: Color(0xFFA9C77A),
    oliveDeep: Color(0xFFD9E8B8),
    gold: Color(0xFFE8C46A),
    goldLight: Color(0xFFF3D98F),
    goldDeep: Color(0xFFF0D79B),
    onGold: Color(0xFF141F0E),
    ok: Color(0xFF7ED9A8),
    edge: Color(0x4DE8C46A),
    edgeSoft: Color(0x24E8C46A),
    shadow: Color(0xD9000000),
    skyStart: Color(0xFF1F2F15),
    skyEnd: Color(0xFF16240F),
    groundStart: Color(0xFF26381B),
    groundEnd: Color(0xFF1A2A12),
    diamondLight: Color(0xFFFFEFC0),
    diamondMid: Color(0xFFDCB248),
    diamondDeep: Color(0xFF8A6414),
    bloomStart: Color(0x00F0CE86),
    bloomEnd: Color(0x47F0CE86),
    fadeStart: Color(0x000A1207),
    fadeEnd: Color(0xFF0A1207),
    scrim: Color(0x8C0A1207),
    patternOpacity: 0.20,
  );
}

/// سلّم المسافات (مضاعفات 4، بنفس منطق ThalabSpacing القديم).
abstract final class SunnySpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 12;
  static const double xl = 14;
  static const double xxl = 16;
  static const double page = 22;
  static const double hero = 28;
}

/// أنصاف الأقطار. البلاطة قوسها فوق (26) وقاعدتها شبه مستقيمة (6)،
/// وده شكل مميز في الهوية مش مجرد رقم.
abstract final class SunnyRadius {
  static const double card = 18;
  static const double sheet = 26;
  static const double tileTop = 26;
  static const double tileBottom = 6;
  static const double chip = 14;
  static const double pill = 999;

  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius sheetTop = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
  static const BorderRadius tileArch = BorderRadius.only(
    topLeft: Radius.circular(tileTop),
    topRight: Radius.circular(tileTop),
    bottomLeft: Radius.circular(tileBottom),
    bottomRight: Radius.circular(tileBottom),
  );
  static const BorderRadius chipAll = BorderRadius.all(Radius.circular(chip));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
}

/// سلّم الطباعة. الأرقام العربية محتاجة سطر أطول، فـ[bodyLineHeight] 1.6.
abstract final class SunnyType {
  static const double label = 11;
  static const double caption = 12;
  static const double body = 13;
  static const double bodyLg = 15;
  static const double title = 17;
  static const double headline = 22;
  static const double display = 40;

  static const double bodyLineHeight = 1.6;
  static const double captionLineHeight = 1.45;

  static const FontWeight light = FontWeight.w300;
  static const FontWeight regular = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight semibold = FontWeight.w600;
  static const FontWeight bold = FontWeight.w700;
}

/// أحجام الأيقونات.
abstract final class SunnyIcon {
  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
}

/// أصغر هدف لمس مقبول.
abstract final class SunnyTouch {
  static const double min = 48;
}

/// مدد الحركة، وتُلغى من [SunnyMotion.reduced] عند تقليل الحركة.
abstract final class SunnyMotion {
  static const Duration quick = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration entrance = Duration(milliseconds: 420);

  /// هل النظام طالب تقليل الحركة؟ (بديل MediaQuery.disableAnimations)
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// المدة الفعلية: صفر عند تقليل الحركة.
  static Duration effective(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}

/// ظلال الهوية: بني دافئ نهارًا وأسود ليليًا، ومفيش رمادي مسطّح.
abstract final class SunnyElevation {
  static List<BoxShadow> card(SunnyPalette p) => [
    BoxShadow(
      color: p.shadow,
      blurRadius: 22,
      offset: const Offset(0, 10),
      spreadRadius: -14,
    ),
  ];

  static List<BoxShadow> soft(SunnyPalette p) => [
    BoxShadow(
      color: p.shadow,
      blurRadius: 14,
      offset: const Offset(0, 6),
      spreadRadius: -10,
    ),
  ];
}
