import 'package:adhan/adhan.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/haptics.dart';
import '../../core/prayer_calc.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../../core/prayer_journal.dart';
import 'prayer_times_ui.dart';

/// شاشة «سجلّ صلاتي» (R1): تسجيل اليوم (وأيام سابقة حتى 60 يومًا
/// للقضاء) بضغطة لكل صلاة بجانب وقتها من موقع المواقيت الحالي،
/// مراجعة آخر 7 أيام، سلسلة لطيفة، تذكير اختياري بعد الأذان،
/// ومفتاح استبعاد النسخة الاحتياطية. لا أحكام ولا نقاط عقابية.
class PrayerJournalScreen extends StatefulWidget {
  const PrayerJournalScreen({super.key});

  @override
  State<PrayerJournalScreen> createState() => _PrayerJournalScreenState();
}

class _PrayerJournalScreenState extends State<PrayerJournalScreen> {
  PrayerJournal _journal = PrayerJournal.empty;
  DateTime _day = _today();
  PrayerTimes? _times;
  int _remindMinutes = 0;
  bool _backupIncluded = true;
  bool _loading = true;

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static const int _maxDaysBack = 60;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final journal = await PrayerJournalStore.load();
    final lat = prefs.getDouble('saved_lat') ?? 30.0444;
    final lng = prefs.getDouble('saved_lng') ?? 31.2357;
    if (!mounted) return;
    setState(() {
      _journal = journal;
      _remindMinutes = prefs.getInt(PrayerJournalStore.remindMinutesKey) ?? 0;
      _backupIncluded =
          !(prefs.getBool(PrayerJournalStore.backupExcludedKey) ?? false);
      _times = PrayerTimes(
        Coordinates(lat, lng),
        DateComponents.from(_day),
        prayerParamsFor(lat, lng),
      );
      _loading = false;
    });
  }

  List<(String, Prayer, IconData)> _rows(AppLocalizations l10n) => [
        ('fajr', Prayer.fajr, Icons.wb_twilight_rounded),
        ('dhuhr', Prayer.dhuhr, Icons.wb_sunny_rounded),
        ('asr', Prayer.asr, Icons.wb_sunny_outlined),
        ('maghrib', Prayer.maghrib, Icons.nights_stay_outlined),
        ('isha', Prayer.isha, Icons.bedtime_rounded),
      ];

  DateTime? _timeFor(Prayer prayer) => switch (prayer) {
        Prayer.fajr => _times?.fajr,
        Prayer.dhuhr => _times?.dhuhr,
        Prayer.asr => _times?.asr,
        Prayer.maghrib => _times?.maghrib,
        Prayer.isha => _times?.isha,
        _ => null,
      };

  String _markLabel(AppLocalizations l10n, PrayerMark mark) => switch (mark) {
        PrayerMark.onTime => l10n.prayerJournalMarkOnTime,
        PrayerMark.late => l10n.prayerJournalMarkLate,
        PrayerMark.makeup => l10n.prayerJournalMarkMakeup,
      };

  Future<void> _toggle(String key, PrayerMark mark) async {
    Haptics.selectionClick();
    final next = await PrayerJournalStore.toggle(_day, key, mark);
    if (!mounted) return;
    setState(() => _journal = next);
    // تسجيل صلاة يلغي تذكيرها المجدول: إعادة مزامنة بنفس القناة.
    RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  void _shiftDay(int delta) {
    final today = _today();
    final next = DateTime(_day.year, _day.month, _day.day + delta);
    if (next.isAfter(today)) return;
    if (today.difference(next).inDays > _maxDaysBack) return;
    setState(() => _day = next);
    _loadTimesForDay();
  }

  Future<void> _loadTimesForDay() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('saved_lat') ?? 30.0444;
    final lng = prefs.getDouble('saved_lng') ?? 31.2357;
    if (!mounted) return;
    setState(() {
      _times = PrayerTimes(
        Coordinates(lat, lng),
        DateComponents.from(_day),
        prayerParamsFor(lat, lng),
      );
    });
  }

  String _dayLabel(AppLocalizations l10n) {
    final today = _today();
    final diff = today.difference(_day).inDays;
    if (diff == 0) return l10n.prayerJournalToday;
    if (diff == 1) return l10n.prayerJournalYesterday;
    return '${_day.year}-${_day.month.toString().padLeft(2, '0')}-'
        '${_day.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = _today();
    final review = _journal.reviewLastDays(today);
    final streak = _journal.streakOn(today);
    final isToday = _day == today;
    final canGoBack = today.difference(_day).inDays < _maxDaysBack;

    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(title: Text(l10n.prayerJournalTitle)),
      body: V6Entrance(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
                  children: [
                    Text(
                      l10n.prayerJournalSubtitle,
                      style:
                          TextStyle(color: thalabMuted(context), height: 1.5),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        IconButton(
                          tooltip: l10n.prayerJournalPrevDay,
                          onPressed: canGoBack ? () => _shiftDay(-1) : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                _dayLabel(l10n),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                l10n.prayerJournalDayCount(
                                  _journal.markedCountOn(_day),
                                ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: thalabMuted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.prayerJournalNextDay,
                          onPressed: isToday ? null : () => _shiftDay(1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final row in _rows(l10n)) _prayerRow(l10n, row),
                    const SizedBox(height: 20),
                    _card(
                      title: l10n.prayerJournalWeekTitle,
                      icon: Icons.calendar_view_week_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.prayerJournalWeekSummary(
                              review.marked,
                              review.possible,
                              review.completeDays,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final mark in PrayerMark.values)
                                Chip(
                                  label: Text(
                                    '${_markLabel(l10n, mark)}: ${review.byMark[mark] ?? 0}',
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            streak > 0
                                ? l10n.prayerJournalStreak(streak)
                                : l10n.prayerJournalStreakNone,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _card(
                      title: l10n.prayerJournalRemindTitle,
                      icon: Icons.notifications_active_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.prayerJournalRemindSub,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: thalabMuted(context),
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final minutes
                                  in PrayerJournalStore.remindChoices)
                                ChoiceChip(
                                  label: Text(
                                    minutes == 0
                                        ? l10n.prayerJournalRemindOff
                                        : l10n.prayerJournalRemindMinutes(
                                            minutes),
                                  ),
                                  selected: _remindMinutes == minutes,
                                  onSelected: (_) async {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    await prefs.setInt(
                                      PrayerJournalStore.remindMinutesKey,
                                      minutes,
                                    );
                                    if (!mounted) return;
                                    setState(() => _remindMinutes = minutes);
                                    RafiqNotificationsService.instance
                                        .resyncFromSavedLocation();
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _card(
                      title: l10n.prayerJournalBackupTitle,
                      icon: Icons.backup_rounded,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.prayerJournalBackupTitle),
                        subtitle: Text(l10n.prayerJournalBackupSub),
                        value: _backupIncluded,
                        onChanged: (value) async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool(
                            PrayerJournalStore.backupExcludedKey,
                            !value,
                          );
                          if (!mounted) return;
                          setState(() => _backupIncluded = value);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.prayerJournalHonestyNote,
                      style: TextStyle(
                        fontSize: 12,
                        color: thalabMuted(context),
                        height: 1.6,
                      ),
                    ),
                  ],
                )),
    );
  }

  Widget _card({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFFB83A18), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _prayerRow(AppLocalizations l10n, (String, Prayer, IconData) row) {
    final (key, prayer, icon) = row;
    final name = localizedPrayerName(l10n, prayer);
    final current = _journal.markOn(_day, key);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: isDark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: current != null
              ? const Color(0xFFB83A18).withValues(alpha: 0.55)
              : (isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFFB83A18), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                formatPrayerTime(l10n, _timeFor(prayer)),
                style: TextStyle(color: thalabMuted(context)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mark in PrayerMark.values)
                Semantics(
                  button: true,
                  selected: current == mark,
                  label: current == mark
                      ? l10n.prayerJournalClearMark(name)
                      : l10n.prayerJournalMarkSemantics(
                          name,
                          _markLabel(l10n, mark),
                        ),
                  child: ChoiceChip(
                    label: Text(_markLabel(l10n, mark)),
                    selected: current == mark,
                    onSelected: (_) => _toggle(key, mark),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
