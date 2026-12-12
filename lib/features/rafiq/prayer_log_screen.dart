// ignore_for_file: deprecated_member_use
// سجل الصلاة: خمس صلوات في اليوم، وكل صلاة ليها حالة.
//
// التخزين: مفتاح لكل يوم `prayer_log_YYYY-MM-DD` وقيمته 5 أرقام مفصولة بفاصلة
// (0 = ماتسجلتش، 1 = في وقتها، 2 = متأخرة، 3 = فاتت). بنحفظ بالتاريخ المحلي.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/thalab_background.dart';

enum PrayerLogState {
  none,
  onTime,
  late,
  missed;

  String get label => switch (this) {
        PrayerLogState.none => 'ماتسجلتش',
        PrayerLogState.onTime => 'في وقتها',
        PrayerLogState.late => 'متأخرة',
        PrayerLogState.missed => 'فاتت',
      };
}

const List<String> kPrayerLogNames = [
  'الفجر',
  'الظهر',
  'العصر',
  'المغرب',
  'العشاء'
];

String prayerLogKey(DateTime day) =>
    'prayer_log_${day.year}-${day.month}-${day.day}';

/// حالة صلوات يوم واحد.
List<PrayerLogState> decodePrayerLog(String? raw) {
  final parts = (raw ?? '').split(',');
  return List<PrayerLogState>.generate(5, (i) {
    final v = i < parts.length ? int.tryParse(parts[i].trim()) ?? 0 : 0;
    return PrayerLogState.values[v.clamp(0, 3)];
  });
}

String encodePrayerLog(List<PrayerLogState> states) =>
    states.map((s) => s.index).join(',');

/// كام صلاة اتسجلت في يوم (أي حالة غير "ماتسجلتش").
int loggedCount(List<PrayerLogState> states) =>
    states.where((s) => s != PrayerLogState.none).length;

Future<List<PrayerLogState>> readPrayerLog(DateTime day) async {
  final prefs = await SharedPreferences.getInstance();
  return decodePrayerLog(prefs.getString(prayerLogKey(day)));
}

Future<void> writePrayerLog(DateTime day, List<PrayerLogState> states) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(prayerLogKey(day), encodePrayerLog(states));
}

class PrayerLogScreen extends StatefulWidget {
  const PrayerLogScreen({super.key, this.debugToday});

  /// للاختبارات: يوم ثابت بدل تاريخ الجهاز.
  final DateTime? debugToday;

  @override
  State<PrayerLogScreen> createState() => _PrayerLogScreenState();
}

class _PrayerLogScreenState extends State<PrayerLogScreen> {
  static const int _days = 7;

