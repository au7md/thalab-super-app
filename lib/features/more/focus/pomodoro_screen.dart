import 'dart:async';
import 'dart:convert';
import 'dart:typed_data' show Int64List;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/haptics.dart';
import '../../../core/screen_awake.dart';
import '../../../core/motion.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../l10n/app_localizations.dart';
import 'focus_dnd.dart';
import 'focus_stats.dart';
import '../more_corner_design.dart';
import '../../../core/design/thalab_design.dart';

/// متحكم المؤقت: singleton بيفضل شغّال حتى لو خرجت من الشاشة.
///
/// يعمل بموعد نهائي ثابت (deadline) لا بإنقاص عدّاد كل ثانية:
/// - الخلفية وتعليق النظام لا يُطيلان الجلسة (الفرق يُحسب من الموعد).
/// - الحالة محفوظة (`focus_timer_state_v1`، محلية للجهاز ومستثناة من
///   النسخة الاحتياطية): لو أُغلق التطبيق وانتهت جلسة عمل، تُحسب مرة
///   واحدة عند العودة بتاريخ انتهائها الفعلي، ثم استراحة متوقفة.
/// - اختيار مدة العمل/الاستراحة لا يبدّل المرحلة (كان يفعل: لمس مدة
///   استراحة أثناء التركيز كان ينقلك للاستراحة ويمسح تقدمك).
/// - بعد كل دورة جلسات (4 افتراضيًا، قابلة للتخصيص 2..6):
///   استراحة طويلة (15 دقيقة افتراضيًا، قابلة للتخصيص).
/// - تخصيص إضافي محفوظ داخل نفس حالة المؤقت (حقول إضافية،
///   الحالة القديمة تُقرأ بالافتراضيات): هدف جلسات الجولة،
///   بدء تلقائي للاستراحة/الجلسة التالية، صوت/اهتزاز الانتهاء،
///   إبقاء الشاشة مضيئة، وكتم إشعارات فعلي (DND أندرويد).
/// - إنهاء مبكر: تُحسب الدقائق الكاملة المنقضية فقط، والعادة تكتمل
///   عند نصف الجلسة على الأقل.
class FocusTimerController extends ChangeNotifier {
  FocusTimerController._();
  static final FocusTimerController instance = FocusTimerController._();

  static const String stateKey = 'focus_timer_state_v1';

  int workMin = 25;
  int breakMin = 5;

  /// طول الاستراحة الطويلة وعدد جلسات الدورة (تخصيص المستخدم).
  int longBreakMin = focusLongBreakMinutes;
  int sessionsPerCycle = focusSessionsPerCycle;

  /// هدف جلسات هذه الجولة (0 = بلا هدف).
  int sessionGoal = 0;

  bool autoStartBreak = false;
  bool autoStartWork = false;
  bool finishSound = true;
  bool finishVibration = true;
  bool keepAwake = false;

  /// كتم الإشعارات أثناء جلسة العمل (DND حقيقي، يحتاج إذن نظام).
  bool dndEnabled = false;

  /// DND مفعّل الآن بواسطتنا لهذه الجلسة (للعرض والإعادة).
  bool dndActiveNow = false;
  int? _dndPreviousFilter;

  /// مدة الاستراحة الحالية فعليًا (قد تكون الطويلة 15 لا المختارة).
  int breakPhaseMin = 5;
  bool isWork = true;
  bool isLongBreak = false;
  int secondsLeft = 25 * 60;
  bool running = false;
  String? subject;
  int sessionsThisRun = 0;

  Timer? _timer;
  int? _deadlineMs;
  Future<void>? _restoreFuture;

  /// حارس الإنهاء: نبضة المؤقت و«إنهاء الآن» وتبديل التشغيل قد
  /// تتزامن، وبدون هذا العلم تُحسب الجلسة مرتين.
  bool _finishing = false;

  /// سلسلة حفظ متسلسلة: الحفظات المتزامنة غير المرتبة كانت قد
  /// تُحيي حالة قديمة (إيقاف يُكتب بعد إنهاء فيعود المؤقت).
  Future<void> _persistChain = Future.value();

  // --- إشعار الانتهاء (خلفية/قفل شاشة) ---
  // معرّف خارج نطاقات خدمة إشعارات رفيق (صلاة 100+، أذكار 501+،
  // تقويم 700+، أدوية 2000+، مصروفات 2600+، أصلي 20000+).
  static const int notificationId = 3900;
  static const String notificationPayload = 'pomodoro';
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  /// نصوص الإشعار من الشاشة (المتحكم بلا سياق/لغة).
  String _notifTitle = '';
  String _notifWorkDoneBody = '';
  String _notifBreakDoneBody = '';
  String _notifChannelName = '';

  void setNotificationTexts({
    required String title,
    required String workDoneBody,
    required String breakDoneBody,
    required String channelName,
  }) {
    _notifTitle = title;
    _notifWorkDoneBody = workDoneBody;
    _notifBreakDoneBody = breakDoneBody;
    _notifChannelName = channelName;
  }

