import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خدمة البيانات المركزية والتكامل بين أقسام التطبيق (رفيق، الإنتاجية، الدراسة، الأدوات)
class ThalabHubService extends ChangeNotifier {
  ThalabHubService._();
  static final ThalabHubService instance = ThalabHubService._();

  bool _loaded = false;

  String userName = 'أحمد';
  String userGender = 'ذكر';

  int khatmahRead = 0;
  int pomodoroCount = 0;
  int totalFocusMinutes = 0;
  int sadaqahDuaCount = 0;

  List<Map<String, dynamic>> habits = [];
  List<Map<String, dynamic>> subjects = [];
  Map<String, List<String>> schedule = {};
  List<Map<String, dynamic>> notes = [];

  Future<void> init({bool force = false}) async {
    if (_loaded && !force) return;
    final prefs = await SharedPreferences.getInstance();

    userName = prefs.getString('user_name') ?? 'مستخدم الثعلب';
    userGender = prefs.getString('user_gender') ?? 'ذكر';
    khatmahRead = prefs.getInt('khatmah_pages_read') ?? 0;
    pomodoroCount = prefs.getInt('pomodoro_count') ?? 0;
    totalFocusMinutes = prefs.getInt('total_focus_minutes') ?? (pomodoroCount * 25);
    sadaqahDuaCount = prefs.getInt('sadaqah_dua_count') ?? 0;

    // تحميل العادات (مع الحفاظ على التوافق مع المفتاح القديم)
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

    // تحميل المواد الدراسية (مع دعم الدقائق المنجزة بجانب الساعات)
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

    // تحميل الملاحظات
    final rawNotes = prefs.getString('thalab_vault_notes_json');
    if (rawNotes != null && rawNotes.isNotEmpty) {
      notes = List<Map<String, dynamic>>.from(jsonDecode(rawNotes));
    }

    _loaded = true;
    notifyListeners();
  }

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

  /// تسجيل إتمام جلسة بومودورو وربطها تلقائياً بالعادات والمادة الدراسية المختارة
  Future<void> completeFocusSession({
    required int minutes,
    String? linkedSubjectName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    pomodoroCount++;
    totalFocusMinutes += minutes;
    await prefs.setInt('pomodoro_count', pomodoroCount);
    await prefs.setInt('total_focus_minutes', totalFocusMinutes);

    // 1. تحديث عادة التركيز تلقائياً إن وجدت
    bool habitsChanged = false;
    for (final h in habits) {
      if (h['route'] == 'pomodoro' && h['done'] != true) {
        h['done'] = true;
        habitsChanged = true;
      }
    }
    if (habitsChanged) await _saveHabits(prefs);

    // 2. إضافة وقت الجلسة للمادة الدراسية المرتبطة تلقائياً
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

  // --- إدارة الملف الشخصي ---
  Future<void> updateProfile(String name, String gender) async {
    final prefs = await SharedPreferences.getInstance();
    userName = name.trim().isEmpty ? 'مستخدم الثعلب' : name.trim();
    userGender = gender;
    await prefs.setString('user_name', userName);
    await prefs.setString('user_gender', userGender);
    notifyListeners();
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

  // --- إدارة الملاحظات السرية ---
  Future<void> addNote(String title, String body, {String tag = 'عام'}) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    notes.insert(0, {
      'title': title.trim().isEmpty ? 'ملاحظة سريعة' : title.trim(),
      'body': body.trim(),
      'tag': tag,
      'date': '${now.year}/${now.month}/${now.day}',
    });
    await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));
    notifyListeners();
  }

  Future<void> removeNote(int index) async {
    final prefs = await SharedPreferences.getInstance();
    notes.removeAt(index);
    await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));
    notifyListeners();
  }

  /// تصدير نسخة احتياطية كاملة بصيغة JSON
  Future<String> exportBackupJson() async {
    await init(force: true);
    final payload = {
      'app': 'Thalab Super App',
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': {'userName': userName, 'userGender': userGender},
      'stats': {
        'khatmahRead': khatmahRead,
        'pomodoroCount': pomodoroCount,
        'totalFocusMinutes': totalFocusMinutes,
      },
      'habits': habits,
      'subjects': subjects,
      'schedule': schedule,
      'notes': notes,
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
      await init(force: true);
      return true;
    } catch (_) {
      return false;
    }
  }
}
