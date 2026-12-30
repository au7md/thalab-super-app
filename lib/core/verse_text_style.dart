// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// خط نص الآية الموحّد في كل الشاشات (ختمة، علامات، بحث، مشاركة،
/// ورقة الآية، تلاوات، بحث موحّد): Amiri Quran المحزوم في
/// assets/google_fonts، بلا أي خط جديد وبلا تغيير في نص الآية.
///
/// سبب وجود الدالة دي بدل `fontFamily: 'AmiriQuran'` الخام اللي كان
/// في معاينة آية الختمة: العائلة دي مش معلنة في pubspec، وحزمة
/// google_fonts بتسجّل الخط المحزوم باسم `AmiriQuran_regular` فقط
/// (familyWithVariant) وقت ما `GoogleFonts.amiriQuran()` تتنادى.
/// الاسم الخام عمره ما اتسجّل، فالنص كان بيقع على خط الجهاز
/// الاحتياطي، وعلامات قرآنية زي U+06E1 (في «بِسۡمِ») وU+06DD
/// (رمز نهاية الآية) مش موجودة في خطوط واجهة كتير فتطلع مربع.
///
/// والاحتياطي Amiri (محزوم أصلًا) لأن Amiri Quran نفسه ناقص
/// U+065E الموجود في ١٢٤١ آية من الـ٦٢٣٦ (تدقيق تغطية في
/// test/verse_font_coverage_test.dart)؛ Amiri مغطي كل رموز الآيات،
/// فالعلامة الناقصة بس هي اللي تيجي منه وباقي النص يفضل Amiri Quran.
TextStyle thalabVerseTextStyle({
  Color? color,
  double? fontSize,
  double? height,
}) {
  // النداء ده هو اللي بيحمّل ويسجّل Amiri_regular كاحتياطي فعلي؛
  // من غيره اسم الاحتياطي يبقى مجرد اسم مش مسجّل زي الغلطة الأصلية.
  GoogleFonts.amiri();
  return GoogleFonts.amiriQuran(
    color: color,
    fontSize: fontSize,
    height: height,
  ).copyWith(
    fontFamilyFallback: const ['Amiri_regular', 'Amiri', 'AmiriQuran'],
  );
}
