// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// لغة الحركة الموحدة للثعلب: مدد ومنحنيات واحدة لكل الأقسام، حتى تبدو
/// كل ميزة جديدة جزءًا من التطبيق نفسه لا إضافة غريبة.
///
/// القيم الحالية هي ما كان مستخدمًا فعليًا في ui_kit وانتقالات الصفحات،
/// جُمعت هنا توكنات بدل أرقام مبعثرة. أي حركة جديدة تأخذ من هنا، وأي
/// تعديل على إحساس الحركة يتم في مكان واحد.
///
/// احترام تقليل الحركة: من فعّل «إيقاف الرسوم المتحركة» في نظام أندرويد
/// (MediaQuery.disableAnimations) يحصل على ظهور فوري بلا انزلاق/تكبير —
/// الحركة زينة لا معلومة، ولا يجوز أن تعيق من تضايقه.
abstract final class ThalabMotion {
  /// ارتداد الضغط على العناصر القابلة للنقر.
  static const Duration press = Duration(milliseconds: 110);

  /// ظهور العناصر داخل الشاشة (تلاشي + انزلاق).
  static const Duration entrance = Duration(milliseconds: 520);

  /// انتقال الصفحات الكامل.
  static const Duration page = Duration(milliseconds: 550);

  /// خطوة تتابع الظهور بين عنصر والذي يليه.
  static const Duration stagger = Duration(milliseconds: 150);

  /// انزلاق مؤشر شريط التنقل بين الأقسام.
  static const Duration navIndicator = Duration(milliseconds: 340);

  /// تكبير أيقونة/نص تبويب التنقل عند التفعيل.
  static const Duration navItem = Duration(milliseconds: 240);

  /// منحنى الدخول الأساسي: بداية سريعة ونهاية ناعمة.
  static const Curve enter = Curves.easeOutCubic;

  /// منحنى الخروج الأساسي.
  static const Curve exit = Curves.easeInCubic;

  /// منحنى الحركات القصيرة جدًا (ضغط/تبديل).
  static const Curve micro = Curves.easeOut;

  /// هل طلب المستخدم تقليل الحركة من النظام؟
  static bool reduced(BuildContext context) =>
      MediaQuery.of(context).disableAnimations;

  /// المدة الفعلية: صفر عند تقليل الحركة، وإلا [duration] كما هي.
  static Duration effective(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}
