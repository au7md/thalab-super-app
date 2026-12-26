// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/ui_kit.dart';
import 'about_screen.dart';

/// عناصر واجهة رئيسية «المزيد» المتكاملة: ورقة مشاركة
/// التطبيق ودخول العناصر المتتابع. بطاقات المشهد القديمة
/// خرجت مع التصميم المتكامل فلا كود ميت لها هنا.

/// مشاركة التطبيق: شاشة «شارك التطبيق» المعتمدة برمز QR
/// لرابط التحميل الرسمي، من كبسولة «شارك» في بطاقة حول
/// التطبيق ومن الإعدادات — وجهة واحدة لا نسختين.
Future<void> showShareAppSheet(BuildContext context) async {
  Haptics.selectionClick();
  showShareApp(context);
}

/// دخول متتابع خفيف لعناصر «المزيد» (حركة مميزة لا صامتة،
/// وتتوقف مع تقليل حركة النظام عبر [FadeSlideIn]).
class MoreEntrance extends StatelessWidget {
  final int index;
  final Widget child;

  const MoreEntrance({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      delay: Duration(milliseconds: index * 55),
      child: child,
    );
  }
}
