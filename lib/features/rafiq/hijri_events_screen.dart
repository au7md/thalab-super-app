// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import '../../core/app_routes.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/haptics.dart';

import 'package:hijri/hijri_calendar.dart';
import 'package:quran/quran.dart' as quran;

import '../../core/prayer_calc.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:adhan/adhan.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/hijri_dates.dart';
import '../../core/locale_format.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../core/ui_kit.dart';
import '../../core/rafiq_notifications_service.dart';
import 'adhkar_hub_screen.dart';
import 'quran_screen.dart';
import 'ramadan_mode_screen.dart';

/// مناسبة هجرية: المعرّف ثابت، والعنوان والوصف والفضل من ARB
/// (عناوين عرض تُترجم، لا نصوص مقدسة) والعربي كما كان حرفيًا.
class HijriEvent {
  final String id;
  final int month;
  final int day;
  final IconData icon;

  const HijriEvent({
    required this.id,
    required this.month,
    required this.day,
    required this.icon,
  });

  String titleFor(AppLocalizations l10n) => switch (id) {
    'newYear' => l10n.hijriEventNewYearTitle,
    'ashura' => l10n.hijriEventAshuraTitle,
    'rajabStart' => l10n.hijriEventRajabStartTitle,
    'isra' => l10n.hijriEventIsraTitle,
    'midShaban' => l10n.hijriEventMidShabanTitle,
    'ramadanStart' => l10n.hijriEventRamadanStartTitle,
    'laylatAlQadr' => l10n.hijriEventLaylatAlQadrTitle,
    'eidAlFitr' => l10n.hijriEventEidAlFitrTitle,
    'arafah' => l10n.hijriEventArafahTitle,
    _ => l10n.hijriEventEidAlAdhaTitle,
  };

  String descriptionFor(AppLocalizations l10n) => switch (id) {
    'newYear' => l10n.hijriEventNewYearDescription,
    'ashura' => l10n.hijriEventAshuraDescription,
    'rajabStart' => l10n.hijriEventRajabStartDescription,
    'isra' => l10n.hijriEventIsraDescription,
    'midShaban' => l10n.hijriEventMidShabanDescription,
    'ramadanStart' => l10n.hijriEventRamadanStartDescription,
    'laylatAlQadr' => l10n.hijriEventLaylatAlQadrDescription,
    'eidAlFitr' => l10n.hijriEventEidAlFitrDescription,
    'arafah' => l10n.hijriEventArafahDescription,
    _ => l10n.hijriEventEidAlAdhaDescription,
  };

  String virtueFor(AppLocalizations l10n) => switch (id) {
    'newYear' => l10n.hijriEventNewYearVirtue,
    'ashura' => l10n.hijriEventAshuraVirtue,
    'rajabStart' => l10n.hijriEventRajabStartVirtue,
    'isra' => l10n.hijriEventIsraVirtue,
    'midShaban' => l10n.hijriEventMidShabanVirtue,
    'ramadanStart' => l10n.hijriEventRamadanStartVirtue,
    'laylatAlQadr' => l10n.hijriEventLaylatAlQadrVirtue,
    'eidAlFitr' => l10n.hijriEventEidAlFitrVirtue,
    'arafah' => l10n.hijriEventArafahVirtue,
    _ => l10n.hijriEventEidAlAdhaVirtue,
  };
}

class HijriEventsScreen extends StatefulWidget {
  final int initialTab;
  const HijriEventsScreen({super.key, this.initialTab = 1});

  @override
  State<HijriEventsScreen> createState() => _HijriEventsScreenState();
}

