// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../features/media/gallery_screen.dart';
import '../features/more/academic/academic_hub.dart';
import '../features/more/backup/backup_screen.dart';
import '../features/more/focus/pomodoro_screen.dart';
import '../features/more/more_hub_screen.dart';
import '../features/more/productivity/productivity_suite.dart';
import '../features/more/system/error_log_screen.dart';
import '../features/more/system/profile_and_settings.dart';
import '../features/more/vault/vault_screen.dart';
import '../features/more/vault2/vault2_screen.dart';
import '../features/music/music_studio_screen.dart';
import '../features/rafiq/adhkar_hub_screen.dart';
import '../features/rafiq/hijri_events_screen.dart';
import '../features/rafiq/notifications_hub_screen.dart';
import '../features/rafiq/prayer_times_screen.dart';
import '../features/rafiq/qibla_screen.dart';
import '../features/rafiq/quran_screen.dart';
import '../features/rafiq/ramadan_mode_screen.dart';
import '../features/rafiq/tasbih_screen.dart';

/// خريطة المسارات المركزية (البند 8): كل شاشة رئيسية لها اسم واحد هنا،
/// وأي تنقّل بيحصل من [AppRoutes.push] بدل ما كل شاشة تبني MaterialPageRoute
/// بتاعها بنفسها. لو مسار شاشة اتغيّر، بيتغيّر في مكان واحد.
enum AppRoute {
  moreHub,
  appSettings,
  profile,
  notificationsHub,
  prayerTimes,
  qibla,
  quran,
  adhkar,
  tasbih,
  hijriEvents,
  ramadanMode,
  backup,
  vault2,
  vaultLegacy,
  pomodoro,
  habits,
  studentHub,
  musicStudio,
  gallery,
  errorLog,
}

class AppRoutes {
  const AppRoutes._();

  /// يبني الشاشة بتاعة المسار.
  static Widget build(AppRoute route) {
    switch (route) {
      case AppRoute.moreHub:
        return const MoreHubScreen();
      case AppRoute.appSettings:
        return const AppSettingsScreen();
      case AppRoute.profile:
        return const UserProfileScreen();
      case AppRoute.notificationsHub:
        return const NotificationsHubScreen();
      case AppRoute.prayerTimes:
        return const PrayerTimesScreen();
      case AppRoute.qibla:
        return const QiblaScreen();
      case AppRoute.quran:
        return const QuranScreen();
      case AppRoute.adhkar:
        // مدخل موحّد واحد: مركز الأذكار (المزيد/العادات/أي مسار قديم).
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
      case AppRoute.vaultLegacy:
        return const SecureNotesVaultScreen();
      case AppRoute.pomodoro:
        return const PomodoroProScreen();
      case AppRoute.habits:
        return const IntegratedHabitScreen();
      case AppRoute.studentHub:
        return const StudentHubScreen();
      case AppRoute.musicStudio:
        return const MusicStudioScreen();
      case AppRoute.gallery:
        return const GalleryScreen();
      case AppRoute.errorLog:
        return const ErrorLogScreen();
    }
  }

  /// Route جاهز للاستخدام مع Navigator.
  static Route<T> route<T>(AppRoute r) =>
      MaterialPageRoute<T>(builder: (_) => build(r));

  /// التنقّل القياسي: بديل `Navigator.push(context, MaterialPageRoute(...))`.
  static Future<T?> push<T>(BuildContext context, AppRoute r) =>
      Navigator.push<T>(context, route<T>(r));
}
