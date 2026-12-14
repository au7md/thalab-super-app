import 'dart:convert';

import '../features/more/focus/focus_stats.dart';
import 'backup_crypto.dart';
import 'backup_prefs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';
import 'tool_organization.dart';
import 'study_habits_logic.dart';
import 'user_gender.dart';
import 'vault_crypto.dart';

part 'hub_service_vault.dart';
part 'hub_service_load.dart';
part 'hub_service_progress.dart';
part 'hub_service_tools.dart';
part 'hub_service_backup.dart';

/// خدمة البيانات المركزية والتكامل بين أقسام التطبيق (رفيق، الإنتاجية، الدراسة، الأدوات)
///
/// تغييرات الباتش 1:
/// - العادات تُصفَّر تلقائياً كل يوم مع حفظ سجل آخر الأيام.
/// - عادات «القرآن» و«الأذكار» تكتمل تلقائياً عند قراءتها فعلاً من شاشات رفيق.
/// - تركيز اليوم (مرتبط بهدف التركيز اليومي) + تتبّع الأدوات المفضلة والأخيرة.
/// - نقاط الخبرة لا تُكرَّر بتبديل العادة (لا مزرعة نقاط).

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
  // null = لم يُحفظ شيء بعد، فيظهر الافتراضي بلغة الواجهة؛
  // والقيمة المحفوظة (حتى الفارغة) بيانات مستخدم لا تُترجم.
  String? _userBio;
  String? _userFaculty;
  String get userBio => _userBio ?? _l10n.hubDefaultBio;
  set userBio(String value) => _userBio = value;
  String get userFaculty => _userFaculty ?? _l10n.hubDefaultFaculty;
  set userFaculty(String value) => _userFaculty = value;
  int dailyFocusGoalMinutes = 60;
  int dailyHabitsGoal = 3;

  // --- الإحصائيات والالتزام ---
  int khatmahRead = 0;
  int pomodoroCount = 0;
  int totalFocusMinutes = 0;
  int focusTodayMinutes = 0;

  /// سجل التركيز اليومي (يوم ← دقائق/جلسات) — يبدأ من أول جلسة بعد
  /// إدخاله، ولا يُوزَّع الماضي عليه. يدخل النسخة الاحتياطية عبر
  /// لقطة الإعدادات (بيانات إنجاز، لا أسرار). انظر focus_stats.dart.
  Map<String, FocusDay> focusHistory = {};
  int sadaqahDuaCount = 0;
  int streakDays = 1;
  int lifetimeHabitsDone = 0;
  String lastActiveDate = '';

  // --- البيانات الموحدة ---
  List<Map<String, dynamic>> habits = [];
  Map<String, int> habitHistory = {}; // yyyy-MM-dd -> عدد العادات المنجزة
  List<Map<String, dynamic>> subjects = [];
  Map<String, List<String>> schedule = {};
  List<Map<String, dynamic>> notes = [];
  List<Map<String, dynamic>> timeCapsules = [];

  /// عدد الملاحظات والكبسولات (رقم فقط، لا محتوى) يُحفظ لتبقى الأوسمة والعدّادات صحيحة والخزنة مقفولة.
  int vaultNoteCount = 0;
  int vaultCapsuleCount = 0;

  // --- تشفير محتوى الخزنة على الجهاز ---
  static const String _kNotes = 'thalab_vault_notes_json';
  static const String _kCapsules = 'thalab_time_capsules_json';
  static const String _kDekSalt = 'vault_dek_salt_v1';
  static const String _kDekWrapped = 'vault_dek_wrapped_v1';
  static const String _kSecureDek = 'thalab_vault_dek_v1';

  /// الملح والمغلّف في قيمة واحدة ذرية (نفس سبب vault2_kek_bundle_v1):
  /// كتابتهما منفصلين نافذة فقد عند الانقطاع بينهما.
  static const String _kKekBundle = 'vault_kek_bundle_v1';

  static (String, String)? _readVaultKekBundle(SharedPreferences prefs) {
    final raw = prefs.getString(_kKekBundle);
    if (raw != null && raw.isNotEmpty) {
      try {
        final j = jsonDecode(raw);
        if (j is Map) {
          final salt = '${j['salt'] ?? ''}';
          final wrapped = '${j['wrapped'] ?? ''}';
          if (salt.isNotEmpty && wrapped.isNotEmpty) return (salt, wrapped);
        }
      } catch (_) {
        // حزمة تالفة: نرجع للمفاتيح القديمة.
      }
    }
    final salt = prefs.getString(_kDekSalt);
    final wrapped = prefs.getString(_kDekWrapped);
    if (salt == null || wrapped == null) return null;
    return (salt, wrapped);
  }

  static Future<void> _writeVaultKekBundle(
    SharedPreferences prefs,
    String salt,
    String wrapped, {
    String? pinSalt,
    String? pinHash,
  }) async {
    // الحزمة قد تحمل ملح/بصمة الرقم أيضًا: تغيير الرقم كان 4 كتابات
    // (ملح DEK، مغلّف، ملح الرقم، بصمته) وكل انقطاع بينها قفل نهائي.
    // كتابة واحدة هنا هي نقطة الالتزام، والباقي توافق رجعي فقط.
    final bundle = <String, String>{'salt': salt, 'wrapped': wrapped};
    if (pinSalt != null && pinHash != null) {
      bundle['pinSalt'] = pinSalt;
      bundle['pinHash'] = pinHash;
    } else {
      // حافظ على بيانات الرقم الحالية إن وُجدت.
      final raw = prefs.getString(_kKekBundle);
      if (raw != null) {
        try {
          final j = jsonDecode(raw);
          if (j is Map && j['pinSalt'] != null && j['pinHash'] != null) {
            bundle['pinSalt'] = '${j['pinSalt']}';
            bundle['pinHash'] = '${j['pinHash']}';
          }
        } catch (_) {}
      }
    }
    await prefs.setString(_kKekBundle, jsonEncode(bundle));
    await prefs.setString(_kDekSalt, salt);
    await prefs.setString(_kDekWrapped, wrapped);
    if (bundle['pinSalt'] != null) {
      await prefs.setString('vault_pin_salt_v2', bundle['pinSalt']!);
      await prefs.setString('vault_pin_hash_v2', bundle['pinHash']!);
    }
  }

  /// ملح/بصمة الرقم من الحزمة الذرية إن وُجدا (الشاشة تفضّلهما على
  /// المفاتيح القديمة المنفصلة).
  static (String, String)? vaultPinRecord(SharedPreferences prefs) {
    final raw = prefs.getString(_kKekBundle);
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is Map) {
        final salt = '${j['pinSalt'] ?? ''}';
        final hash = '${j['pinHash'] ?? ''}';
        if (salt.isNotEmpty && hash.isNotEmpty) return (salt, hash);
      }
    } catch (_) {}
    return null;
  }

  /// رقم خزنة قديمة ضعيف: 4 أرقام مكرّرة كلها (0000 / 1111)، بنفس
  /// منطق Vault2Pin.isWeak في الخزنة الجديدة مضبوطًا على طول 4.
  /// يُرفض عند التعيين/التغيير فقط؛ رقم ضعيف موجود أصلًا يفضل يفتح
  /// الخزنة (unlockVault لا يفحصه) حتى لا يُقفل صاحبها برّه.
  static bool isWeakVaultPin(String pin) =>
      RegExp(r'^(\d)\1{3}$').hasMatch(pin);

  Uint8List? _vaultKey;

  /// هل الخزنة مفتوحة الآن (المفتاح في الذاكرة)؟
  bool get vaultUnlocked => _vaultKey != null;

  /// فتح الخزنة بالرقم السري: يفك المفتاح ثم يقرأ الملاحظات والكبسولات.
  /// أول مرة بعد التحديث ينشئ مفتاحاً ويرحّل المحتوى القديم بلا فقد.

  /// إعادة لفّ المفتاح برقم سري جديد (تغيير الرقم بدون فقد أي ملاحظة).

  /// تعيين/تغيير الرقم في كتابة ذرية واحدة: مغلّف DEK وملح/بصمة
  /// الرقم معًا. الشاشة تحسب البصمة وتمرّرها؛ لا كتابة منفصلة بعدها.

  /// قفل الخزنة: المفتاح والمحتوى يخرجان من الذاكرة.

  /// حفظ مفتاح الخزنة في التخزين الآمن (Android Keystore) لفتح البصمة.

  /// حذف مفتاح البصمة (عند إيقاف البصمة أو تغيير الرقم).

  /// فتح الخزنة بعد نجاح البصمة، بلا رقم سري.

  /// يقرأ الملاحظات ويفك تشفيرها، ويرحّل النص القديم مرة واحدة.

  /// يحفظ الملاحظات مشفّرة. لا يكتب أبداً نصاً عادياً.

  // --- الأدوات ---
  List<String> favoriteTools = [];
  List<String> recentTools = [];

  /// مفتاح يوم مرتّب (2026-12-04).
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// إعادة قراءة كل شيء (تُستدعى عند العودة من شاشة أو فتح التبويب).

  /// يُكمل عادات القرآن والأذكار تلقائياً عندما يحدث النشاط فعلاً (لا يُلغي أي عادة).

  /// شاشة الأذكار تحفظ تاريخها بصيغة غير مرتّبة؛ نقبل الصيغتين.

  // --- نظام المستويات والألقاب (Gamification & XP) ---
  int get totalXp {
    return (totalFocusMinutes * 2) +
        (khatmahRead * 5) +
        (lifetimeHabitsDone * 20) +
        (streakDays * 15) +
        (pomodoroCount * 10);
  }

  int get userLevel => (totalXp ~/ 250) + 1;

  double get levelProgress => (totalXp % 250) / 250.0;

  int get xpToNextLevel => 250 - (totalXp % 250);

  String get userRankTitle {
    final lvl = userLevel;
    final isFemale = userGender.isFemale;
    if (lvl >= 10) {
      return isFemale ? _l10n.hubRankLegendFemale : _l10n.hubRankLegendMale;
    }
    if (lvl >= 6) {
      return isFemale ? _l10n.hubRankAchieverFemale : _l10n.hubRankAchieverMale;
    }
    if (lvl >= 3) {
      return isFemale ? _l10n.hubRankStriverFemale : _l10n.hubRankStriverMale;
    }
    return isFemale ? _l10n.hubRankExplorerFemale : _l10n.hubRankExplorerMale;
  }

  // --- الأوسمة والشارات المفتوحة ---
  List<Map<String, dynamic>> get badgesList => [
        {
          'id': 'first_step',
          'title': _l10n.hubBadgeFirstStepTitle,
          'desc': _l10n.hubBadgeFirstStepDesc,
          'icon': '🚀',
          'unlocked': pomodoroCount >= 1 || lifetimeHabitsDone >= 1,
        },
        {
          'id': 'focus_master',
          'title': _l10n.hubBadgeFocusMasterTitle,
          'desc': _l10n.hubBadgeFocusMasterDesc,
          'icon': '🧠',
          'unlocked': totalFocusMinutes >= 120,
        },
        {
          'id': 'quran_companion',
          'title': _l10n.hubBadgeQuranCompanionTitle,
          'desc': _l10n.hubBadgeQuranCompanionDesc,
          'icon': '📖',
          'unlocked': khatmahRead >= 20,
        },
        {
          'id': 'vault_keeper',
          'title': _l10n.hubBadgeVaultKeeperTitle,
          'desc': _l10n.hubBadgeVaultKeeperDesc,
          'icon': '🔐',
          'unlocked': vaultNoteCount >= 3,
        },
        {
          'id': 'streak_3',
          'title': _l10n.hubBadgeStreakTitle,
          'desc': _l10n.hubBadgeStreakDesc,
          'icon': '🔥',
          'unlocked': streakDays >= 3,
        },
        {
          'id': 'scholar',
          'title': _l10n.hubBadgeScholarTitle,
          'desc': _l10n.hubBadgeScholarDesc,
          'icon': '🎓',
          'unlocked': subjects.isNotEmpty,
        },
      ];

  int get unlockedBadgesCount =>
      badgesList.where((b) => b['unlocked'] == true).length;

  /// إحصائيات سريعة للوحة القيادة
  int get completedHabitsCount => habits.where((h) => h['done'] == true).length;
  double get habitsProgress =>
      habits.isEmpty ? 0.0 : completedHabitsCount / habits.length;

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

  /// هل عادة التركيز موجودة/مكتملة اليوم؟ (ربط الجلسة بالعادة موجود
  /// أصلًا في completeFocusSession لكنه لم يكن يظهر في شاشة التركيز.)
  bool get hasFocusHabit => habits.any((h) => h['route'] == 'pomodoro');
  bool get focusHabitDoneToday =>
      habits.any((h) => h['route'] == 'pomodoro' && h['done'] == true);

  int get totalStudyTargetMinutes => subjects.fold<int>(
      0, (sum, s) => sum + (((s['target'] as num?)?.toInt() ?? 0) * 60));

  int get totalStudyDoneMinutes => subjects.fold<int>(
        0,
        (sum, s) => sum + ((s['doneMinutes'] as num?)?.toInt() ?? 0),
      );

  double get studyProgress => totalStudyTargetMinutes == 0
      ? 0.0
      : (totalStudyDoneMinutes / totalStudyTargetMinutes).clamp(0.0, 1.0);

  /// عدد العادات المنجزة في آخر [days] يوم (آخر عنصر = اليوم)،
  /// بتقويم حائطي لا يزيحه توقيت صيفي.
  List<MapEntry<DateTime, int>> habitsLastDays(int days) => habitLastDays(
        history: habitHistory,
        todayDoneCount: completedHabitsCount,
        days: days,
        now: DateTime.now(),
      );

  /// سلسلة أيام العادات: أيام متتالية أُنجزت فيها عادة على الأقل.
  int get habitStreak => habitStreakDays(
        history: habitHistory,
        todayDoneCount: completedHabitsCount,
        now: DateTime.now(),
      );

  /// تسجيل إتمام جلسة بومودورو (أو إنهاء مبكر بدقائق كاملة منقضية).
  ///
  /// إعادة التحميل أولًا تصلح عبور منتصف الليل: قبلها كانت دقائق أمس
  /// في الذاكرة تُضاف لليوم وتُكتب بتاريخ اليوم، والعادات لا تتصفّر.
  /// [countsForHabit] للإنهاء المبكر القصير: تُحسب الدقائق ولا تُكمل
  /// العادة (انظر focusEarlyFinishCountsForHabit). [at] لاستعادة جلسة
  /// انتهت أثناء إغلاق التطبيق: تُسجَّل في يوم انتهائها الفعلي.

  // --- إدارة الملف الشخصي الموسع ---

  // --- إدارة العادات ---

  // --- إدارة المواد الدراسية ---

  // --- إدارة الجدول الأسبوعي ---

  // --- إدارة الملاحظات السرية ---

  /// تعديل ملاحظة موجودة (بالمعرّف) مع الإبقاء على التثبيت والتاريخ.

  /// مسح الخزنة بالكامل (الملاحظات، الكبسولات، المفتاح المغلّف، مفتاح البصمة).
  /// هذا هو المسار الوحيد عند نسيان الرقم: المحتوى مشفّر ولا يوجد التفاف عليه.

  // --- كبسولة الزمن ---

  // --- الأدوات المفضلة والأخيرة ---
  // القواعد النقية في ToolOrganization؛ هنا التخزين والإشعار فقط.
  // قبل أي كتابة ننتظر التحميل: الفتح من البحث الشامل في رفيق قد
  // يسبق أول init، والكتابة فوق قوائم فارغة في الذاكرة كانت ستمسح
  // مفضلة/أخيرة محفوظة على الجهاز.

  /// مسح «استخدمتها مؤخرًا» كلها بطلب صريح من المستخدم.

  /// تصدير نسخة احتياطية كاملة بصيغة JSON.
  ///
  /// [includeSensitiveOptIn] للمسار المشفّر فقط: الحمولة الحساسة
  /// الاختيارية (دفتر دعائي/أدويتي بموافقة صريحة) لا تخرج في
  /// نسخة عادية أبدًا — انظر backup_prefs.

  /// تصدير نفس النسخة العادية مشفّرة بكلمة مرور المستخدم.
  ///
  /// التشفير يلفّ ناتج [exportBackupJson] نفسه، فاستبعاد الخزنة
  /// والأسرار (backup_prefs.dart) يسري على النسخة المشفّرة حرفيًا،
  /// ولا يوجد مسار تصدير موازٍ قد يتسرب منه سر. الاستثناء الوحيد
  /// المقصود: الحمولة الحساسة الاختيارية (دفتر دعائي/أدويتي) تدخل
  /// هنا فقط إن وافق صاحبها صراحةً في شاشتها. كلمة المرور لا
  /// تُخزَّن ولا تُسجَّل؛ نسيانها يعني النسخة غير قابلة للاستعادة.

  /// استيراد نسخة احتياطية كاملة من نص JSON (عادية أو مشفّرة).

  /// استيراد بنتيجة مفصّلة للواجهة.
  ///
  /// النسخة المشفّرة تُفك بالكامل وتُتحقق بنية حمولتها قبل كتابة أي
  /// قيمة، فكلمة مرور خاطئة أو ملف مُعدَّل أو بنية فاسدة لا تترك
  /// استعادة جزئية. النسخ العادية القديمة تظل تُستورد كما هي.

  /// تحقق بنيوي كامل من حمولة النسخة قبل كتابة أي قيمة.
  ///
  /// الحقول الغائبة مقبولة (نسخ أقدم)، لكن الحاضر منها يجب أن يكون
  /// بالنوع المتوقع، وإلا رُفض الملف كله بدل استعادة نصف صالحة قد
  /// ترمي في المنتصف بعد كتابة جزء من البيانات.
  static bool _isValidBackupPayload(Map<String, dynamic> d) {
    if (d['app'] != 'Thalab Super App') return false;
    if (d['version'] != null && d['version'] is! num) return false;
    for (final k in const [
      'profile',
      'stats',
      'quran',
      'habitHistory',
      'schedule',
      'prefs'
    ]) {
      if (d[k] != null && d[k] is! Map) return false;
    }
    for (final k in const ['habits', 'subjects', 'favoriteTools']) {
      if (d[k] != null && d[k] is! List) return false;
    }
    // قوائم الخزنة القديمة تُحوَّل لـList<Map> عند الاستيراد،
    // فعناصرها يجب أن تكون خرائط فعلاً قبل أي كتابة.
    for (final k in const ['notes', 'timeCapsules']) {
      final v = d[k];
      if (v != null && (v is! List || v.any((e) => e is! Map))) return false;
    }
    final quran = d['quran'];
    if (quran is Map) {
      for (final k in const ['completedPages', 'bookmarks', 'favSurahs']) {
        if (quran[k] != null && quran[k] is! List) return false;
      }
    }
    // القيم المفردة الشاذة داخل الأقسام (إحصائية نصية مثلاً) يتخطاها
    // منطق الاستعادة بأمان كما كان، فلا نرفض نسخة قديمة بسببها.
    return true;
  }
}

