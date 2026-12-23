part of 'thalab_hub_service.dart';

/// النسخ الاحتياطي والاستيراد.
///
/// التصدير: ملف/حالة باقية فقط — لا عادات ولا مفضلة أدوات ولا
/// أي محذوف، ولقطة التفضيلات قائمة سماح (backup_prefs.dart).
/// الاستيراد: فك كامل ثم خطة كتابة واحدة محصورة القيم تُطبَّق
/// دفعة واحدة مع تراجع كامل عند الفشل. حقول النسخ العتيقة
/// للمحذوفات (عادات/مفضلة) وللخزنة القديمة بنص صريح
/// (notes/timeCapsules) تُتجاهل كليًا ولا تُزرع أبدًا بصمت،
/// سواء كانت الخزنة مفتوحة أو مقفولة — لا نجاح معلن فوق زرع
/// أو تجاهل خفي لبيانات سرية.
extension ThalabHubBackup on ThalabHubService {
  Future<String> exportBackupJson() async {
    await init(force: true);
    final qPrefs = await SharedPreferences.getInstance();
    final payload = {
      'app': 'Thalab Super App',
      'version': 3,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': {
        'userName': userName,
        'userGender': userGender.storageValue,
        'userAvatarId': userAvatarId,
        'userFaculty': userFaculty,
        'profileBio': profileBio,
        'profileColorValue': profileColorValue,
        'profileMoodId': profileMoodId,
        'profileBirthdate': profileBirthdate,
        'dailyFocusGoalMinutes': dailyFocusGoalMinutes,
      },
      'stats': {
        'pomodoroCount': pomodoroCount,
        'totalFocusMinutes': totalFocusMinutes,
      },
      'quran': {
        'bookmarks': qPrefs.getStringList('quran_bookmarks') ?? <String>[],
        'favSurahs': qPrefs.getStringList('quran_fav_surahs') ?? <String>[],
        'lastPage': qPrefs.getInt('quran_last_page') ?? 1,
      },
      'subjects': subjects,
      'schedule': schedule,
      // جيب الثعلب السري لا يدخل أي نسخة عادية أو مشفّرة هنا:
      // تصديره المشفر المستقل (إن وُجد) من إعدادات الجيب وحده.
      'vaultExcluded': true,
      'prefs': backupSnapshotPrefs(qPrefs),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<String> exportEncryptedBackupJson(String password) async {
    final plain = await exportBackupJson();
    return BackupCrypto.encryptBackupJsonAsync(plain, password);
  }

  Future<bool> importBackupJson(String jsonStr, {String? password}) async =>
      (await importBackup(jsonStr, password: password)) ==
      BackupImportResult.success;

  Future<BackupImportResult> importBackup(
    String jsonStr, {
    String? password,
  }) async {
    var plain = jsonStr;
    if (BackupCrypto.isEncryptedBackupJson(jsonStr)) {
      if (password == null || password.isEmpty) {
        return BackupImportResult.passwordRequired;
      }
      try {
        plain = await BackupCrypto.decryptBackupJsonAsync(jsonStr, password);
      } on BackupCryptoException catch (e) {
        return switch (e.error) {
          BackupCryptoError.wrongPasswordOrTampered =>
            BackupImportResult.wrongPasswordOrTampered,
          BackupCryptoError.unsupported =>
            BackupImportResult.unsupportedEncrypted,
          _ => BackupImportResult.invalidFile,
        };
      }
    }

    final Object? decodedRaw;
    try {
      decodedRaw = jsonDecode(plain);
    } catch (e) {
      ErrorLog.instance.record(
        'backup: import file is not valid JSON',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:import-parse',
        errorType: '${e.runtimeType}',
      );
      return BackupImportResult.invalidFile;
    }
    if (decodedRaw is! Map<String, dynamic> ||
        !ThalabHubService._isValidBackupPayload(decodedRaw)) {
      return BackupImportResult.invalidFile;
    }
    final decoded = decodedRaw;

    // خطة كتابة كاملة قبل لمس أي قيمة: حقول علوية قديمة أولًا
    // ثم لقطة التفضيلات فوقها (الأحدث يكسب)، وكل قيمة محصورة
    // أو مُسقَطة. المحذوفات والخزنة القديمة ليست في الخطة أصلًا.
    final plan = <String, Object>{};

    void putString(String key, Object? value, {int maxLength = 1000}) {
      if (value is String && value.length <= maxLength) plan[key] = value;
    }

    void putClampedInt(String key, Object? value, int lo, int hi) {
      if (value is num && value.isFinite) {
        plan[key] = value.toInt().clamp(lo, hi);
      }
    }

    void putStringList(String key, Object? value) {
      if (value is List && value.length <= 20000) {
        plan[key] = value.map((e) => '$e').toList();
      }
    }

    if (decoded['profile'] is Map) {
      final p = decoded['profile'] as Map;
      putString('user_name', p['userName'], maxLength: 200);
      if (p['userGender'] != null) {
        // نسخة قديمة قد تحمل «ذكر»/«أنثى»؛ تُطبَّع للرمز الثابت.
        plan['user_gender'] = UserGender.fromStorage(p['userGender'])
            .storageValue;
      }
      putString('user_avatar_id', p['userAvatarId'], maxLength: 100);
      putString('user_faculty', p['userFaculty'], maxLength: 200);
      putString('profile_bio', p['profileBio'], maxLength: 1000);
      putString('profile_mood', p['profileMoodId'], maxLength: 40);
      putString('profile_birthdate', p['profileBirthdate'], maxLength: 20);
      putClampedInt(
        'profile_color',
        p['profileColorValue'],
        -2147483648,
        2147483647,
      );
      putClampedInt(
        'daily_focus_goal_min',
        p['dailyFocusGoalMinutes'],
        15,
        480,
      );
      // يوم الميلاد الاختياري: نطاق عاقل (1900..2100) لا قيمة خام.
      putClampedInt(
        'age_birth_date_ms',
        p['profileBirthDateMs'],
        -2208988800000,
        4102444800000,
      );
    }
    if (decoded['stats'] is Map) {
      final s = decoded['stats'] as Map;
      putClampedInt('pomodoro_count', s['pomodoroCount'], 0, 10000000);
      putClampedInt('total_focus_minutes', s['totalFocusMinutes'], 0, 10000000);
    }
    if (decoded['quran'] is Map) {
      final q = decoded['quran'] as Map;
      putStringList('quran_bookmarks', q['bookmarks']);
      putStringList('quran_fav_surahs', q['favSurahs']);
      putClampedInt('quran_last_page', q['lastPage'], 1, 604);
    }
    if (decoded['subjects'] is List) {
      // تطبيع بمنطق الطلاب نفسه: أسماء فارغة تُسقَط والأهداف
      // والدقائق محصورة، بدل زرع JSON خام كما جاء.
      plan['student_subjects_json'] = jsonEncode(
        parseSubjects(jsonEncode(decoded['subjects'])),
      );
    }
    if (decoded['schedule'] is Map) {
      plan['student_schedule_json'] = jsonEncode(
        parseSchedule(jsonEncode(decoded['schedule'])),
      );
    }
    if (decoded['prefs'] is Map) {
      plan.addAll(planRestoreBackupPrefs(decoded['prefs'] as Map));
      final restoredGender = plan['user_gender'];
      if (restoredGender is String) {
        plan['user_gender'] = UserGender.fromStorage(restoredGender)
            .storageValue;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    try {
      await applyPlannedPrefs(prefs, plan);
    } catch (e) {
      // applyPlannedPrefs تراجع عن كل ما كتبه؛ لا شيء تغيّر.
      ErrorLog.instance.record(
        'backup import: apply plan failed',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:import-apply',
        errorType: '${e.runtimeType}',
      );
      return BackupImportResult.invalidFile;
    }

    await init(force: true);
    // المستعاد يغيّر الموقع/الطريقة/المؤذن/الهدوء: إعادة جدولة
    // فورية بأفضل جهد — فشلها لا يحوّل استعادة ناجحة لفشل معلن.
    try {
      await PrayerSettings.load();
      await RafiqNotificationsService.instance.resyncFromSavedLocation();
      // المنبّهات المستعادة تُجدوَل فورًا، وما حذفته الاستعادة
      // يُلغى من النظام الأصلي بدل أن يرنّ من جدولة قديمة.
      final alarmBundle = await AlarmService.load();
      await AlarmService.syncNative(
        alarms: alarmBundle.alarms,
        settings: alarmBundle.settings,
      );
    } catch (e) {
      ErrorLog.instance.record(
        'backup import: resync after restore failed',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:import-resync',
        errorType: '${e.runtimeType}',
      );
    }
    return BackupImportResult.success;
  }
}
