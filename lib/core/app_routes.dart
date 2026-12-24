// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../features/more/academic/academic_hub.dart';
import '../features/more/alarm/alarm_screen.dart';
import '../features/more/backup/backup_screen.dart';
import '../features/more/focus/pomodoro_screen.dart';
import '../features/more/system/error_log_screen.dart';
import '../features/more/system/profile_and_settings.dart';
import '../features/more/vault2/vault2_screen.dart';
import '../features/rafiq/adhkar_hub_screen.dart';
import '../features/rafiq/hijri_events_screen.dart';
import '../features/rafiq/notifications_hub_screen.dart';
import '../features/rafiq/qibla_screen.dart';
import '../features/rafiq/quran_screen.dart';
import '../features/rafiq/ramadan_mode_screen.dart';
import '../features/rafiq/tasbih_screen.dart';
import '../features/search/unified_search_screen.dart';
import 'transitions.dart';

/// خريطة المسارات المركزية: الشاشات التي تُفتح بـ[AppRoutes.push] فقط.
/// التبويبات الرئيسية (رفيق/المعرض/الموسيقى/المزيد) وشاشة الإعدادات
/// تُبنى مباشرة في مواضعها، فلا مسارات ميتة لها هنا؛ ولا توجد مسارات
/// مسماة/روابط عميقة في التطبيق تستدعي اسمًا من الخارج. مسار الخزنة
/// القديمة حُذف نهائيًا مع إعادة بناء «المزيد».
enum AppRoute {
  profile,
  notificationsHub,
  qibla,
  quran,
  adhkar,
  tasbih,
  hijriEvents,
  ramadanMode,
  backup,
  vault2,

  pomodoro,
  alarm,
  studentHub,
  errorLog,
  search,
}

class AppRoutes {
  const AppRoutes._();

  /// يبني الشاشة بتاعة المسار.
  static Widget build(AppRoute route) {
    switch (route) {
      case AppRoute.profile:
        return const UserProfileScreen();
      case AppRoute.notificationsHub:
        return const NotificationsHubScreen();
      case AppRoute.qibla:
        return const QiblaScreen();
      case AppRoute.quran:
        return const QuranScreen();
      case AppRoute.adhkar:
        // مدخل موحّد واحد: مركز الأذكار.
        return const AdhkarHubScreen();
      case AppRoute.tasbih:
        return const TasbihScreen();
      case AppRoute.hijriEvents:
        return const HijriEventsScreen();
      case AppRoute.ramadanMode:
        return const RamadanModeScreen();
      case AppRoute.backup:
        return const BackupScreen();
      case AppRoute.vault2:
        return const Vault2Screen();
      case AppRoute.pomodoro:
        return const PomodoroProScreen();
      case AppRoute.alarm:
        return const AlarmScreen();
      case AppRoute.studentHub:
        return const StudentHubScreen();
      case AppRoute.search:
        return const UnifiedSearchScreen();
      case AppRoute.errorLog:
        return const ErrorLogScreen();
    }
  }

  /// Route جاهز للاستخدام مع Navigator.
  static Route<T> route<T>(AppRoute r) =>
      ThalabPageRoute<T>(builder: (_) => build(r));

  /// التنقّل القياسي بانتقال الثعلب الموحّد لأي مسار مسجّل هنا.
  static Future<T?> push<T>(BuildContext context, AppRoute r) =>
      Navigator.push<T>(context, route<T>(r));

  /// مركز الإشعارات على تبويب محدد (0 صلوات، 1 أذكار، 2 هدوء).
  static Future<void> pushNotifications(BuildContext context, {int tab = 0}) =>
      Navigator.push<void>(
        context,
        ThalabPageRoute<void>(
          builder: (_) => NotificationsHubScreen(initialTab: tab),
        ),
      );
}
