// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import 'prayer_log_screen.dart';
import 'wird_plan_screen.dart';

/// سجل الورد والتقدّم: كل رقم في الشاشة دي جاي من بيانات حقيقية اتسجلت فعلًا.
/// مسجل الصلاة محفوظ لكل يوم، والختمة والسبحة إجماليات محفوظة.
class WirdLogScreen extends StatefulWidget {
  const WirdLogScreen({super.key, this.debugToday});

  /// للاختبارات: يوم ثابت بدل تاريخ الجهاز.
  final DateTime? debugToday;

  @override
  State<WirdLogScreen> createState() => _WirdLogScreenState();
}

class _WirdLogScreenState extends State<WirdLogScreen> {
  bool _loading = true;
  int _khatmahPages = 0;
  int _tasbihRounds = 0;
  int _adhkarDone = 0;

  /// آخر 30 يوم: عدد الصلوات المسجلة في كل يوم (0..5).
  List<int> _last30 = List<int>.filled(30, 0);

  DateTime get _today {
    final now = widget.debugToday ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// سجل العادات الموجود أصلًا في التطبيق (thalab_habit_history_json) هو أصدق
  /// مصدر لتاريخ الورد: يوم ← عدد العادات المنجزة. بنقراه بدل ما نبني تاريخ تاني.
  Map<String, int> _habitHistory(SharedPreferences prefs) {
    final raw = prefs.getString('thalab_habit_history_json');
    if (raw == null || raw.isEmpty) return const <String, int>{};
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return m.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return const <String, int>{};
    }
  }

