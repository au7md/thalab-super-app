part of 'thalab_hub_service.dart';

/// النسخ الاحتياطي والاستيراد — اتقصّت من thalab_hub_service.dart زي ما هي.
extension ThalabHubBackup on ThalabHubService {
  Future<String> exportBackupJson({bool includeSensitiveOptIn = false}) async {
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
        'userBio': userBio,
        'userFaculty': userFaculty,
        'dailyFocusGoalMinutes': dailyFocusGoalMinutes,
      },
      'stats': {
        'khatmahRead': khatmahRead,
        'pomodoroCount': pomodoroCount,
        'totalFocusMinutes': totalFocusMinutes,
        'streakDays': streakDays,
        'lifetimeHabitsDone': lifetimeHabitsDone,
        'sadaqahDuaCount': sadaqahDuaCount,
      },
      'quran': {
        'completedPages':
            qPrefs.getStringList('quran_completed_pages') ?? <String>[],
        'bookmarks': qPrefs.getStringList('quran_bookmarks') ?? <String>[],
        'favSurahs': qPrefs.getStringList('quran_fav_surahs') ?? <String>[],
        'lastPage': qPrefs.getInt('quran_last_page') ?? 1,
      },
      'habits': habits,
      'habitHistory': habitHistory,
      'subjects': subjects,
      'schedule': schedule,
      // الخزنة (ملاحظات، حسابات، كبسولات) لا تدخل النسخة الاحتياطية العادية أبداً:
      // الملف نصي غير مشفّر ويمكن مشاركته، والخزنة مشفّرة برقمك فقط.
      'vaultExcluded': true,
      'favoriteTools': favoriteTools,
      // البند 10: كل إعدادات التطبيق (مواقيت، مؤذن، أذكار، ورد، مظهر، موقع...)
      // ما عدا أي مفتاح سرّي أو خاص بالخزنة.
      'prefs': backupSnapshotPrefs(qPrefs,
          includeSensitiveOptIn: includeSensitiveOptIn),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<String> exportEncryptedBackupJson(String password) async {
    final plain = await exportBackupJson(includeSensitiveOptIn: true);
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
    final wasEncrypted = BackupCrypto.isEncryptedBackupJson(jsonStr);
    if (wasEncrypted) {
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
    try {
      final decodedRaw = jsonDecode(plain);
      if (decodedRaw is! Map<String, dynamic> ||
          !ThalabHubService._isValidBackupPayload(decodedRaw)) {
        return BackupImportResult.invalidFile;
      }
      final decoded = decodedRaw;

      final prefs = await SharedPreferences.getInstance();
      if (decoded['profile'] is Map) {
        final p = decoded['profile'] as Map;
        if (p['userName'] != null) {
          await prefs.setString('user_name', '${p['userName']}');
        }
        if (p['userGender'] != null) {
          // نسخة قديمة قد تحمل «ذكر»/«أنثى»؛ تُطبَّع للرمز الثابت.
          await prefs.setString(
            'user_gender',
            UserGender.fromStorage(p['userGender']).storageValue,
          );
        }
        if (p['userAvatarId'] != null) {
          await prefs.setString('user_avatar_id', '${p['userAvatarId']}');
        }
        if (p['userBio'] != null) {
          await prefs.setString('user_bio', '${p['userBio']}');
        }
        if (p['userFaculty'] != null) {
          await prefs.setString('user_faculty', '${p['userFaculty']}');
        }
        if (p['dailyFocusGoalMinutes'] is num) {
          await prefs.setInt(
            'daily_focus_goal_min',
            (p['dailyFocusGoalMinutes'] as num).toInt(),
          );
        }
      }
      if (decoded['stats'] is Map) {
        final s = decoded['stats'] as Map;
        Future<void> putInt(String k, String statKey) async {
          final v = s[statKey];
          if (v is num) {
            await prefs.setInt(k, v.toInt());
          }
        }

        await putInt('khatmah_pages_read', 'khatmahRead');
        await putInt('pomodoro_count', 'pomodoroCount');
        await putInt('total_focus_minutes', 'totalFocusMinutes');
        await putInt('thalab_streak_days', 'streakDays');
        await putInt('thalab_lifetime_habits', 'lifetimeHabitsDone');
        await putInt('sadaqah_dua_count', 'sadaqahDuaCount');
      }
      if (decoded['quran'] is Map) {
        final q = decoded['quran'] as Map;
        Future<void> putList(String k, String key) async {
          final v = q[key];
          if (v is List) {
            await prefs.setStringList(k, v.map((e) => '$e').toList());
          }
        }

        await putList('quran_completed_pages', 'completedPages');
        await putList('quran_bookmarks', 'bookmarks');
        await putList('quran_fav_surahs', 'favSurahs');
        final lp = q['lastPage'];
        if (lp is num) {
          await prefs.setInt('quran_last_page', lp.toInt().clamp(1, 604));
        }
        final done = q['completedPages'];
        if (done is List) {
          await prefs.setInt('khatmah_pages_read', done.length);
        }
      }
      if (decoded['habits'] is List) {
        await prefs.setString(
          'thalab_habits_v2_json',
          jsonEncode(decoded['habits']),
        );
      }
      if (decoded['habitHistory'] is Map) {
        await prefs.setString(
          'thalab_habit_history_json',
          jsonEncode(decoded['habitHistory']),
        );
      }
      if (decoded['subjects'] is List) {
        await prefs.setString(
          'student_subjects_json',
          jsonEncode(decoded['subjects']),
        );
      }
      if (decoded['schedule'] is Map) {
        await prefs.setString(
          'student_schedule_json',
          jsonEncode(decoded['schedule']),
        );
      }
      if (decoded['notes'] is List && vaultUnlocked) {
        notes = List<Map<String, dynamic>>.from(decoded['notes']);
        await _saveNotes(prefs);
      }
      if (decoded['timeCapsules'] is List && vaultUnlocked) {
        timeCapsules = List<Map<String, dynamic>>.from(decoded['timeCapsules']);
        await _saveCapsules(prefs);
      }
      if (decoded['favoriteTools'] is List) {
        await prefs.setStringList(
          ToolOrganization.favoritesKey,
          ToolOrganization.normalizeFavorites(
            (decoded['favoriteTools'] as List).map((e) => '$e'),
          ),
        );
      }
      // الإعدادات الكاملة (نسخة v3 وما بعدها). بتتطبّق بعد الحقول القديمة
      // عشان أحدث نسخة تكسب لو الملف فيه الاتنين.
      if (decoded['prefs'] is Map) {
        await restoreBackupPrefs(prefs, decoded['prefs'] as Map,
            allowSensitive: wasEncrypted);
        // لقطة الإعدادات قد تحمل قيمة الجنس العربية القديمة؛ تُطبَّع بعدها.
        final restoredGender = prefs.getString('user_gender');
        if (restoredGender != null) {
          await prefs.setString(
            'user_gender',
            UserGender.fromStorage(restoredGender).storageValue,
          );
        }
      }
      await init(force: true);
      return BackupImportResult.success;
    } catch (_) {
      return BackupImportResult.invalidFile;
    }
  }
}
