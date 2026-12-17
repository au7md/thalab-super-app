part of 'thalab_hub_service.dart';

/// التقدم والمواد — اتقصّت من thalab_hub_service.dart زي ما هي.
extension ThalabHubProgress on ThalabHubService {
  Future<void> completeFocusSession({
    required int minutes,
    String? linkedSubjectName,
    DateTime? at,
  }) async {
    await init(force: true);
    final prefs = await SharedPreferences.getInstance();
    final when = at ?? DateTime.now();
    final credited = minutes < 0 ? 0 : minutes;
    // جلسة انتهت أمس واكتُشفت اليوم: تُسجَّل في يومها ولا تلوّث
    // دقائق اليوم ولا عادة اليوم.
    final isToday = ThalabHubService.dayKey(when) ==
        ThalabHubService.dayKey(DateTime.now());
    pomodoroCount++;
    totalFocusMinutes += credited;
    if (isToday) focusTodayMinutes += credited;
    focusHistory = recordFocusSession(
      focusHistory,
      at: when,
      minutes: credited,
    );
    await prefs.setInt('pomodoro_count', pomodoroCount);
    await prefs.setInt('total_focus_minutes', totalFocusMinutes);
    if (isToday) {
      await prefs.setString(
        'thalab_focus_today_date',
        ThalabHubService.dayKey(when),
      );
      await prefs.setInt('thalab_focus_today_min', focusTodayMinutes);
    }
    await prefs.setString(
      'focus_history_v1_json',
      encodeFocusHistory(focusHistory),
    );

    if (linkedSubjectName != null && linkedSubjectName.isNotEmpty) {
      final idx = subjects.indexWhere((s) => s['name'] == linkedSubjectName);
      if (idx != -1) {
        final currentMin = (subjects[idx]['doneMinutes'] as int?) ?? 0;
        final newMin = currentMin + credited;
        subjects[idx]['doneMinutes'] = newMin;
        subjects[idx]['done'] = newMin ~/ 60;
        await _saveSubjects(prefs);
      }
    }

    _notify();
  }

