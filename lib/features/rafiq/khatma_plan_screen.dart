// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/khatma_plan.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

/// ركن «الورد/الختمة»: خطة ختمة كاملة بدل ورقة الإعدادات السفلية القديمة.
///
/// يعرض تقدم الختمة (من `quran_completed_pages` كما كان)، وورد اليوم
/// ونطاقه، والسلسلة وسجل آخر 7 أيام، وخطة بالمدة (7–90 يومًا) أو
/// بصفحات يومية، مع إيقاع الخطة وتاريخ الإتمام المتوقع. الحسابات
/// والتخزين في `core/khatma_plan.dart`؛ هذه الشاشة عرض وتفاعل فقط.
class KhatmaPlanScreen extends StatefulWidget {
  /// يفتح صفحة في قارئ المصحف بوضع الختمة وينتظر الرجوع لتحديث التقدم.
  final Future<void> Function(int page) onOpenPage;

  const KhatmaPlanScreen({super.key, required this.onOpenPage});

  @override
  State<KhatmaPlanScreen> createState() => _KhatmaPlanScreenState();
}

class _KhatmaPlanScreenState extends State<KhatmaPlanScreen> {
  KhatmaPlan _plan = const KhatmaPlan();
  Set<String> _completedPages = {};
  bool _loading = true;