  /// جيل الجدولة: أي إلغاء/إعادة جدولة يُبطل جدولة سابقة ما زالت
  /// في الطريق (أذونات/قناة منصة) فلا يظهر إشعار لجلسة موقوفة.
  int _notifGeneration = 0;

  int get totalSeconds => (isWork ? workMin : breakPhaseMin) * 60;
  double get progress =>
      totalSeconds == 0 ? 0 : (1 - secondsLeft / totalSeconds).clamp(0.0, 1.0);
  bool get started => secondsLeft < totalSeconds;

  /// نقاط الدورة الممتلئة (0..4) للعرض.
  int get cycleFilled =>
      isLongBreak ? sessionsPerCycle : sessionsThisRun % sessionsPerCycle;

  /// ثوانٍ مرّت من المرحلة الحالية.
  int get elapsedSeconds => (totalSeconds - secondsLeft).clamp(0, totalSeconds);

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
    workMin = min;
    if (isWork) secondsLeft = min * 60;
    notifyListeners();
    _persist();
  }

  void setBreak(int min) {
    if (!isWork && phaseStarted) return;
    breakMin = min;
    if (!isWork && !isLongBreak) {
      breakPhaseMin = min;
      secondsLeft = min * 60;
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
  Future<void> ensureRestored() => _restoreFuture ??= _restore();

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(stateKey);
    if (raw == null || raw.isEmpty) return;
    Map<String, dynamic> state;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      state = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }
    workMin = ((state['workMin'] as num?)?.toInt() ?? 25).clamp(1, 480);
    breakMin = ((state['breakMin'] as num?)?.toInt() ?? 5).clamp(1, 120);
    breakPhaseMin =
        ((state['breakPhaseMin'] as num?)?.toInt() ?? breakMin).clamp(1, 120);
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
        await prefs.remove(stateKey);
        sessionsThisRun++;
        await ThalabHubService.instance.completeFocusSession(
          minutes: workMin,
          linkedSubjectName: subject,
          at: DateTime.fromMillisecondsSinceEpoch(deadlineMs),
        );
        _enterBreak();
      case FocusRestoreAction.completeBreak:
        await prefs.remove(stateKey);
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
    _persistChain = _persistChain.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(stateKey, snapshot);
    }).catchError((_) {});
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
    unawaited(
      _scheduleEndNotification(requestPermission: freshPhase),
    );
    unawaited(_applyDndIfNeeded());
  }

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
      final android = _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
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
      await _notifications.cancel(notificationId);
      await _notifications.zonedSchedule(
        notificationId,
        _notifTitle,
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
            vibrationPattern:
                finishVibration ? Int64List.fromList([0, 400, 200, 400]) : null,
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
        payload: notificationPayload,
      );
    } catch (_) {
      // فشل الجدولة لا يكسر المؤقت: الاهتزاز داخل التطبيق باقٍ،
      // والجلسة تُحسب عند العودة من الموعد النهائي المحفوظ.
    }
  }

  Future<void> _cancelEndNotification() async {
    _notifGeneration++;
    try {
      await _notifications.cancel(notificationId);
    } catch (_) {}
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
      final autoStart = !early &&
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

  static const int phaseDoneNotificationId = 3901;

  Future<void> _showPhaseDoneNotification({required bool workDone}) async {
    try {
      await _notifications.show(
        phaseDoneNotificationId,
        _notifTitle,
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
        payload: notificationPayload,
      );
    } catch (_) {}
  }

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

/// واحة التركيز بلغة «لوحة حية»: هيكل ركن موحد، وبطل مؤقت
/// مخصص بلون مرحلته (مريمية للتركيز وذهبي للاستراحة)، وكروت
/// مستقلة لهدف اليوم والمادة والمدد، وإحصاءات فعلية القائمة
/// كما هي بلا شكليات تقدم ولا سجل أسبوعي مخترع.
class PomodoroProScreen extends StatefulWidget {
  final String? initialSubject;

  /// بدء جلسة العمل فور الفتح (ويدجت واحة التركيز): لا يبدأ
  /// فوق جلسة جارية، ويحترم المدة المحفوظة.
  final bool autoStart;
  const PomodoroProScreen({
    super.key,
    this.initialSubject,
    this.autoStart = false,
  });

  @override
  State<PomodoroProScreen> createState() => _PomodoroProScreenState();
}

class _PomodoroProScreenState extends State<PomodoroProScreen>
    with WidgetsBindingObserver {
  final _c = FocusTimerController.instance;
  final _hub = ThalabHubService.instance;
  static const _workPresets = [15, 25, 45, 60];
  static const _breakPresets = [5, 10, 15];
  static const _longBreakPresets = [10, 15, 20, 30];
  static const _dailyGoalPresets = [30, 60, 90, 120, 180];

  bool _wired = false;
  FocusDndStatus _dndStatus = FocusDndStatus.unavailable;
  bool? _keepAwakeApplied;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hub.init();
    _c.addListener(_applyKeepAwake);
    _refreshDndStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.removeListener(_applyKeepAwake);
    // إبقاء الشاشة مرتبط بهذه الشاشة: يُطفأ عند مغادرتها دائمًا.
    ScreenAwake.apply(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // العودة من إعدادات إذن DND: حدّث الحالة الحقيقية، وإن
      // مُنح الإذن وجلسة عمل تعمل طبّق الكتم فورًا.
      _refreshDndStatus();
      if (_c.dndEnabled) _c.setDndEnabled(true);
      _applyKeepAwake();
    } else if (state == AppLifecycleState.paused) {
      _keepAwakeApplied = false;
      ScreenAwake.apply(false);
    }
  }

  void _applyKeepAwake() {
    // المتحكم يبلّغ كل ثانية؛ القناة تُنادى عند التغيّر فقط.
    final wanted = _c.keepAwake && _c.running;
    if (_keepAwakeApplied == wanted) return;
    _keepAwakeApplied = wanted;
    ScreenAwake.apply(wanted);
  }

  Future<void> _refreshDndStatus() async {
    final status = await FocusDnd.status();
    if (mounted) setState(() => _dndStatus = status);
  }

  Future<void> _customMinutesDialog({
    required String title,
    required int current,
    required int min,
    required int max,
    required void Function(int) onPick,
  }) async {
    final l10n = AppLocalizations.of(context);
    var value = current.clamp(min, max).toDouble();
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.focusMinutesShort('${value.round()}'),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Slider(
                value: value,
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: max - min,
                onChanged: (v) => setD(() => value = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, value.round()),
              child: Text(l10n.commonSave),
            ),
          ],
        ),
      ),
    );
    if (picked != null) onPick(picked);
  }

  Future<void> _setDailyGoal(int minutes) async {
    // نفس مفتاح هدف اليوم القائم (ينعكس على الملف والويدجت).
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('daily_focus_goal_min', minutes.clamp(15, 480));
    await _hub.refresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context);
    // نصوص إشعار الانتهاء بلغة الواجهة الحالية (انظر TODO في
    // المتحكم عن المفاتيح المخصصة المطلوبة).
    _c.setNotificationTexts(
      title: l10n.focusWorkDoneTitle,
      workDoneBody: l10n.focusWorkDoneBody,
      breakDoneBody: l10n.focusBreakDoneBody,
      channelName: l10n.focusNotifChannelName,
    );
    if (_wired) return;
    _wired = true;
    _c.ensureRestored().then((_) {
      if (!mounted) return;
      if (widget.initialSubject != null && !_c.running) {
        _c.setSubject(widget.initialSubject);
      }
      if (widget.autoStart && !_c.running) {
        _c.toggle();
      }
    });
  }

  String _mmss(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  String _weekday(AppLocalizations l10n, int weekday) => switch (weekday) {
        DateTime.monday => l10n.focusWeekdayMon,
        DateTime.tuesday => l10n.focusWeekdayTue,
        DateTime.wednesday => l10n.focusWeekdayWed,
        DateTime.thursday => l10n.focusWeekdayThu,
        DateTime.friday => l10n.focusWeekdayFri,
        DateTime.saturday => l10n.focusWeekdaySat,
        _ => l10n.focusWeekdaySun,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AnimatedBuilder(
      animation: Listenable.merge([_c, _hub]),
      builder: (context, _) {
        final active = _c.isWork ? MoreCornerColors.focus : ThalabPalette.gold;
        final subjects = <String>{
          for (final e in _hub.subjects)
            if (e['name'] is String && (e['name'] as String).isNotEmpty)
              e['name'] as String,
        }.toList();
        final phaseLabel = _c.isWork
            ? l10n.focusPhaseWork
            : (_c.isLongBreak
                ? l10n.focusPhaseLongBreak
                : l10n.focusPhaseBreak);

        return MoreCornerScaffold(
          title: l10n.focusTitle,
          children: [
            _timerHero(context, l10n, active, phaseLabel),
            moreCornerGap,
            _controls(context, l10n, active),
            const SizedBox(height: 12),
            _todayGoalCard(context, l10n),
            moreCornerGap,
            _subjectCard(context, l10n, subjects),
            moreCornerGap,
            _durationsCard(context, l10n),
            moreCornerGap,
            _customizeCard(context, l10n),
            moreCornerGap,
            _statsCard(context, l10n),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  size: 16,
                  color: ThalabPalette.muted(context),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    l10n.focusTimerNote,
                    style: TextStyle(
                      fontSize: ThalabType.captionLg,
                      color: ThalabPalette.muted(context),
                      height: ThalabType.captionLineHeight,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// بطل المؤقت: كارت مخصص بلون المرحلة وحلقة تقدم ووقت كبير
  /// ونقاط دورة الجلسات الأربع، بلا عناصر زائدة حوله.
  Widget _timerHero(
    BuildContext context,
    AppLocalizations l10n,
    Color active,
    String phaseLabel,
  ) {
    final readable = ThalabPalette.readable(context, active);
    final dark = ThalabPalette.isDark(context);
    return AnimatedContainer(
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      decoration: moreCornerCardDecoration(
        context,
        accent: active,
        emphasized: true,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Center(
        child: Semantics(
          container: true,
          label: l10n.focusTimerSemantics(
            phaseLabel,
            _mmss(_c.secondsLeft),
          ),
          child: ExcludeSemantics(
            child: SizedBox(
              width: 238,
              height: 238,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 226,
                    height: 226,
                    child: CircularProgressIndicator(
                      value: _c.progress,
                      strokeWidth: 12,
                      strokeCap: StrokeCap.round,
                      backgroundColor: ThalabPalette.border(context),
                      color: active,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: active.withValues(alpha: dark ? 0.26 : 0.16),
                          borderRadius:
                              BorderRadius.circular(ThalabRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _c.isWork
                                  ? Icons.center_focus_strong_rounded
                                  : Icons.self_improvement_rounded,
                              size: 15,
                              color: readable,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              phaseLabel,
                              style: TextStyle(
                                color: readable,
                                fontWeight: ThalabType.heavy,
                                fontSize: ThalabType.body,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _mmss(_c.secondsLeft),
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: ThalabType.heavy,
                          color: ThalabPalette.text(context),
                          height: 1.1,
                        ),
                      ),
                      if (_c.sessionsThisRun > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          l10n.focusSessionsThisRun(
                            '${_c.sessionsThisRun}',
                          ),
                          style: TextStyle(
                            fontSize: ThalabType.captionLg,
                            color: ThalabPalette.muted(context),
                            fontWeight: ThalabType.semibold,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < _c.sessionsPerCycle; i++)
                            Container(
                              width: 10,
                              height: 10,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 3.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < _c.cycleFilled
                                    ? active
                                    : ThalabPalette.border(context),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.focusElapsedOfTotal(
                          _mmss(_c.elapsedSeconds),
                          _mmss(_c.totalSeconds),
                        ),
                        style: TextStyle(
                          fontSize: ThalabType.captionLg,
                          color: ThalabPalette.muted(context),
                          fontWeight: ThalabType.semibold,
                        ),
                      ),
                      if (_c.endsAt != null && _c.running)
                        Text(
                          l10n.focusEndsAt(
                            '${_c.endsAt!.hour.toString().padLeft(2, '0')}:'
                            '${_c.endsAt!.minute.toString().padLeft(2, '0')}',
                          ),
                          style: TextStyle(
                            fontSize: ThalabType.captionLg,
                            color: ThalabPalette.muted(context),
                            fontWeight: ThalabType.semibold,
                          ),
                        ),
                      if (_c.sessionGoal > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          _c.sessionGoalReached
                              ? l10n.focusSessionGoalReached
                              : l10n.focusSessionGoalProgress(
                                  '${_c.sessionsThisRun}',
                                  '${_c.sessionGoal}',
                                ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: ThalabType.captionLg,
                            fontWeight: ThalabType.heavy,
                            color: readable,
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        l10n.focusCycleProgress(
                          '${_c.cycleFilled}',
                          '${_c.sessionsPerCycle}',
                        ),
                        style: TextStyle(
                          fontSize: ThalabType.captionLg,
                          color: ThalabPalette.muted(context),
                          fontWeight: ThalabType.semibold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(
    BuildContext context,
    AppLocalizations l10n,
    Color active,
  ) {
    final readable = ThalabPalette.readable(context, active);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: active,
                  foregroundColor: ThalabPalette.ink,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.lg),
                  ),
                  textStyle: const TextStyle(
                    fontWeight: ThalabType.heavy,
                    fontSize: 16,
                  ),
                ),
                onPressed: _c.toggle,
                icon: Icon(
                  _c.running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 24,
                ),
                label: Text(
                  _c.running
                      ? l10n.focusPause
                      : (_c.started ? l10n.focusResume : l10n.focusStart),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: readable,
                side: BorderSide(color: active.withValues(alpha: 0.55)),
                padding:
                    const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.lg),
                ),
                textStyle: const TextStyle(fontWeight: ThalabType.heavy),
              ),
              onPressed: _c.reset,
              icon: const Icon(Icons.refresh_rounded, size: 19),
              label: Text(l10n.focusReset),
            ),
          ],
        ),
        if (_c.started || _c.running) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ThalabPalette.readable(
                  context,
                  ThalabPalette.ember,
                ),
                backgroundColor: ThalabPalette.ember.withValues(
                  alpha: ThalabPalette.isDark(context) ? 0.14 : 0.07,
                ),
                side: BorderSide(
                  color: ThalabPalette.ember.withValues(alpha: 0.45),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.lg),
                ),
                textStyle: const TextStyle(fontWeight: ThalabType.heavy),
              ),
              onPressed: _c.finishEarly,
              icon: const Icon(Icons.skip_next_rounded, size: 19),
              label: Text(
                _c.isWork ? l10n.focusFinishEarly : l10n.focusSkipBreak,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _todayGoalCard(BuildContext context, AppLocalizations l10n) {
    final goal = _hub.dailyFocusGoalMinutes;
    final today = _hub.focusTodayMinutes;
    final accent = MoreCornerColors.focus;
    final readable = ThalabPalette.readable(context, accent);
    final dark = ThalabPalette.isDark(context);
    return _panel(
      context,
      accent: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MoreCornerIcon(
                icon: Icons.flag_rounded,
                accent: accent,
                size: 42,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  l10n.focusTodayGoal('$today', '$goal'),
                  style: TextStyle(
                    fontWeight: ThalabType.bold,
                    fontSize: ThalabType.bodyLg,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: dark ? 0.26 : 0.16),
                  borderRadius: BorderRadius.circular(ThalabRadius.pill),
                ),
                child: Text(
                  '${(_hub.focusTodayProgress * 100).round()}%',
                  style: TextStyle(
                    color: readable,
                    fontWeight: ThalabType.heavy,
                    fontSize: ThalabType.body,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(ThalabRadius.pill),
            child: LinearProgressIndicator(
              value: _hub.focusTodayProgress,
              minHeight: 9,
              backgroundColor: ThalabPalette.border(context),
              color: accent,
            ),
          ),
          if (goal > 0 && today >= goal) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: 17,
                  color: readable,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    l10n.focusGoalReached,
                    style: TextStyle(
                      color: readable,
                      fontWeight: ThalabType.heavy,
                      fontSize: ThalabType.body,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _subjectCard(
    BuildContext context,
    AppLocalizations l10n,
    List<String> subjects,
  ) {
    final accent = ThalabPalette.clay;
    return _panel(
      context,
      accent: accent,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
      child: Row(
        children: [
          MoreCornerIcon(
            icon: Icons.menu_book_rounded,
            accent: accent,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                isExpanded: true,
                value: subjects.contains(_c.subject) ? _c.subject : null,
                hint: Text(l10n.focusGeneral),
                icon: Icon(
                  Icons.expand_more_rounded,
                  color: ThalabPalette.readable(context, accent),
                ),
                style: TextStyle(
                  fontWeight: ThalabType.bold,
                  fontSize: ThalabType.bodyLg,
                  color: ThalabPalette.text(context),
                ),
                dropdownColor: ThalabPalette.card(context),
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(l10n.focusGeneral),
                  ),
                  ...subjects.map(
                    (n) => DropdownMenuItem<String?>(
                      value: n,
                      child: Text(l10n.focusStudySubject(n)),
                    ),
                  ),
                ],
                onChanged: (_c.isWork && _c.phaseStarted)
                    ? null
                    : (v) => _c.setSubject(v),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _durationsCard(BuildContext context, AppLocalizations l10n) {
    return _panel(
      context,
      accent: MoreCornerColors.focus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _durationLabel(
            context,
            icon: Icons.timer_rounded,
            accent: MoreCornerColors.focus,
            text: l10n.focusWorkSession,
          ),
          const SizedBox(height: 10),
          _presetRow(
            context,
            l10n,
            _workPresets,
            _c.workMin,
            true,
            MoreCornerColors.focus,
            (_c.isWork && _c.phaseStarted) ? null : _c.setWork,
            onCustom: (_c.isWork && _c.phaseStarted)
                ? null
                : () => _customMinutesDialog(
                      title: l10n.focusCustomWorkTitle,
                      current: _c.workMin,
                      min: 1,
                      max: 240,
                      onPick: _c.setWork,
                    ),
          ),
          const SizedBox(height: 18),
          _durationLabel(
            context,
            icon: Icons.self_improvement_rounded,
            accent: ThalabPalette.gold,
            text: l10n.focusBreak,
          ),
          const SizedBox(height: 10),
          _presetRow(
            context,
            l10n,
            _breakPresets,
            _c.breakMin,
            !_c.isLongBreak,
            ThalabPalette.gold,
            (!_c.isWork && _c.phaseStarted) ? null : _c.setBreak,
            onCustom: (!_c.isWork && _c.phaseStarted)
                ? null
                : () => _customMinutesDialog(
                      title: l10n.focusCustomBreakTitle,
                      current: _c.breakMin,
                      min: 1,
                      max: 90,
                      onPick: _c.setBreak,
                    ),
          ),
        ],
      ),
    );
  }

  Widget _durationLabel(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String text,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 19,
          color: ThalabPalette.readable(context, accent),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontWeight: ThalabType.bold,
              fontSize: ThalabType.bodyLg,
              color: ThalabPalette.text(context),
            ),
          ),
        ),
      ],
    );
  }

  /// خلايا مدد كاملة العرض: المختارة مظللة بلونها الخافت وحدها،
  /// والمقفلة أثناء مرحلتها باهتة بوضوح بدل اختفائها.
  Widget _presetRow(
    BuildContext context,
    AppLocalizations l10n,
    List<int> presets,
    int selected,
    bool highlight,
    Color color,
    void Function(int)? onPick, {
    VoidCallback? onCustom,
  }) {
    final dark = ThalabPalette.isDark(context);
    final isCustom = highlight && !presets.contains(selected);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Row(
      children: [
        for (var i = 0; i < presets.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              selected: highlight && selected == presets[i],
              label: l10n.focusMinutesShort('${presets[i]}'),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                  onTap: onPick == null
                      ? null
                      : () {
                          Haptics.selectionClick();
                          onPick(presets[i]);
                        },
                  child: AnimatedContainer(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: highlight && selected == presets[i]
                          ? color.withValues(alpha: dark ? 0.28 : 0.18)
                          : color.withValues(alpha: dark ? 0.10 : 0.06),
                      borderRadius: BorderRadius.circular(ThalabRadius.md),
                      border: Border.all(
                        color: highlight && selected == presets[i]
                            ? color.withValues(alpha: dark ? 0.65 : 0.55)
                            : ThalabPalette.border(context),
                      ),
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        l10n.focusMinutesShort('${presets[i]}'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: highlight && selected == presets[i]
                              ? ThalabType.heavy
                              : ThalabType.semibold,
                          fontSize: ThalabType.bodyLg,
                          color: onPick == null
                              ? ThalabPalette.muted(context)
                              : highlight && selected == presets[i]
                                  ? ThalabPalette.readable(context, color)
                                  : ThalabPalette.text(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (onCustom != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                button: true,
                selected: isCustom,
                label: isCustom
                    ? l10n.focusMinutesShort('$selected')
                    : l10n.focusCustomMinutes,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(ThalabRadius.md),
                    onTap: () {
                      Haptics.selectionClick();
                      onCustom();
                    },
                    child: AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: isCustom
                            ? color.withValues(alpha: dark ? 0.28 : 0.18)
                            : color.withValues(alpha: dark ? 0.10 : 0.06),
                        borderRadius: BorderRadius.circular(ThalabRadius.md),
                        border: Border.all(
                          color: isCustom
                              ? color.withValues(alpha: dark ? 0.65 : 0.55)
                              : ThalabPalette.border(context),
                        ),
                      ),
                      child: ExcludeSemantics(
                        child: Text(
                          isCustom
                              ? l10n.focusMinutesShort('$selected')
                              : l10n.focusCustomMinutes,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: isCustom
                                ? ThalabType.heavy
                                : ThalabType.semibold,
                            fontSize: ThalabType.bodyLg,
                            color: isCustom
                                ? ThalabPalette.readable(context, color)
                                : ThalabPalette.text(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  /// تخصيص الجلسة كاملًا داخل تصميم الأركان: استراحة طويلة،
  /// جلسات الدورة، هدف جلسات الجولة، هدف اليوم، بدء تلقائي،
  /// صوت واهتزاز الانتهاء، شاشة مضيئة، وكتم إشعارات حقيقي.
  Widget _customizeCard(BuildContext context, AppLocalizations l10n) {
    final dndGranted = _dndStatus.available && _dndStatus.granted;
    return _panel(
      context,
      accent: MoreCornerColors.focus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.tune_rounded,
                accent: MoreCornerColors.focus,
                size: 42,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  l10n.focusCustomizeTitle,
                  style: TextStyle(
                    fontWeight: ThalabType.heavy,
                    fontSize: ThalabType.title,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _durationLabel(
            context,
            icon: Icons.weekend_rounded,
            accent: ThalabPalette.gold,
            text: l10n.focusLongBreak,
          ),
          const SizedBox(height: 10),
          _presetRow(
            context,
            l10n,
            _longBreakPresets,
            _c.longBreakMin,
            true,
            ThalabPalette.gold,
            (!_c.isWork && _c.isLongBreak && _c.phaseStarted)
                ? null
                : _c.setLongBreak,
            onCustom: (!_c.isWork && _c.isLongBreak && _c.phaseStarted)
                ? null
                : () => _customMinutesDialog(
                      title: l10n.focusLongBreak,
                      current: _c.longBreakMin,
                      min: 1,
                      max: 120,
                      onPick: _c.setLongBreak,
                    ),
          ),
          const SizedBox(height: 18),
          _durationLabel(
            context,
            icon: Icons.repeat_rounded,
            accent: MoreCornerColors.focus,
            text: l10n.focusSessionsPerCycle,
          ),
          const SizedBox(height: 10),
          _numberRow(
            context,
            [2, 3, 4, 5, 6],
            _c.sessionsPerCycle,
            MoreCornerColors.focus,
            _c.setSessionsPerCycle,
          ),
          const SizedBox(height: 18),
          _durationLabel(
            context,
            icon: Icons.flag_rounded,
            accent: MoreCornerColors.focus,
            text: l10n.focusSessionGoal,
          ),
          const SizedBox(height: 10),
          _numberRow(
            context,
            [0, 2, 4, 6, 8],
            _c.sessionGoal,
            MoreCornerColors.focus,
            _c.setSessionGoal,
            zeroLabel: l10n.focusSessionGoalNone,
          ),
          const SizedBox(height: 18),
          _durationLabel(
            context,
            icon: Icons.today_rounded,
            accent: MoreCornerColors.focus,
            text: l10n.focusDailyGoalEdit,
          ),
          const SizedBox(height: 10),
          _presetRow(
            context,
            l10n,
            _dailyGoalPresets,
            _hub.dailyFocusGoalMinutes,
            true,
            MoreCornerColors.focus,
            _setDailyGoal,
            onCustom: () => _customMinutesDialog(
              title: l10n.focusDailyGoalEdit,
              current: _hub.dailyFocusGoalMinutes,
              min: 15,
              max: 480,
              onPick: _setDailyGoal,
            ),
          ),
          const SizedBox(height: 10),
          _toggleRow(
            context,
            l10n.focusAutoStartBreak,
            _c.autoStartBreak,
            _c.setAutoStartBreak,
          ),
          _toggleRow(
            context,
            l10n.focusAutoStartWork,
            _c.autoStartWork,
            _c.setAutoStartWork,
          ),
          _toggleRow(
            context,
            l10n.focusFinishSound,
            _c.finishSound,
            _c.setFinishSound,
          ),
          _toggleRow(
            context,
            l10n.focusFinishVibration,
            _c.finishVibration,
            _c.setFinishVibration,
          ),
          _toggleRow(context, l10n.focusKeepAwake, _c.keepAwake, (v) {
            _c.setKeepAwake(v);
            _applyKeepAwake();
          }),
          _toggleRow(
            context,
            l10n.focusDndTitle,
            _c.dndEnabled,
            (v) async {
              await _c.setDndEnabled(v);
              await _refreshDndStatus();
            },
            subtitle: !_dndStatus.available
                ? l10n.focusDndUnavailable
                : _c.dndActiveNow
                    ? l10n.focusDndActiveNow
                    : l10n.focusDndNote,
          ),
          if (_dndStatus.available && !dndGranted)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () async {
                  await FocusDnd.openPolicySettings();
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: Text(
                  '${l10n.focusDndNeedsAccess} — '
                  '${l10n.focusDndOpenSettings}',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _toggleRow(
    BuildContext context,
    String title,
    bool value,
    void Function(bool) onChanged, {
    String? subtitle,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      activeThumbColor: MoreCornerColors.focus,
      title: Text(
        title,
        style: TextStyle(
          fontSize: ThalabType.bodyLg,
          fontWeight: ThalabType.semibold,
          color: ThalabPalette.text(context),
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: TextStyle(
                fontSize: ThalabType.bodySm,
                color: ThalabPalette.muted(context),
              ),
            ),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _numberRow(
    BuildContext context,
    List<int> values,
    int selected,
    Color color,
    void Function(int) onPick, {
    String? zeroLabel,
  }) {
    final dark = ThalabPalette.isDark(context);
    return Row(
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              selected: selected == values[i],
              label: values[i] == 0 && zeroLabel != null
                  ? zeroLabel
                  : '${values[i]}',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                  onTap: () {
                    Haptics.selectionClick();
                    onPick(values[i]);
                  },
                  child: AnimatedContainer(
                    duration: MediaQuery.of(context).disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: selected == values[i]
                          ? color.withValues(alpha: dark ? 0.28 : 0.18)
                          : color.withValues(alpha: dark ? 0.10 : 0.06),
                      borderRadius: BorderRadius.circular(ThalabRadius.md),
                      border: Border.all(
                        color: selected == values[i]
                            ? color.withValues(alpha: dark ? 0.65 : 0.55)
                            : ThalabPalette.border(context),
                      ),
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        values[i] == 0 && zeroLabel != null
                            ? zeroLabel
                            : '${values[i]}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: selected == values[i]
                              ? ThalabType.heavy
                              : ThalabType.semibold,
                          fontSize: ThalabType.bodyLg,
                          color: selected == values[i]
                              ? ThalabPalette.readable(context, color)
                              : ThalabPalette.text(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _statsCard(BuildContext context, AppLocalizations l10n) {
    final days = _hub.focusLast7Days();
    final hasHistory = _hub.focusHistory.isNotEmpty;
    final maxMinutes = days.fold<int>(
      _hub.dailyFocusGoalMinutes,
      (m, e) => e.value.minutes > m ? e.value.minutes : m,
    );
    return _panel(
      context,
      accent: MoreCornerColors.focus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.insights_rounded,
                accent: MoreCornerColors.focus,
                size: 42,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  l10n.focusStatsTitle,
                  style: TextStyle(
                    fontWeight: ThalabType.heavy,
                    fontSize: ThalabType.title,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statTile(
                context,
                icon: Icons.event_available_rounded,
                accent: MoreCornerColors.focus,
                label: l10n.focusStatTodaySessions,
                value: '${_hub.focusSessionsToday}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.calendar_view_week_rounded,
                accent: ThalabPalette.gold,
                label: l10n.focusStatWeek,
                value: '${_hub.focusWeekMinutes}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.local_fire_department_rounded,
                accent: ThalabPalette.ember,
                label: l10n.focusStatStreak,
                value: '${_hub.focusStreakDays}',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statTile(
                context,
                icon: Icons.functions_rounded,
                accent: ThalabPalette.clay,
                label: l10n.focusStatTotal,
                value: '${_hub.pomodoroCount} / ${_hub.totalFocusMinutes}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.emoji_events_rounded,
                accent: ThalabPalette.gold,
                label: l10n.focusStatBestDay,
                value: '${_hub.focusBestDayMinutesValue}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.timeline_rounded,
                accent: ThalabPalette.peach,
                label: l10n.focusStatLongestStreak,
                value: '${_hub.focusLongestStreakDays}',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statTile(
                context,
                icon: Icons.calendar_month_rounded,
                accent: MoreCornerColors.focus,
                label: l10n.focusStatMonth,
                value:
                    '${focusMinutesLastDays(_hub.focusHistory, DateTime.now(), 30)}',
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.timer_outlined,
                accent: ThalabPalette.gold,
                label: l10n.focusStatAvgSession,
                value: focusAverageSessionMinutes(
                          _hub.totalFocusMinutes,
                          _hub.pomodoroCount,
                        ) ==
                        null
                    ? '—'
                    : focusAverageSessionMinutes(
                        _hub.totalFocusMinutes,
                        _hub.pomodoroCount,
                      )!
                        .toStringAsFixed(0),
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                icon: Icons.insights_rounded,
                accent: ThalabPalette.clay,
                label: l10n.focusStatAvgActiveDay,
                value: focusAveragePerActiveDayLastDays(
                          _hub.focusHistory,
                          DateTime.now(),
                          30,
                        ) ==
                        null
                    ? '—'
                    : focusAveragePerActiveDayLastDays(
                        _hub.focusHistory,
                        DateTime.now(),
                        30,
                      )!
                        .toStringAsFixed(0),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statTile(
                context,
                icon: Icons.emoji_events_outlined,
                accent: ThalabPalette.ember,
                label: l10n.focusStatGoalDays,
                value:
                    '${focusGoalHitDaysLastDays(_hub.focusHistory, DateTime.now(), 7, _hub.dailyFocusGoalMinutes)}',
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    () {
                      final delta = focusWeekDeltaMinutes(
                          _hub.focusHistory, DateTime.now());
                      if (delta > 0) {
                        return l10n.focusStatWeekDeltaUp('$delta');
                      }
                      if (delta < 0) {
                        return l10n.focusStatWeekDeltaDown('${-delta}');
                      }
                      return l10n.focusStatWeekDeltaSame;
                    }(),
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.muted(context),
                      height: ThalabType.captionLineHeight,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            l10n.focusLast7Days,
            style: TextStyle(
              fontWeight: ThalabType.bold,
              fontSize: ThalabType.bodyLg,
              color: ThalabPalette.text(context),
            ),
          ),
          const SizedBox(height: 12),
          if (!hasHistory)
            Text(
              l10n.focusNoHistory,
              style: TextStyle(
                fontSize: ThalabType.body,
                color: ThalabPalette.muted(context),
                height: ThalabType.captionLineHeight,
              ),
            )
          else ...[
            SizedBox(
              height: 100,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < days.length; i++)
                    Expanded(
                      child: Semantics(
                        label: l10n.focusDayBarSemantics(
                          _weekday(l10n, days[i].key.weekday),
                          '${days[i].value.minutes}',
                        ),
                        child: ExcludeSemantics(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (days[i].value.minutes > 0)
                                Text(
                                  '${days[i].value.minutes}',
                                  style: TextStyle(
                                    fontSize: ThalabType.caption,
                                    fontWeight: ThalabType.heavy,
                                    color: i == days.length - 1
                                        ? ThalabPalette.readable(
                                            context,
                                            ThalabPalette.gold,
                                          )
                                        : ThalabPalette.muted(context),
                                  ),
                                ),
                              const SizedBox(height: 4),
                              AnimatedContainer(
                                duration: ThalabMotion.effective(
                                  context,
                                  ThalabMotion.entrance,
                                ),
                                curve: ThalabMotion.enter,
                                width: 20,
                                height: maxMinutes <= 0
                                    ? 4
                                    : 4 +
                                        54 *
                                            (days[i].value.minutes /
                                                maxMinutes),
                                decoration: BoxDecoration(
                                  color: i == days.length - 1
                                      ? ThalabPalette.gold
                                      : MoreCornerColors.focus
                                          .withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _weekday(l10n, days[i].key.weekday),
                                  style: TextStyle(
                                    fontSize: ThalabType.caption,
                                    fontWeight: i == days.length - 1
                                        ? ThalabType.heavy
                                        : ThalabType.medium,
                                    color: ThalabPalette.muted(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.focusHistoryNote,
              style: TextStyle(
                fontSize: ThalabType.captionLg,
                color: ThalabPalette.muted(context),
                height: ThalabType.captionLineHeight,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// بلاطة إحصاء صغيرة مخصصة اللون داخل كارت الإحصاء.
  Widget _statTile(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String label,
    required String value,
  }) {
    final dark = ThalabPalette.isDark(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: dark ? 0.16 : 0.09),
          borderRadius: BorderRadius.circular(ThalabRadius.md),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 17,
              color: ThalabPalette.readable(context, accent),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: ThalabType.heavy,
                color: ThalabPalette.text(context),
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: ThalabType.captionLg,
                color: ThalabPalette.muted(context),
                fontWeight: ThalabType.medium,
                height: ThalabType.captionLineHeight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panel(
    BuildContext context, {
    required Color accent,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  }) {
    return Container(
      decoration: moreCornerCardDecoration(context, accent: accent),
      padding: padding,
      child: child,
    );
  }
}