class _HijriEventsScreenState extends State<HijriEventsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _hijriOffset = 0;
  bool _gregorianMode = false;
  bool _showWhite = true;
  bool _showEvents = true;
  int _weekStart = DateTime.saturday; // السبت أو الأحد

  late int _viewHijriYear;
  late int _viewHijriMonth;
  int? _selectedHijriDay;

  // حالة المحوّل: اتجاه التحويل والتاريخان المختاران في كل اتجاه.
  bool _convertFromGregorian = false;
  late DateTime _converterGregorian;
  late int _converterHijriYear;
  late int _converterHijriMonth;
  late int _converterHijriDay;
  final _converterDayController = TextEditingController();
  final _converterMonthController = TextEditingController();
  final _converterYearController = TextEditingController();

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => ThalabPalette.background(context);
  Color get _borderColor => ThalabPalette.border(context);
  Color get _textColor => ThalabPalette.text(context);

  static const List<HijriEvent> _events = [
    HijriEvent(
      id: 'newYear',
      month: 1,
      day: 1,
      icon: Icons.nights_stay_rounded,
    ),
    HijriEvent(id: 'ashura', month: 1, day: 10, icon: Icons.water_drop_rounded),
    HijriEvent(
      id: 'rajabStart',
      month: 7,
      day: 1,
      icon: Icons.nightlight_round,
    ),
    HijriEvent(id: 'isra', month: 7, day: 27, icon: Icons.auto_awesome_rounded),
    HijriEvent(
      id: 'midShaban',
      month: 8,
      day: 15,
      icon: Icons.nights_stay_rounded,
    ),
    HijriEvent(
      id: 'ramadanStart',
      month: 9,
      day: 1,
      icon: Icons.mosque_rounded,
    ),
    HijriEvent(id: 'laylatAlQadr', month: 9, day: 21, icon: Icons.star_rounded),
    HijriEvent(
      id: 'eidAlFitr',
      month: 10,
      day: 1,
      icon: Icons.celebration_rounded,
    ),
    HijriEvent(id: 'arafah', month: 12, day: 9, icon: Icons.wb_sunny_rounded),
    HijriEvent(
      id: 'eidAlAdha',
      month: 12,
      day: 10,
      icon: Icons.favorite_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    final initialH = HijriCalendar.now();
    _viewHijriYear = initialH.hYear;
    _viewHijriMonth = initialH.hMonth;
    _selectedHijriDay = initialH.hDay;
    final now = DateTime.now();
    _converterGregorian = DateTime(now.year, now.month, now.day);
    _converterHijriYear = initialH.hYear;
    _converterHijriMonth = initialH.hMonth;
    _converterHijriDay = initialH.hDay;
    _syncConverterFields();
    _loadPrefs();
  }

  @override
  void dispose() {
    _converterDayController.dispose();
    _converterMonthController.dispose();
    _converterYearController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final offset = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
    final adjustedH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: offset)),
    );

    setState(() {
      _showWhite = prefs.getBool('calendar_show_white') ?? true;
      _showEvents = prefs.getBool('calendar_show_events') ?? true;
      // بداية الأسبوع سبت/أحد فقط؛ قيمة مستعادة غريبة ترجع للسبت
      // بدل كسر منتقي الشرائح/محاذاة الشبكة.
      _weekStart = switch (prefs.getInt('calendar_week_start')) {
        DateTime.sunday => DateTime.sunday,
        _ => DateTime.saturday,
      };
      _hijriOffset = offset;
      _viewHijriYear = adjustedH.hYear;
      _viewHijriMonth = adjustedH.hMonth;
      _selectedHijriDay = adjustedH.hDay;
    });
  }

  Future<void> _updateHijriOffset(int newOffset) async {
    Haptics.selectionClick();
    final clamped = newOffset.clamp(-2, 2);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('hijri_day_offset', clamped);
    final adjustedH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: clamped)),
    );

    if (!mounted) return;
    setState(() {
      _hijriOffset = clamped;
      _viewHijriYear = adjustedH.hYear;
      _viewHijriMonth = adjustedH.hMonth;
      _selectedHijriDay = adjustedH.hDay;
    });
    await _resyncAllNotifications();
  }

  Future<void> _resyncAllNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    // نفس سلسلة البدائل في باقي الشاشات (saved ثم prayer القديم
    // ثم القاهرة) حتى لا تُعاد الجدولة على موقع غير المعروض.
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final params = prayerParamsFor(lat, lng);
    RafiqNotificationsService.instance.requestSyncInBackground(
      lat: lat,
      lng: lng,
      params: params,
    );
  }

  /// أقرب وقوع للمناسبة: العدّاد واليوم الميلادي المعروض من حساب
  /// واحد يحترم فرق الهلال، حتى لا يتناقضا عندما يكون الفرق غير صفر
  /// (كان العدّاد يقارن بيوم معدّل والعرض يعرض اليوم غير المعدّل).
  ({DateTime gregorian, int hijriYear, int daysUntil}) _nextOccurrence(
    HijriEvent event,
  ) {
    return HijriDates.nextOccurrence(
          today: DateTime.now(),
          offsetDays: _hijriOffset,
          month: event.month,
          day: event.day,
        ) ??
        (gregorian: DateTime.now(), hijriYear: 0, daysUntil: 0);
  }

  int _daysUntil(HijriEvent event) => _nextOccurrence(event).daysUntil;

  String _formatGregorian(AppLocalizations l10n, DateTime dt) =>
      l10n.hijriGregorianDate(
        dt.day,
        LocaleFormat.monthName(l10n, dt.month),
        dt.year,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final adjustedNow = DateTime.now().add(Duration(days: _hijriOffset));
    final todayH = HijriCalendar.fromDate(adjustedNow);
    final todayMonthName = LocaleFormat.hijriMonthName(
      l10n,
      todayH.hMonth.clamp(1, 12),
    );
    final sortedEvents = [..._events]
      ..sort((a, b) => _daysUntil(a).compareTo(_daysUntil(b)));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 58,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: 16,
            top: 6,
            bottom: 6,
          ),
          child: IconButton(
            tooltip: l10n.commonBack,
            style: IconButton.styleFrom(
              backgroundColor: _cardBg,
              side: BorderSide(color: _borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.calendarTitle,
              style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
            ),
            Container(
              width: 46,
              height: 4,
              margin: const EdgeInsets.only(top: 3),
              decoration: BoxDecoration(
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accent(context),
                ),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              end: 16,
              top: 6,
              bottom: 6,
            ),
            child: IconButton(
              tooltip: l10n.calendarSettings,
              style: IconButton.styleFrom(
                backgroundColor: _cardBg,
                side: BorderSide(color: _borderColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(
                Icons.settings_rounded,
                color: Color(0xFF8A6A3B),
                size: 20,
              ),
              onPressed: _openCalendarSettings,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 13),
            decoration: BoxDecoration(
              color: _isDark ? _innerBg : const Color(0xFFF3E7D2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD9BD8D).withValues(alpha: 0.33),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: const Color(0xFFD85412),
              unselectedLabelColor: thalabMuted(context),
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
              labelPadding: EdgeInsets.zero,
              dividerColor: Colors.transparent,
              padding: const EdgeInsets.all(4),
              tabs: [
                Tab(text: l10n.hijriTabEvents),
                Tab(text: l10n.hijriTabCalendar),
                Tab(text: l10n.hijriTabConverter),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildEventsList(todayH, todayMonthName, sortedEvents),
                _buildInteractiveCalendarTab(todayH),
                _buildConverterTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveCalendarPref(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) await prefs.setBool(key, value);
    if (value is int) await prefs.setInt(key, value);
  }

  void _openCalendarSettings() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.calendarSettings,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.calendar_view_week_rounded,
                  color: Color(0xFFB83A18),
                ),
                title: Text(l10n.calendarWeekStart),
                trailing: SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: DateTime.saturday,
                      label: Text(l10n.calendarWeekStartSaturday),
                    ),
                    ButtonSegment(
                      value: DateTime.sunday,
                      label: Text(l10n.calendarWeekStartSunday),
                    ),
                  ],
                  selected: {_weekStart},
                  onSelectionChanged: (sel) {
                    setState(() => _weekStart = sel.first);
                    setSheet(() {});
                    _saveCalendarPref('calendar_week_start', _weekStart);
                  },
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.nightlight_round,
                  color: Color(0xFFB83A18),
                ),
                title: Text(l10n.hijriOffsetLabel),
                subtitle: Text(
                  _hijriOffset == 0
                      ? l10n.hijriOffsetExact
                      : l10n.hijriOffsetValue(
                          _hijriOffset > 0 ? '+$_hijriOffset' : '$_hijriOffset',
                          _hijriOffset.abs(),
                        ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.hijriOffsetDecrease,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                      onPressed: () async {
                        await _updateHijriOffset(_hijriOffset - 1);
                        setSheet(() {});
                      },
                    ),
                    IconButton(
                      tooltip: l10n.hijriOffsetIncrease,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      onPressed: () async {
                        await _updateHijriOffset(_hijriOffset + 1);
                        setSheet(() {});
                      },
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.calendarShowWhiteDays),
                subtitle: Text(l10n.calendarShowWhiteDaysSub),
                value: _showWhite,
                onChanged: (v) {
                  setState(() => _showWhite = v);
                  setSheet(() {});
                  _saveCalendarPref('calendar_show_white', v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.calendarShowEvents),
                subtitle: Text(l10n.calendarShowEventsSub),
                value: _showEvents,
                onChanged: (v) {
                  setState(() => _showEvents = v);
                  setSheet(() {});
                  _saveCalendarPref('calendar_show_events', v);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.notifications_rounded,
                  color: Color(0xFFB83A18),
                ),
                title: Text(l10n.calendarEventNotifications),
                subtitle: Text(l10n.calendarEventNotificationsSub),
                trailing: Icon(thalabForwardChevron(context)),
                onTap: () {
                  Navigator.pop(ctx);
                  AppRoutes.pushNotifications(context, tab: 2);
                },
              ),
              const SizedBox(height: 8),
              Text(
                l10n.calendarNoPersonalNote,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: thalabMuted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openJumpMonth(HijriCalendar todayH) {
    final l10n = AppLocalizations.of(context);
    var year = _viewHijriYear;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.calendarJumpMonth,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: Icon(thalabBackChevron(context)),
                    onPressed: () => setSheet(() => year--),
                  ),
                  Text(
                    l10n.hijriMonthYear('', year).trim(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  IconButton(
                    icon: Icon(thalabForwardChevron(context)),
                    onPressed: () => setSheet(() => year++),
                  ),
                ],
              ),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.1,
                children: [
                  for (var m = 1; m <= 12; m++)
                    ChoiceChip(
                      label: Text(
                        LocaleFormat.hijriMonthName(l10n, m),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: year == _viewHijriYear && m == _viewHijriMonth,
                      selectedColor: ThalabPalette.accent(context),
                      labelStyle: TextStyle(
                        color: year == _viewHijriYear && m == _viewHijriMonth
                            ? ThalabPalette.onAccent(context)
                            : _textColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      onSelected: (_) {
                        setState(() {
                          _viewHijriYear = year;
                          _viewHijriMonth = m;
                          _selectedHijriDay = 1;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.today_rounded),
                      label: const SizedBox.shrink(),
                      onPressed: () {
                        setState(() {
                          _viewHijriYear = todayH.hYear;
                          _viewHijriMonth = todayH.hMonth;
                          _selectedHijriDay = todayH.hDay;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.nightlight_round),
                      label: Text(l10n.ramadanTitle),
                      onPressed: () {
                        setState(() {
                          _viewHijriYear = ramadanTargetYear(todayH);
                          _viewHijriMonth = ramadanMonth;
                          _selectedHijriDay = 1;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _dateShareText(
    AppLocalizations l10n,
    int hDay,
    int hMonth,
    int hYear,
    DateTime gregorian,
  ) =>
      '${l10n.rafiqHomeHijriDate(hDay, LocaleFormat.hijriMonthName(l10n, hMonth), hYear)}'
      ' • ${_formatGregorian(l10n, gregorian)}';

  void _openDayDetails(int hDay, DateTime gregorian) {
    final l10n = AppLocalizations.of(context);
    final monthName = LocaleFormat.hijriMonthName(l10n, _viewHijriMonth);
    final shareText = _dateShareText(
      l10n,
      hDay,
      _viewHijriMonth,
      _viewHijriYear,
      gregorian,
    );
    final events = _events
        .where((e) => e.month == _viewHijriMonth && e.day == hDay)
        .toList();
    // مواقيت اليوم تُحسب مرة واحدة قبل الورقة؛ إنشاء الـFuture
    // داخل build كان يعيد قراءة التفضيلات والحساب مع كل إعادة بناء.
    final prayerFuture = () async {
      final prefs = await SharedPreferences.getInstance();
      final lat =
          prefs.getDouble('saved_lat') ??
          prefs.getDouble('prayer_lat') ??
          30.0444;
      final lng =
          prefs.getDouble('saved_lng') ??
          prefs.getDouble('prayer_lng') ??
          31.2357;
      return PrayerTimes(
        Coordinates(lat, lng),
        DateComponents.from(gregorian),
        prayerParamsFor(lat, lng),
      );
    }();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.calendarDayDetails,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: thalabMuted(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${LocaleFormat.weekdayName(l10n, gregorian.weekday)} '
              '${l10n.rafiqHomeHijriDate(hDay, monthName, _viewHijriYear)}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            Text(
              _formatGregorian(l10n, gregorian),
              style: TextStyle(color: thalabMuted(context)),
            ),
            for (final ev in events)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  '${ev.titleFor(l10n)} — ${ev.descriptionFor(l10n)}',
                  style: const TextStyle(height: 1.55),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              l10n.calendarPrayerTimesDay,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            FutureBuilder<PrayerTimes>(
              future: prayerFuture,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final pt = snap.data!;
                final rows = [
                  (l10n.prayerFajr, pt.fajr),
                  (l10n.prayerSunrise, pt.sunrise),
                  (l10n.prayerDhuhr, pt.dhuhr),
                  (l10n.prayerAsr, pt.asr),
                  (l10n.prayerMaghrib, pt.maghrib),
                  (l10n.prayerIsha, pt.isha),
                ];
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (name, time) in rows)
                      Container(
                        width: 100,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _innerBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: thalabMuted(context),
                              ),
                            ),
                            Text(
                              MaterialLocalizations.of(
                                context,
                              ).formatTimeOfDay(TimeOfDay.fromDateTime(time)),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              l10n.calendarPrayerTimesNote,
              style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 12),
            if (gregorian.weekday == DateTime.friday)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.menu_book_rounded,
                  color: Color(0xFFB83A18),
                ),
                title: Text(l10n.calendarKahf),
                subtitle: Text(l10n.calendarKahfSub),
                trailing: Icon(thalabForwardChevron(context)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => QuranScreen(
                        initialPage: quran.getSurahPages(18).first,
                      ),
                    ),
                  );
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.nights_stay_rounded,
                color: Color(0xFFB83A18),
              ),
              title: Text(l10n.adhkarCatMasaaTitle),
              subtitle: Text(l10n.calendarEveningAdhkarSub),
              trailing: Icon(thalabForwardChevron(context)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        const AdhkarHubScreen(initialCategoryKey: 'masaa'),
                  ),
                );
              },
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.share_rounded),
                    label: Text(l10n.calendarShareDate),
                    onPressed: () => Share.share(shareText),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(l10n.calendarCopyDate),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: shareText));
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(l10n.calendarDateCopied)),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openEventDetails(HijriEvent event) {
    final l10n = AppLocalizations.of(context);
    final occ = _nextOccurrence(event);
    final shareText = _dateShareText(
      l10n,
      event.day,
      event.month,
      occ.hijriYear,
      occ.gregorian,
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              event.icon,
              color: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
              size: 34,
            ),
            const SizedBox(height: 10),
            Text(
              event.titleFor(l10n),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(shareText, style: TextStyle(color: thalabMuted(context))),
            Text(
              occ.daysUntil == 0
                  ? l10n.ramadanToday
                  : l10n.hijriAfterDays(occ.daysUntil),
              style: const TextStyle(
                color: Color(0xFFB83A18),
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              event.descriptionFor(l10n),
              style: const TextStyle(height: 1.6),
            ),
            const SizedBox(height: 6),
            Text(
              event.virtueFor(l10n),
              style: TextStyle(height: 1.6, color: thalabMuted(context)),
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.notifications_rounded,
                color: Color(0xFFB83A18),
              ),
              title: Text(l10n.calendarEventNotifications),
              subtitle: Text(l10n.calendarEventNotificationsSub),
              trailing: Icon(thalabForwardChevron(context)),
              onTap: () {
                Navigator.pop(ctx);
                AppRoutes.pushNotifications(context, tab: 2);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.calendar_month_rounded,
                color: Color(0xFFB83A18),
              ),
              title: Text(l10n.calendarShowInCalendar),
              trailing: Icon(thalabForwardChevron(context)),
              onTap: () {
                setState(() {
                  _viewHijriYear = occ.hijriYear;
                  _viewHijriMonth = event.month;
                  _selectedHijriDay = event.day;
                });
                _tabController.animateTo(1);
                Navigator.pop(ctx);
              },
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.share_rounded),
                    label: Text(l10n.commonShare),
                    onPressed: () =>
                        Share.share('${event.titleFor(l10n)}\n$shareText'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(l10n.calendarCopyDate),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: shareText));
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(l10n.calendarDateCopied)),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              l10n.calendarMoonSightingNote,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: thalabMuted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventsList(
    HijriCalendar todayH,
    String todayMonthName,
    List<HijriEvent> sortedEvents,
  ) {
    final gToday = DateTime.now();
    final isWhiteDay =
        todayH.hDay == 13 || todayH.hDay == 14 || todayH.hDay == 15;
    final isMonOrThu =
        gToday.weekday == DateTime.monday ||
        gToday.weekday == DateTime.thursday;

    final white = HijriDates.whiteDays(
      hijriYear: todayH.hYear,
      hijriMonth: todayH.hMonth,
      hijriDay: todayH.hDay,
    );
    final daysToWhiteDays = white.daysUntilStart;
    final l10n = AppLocalizations.of(context);
    final whiteMonthName = LocaleFormat.hijriMonthName(
      l10n,
      white.startMonth.clamp(1, 12),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF3E4636), Color(0xFF5F6B52)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF3E4636).withValues(alpha: 0.25),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.nightlight_round,
                          color: Color(0xFFD59A2A),
                          size: 30,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            l10n.hijriTodayTitle,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _formatGregorian(l10n, gToday),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l10n.rafiqHomeHijriDate(
                  todayH.hDay,
                  todayMonthName,
                  todayH.hYear,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        l10n.hijriOffsetLabel,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _OffsetStepBtn(
                          icon: Icons.remove_rounded,
                          label: AppLocalizations.of(context)
                              .hijriOffsetDecrease,
                          onTap: () => _updateHijriOffset(_hijriOffset - 1),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            _hijriOffset == 0
                                ? l10n.hijriOffsetExact
                                : l10n.hijriOffsetValue(
                                    _hijriOffset > 0
                                        ? '+$_hijriOffset'
                                        : '$_hijriOffset',
                                    _hijriOffset.abs(),
                                  ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        _OffsetStepBtn(
                          icon: Icons.add_rounded,
                          label: AppLocalizations.of(context)
                              .hijriOffsetIncrease,
                          onTap: () => _updateHijriOffset(_hijriOffset + 1),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: ThalabPalette.accent(context).withValues(alpha: 0.35),
              width: 1.3,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.brightness_3_rounded,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isWhiteDay
                          ? l10n.hijriWhiteDaysToday(
                              todayH.hDay,
                              todayMonthName,
                            )
                          : l10n.hijriWhiteDaysUpcoming(whiteMonthName),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isMonOrThu
                          ? l10n.hijriFastMonThu
                          : l10n.hijriFastThreeDays,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  daysToWhiteDays == 0
                      ? l10n.hijriNow
                      : l10n.hijriAfterDays(daysToWhiteDays),
                  style: TextStyle(
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accent(context),
                    ),
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 8, start: 4),
          child: Text(
            l10n.hijriUpcomingEvents,
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
          ),
        ),
        ...sortedEvents.map((event) {
          final occurrence = _nextOccurrence(event);
          final daysLeft = occurrence.daysUntil;
          final isToday = daysLeft == 0;
          final badgeText = isToday
              ? l10n.ramadanToday
              : l10n.hijriAfterDays(daysLeft);
          final eventMonthName = LocaleFormat.hijriMonthName(
            l10n,
            event.month.clamp(1, 12),
          );
          final gTarget = occurrence.gregorian;

          return InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _openEventDetails(event),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isToday
                    ? ThalabPalette.accent(context).withValues(alpha: 0.08)
                    : _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isToday
                      ? ThalabPalette.readable(
                          context,
                          ThalabPalette.accent(context),
                        )
                      : _borderColor,
                  width: isToday ? 1.8 : 1.3,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: ThalabPalette.accent(context)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          event.icon,
                          color: ThalabPalette.readable(
                            context,
                            ThalabPalette.accent(context),
                          ),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.titleFor(l10n),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              l10n.hijriEventDateLine(
                                event.day,
                                eventMonthName,
                                _formatGregorian(l10n, gTarget),
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                color: thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isToday
                              ? ThalabPalette.readable(
                                  context,
                                  ThalabPalette.accent(context),
                                )
                              : (_isDark
                                    ? const Color(0xFF5F6B52)
                                          .withValues(alpha: 0.35)
                                    : const Color(0xFF3E4636)
                                          .withValues(alpha: 0.1)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            color: isToday
                                ? Colors.white
                                : (_isDark
                                      ? const Color(0xFFC9D2BC)
                                      : const Color(0xFF3E4636)),
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    event.descriptionFor(l10n),
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _innerBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      event.virtueFor(l10n),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        _buildSourceNote(),
      ],
    );
  }

  /// ملحوظة مصدر صادقة: جدول أم القرى لا رصد محلي، مع إمكان ضبط الفرق.
  Widget _buildSourceNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: thalabMuted(context),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppLocalizations.of(context).hijriSourceNote,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: thalabMuted(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveCalendarTab(HijriCalendar todayH) {
    final l10n = AppLocalizations.of(context);
    final monthName = LocaleFormat.hijriMonthName(
      l10n,
      _viewHijriMonth.clamp(1, 12),
    );
    final daysInMonth = HijriCalendar().getDaysInMonth(
      _viewHijriYear,
      _viewHijriMonth,
    );
    // أول يوم معروض بعد إزاحة الرؤية، حتى تصطف الأعمدة مع أيام الأسبوع.
    final firstDayGregorian = HijriCalendar()
        .hijriToGregorian(_viewHijriYear, _viewHijriMonth, 1)
        .subtract(Duration(days: _hijriOffset));
    final int startOffset = (firstDayGregorian.weekday - _weekStart + 7) % 7;
    final selectedDaySafe = (_selectedHijriDay ?? 1).clamp(1, daysInMonth);
    final selectedGregorian = HijriCalendar()
        .hijriToGregorian(_viewHijriYear, _viewHijriMonth, selectedDaySafe)
        .subtract(Duration(days: _hijriOffset));
    final matchingEvents = _events
        .where((e) => e.month == _viewHijriMonth && e.day == selectedDaySafe)
        .toList();
    final gToday = DateTime.now();
    final nextMonth = _viewHijriMonth == 12 ? 1 : _viewHijriMonth + 1;
    final daysToNextMonth = daysInMonth - selectedDaySafe;

    Widget segButton(bool gregorian, String label) {
      final selected = _gregorianMode == gregorian;
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () {
            Haptics.selectionClick();
            setState(() => _gregorianMode = gregorian);
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? ThalabPalette.accent(context)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Center(
              child: Text(
                selected ? '$label ✓' : label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? ThalabPalette.onAccent(context)
                      : thalabMuted(context),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget arrowButton(IconData icon, String tooltip, VoidCallback onTap) {
      return IconButton(
        tooltip: tooltip,
        style: IconButton.styleFrom(
          backgroundColor: _cardBg,
          side: BorderSide(color: _borderColor),
          shape: const CircleBorder(),
          fixedSize: const Size(38, 38),
          minimumSize: const Size(48, 48),
        ),
        icon: Icon(icon, color: const Color(0xFFD85412), size: 20),
        onPressed: onTap,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE4CFA6).withValues(alpha: 0.33),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.hijriTodayTitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: thalabMuted(context),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '${LocaleFormat.weekdayName(l10n, gToday.weekday)} '
                        '${l10n.rafiqHomeHijriDate(todayH.hDay, LocaleFormat.hijriMonthName(l10n, todayH.hMonth), todayH.hYear)}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      _formatGregorian(l10n, gToday),
                      style: TextStyle(
                        fontSize: 13,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF2E4A3E), Color(0xFF17352A)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: const Icon(
                  Icons.nightlight_round,
                  color: Color(0xFFF6DFAE),
                  size: 27,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        Center(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _isDark ? _innerBg : const Color(0xFFF3E7D2),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                segButton(false, l10n.calendarHijriMode),
                segButton(true, l10n.calendarGregorianMode),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            arrowButton(thalabBackChevron(context), l10n.hijriPrevMonth, () {
              setState(() {
                if (_viewHijriMonth == 1) {
                  _viewHijriMonth = 12;
                  _viewHijriYear--;
                } else {
                  _viewHijriMonth--;
                }
                _selectedHijriDay = 1;
              });
            }),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openJumpMonth(todayH),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(
                  children: [
                    Text(
                      _gregorianMode
                          ? l10n.calendarGregorianMonthYear(
                              LocaleFormat.monthName(
                                l10n,
                                firstDayGregorian.month,
                              ),
                              firstDayGregorian.year,
                            )
                          : l10n.hijriMonthYear(monthName, _viewHijriYear),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      _gregorianMode
                          ? l10n.hijriMonthYear(monthName, _viewHijriYear)
                          : l10n.hijriCorrespondsMonth(
                              LocaleFormat.monthName(
                                l10n,
                                firstDayGregorian.month,
                              ),
                              firstDayGregorian.year,
                            ),
                      style: TextStyle(
                        fontSize: 12,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            arrowButton(thalabForwardChevron(context), l10n.hijriNextMonth, () {
              setState(() {
                if (_viewHijriMonth == 12) {
                  _viewHijriMonth = 1;
                  _viewHijriYear++;
                } else {
                  _viewHijriMonth++;
                }
                _selectedHijriDay = 1;
              });
            }),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(9, 12, 9, 10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE4CFA6).withValues(alpha: 0.25),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Text(
                            LocaleFormat.weekdayName(
                              l10n,
                              (_weekStart - 1 + i) % 7 + 1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: thalabMuted(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: startOffset + daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                  childAspectRatio: 0.88,
                ),
                itemBuilder: (context, index) {
                  if (index < startOffset) return const SizedBox.shrink();
                  final hDay = index - startOffset + 1;
                  final gDate = HijriCalendar()
                      .hijriToGregorian(_viewHijriYear, _viewHijriMonth, hDay)
                      .subtract(Duration(days: _hijriOffset));
                  final isToday =
                      _viewHijriYear == todayH.hYear &&
                      _viewHijriMonth == todayH.hMonth &&
                      hDay == todayH.hDay;
                  final isSelected = hDay == selectedDaySafe;
                  final isWhite =
                      _showWhite && (hDay == 13 || hDay == 14 || hDay == 15);
                  final isFriday = gDate.weekday == DateTime.friday;
                  final hasEvent =
                      _showEvents &&
                      _events.any(
                        (e) => e.month == _viewHijriMonth && e.day == hDay,
                      );
                  final cellLabel =
                      l10n.hijriCellSemantic(
                        hDay,
                        monthName,
                        _viewHijriYear,
                        _formatGregorian(l10n, gDate),
                      ) +
                      (isToday ? l10n.hijriCellTodaySuffix : '') +
                      (hasEvent ? l10n.hijriCellEventSuffix : '') +
                      (isWhite ? l10n.hijriCellWhiteSuffix : '');
                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: cellLabel,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Haptics.selectionClick();
                        setState(() => _selectedHijriDay = hDay);
                        _openDayDetails(hDay, gDate);
                      },
                      child: AnimatedContainer(
                        duration: ThalabMotion.effective(
                          context,
                          const Duration(milliseconds: 220),
                        ),
                        curve: Curves.easeOut,
                        decoration: BoxDecoration(
                          color: isToday
                              ? ThalabPalette.accent(context)
                              : isFriday
                              ? ThalabPalette.sage.withValues(
                                  alpha: _isDark ? 0.30 : 0.16,
                                )
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected && !isToday
                                ? const Color(0xFFD85412)
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _gregorianMode ? '${gDate.day}' : '$hDay',
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                color: isToday
                                    ? ThalabPalette.onAccent(context)
                                    : _textColor,
                              ),
                            ),
                            Text(
                              _gregorianMode ? '$hDay' : '${gDate.day}',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: isToday
                                    ? ThalabPalette.onAccent(context)
                                          .withValues(alpha: 0.85)
                                    : thalabMuted(context),
                              ),
                            ),
                            SizedBox(
                              height: 7,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (isWhite)
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFC9A24B),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  if (isWhite && hasEvent)
                                    const SizedBox(width: 3),
                                  if (hasEvent)
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF4C7A57),
                                        shape: BoxShape.circle,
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
                },
              ),
              Container(
                margin: const EdgeInsets.only(top: 9),
                padding: const EdgeInsets.only(top: 9),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: _isDark ? _borderColor : const Color(0xFFF3E7D2),
                    ),
                  ),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    _LegendDot(
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accent(context),
                      ),
                      label: l10n.ramadanToday,
                    ),
                    _LegendDot(
                      color: const Color(0xFFC9A24B),
                      label: l10n.hijriLegendWhiteDays,
                    ),
                    _LegendDot(
                      color: const Color(0xFF4C7A57),
                      label: l10n.hijriLegendEvent,
                    ),
                    _LegendDot(
                      color: ThalabPalette.sage.withValues(
                        alpha: _isDark ? 0.55 : 0.35,
                      ),
                      label: l10n.calendarFriday,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.rafiqHomeHijriDate(
                      selectedDaySafe,
                      monthName,
                      _viewHijriYear,
                    ),
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${LocaleFormat.weekdayName(l10n, selectedGregorian.weekday)} '
                    '${_formatGregorian(l10n, selectedGregorian)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                matchingEvents.isNotEmpty
                    ? '${matchingEvents.first.titleFor(l10n)} — '
                          '${matchingEvents.first.descriptionFor(l10n)}'
                    : (selectedDaySafe == 13 ||
                          selectedDaySafe == 14 ||
                          selectedDaySafe == 15)
                    ? l10n.hijriSelectedWhiteDay
                    : l10n.hijriSelectedOrdinaryDay,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.7,
                  color: thalabMuted(context),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _CalendarChip(
                    label: l10n.calendarMoonPhase(
                      _moonPhaseName(l10n, selectedDaySafe),
                    ),
                  ),
                  _CalendarChip(
                    label: daysToNextMonth == 0
                        ? l10n.calendarLastDayOfMonth
                        : l10n.calendarDaysToNextMonth(
                            LocaleFormat.hijriMonthName(l10n, nextMonth),
                            daysToNextMonth,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _moonPhaseName(AppLocalizations l10n, int day) => switch (day) {
    <= 2 => l10n.calendarMoonCrescent,
    <= 6 => l10n.calendarMoonWaxingCrescent,
    <= 9 => l10n.calendarMoonFirstQuarter,
    <= 13 => l10n.calendarMoonWaxingGibbous,
    <= 16 => l10n.calendarMoonFull,
    <= 20 => l10n.calendarMoonWaningGibbous,
    <= 23 => l10n.calendarMoonLastQuarter,
    <= 27 => l10n.calendarMoonWaningCrescent,
    _ => l10n.calendarMoonNew,
  };

  void _syncConverterFields() {
    if (_convertFromGregorian) {
      _converterDayController.text = '${_converterGregorian.day}';
      _converterMonthController.text = '${_converterGregorian.month}';
      _converterYearController.text = '${_converterGregorian.year}';
    } else {
      _converterDayController.text = '$_converterHijriDay';
      _converterMonthController.text = '$_converterHijriMonth';
      _converterYearController.text = '$_converterHijriYear';
    }
  }

  void _setConverterDirection(bool fromGregorian) {
    if (_convertFromGregorian == fromGregorian) return;
    Haptics.selectionClick();
    setState(() {
      _convertFromGregorian = fromGregorian;
      _syncConverterFields();
    });
  }

  /// محوّل ميلادي ⇄ هجري بجدول أم القرى كما هو، دون فرق الهلال
  /// اليدوي (ومذكور ذلك صراحة في الواجهة).
  Widget _buildConverterTab() {
    final l10n = AppLocalizations.of(context);
    String formatHijri(int y, int m, int d) =>
        l10n.rafiqHomeHijriDate(d, LocaleFormat.hijriMonthName(l10n, m), y);

    final day = int.tryParse(_converterDayController.text.trim());
    final month = int.tryParse(_converterMonthController.text.trim());
    final year = int.tryParse(_converterYearController.text.trim());
    String? resultMain;
    String? resultSub;
    var valid = day != null && month != null && year != null;
    if (valid && _convertFromGregorian) {
      final date = DateTime(year, month, day);
      valid = date.year == year && date.month == month && date.day == day;
      final h = valid ? HijriDates.gregorianToHijri(date) : null;
      if (h != null) {
        resultMain =
            '${LocaleFormat.weekdayName(l10n, date.weekday)} ${formatHijri(h.year, h.month, h.day)}';
        resultSub = l10n.calendarConverterCorresponds(
          '${LocaleFormat.weekdayName(l10n, date.weekday)} ${_formatGregorian(l10n, date)}',
        );
      } else {
        valid = false;
      }
    } else if (valid) {
      final length = HijriDates.daysInMonth(year, month);
      valid = length != null && day >= 1 && day <= length;
      final g = valid ? HijriDates.hijriToGregorian(year, month, day) : null;
      if (g != null) {
        resultMain =
            '${LocaleFormat.weekdayName(l10n, g.weekday)} ${_formatGregorian(l10n, g)}';
        resultSub = l10n.calendarConverterCorresponds(
          formatHijri(year, month, day),
        );
      } else {
        valid = false;
      }
    }

    Widget dirButton(bool fromGregorian, String label) {
      final selected = _convertFromGregorian == fromGregorian;
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => _setConverterDirection(fromGregorian),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? ThalabPalette.accent(context)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? ThalabPalette.onAccent(context)
                      : thalabMuted(context),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget field(String label, TextEditingController controller, int flex) {
      return Expanded(
        flex: flex,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 2, bottom: 6),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: thalabMuted(context),
                ),
              ),
            ),
            SizedBox(
              height: 54,
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: _cardBg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide(
                      color: _isDark ? _borderColor : const Color(0xFFEAD9BD),
                      width: 1.5,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(
                      color: Color(0xFFF36B21),
                      width: 1.5,
                    ),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _isDark ? _innerBg : const Color(0xFFF3E7D2),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                dirButton(false, l10n.calendarConverterFromHijri),
                dirButton(true, l10n.calendarConverterFromGregorian),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            field(l10n.hijriConverterDay, _converterDayController, 20),
            const SizedBox(width: 9),
            field(l10n.calendarConverterMonth, _converterMonthController, 25),
            const SizedBox(width: 9),
            field(
              _convertFromGregorian
                  ? l10n.calendarConverterGregorianYear
                  : l10n.hijriConverterYear,
              _converterYearController,
              31,
            ),
          ],
        ),
        const SizedBox(height: 15),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          onPressed: () {
            Haptics.selectionClick();
            setState(() {});
            if (!valid) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.calendarConverterInvalid)),
              );
            }
          },
          child: Text(l10n.calendarConverterConvert),
        ),
        const SizedBox(height: 15),
        Semantics(
          liveRegion: true,
          label: l10n.hijriConverterResult(resultMain ?? '—'),
          child: AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            child: Container(
              key: ValueKey(resultMain),
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2E5A45), Color(0xFF17352A)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Text(
                    l10n.calendarConverterResultLabel,
                    style: const TextStyle(
                      color: Color(0xFFCFE3D4),
                      fontSize: 12.5,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      resultMain ?? '—',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        height: 1.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (resultSub != null)
                    Text(
                      resultSub,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFE8F2E9),
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 13),
          child: Text(
            l10n.calendarConverterNote,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.8,
              color: thalabMuted(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _OffsetStepBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _OffsetStepBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          // منطقة لمس 48 رغم صغر الأيقونة بصريًا (مرحلة 5: كانت 40).
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.white, size: 16),
        ),
      ),
    );
  }
}

class _CalendarChip extends StatelessWidget {
  final String label;
  const _CalendarChip({required this.label});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: dark ? ThalabPalette.nightCard : const Color(0xFFFDF3E2),
        border: Border.all(
          color: dark ? ThalabTheme.darkBorder : const Color(0xFFF0DFC2),
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, color: thalabMuted(context)),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: thalabMuted(context)),
        ),
      ],
    );
  }
}
