import 'dart:async';
import 'dart:convert';

// material_ui migration is blocked: google_fonts and flutter_localizations
// still return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/app_routes.dart';

import 'package:adhan/adhan.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_progress.dart';
import '../../core/pausable_ticker.dart';
import '../../core/design/thalab_design.dart';
import '../../core/haptics.dart';
import '../../core/prayer_calc.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/tasbih_stats.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'adhkar_hub_screen.dart';
import 'prayer_times_screen.dart';
import 'prayer_times_ui.dart';
import 'quran_screen.dart';

/// «رفيقي» بمحاكاة أحمد المعتمدة: رفيق يومي بمحتوى مختلف، لا
/// تجميع كروت أركان. خطوتك الجاية حسب وقتك، الصلاة الجاية بعدّاد
/// حي، مسار يومك القابل للتعليم، ذكر وقتك بعدّاد فعلي، ووردك
/// وختمتك وسبحتك وأذكار وقتك بتقدم حي من بيانات التطبيق نفسها.
class RafiqiScreen extends StatefulWidget {
  const RafiqiScreen({super.key});

  @override
  State<RafiqiScreen> createState() => _RafiqiScreenState();
}

enum _RafiqiPeriod { fajr, morning, asr, maghrib, night }

class _RafiqiScreenState extends State<RafiqiScreen>
    with PausableTicker<RafiqiScreen> {
  Timer? _liveTimer;

  /// آخر دقيقة/صلاة قادمة رُسمت: الشاشة تعرض عدّادًا بالساعة
  /// والدقيقة فقط (لا ثوانٍ)، فإعادة بنائها كل ثانية كانت عملًا
  /// كاملًا بلا أي تغيير مرئي ٥٩ مرة من كل ٦٠.
  int _lastTickMinute = -1;
  Prayer? _lastNextPrayer;
  String _loadedDateKey = '';
  PrayerTimes? _prayerTimes;
  _RafiqiPeriod? _selectedPeriod;
  String _userName = '';
  String _locationName = offlineCityPresets.first.labelAr;

  int _lastMushafPage = 1;
  bool _hasKhatma = false;
  int _wirdDone = 0;
  int _wirdTotal = 20;
  int _khatmaPercent = 0;
  int _khatmaJuz = 1;

  final Map<String, int> _adhkarDone = {};
  final Map<String, int> _adhkarTotal = {};

  int _tasbihCurrent = 0;
  int _tasbihTarget = 33;
  int _tasbihToday = 0;
  int _tasbihLifetime = 0;
  int _tasbihRounds = 0;
  bool _tasbihOpenTarget = false;
  String _tasbihPhrase = '';

  List<bool> _steps = const [false, false, false, false, false];
  final Map<_RafiqiPeriod, int> _dhikrCounts = {};

  String get _dateKey {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  String get _isoDateKey {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _refresh();
    startTicker();
    bindTickerLifecycle();
  }

  @override
  void startTicker() {
    _liveTimer?.cancel();
    _liveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      // يوم جديد: أعد تحميل كل شيء (صلاة/خطوات/عدّادات) بدل
      // عرض قيم الأمس وكتابتها تحت مفاتيح اليوم.
      if (_loadedDateKey.isNotEmpty && _loadedDateKey != _dateKey) {
        _refresh();
        return;
      }
      // إعادة بناء عند تغيّر الدقيقة (العدّاد والتحية) أو عبور
      // حدّ صلاة داخل الدقيقة نفسها (الفترة والصلاة القادمة)،
      // لا كل ثانية.
      final now = DateTime.now();
      final minute = now.hour * 60 + now.minute;
      final nextPrayer = _prayerTimes?.nextPrayer();
      if (minute != _lastTickMinute || nextPrayer != _lastNextPrayer) {
        _lastTickMinute = minute;
        _lastNextPrayer = nextPrayer;
        setState(() {});
      }
    });
  }

  @override
  @override
  void stopTicker() {
    _liveTimer?.cancel();
    _liveTimer = null;
  }

  @override
  void dispose() {
    unbindTickerLifecycle();
    _liveTimer?.cancel();
    super.dispose();
  }

  _RafiqiPeriod _actualPeriod(PrayerTimes? pt) {
    final now = DateTime.now();
    if (pt != null) {
      if (now.isBefore(pt.fajr)) return _RafiqiPeriod.night;
      if (now.isBefore(pt.sunrise)) return _RafiqiPeriod.fajr;
      if (now.isBefore(pt.asr)) return _RafiqiPeriod.morning;
      if (now.isBefore(pt.maghrib)) return _RafiqiPeriod.asr;
      if (now.isBefore(pt.isha)) return _RafiqiPeriod.maghrib;
      return _RafiqiPeriod.night;
    }
    final hour = now.hour;
    if (hour >= 4 && hour < 7) return _RafiqiPeriod.fajr;
    if (hour >= 7 && hour < 15) return _RafiqiPeriod.morning;
    if (hour >= 15 && hour < 18) return _RafiqiPeriod.asr;
    if (hour >= 18 && hour < 20) return _RafiqiPeriod.maghrib;
    return _RafiqiPeriod.night;
  }

  String _adhkarKeyFor(_RafiqiPeriod period) => switch (period) {
    _RafiqiPeriod.fajr || _RafiqiPeriod.morning => 'sabah',
    _RafiqiPeriod.asr || _RafiqiPeriod.maghrib => 'masaa',
    _RafiqiPeriod.night => 'nawm',
  };

  Future<void> _refresh() async {
    final prefs = await SharedPreferences.getInstance();
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final pt = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(DateTime.now()),
      prayerParamsFor(lat, lng),
    );

    final categories = adhkarCategories();
    await AdhkarProgress.migrateLegacyDailyProgress(
      prefs,
      itemsByCategory: {for (final c in categories) c.key: c.items},
    );
    final adhkarDone = <String, int>{};
    final adhkarTotal = <String, int>{};
    for (final key in const ['sabah', 'masaa', 'nawm']) {
      final category = categories.where((c) => c.key == key).firstOrNull;
      adhkarTotal[key] = category?.items.length ?? 0;
      adhkarDone[key] = (prefs.getInt('adhkar_v2_${key}_$_dateKey') ?? 0).clamp(
        0,
        adhkarTotal[key]!,
      );
    }

    // الختمة النشطة من خطط المصحف نفسها، بلا اختراع تقدم.
    var hasKhatma = false;
    var wirdDone = 0;
    var wirdTotal = 20;
    var khatmaPercent = 0;
    var khatmaJuz = 1;
    var wardDoneToday = false;
    var currentPage = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
    try {
      final raw = prefs.getString('khatma_plan_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        final list = decoded is List
            ? decoded
            : decoded is Map && decoded['plans'] is List
            ? decoded['plans'] as List
            : const [];
        final plans = list.whereType<Map>().toList()
          ..sort(
            (a, b) => ((a['number'] as num?)?.toInt() ?? 1).compareTo(
              (b['number'] as num?)?.toInt() ?? 1,
            ),
          );
        Map? active;
        for (final plan in plans) {
          final completed = plan['completedPages'];
          final count = completed is List ? completed.length : 0;
          if (count < 604) {
            active = plan;
            break;
          }
        }
        active ??= plans.isEmpty ? null : plans.last;
        if (active != null) {
          hasKhatma = true;
          wirdTotal = ((active['pagesPerDay'] as num?)?.toInt() ?? 20).clamp(
            1,
            604,
          );
          final completedRaw = active['completedPages'];
          final completed = <int>{
            if (completedRaw is List)
              for (final value in completedRaw)
                if (value is num && value >= 1 && value <= 604) value.toInt(),
          };
          final wardDates = active['wardDates'];
          wardDoneToday =
              active['lastCompletedDate'] == _isoDateKey ||
              (wardDates is List && wardDates.contains(_isoDateKey));
          wirdDone = wardDoneToday
              ? wirdTotal
              : (wirdTotal == 0 ? 0 : completed.length % wirdTotal);
          khatmaPercent = (completed.length / 604 * 100).round();
          final startPage = ((active['startPage'] as num?)?.toInt() ?? 1).clamp(
            1,
            604,
          );
          for (var i = 0; i < 604; i++) {
            final page = ((startPage - 1 + i) % 604) + 1;
            if (!completed.contains(page)) {
              currentPage = page;
              break;
            }
          }
          final first = quran.getPageData(currentPage).first;
          khatmaJuz = quran.getJuzNumber(
            first['surah'] as int,
            first['start'] as int,
          );
        }
      }
    } catch (_) {
      // خطة تالفة لا تُمسح ولا تُخترع؛ تظهر حالة البدء.
    }

    // ذكر السبحة المختار بترتيب شاشة السبحة نفسه.
    final l10n = mounted ? AppLocalizations.of(context) : null;
    final defaultPhrases = l10n == null
        ? const <String>[]
        : [
            l10n.rafiqiTasbihPhrase1,
            l10n.rafiqiTasbihPhrase2,
            l10n.rafiqiTasbihPhrase3,
            l10n.rafiqiTasbihPhrase4,
            l10n.rafiqiTasbihPhrase5,
            l10n.rafiqiTasbihPhrase6,
            l10n.rafiqiTasbihPhrase7,
            l10n.rafiqiTasbihPhrase8,
          ];
    final custom = TasbihPhrase.decodeCustomList(
      prefs.getStringList('tasbih_custom_phrases') ?? const [],
    ).map((p) => p.text).toList();
    var phrases = [...defaultPhrases, ...custom];
    final order = prefs.getStringList('tasbih_phrase_order') ?? const [];
    if (order.isNotEmpty && phrases.isNotEmpty) {
      final byText = {for (final phrase in phrases) phrase: phrase};
      phrases = [
        for (final text in order)
          if (byText.containsKey(text)) byText.remove(text)!,
        ...byText.values,
      ];
    }
    final selectedPhrase = phrases.isEmpty
        ? 0
        : (prefs.getInt('tasbih_phrase_idx') ?? 0).clamp(0, phrases.length - 1);
    final tasbihTarget = TasbihPhrase.sanitizeTarget(
      prefs.getInt('tasbih_custom_target'),
    );
    final tasbihOpen = prefs.getBool('tasbih_open_target') ?? false;
    final savedCurrent = prefs.getInt('tasbih_current') ?? 0;
    final tasbihCurrent = savedCurrent < 0
        ? 0
        : (!tasbihOpen && savedCurrent >= tasbihTarget)
        ? 0
        : savedCurrent;
    final tasbihToday = (prefs.getInt(TasbihStats.dayKey(DateTime.now())) ?? 0)
        .clamp(0, 1 << 62);

    bool categoryComplete(String key) =>
        (adhkarTotal[key] ?? 0) > 0 &&
        (adhkarDone[key] ?? 0) >= (adhkarTotal[key] ?? 0);
    final inferredSteps = <bool>[
      categoryComplete('sabah'),
      wardDoneToday,
      categoryComplete('masaa'),
      tasbihToday >= tasbihTarget,
      categoryComplete('nawm'),
    ];
    // التعليم اليدوي تجاوز لكل خطوة لوحدها، فلا يجمّد تقدم اليوم:
    // خطوة لم تُلمس يدويًا تتبع التقدم الحقيقي دائمًا.
    final overrides = <int, bool>{};
    for (final entry
        in prefs.getStringList('rafiqi_step_overrides_$_dateKey') ??
            const <String>[]) {
      final parts = entry.split('=');
      final index = parts.length == 2 ? int.tryParse(parts[0]) : null;
      if (index != null && index >= 0 && index < 5) {
        overrides[index] = parts[1] == '1';
      }
    }
    if (overrides.isEmpty) {
      // ترحيل القائمة القديمة: المُعلَّم يدويًا يبقى، وغيره يتحرر.
      final savedSteps = prefs.getStringList('rafiqi_steps_$_dateKey');
      if (savedSteps != null && savedSteps.length == 5) {
        for (var i = 0; i < 5; i++) {
          if (savedSteps[i] == '1') overrides[i] = true;
        }
      }
    }
    final steps = [
      for (var i = 0; i < 5; i++) overrides[i] ?? inferredSteps[i],
    ];

    if (!mounted) return;
    setState(() {
      _prayerTimes = pt;
      _userName = (prefs.getString('user_name') ?? '').trim();
      _locationName =
          prefs.getString('saved_loc_name') ?? offlineCityPresets.first.labelAr;
      _lastMushafPage = currentPage;
      _hasKhatma = hasKhatma;
      _wirdDone = wirdDone.clamp(0, wirdTotal);
      _wirdTotal = wirdTotal;
      _khatmaPercent = khatmaPercent;
      _khatmaJuz = khatmaJuz;
      _adhkarDone
        ..clear()
        ..addAll(adhkarDone);
      _adhkarTotal
        ..clear()
        ..addAll(adhkarTotal);
      _tasbihCurrent = tasbihCurrent;
      _tasbihTarget = tasbihTarget;
      _tasbihToday = tasbihToday;
      _tasbihLifetime = (prefs.getInt('tasbih_lifetime') ?? 0).clamp(
        0,
        1 << 62,
      );
      _tasbihRounds = (prefs.getInt('tasbih_rounds') ?? 0).clamp(0, 1 << 62);
      _tasbihOpenTarget = tasbihOpen;
      _tasbihPhrase = phrases.isEmpty ? '' : phrases[selectedPhrase];
      _loadedDateKey = _dateKey;
      _steps = steps;
      for (final period in _RafiqiPeriod.values) {
        _dhikrCounts[period] =
            (prefs.getInt('rafiqi_dhikr_${period.name}_$_dateKey') ?? 0).clamp(
              0,
              100,
            );
      }
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _refresh();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      );
  }

  Future<void> _toggleStep(int index, String title) async {
    final next = [..._steps];
    next[index] = !next[index];
    setState(() {
      _steps = next;
    });
    final prefs = await SharedPreferences.getInstance();
    final key = 'rafiqi_step_overrides_$_dateKey';
    final entries = [
      for (final entry in prefs.getStringList(key) ?? const <String>[])
        if (!entry.startsWith('$index=')) entry,
      '$index=${next[index] ? 1 : 0}',
    ];
    await prefs.setStringList(key, entries);
    if (next[index] && mounted) {
      _toast(AppLocalizations.of(context).rafiqiStepDoneToast(title));
    }
  }

  Future<void> _countDhikr(_RafiqiPeriod period) async {
    final current = _dhikrCounts[period] ?? 0;
    if (current >= 100) return;
    final next = current + 1;
    setState(() => _dhikrCounts[period] = next);
    Haptics.lightImpact();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('rafiqi_dhikr_${period.name}_$_dateKey', next);
    if (next == 100 && mounted) {
      _toast(AppLocalizations.of(context).rafiqiDhikrDone);
    }
  }

  Future<void> _countTasbih() async {
    var completed = false;
    setState(() {
      _tasbihToday++;
      _tasbihLifetime++;
      if (_tasbihOpenTarget) {
        _tasbihCurrent++;
      } else if (_tasbihCurrent + 1 >= _tasbihTarget) {
        _tasbihCurrent = 0;
        _tasbihRounds++;
        completed = true;
      } else {
        _tasbihCurrent++;
      }
    });
    Haptics.lightImpact();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(TasbihStats.dayKey(DateTime.now()), _tasbihToday);
    await prefs.setInt('tasbih_current', _tasbihCurrent);
    await prefs.setInt('tasbih_rounds', _tasbihRounds);
    await prefs.setInt('tasbih_lifetime', _tasbihLifetime);
    if (_tasbihToday >= 100) {
      unawaited(
        RafiqNotificationsService.instance.showTasbihGoalReached(_tasbihToday),
      );
    }
    if (completed && mounted) {
      _toast(AppLocalizations.of(context).rafiqiTasbihRoundDone);
    }
  }

  String _prayerName(Prayer prayer) {
    final l10n = AppLocalizations.of(context);
    return switch (prayer) {
      Prayer.fajr || Prayer.none => l10n.prayerFajr,
      Prayer.sunrise => l10n.prayerSunrise,
      Prayer.dhuhr => l10n.prayerDhuhr,
      Prayer.asr => l10n.prayerAsr,
      Prayer.maghrib => l10n.prayerMaghrib,
      Prayer.isha => l10n.prayerIsha,
    };
  }

  String _digits(Object value) {
    final text = '$value';
    if (Localizations.localeOf(context).languageCode != 'ar') return text;
    return text.replaceAllMapped(
      RegExp(r'[0-9]'),
      (match) => String.fromCharCode(0x660 + int.parse(match[0]!)),
    );
  }

  String _formatTime(DateTime? value) {
    if (value == null) return '--:--';
    final hour = value.hour > 12
        ? value.hour - 12
        : (value.hour == 0 ? 12 : value.hour);
    final minute = value.minute.toString().padLeft(2, '0');
    final l10n = AppLocalizations.of(context);
    final period = value.hour >= 12 ? l10n.rafiqHomePm : l10n.rafiqHomeAm;
    return _digits('$hour:$minute $period');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = ThalabPalette.isDark(context);
    final pageInk = ThalabPalette.text(context);
    final muted = isDark ? ThalabPalette.mutedDark : const Color(0xFF8A6D4A);
    final card = isDark ? ThalabPalette.nightCard : const Color(0xFFFFFDF7);
    final border = isDark ? ThalabPalette.borderDark : const Color(0xFFEEE0C4);
    final period = _selectedPeriod ?? _actualPeriod(_prayerTimes);
    final copy = _periodCopy(l10n, period);
    final adhkarKey = _adhkarKeyFor(period);
    final adhkarCategory = adhkarCategories(l10n: l10n)
        .where((category) => category.key == adhkarKey)
        .firstOrNull;
    final adhkarDone = _adhkarDone[adhkarKey] ?? 0;
    final adhkarTotal = _adhkarTotal[adhkarKey] ?? 0;
    final dhikrCount = _dhikrCounts[period] ?? 0;

    final pt = _prayerTimes;
    final now = DateTime.now();
    final nextPrayer = pt?.nextPrayer() ?? Prayer.none;
    DateTime? nextTime = pt?.timeForPrayer(nextPrayer);
    if (nextPrayer == Prayer.none && pt != null) {
      nextTime = tomorrowFajr(pt, now);
    }
    final remaining = nextTime == null
        ? Duration.zero
        : nextTime.difference(now).isNegative
        ? Duration.zero
        : nextTime.difference(now);
    final countdown = _digits(
      '${remaining.inHours}:${(remaining.inMinutes % 60).toString().padLeft(2, '0')}',
    );
    final prayerWhen = nextPrayer == Prayer.sunrise
        ? l10n.rafiqiPrayerSunriseWhen(
            _formatTime(nextTime),
            resolveLocationLabel(l10n, _locationName),
          )
        : l10n.rafiqiPrayerWhen(
            _prayerName(nextPrayer),
            _formatTime(nextTime),
            resolveLocationLabel(l10n, _locationName),
          );

    final pageFirst = quran.getPageData(_lastMushafPage).first;
    final surahNumber = pageFirst['surah'] as int;
    final surahName = Localizations.localeOf(context).languageCode == 'ar'
        ? quran.getSurahNameArabic(surahNumber)
        : quran.getSurahName(surahNumber);
    final stepTitles = [
      l10n.adhkarCatSabahTitle,
      l10n.rafiqiStepWirdTitle,
      l10n.adhkarCatMasaaTitle,
      l10n.rafiqiStepTasbihTitle,
      l10n.rafiqiStepNightTitle,
    ];
    final stepSubs = [
      l10n.rafiqiStepSabahSub,
      l10n.rafiqiStepWirdSub(_digits(_wirdTotal)),
      l10n.rafiqiStepMasaaSub,
      l10n.rafiqiStepTasbihSub(_digits(_tasbihTarget)),
      l10n.rafiqiStepNightSub,
    ];
    final doneSteps = _steps.where((done) => done).length;
    final nowStep = _steps.indexOf(false);

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.transparent,
              Colors.transparent,
            ],
            stops: const [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    SizedBox(
                      width: ThalabTouch.min,
                      height: ThalabTouch.min,
                      child: Center(
                        child: Material(
                          color: card,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: isDark ? border : const Color(0xFFE5D3AE),
                            ),
                          ),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.maybePop(context),
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                thalabBackChevron(context),
                                color: isDark
                                    ? ThalabPalette.peach
                                    : const Color(0xFF9A6A1F),
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            l10n.rafiqHomeTileRafiqi,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: pageInk,
                              fontSize: 20,
                              height: 1.25,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            l10n.rafiqiSubtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: muted,
                              fontSize: 11,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // أيقونة البحث الشامل — نفس مقاس زر الرجوع المقابل لها.
                    SizedBox(
                      width: ThalabTouch.min,
                      height: ThalabTouch.min,
                      child: Center(
                        child: Material(
                          color: card,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: isDark ? border : const Color(0xFFE5D3AE),
                            ),
                          ),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () =>
                                AppRoutes.push(context, AppRoute.search),
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                Icons.manage_search_rounded,
                                color: isDark
                                    ? ThalabPalette.peach
                                    : const Color(0xFF9A6A1F),
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    FadeSlideIn(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          Text(
                            copy.greeting,
                            style: TextStyle(
                              color: pageInk,
                              fontSize: 24,
                              height: 1.35,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            copy.sub,
                            style: TextStyle(
                              color: muted,
                              fontSize: 13,
                              height: 1.7,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              for (final item in _RafiqiPeriod.values) ...[
                                Expanded(
                                  child: _PeriodChip(
                                    label: _periodLabel(l10n, item),
                                    selected: item == period,
                                    card: card,
                                    border: isDark
                                        ? border
                                        : const Color(0xFFE5D3AE),
                                    muted: muted,
                                    onTap: () =>
                                        setState(() => _selectedPeriod = item),
                                  ),
                                ),
                                if (item != _RafiqiPeriod.night)
                                  const SizedBox(width: 7),
                              ],
                            ],
                          ),
                          const SizedBox(height: 14),
                          _HeroCard(
                            title: copy.heroTitle,
                            body: copy.heroBody,
                            goLabel: copy.goLabel,
                            laterLabel: l10n.rafiqiLater,
                            nextStepLabel: l10n.rafiqiNextStepLabel,
                            onGo: () => _open(copy.destination),
                            onLater: () => _toast(l10n.rafiqiLaterToast),
                          ),
                          const SizedBox(height: 14),
                          PressableScale(
                            semanticLabel:
                                '${_prayerName(nextPrayer)}${l10n.commonSemanticSeparator}$prayerWhen${l10n.commonSemanticSeparator}${l10n.rafiqiRemainingToAdhan} $countdown',
                            onTap: () => _open(const PrayerTimesScreen()),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: card,
                                border: Border.all(color: border),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? ThalabPalette.orange.withValues(
                                              alpha: 0.18,
                                            )
                                          : const Color(0xFFFFF1DE),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(
                                      Icons.nightlight_round,
                                      color: Color(0xFFD95D14),
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _prayerName(nextPrayer),
                                          style: TextStyle(
                                            color: pageInk,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          prayerWhen,
                                          style: TextStyle(
                                            color: muted,
                                            fontSize: 12,
                                            height: 1.45,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    children: [
                                      Text(
                                        countdown,
                                        textDirection: TextDirection.ltr,
                                        style: const TextStyle(
                                          color: Color(0xFFD95D14),
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        l10n.rafiqiRemainingToAdhan,
                                        style: TextStyle(
                                          color: muted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _SectionTitle(
                            title: l10n.rafiqiPathTitle,
                            trailing: l10n.rafiqiPathProgress(
                              _digits(doneSteps),
                              _digits(_steps.length),
                            ),
                            ink: pageInk,
                            muted: muted,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: card,
                              border: Border.all(color: border),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              children: [
                                for (var i = 0; i < _steps.length; i++)
                                  _PathStep(
                                    title: stepTitles[i],
                                    subtitle: stepSubs[i],
                                    done: _steps[i],
                                    now: i == nowStep,
                                    last: i == _steps.length - 1,
                                    ink: pageInk,
                                    muted: muted,
                                    border: border,
                                    nowLabel: l10n.rafiqiNowBadge,
                                    onTap: () => _toggleStep(i, stepTitles[i]),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                                colors: [Color(0xFF14532D), Color(0xFF1D6A44)],
                              ),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  l10n.rafiqiDhikrTitle,
                                  style: const TextStyle(
                                    color: Color(0xFFBFE8CF),
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  copy.dhikr,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFFEAFFF2),
                                    fontSize: 20,
                                    height: 1.8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  copy.dhikrSource,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFFBFE8CF),
                                    fontSize: 12.5,
                                    height: 1.6,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Material(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  shape: const CircleBorder(
                                    side: BorderSide(
                                      color: Color(0xFFF5C86B),
                                      width: 3,
                                    ),
                                  ),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => _countDhikr(period),
                                    child: SizedBox(
                                      width: 76,
                                      height: 76,
                                      child: Center(
                                        child: Text(
                                          _digits(dhikrCount),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  dhikrCount >= 100
                                      ? l10n.rafiqiDhikrDone
                                      : dhikrCount == 0
                                      ? l10n.rafiqiDhikrTap(_digits(100))
                                      : l10n.rafiqiDhikrLeft(
                                          _digits(100 - dhikrCount),
                                        ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFFBFE8CF),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _SectionTitle(
                            title: l10n.rafiqiCardsTitle,
                            ink: pageInk,
                            muted: muted,
                          ),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _ProgressCard(
                                    icon: Icons.menu_book_rounded,
                                    title: l10n.rafiqiWirdCardTitle,
                                    value: _hasKhatma
                                        ? l10n.rafiqiWirdCardValue(
                                            _digits(_wirdDone),
                                            _digits(_wirdTotal),
                                            surahName,
                                          )
                                        : l10n.rafiqiWirdCardPageValue(
                                            _digits(_lastMushafPage),
                                            surahName,
                                          ),
                                    progress: _hasKhatma
                                        ? (_wirdTotal == 0
                                              ? 0
                                              : _wirdDone / _wirdTotal)
                                        : _lastMushafPage / 604,
                                    buttonLabel: l10n.rafiqiCompletePage,
                                    card: card,
                                    border: border,
                                    ink: pageInk,
                                    muted: muted,
                                    onTap: () => _open(
                                      QuranScreen(initialPage: _lastMushafPage),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: _ProgressCard(
                                    icon: Icons.track_changes_rounded,
                                    title: l10n.rafiqiKhatmaCardTitle,
                                    value: _hasKhatma
                                        ? l10n.rafiqiKhatmaCardValue(
                                            l10n.mushafJuzOrdinal(
                                              '$_khatmaJuz',
                                            ),
                                            _digits(_khatmaPercent),
                                          )
                                        : l10n.rafiqiKhatmaNone,
                                    progress: _khatmaPercent / 100,
                                    buttonLabel: l10n.rafiqiOpenKhatma,
                                    card: card,
                                    border: border,
                                    ink: pageInk,
                                    muted: muted,
                                    onTap: () => _open(
                                      const QuranScreen(openKhatma: true),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 11),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _ProgressCard(
                                    icon: Icons.radio_button_checked_rounded,
                                    title: l10n.rafiqiTasbihCardTitle,
                                    value: l10n.rafiqiTasbihCardValue(
                                      _digits(_tasbihCurrent),
                                      _digits(_tasbihTarget),
                                      _tasbihPhrase,
                                    ),
                                    progress: _tasbihOpenTarget
                                        ? 1
                                        : _tasbihCurrent / _tasbihTarget,
                                    buttonLabel: l10n.rafiqiTasbihOnce,
                                    card: card,
                                    border: border,
                                    ink: pageInk,
                                    muted: muted,
                                    onTap: _countTasbih,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: _ProgressCard(
                                    icon: Icons.wb_sunny_rounded,
                                    title: l10n.rafiqiAdhkarCardTitle,
                                    value: l10n.rafiqiAdhkarCardValue(
                                      adhkarCategory?.titleFor(l10n) ?? '',
                                      _digits(adhkarDone),
                                      _digits(adhkarTotal),
                                    ),
                                    progress: adhkarTotal == 0
                                        ? 0
                                        : adhkarDone / adhkarTotal,
                                    buttonLabel: l10n.rafiqiCompleteAdhkar,
                                    card: card,
                                    border: border,
                                    ink: pageInk,
                                    muted: muted,
                                    onTap: () => _open(
                                      AdhkarHubScreen(
                                        initialCategoryKey: adhkarKey,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.rafiqiNote,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                              height: 1.8,
                            ),
                          ),
                        ],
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

  String _periodLabel(AppLocalizations l10n, _RafiqiPeriod period) =>
      switch (period) {
        _RafiqiPeriod.fajr => l10n.prayerFajr,
        _RafiqiPeriod.morning => l10n.rafiqiPeriodMorning,
        _RafiqiPeriod.asr => l10n.prayerAsr,
        _RafiqiPeriod.maghrib => l10n.prayerMaghrib,
        _RafiqiPeriod.night => l10n.rafiqiPeriodNight,
      };

  _PeriodCopy _periodCopy(AppLocalizations l10n, _RafiqiPeriod period) {
    final named = _userName.isNotEmpty;
    return switch (period) {
      _RafiqiPeriod.fajr => _PeriodCopy(
        greeting: named
            ? l10n.rafiqiGreetFajrNamed(_userName)
            : l10n.rafiqiGreetFajr,
        sub: l10n.rafiqiSubFajr,
        heroTitle: l10n.rafiqiHeroFajrTitle,
        heroBody: l10n.rafiqiHeroFajrBody,
        goLabel: l10n.rafiqiHeroFajrGo,
        dhikr: l10n.rafiqiDhikrFajr,
        dhikrSource: l10n.rafiqiDhikrFajrSource,
        destination: const AdhkarHubScreen(initialCategoryKey: 'sabah'),
      ),
      _RafiqiPeriod.morning => _PeriodCopy(
        greeting: named
            ? l10n.rafiqiGreetMorningNamed(_userName)
            : l10n.rafiqiGreetMorning,
        sub: l10n.rafiqiSubMorning,
        heroTitle: l10n.rafiqiHeroMorningTitle,
        heroBody: l10n.rafiqiHeroMorningBody(
          _digits(_wirdDone),
          _digits(_wirdTotal),
        ),
        goLabel: l10n.rafiqiHeroMorningGo,
        dhikr: l10n.rafiqiDhikrMorning,
        dhikrSource: l10n.rafiqiDhikrMorningSource,
        destination: QuranScreen(initialPage: _lastMushafPage),
      ),
      _RafiqiPeriod.asr => _PeriodCopy(
        greeting: named
            ? l10n.rafiqiGreetAsrNamed(_userName)
            : l10n.rafiqiGreetAsr,
        sub: l10n.rafiqiSubAsr,
        heroTitle: l10n.rafiqiHeroAsrTitle,
        heroBody: l10n.rafiqiHeroAsrBody,
        goLabel: l10n.rafiqiHeroAsrGo,
        dhikr: l10n.rafiqiDhikrAsr,
        dhikrSource: l10n.rafiqiDhikrAsrSource,
        destination: const AdhkarHubScreen(initialCategoryKey: 'masaa'),
      ),
      _RafiqiPeriod.maghrib => _PeriodCopy(
        greeting: named
            ? l10n.rafiqiGreetMaghribNamed(_userName)
            : l10n.rafiqiGreetMaghrib,
        sub: l10n.rafiqiSubMaghrib,
        heroTitle: l10n.rafiqiHeroMaghribTitle,
        heroBody: l10n.rafiqiHeroMaghribBody,
        goLabel: l10n.rafiqiHeroMaghribGo,
        dhikr: l10n.rafiqiDhikrMaghrib,
        dhikrSource: l10n.rafiqiDhikrMaghribSource,
        destination: QuranScreen(initialPage: _lastMushafPage),
      ),
      _RafiqiPeriod.night => _PeriodCopy(
        greeting: named
            ? l10n.rafiqiGreetNightNamed(_userName)
            : l10n.rafiqiGreetNight,
        sub: l10n.rafiqiSubNight,
        heroTitle: l10n.rafiqiHeroNightTitle,
        heroBody: l10n.rafiqiHeroNightBody,
        goLabel: l10n.rafiqiHeroNightGo,
        dhikr: l10n.rafiqiDhikrNight,
        dhikrSource: l10n.rafiqiDhikrNightSource,
        destination: const AdhkarHubScreen(initialCategoryKey: 'nawm'),
      ),
    };
  }
}

class _PeriodCopy {
  final String greeting;
  final String sub;
  final String heroTitle;
  final String heroBody;
  final String goLabel;
  final String dhikr;
  final String dhikrSource;
  final Widget destination;

  const _PeriodCopy({
    required this.greeting,
    required this.sub,
    required this.heroTitle,
    required this.heroBody,
    required this.goLabel,
    required this.dhikr,
    required this.dhikrSource,
    required this.destination,
  });
}

class _PeriodChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color card;
  final Color border;
  final Color muted;
  final VoidCallback onTap;

  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.card,
    required this.border,
    required this.muted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: ThalabTouch.min,
      child: Center(
        child: Material(
          color: selected ? ThalabPalette.orange : card,
          shape: StadiumBorder(
            side: BorderSide(color: selected ? ThalabPalette.orange : border),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected ? Colors.white : muted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final String nextStepLabel;
  final String title;
  final String body;
  final String goLabel;
  final String laterLabel;
  final VoidCallback onGo;
  final VoidCallback onLater;

  const _HeroCard({
    required this.nextStepLabel,
    required this.title,
    required this.body,
    required this.goLabel,
    required this.laterLabel,
    required this.onGo,
    required this.onLater,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF1D2A4A), Color(0xFF3B2A6E), Color(0xFF5A3468)],
          stops: [0, 0.7, 1],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3B2A6E).withValues(alpha: 0.2),
            blurRadius: 36,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: -90,
            end: -70,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFF5C86B).withValues(alpha: 0.2),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                nextStepLabel,
                style: const TextStyle(
                  color: Color(0xFFF5C86B),
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFFDF3DF),
                  fontSize: 23,
                  height: 1.45,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                style: const TextStyle(
                  color: Color(0xFFE8D9BD),
                  fontSize: 13.5,
                  height: 1.8,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: onGo,
                      style: FilledButton.styleFrom(
                        backgroundColor: ThalabPalette.orange,
                        foregroundColor: ThalabPalette.onAccent(context),
                        minimumSize: const Size(0, ThalabTouch.min),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        goLabel,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  OutlinedButton(
                    onPressed: onLater,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFFDF3DF),
                      backgroundColor: Colors.white.withValues(alpha: 0.11),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                      minimumSize: const Size(0, ThalabTouch.min),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      laterLabel,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? trailing;
  final Color ink;
  final Color muted;

  const _SectionTitle({
    required this.title,
    this.trailing,
    required this.ink,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: ink,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: TextStyle(
                color: muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class _PathStep extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool done;
  final bool now;
  final bool last;
  final Color ink;
  final Color muted;
  final Color border;
  final String nowLabel;
  final VoidCallback onTap;

  const _PathStep({
    required this.title,
    required this.subtitle,
    required this.done,
    required this.now,
    required this.last,
    required this.ink,
    required this.muted,
    required this.border,
    required this.nowLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: ThalabTouch.min),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: last
                ? null
                : Border(
                    bottom: BorderSide(color: border, style: BorderStyle.solid),
                  ),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: done ? const Color(0xFF2E9E6B) : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: done
                        ? const Color(0xFF2E9E6B)
                        : now
                        ? ThalabPalette.orange
                        : const Color(0xFFE5D3AE),
                    width: 2,
                  ),
                  boxShadow: now
                      ? [
                          BoxShadow(
                            color: ThalabPalette.orange.withValues(alpha: 0.13),
                            blurRadius: 0,
                            spreadRadius: 5,
                          ),
                        ]
                      : null,
                ),
                child: done
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 17,
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: done ? muted : ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (now) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: ThalabPalette.accent(context)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    nowLabel,
                    style: TextStyle(
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accent(context),
                      ),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final double progress;
  final String buttonLabel;
  final Color card;
  final Color border;
  final Color ink;
  final Color muted;
  final VoidCallback onTap;

  const _ProgressCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.progress,
    required this.buttonLabel,
    required this.card,
    required this.border,
    required this.ink,
    required this.muted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: card,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Icon(icon, color: const Color(0xFFD95D14), size: 22),
          ),
          const SizedBox(height: 7),
          Text(
            title,
            style: TextStyle(
              color: ink,
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(color: muted, fontSize: 12, height: 1.6),
          ),
          const SizedBox(height: 11),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: ThalabPalette.border(context),
              valueColor: AlwaysStoppedAnimation<Color>(
                ThalabPalette.accent(context),
              ),
            ),
          ),
          const SizedBox(height: 11),
          const Spacer(),
          FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context)
                  .withValues(alpha: 0.16),
              foregroundColor: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
              minimumSize: const Size(0, ThalabTouch.min),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
              elevation: 0,
            ),
            child: Text(
              buttonLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}
