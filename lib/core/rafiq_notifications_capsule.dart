part of 'rafiq_notifications_service.dart';

// جزء من نفس مكتبة rafiq_notifications_service.dart، فالدوال دي أعضاء في
// RafiqNotificationsService، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// تذكيرات كبسولة الخزنة واستعادة إشعارات الآخرين بعد الإلغاء.
/// اتقصّ من rafiq_notifications_service.dart زي ما هو، بلا أي تغيير.

extension RafiqNotificationsCapsule on RafiqNotificationsService {
  /// مزامنة إشعارات الكبسولات القادمة: [reminders] خريطة
  /// معرّف كبسولة ← موعد فتحها. تُلغى المجدولة التي لم تعد في
  /// القائمة، وتُجدوَل القادمة (الماضي لا يُجدوَل). النص عام
  /// مقصودًا: لا عنوان كبسولة ولا محتواها في الإشعار أبدًا.
  ///
  /// مزامنة الإشعارات الكاملة (_doSyncBody) تبدأ بـ cancelAll
  /// فتمسح هذه أيضًا؛ لذلك تعيدها المزامنة نفسها فورًا بعد
  /// المسح بـ [forceReschedule] (الخريطة المحفوظة تقول «مجدولة»
  /// وهي لم تعد كذلك، فبدون الفرض يتخطاها منطق «الثابت يبقى»).
  Future<void> syncPocketCapsuleReminders(
    Map<String, DateTime> reminders, {
    required String title,
    required String body,
    bool forceReschedule = false,
  }) async {
    await init();
    if (!_initialized) return;
    await _configureLocalTimeZone();
    final prefs = await SharedPreferences.getInstance();
    // قراءة المجدول سابقًا (معرّف كبسولة ← [notifId, openAtMs]).
    final previous = <String, (int, int)>{};
    final raw = prefs.getString(RafiqNotificationsService._pocketCapsuleKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = RafiqNotificationsService._decodePocketCapsuleMap(raw);
        previous.addAll(decoded);
      } catch (e) {
        ErrorLog.instance.record(
          'notifications: pocket capsule JSON unreadable',
          StackTrace.current,
          kind: 'notifications',
          where: 'notifications:pocket-capsule-decode',
          errorType: '${e.runtimeType}',
        );
        // خريطة تالفة: نبدأ من صفر بدل التعطل.
      }
    }
    final masterOn = prefs.getBool('notif_master_enabled') ?? true;
    final now = DateTime.now();
    final next = <String, (int, int)>{};
    final usedIds = <int>{};
    if (masterOn) {
      for (final e in reminders.entries) {
        if (!e.value.isAfter(now)) continue;
        var id = previous[e.key]?.$1 ?? -1;
        if (id < 0 || usedIds.contains(id)) {
          // معرّف مستقر من بصمة معرّف الكبسولة، مع تفادي التصادم.
          id =
              RafiqNotificationsService.pocketCapsuleIdBase +
              (e.key.hashCode.abs() %
                  RafiqNotificationsService.pocketCapsuleIdCount);
          var guard = 0;
          while (usedIds.contains(id) &&
              guard < RafiqNotificationsService.pocketCapsuleIdCount) {
            id =
                RafiqNotificationsService.pocketCapsuleIdBase +
                ((id - RafiqNotificationsService.pocketCapsuleIdBase + 1) %
                    RafiqNotificationsService.pocketCapsuleIdCount);
            guard++;
          }
          if (usedIds.contains(id)) continue; // النطاق ممتلئ: بلا إشعار
        }
        usedIds.add(id);
        next[e.key] = (id, e.value.millisecondsSinceEpoch);
      }
    }
    // إلغاء ما لم يعد مطلوبًا أو تغيّر موعده/معرّفه.
    for (final e in previous.entries) {
      final n = next[e.key];
      if (n == null || n.$1 != e.value.$1 || n.$2 != e.value.$2) {
        await _plugin.cancel(e.value.$1);
      }
    }
    // جدولة الجديد/المتغير فقط؛ الثابت كما هو يبقى مجدولًا —
    // إلا بعد cancelAll فالثابت نفسه لم يعد مجدولًا فعليًا.
    for (final e in next.entries) {
      final prev = previous[e.key];
      if (!forceReschedule &&
          prev != null &&
          prev.$1 == e.value.$1 &&
          prev.$2 == e.value.$2) {
        continue;
      }
      await _ensureChannel(
        id: 'thalab_pocket_${RafiqNotificationsService._cv}',
        name: title,
        importance: Importance.high,
      );
      final exact = await canScheduleExactAlarms();
      try {
        await _plugin.zonedSchedule(
          e.value.$1,
          title,
          body,
          tz.TZDateTime.from(
            DateTime.fromMillisecondsSinceEpoch(e.value.$2),
            tz.local,
          ),
          NotificationDetails(
            android: AndroidNotificationDetails(
              'thalab_pocket_${RafiqNotificationsService._cv}',
              title,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentSound: true,
            ),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          // وجهة الضغطة: الجيب (تحتاج ربطًا في main — مُبلَّغ).
          payload: 'pocket_capsule',
        );
      } catch (err) {
        await _logError('pocket capsule id=${e.value.$1}', err);
      }
    }
    if (next.isEmpty) {
      await prefs.remove(RafiqNotificationsService._pocketCapsuleKey);
    } else {
      await prefs.setString(
        RafiqNotificationsService._pocketCapsuleKey,
        next.entries
            .map((e) => '${e.key}|${e.value.$1}|${e.value.$2}')
            .join('\n'),
      );
    }
  }

