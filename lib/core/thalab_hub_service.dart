import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خدمة البيانات المركزية والتكامل بين أقسام التطبيق (رفيق، الإنتاجية، الدراسة، الأدوات)
class ThalabHubService extends ChangeNotifier {
  ThalabHubService._();
  static final ThalabHubService instance = ThalabHubService._();

  bool _loaded = false;

  // --- الهوية الشخصية والتخصيص ---
  String userName = 'مستخدم الثعلب';
  String userGender = 'ذكر';
  String userAvatarId = 'fox_classic';
  String userBio = 'أسعى للإنجاز والالتزام يوماً بعد يوم';
  String userFaculty = 'مساحة ونظم معلومات جغرافية (GIS)';
  int dailyFocusGoalMinutes = 60;
  int dailyHabitsGoal = 3;

  // --- الإحصائيات والالتزام ---
  int khatmahRead = 0;
  int pomodoroCount = 0;
  int totalFocusMinutes = 0;
  int sadaqahDuaCount = 0;
  int streakDays = 1;
  String lastActiveDate = '';

  // --- البيانات الموحدة ---
  List<Map<String, dynamic>> habits = [];
  List<Map<String, dynamic>> subjects = [];
  Map<String, List<String>> schedule = {};
  List<Map<String, dynamic>> notes = [];
  List<Map<String, dynamic>> timeCapsules = [];