  String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final history = _habitHistory(prefs);
    final days = <int>[];
    for (var i = 29; i >= 0; i--) {
      final day = _today.subtract(Duration(days: i));
      final habits = history[_dayKey(day)];
      final prayers =
          loggedCount(decodePrayerLog(prefs.getString(prayerLogKey(day))));
      // ما بنفقدش يوم من التاريخ: يوم مالوش سجل عادات بياخد إشارة سجل الصلاة
      // بدل ما يتصفّر، فيبقى الخط متصل ومفيش تصفير للسلسلة.
      if (habits != null && habits > 0) {
        days.add(habits);
      } else {
        days.add(prayers > 0 ? 1 : 0);
      }
    }
    if (!mounted) return;
    setState(() {
      _khatmahPages = prefs.getInt('khatmah_pages_read') ?? 0;
      _tasbihRounds = prefs.getInt('tasbih_rounds') ?? 0;
      _adhkarDone = prefs.getInt('adhkar_sessions_done') ?? 0;
      _last30 = days;
      _loading = false;
    });
  }

  /// السلسلة: أيام متتالية (لحد النهاردة) فيها ورد مسجل — من سجل العادات،
  /// ولو اليوم أقدم من سجل العادات بنعتمد على سجل الصلاة.
  int get _streak {
    var streak = 0;
    for (var i = _last30.length - 1; i >= 0; i--) {
      if (_last30[i] > 0) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  int get _monthLogged => _last30.fold(0, (a, b) => a + b);

  /// أطول سلسلة أيام متصلة فيها تسجيل، من نفس الـ30 يوم.
  int get _longest {
    var best = 0;
    var run = 0;
    for (final d in _last30) {
      if (d > 0) {
        run++;
        if (run > best) best = run;
      } else {
        run = 0;
      }
    }
    return best;
  }

  int get _daysLogged => _last30.where((d) => d > 0).length;

  @override
  Widget build(BuildContext context) {
    final ink = ThalabPalette.ink(context);
    return Scaffold(
      backgroundColor: ThalabPalette.bgBottom(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text('سجل الورد والتقدّم',
            style: ThalabType.h2.copyWith(color: ink)),
        actions: [
          // الخطة جنب السجل: الهدف والتقدّم في نفس المكان.
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const WirdPlanScreen())),
            icon: const Icon(Icons.flag_rounded, size: 16),
            label: const Text('خطة الورد'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                _streakCard(ink),
                const SizedBox(height: ThalabSpace.x4),
                _khatmahCard(ink),
                const SizedBox(height: ThalabSpace.x5),
                const ThalabSectionHeader('آخر 30 يوم',
                    padding: EdgeInsets.only(bottom: ThalabSpace.x2)),
                _heatGrid(ink),
                const SizedBox(height: ThalabSpace.x3),
                Text(
                  'كل مربع يوم، ولونه على قد وردك فيه: عاداتك المسجلة، أو صلاة سجلتها في الأيام الأقدم.',
                  style: ThalabType.caption
                      .copyWith(color: ThalabPalette.inkTertiary(context)),
                ),
                const SizedBox(height: ThalabSpace.x5),
                Row(
                  children: [
                    Expanded(
                      child: _statCard(
                        ink,
                        'صلوات الشهر',
                        '$_monthLogged',
                        'من ${_last30.length * 5}',
                        DomainHue.calendar.of(context),
                      ),
                    ),
                    const SizedBox(width: ThalabSpace.x3),
                    Expanded(
                      child: _statCard(
                        ink,
                        'دورات السبحة',
                        '$_tasbihRounds',
                        'إجمالي',
                        DomainHue.tasbih.of(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ThalabSpace.x3),
                _statCard(
                  ink,
                  'أطول سلسلة',
                  '$_longest',
                  'يوم ورا بعض',
                  ThalabPalette.accent(context),
                ),
                const SizedBox(height: ThalabSpace.x3),
                _statCard(
                  ink,
                  'أيام فيها ورد',
                  '$_daysLogged',
                  'من ${_last30.length} يوم',
                  DomainHue.quran.of(context),
                ),
                if (_adhkarDone > 0) ...[
                  const SizedBox(height: ThalabSpace.x3),
                  _statCard(
                    ink,
                    'جلسات الأذكار',
                    '$_adhkarDone',
                    'إجمالي',
                    DomainHue.adhkar.of(context),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _streakCard(Color ink) {
    final accent = ThalabPalette.accent(context);
    return ThalabEntrance(
      index: 0,
      child: ThalabCard(
        kind: CardKind.wird,
        padding: const EdgeInsets.all(ThalabSpace.x4),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(ThalabRadius.inner),
              ),
              child: Icon(
                _streak > 0
                    ? Icons.local_fire_department_rounded
                    : Icons.spa_rounded,
                color: accent,
                size: 28,
              ),
            ),
            const SizedBox(width: ThalabSpace.x4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('سلسلة التسجيل',
                      style: ThalabType.bodySm.copyWith(
                          fontWeight: FontWeight.w800,
                          color: ThalabPalette.inkSecondary(context))),
                  const SizedBox(height: 2),
                  Text(
                    _streak == 0
                        ? 'ابدأ النهاردة'
                        : '$_streak ${_streak == 1 ? "يوم" : "أيام"} ورا بعض',
                    style: ThalabType.h1.copyWith(color: ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _streak == 0
                        ? 'ابدأ ورد النهاردة. أي ركن واحد يكفي عشان السلسلة تبدأ.'
                        : 'كمّل بكرة وما تكسرهاش.',
                    style: ThalabType.caption
                        .copyWith(color: ThalabPalette.inkTertiary(context)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _khatmahCard(Color ink) {
    final hue = DomainHue.quran.of(context);
    final pct = (_khatmahPages / 604).clamp(0.0, 1.0);
    return ThalabEntrance(
      index: 1,
      child: ThalabCard(
        kind: CardKind.wird,
        padding: const EdgeInsets.all(ThalabSpace.x4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ThalabIconChip(
                    icon: Icons.menu_book_rounded, color: hue, size: 34),
                const SizedBox(width: ThalabSpace.x3),
                Expanded(
                  child:
                      Text('الختمة', style: ThalabType.h2.copyWith(color: ink)),
                ),
                Text(
                  '${(pct * 100).round()}%',
                  style: ThalabType.number.copyWith(color: hue, fontSize: 18),
                ),
              ],
            ),
            const SizedBox(height: ThalabSpace.x3),
            ClipRRect(
              borderRadius: BorderRadius.circular(ThalabRadius.pill),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 8,
                backgroundColor: ThalabPalette.surfaceSunken(context),
                valueColor: AlwaysStoppedAnimation<Color>(hue),
              ),
            ),
            const SizedBox(height: ThalabSpace.x2),
            Text(
              '$_khatmahPages من 604 صفحة',
              style: ThalabType.caption.copyWith(
                  color: ThalabPalette.inkSecondary(context),
                  fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heatGrid(Color ink) {
    final hue = DomainHue.calendar.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < _last30.length; i++)
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: _last30[i] == 0
                  ? ThalabPalette.surfaceSunken(context)
                  : hue.withValues(alpha: 0.18 + 0.16 * _last30[i]),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: i == _last30.length - 1
                    ? ThalabPalette.accent(context)
                    : ThalabPalette.line(context),
                width: i == _last30.length - 1 ? 1.6 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              '${_last30[i] == 0 ? "" : _last30[i]}',
              style: ThalabType.caption.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: _last30[i] > 2 ? ThalabPalette.on(hue) : hue),
            ),
          ),
      ],
    );
  }

  Widget _statCard(
      Color ink, String title, String value, String sub, Color hue) {
    return ThalabCard(
      kind: CardKind.wird,
      padding: const EdgeInsets.all(ThalabSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: ThalabType.caption.copyWith(
                  color: ThalabPalette.inkSecondary(context),
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(value, style: ThalabType.number.copyWith(color: hue)),
          Text(sub,
              style: ThalabType.caption
                  .copyWith(color: ThalabPalette.inkTertiary(context))),
        ],
      ),
    );
  }
}
