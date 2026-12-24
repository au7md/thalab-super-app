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
import '../../../core/corrupt_json_quarantine.dart';
import '../../../core/error_log.dart';
import '../../../core/transitions.dart';
part 'pomodoro_timer_controller.dart';
part 'pomodoro_hero.dart';
part 'pomodoro_cards.dart';
part 'pomodoro_presets.dart';
part 'pomodoro_stats.dart';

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
  String _notifBreakTitle = '';
  String _notifWorkDoneBody = '';
  String _notifBreakDoneBody = '';
  String _notifChannelName = '';

  void setNotificationTexts({
    required String title,
    required String breakTitle,
    required String workDoneBody,
    required String breakDoneBody,
    required String channelName,
  }) {
    _notifTitle = title;
    _notifBreakTitle = breakTitle;
    _notifWorkDoneBody = workDoneBody;
    _notifBreakDoneBody = breakDoneBody;
    _notifChannelName = channelName;
  }

  /// جيل الجدولة: أي إلغاء/إعادة جدولة يُبطل جدولة سابقة ما زالت
  /// في الطريق (أذونات/قناة منصة) فلا يظهر إشعار لجلسة موقوفة.
  int _notifGeneration = 0;

  static const int phaseDoneNotificationId = 3901;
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

  /// نبضة إعادة بناء شاشتي التخصيص/الإحصاءات عند تغيّر حالة
  /// لا يبلّغ عنها المتحكم (حالة إذن DND، مدى الإحصاءات).
  final _sectionTick = ValueNotifier<int>(0);

  /// مدى الإحصاءات بالأيام (0 = كل السجل).
  int _statsRangeDays = 7;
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
    _sectionTick.dispose();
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
    if (!mounted) return;
    setState(() => _dndStatus = status);
    _sectionTick.value++;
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
    // نصوص إشعار الانتهاء بلغة الواجهة الحالية، بعنوان لكل مرحلة.
    _c.setNotificationTexts(
      title: l10n.focusWorkDoneTitle,
      breakTitle: l10n.focusBreakDoneTitle,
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
            _sectionsCard(context, l10n),
          ],
        );
      },
    );
  }

  /// مدخلا التخصيص والإحصاءات: الشاشة الرئيسية للمؤقّت فقط،
  /// وكل قسم في شاشته المنظمة بدل تكديس كل شيء في قائمة واحدة.
  Widget _sectionsCard(BuildContext context, AppLocalizations l10n) {
    return _panel(
      context,
      accent: MoreCornerColors.focus,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        children: [
          _sectionRow(
            context,
            icon: Icons.tune_rounded,
            accent: MoreCornerColors.focus,
            title: l10n.focusCustomizeTitle,
            subtitle: l10n.focusCustomizeSubtitle,
            onTap: () => _openSection(
              l10n.focusCustomizeTitle,
              (ctx, l) => _customizeCard(ctx, l),
            ),
          ),
          Divider(height: 1, indent: 62, color: ThalabPalette.border(context)),
          _sectionRow(
            context,
            icon: Icons.insights_rounded,
            accent: ThalabPalette.gold,
            title: l10n.focusStatsTitle,
            subtitle: l10n.focusStatsSubtitle,
            onTap: () => _openSection(
              l10n.focusStatsTitle,
              (ctx, l) => _statsCard(ctx, l),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionRow(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(ThalabRadius.md),
        onTap: () {
          Haptics.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Row(
            children: [
              MoreCornerIcon(icon: icon, accent: accent, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: ThalabType.heavy,
                        fontSize: ThalabType.bodyLg,
                        color: ThalabPalette.text(context),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: ThalabType.bodySm,
                        color: ThalabPalette.muted(context),
                        height: ThalabType.captionLineHeight,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                color: ThalabPalette.muted(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSection(
    String title,
    Widget Function(BuildContext, AppLocalizations) builder,
  ) {
    Navigator.of(context).push(
      ThalabPageRoute<void>(
        builder: (routeContext) => AnimatedBuilder(
          animation: Listenable.merge([_c, _hub, _sectionTick]),
          builder: (ctx, _) => MoreCornerScaffold(
            title: title,
            children: [builder(ctx, AppLocalizations.of(ctx))],
          ),
        ),
      ),
    );
  }
}