  DateTime get _today {
    final now = widget.debugToday ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  final Map<String, List<PrayerLogState>> _logs = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    for (var i = 0; i < _days; i++) {
      final day = _today.subtract(Duration(days: i));
      _logs[prayerLogKey(day)] =
          decodePrayerLog(prefs.getString(prayerLogKey(day)));
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _cycle(DateTime day, int index) async {
    final key = prayerLogKey(day);
    final states = List<PrayerLogState>.from(_logs[key] ?? const []);
    if (states.length < 5) {
      states.addAll(List.filled(5 - states.length, PrayerLogState.none));
    }
    states[index] = PrayerLogState.values[(states[index].index + 1) % 4];
    setState(() => _logs[key] = states);
    await writePrayerLog(day, states);
  }

  Color _stateColor(BuildContext context, PrayerLogState s) => switch (s) {
        PrayerLogState.none => ThalabPalette.lineStrong(context),
        PrayerLogState.onTime => ThalabPalette.success(context),
        PrayerLogState.late => ThalabPalette.warning(context),
        PrayerLogState.missed => ThalabPalette.danger(context),
      };

  @override
  Widget build(BuildContext context) {
    final totalLogged =
        _logs.values.fold<int>(0, (sum, s) => sum + loggedCount(s));
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ThalabBackground(
        child: SafeArea(
          child: Column(
            children: [
              const ThalabScreenHeader(title: 'سجل الصلاة'),
              Expanded(
                child: !_loaded
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(
                            ThalabSpace.x4, 0, ThalabSpace.x4, ThalabSpace.x8),
                        children: [
                          _summaryCard(totalLogged),
                          const SizedBox(height: ThalabSpace.x4),
                          const ThalabSectionHeader('آخر 7 أيام',
                              padding: EdgeInsets.only(bottom: ThalabSpace.x2)),
                          for (var i = 0; i < _days; i++) _dayCard(i),
                          const SizedBox(height: ThalabSpace.x3),
                          Text(
                            'دوس على أي صلاة تبدّل حالتها بالترتيب: في وقتها، متأخرة، فاتت، ماتسجلتش.',
                            style: ThalabType.caption.copyWith(
                              color: ThalabPalette.inkTertiary(context),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(int totalLogged) {
    final hue = DomainHue.calendar.of(context);
    final ratio = totalLogged / (_days * 5);
    return ThalabCard(
      kind: CardKind.prayerLog,
      tint: hue,
      borderColor: ThalabPalette.domainBorder(DomainHue.calendar, context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ThalabIconChip(
                  icon: Icons.event_available_rounded, color: hue, size: 38),
              const SizedBox(width: ThalabSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'سجل الأسبوع',
                      style: ThalabType.h2.copyWith(
                        fontSize: 16,
                        color: ThalabPalette.ink(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$totalLogged من ${_days * 5} صلاة مسجّلة',
                      style: ThalabType.caption.copyWith(
                        color: ThalabPalette.inkSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${(ratio * 100).round()}%',
                style: ThalabType.number.copyWith(fontSize: 18, color: hue),
              ),
            ],
          ),
          const SizedBox(height: ThalabSpace.x3),
          ThalabProgressBar(value: ratio, color: hue),
        ],
      ),
    );
  }

  Widget _dayCard(int offset) {
    final day = _today.subtract(Duration(days: offset));
    final states =
        _logs[prayerLogKey(day)] ?? List.filled(5, PrayerLogState.none);
    final isToday = offset == 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: ThalabSpace.x2),
      child: ThalabCard(
        kind: CardKind.prayerLog,
        padding: const EdgeInsets.fromLTRB(
            ThalabSpace.x3, ThalabSpace.x2, ThalabSpace.x3, ThalabSpace.x2),
        borderColor: isToday
            ? ThalabPalette.accent(context).withValues(alpha: 0.45)
            : null,
        child: Row(
          children: [
            SizedBox(
              width: 54,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isToday ? 'النهاردة' : _weekdayAr(day.weekday),
                    style: ThalabType.label.copyWith(
                      fontWeight: FontWeight.w800,
                      color: isToday
                          ? ThalabPalette.accent(context)
                          : ThalabPalette.ink(context),
                    ),
                  ),
                  Text(
                    '${day.day}/${day.month}',
                    style: ThalabType.caption.copyWith(
                      color: ThalabPalette.inkTertiary(context),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ThalabPressable(
                          onTap: () => _cycle(day, i),
                          child: Column(
                            children: [
                              Container(
                                height: 26,
                                decoration: BoxDecoration(
                                  color: _stateColor(context, states[i])
                                      .withValues(alpha: 0.16),
                                  borderRadius:
                                      BorderRadius.circular(ThalabRadius.inner),
                                  border: Border.all(
                                    color: _stateColor(context, states[i])
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Icon(
                                  states[i] == PrayerLogState.onTime
                                      ? Icons.check_rounded
                                      : states[i] == PrayerLogState.late
                                          ? Icons.schedule_rounded
                                          : states[i] == PrayerLogState.missed
                                              ? Icons.close_rounded
                                              : Icons.remove_rounded,
                                  size: 15,
                                  color: _stateColor(context, states[i]),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                kPrayerLogNames[i],
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: ThalabType.caption.copyWith(
                                  fontSize: 9.5,
                                  color: ThalabPalette.inkTertiary(context),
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
          ],
        ),
      ),
    );
  }

  String _weekdayAr(int weekday) => switch (weekday) {
        DateTime.saturday => 'السبت',
        DateTime.sunday => 'الأحد',
        DateTime.monday => 'الاثنين',
        DateTime.tuesday => 'الثلاثاء',
        DateTime.wednesday => 'الأربعاء',
        DateTime.thursday => 'الخميس',
        _ => 'الجمعة',
      };
}
