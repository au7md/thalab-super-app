import 'dart:convert';

import '../features/more/focus/focus_stats.dart';
import 'backup_crypto.dart';
import 'backup_prefs.dart';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';
import 'prayer_settings.dart';
import 'rafiq_notifications_service.dart';
import 'study_habits_logic.dart';
import 'user_gender.dart';

part 'hub_service_load.dart';
part 'hub_service_progress.dart';
part 'hub_service_backup.dart';

/// خدمة البيانات المركزية والتكامل بين أقسام التطبيق (الملف
/// الشخصي، ركن الطلاب، واحة التركيز، والنسخ الاحتياطي).

/// نتيجة استيراد نسخة احتياطية، بدقة تكفي لرسالة صادقة في الواجهة.
/// في كل حالات الفشل لم يُكتب أي شيء: الفك والتحقق الكامل قبل الاستعادة.
enum BackupImportResult {
  success,

  /// ليس ملف نسخة من الثعلب، أو بنيته غير صالحة.
  invalidFile,

  /// نسخة مشفّرة ولم تُقدَّم كلمة مرور.
  passwordRequired,

  /// كلمة مرور خاطئة أو ملف مُعدَّل.
  wrongPasswordOrTampered,

  /// نسخة مشفّرة بإصدار/خوارزمية لا يعرفها هذا الإصدار.
  unsupportedEncrypted,
}

class ThalabHubService extends ChangeNotifier {
  /// غلاف حول notifyListeners عشان أجزاء الملف (extension) تقدر تبلّغ التغيير.
  void _notify() => notifyListeners();
  ThalabHubService._();
  static final ThalabHubService instance = ThalabHubService._();

  /// نصوص العرض بلغة التطبيق الحالية (الخدمة بلا BuildContext؛
  /// تغيير اللغة يعيد بناء الواجهة فتُقرأ من جديد).
  AppLocalizations get _l10n =>
      lookupAppLocalizations(LocaleController.instance.locale.value);

  bool _loaded = false;
  Future<void>? _running;

  // --- الهوية الشخصية والتخصيص ---
  String userName = '';
  UserGender userGender = UserGender.male;
  String userAvatarId = 'fox_classic';
  String? _userFaculty;
  String get userFaculty => _userFaculty ?? _l10n.hubDefaultFaculty;
  set userFaculty(String value) => _userFaculty = value;
  int dailyFocusGoalMinutes = 60;

  // --- الإحصائيات والالتزام ---
  int pomodoroCount = 0;
  int totalFocusMinutes = 0;
  int focusTodayMinutes = 0;

  /// سجل التركيز اليومي (يوم ← دقائق/جلسات) — يبدأ من أول جلسة بعد
  /// إدخاله، ولا يُوزَّع الماضي عليه. يدخل النسخة الاحتياطية عبر
  /// لقطة الإعدادات (بيانات إنجاز، لا أسرار). انظر focus_stats.dart.
  Map<String, FocusDay> focusHistory = {};
  int sadaqahDuaCount = 0;

  // --- البيانات الموحدة ---
  List<Map<String, dynamic>> subjects = [];
  Map<String, List<String>> schedule = {};

  /// بقايا واجهة توافق فقط: الخزنة القديمة حُذفت نهائيًا بأمر أحمد
  /// وبلا ترحيل، و«جيب الثعلب السري» (Vault2Store) هو الوحيد.
  /// هذه الحقول تبقى فارغة دائمًا حتى لا تنكسر ملفات خارج شريحة
  /// الجيب (النسخ الاحتياطي يفحص vaultUnlocked قبل زرع ملاحظات
  /// نسخة قديمة — وبقاؤه false يمنع الزرع الصامت نهائيًا، وبطاقة
  /// المزيد تقرأ العدّادين فيبقيان صفرًا صادقًا والجيب مقفول).
  List<Map<String, dynamic>> notes = [];
  List<Map<String, dynamic>> timeCapsules = [];
  int vaultNoteCount = 0;
  int vaultCapsuleCount = 0;
  bool get vaultUnlocked => false;

  /// لا حفظ لملاحظات قديمة بعد حذفها: استدعاء النسخ الاحتياطي
  /// لها صار بلا أثر مقصودًا.

  // --- الملف الشخصي الجديد (صورة/لون/نبذة؛ الاسم وهدف التركيز
  // بمفتاحيهما القائمين user_name وdaily_focus_goal_min) ---
  String profileBio = '';
  String profilePhotoB64 = '';
  int profileColorValue = 0;

  /// تعبير الثعلب المختار للملف (profile_mood) مشتق من ثعلب
  /// اللوجو نفسه، ويوم الميلاد الاختياري بصيغة ISO (profile_birthdate).
  String profileMoodId = 'laughing';
  String profileBirthdate = '';

