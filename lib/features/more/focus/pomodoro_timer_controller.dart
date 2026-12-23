part of 'pomodoro_screen.dart';

// جزء من نفس مكتبة pomodoro_screen.dart، فالدوال دي أعضاء في
// FocusTimerController، والنداءات على `setState`/`notifyListeners` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// منطق مؤقت التركيز: التفضيلات، الاسترجاع، الحفظ، النبضة، الإشعارات،
/// وإتمام المراحل. اتقصّ من pomodoro_screen.dart زي ما هو، بلا أي تغيير.

extension _PomodoroController on FocusTimerController {
  int get totalSeconds => (isWork ? workMin : breakPhaseMin) * 60;

  double get progress =>
      totalSeconds == 0 ? 0 : (1 - secondsLeft / totalSeconds).clamp(0.0, 1.0);

  bool get started => secondsLeft < totalSeconds;

  /// نقاط الدورة الممتلئة (0..4) للعرض.

  /// نقاط الدورة الممتلئة (0..4) للعرض.
  int get cycleFilled =>
      isLongBreak ? sessionsPerCycle : sessionsThisRun % sessionsPerCycle;

  /// ثوانٍ مرّت من المرحلة الحالية.

  /// ثوانٍ مرّت من المرحلة الحالية.
  int get elapsedSeconds => (totalSeconds - secondsLeft).clamp(0, totalSeconds);

  /// موعد انتهاء المرحلة إن بدأت (فعليًا أو تقديريًا من الآن).

  /// موعد انتهاء المرحلة إن بدأت (فعليًا أو تقديريًا من الآن).
  DateTime? get endsAt {
    if (_deadlineMs != null) {
      return DateTime.fromMillisecondsSinceEpoch(_deadlineMs!);
    }
    if (started) {
      return DateTime.now().add(Duration(seconds: secondsLeft));
    }
    return null;
  }

  bool get sessionGoalReached =>
      sessionGoal > 0 && sessionsThisRun >= sessionGoal;

  /// بدأت المرحلة الحالية فعلًا (تعمل أو موقوفة في منتصفها).

  /// بدأت المرحلة الحالية فعلًا (تعمل أو موقوفة في منتصفها).
  bool get phaseStarted => running || started;

  void setSubject(String? s) {
    // تغيير المادة في منتصف جلسة موقوفة كان ينقل رصيدها بصمت
    // لمادة أخرى؛ أثناء الاستراحة تغيير مادة الجلسة القادمة آمن.
    if (isWork && phaseStarted) return;
    subject = s;
    notifyListeners();
    _persist();
  }

  void setWork(int min) {
    // تغيير المدة في منتصف جلسة موقوفة كان يصفّر التقدم بصمت.
    if (isWork && phaseStarted) return;
    workMin = min.clamp(1, 240);
    if (isWork) secondsLeft = workMin * 60;
    notifyListeners();
    _persist();
  }

  void setBreak(int min) {
    if (!isWork && phaseStarted) return;
    breakMin = min.clamp(1, 90);
    if (!isWork && !isLongBreak) {
      breakPhaseMin = breakMin;
      secondsLeft = breakMin * 60;
    }
    notifyListeners();
    _persist();
  }

  void setLongBreak(int min) {
    if (!isWork && isLongBreak && phaseStarted) return;
    longBreakMin = min.clamp(1, 240);
    if (!isWork && isLongBreak) {
      breakPhaseMin = longBreakMin;
      secondsLeft = longBreakMin * 60;
    }
    notifyListeners();
    _persist();
  }

  void setSessionsPerCycle(int count) {
    sessionsPerCycle = count.clamp(2, 6);
    notifyListeners();
    _persist();
  }

  void setSessionGoal(int goal) {
    sessionGoal = goal.clamp(0, 24);
    notifyListeners();
    _persist();
  }

  void setAutoStartBreak(bool v) {
    autoStartBreak = v;
    notifyListeners();
    _persist();
  }

  void setAutoStartWork(bool v) {
    autoStartWork = v;
    notifyListeners();
    _persist();
  }

  void setFinishSound(bool v) {
    finishSound = v;
    notifyListeners();
    _persist();
    // إشعار مرحلة جارية يُعاد جدولته بالصوت الجديد.
    if (running) unawaited(_scheduleEndNotification());
  }

