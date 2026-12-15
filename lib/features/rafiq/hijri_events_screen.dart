// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import '../../core/app_routes.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/haptics.dart';

import 'package:hijri/hijri_calendar.dart';

import '../../core/prayer_calc.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/hijri_dates.dart';
import '../../core/locale_format.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../core/ui_kit.dart';
import '../../core/rafiq_notifications_service.dart';
import 'hijri_personal_screen.dart';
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
  const HijriEventsScreen({super.key, this.initialTab = 0});

  @override
  State<HijriEventsScreen> createState() => _HijriEventsScreenState();
}

class _HijriEventsScreenState extends State<HijriEventsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _hijriOffset = 0;

  late int _viewHijriYear;
  late int _viewHijriMonth;
  int? _selectedHijriDay;

  // حالة المحوّل: اتجاه التحويل والتاريخان المختاران في كل اتجاه.
  bool _convertFromGregorian = true;
  late DateTime _converterGregorian;
  late int _converterHijriYear;
  late int _converterHijriMonth;
  late int _converterHijriDay;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  static const List<HijriEvent> _events = [
    HijriEvent(
      id: 'newYear',
      month: 1,
      day: 1,
      icon: Icons.nights_stay_rounded,
    ),
    HijriEvent(id: 'ashura', month: 1, day: 10, icon: Icons.water_drop_rounded),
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
    _loadPrefs();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final offset = prefs.getInt('hijri_day_offset') ?? 0;
    final adjustedH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: offset)),
    );

    setState(() {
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
    final lat = prefs.getDouble('saved_lat') ?? 30.0444;
    final lng = prefs.getDouble('saved_lng') ?? 31.2357;
    final params = prayerParamsFor(lat, lng);
    await RafiqNotificationsService.instance.syncAllScheduledNotifications(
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
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF211E1A)
          : const Color(0xFFFFF7ED),
      appBar: AppBar(title: Text(l10n.hijriTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Semantics(
              button: true,
              label: l10n.ramadanTitle,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => AppRoutes.push(context, AppRoute.ramadanMode),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB83A18), Color(0xFFF18A3C)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const FoxMascot(
                        size: 42,
                        mood: FoxMood.praying,
                        showBadge: false,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.ramadanTitle,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              todayH.hMonth == ramadanMonth
                                  ? l10n.hijriRamadanBannerIn(todayH.hDay)
                                  : l10n.hijriRamadanBannerBefore(
                                      ramadanDaysUntil(todayH, _hijriOffset),
                                    ),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white70,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // «تقويمي الهجري الشخصي» مدمج داخل التقويم: المناسبات
          // العامة في التبويبات تحت، والشخصية من هنا. مدخله في سجل
          // المزيد رابط عميق للبحث/المفضلة فقط (parentId: calendar).
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Semantics(
              button: true,
              label:
                  '${l10n.hijriPersonalTitle}${l10n.commonSemanticSeparator}${l10n.moreToolHijriPersonalSubtitle}',
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const HijriPersonalScreen(),
                  ),
                ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.event_rounded,
                          color: Color(0xFF5F6B52), size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.hijriPersonalTitle,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(l10n.moreToolHijriPersonalSubtitle,
                                style: TextStyle(
                                    color: _textColor.withValues(alpha: 0.65),
                                    fontSize: 12)),
                          ],
                        ),
                      ),
                      Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        color: _textColor.withValues(alpha: 0.5),
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _borderColor),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: const Color(0xFFB83A18),
                borderRadius: BorderRadius.circular(14),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: _textColor,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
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

  Widget _buildEventsList(
    HijriCalendar todayH,
    String todayMonthName,
    List<HijriEvent> sortedEvents,
  ) {
    final gToday = DateTime.now();
    final isWhiteDay =
        todayH.hDay == 13 || todayH.hDay == 14 || todayH.hDay == 15;
    final isMonOrThu = gToday.weekday == DateTime.monday ||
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
                        FoxMascot(
                          size: 34,
                          mood: isWhiteDay ? FoxMood.happy : FoxMood.praying,
                          showBadge: false,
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
                          label:
                              AppLocalizations.of(context).hijriOffsetDecrease,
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
                          label:
                              AppLocalizations.of(context).hijriOffsetIncrease,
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
              color: const Color(0xFFB83A18).withValues(alpha: 0.35),
              width: 1.3,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFB83A18).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.brightness_3_rounded,
                  color: const Color(0xFFB83A18),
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
                  color: const Color(0xFFB83A18).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  daysToWhiteDays == 0
                      ? l10n.hijriNow
                      : l10n.hijriAfterDays(daysToWhiteDays),
                  style: TextStyle(
                    color: const Color(0xFFB83A18),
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
          final badgeText =
              isToday ? l10n.ramadanToday : l10n.hijriAfterDays(daysLeft);
          final eventMonthName = LocaleFormat.hijriMonthName(
            l10n,
            event.month.clamp(1, 12),
          );
          final gTarget = occurrence.gregorian;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isToday
                  ? const Color(0xFFB83A18).withValues(alpha: 0.08)
                  : _cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isToday ? const Color(0xFFB83A18) : _borderColor,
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
                        color: const Color(0xFFB83A18).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        event.icon,
                        color: const Color(0xFFB83A18),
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
                            ? const Color(0xFFB83A18)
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
    final firstDayGregorian = HijriCalendar().hijriToGregorian(
      _viewHijriYear,
      _viewHijriMonth,
      1,
    );
    final int startOffset = (firstDayGregorian.weekday % 7 + 1) % 7;

    final selectedDaySafe = (_selectedHijriDay ?? 1).clamp(1, daysInMonth);
    final selectedGregorian = HijriCalendar()
        .hijriToGregorian(_viewHijriYear, _viewHijriMonth, selectedDaySafe)
        .subtract(Duration(days: _hijriOffset));

    final matchingEvents = _events
        .where((e) => e.month == _viewHijriMonth && e.day == selectedDaySafe)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor, width: 1.3),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: AppLocalizations.of(context).hijriPrevMonth,
                icon: Icon(
                  Icons.chevron_right_rounded,
                  color: const Color(0xFFB83A18),
                  textDirection: TextDirection.ltr,
                ),
                onPressed: () {
                  setState(() {
                    if (_viewHijriMonth == 1) {
                      _viewHijriMonth = 12;
                      _viewHijriYear--;
                    } else {
                      _viewHijriMonth--;
                    }
                    _selectedHijriDay = 1;
                  });
                },
              ),
              Column(
                children: [
                  Text(
                    l10n.hijriMonthYear(monthName, _viewHijriYear),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    l10n.hijriCorrespondsMonth(
                      LocaleFormat.monthName(l10n, firstDayGregorian.month),
                      firstDayGregorian.year,
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: thalabMuted(context),
                    ),
                  ),
                  if (!(_viewHijriYear == todayH.hYear &&
                      _viewHijriMonth == todayH.hMonth))
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () {
                        Haptics.selectionClick();
                        setState(() {
                          _viewHijriYear = todayH.hYear;
                          _viewHijriMonth = todayH.hMonth;
                          _selectedHijriDay = todayH.hDay;
                        });
                      },
                      child: Text(
                        AppLocalizations.of(context).hijriBackToToday,
                        style: TextStyle(
                          fontSize: 12,
                          color: const Color(0xFFB83A18),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              IconButton(
                tooltip: AppLocalizations.of(context).hijriNextMonth,
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: const Color(0xFFB83A18),
                  textDirection: TextDirection.ltr,
                ),
                onPressed: () {
                  setState(() {
                    if (_viewHijriMonth == 12) {
                      _viewHijriMonth = 1;
                      _viewHijriYear++;
                    } else {
                      _viewHijriMonth++;
                    }
                    _selectedHijriDay = 1;
                  });
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _borderColor, width: 1.3),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  for (final weekday in const [
                    DateTime.saturday,
                    DateTime.sunday,
                    DateTime.monday,
                    DateTime.tuesday,
                    DateTime.wednesday,
                    DateTime.thursday,
                    DateTime.friday,
                  ])
                    LocaleFormat.weekdayName(l10n, weekday),
                ]
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: thalabMuted(context),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: startOffset + daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.88,
                ),
                itemBuilder: (context, index) {
                  if (index < startOffset) return const SizedBox.shrink();
                  final hDay = index - startOffset + 1;
                  final gDate = HijriCalendar()
                      .hijriToGregorian(_viewHijriYear, _viewHijriMonth, hDay)
                      .subtract(Duration(days: _hijriOffset));

                  final isToday = _viewHijriYear == todayH.hYear &&
                      _viewHijriMonth == todayH.hMonth &&
                      hDay == todayH.hDay;
                  final isSelected = hDay == selectedDaySafe;
                  final isWhite = hDay == 13 || hDay == 14 || hDay == 15;
                  final hasEvent = _events.any(
                    (e) => e.month == _viewHijriMonth && e.day == hDay,
                  );

                  // تسمية قارئ شاشة كاملة للخلية بدل رقمين مجردين.
                  final cellLabel = l10n.hijriCellSemantic(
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
                      },
                      child: AnimatedContainer(
                        duration: ThalabMotion.effective(
                          context,
                          const Duration(milliseconds: 220),
                        ),
                        curve: Curves.easeOut,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFB83A18)
                              : isToday
                                  ? const Color(0xFF3E4636)
                                      .withValues(alpha: _isDark ? 0.45 : 0.14)
                                  : isWhite
                                      ? const Color(0xFFB83A18)
                                          .withValues(alpha: 0.1)
                                      : _innerBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isToday
                                ? (_isDark
                                    ? const Color(0xFF9AA88C)
                                    : const Color(0xFF3E4636))
                                : hasEvent
                                    ? const Color(0xFFB83A18)
                                    : Colors.transparent,
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$hDay',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: isSelected ? Colors.white : _textColor,
                              ),
                            ),
                            Text(
                              '${gDate.day}',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: isSelected
                                    ? Colors.white70
                                    : thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _LegendDot(
                    color: _isDark
                        ? const Color(0xFF9AA88C)
                        : const Color(0xFF3E4636),
                    label: l10n.ramadanToday,
                  ),
                  _LegendDot(
                    color: const Color(0xFFB83A18).withValues(alpha: 0.35),
                    label: l10n.hijriLegendWhiteDays,
                  ),
                  _LegendDot(
                    color: const Color(0xFFB83A18),
                    label: l10n.hijriLegendEvent,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor, width: 1.3),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.rafiqHomeHijriDate(
                      selectedDaySafe,
                      monthName,
                      _viewHijriYear,
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _formatGregorian(l10n, selectedGregorian),
                    style: TextStyle(
                      color: const Color(0xFFB83A18),
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (matchingEvents.isNotEmpty)
                ...matchingEvents.map(
                  (ev) => Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB83A18).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ev.titleFor(l10n),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFB83A18),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ev.descriptionFor(l10n),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                )
              else if (selectedDaySafe == 13 ||
                  selectedDaySafe == 14 ||
                  selectedDaySafe == 15)
                Text(
                  l10n.hijriSelectedWhiteDay,
                  style: TextStyle(
                    fontSize: 13,
                    color: const Color(0xFFB83A18),
                    fontWeight: FontWeight.bold,
                  ),
                )
              else
                Text(
                  l10n.hijriSelectedOrdinaryDay,
                  style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// محوّل ميلادي ⇄ هجري بجدول أم القرى كما هو، دون فرق الهلال
  /// اليدوي (ومذكور ذلك صراحة في الواجهة). منتقي التاريخ الميلادي
  /// محدود بنطاق الجدول، وقوائم الهجري لا تعرض يومًا غير موجود.
  Widget _buildConverterTab() {
    final l10n = AppLocalizations.of(context);

    String formatHijri(int y, int m, int d) =>
        l10n.rafiqHomeHijriDate(d, LocaleFormat.hijriMonthName(l10n, m), y);
    String formatGregorian(DateTime dt) => _formatGregorian(l10n, dt);

    final String resultText;
    final String resultWeekday;
    if (_convertFromGregorian) {
      final h = HijriDates.gregorianToHijri(_converterGregorian);
      resultText = h == null ? '—' : formatHijri(h.year, h.month, h.day);
      resultWeekday = LocaleFormat.weekdayName(
        l10n,
        _converterGregorian.weekday,
      );
    } else {
      final g = HijriDates.hijriToGregorian(
        _converterHijriYear,
        _converterHijriMonth,
        _converterHijriDay,
      );
      resultText = g == null ? '—' : formatGregorian(g);
      resultWeekday =
          g == null ? '' : LocaleFormat.weekdayName(l10n, g.weekday);
    }

    final daysInConverterMonth =
        HijriDates.daysInMonth(_converterHijriYear, _converterHijriMonth) ?? 30;

    InputDecoration dropdownDecoration(String label) => InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor, width: 1.3),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: true,
                    label: Text(l10n.hijriConverterGregorianToHijri),
                    icon: const Icon(Icons.calendar_month_rounded),
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text(l10n.hijriConverterHijriToGregorian),
                    icon: const Icon(Icons.nights_stay_rounded),
                  ),
                ],
                selected: {_convertFromGregorian},
                onSelectionChanged: (selection) {
                  Haptics.selectionClick();
                  setState(() => _convertFromGregorian = selection.first);
                },
              ),
              const SizedBox(height: 16),
              if (_convertFromGregorian)
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_rounded),
                  label: Text(
                    '${l10n.hijriConverterPickGregorian}: '
                    '${formatGregorian(_converterGregorian)}',
                  ),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _converterGregorian,
                      firstDate: HijriDates.minGregorian,
                      lastDate: HijriDates.maxGregorian,
                    );
                    if (picked != null && mounted) {
                      setState(() => _converterGregorian = picked);
                    }
                  },
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _converterHijriDay.clamp(
                          1,
                          daysInConverterMonth,
                        ),
                        decoration: dropdownDecoration(l10n.hijriConverterDay),
                        items: [
                          for (var d = 1; d <= daysInConverterMonth; d++)
                            DropdownMenuItem(value: d, child: Text('$d')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _converterHijriDay = v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 5,
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _converterHijriMonth,
                        decoration: dropdownDecoration(
                          l10n.hijriConverterMonth,
                        ),
                        items: [
                          for (var m = 1; m <= 12; m++)
                            DropdownMenuItem(
                              value: m,
                              child: Text(LocaleFormat.hijriMonthName(l10n, m)),
                            ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            _converterHijriMonth = v;
                            final length = HijriDates.daysInMonth(
                                  _converterHijriYear,
                                  v,
                                ) ??
                                30;
                            if (_converterHijriDay > length) {
                              _converterHijriDay = length;
                            }
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _converterHijriYear,
                        decoration: dropdownDecoration(l10n.hijriConverterYear),
                        items: [
                          for (var y = HijriDates.minHijriYear;
                              y <= HijriDates.maxHijriYear;
                              y++)
                            DropdownMenuItem(value: y, child: Text('$y')),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            _converterHijriYear = v;
                            final length = HijriDates.daysInMonth(
                                  v,
                                  _converterHijriMonth,
                                ) ??
                                30;
                            if (_converterHijriDay > length) {
                              _converterHijriDay = length;
                            }
                          });
                        },
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                label: l10n.hijriConverterResult(
                  '$resultWeekday${l10n.commonSemanticSeparator}$resultText',
                ),
                child: AnimatedSwitcher(
                  duration: ThalabMotion.effective(
                    context,
                    ThalabMotion.navItem,
                  ),
                  child: Container(
                    key: ValueKey(resultText),
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3E4636), Color(0xFF5F6B52)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          resultWeekday,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          resultText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () {
                    // التاريخ الهجري المعروض أيًّا كان اتجاه التحويل.
                    final h = _convertFromGregorian
                        ? HijriDates.gregorianToHijri(_converterGregorian)
                        : (
                            year: _converterHijriYear,
                            month: _converterHijriMonth,
                            day: _converterHijriDay,
                          );
                    if (h == null) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => HijriPersonalScreen(
                          initialMonth: h.month,
                          initialDay: h.day,
                          initialYear: h.year,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text(l10n.hijriPersonalSaveFromConverter),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.hijriConverterOffsetNote,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: thalabMuted(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildSourceNote(),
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

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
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