  Future<void> init({bool force = false}) async {
    if (_loaded && !force) return;
    final prefs = await SharedPreferences.getInstance();

    userName = prefs.getString('user_name') ?? 'مستخدم الثعلب';
    userGender = prefs.getString('user_gender') ?? 'ذكر';
    userAvatarId = prefs.getString('user_avatar_id') ?? 'fox_classic';
    userBio = prefs.getString('user_bio') ?? 'أسعى للإنجاز والالتزام يوماً بعد يوم';
    userFaculty = prefs.getString('user_faculty') ?? 'طالب ومجتهد في الثعلب';
    dailyFocusGoalMinutes = prefs.getInt('daily_focus_goal_min') ?? 60;
    dailyHabitsGoal = prefs.getInt('daily_habits_goal') ?? 3;

    khatmahRead = prefs.getInt('khatmah_pages_read') ?? 0;
    pomodoroCount = prefs.getInt('pomodoro_count') ?? 0;
    totalFocusMinutes = prefs.getInt('total_focus_minutes') ?? (pomodoroCount * 25);
    sadaqahDuaCount = prefs.getInt('sadaqah_dua_count') ?? 0;

    // تحديث سلسلة الالتزام اليومية (Streak)
    final todayKey = _dateKey(DateTime.now());
    final yesterdayKey = _dateKey(DateTime.now().subtract(const Duration(days: 1)));
    lastActiveDate = prefs.getString('thalab_last_active_date') ?? '';
    streakDays = prefs.getInt('thalab_streak_days') ?? 1;

    if (lastActiveDate != todayKey) {
      if (lastActiveDate == yesterdayKey) {
        streakDays++;
      } else if (lastActiveDate.isNotEmpty) {
        streakDays = 1;
      }
      lastActiveDate = todayKey;
      await prefs.setString('thalab_last_active_date', todayKey);
      await prefs.setInt('thalab_streak_days', streakDays);
    }

    // تحميل العادات
    final rawHabits = prefs.getString('thalab_habits_v2_json');
    if (rawHabits != null && rawHabits.isNotEmpty) {
      habits = List<Map<String, dynamic>>.from(jsonDecode(rawHabits));
    } else {
      habits = [
        {'title': 'أذكار الصباح والمساء', 'done': false, 'route': 'adhkar'},
        {'title': 'قراءة ورد القرآن اليومي', 'done': false, 'route': 'quran'},
        {'title': 'جلسة تركيز بومودورو', 'done': false, 'route': 'pomodoro'},
      ];
      await _saveHabits(prefs);
    }

    // تحميل المواد الدراسية
    final rawSub = prefs.getString('student_subjects_json');
    if (rawSub != null && rawSub.isNotEmpty) {
      subjects = List<Map<String, dynamic>>.from(jsonDecode(rawSub)).map((s) {
        final doneHours = (s['done'] as num?)?.toInt() ?? 0;
        final doneMinutes = (s['doneMinutes'] as num?)?.toInt() ?? (doneHours * 60);
        return {
          'name': s['name'] ?? 'مادة',
          'target': (s['target'] as num?)?.toInt() ?? 10,
          'done': doneHours,
          'doneMinutes': doneMinutes,
        };
      }).toList();
    }

    // تحميل الجدول الأسبوعي
    final rawSched = prefs.getString('student_schedule_json');
    if (rawSched != null && rawSched.isNotEmpty) {
      final decoded = jsonDecode(rawSched) as Map<String, dynamic>;
      schedule = decoded.map((k, v) => MapEntry(k, List<String>.from(v as List)));
    }

    // تحميل الملاحظات (مع فلترة التدمير الذاتي منتهية الصلاحية)
    final rawNotes = prefs.getString('thalab_vault_notes_json');
    if (rawNotes != null && rawNotes.isNotEmpty) {
      final parsed = List<Map<String, dynamic>>.from(jsonDecode(rawNotes));
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      notes = parsed.where((n) {
        final exp = n['expiresAtMs'] as int?;
        return exp == null || exp > nowMs;
      }).toList();
      if (notes.length != parsed.length) {
        await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));
      }
    }

    // تحميل كبسولات الزمن
    final rawCapsules = prefs.getString('thalab_time_capsules_json');
    if (rawCapsules != null && rawCapsules.isNotEmpty) {
      timeCapsules = List<Map<String, dynamic>>.from(jsonDecode(rawCapsules));
    }

    _loaded = true;
    notifyListeners();
  }

  String _dateKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  // --- نظام المستويات والألقاب (Gamification & XP) ---
  int get totalXp {
    return (totalFocusMinutes * 2) +
        (khatmahRead * 5) +
        (completedHabitsCount * 20) +
        (streakDays * 15) +
        (pomodoroCount * 10);
  }

  int get userLevel => (totalXp ~/ 250) + 1;

  double get levelProgress => (totalXp % 250) / 250.0;

  int get xpToNextLevel => 250 - (totalXp % 250);

  String get userRankTitle {
    final lvl = userLevel;
    final isFemale = userGender == 'أنثى';
    if (lvl >= 10) return isFemale ? 'أسطورة الثعلب الذهبية' : 'أسطورة الثعلب الذهبي';
    if (lvl >= 6) return isFemale ? 'ثعلبة الإنجاز المتألقة' : 'ثعلب الإنجاز المحترف';
    if (lvl >= 3) return isFemale ? 'مثابرة في طريق القمة' : 'مثابر في طريق القمة';
    return isFemale ? 'مستكشفة الثعلب' : 'مستكشف الثعلب';
  }

  // --- الأوسمة والشارات المفتوحة ---
  List<Map<String, dynamic>> get badgesList => [
        {
          'id': 'first_step',
          'title': 'البداية القوية',
          'desc': 'أكمل أول جلسة تركيز أو عادة يومية',
          'icon': '🚀',
          'unlocked': pomodoroCount >= 1 || completedHabitsCount >= 1,
        },
        {
          'id': 'focus_master',
          'title': 'سيد التركيز',
          'desc': 'اجمع 120 دقيقة من التركيز العميق',
          'icon': '🧠',
          'unlocked': totalFocusMinutes >= 120,
        },
        {
          'id': 'quran_companion',
          'title': 'رفيق القرآن',
          'desc': 'اقرأ 20 صفحة من الختمة المباركة',
          'icon': '📖',
          'unlocked': khatmahRead >= 20,
        },
        {
          'id': 'vault_keeper',
          'title': 'حارس الأسرار',
          'desc': 'احفظ 3 ملاحظات مشفرة في الخزنة',
          'icon': '🔐',
          'unlocked': notes.length >= 3,
        },
        {
          'id': 'streak_3',
          'title': 'شعلة الالتزام',
          'desc': 'حافظ على نشاطك لمدة 3 أيام متتالية',
          'icon': '🔥',
          'unlocked': streakDays >= 3,
        },
        {
          'id': 'scholar',
          'title': 'طالب متفوق',
          'desc': 'أضف موادك الدراسية وابدأ خطتك',
          'icon': '🎓',
          'unlocked': subjects.isNotEmpty,
        },
      ];

  int get unlockedBadgesCount => badgesList.where((b) => b['unlocked'] == true).length;

  /// إحصائيات سريعة للوحة القيادة
  int get completedHabitsCount => habits.where((h) => h['done'] == true).length;
  double get habitsProgress => habits.isEmpty ? 0.0 : completedHabitsCount / habits.length;

  int get totalStudyTargetMinutes =>
      subjects.fold<int>(0, (sum, s) => sum + ((s['target'] as int) * 60));

  int get totalStudyDoneMinutes =>
      subjects.fold<int>(0, (sum, s) => sum + ((s['doneMinutes'] as int?) ?? 0));

  double get studyProgress => totalStudyTargetMinutes == 0
      ? 0.0
      : (totalStudyDoneMinutes / totalStudyTargetMinutes).clamp(0.0, 1.0);

  /// تسجيل إتمام جلسة بومودورو
  Future<void> completeFocusSession({
    required int minutes,
    String? linkedSubjectName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    pomodoroCount++;
    totalFocusMinutes += minutes;
    await prefs.setInt('pomodoro_count', pomodoroCount);
    await prefs.setInt('total_focus_minutes', totalFocusMinutes);

    bool habitsChanged = false;
    for (final h in habits) {
      if (h['route'] == 'pomodoro' && h['done'] != true) {
        h['done'] = true;
        habitsChanged = true;
      }
    }
    if (habitsChanged) await _saveHabits(prefs);

    if (linkedSubjectName != null && linkedSubjectName.isNotEmpty) {
      final idx = subjects.indexWhere((s) => s['name'] == linkedSubjectName);
      if (idx != -1) {
        final currentMin = (subjects[idx]['doneMinutes'] as int?) ?? 0;
        final newMin = currentMin + minutes;
        subjects[idx]['doneMinutes'] = newMin;
        subjects[idx]['done'] = newMin ~/ 60;
        await _saveSubjects(prefs);
      }
    }

    notifyListeners();
  }

  // --- إدارة الملف الشخصي الموسع ---
  Future<void> updateProfileExtended({
    required String name,
    required String gender,
    required String avatarId,
    required String bio,
    required String faculty,
    required int focusGoalMin,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    userName = name.trim().isEmpty ? 'مستخدم الثعلب' : name.trim();
    userGender = gender;
    userAvatarId = avatarId;
    userBio = bio.trim();
    userFaculty = faculty.trim();
    dailyFocusGoalMinutes = focusGoalMin.clamp(15, 480);

    await prefs.setString('user_name', userName);
    await prefs.setString('user_gender', userGender);
    await prefs.setString('user_avatar_id', userAvatarId);
    await prefs.setString('user_bio', userBio);
    await prefs.setString('user_faculty', userFaculty);
    await prefs.setInt('daily_focus_goal_min', dailyFocusGoalMinutes);
    notifyListeners();
  }

  Future<void> updateProfile(String name, String gender) async {
    await updateProfileExtended(
      name: name,
      gender: gender,
      avatarId: userAvatarId,
      bio: userBio,
      faculty: userFaculty,
      focusGoalMin: dailyFocusGoalMinutes,
    );
  }

  Future<void> incrementDua() async {
    final prefs = await SharedPreferences.getInstance();
    sadaqahDuaCount++;
    await prefs.setInt('sadaqah_dua_count', sadaqahDuaCount);
    notifyListeners();
  }

  // --- إدارة العادات ---
  Future<void> addHabit(String title, {String? route}) async {
    final prefs = await SharedPreferences.getInstance();
    habits.add({'title': title.trim(), 'done': false, 'route': route});
    await _saveHabits(prefs);
    notifyListeners();
  }

  Future<void> toggleHabit(int index, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    habits[index]['done'] = value;
    await _saveHabits(prefs);
    notifyListeners();
  }

  Future<void> removeHabit(int index) async {
    final prefs = await SharedPreferences.getInstance();
    habits.removeAt(index);
    await _saveHabits(prefs);
    notifyListeners();
  }

  Future<void> _saveHabits(SharedPreferences prefs) async {
    await prefs.setString('thalab_habits_v2_json', jsonEncode(habits));
  }

  // --- إدارة المواد الدراسية ---
  Future<void> addSubject(String name, int targetHours) async {
    final prefs = await SharedPreferences.getInstance();
    subjects.add({
      'name': name.trim(),
      'target': targetHours.clamp(1, 300),
      'done': 0,
      'doneMinutes': 0,
    });
    await _saveSubjects(prefs);
    notifyListeners();
  }

  Future<void> adjustSubjectMinutes(int index, int deltaMinutes) async {
    final prefs = await SharedPreferences.getInstance();
    final targetMin = (subjects[index]['target'] as int) * 60;
    final current = (subjects[index]['doneMinutes'] as int?) ?? 0;
    final updated = (current + deltaMinutes).clamp(0, targetMin);
    subjects[index]['doneMinutes'] = updated;
    subjects[index]['done'] = updated ~/ 60;
    await _saveSubjects(prefs);
    notifyListeners();
  }

  Future<void> removeSubject(int index) async {
    final prefs = await SharedPreferences.getInstance();
    subjects.removeAt(index);
    await _saveSubjects(prefs);
    notifyListeners();
  }

  Future<void> _saveSubjects(SharedPreferences prefs) async {
    await prefs.setString('student_subjects_json', jsonEncode(subjects));
  }

  // --- إدارة الجدول الأسبوعي ---
  Future<void> addScheduleTask(String day, String task) async {
    final prefs = await SharedPreferences.getInstance();
    schedule.putIfAbsent(day, () => []);
    schedule[day]!.add(task.trim());
    await prefs.setString('student_schedule_json', jsonEncode(schedule));
    notifyListeners();
  }

  Future<void> removeScheduleTask(String day, int index) async {
    final prefs = await SharedPreferences.getInstance();
    schedule[day]?.removeAt(index);
    await prefs.setString('student_schedule_json', jsonEncode(schedule));
    notifyListeners();
  }

  // --- إدارة الملاحظات السرية المتطورة ---
  Future<void> addNote(
    String title,
    String body, {
    String tag = 'شخصي',
    bool pinned = false,
    bool isSecretAccount = false,
    String? secretUser,
    String? secretPass,
    int? expiresInHours,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final note = <String, dynamic>{
      'id': '${now.millisecondsSinceEpoch}',
      'title': title.trim().isEmpty ? 'ملاحظة سريعة' : title.trim(),
      'body': body.trim(),
      'tag': tag,
      'pinned': pinned,
      'isSecretAccount': isSecretAccount,
      'secretUser': secretUser ?? '',
      'secretPass': secretPass ?? '',
      'date': '${now.year}/${now.month}/${now.day}',
      if (expiresInHours != null && expiresInHours > 0)
        'expiresAtMs': now.add(Duration(hours: expiresInHours)).millisecondsSinceEpoch,
    };
    notes.insert(0, note);
    await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));
    notifyListeners();
  }

  Future<void> toggleNotePin(int index) async {
    final prefs = await SharedPreferences.getInstance();
    notes[index]['pinned'] = !(notes[index]['pinned'] == true);
    await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));
    notifyListeners();
  }

  Future<void> removeNote(int index) async {
    final prefs = await SharedPreferences.getInstance();
    notes.removeAt(index);
    await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));
    notifyListeners();
  }

  // --- إدارة كبسولة الزمن (Time Capsule) ---
  Future<void> addTimeCapsule({
    required String title,
    required String message,
    required DateTime unlockDate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    timeCapsules.insert(0, {
      'id': '${now.millisecondsSinceEpoch}',
      'title': title.trim().isEmpty ? 'رسالة إلى المستقبل' : title.trim(),
      'message': message.trim(),
      'createdAt': '${now.year}/${now.month}/${now.day}',
      'unlockAtMs': unlockDate.millisecondsSinceEpoch,
      'unlockDateStr': '${unlockDate.year}/${unlockDate.month}/${unlockDate.day}',
    });
    await prefs.setString('thalab_time_capsules_json', jsonEncode(timeCapsules));
    notifyListeners();
  }

  Future<void> removeTimeCapsule(int index) async {
    final prefs = await SharedPreferences.getInstance();
    timeCapsules.removeAt(index);
    await prefs.setString('thalab_time_capsules_json', jsonEncode(timeCapsules));
    notifyListeners();
  }

  /// تصدير نسخة احتياطية كاملة بصيغة JSON
  Future<String> exportBackupJson() async {
    await init(force: true);
    final payload = {
      'app': 'Thalab Super App',
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': {
        'userName': userName,
        'userGender': userGender,
        'userAvatarId': userAvatarId,
        'userBio': userBio,
        'userFaculty': userFaculty,
        'dailyFocusGoalMinutes': dailyFocusGoalMinutes,
      },
      'stats': {
        'khatmahRead': khatmahRead,
        'pomodoroCount': pomodoroCount,
        'totalFocusMinutes': totalFocusMinutes,
        'streakDays': streakDays,
      },
      'habits': habits,
      'subjects': subjects,
      'schedule': schedule,
      'notes': notes,
      'timeCapsules': timeCapsules,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// استيراد نسخة احتياطية كاملة من نص JSON
  Future<bool> importBackupJson(String jsonStr) async {
    try {
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      if (decoded['app'] != 'Thalab Super App') return false;

      final prefs = await SharedPreferences.getInstance();
      if (decoded['profile'] is Map) {
        final p = decoded['profile'];
        await prefs.setString('user_name', p['userName'] ?? userName);
        await prefs.setString('user_gender', p['userGender'] ?? userGender);
        if (p['userAvatarId'] != null) {
          await prefs.setString('user_avatar_id', p['userAvatarId']);
        }
        if (p['userBio'] != null) {
          await prefs.setString('user_bio', p['userBio']);
        }
        if (p['userFaculty'] != null) {
          await prefs.setString('user_faculty', p['userFaculty']);
        }
      }
      if (decoded['habits'] is List) {
        await prefs.setString('thalab_habits_v2_json', jsonEncode(decoded['habits']));
      }
      if (decoded['subjects'] is List) {
        await prefs.setString('student_subjects_json', jsonEncode(decoded['subjects']));
      }
      if (decoded['schedule'] is Map) {
        await prefs.setString('student_schedule_json', jsonEncode(decoded['schedule']));
      }
      if (decoded['notes'] is List) {
        await prefs.setString('thalab_vault_notes_json', jsonEncode(decoded['notes']));
      }
      if (decoded['timeCapsules'] is List) {
        await prefs.setString(
            'thalab_time_capsules_json', jsonEncode(decoded['timeCapsules']));
      }
      await init(force: true);
      return true;
    } catch (_) {
      return false;
    }
  }
}