  void setFinishVibration(bool v) {
    finishVibration = v;
    notifyListeners();
    _persist();
    if (running) unawaited(_scheduleEndNotification());
  }

  void setKeepAwake(bool v) {
    keepAwake = v;
    notifyListeners();
    _persist();
  }

  Future<void> setDndEnabled(bool v) async {
    dndEnabled = v;
    notifyListeners();
    _persist();
    if (v) {
      await _applyDndIfNeeded();
    } else {
      await _restoreDnd();
    }
    notifyListeners();
  }

  /// تفعيل DND الحقيقي إن: مفعّل في الإعدادات، جلسة عمل تعمل،
  /// الإذن ممنوح، والحالة الحالية «الكل» أو «أولوية» أصلًا.
  /// إن كان المستخدم نفسه على «لا شيء/منبّهات» لا نلمس وضعه.

  /// تفعيل DND الحقيقي إن: مفعّل في الإعدادات، جلسة عمل تعمل،
  /// الإذن ممنوح، والحالة الحالية «الكل» أو «أولوية» أصلًا.
  /// إن كان المستخدم نفسه على «لا شيء/منبّهات» لا نلمس وضعه.
  Future<void> _applyDndIfNeeded() async {
    if (!dndEnabled || !isWork || !running || dndActiveNow) return;
    final status = await FocusDnd.status();
    if (!status.available || !status.granted) return;
    if (status.filter != FocusDnd.filterAll &&
        status.filter != FocusDnd.filterPriority) {
      return;
    }
    _dndPreviousFilter = status.filter;
    if (status.filter == FocusDnd.filterPriority) {
      dndActiveNow = true;
      notifyListeners();
      _persist();
      return;
    }
    final actual = await FocusDnd.setFilter(FocusDnd.filterPriority);
    if (actual == FocusDnd.filterPriority) {
      dndActiveNow = true;
    } else {
      _dndPreviousFilter = null;
    }
    notifyListeners();
    _persist();
  }

  /// إعادة فلتر المقاطعة كما كان قبل جلستنا (إن كنا فعّلناه).

  /// إعادة فلتر المقاطعة كما كان قبل جلستنا (إن كنا فعّلناه).
  Future<void> _restoreDnd() async {
    if (!dndActiveNow) return;
    final previous = _dndPreviousFilter ?? FocusDnd.filterAll;
    dndActiveNow = false;
    _dndPreviousFilter = null;
    notifyListeners();
    _persist();
    await FocusDnd.setFilter(previous);
  }

  /// استعادة حالة محفوظة بعد إغلاق التطبيق (مرة واحدة).

