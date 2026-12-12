// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_routes.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/haptics.dart';
import 'hijri_events_screen.dart';
import 'hisn_screen.dart';
import 'wird_plan_screen.dart';

/// الاستعداد للمناسبة: المناسبة الجاية وباقي كام يوم، وخطة استعداد محسوبة
/// من بيانات التطبيق نفسه (ورد القرآن، الأذكار، الإمساكية، التنبيه) —
/// مش نصايح دينية مكتوبة من عندنا.
class EventPrepScreen extends StatefulWidget {
  /// مناسبة معيّنة؛ لو فاضية بناخد أقرب مناسبة جاية.
  final HijriEvent? event;
  const EventPrepScreen({super.key, this.event});

  @override
  State<EventPrepScreen> createState() => _EventPrepScreenState();
}

class _EventPrepScreenState extends State<EventPrepScreen> {
  bool _loading = true;
  int _pagesRead = 0;
  int _planPages = 4;
  bool _reminderOn = true;
  int _hijriOffset = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _pagesRead = prefs.getInt('khatmah_pages_read') ?? 0;
      _planPages = prefs.getInt(kPlanPagesKey) ?? 4;
      _reminderOn = prefs.getBool('notif_hijri_events') ?? true;
      _hijriOffset = prefs.getInt('hijri_offset_days') ?? 0;
      _loading = false;
    });
  }

  Future<void> _toggleReminder(bool v) async {
    Haptics.selectionClick();
    setState(() => _reminderOn = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_hijri_events', v);
  }

  HijriCalendar get _today =>
      HijriCalendar.fromDate(DateTime.now().add(Duration(days: _hijriOffset)));

  /// أقرب مناسبة جاية بالترتيب الهجري، ومنها لفة على السنة اللي بعدها.
  HijriEvent get _event {
    if (widget.event != null) return widget.event!;
    final today = _today;
    final sorted = [...kHijriEvents]..sort((a, b) {
        if (a.month != b.month) return a.month.compareTo(b.month);
        return a.day.compareTo(b.day);
      });
    for (final e in sorted) {
      if (e.month > today.hMonth ||
          (e.month == today.hMonth && e.day >= today.hDay)) {
        return e;
      }
    }
    return sorted.first;
  }

  /// باقي الأيام: حساب تقريبي بالشهر القمري 29.53 يوم لما تكون المناسبة في
  /// شهر جاي، ومضبوط باليوم لما تكون في نفس الشهر.
  int get _daysLeft {
    final today = _today;
    final e = _event;
    if (e.month == today.hMonth) {
      return (e.day - today.hDay).clamp(0, 400);
    }
    final monthsAhead = (e.month - today.hMonth + 12) % 12;
    final diff = (monthsAhead * 29.53) + (e.day - today.hDay);
    return diff.round().clamp(0, 400);
  }

  @override
  Widget build(BuildContext context) {
    final ink = ThalabPalette.ink(context);
    final hue = DomainHue.calendar.of(context);
    final event = _event;
    final days = _daysLeft;
    final remainingPages = (604 - _pagesRead).clamp(0, 604);
    final perDay = days <= 0 ? remainingPages : (remainingPages / days).ceil();
    final khatmahDone = remainingPages == 0;

    return Scaffold(
      backgroundColor: ThalabPalette.bgBottom(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text('الاستعداد للمناسبة',
            style: ThalabType.h2.copyWith(color: ink)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
              children: [
                ThalabEntrance(
                  index: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          hue.withValues(alpha: 0.16),
                          hue.withValues(alpha: 0.06),
                        ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(ThalabRadius.hero),
                      border: Border.all(color: hue.withValues(alpha: 0.32)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ThalabIconChip(
                                icon: event.icon, color: hue, size: 34),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                event.title,
                                style: ThalabType.h2
                                    .copyWith(fontSize: 17, color: ink),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '$days',
                              style: ThalabType.number.copyWith(
                                fontSize: 34,
                                color: hue,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                days == 0 ? 'النهاردة' : 'يوم باقي',
                                style: ThalabType.bodySm.copyWith(
                                  color: ThalabPalette.inkSecondary(context),
                                ),
                              ),
                            ),
                            const Spacer(),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '${event.day} ${_hijriMonthName(event.month)}',
                                style: ThalabType.caption.copyWith(
                                  color: ThalabPalette.inkTertiary(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          event.virtue,
                          style: ThalabType.caption.copyWith(
                            color: ThalabPalette.inkSecondary(context),
                            height: 1.7,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: ThalabSpace.x4),
                ThalabSectionHeader(
                  'خطة الاستعداد',
                  trailing: ThalabPill(
                      text: '${days == 0 ? 3 : 4} خطوات', color: hue),
                ),
                ThalabEntrance(
                  index: 1,
                  child: ThalabCard(
                    kind: CardKind.calendar,
                    padding: const EdgeInsets.all(0),
                    child: Column(
                      children: [
                        _prepRow(
                          icon: Icons.menu_book_rounded,
                          color: DomainHue.quran.of(context),
                          title: 'ورد القرآن قبل المناسبة',
                          detail: khatmahDone
                              ? 'ختمتك خلصت — باقي المراجعة بس'
                              : 'عشان تخلص الختمة قبلها: $perDay صفحة في اليوم '
                                  '($remainingPages صفحة باقية، ووردك الحالي $_planPages)',
                          action: khatmahDone ? 'المراجعة' : 'عدّل الورد',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => const WirdPlanScreen()),
                          ),
                        ),
                        _divider(context),
                        _prepRow(
                          icon: Icons.auto_stories_rounded,
                          color: DomainHue.hisn.of(context),
                          title: 'أذكار المناسبة',
                          detail: 'أذكار اليوم والليلة في حصن المسلم',
                          action: 'افتح',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => const HisnScreen()),
                          ),
                        ),
                        _divider(context),
                        _prepRow(
                          icon: Icons.nightlight_round,
                          color: DomainHue.calendar.of(context),
                          title: 'وضع رمضان والإمساكية',
                          detail: 'السحور والإفطار وعدّاد الصيام',
                          action: 'افتح',
                          onTap: () =>
                              AppRoutes.push(context, AppRoute.ramadanMode),
                        ),
                        _divider(context),
                        _prepRow(
                          icon: Icons.notifications_active_rounded,
                          color: ThalabPalette.accent(context),
                          title: 'تنبيه قبل المناسبة',
                          detail: _reminderOn
                              ? 'هنفكّرك قبلها بيوم'
                              : 'التنبيه مقفول للمناسبات',
                          trailing: Switch(
                            value: _reminderOn,
                            onChanged: _toggleReminder,
                            activeThumbColor: ThalabPalette.accent(context),
                          ),
                          onTap: () => _toggleReminder(!_reminderOn),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: ThalabSpace.x3),
                Text(
                  'الحساب تقريبي بالتقويم الهجري المحلي، والتنبيهات بتتبع إعدادات الإشعارات في رفيق.',
                  style: ThalabType.caption.copyWith(
                    color: ThalabPalette.inkTertiary(context),
                    height: 1.6,
                  ),
                ),
              ],
            ),
    );
  }

  String _hijriMonthName(int m) {
    const months = [
      'محرم',
      'صفر',
      'ربيع الأول',
      'ربيع الآخر',
      'جمادى الأولى',
      'جمادى الآخرة',
      'رجب',
      'شعبان',
      'رمضان',
      'شوال',
      'ذو القعدة',
      'ذو الحجة',
    ];
    return months[(m - 1).clamp(0, 11)];
  }

  Widget _divider(BuildContext context) => Divider(
        height: 1,
        thickness: 1,
        color: ThalabPalette.line(context),
        indent: 14,
        endIndent: 14,
      );

  Widget _prepRow({
    required IconData icon,
    required Color color,
    required String title,
    required String detail,
    String? action,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return ThalabPressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ThalabIconChip(icon: icon, color: color, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: ThalabType.body.copyWith(
                      color: ThalabPalette.ink(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: ThalabType.caption.copyWith(
                      color: ThalabPalette.inkSecondary(context),
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (trailing != null)
              trailing
            else if (action != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  action,
                  style: ThalabType.caption.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
