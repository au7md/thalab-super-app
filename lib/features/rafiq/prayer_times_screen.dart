import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import '../../core/app_routes.dart';
import '../../core/pausable_ticker.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/transitions.dart';

import 'package:adhan/adhan.dart';

import '../../core/locale_format.dart';
import '../../core/location_places.dart';
import '../../core/prayer_calc.dart';
import '../../core/prayer_settings.dart';
import '../../home_widgets/widget_data.dart';
import '../../l10n/app_localizations.dart';

import 'package:geolocator/geolocator.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/ui_kit.dart';
import '../../core/adhan_sounds.dart';
import '../../core/muezzin_catalog.dart';
import 'adhkar_hub_screen.dart';
import 'qibla_screen.dart';
import 'prayer_location_sheet.dart';
import 'prayer_times_ui.dart';
import '../../core/error_log.dart';
part 'prayer_times_location.dart';
part 'prayer_times_cards.dart';
part 'prayer_times_prayer_card.dart';
part 'prayer_times_settings_sheet.dart';
part 'prayer_times_widget_prefs.dart';
part 'prayer_times_nawafil.dart';

/// فشل تحديد الموقع بيتسجل مرة واحدة في الجلسة كحد أقصى.
bool _gpsFailureLogged = false;

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen>
    with PausableTicker<PrayerTimesScreen> {
  /// تنبيه "خدمة الموقع غير مفعّلة" يظهر مرة واحدة فقط في كل تشغيل.
  static bool _locationWarned = false;

  PrayerTimes? _prayerTimes;
  Coordinates _coords = Coordinates(30.0444, 31.2357);

  /// التسمية العربية القانونية المحفوظة؛ العرض يوطّنها عند البناء.
  String _locationLabel = offlineCityPresets.first.labelAr;

  /// مصدر الإحداثيات المعروضة فعليًا، للإفصاح الصادق أسفل الموقع.
  LocationSource _locationSource = LocationSource.fallback;

  /// يوم آخر حساب؛ الشاشة المفتوحة عبر منتصف الليل تعيد الحساب لليوم الجديد.
  DateTime? _calcDay;
  bool _isLoadingLocation = false;
  int _hijriOffset = 0;
  Timer? _countdownTimer;

  /// نبضة العدّاد معزولة: كل ثانية تُبنى بطاقات الصلوات فقط،
  /// لا الشاشة كلها (موقع/تواريخ/رواتب/نوافل).
  final ValueNotifier<DateTime> _tick = ValueNotifier<DateTime>(DateTime.now());
  final Map<String, String> _notifMuezzin = {};
  final Map<String, int> _notifBefore = {};
  final Map<String, int> _notifAfter = {};
  final Map<String, bool> _notifOn = {};
  String _widgetShortcut1 = 'mushaf';
  String _widgetShortcut2 = 'tasbih';
  String _widgetStyle = 'balanced';
  bool _widgetShowShortcuts = true;
  bool _widgetShowDates = true;
  bool _widgetShowAdhkar = true;

  @override
  void initState() {
    super.initState();
    _initAllData();
    startTicker();
    bindTickerLifecycle();
  }

  @override
  void startTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      // مغطاة بشاشة أخرى: لا إعادة بناء كل ثانية بلا مشاهد؛
      // عند الرجوع أول نبضة تعيد الحساب إن عبر منتصف الليل.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      final now = DateTime.now();
      final day = _calcDay;
      if (day != null &&
          (day.year != now.year ||
              day.month != now.month ||
              day.day != now.day)) {
        _calculatePrayerTimes();
      } else {
        _tick.value = now;
      }
    });
  }

  @override
  void stopTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  @override
  void dispose() {
    unbindTickerLifecycle();
    _countdownTimer?.cancel();
    _tick.dispose();
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => ThalabPalette.background(context);
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  List<PrayerRowData> _prayerRows(AppLocalizations l10n, PrayerTimes? pt) =>
      <PrayerRowData>[
        PrayerRowData(
          key: 'fajr',
          prayer: Prayer.fajr,
          name: l10n.prayerFajr,
          fard: l10n.prayerFardTwo,
          sunnahShort: l10n.prayerSunnahShortFajr,
          sunnahDetail: l10n.prayerSunnahDetailFajr,
          icon: Icons.wb_twilight_rounded,
          time: pt?.fajr,
        ),
        PrayerRowData(
          key: 'sunrise',
          prayer: Prayer.sunrise,
          name: l10n.prayerSunrise,
          fard: l10n.prayerSunriseSub,
          sunnahShort: '',
          sunnahDetail: l10n.prayerSunriseSub,
          icon: Icons.wb_twilight_rounded,
          time: pt?.sunrise,
        ),
        PrayerRowData(
          key: 'dhuhr',
          prayer: Prayer.dhuhr,
          name: l10n.prayerDhuhr,
          fard: l10n.prayerFardFour,
          sunnahShort: l10n.prayerSunnahShortDhuhr,
          sunnahDetail: l10n.prayerSunnahDetailDhuhr,
          icon: Icons.wb_sunny_rounded,
          time: pt?.dhuhr,
        ),
        PrayerRowData(
          key: 'asr',
          prayer: Prayer.asr,
          name: l10n.prayerAsr,
          fard: l10n.prayerFardFour,
          sunnahShort: l10n.prayerSunnahShortAsr,
          sunnahDetail: l10n.prayerSunnahDetailAsr,
          icon: Icons.wb_sunny_outlined,
          time: pt?.asr,
        ),
        PrayerRowData(
          key: 'maghrib',
          prayer: Prayer.maghrib,
          name: l10n.prayerMaghrib,
          fard: l10n.prayerFardThree,
          sunnahShort: l10n.prayerSunnahShortMaghrib,
          sunnahDetail: l10n.prayerSunnahDetailMaghrib,
          icon: Icons.nights_stay_outlined,
          time: pt?.maghrib,
        ),
        PrayerRowData(
          key: 'isha',
          prayer: Prayer.isha,
          name: l10n.prayerIsha,
          fard: l10n.prayerFardFour,
          sunnahShort: l10n.prayerSunnahShortIsha,
          sunnahDetail: l10n.prayerSunnahDetailIsha,
          icon: Icons.bedtime_rounded,
          time: pt?.isha,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pt = _prayerTimes;
    final now = DateTime.now();
    final todayH = HijriCalendar.fromDate(
      now.add(Duration(days: _hijriOffset)),
    );
    final monthName = LocaleFormat.hijriMonthName(
      l10n,
      todayH.hMonth.clamp(1, 12),
    );
    final rows = _prayerRows(l10n, pt);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        // العنوان منزاح يمينًا قليلًا كما طلب أحمد، وبلا لوجو ثعلب.
        title: Transform.translate(
          offset: const Offset(10, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.prayerTimesTitle),
              Text(
                l10n.prayerDaySubtitle,
                style: TextStyle(fontSize: 11, color: thalabMuted(context)),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: l10n.prayerNotificationsHubTooltip,
            icon: const Icon(
              Icons.notifications_active_rounded,
              color: Color(0xFFB83A18),
            ),
            onPressed: _openNotificationsHub,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          // شريط الموقع الأبيض (تعيينه من هنا) + ترس إعدادات صغير.
          Row(
            children: [
              Expanded(child: _locationRow()),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                tooltip: l10n.commonSettings,
                onPressed: () => _openSettingsSheet(l10n),
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.settings_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _calcDisclosure(),
          const SizedBox(height: 12),
          // التاريخان الهجري والميلادي.
          Row(
            children: [
              Expanded(
                child: _dateCard(
                  Icons.nightlight_round,
                  l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _dateCard(
                  Icons.calendar_month_rounded,
                  '${LocaleFormat.weekdayName(l10n, now.weekday)} ${now.day} '
                  '${LocaleFormat.monthName(l10n, now.month)} ${now.year}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // خط زمني عمودي بست بطاقات سماء (بلا ويدجت صلاة قادمة).
          // العدّاد وحالة القادمة/الحالية/المنتهية داخل هذا
          // البناء وحده؛ نبضة كل ثانية لا تعيد باقي الشاشة.
          ValueListenableBuilder<DateTime>(
            valueListenable: _tick,
            builder: (context, tickNow, _) {
              final nextPrayer = pt?.nextPrayer() ?? Prayer.none;
              DateTime? nextTime = pt?.timeForPrayer(nextPrayer);
              if (nextPrayer == Prayer.none && pt != null) {
                nextTime = tomorrowFajr(pt, tickNow);
              }
              final remaining = nextTime != null
                  ? nextTime.difference(tickNow)
                  : Duration.zero;
              return Column(
                children: [
                  for (var i = 0; i < rows.length; i++)
                    _buildPrayerCard(rows[i], i, nextPrayer, pt, remaining),
                ],
              );
            },
          ),
          _rawatibCard(l10n),
          _sectionHeader(
            l10n.prayerNawafilSection,
            Icons.volunteer_activism_rounded,
          ),
          Text(
            l10n.prayerNawafilSub,
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
          ),
          const SizedBox(height: 10),
          _buildNawafil(pt),
          const SizedBox(height: 14),
          Text(
            l10n.prayerSourcesNote,
            style: TextStyle(
              fontSize: 11,
              height: 1.6,
              color: thalabMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}
