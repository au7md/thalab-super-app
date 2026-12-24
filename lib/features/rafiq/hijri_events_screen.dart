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
import '../../core/transitions.dart';
part 'hijri_logic.dart';
part 'hijri_settings.dart';
part 'hijri_day_details.dart';
part 'hijri_events_list.dart';
part 'hijri_calendar_tab.dart';
part 'hijri_converter.dart';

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
