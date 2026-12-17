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
import '../../../core/motion.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import 'focus_stats.dart';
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
/// - بعد كل 4 جلسات: استراحة طويلة 15 دقيقة.
/// - إنهاء مبكر: تُحسب الدقائق الكاملة المنقضية فقط، والعادة تكتمل
///   عند نصف الجلسة على الأقل.
class FocusTimerController extends ChangeNotifier {
  FocusTimerController._();
  static final FocusTimerController instance = FocusTimerController._();

  static const String stateKey = 'focus_timer_state_v1';

  int workMin = 25;
  int breakMin = 5;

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
  int get cycleFilled => isLongBreak
      ? focusSessionsPerCycle
      : sessionsThisRun % focusSessionsPerCycle;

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
    final wasRunning = state['running'] == true;
    final deadlineMs = (state['deadlineMs'] as num?)?.toInt() ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    switch (focusRestoreAction(
      hasState: true,
      running: wasRunning,
      isWork: isWork,
      deadlineMs: deadlineMs,
      nowMs: nowMs,
    )) {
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
            enableVibration: true,
            vibrationPattern: Int64List.fromList([0, 400, 200, 400]),
            playSound: true,
            autoCancel: true,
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
    );
    isLongBreak =
        sessionsThisRun > 0 && sessionsThisRun % focusSessionsPerCycle == 0;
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
      Haptics.heavyImpact();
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
      notifyListeners();
      await _persist();
    } finally {
      _finishing = false;
    }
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
  }
}

/// واحة التركيز (بومودورو): مؤقت بموعد نهائي + إحصاء وسلسلة وربط عادة.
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

class _PomodoroProScreenState extends State<PomodoroProScreen> {
  final _c = FocusTimerController.instance;
  final _hub = ThalabHubService.instance;
  static const _workPresets = [15, 25, 45, 60];
  static const _breakPresets = [5, 10, 15];

  bool _wired = false;