  int get _done => _completedPages.length;
  bool get _finished => KhatmaPlan.remainingPages(_done) == 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _plan = KhatmaPlanStore.load(prefs);
      _completedPages =
          (prefs.getStringList('quran_completed_pages') ?? []).toSet();
      _loading = false;
    });
  }

  Future<void> _choosePlan({
    required KhatmaPlanMode mode,
    required int goalDays,
    required int customPagesPerDay,
  }) async {
    // إعادة اختيار الهدف نفسه لا تعيد بدء الخطة ولا تمسح إيقاعها،
    // إلا إن لم تكن بدأت بعد فالاختيار هو ما يبدأها.
    if (_plan.startDate != null &&
        _plan.mode == mode &&
        _plan.goalDays == goalDays &&
        _plan.customPagesPerDay == customPagesPerDay) {
      return;
    }
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    final next = _plan.restarted(
      mode: mode,
      goalDays: goalDays,
      customPagesPerDay: customPagesPerDay,
      today: DateTime.now(),
      donePages: _done,
    );
    await KhatmaPlanStore.save(prefs, next);
    if (!mounted) return;
    setState(() => _plan = next);
  }

  Future<void> _startWird(int startPage) async {
    await widget.onOpenPage(startPage);
    await _load();
  }

  Future<void> _confirmReset() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.khatmaResetTitle),
        content: Text(l10n.khatmaResetBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.khatmaReset),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Haptics.mediumImpact();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('quran_completed_pages', []);
    await prefs.setInt('khatmah_pages_read', 0);
    // ختمة جديدة تبدأ اليوم من الصفر، والسجل القديم يُمسح معها
    // حتى لا تختلط سلسلة الختمة السابقة بالجديدة.
    final fresh = KhatmaPlan(
      mode: _plan.mode,
      goalDays: _plan.goalDays,
      customPagesPerDay: _plan.customPagesPerDay,
      startDate: KhatmaPlan.dateOnly(DateTime.now()),
    );
    await KhatmaPlanStore.save(prefs, fresh);
    if (!mounted) return;
    setState(() {
      _completedPages = {};
      _plan = fresh;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;
    final cardBg = Theme.of(context).cardColor;
    final border = isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;

    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(
        title: Text(
          l10n.khatmaTitle,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        centerTitle: true,
      ),
      body: V6Entrance(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    FadeSlideIn(
                      child: _progressCard(
                          context, l10n, textColor, cardBg, border),
                    ),
                    const SizedBox(height: 14),
                    FadeSlideIn(
                      delay: ThalabMotion.stagger,
                      child:
                          _todayCard(context, l10n, textColor, cardBg, border),
                    ),
                    const SizedBox(height: 14),
                    FadeSlideIn(
                      delay: ThalabMotion.stagger * 2,
                      child:
                          _planCard(context, l10n, textColor, cardBg, border),
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        l10n.khatmaSourceNote,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: thalabMuted(context),
                        ),
                      ),
                    ),
                  ],
                )),
    );
  }

  BoxDecoration _cardDecoration(Color cardBg, Color border) => BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      );

  Widget _progressCard(
    BuildContext context,
    AppLocalizations l10n,
    Color textColor,
    Color cardBg,
    Color border,
  ) {
    final today = DateTime.now();
    final pct = KhatmaPlan.progressFraction(_done);
    final percent = (pct * 100).round();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(cardBg, border),
      child: Column(
        children: [
          Row(
            children: [
              FoxMascot(
                size: 40,
                mood: _finished ? FoxMood.happy : FoxMood.praying,
                showBadge: false,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.khatmaTitle,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    Text(
                      l10n.khatmaSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Semantics(
            label: l10n.khatmaProgressSemantics('$_done', '$percent'),
            child: ExcludeSemantics(
              child: SizedBox(
                width: 128,
                height: 128,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: pct),
                      duration: ThalabMotion.effective(
                        context,
                        ThalabMotion.entrance,
                      ),
                      curve: ThalabMotion.enter,
                      builder: (_, v, __) => SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: v,
                          strokeWidth: 9,
                          backgroundColor: border,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            RafiqV6.purple,
                          ),
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$percent%',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                        ),
                        Text(
                          _finished
                              ? l10n.khatmaCompleted
                              : l10n.khatmaOfKhatma,
                          style: TextStyle(
                            fontSize: 11.5,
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
          const SizedBox(height: 18),
          Row(
            children: [
              _statTile(
                  context, l10n.khatmaPagesDone, '$_done', textColor, border),
              const SizedBox(width: 8),
              _statTile(
                context,
                l10n.khatmaPagesRemaining,
                '${KhatmaPlan.remainingPages(_done)}',
                textColor,
                border,
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                l10n.khatmaDaysLeft,
                '${_plan.daysLeft(_done)}',
                textColor,
                border,
              ),
              const SizedBox(width: 8),
              _statTile(
                context,
                l10n.khatmaStreak,
                '${_plan.streak(today)}',
                textColor,
                border,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statTile(
    BuildContext context,
    String label,
    String value,
    Color textColor,
    Color border,
  ) {
    return Expanded(
      child: Semantics(
        label: '$value $label',
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: RafiqV6.purple,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: thalabMuted(context)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _todayCard(
    BuildContext context,
    AppLocalizations l10n,
    Color textColor,
    Color cardBg,
    Color border,
  ) {
    final today = DateTime.now();
    final range = _plan.wirdRange(_completedPages);
    final todayDone = _plan.pagesOn(today);
    final todayLeft = _plan.todayRemaining(today);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(cardBg, border),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.khatmaTodayTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: textColor,
            ),
          ),
          const SizedBox(height: 8),
          if (_finished)
            Text(
              l10n.khatmaCompleted,
              style: TextStyle(color: thalabMuted(context)),
            )
          else ...[
            Text(
              l10n.khatmaTodayProgress('$todayDone', '${_plan.pagesPerDay}'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              todayLeft == 0
                  ? l10n.khatmaTodayComplete
                  : l10n.khatmaTodayRemaining('$todayLeft'),
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
            if (range != null) ...[
              const SizedBox(height: 10),
              Text(
                l10n.khatmaWirdRange('${range.start}', '${range.end}'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              Text(
                _rangeSurahs(range),
                style: TextStyle(fontSize: 12, color: thalabMuted(context)),
              ),
            ],
          ],
          const SizedBox(height: 16),
          _weekRow(context, l10n, textColor, border),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RafiqV6.purple,
                    foregroundColor: ThalabTheme.onAccent,
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed:
                      range == null ? null : () => _startWird(range.start),
                  icon: Icon(
                    _finished
                        ? Icons.emoji_events_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    _finished
                        ? l10n.khatmaFinishedButton
                        : l10n.khatmaStartWird('${range!.start}'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  minimumSize: const Size(0, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed:
                    _done == 0 && _plan.dailyLog.isEmpty ? null : _confirmReset,
                child: Text(l10n.khatmaReset),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// أسماء سور طرفي نطاق الورد من بيانات حزمة quran نفسها المستخدمة
  /// في القارئ؛ أسماء السور أعلام تبقى عربية في كل لغة واجهة.
  String _rangeSurahs(({int start, int end}) range) {
    final startData = quran.getPageData(range.start).first;
    final endData = quran.getPageData(range.end).last;
    final startName = quran.getSurahNameArabic(startData['surah']);
    final endName = quran.getSurahNameArabic(endData['surah']);
    if (startData['surah'] == endData['surah']) {
      return '$startName : ${startData['start']} – ${endData['end']}';
    }
    return '$startName : ${startData['start']} ← $endName : ${endData['end']}';
  }

  Widget _weekRow(
    BuildContext context,
    AppLocalizations l10n,
    Color textColor,
    Color border,
  ) {
    final material = MaterialLocalizations.of(context);
    final today = KhatmaPlan.dateOnly(DateTime.now());
    final days = [
      for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.khatmaWeekTitle,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final day in days)
              Expanded(
                child: Semantics(
                  label: l10n.khatmaWeekDaySemantics(
                    material.formatMediumDate(day),
                    '${_plan.pagesOn(day)}',
                  ),
                  child: ExcludeSemantics(
                    child: Column(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _plan.pagesOn(day) > 0
                                ? RafiqV6.purple
                                : Colors.transparent,
                            border: Border.all(
                              color: day == today ? RafiqV6.purple : border,
                              width: day == today ? 2 : 1,
                            ),
                          ),
                          child: _plan.pagesOn(day) > 0
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 17,
                                  color: ThalabTheme.onAccent,
                                )
                              : null,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          material.narrowWeekdays[day.weekday % 7],
                          style: TextStyle(
                            fontSize: 10.5,
                            color: thalabMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _planCard(
    BuildContext context,
    AppLocalizations l10n,
    Color textColor,
    Color cardBg,
    Color border,
  ) {
    final today = DateTime.now();
    final material = MaterialLocalizations.of(context);
    final pace = _plan.pace(today, _done);
    final delta = _plan.paceDeltaPages(today, _done) ?? 0;
    final paceText = switch (pace) {
      KhatmaPace.ahead => l10n.khatmaPaceAhead('$delta'),
      KhatmaPace.onTrack => l10n.khatmaPaceOnTrack,
      KhatmaPace.behind => l10n.khatmaPaceBehind('${-delta}'),
      KhatmaPace.notStarted => l10n.khatmaPaceNotStarted,
      KhatmaPace.finished => l10n.khatmaCompleted,
    };
    final expectedFinish = _plan.expectedFinishDate(today, _done);
    final plannedFinish = _plan.plannedFinishDate;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(cardBg, border),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.khatmaPlanTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _modeChip(
                context,
                label: l10n.khatmaModeByDays,
                selected: _plan.mode == KhatmaPlanMode.days,
                textColor: textColor,
                border: border,
                onSelected: () => _choosePlan(
                  mode: KhatmaPlanMode.days,
                  goalDays: _plan.goalDays,
                  customPagesPerDay: _plan.customPagesPerDay,
                ),
              ),
              _modeChip(
                context,
                label: l10n.khatmaModeByPages,
                selected: _plan.mode == KhatmaPlanMode.pagesPerDay,
                textColor: textColor,
                border: border,
                onSelected: () => _choosePlan(
                  mode: KhatmaPlanMode.pagesPerDay,
                  goalDays: _plan.goalDays,
                  customPagesPerDay: _plan.customPagesPerDay,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _plan.mode == KhatmaPlanMode.days
                ? [
                    for (final days in KhatmaPlan.dayOptions)
                      _modeChip(
                        context,
                        label: l10n.khatmaDaysChip('$days'),
                        selected: _plan.goalDays == days,
                        textColor: textColor,
                        border: border,
                        onSelected: () => _choosePlan(
                          mode: KhatmaPlanMode.days,
                          goalDays: days,
                          customPagesPerDay: _plan.customPagesPerDay,
                        ),
                      ),
                  ]
                : [
                    for (final pages in KhatmaPlan.pagesPerDayOptions)
                      _modeChip(
                        context,
                        label: l10n.khatmaPagesChip('$pages'),
                        selected: _plan.customPagesPerDay == pages,
                        textColor: textColor,
                        border: border,
                        onSelected: () => _choosePlan(
                          mode: KhatmaPlanMode.pagesPerDay,
                          goalDays: _plan.goalDays,
                          customPagesPerDay: pages,
                        ),
                      ),
                  ],
          ),
          const SizedBox(height: 14),
          Text(
            '${l10n.khatmaPagesPerDayValue('${_plan.pagesPerDay}')} • '
            '${l10n.khatmaTotalDaysValue('${_plan.totalDays}')}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            paceText,
            style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
          ),
          if (expectedFinish != null) ...[
            const SizedBox(height: 4),
            Text(
              l10n.khatmaExpectedFinish(
                material.formatMediumDate(expectedFinish),
              ),
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
          ],
          if (plannedFinish != null && !_finished) ...[
            const SizedBox(height: 4),
            Text(
              l10n.khatmaPlannedFinish(
                material.formatMediumDate(plannedFinish),
              ),
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _modeChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required Color textColor,
    required Color border,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? ThalabTheme.onAccent : textColor,
          fontWeight: FontWeight.w800,
        ),
      ),
      selected: selected,
      selectedColor: RafiqV6.purple,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      side: BorderSide(color: border),
      onSelected: (_) => onSelected(),
    );
  }
}
