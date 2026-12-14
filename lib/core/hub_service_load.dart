part of 'thalab_hub_service.dart';

/// التحميل والمزامنة — اتقصّت من thalab_hub_service.dart زي ما هي.
extension ThalabHubLoad on ThalabHubService {
  Future<void> init({bool force = false}) {
    if (_loaded && !force) {
      return Future<void>.value();
    }
    return _running ??= _load().whenComplete(() => _running = null);
  }

  Future<void> refresh() => init(force: true);

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();

    userName = (prefs.getString('user_name') ?? '').trim();
    final storedGender = prefs.getString('user_gender');
    userGender = UserGender.fromStorage(storedGender);
    if (UserGender.needsMigration(storedGender)) {
      // ترحيل القيمة العربية القديمة للرمز الثابت مرة واحدة.
      await prefs.setString('user_gender', userGender.storageValue);
    }
    userAvatarId = prefs.getString('user_avatar_id') ?? 'fox_classic';
    _userBio = prefs.getString('user_bio');
    _userFaculty = prefs.getString('user_faculty');
    dailyFocusGoalMinutes = prefs.getInt('daily_focus_goal_min') ?? 60;
    dailyHabitsGoal = prefs.getInt('daily_habits_goal') ?? 3;

    khatmahRead = prefs.getInt('khatmah_pages_read') ?? 0;
    pomodoroCount = prefs.getInt('pomodoro_count') ?? 0;
    totalFocusMinutes =
        prefs.getInt('total_focus_minutes') ?? (pomodoroCount * 25);
    sadaqahDuaCount = prefs.getInt('sadaqah_dua_count') ?? 0;
    lifetimeHabitsDone = prefs.getInt('thalab_lifetime_habits') ?? 0;

    final now = DateTime.now();
    final today = ThalabHubService.dayKey(now);

    // سلسلة الالتزام اليومية (Streak)
    final todayKey = _legacyKey(now);
    // أمس بتقويم حائطي: طرح 24 ساعة عبر توقيت صيفي يزيح اليوم.
    final yesterdayKey = _legacyKey(DateTime(now.year, now.month, now.day - 1));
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

    // تركيز اليوم
    if ((prefs.getString('thalab_focus_today_date') ?? '') != today) {
      focusTodayMinutes = 0;
      await prefs.setString('thalab_focus_today_date', today);
      await prefs.setInt('thalab_focus_today_min', 0);
    } else {
      focusTodayMinutes = prefs.getInt('thalab_focus_today_min') ?? 0;
    }

    // سجل التركيز اليومي + بذر دقائق اليوم المعروفة عند أول تشغيل
    // (عدد جلسات اليوم قبل السجل غير معروف فلا يُخترع: جلسات=0).
    focusHistory = decodeFocusHistory(
      prefs.getString('focus_history_v1_json'),
    );
    if (focusHistory.isEmpty && focusTodayMinutes > 0) {
      focusHistory = {
        today: FocusDay(minutes: focusTodayMinutes),
      };
      await prefs.setString(
        'focus_history_v1_json',
        encodeFocusHistory(focusHistory),
      );
    }

    // سجل العادات
    habitHistory = parseHabitHistory(
      prefs.getString('thalab_habit_history_json'),
    );

    // العادات
    final rawHabits = prefs.getString('thalab_habits_v2_json');
    if (rawHabits != null && rawHabits.isNotEmpty) {
      // محصّن: عنصر تالف يُسقَط وحده بدل إيقاع الخدمة كلها.
      habits = parseHabits(rawHabits);
    } else {
      habits = [
        {
          'title': _l10n.hubDefaultHabitAdhkar,
          'done': false,
          'route': 'adhkar'
        },
        {'title': _l10n.hubDefaultHabitQuran, 'done': false, 'route': 'quran'},
        {
          'title': _l10n.hubDefaultHabitFocus,
          'done': false,
          'route': 'pomodoro'
        },
      ];
      await _saveHabits(prefs);
    }