  /// جدولة/إلغاء تذكير النسخ الاحتياطي الشهري. الموعد يحسبه
  /// المتصل من آخر نسخة؛ هنا الجدولة فقط، وتحترم المفتاح
  /// الرئيسي للإشعارات كما باقي التذكيرات.
  Future<void> syncBackupReminder({
    required bool enabled,
    required String title,
    required String body,
    required DateTime nextAt,
  }) async {
    await init();
    if (!_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final masterOn = prefs.getBool('notif_master_enabled') ?? true;
    if (!enabled || !masterOn || !nextAt.isAfter(DateTime.now())) {
      await _plugin.cancel(
        RafiqNotificationsService.backupReminderNotificationId,
      );
      return;
    }
    await _configureLocalTimeZone();
    await _ensureChannel(
      id: 'thalab_backup_${RafiqNotificationsService._cv}',
      name: title,
      importance: Importance.defaultImportance,
    );
    final exact = await canScheduleExactAlarms();
    try {
      await _plugin.zonedSchedule(
        RafiqNotificationsService.backupReminderNotificationId,
        title,
        body,
        tz.TZDateTime.from(nextAt, tz.local),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'thalab_backup_${RafiqNotificationsService._cv}',
            title,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'backup',
      );
    } catch (err) {
      await _logError('backup reminder', err);
    }
  }

  /// إعادة جدولة ما مسحه cancelAll وليس من جدولات هذه الخدمة:
  /// كبسولات الجيب (من خريطتها المحفوظة، بلا فتح الجيب وبلا أي
  /// محتوى) وتنبيه انتهاء مرحلة التركيز الجارية (من حالة
  /// المؤقت المحفوظة). فشل أيٍّ منهما لا يكسر المزامنة.
  Future<void> _restoreForeignNotificationsAfterCancelAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // الكبسولات تحترم المفتاح الرئيسي كما في جدولتها الأصلية؛
      // عند إقفاله تبقى الخريطة محفوظة لتعود عند إعادة فتحه
      // (استدعاء المزامنة وهو مقفول كان سيمسح الخريطة نفسها).
      if (prefs.getBool('notif_master_enabled') ?? true) {
        final raw = prefs.getString(
          RafiqNotificationsService._pocketCapsuleKey,
        );
        if (raw != null && raw.isNotEmpty) {
          final stored = RafiqNotificationsService._decodePocketCapsuleMap(raw);
          if (stored.isNotEmpty) {
            await syncPocketCapsuleReminders(
              {
                for (final e in stored.entries)
                  e.key: DateTime.fromMillisecondsSinceEpoch(e.value.$2),
              },
              title: _l10n.vaultKindCapsule,
              body: _l10n.vaultCapsuleOpen,
              forceReschedule: true,
            );
          }
        }
      }
      await _restoreAdhanLaterReminder(prefs);
      // تذكير النسخ الشهري يعود بعد cancelAll إن كان مفعّلًا:
      // موعده من آخر نسخة محفوظة، ونصه من لغة التطبيق الحالية.
      if (prefs.getBool('backup_reminder_enabled') ?? false) {
        final lastMs = prefs.getInt('last_backup_at_ms');
        final last = lastMs == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(lastMs);
        final now = DateTime.now();
        var next = DateTime(
          (last ?? now).year,
          (last ?? now).month,
          (last ?? now).day,
          10,
        ).add(const Duration(days: 30));
        if (!next.isAfter(now)) {
          next = DateTime(
            now.year,
            now.month,
            now.day,
            10,
          ).add(const Duration(days: 30));
        }
        await syncBackupReminder(
          enabled: true,
          title: _l10n.backupReminderTitle,
          body: _l10n.backupReminderBody,
          nextAt: next,
        );
      }
    } catch (e) {
      await _logError('restore foreign notifications', e);
    }
  }
}
