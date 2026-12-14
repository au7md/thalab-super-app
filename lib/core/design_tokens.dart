// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// رموز التصميم الموحدة للثعلب: مسافات وزوايا وطباعة وظلال واحدة لكل
/// الأقسام، على نمط [ThalabMotion] في motion.dart.
///
/// القيم مأخوذة من التوزيع الفعلي في الكود (الأكثر استعمالًا)، لا من
/// شبكة مثالية غريبة عن التطبيق — حتى تكون هجرة أي شاشة استبدالًا
/// حرفيًا بلا فرق مرئي، ويبقى أي تعديل مستقبلي على إحساس التصميم في
/// مكان واحد. أي واجهة جديدة تأخذ من هنا بدل أرقام مبعثرة.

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
  /// ظل بطاقة ناعم.
  static List<BoxShadow> card(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.10),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ];

  /// توهّج بلون التمييز (مؤشر التنقل والأزرار البارزة).
  static List<BoxShadow> accentGlow(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.35),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  /// ظل الشريط العائم المزدوج.
  static List<BoxShadow> floatingBar(Color accent) => [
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
  static const double rimAlphaDark = 0.16;
}