    // تصفير العادات مع بداية يوم جديد (مع حفظ حصيلة اليوم السابق)
    final habitsDate = prefs.getString('thalab_habits_date') ?? '';
    if (habitsDate != today) {
      if (habitsDate.isNotEmpty) {
        habitHistory[habitsDate] = completedHabitsCount;
        for (final h in habits) {
          h['done'] = false;
        }
        await _saveHabits(prefs);
      }
      await prefs.setString('thalab_habits_date', today);
    }
    _trimHistory();
    await _saveHistory(prefs);

    // خط الأساس لقراءة القرآن اليوم
    if ((prefs.getString('thalab_quran_base_date') ?? '') != today) {
      await prefs.setString('thalab_quran_base_date', today);
      await prefs.setInt('thalab_quran_base_pages', khatmahRead);
      await prefs.setInt(
        'thalab_quran_base_last',
        prefs.getInt('quran_last_page') ?? 1,
      );
    }
    await _syncAutoHabits(prefs, today);

    // المواد الدراسية (محصّنة: اسم فارغ/أنواع غريبة لا توقّع الشاشة)
    subjects = parseSubjects(prefs.getString('student_subjects_json'));

    // الجدول الأسبوعي: مفاتيح رمزية ثابتة (sat..fri)؛ المفاتيح العربية
    // القديمة تُرحَّل مرة واحدة وتُحفظ بالرموز.
    final rawSched = prefs.getString('student_schedule_json');
    schedule = parseSchedule(rawSched);
    if (rawSched != null &&
        rawSched.isNotEmpty &&
        jsonEncode(schedule) != rawSched) {
      await prefs.setString('student_schedule_json', jsonEncode(schedule));
    }

    vaultNoteCount = prefs.getInt('vault_notes_count') ?? 0;
    vaultCapsuleCount = prefs.getInt('vault_capsules_count') ?? 0;
    // الملاحظات وكبسولات الزمن مشفّرة على الجهاز: لا تُقرأ إلا بعد فتح الخزنة.
    final key = _vaultKey;
    if (key == null) {
      notes = [];
      timeCapsules = [];
    } else {
      await _loadNotesWith(key, prefs);
      await _loadCapsulesWith(key, prefs);
    }

    // الأدوات المفضلة والأخيرة (القواعد في ToolOrganization)
    favoriteTools = ToolOrganization.normalizeFavorites(
      prefs.getStringList(ToolOrganization.favoritesKey) ?? const <String>[],
    );
    recentTools = ToolOrganization.normalizeRecents(
      prefs.getStringList(ToolOrganization.recentsKey) ?? const <String>[],
    );

    _loaded = true;
    _notify();
  }

  String _legacyKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  void _trimHistory() {
    if (habitHistory.length <= 60) {
      return;
    }
    final keys = habitHistory.keys.toList()..sort();
    for (final k in keys.take(habitHistory.length - 60)) {
      habitHistory.remove(k);
    }
  }

  Future<void> _saveHistory(SharedPreferences prefs) async {
    await prefs.setString(
      'thalab_habit_history_json',
      jsonEncode(habitHistory),
    );
  }

  Future<void> _syncAutoHabits(SharedPreferences prefs, String today) async {
    final basePages = prefs.getInt('thalab_quran_base_pages') ?? khatmahRead;
    final baseLast = prefs.getInt('thalab_quran_base_last') ?? 1;
    final lastNow = prefs.getInt('quran_last_page') ?? 1;
    final quranToday = khatmahRead > basePages || lastNow != baseLast;

    final adhkarToday = (prefs.getString('adhkar_progress_date') != null) &&
        ((prefs.getInt('adhkar_completed_today') ?? 0) > 0) &&
        _isTodayAdhkarDate(prefs.getString('adhkar_progress_date') ?? '');

    var changed = false;
    for (final h in habits) {
      if (h['done'] == true) {
        continue;
      }
      final route = h['route'];
      if ((route == 'quran' && quranToday) ||
          (route == 'adhkar' && adhkarToday)) {
        h['done'] = true;
        lifetimeHabitsDone++;
        changed = true;
      }
    }
    if (changed) {
      await _saveHabits(prefs);
      await prefs.setInt('thalab_lifetime_habits', lifetimeHabitsDone);
    }
  }

  bool _isTodayAdhkarDate(String saved) {
    final now = DateTime.now();
    return saved == ThalabHubService.dayKey(now) || saved == _legacyKey(now);
  }
}