  @override
  void initState() {
    super.initState();
    _hub.init();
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
    final primary = Theme.of(context).colorScheme.primary;
    final teal = MoreSunny.sage;
    final card = Theme.of(context).cardColor;
    final border = Theme.of(context).dividerColor;

    return AnimatedBuilder(
      animation: Listenable.merge([_c, _hub]),
      builder: (context, _) {
        final active = _c.isWork ? primary : teal;
        final subjects = <String>{
          for (final e in _hub.subjects)
            if (e['name'] is String && (e['name'] as String).isNotEmpty)
              e['name'] as String,
        }.toList();
        final goal = _hub.dailyFocusGoalMinutes;
        final today = _hub.focusTodayMinutes;
        final phaseLabel = _c.isWork
            ? l10n.focusPhaseWork
            : (_c.isLongBreak
                ? l10n.focusPhaseLongBreak
                : l10n.focusPhaseBreak);

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: Text(l10n.focusTitle)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
            children: [
              _box(
                card,
                border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.focusTodayGoal('$today', '$goal'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          '${(_hub.focusTodayProgress * 100).round()}%',
                          style: TextStyle(
                            color: primary,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: _hub.focusTodayProgress,
                        minHeight: 8,
                        backgroundColor: border,
                        color: primary,
                      ),
                    ),
                    if (goal > 0 && today >= goal) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 16,
                            color: primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l10n.focusGoalReached,
                            style: TextStyle(
                              color: primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _box(
                card,
                border,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: subjects.contains(_c.subject) ? _c.subject : null,
                    hint: Text(l10n.focusGeneral),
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
              const SizedBox(height: 12),
              _box(
                card,
                border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.focusWorkSession,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _presetRow(
                      l10n,
                      _workPresets,
                      _c.workMin,
                      true,
                      primary,
                      (_c.isWork && _c.phaseStarted) ? null : _c.setWork,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.focusBreak,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _presetRow(
                      l10n,
                      _breakPresets,
                      _c.breakMin,
                      !_c.isLongBreak,
                      teal,
                      (!_c.isWork && _c.phaseStarted) ? null : _c.setBreak,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: Semantics(
                  container: true,
                  label: l10n.focusTimerSemantics(
                    phaseLabel,
                    _mmss(_c.secondsLeft),
                  ),
                  child: ExcludeSemantics(
                    child: SizedBox(
                      width: 230,
                      height: 230,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 220,
                            height: 220,
                            child: CircularProgressIndicator(
                              value: _c.progress,
                              strokeWidth: 11,
                              backgroundColor: border,
                              color: active,
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                phaseLabel,
                                style: TextStyle(
                                  color: active,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _mmss(_c.secondsLeft),
                                style: const TextStyle(
                                  fontSize: 44,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              if (_c.sessionsThisRun > 0)
                                Text(
                                  l10n.focusSessionsThisRun(
                                    '${_c.sessionsThisRun}',
                                  ),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: thalabMuted(context),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var i = 0;
                                      i < focusSessionsPerCycle;
                                      i++)
                                    Container(
                                      width: 9,
                                      height: 9,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: i < _c.cycleFilled
                                            ? active
                                            : border,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.focusCycle('${_c.cycleFilled}'),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: thalabMuted(context),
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
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: active,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _c.toggle,
                      icon: Icon(
                        _c.running
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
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
                    onPressed: _c.reset,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(l10n.focusReset),
                  ),
                ],
              ),
              if (_c.started || _c.running) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _c.finishEarly,
                  icon: const Icon(Icons.skip_next_rounded, size: 18),
                  label: Text(
                    _c.isWork ? l10n.focusFinishEarly : l10n.focusSkipBreak,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                l10n.focusTimerNote,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: thalabMuted(context)),
              ),
              const SizedBox(height: 16),
              const SizedBox(height: 12),
              FadeSlideIn(
                delay: ThalabMotion.stagger,
                child: _statsCard(context, l10n, card, border, primary),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _statsCard(
    BuildContext context,
    AppLocalizations l10n,
    Color card,
    Color border,
    Color primary,
  ) {
    final days = _hub.focusLast7Days();
    final hasHistory = _hub.focusHistory.isNotEmpty;
    final maxMinutes = days.fold<int>(
      _hub.dailyFocusGoalMinutes,
      (m, e) => e.value.minutes > m ? e.value.minutes : m,
    );
    Widget stat(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              Text(
                label,
                style: TextStyle(fontSize: 11, color: thalabMuted(context)),
              ),
            ],
          ),
        );
    return _box(
      card,
      border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.focusStatsTitle,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              stat(l10n.focusStatTodaySessions, '${_hub.focusSessionsToday}'),
              stat(l10n.focusStatWeek, '${_hub.focusWeekMinutes}'),
              stat(l10n.focusStatStreak, '${_hub.focusStreakDays}'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              stat(
                l10n.focusStatTotal,
                '${_hub.pomodoroCount} / ${_hub.totalFocusMinutes}',
              ),
              stat(l10n.focusStatBestDay, '${_hub.focusBestDayMinutesValue}'),
              stat(
                l10n.focusStatLongestStreak,
                '${_hub.focusLongestStreakDays}',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            l10n.focusLast7Days,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          if (!hasHistory)
            Text(
              l10n.focusNoHistory,
              style: TextStyle(fontSize: 12, color: thalabMuted(context)),
            )
          else ...[
            SizedBox(
              height: 96,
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
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              const SizedBox(height: 4),
                              AnimatedContainer(
                                duration: ThalabMotion.effective(
                                  context,
                                  ThalabMotion.entrance,
                                ),
                                curve: ThalabMotion.enter,
                                width: 18,
                                height: maxMinutes <= 0
                                    ? 4
                                    : 4 +
                                        52 *
                                            (days[i].value.minutes /
                                                maxMinutes),
                                decoration: BoxDecoration(
                                  color: i == days.length - 1
                                      ? primary
                                      : primary.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _weekday(l10n, days[i].key.weekday),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: thalabMuted(context),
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
            const SizedBox(height: 8),
            Text(
              l10n.focusHistoryNote,
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _box(Color card, Color border, {required Widget child}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: child,
      );

  Widget _presetRow(
    AppLocalizations l10n,
    List<int> presets,
    int selected,
    bool highlight,
    Color color,
    void Function(int)? onPick,
  ) {
    return Row(
      children: [
        for (final m in presets)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Center(child: Text(l10n.focusMinutesShort('$m'))),
                selected: highlight && selected == m,
                showCheckmark: false,
                selectedColor: color,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: (highlight && selected == m)
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurface,
                ),
                onSelected: onPick == null ? null : (_) => onPick(m),
              ),
            ),
          ),
      ],
    );
  }
}
