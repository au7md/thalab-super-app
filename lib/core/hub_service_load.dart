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
    // ذكر/أنثى فقط؛ غياب القيمة أو قيمة قديمة مجهولة = الافتراضي.
    userGender = UserGender.fromStorage(storedGender);
    if (UserGender.needsMigration(storedGender)) {
      // ترحيل القيمة العربية القديمة للرمز الثابت مرة واحدة.
      await prefs.setString('user_gender', userGender.storageValue);
    }
    userAvatarId = prefs.getString('user_avatar_id') ?? 'fox_classic';
    _userFaculty = prefs.getString('user_faculty');
    // الملف الشخصي الجديد: نبذة وصورة مصغّرة (base64 صغيرة تسافر في
    // النسخة الاحتياطية وتُستعاد على جهاز جديد، بلا مسار ملف محلي)
    // ولون بديل عند غياب الصورة. مفاتيح جديدة موثقة هنا.
    profileBio = prefs.getString('profile_bio') ?? '';
    profilePhotoB64 = prefs.getString('profile_photo_b64') ?? '';
    profileColorValue = prefs.getInt('profile_color') ?? 0;
    profileMoodId = prefs.getString('profile_mood') ?? 'laughing';
    profileBirthdate = prefs.getString('profile_birthdate') ?? '';
    if (profileBirthdate.isEmpty) {
      // مزامنة مع مفتاح حاسبة العمر القائم: يوم ميلاد واحد في المكانين.
      final ageMs = prefs.getInt('age_birth_date_ms');
      if (ageMs != null) {
        final d = DateTime.fromMillisecondsSinceEpoch(ageMs);
        profileBirthdate =
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      }
    }
    dailyFocusGoalMinutes = (prefs.getInt('daily_focus_goal_min') ?? 60).clamp(
      15,
      480,
    );

    pomodoroCount = prefs.getInt('pomodoro_count') ?? 0;
    totalFocusMinutes =
        prefs.getInt('total_focus_minutes') ?? (pomodoroCount * 25);
    sadaqahDuaCount = prefs.getInt('sadaqah_dua_count') ?? 0;

    final now = DateTime.now();
    final today = ThalabHubService.dayKey(now);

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
    focusHistory = decodeFocusHistory(prefs.getString('focus_history_v1_json'));
    if (focusHistory.isEmpty && focusTodayMinutes > 0) {
      focusHistory = {today: FocusDay(minutes: focusTodayMinutes)};
      await prefs.setString(
        'focus_history_v1_json',
        encodeFocusHistory(focusHistory),
      );
    }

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

    // الخزنة القديمة محذوفة: عدّاداها صفر صادق دائمًا (بطاقة المزيد
    // تعرض عدد الجيب الحقيقي وهو مفتوح فقط)، ولا قراءة لأي بقايا.
    vaultNoteCount = 0;
    vaultCapsuleCount = 0;
    notes = [];
    timeCapsules = [];

    _loaded = true;
    _notify();
  }
}