  /// مفتاح يوم مرتّب (2026-12-04).
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// إعادة قراءة كل شيء (تُستدعى عند العودة من شاشة أو فتح التبويب).

  double get focusTodayProgress => dailyFocusGoalMinutes <= 0
      ? 0.0
      : (focusTodayMinutes / dailyFocusGoalMinutes).clamp(0.0, 1.0);

  /// جلسات التركيز المكتملة اليوم (من السجل اليومي).
  int get focusSessionsToday =>
      focusHistory[dayKey(DateTime.now())]?.sessions ?? 0;

  int get focusWeekMinutes =>
      focusMinutesLastDays(focusHistory, DateTime.now(), 7);

  int get focusWeekSessions =>
      focusSessionsLastDays(focusHistory, DateTime.now(), 7);

  /// سلسلة أيام التركيز المتتالية (غير سلسلة نشاط التطبيق العامة).
  int get focusStreakDays => focusCurrentStreak(focusHistory, DateTime.now());

  int get focusLongestStreakDays => focusLongestStreak(focusHistory);

  int get focusBestDayMinutesValue => focusBestDayMinutes(focusHistory);

  List<MapEntry<DateTime, FocusDay>> focusLast7Days() =>
      focusLastDays(focusHistory, DateTime.now(), 7);

  int get totalStudyTargetMinutes => subjects.fold<int>(
        0,
        (sum, s) => sum + (((s['target'] as num?)?.toInt() ?? 0) * 60),
      );

  int get totalStudyDoneMinutes => subjects.fold<int>(
        0,
        (sum, s) => sum + ((s['doneMinutes'] as num?)?.toInt() ?? 0),
      );

  double get studyProgress => totalStudyTargetMinutes == 0
      ? 0.0
      : (totalStudyDoneMinutes / totalStudyTargetMinutes).clamp(0.0, 1.0);

  /// تسجيل إتمام جلسة بومودورو (أو إنهاء مبكر بدقائق كاملة منقضية).
  ///
  /// إعادة التحميل أولًا تصلح عبور منتصف الليل: قبلها كانت دقائق أمس
  /// في الذاكرة تُضاف لليوم وتُكتب بتاريخ اليوم. [at] لاستعادة جلسة
  /// انتهت أثناء إغلاق التطبيق: تُسجَّل في يوم انتهائها الفعلي.

  // --- إدارة الملف الشخصي الموسع ---

  // --- إدارة المواد الدراسية ---

  // --- إدارة الجدول الأسبوعي ---

  /// تصدير نسخة احتياطية كاملة بصيغة JSON: قائمة سماح صريحة
  /// (backup_prefs.dart) فلا يخرج سر ولا محذوف ولا مفتاح جهازي.

  /// تصدير نفس النسخة مشفّرة بكلمة مرور المستخدم: التشفير يلفّ
  /// ناتج [exportBackupJson] نفسه فلا مسار موازٍ يتسرب منه شيء.
  /// كلمة المرور لا تُخزَّن؛ نسيانها يعني النسخة غير قابلة للاستعادة.

  /// استيراد نسخة احتياطية كاملة من نص JSON (عادية أو مشفّرة).

  /// استيراد بنتيجة مفصّلة للواجهة.
  ///
  /// تُفك المشفّرة بالكامل وتُبنى خطة كتابة كاملة محصورة القيم
  /// قبل أي كتابة، ثم تُطبَّق دفعة واحدة مع تراجع كامل عند أي
  /// فشل — لا استعادة جزئية أبدًا. حقول المحذوفات والخزنة
  /// القديمة في نسخ عتيقة تُتجاهل ولا تُزرع بصمت.

  /// تحقق بنيوي كامل من حمولة النسخة قبل كتابة أي قيمة.
  ///
  /// الحقول الغائبة مقبولة (نسخ أقدم)، لكن الحاضر منها يجب أن يكون
  /// بالنوع المتوقع، وإلا رُفض الملف كله بدل استعادة نصف صالحة قد
  /// ترمي في المنتصف بعد كتابة جزء من البيانات.
  static bool _isValidBackupPayload(Map<String, dynamic> d) {
    if (d['app'] != 'Thalab Super App') return false;
    if (d['version'] != null && d['version'] is! num) return false;
    for (final k in const ['profile', 'stats', 'quran', 'schedule', 'prefs']) {
      if (d[k] != null && d[k] is! Map) return false;
    }
    if (d['subjects'] != null && d['subjects'] is! List) return false;
    final quran = d['quran'];
    if (quran is Map) {
      for (final k in const ['bookmarks', 'favSurahs']) {
        if (quran[k] != null && quran[k] is! List) return false;
      }
    }
    return true;
  }
}