  /// استعادة حالة محفوظة بعد إغلاق التطبيق (مرة واحدة).
  Future<void> ensureRestored() => _restoreFuture ??= _restore();

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(FocusTimerController.stateKey);
    if (raw == null || raw.isEmpty) return;
    Map<String, dynamic> state;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      state = Map<String, dynamic>.from(decoded);
    } catch (e) {
      CorruptJsonQuarantine.preserve(
        where: 'focus:pomodoro-state-decode',
        raw: raw,
      );
      ErrorLog.instance.record(
        'focus: pomodoro state JSON unreadable',
        StackTrace.current,
        kind: 'focus',
        where: 'focus:pomodoro-state-decode',
        errorType: '${e.runtimeType}',
      );
      return;
    }
    workMin = ((state['workMin'] as num?)?.toInt() ?? 25).clamp(1, 480);
    breakMin = ((state['breakMin'] as num?)?.toInt() ?? 5).clamp(1, 120);
    breakPhaseMin = ((state['breakPhaseMin'] as num?)?.toInt() ?? breakMin)
        .clamp(1, 120);
    isWork = state['isWork'] != false;
    isLongBreak = state['isLongBreak'] == true;
    subject = state['subject'] as String?;
    sessionsThisRun = ((state['sessionsThisRun'] as num?)?.toInt() ?? 0).clamp(
      0,
      100000,
    );
    // حقول تخصيص إضافية: غيابها (حالة قديمة) = الافتراضيات.
    longBreakMin =
        ((state['longBreakMin'] as num?)?.toInt() ?? focusLongBreakMinutes)
            .clamp(1, 240);
    sessionsPerCycle =
        ((state['sessionsPerCycle'] as num?)?.toInt() ?? focusSessionsPerCycle)
            .clamp(2, 6);
    sessionGoal = ((state['sessionGoal'] as num?)?.toInt() ?? 0).clamp(0, 24);
    autoStartBreak = state['autoStartBreak'] == true;
    autoStartWork = state['autoStartWork'] == true;
    finishSound = state['finishSound'] != false;
    finishVibration = state['finishVibration'] != false;
    keepAwake = state['keepAwake'] == true;
    dndEnabled = state['dndEnabled'] == true;
    dndActiveNow = state['dndActiveNow'] == true;
    _dndPreviousFilter = (state['dndPreviousFilter'] as num?)?.toInt();
    final wasRunning = state['running'] == true;
    final deadlineMs = (state['deadlineMs'] as num?)?.toInt() ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final restoreAction = focusRestoreAction(
      hasState: true,
      running: wasRunning,
      isWork: isWork,
      deadlineMs: deadlineMs,
      nowMs: nowMs,
    );
    // DND تركناه مفعّلًا ثم قُتل التطبيق: يُعاد كما كان إلا إن
    // كانت جلسة عمل ما زالت تعمل وتُستأنف فعلًا.
    if (dndActiveNow && restoreAction != FocusRestoreAction.resumeRunning) {
      unawaited(_restoreDnd());
    }
    switch (restoreAction) {
      case FocusRestoreAction.none:
        return;
      case FocusRestoreAction.resumePaused:
        secondsLeft = ((state['secondsLeft'] as num?)?.toInt() ?? totalSeconds)
            .clamp(0, totalSeconds);
        running = false;
      case FocusRestoreAction.resumeRunning:
        _deadlineMs = deadlineMs;
        secondsLeft = focusRemainingSeconds(deadlineMs, nowMs);
        running = true;
        _startTicker();
        // إعادة جدولة: الإشعار الأصلي قد يكون أُلغي بمزامنة
        // إشعارات رفيق (cancelAll) أو بقتل العملية.
        unawaited(_scheduleEndNotification());
      case FocusRestoreAction.completeWork:
        // امسح الحالة قبل الحساب: لا تُحسب الجلسة مرتين أبدًا.
        await prefs.remove(FocusTimerController.stateKey);
        sessionsThisRun++;
        await ThalabHubService.instance.completeFocusSession(
          minutes: workMin,
          linkedSubjectName: subject,
          at: DateTime.fromMillisecondsSinceEpoch(deadlineMs),
        );
        _enterBreak();
      case FocusRestoreAction.completeBreak:
        await prefs.remove(FocusTimerController.stateKey);
        _enterWork();
    }
    notifyListeners();
    _persist();
  }

  Future<void> _persist() {
    // لقطة الحالة الآن، والكتابة بالترتيب عبر السلسلة.
    final snapshot = jsonEncode({
      'workMin': workMin,
      'breakMin': breakMin,
      'breakPhaseMin': breakPhaseMin,
      'isWork': isWork,
      'isLongBreak': isLongBreak,
      'secondsLeft': secondsLeft,
      'running': running,
      'deadlineMs': _deadlineMs,
      'subject': subject,
      'sessionsThisRun': sessionsThisRun,
      'longBreakMin': longBreakMin,
      'sessionsPerCycle': sessionsPerCycle,
      'sessionGoal': sessionGoal,
      'autoStartBreak': autoStartBreak,
      'autoStartWork': autoStartWork,
      'finishSound': finishSound,
      'finishVibration': finishVibration,
      'keepAwake': keepAwake,
      'dndEnabled': dndEnabled,
      'dndActiveNow': dndActiveNow,
      'dndPreviousFilter': _dndPreviousFilter,
    });
    _persistChain = _persistChain
        .then((_) async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(FocusTimerController.stateKey, snapshot);
        })
        .catchError((Object e) {
          ErrorLog.recordSwallowed(e, where: 'focus:pomodoro-persist');
        });
    return _persistChain;
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  Future<void> toggle() async {
    await ensureRestored();
    if (_finishing) return;
    Haptics.lightImpact();
    if (running) {
      if (_deadlineMs != null) {
        secondsLeft = focusRemainingSeconds(
          _deadlineMs!,
          DateTime.now().millisecondsSinceEpoch,
        );
      }
      if (secondsLeft <= 0) {
        // إيقاف عند لحظة الانتهاء نفسها: إنهاء طبيعي محسوب،
        // لا إيقاف بصفر يصفّر الجلسة عند الاستئناف.
        await _finishPhase(early: false);
        return;
      }
      _timer?.cancel();
      running = false;
      _deadlineMs = null;
      notifyListeners();
      _persist();
      unawaited(_cancelEndNotification());
      unawaited(_restoreDnd());
      return;
    }
    final freshPhase = !started;
    if (secondsLeft <= 0) secondsLeft = totalSeconds;
    _deadlineMs = DateTime.now().millisecondsSinceEpoch + secondsLeft * 1000;
    running = true;
    notifyListeners();
    _persist();
    _startTicker();
    unawaited(_scheduleEndNotification(requestPermission: freshPhase));
    unawaited(_applyDndIfNeeded());
  }

  /// جدولة إشعار انتهاء المرحلة عند الموعد النهائي نفسه، فيصل
  /// واهتزازه حتى والتطبيق في الخلفية أو مقتول. لا نعيد تهيئة
  /// الإضافة هنا: خدمة إشعارات رفيق تهيئها عند الإقلاع ومعالج
  /// ضغطتها هو صاحب الحمولة ('pomodoro').

  /// جدولة إشعار انتهاء المرحلة عند الموعد النهائي نفسه، فيصل
  /// واهتزازه حتى والتطبيق في الخلفية أو مقتول. لا نعيد تهيئة
  /// الإضافة هنا: خدمة إشعارات رفيق تهيئها عند الإقلاع ومعالج
  /// ضغطتها هو صاحب الحمولة ('pomodoro').
  Future<void> _scheduleEndNotification({
    bool requestPermission = false,
  }) async {
    final deadline = _deadlineMs;
    if (!running || deadline == null) return;
    final generation = ++_notifGeneration;
    final work = isWork;
    try {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (requestPermission) {
        await android?.requestNotificationsPermission();
      }
      if (generation != _notifGeneration ||
          !running ||
          _deadlineMs != deadline) {
        return;
      }
      final exact = await android?.canScheduleExactNotifications() ?? false;
      if (generation != _notifGeneration ||
          !running ||
          _deadlineMs != deadline) {
        return;
      }
      // إشعار مرحلة سابقة معروض بنفس المعرّف لم يعد له معنى.
      await _notifications.cancel(FocusTimerController.notificationId);
      await _notifications.zonedSchedule(
        FocusTimerController.notificationId,
        work ? _notifTitle : _notifBreakTitle,
        work ? _notifWorkDoneBody : _notifBreakDoneBody,
        // لحظة مطلقة: UTC يكفي ولا يعتمد على تهيئة المنطقة المحلية.
        tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, deadline),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'focus_timer',
            _notifChannelName.isEmpty ? _notifTitle : _notifChannelName,
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.reminder,
            enableVibration: finishVibration,
            vibrationPattern: finishVibration
                ? Int64List.fromList([0, 400, 200, 400])
                : null,
            playSound: finishSound,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: finishSound,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: FocusTimerController.notificationPayload,
      );
    } catch (e) {
      ErrorLog.instance.record(
        'pomodoro: schedule end notification failed',
        StackTrace.current,
        kind: 'notify',
        where: 'notify:pomodoro-schedule',
        errorType: '${e.runtimeType}',
      );
      // فشل الجدولة لا يكسر المؤقت: الاهتزاز داخل التطبيق باقٍ،
      // والجلسة تُحسب عند العودة من الموعد النهائي المحفوظ.
    }
  }

  Future<void> _cancelEndNotification() async {
    _notifGeneration++;
    try {
      await _notifications.cancel(FocusTimerController.notificationId);
    } catch (e) {
      ErrorLog.instance.record(
        'focus: pomodoro notification cancel failed',
        StackTrace.current,
        kind: 'focus',
        where: 'focus:pomodoro-cancel-notification',
        errorType: '${e.runtimeType}',
      );
    }
  }

  void _tick() {
    final deadline = _deadlineMs;
    if (deadline == null) return;
    final remaining = focusRemainingSeconds(
      deadline,
      DateTime.now().millisecondsSinceEpoch,
    );
    if (remaining > 0) {
      if (remaining != secondsLeft) {
        secondsLeft = remaining;
        notifyListeners();
      }
      return;
    }
    secondsLeft = 0;
    _finishPhase(early: false);
  }

  void _enterBreak() {
    isWork = false;
    breakPhaseMin = focusBreakMinutes(
      sessionsThisRun: sessionsThisRun,
      breakMin: breakMin,
      longBreakMin: longBreakMin,
      sessionsPerCycle: sessionsPerCycle,
    );
    isLongBreak = focusIsLongBreakAfter(sessionsThisRun, sessionsPerCycle);
    secondsLeft = breakPhaseMin * 60;
    running = false;
    _deadlineMs = null;
  }

  void _enterWork() {
    isWork = true;
    isLongBreak = false;
    secondsLeft = workMin * 60;
    running = false;
    _deadlineMs = null;
  }

  Future<void> _finishPhase({required bool early}) async {
    if (_finishing) return;
    _finishing = true;
    try {
      _timer?.cancel();
      running = false;
      _deadlineMs = null;
      // الإنهاء الطبيعي يترك الإشعار المجدول يصل/يبقى معروضًا
      // (إلغاؤه هنا كان يمسحه قبل أن يراه المستخدم في الخلفية)؛
      // الإنهاء المبكر وحده يلغيه.
      if (early) unawaited(_cancelEndNotification());
      if (finishVibration) Haptics.heavyImpact();
      final wasWork = isWork;
      if (isWork) {
        final elapsedMin = early
            ? focusElapsedWholeMinutes(totalSeconds, secondsLeft)
            : workMin;
        if (elapsedMin > 0) {
          sessionsThisRun++;
          await ThalabHubService.instance.completeFocusSession(
            minutes: elapsedMin,
            linkedSubjectName: subject,
          );
        }
        _enterBreak();
      } else {
        _enterWork();
      }
      // DND للعمل فقط: يُعاد عند أي انتقال للاستراحة/إنهاء.
      await _restoreDnd();
      // بدء تلقائي اختياري عند الانتهاء الطبيعي فقط (لا المبكر):
      // تنبيه انتهاء المرحلة يظهر فورًا بمعرّف مستقل حتى لا
      // تمسحه جدولة المرحلة التالية بنفس المعرّف.
      final autoStart =
          !early &&
          ((wasWork && autoStartBreak) || (!wasWork && autoStartWork));
      if (autoStart) {
        unawaited(_showPhaseDoneNotification(workDone: wasWork));
        _deadlineMs =
            DateTime.now().millisecondsSinceEpoch + secondsLeft * 1000;
        running = true;
        _startTicker();
        unawaited(_scheduleEndNotification());
        unawaited(_applyDndIfNeeded());
      }
      notifyListeners();
      await _persist();
    } finally {
      _finishing = false;
    }
  }

  Future<void> _showPhaseDoneNotification({required bool workDone}) async {
    try {
      await _notifications.show(
        FocusTimerController.phaseDoneNotificationId,
        workDone ? _notifTitle : _notifBreakTitle,
        workDone ? _notifWorkDoneBody : _notifBreakDoneBody,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'focus_timer',
            _notifChannelName.isEmpty ? _notifTitle : _notifChannelName,
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.reminder,
            enableVibration: finishVibration,
            playSound: finishSound,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: finishSound,
          ),
        ),
        payload: FocusTimerController.notificationPayload,
      );
    } catch (e) {
      ErrorLog.instance.record(
        'pomodoro: show phase done notification failed',
        StackTrace.current,
        kind: 'notify',
        where: 'notify:pomodoro-show',
        errorType: '${e.runtimeType}',
      );
    }
  }

  /// إنهاء الجلسة الآن (أو تخطي الاستراحة).

  /// إنهاء الجلسة الآن (أو تخطي الاستراحة).
  Future<void> finishEarly() async {
    await ensureRestored();
    if (_finishing || (!started && !running)) return;
    if (running && _deadlineMs != null) {
      secondsLeft = focusRemainingSeconds(
        _deadlineMs!,
        DateTime.now().millisecondsSinceEpoch,
      );
    }
    await _finishPhase(early: true);
  }

  Future<void> reset() async {
    await ensureRestored();
    if (_finishing) return;
    _timer?.cancel();
    running = false;
    _deadlineMs = null;
    secondsLeft = totalSeconds;
    notifyListeners();
    _persist();
    unawaited(_cancelEndNotification());
    unawaited(_restoreDnd());
  }
}