  /// الملف الشخصي: اسم ونبذة وصورة أو ثعلب تعبيري وجنس ويوم ميلاد
  /// اختياري وهدف تركيز. كلها بمفاتيح قائمة تنعكس حيث تظهر:
  /// user_name على تحية الرئيسية، user_avatar_id على بطاقة المزيد،
  /// age_birth_date_ms على أداة حساب العمر، daily_focus_goal_min
  /// على واحة التركيز؛ والجديد الموثق profile_bio وprofile_photo_b64.
  /// profile_color يبقى محفوظًا كما هو لتوافق النسخ القديمة فقط —
  /// دوائر الألوان لم تعد خيارًا في الواجهة.
  Future<void> updateProfileBasic({
    required String name,
    required String bio,
    required String photoB64,
    required int colorValue,
    required int focusGoalMin,
    UserGender? gender,
    String? moodId,
    String? birthdate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    userName = name.trim();
    profileBio = bio.trim();
    profilePhotoB64 = photoB64;
    profileColorValue = colorValue;
    if (gender != null) userGender = gender;
    if (moodId != null && moodId.isNotEmpty) profileMoodId = moodId;
    if (birthdate != null) profileBirthdate = birthdate.trim();
    dailyFocusGoalMinutes = focusGoalMin.clamp(15, 480);
    await prefs.setString('user_name', userName);
    await prefs.setString('profile_bio', profileBio);
    if (profilePhotoB64.isEmpty) {
      await prefs.remove('profile_photo_b64');
    } else {
      await prefs.setString('profile_photo_b64', profilePhotoB64);
    }
    await prefs.setInt('profile_color', profileColorValue);
    await prefs.setString('user_gender', userGender.storageValue);
    await prefs.setString('profile_mood', profileMoodId);
    if (profileBirthdate.isEmpty) {
      await prefs.remove('profile_birthdate');
      await prefs.remove('age_birth_date_ms');
    } else {
      await prefs.setString('profile_birthdate', profileBirthdate);
      final parsed = DateTime.tryParse(profileBirthdate);
      if (parsed != null) {
        await prefs.setInt(
          'age_birth_date_ms',
          DateTime(parsed.year, parsed.month, parsed.day)
              .millisecondsSinceEpoch,
        );
      }
    }
    await prefs.setInt('daily_focus_goal_min', dailyFocusGoalMinutes);
    _notify();
  }

  /// مسار قديم (جنس/شخصية/كلية) لم يعد له واجهة في الملف الجديد؛
  /// يبقى لتوافق الاستدعاءات والنسخ القديمة فقط.
  Future<void> updateProfileExtended({
    required String name,
    required UserGender gender,
    required String avatarId,
    required String faculty,
    required int focusGoalMin,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    userName = name.trim();
    userGender = gender;
    userAvatarId = avatarId;
    userFaculty = faculty.trim();
    dailyFocusGoalMinutes = focusGoalMin.clamp(15, 480);

    await prefs.setString('user_name', userName);
    await prefs.setString('user_gender', userGender.storageValue);
    await prefs.setString('user_avatar_id', userAvatarId);
    await prefs.setString('user_faculty', userFaculty);
    await prefs.setInt('daily_focus_goal_min', dailyFocusGoalMinutes);
    _notify();
  }

  Future<void> updateProfile(String name, UserGender gender) async {
    await updateProfileExtended(
      name: name,
      gender: gender,
      avatarId: userAvatarId,
      faculty: userFaculty,
      focusGoalMin: dailyFocusGoalMinutes,
    );
  }

  Future<void> incrementDua() async {
    final prefs = await SharedPreferences.getInstance();
    sadaqahDuaCount++;
    await prefs.setInt('sadaqah_dua_count', sadaqahDuaCount);
    _notify();
  }

  Future<void> addSubject(String name, int targetHours) async {
    final prefs = await SharedPreferences.getInstance();
    subjects.add({
      'name': name.trim(),
      'target': targetHours.clamp(1, 300),
      'done': 0,
      'doneMinutes': 0,
    });
    await _saveSubjects(prefs);
    _notify();
  }

  Future<void> adjustSubjectMinutes(int index, int deltaMinutes) async {
    if (index < 0 || index >= subjects.length) return;
    final prefs = await SharedPreferences.getInstance();
    final targetMin = (subjects[index]['target'] as int) * 60;
    final current = (subjects[index]['doneMinutes'] as int?) ?? 0;
    final updated = (current + deltaMinutes).clamp(0, targetMin);
    subjects[index]['doneMinutes'] = updated;
    subjects[index]['done'] = updated ~/ 60;
    await _saveSubjects(prefs);
    _notify();
  }

  Future<void> removeSubject(int index) async {
    if (index < 0 || index >= subjects.length) return;
    final prefs = await SharedPreferences.getInstance();
    subjects.removeAt(index);
    await _saveSubjects(prefs);
    _notify();
  }

  Future<void> _saveSubjects(SharedPreferences prefs) async {
    await prefs.setString('student_subjects_json', jsonEncode(subjects));
  }

  Future<void> addScheduleTask(String day, String task) async {
    if (!scheduleDayCodes.contains(day) || task.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    schedule.putIfAbsent(day, () => []);
    schedule[day] = sortScheduleTasks([...schedule[day]!, task.trim()]);
    await prefs.setString('student_schedule_json', jsonEncode(schedule));
    _notify();
  }

  Future<void> removeScheduleTask(String day, int index) async {
    final tasks = schedule[day];
    if (tasks == null || index < 0 || index >= tasks.length) return;
    final prefs = await SharedPreferences.getInstance();
    tasks.removeAt(index);
    await prefs.setString('student_schedule_json', jsonEncode(schedule));
    _notify();
  }
}
