import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

// material_ui migration is blocked: see lib/main.dart note.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhan_sounds.dart';
import '../../core/fox_mascot.dart';
import '../../core/prayer_calc.dart';
import '../../core/prayer_settings.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../l10n/app_localizations.dart';
import 'adhkar_hub_screen.dart';

/// شاشة الأذان المعتمدة (adhan-screen.html) منفّذة حرفيًا:
/// سماء وقرص وقوس وكثبان ومسجد لكل فرض بألوان المحاكاة نفسها،
/// عدّاد وتقدّم وموجة هادئة، وآية موثقة لكل فرض، وإيقاف فعلي
/// عبر قناة الأذان الحالية. عند انتهاء الأذان تتحول الشاشة
/// لدعاء بعد الأذان وأزرار أذكار بعد الصلاة/إغلاق/إعادة الأذان
/// كما في المحاكاة المعدلة بالضبط (بلا كتم ولا تذكير لاحق). تظهر من إشعار كامل الشاشة عند وقت
/// الأذان (payload ‏adhan:key:whenMs) وفوق القفل عند الإمكان.
///
/// حدود صادقة: أندرويد 14+ قد يحجب الإشعار كامل الشاشة بلا منح
/// USE_FULL_SCREEN_INTENT فيظهر تنبيه عالٍ والضغط عليه يفتح
/// الشاشة نفسها؛ وإذن الإشعارات المرفوض يخفي الإشعار أصلًا
/// (الصوت والخدمة يعملان). لا فكّ لقفل آمن: الشاشة فوقه فقط.

/// مفاتيح الفروض الخمسة بترتيب الشرائح في التصميم المعتمد.
const List<String> adhanScreenPrayerKeys = [
  'fajr',
  'dhuhr',
  'asr',
  'maghrib',
  'isha',
];

/// تحليل حمولة شاشة الأذان تحليلًا صارمًا؛ null لأي قيمة غريبة.
({String prayerKey, int startedMs})? parseAdhanPayload(String payload) {
  final parts = payload.split(':');
  if (parts.length != 3 || parts[0] != 'adhan') return null;
  if (!adhanScreenPrayerKeys.contains(parts[1])) return null;
  final ms = int.tryParse(parts[2]) ?? 0;
  if (ms <= 0) return null;
  return (prayerKey: parts[1], startedMs: ms);
}

/// لوحة فرض واحد كما في المحاكاة المعتمدة بالضبط.
class AdhanPalette {
  final List<Color> sky;
  final List<double> skyStops;
  final double starsOpacity;
  final double orbTopFraction;
  final List<Color> orb;
  final Color glow;
  final Color accent;
  final Color accent2;
  final Color ink;
  final Color muted;
  final Color card;
  final Color line;

  const AdhanPalette({
    required this.sky,
    required this.skyStops,
    required this.starsOpacity,
    required this.orbTopFraction,
    required this.orb,
    required this.glow,
    required this.accent,
    required this.accent2,
    this.ink = const Color(0xFFFFF7EC),
    this.muted = const Color(0xB8FFF7EC),
    this.card = const Color(0x57140E0A),
    this.line = const Color(0x29FFF7EC),
  });

  static AdhanPalette forKey(String key) => switch (key) {
        'dhuhr' => const AdhanPalette(
            sky: [
              Color(0xFF7FB2D9),
              Color(0xFFA8CBE4),
              Color(0xFFE8D9B8),
              Color(0xFFE6C491),
            ],
            skyStops: [0, 0.38, 0.74, 1],
            starsOpacity: 0,
            orbTopFraction: 0.055,
            orb: [Color(0xFFFFFEF4), Color(0xFFFFE9A8), Color(0xFFF6C453)],
            glow: Color(0x73F6C453),
            accent: Color(0xFFFFE1A8),
            accent2: Color(0xFFD99A3D),
            ink: Color(0xFF2E2417),
            muted: Color(0xB82E2417),
            card: Color(0x8CFFFAEE),
            line: Color(0x2E2E2417),
          ),
        'asr' => const AdhanPalette(
            sky: [
              Color(0xFF5D84AD),
              Color(0xFF93A9BD),
              Color(0xFFD9B98A),
              Color(0xFFC98D55),
            ],
            skyStops: [0, 0.40, 0.74, 1],
            starsOpacity: 0,
            orbTopFraction: 0.08,
            orb: [Color(0xFFFFF6DF), Color(0xFFF3CF96), Color(0xFFE0A866)],
            glow: Color(0x61F3CF96),
            accent: Color(0xFFF0C48D),
            accent2: Color(0xFFBD7C3C),
            ink: Color(0xFF33261A),
            muted: Color(0xBD33261A),
            card: Color(0x73FFF8EC),
            line: Color(0x2933261A),
          ),
        'maghrib' => const AdhanPalette(
            sky: [
              Color(0xFF2C2A4A),
              Color(0xFF6B4460),
              Color(0xFFB45F4D),
              Color(0xFFE08A4E),
            ],
            skyStops: [0, 0.42, 0.72, 1],
            starsOpacity: 0.35,
            orbTopFraction: 0.105,
            orb: [Color(0xFFFFE3C2), Color(0xFFF0A868), Color(0xFFD9763F)],
            glow: Color(0x6BF0A868),
            accent: Color(0xFFF2B183),
            accent2: Color(0xFFC96A3F),
          ),
        'isha' => const AdhanPalette(
            sky: [
              Color(0xFF0D1426),
              Color(0xFF1B2742),
              Color(0xFF33415E),
              Color(0xFF4A4A5E),
            ],
            skyStops: [0, 0.46, 0.76, 1],
            starsOpacity: 1,
            orbTopFraction: 0.07,
            orb: [Color(0xFFFFFFFF), Color(0xFFE8ECF4), Color(0xFFB9C2D4)],
            glow: Color(0x4DE8ECF4),
            accent: Color(0xFFD9C39A),
            accent2: Color(0xFFA97E46),
          ),
        // الفجر (والافتراضي لأي مفتاح غريب).
        _ => const AdhanPalette(
            sky: [
              Color(0xFF131C33),
              Color(0xFF2B3350),
              Color(0xFF7A5A52),
              Color(0xFFC98A5A),
            ],
            skyStops: [0, 0.42, 0.72, 1],
            starsOpacity: 0.85,
            orbTopFraction: 0.10,
            orb: [Color(0xFFFFF6DF), Color(0xFFF3CF96), Color(0xFFE0A866)],
            glow: Color(0x59F3CF96),
            accent: Color(0xFFE8B57E),
            accent2: Color(0xFFC47B3E),
          ),
      };
}

String _digits(String s, bool arabic) {
  if (!arabic) return s;
  const eastern = '\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669';
  return s.replaceAllMapped(
      RegExp(r'\d'), (m) => eastern[int.parse(m.group(0)!)]);
}

/// ساعة ١٢ كما في التصميم (٥:١٣)؛ الإنجليزية بأرقام غربية.
String adhanClock(DateTime t, {required bool arabic}) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return _digits('$h:$m', arabic);
}

/// عدّاد د:ثث كما في التصميم (٠:٠٠ / ٢:٣٠).
String adhanElapsed(Duration d, {required bool arabic}) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final m = total ~/ 60;
  final s = (total % 60).toString().padLeft(2, '0');
  return _digits('$m:$s', arabic);
}

/// وقت فرض واحد في شرائح اليوم.
class AdhanDayTime {
  final String key;
  final DateTime time;
  const AdhanDayTime(this.key, this.time);
}

/// بيانات عرض الشاشة (منفصلة عن التحميل لاختبار الواجهة).
class AdhanScreenData {
  final String prayerKey;
  final DateTime prayerTime;
  final String muezzinName;
  final String locationLabel;
  final List<AdhanDayTime> dayTimes;
  final String nextKey;
  final DateTime nextTime;

  const AdhanScreenData({
    required this.prayerKey,
    required this.prayerTime,
    required this.muezzinName,
    required this.locationLabel,
    required this.dayTimes,
    required this.nextKey,
    required this.nextTime,
  });
}

class AdhanScreen extends StatefulWidget {
  final String prayerKey;
  final DateTime startedAt;

  const AdhanScreen({
    super.key,
    required this.prayerKey,
    required this.startedAt,
  });

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen>
    with WidgetsBindingObserver {
  late DateTime _startedAt;
  AdhanScreenData? _data;
  Timer? _ticker;
  Timer? _toastTimer;
  String? _toast;
  Duration _duration = const Duration(seconds: 150);
  bool _seenActive = false;
  bool _finished = false;
  bool _stopped = false;
  bool _muted = false;
  bool _silent = false;
  bool _callMuted = false;
  bool _busy = false;
  final DateTime _openedAt = DateTime.now();

  bool get _running => !_finished && !_stopped;

  @override
  void initState() {
    super.initState();
    _startedAt = widget.startedAt;
    WidgetsBinding.instance.addObserver(this);
    _load();
    _poll();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _poll());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _toastTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // عودة من مكالمة/قفل: حدّث الحالة فورًا لا بعد ثانية.
    if (state == AppLifecycleState.resumed) _poll();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await PrayerSettings.load();
      // نفس سلسلة بدائل الموقع في باقي الشاشات (saved ثم prayer
      // القديم ثم القاهرة) حتى لا تعرض الشاشة مواقيت مكان آخر.
      final lat = prefs.getDouble('saved_lat') ??
          prefs.getDouble('prayer_lat') ??
          30.0444;
      final lng = prefs.getDouble('saved_lng') ??
          prefs.getDouble('prayer_lng') ??
          31.2357;
      final now = DateTime.now();
      final pt = PrayerTimes(
        Coordinates(lat, lng),
        DateComponents.from(now),
        prayerParamsFor(lat, lng),
      );
      final times = <String, DateTime>{
        'fajr': pt.fajr,
        'dhuhr': pt.dhuhr,
        'asr': pt.asr,
        'maghrib': pt.maghrib,
        'isha': pt.isha,
      };
      final idx = adhanScreenPrayerKeys.indexOf(widget.prayerKey);
      final nextKey =
          adhanScreenPrayerKeys[(idx < 0 ? 0 : idx + 1) % 5];
      final nextTime = nextKey == 'fajr'
          ? tomorrowFajr(pt, now)
          : times[nextKey]!;
      // المؤذن المعروض: اختيار الفرض أو افتراضيه (إسلام صبحي
      // للفجر... إلخ)؛ اسم المجدول فعلًا يصل من لقطة الخدمة
      // في _poll ويتقدّم على هذا إن اختلفا.
      final selected = prefs.getString('prayer_muezzin_${widget.prayerKey}') ??
          AdhanSounds.defaultMuezzinFor(widget.prayerKey);
      await UserAdhanSounds.load();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _data = AdhanScreenData(
          prayerKey: widget.prayerKey,
          prayerTime: times[widget.prayerKey] ?? widget.startedAt,
          muezzinName: selected == AdhanSounds.defaultId
              ? l10n.notifMuezzinDefaultName
              : AdhanSounds.nameOf(selected, l10n),
          locationLabel: prefs.getString('saved_loc_name') ??
              l10n.adhanScreenDefaultLocation,
          dayTimes: [
            for (final k in adhanScreenPrayerKeys)
              AdhanDayTime(k, times[k]!),
          ],
          nextKey: nextKey,
          nextTime: nextTime,
        );
      });
    } catch (_) {
      // فشل تحميل المواقيت لا يكسر الشاشة: عرض احتياطي بوقت
      // البدء نفسه وشرائح فارغة تُخفى.
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _data = AdhanScreenData(
          prayerKey: widget.prayerKey,
          prayerTime: widget.startedAt,
          muezzinName: l10n.notifMuezzinDefaultName,
          locationLabel: l10n.adhanScreenDefaultLocation,
          dayTimes: const [],
          nextKey: 'fajr',
          nextTime: widget.startedAt,
        );
      });
    }
  }

  Future<void> _poll() async {
    final state = await RafiqNotificationsService.instance.adhanState();
    if (!mounted || state.isEmpty) {
      if (mounted) setState(() {});
      return;
    }
    final active = state['active'] == true;
    final samePrayer = state['prayerKey'] == widget.prayerKey;
    setState(() {
      if (active && samePrayer) {
        _seenActive = true;
        final durMs = (state['durationMs'] as num?)?.toInt() ?? 0;
        if (durMs > 0) {
          _duration = Duration(milliseconds: durMs);
        }
        _muted = state['userMuted'] == true;
        _callMuted = state['focusMuted'] == true;
        _silent = state['waitingSilent'] == true ||
            (state['followRinger'] == true &&
                state['ringer'] != null &&
                state['ringer'] != 'normal');
        final name = state['muezzinName'];
        if (name is String && name.isNotEmpty && _data != null) {
          final d = _data!;
          _data = AdhanScreenData(
            prayerKey: d.prayerKey,
            prayerTime: d.prayerTime,
            muezzinName: name,
            locationLabel: d.locationLabel,
            dayTimes: d.dayTimes,
            nextKey: d.nextKey,
            nextTime: d.nextTime,
          );
        }
      } else if (_seenActive && !active) {
        // انتهى/أُوقف من الإشعار أو زرار الصوت: الشاشة تعرف.
        _finished = true;
        _silent = false;
        _callMuted = false;
      } else if (!_seenActive &&
          !_stopped &&
          DateTime.now().difference(_openedAt) >
              const Duration(seconds: 20) &&
          DateTime.now().difference(_startedAt) > _duration) {
        // فُتحت الشاشة بعد انتهاء الأذان (ضغطة إشعار متأخرة):
        // حالة الدعاء لا شاشة جارية وهمية. مهلة العشرين ثانية
        // تحمي سباق بدء الخدمة عند الفتح في الوقت نفسه.
        _finished = true;
        _silent = false;
        _callMuted = false;
      }
    });
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  Future<void> _onStopReplay() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      if (_running) {
        final ok = await RafiqNotificationsService.instance.stopAdhan();
        if (!mounted) return;
        if (ok) {
          setState(() {
            _stopped = true;
            _silent = false;
            _callMuted = false;
          });
          _showToast(l10n.adhanScreenStoppedToast);
        }
      } else {
        final ok = await RafiqNotificationsService.instance
            .replayAdhan(widget.prayerKey);
        if (!mounted) return;
        if (ok) {
          setState(() {
            _startedAt = DateTime.now();
            _stopped = false;
            _finished = false;
            _seenActive = false;
            _muted = false;
            _duration = const Duration(seconds: 150);
          });
          _showToast(l10n.adhanScreenPlayingToast);
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onAdhkar() {
    // أذكار بعد الصلاة هي قسم «salah» نفسه الذي تفتحه إشعارات
    // ما بعد الصلاة (adhkar:salah) — وجهة واحدة لا نسخة ثانية.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => const AdhkarHubScreen(initialCategoryKey: 'salah'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data ??
        AdhanScreenData(
          prayerKey: widget.prayerKey,
          prayerTime: widget.startedAt,
          muezzinName: l10n.notifMuezzinDefaultName,
          locationLabel: l10n.adhanScreenDefaultLocation,
          dayTimes: const [],
          nextKey: 'fajr',
          nextTime: widget.startedAt,
        );
    final elapsed = DateTime.now().difference(_startedAt);
    return Scaffold(
      body: Stack(
        children: [
          AdhanScreenView(
            data: data,
            elapsed: elapsed.isNegative ? Duration.zero : elapsed,
            total: _duration,
            running: _running,
            finished: _finished,
            muted: _muted,
            silent: _silent && _running,
            callMuted: _callMuted && _running,
            onStopReplay: _onStopReplay,
            onAdhkar: _onAdhkar,
            onClose: () => Navigator.of(context).maybePop(),
          ),
          if (_toast != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 118,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xEB18110C),
                    border: Border.all(
                        color: AdhanPalette.forKey(widget.prayerKey).line),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _toast!,
                    style: const TextStyle(
                        color: Color(0xFFFFF7EC), fontSize: 13.5),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// العرض الصرف للتصميم المعتمد (قابل للاختبار بلا منصة).
class AdhanScreenView extends StatefulWidget {
  final AdhanScreenData data;
  final Duration elapsed;
  final Duration total;
  final bool running;
  final bool finished;
  final bool muted;
  final bool silent;
  final bool callMuted;
  final VoidCallback onStopReplay;
  final VoidCallback onAdhkar;
  final VoidCallback onClose;

  const AdhanScreenView({
    super.key,
    required this.data,
    required this.elapsed,
    required this.total,
    required this.running,
    required this.finished,
    required this.muted,
    required this.silent,
    required this.callMuted,
    required this.onStopReplay,
    required this.onAdhkar,
    required this.onClose,
  });

  @override
  State<AdhanScreenView> createState() => _AdhanScreenViewState();
}

class _AdhanScreenViewState extends State<AdhanScreenView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave;

  bool get _reducedMotion => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  bool get _waveAnimating =>
      widget.running &&
      !widget.muted &&
      !widget.silent &&
      !widget.callMuted &&
      !_reducedMotion;

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    if (_waveAnimating) _wave.repeat();
  }

  @override
  void didUpdateWidget(AdhanScreenView old) {
    super.didUpdateWidget(old);
    if (_waveAnimating && !_wave.isAnimating) {
      _wave.repeat();
    } else if (!_waveAnimating && _wave.isAnimating) {
      _wave.stop();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  String _period(AppLocalizations l10n, String key) => switch (key) {
        'fajr' => l10n.adhanPeriodMorning,
        'dhuhr' => l10n.adhanPeriodMidday,
        'asr' => l10n.adhanPeriodAfternoon,
        _ => l10n.adhanPeriodEvening,
      };

  Widget _glass(
    AdhanPalette p, {
    required Widget child,
    double radius = 999,
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: p.card,
            border: Border.all(color: p.line),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final d = widget.data;
    final p = AdhanPalette.forKey(d.prayerKey);
    final prayerName = PrayerSettings.labelFor(l10n, d.prayerKey);
    final remain = widget.total - widget.elapsed;
    final progress = widget.total.inMilliseconds <= 0
        ? 0.0
        : (widget.elapsed.inMilliseconds / widget.total.inMilliseconds)
            .clamp(0.0, 1.0);
    final statusText = widget.finished
        ? l10n.adhanScreenCompleted
        : widget.callMuted
            ? l10n.adhanScreenCallMuted
            : widget.silent
                ? l10n.adhanScreenSilent
                : widget.muted
                    ? l10n.adhanScreenAudioMuted
                    : l10n.adhanScreenRunning;
    final muezzinFull = l10n.adhanScreenMuezzin(d.muezzinName);
    final nameAt = muezzinFull.indexOf(d.muezzinName);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(minScaleFactor: 0.85, maxScaleFactor: 1.25),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          final w = constraints.maxWidth;
          final scale = (h / 812).clamp(0.72, 1.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: p.sky,
                    stops: p.skyStops,
                  ),
                ),
              ),
              if (p.starsOpacity > 0)
                CustomPaint(painter: _StarsPainter(p.starsOpacity)),
              Positioned(
                top: h * p.orbTopFraction,
                left: w / 2 - 37,
                child: Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.24, -0.3),
                      colors: p.orb,
                      stops: const [0, 0.58, 1],
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: p.glow, blurRadius: 60, spreadRadius: 18),
                    ],
                  ),
                ),
              ),
              // القوس المزدوج حول القرص كما في المحاكاة.
              Positioned(
                top: h * 0.095,
                left: w / 2 - 125,
                child: IgnorePointer(
                  child: Container(
                    width: 250,
                    height: 330,
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                            color: p.ink.withValues(alpha: 0.28), width: 1.5),
                        left: BorderSide(
                            color: p.ink.withValues(alpha: 0.28), width: 1.5),
                        right: BorderSide(
                            color: p.ink.withValues(alpha: 0.28), width: 1.5),
                      ),
                      borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(125)),
                    ),
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                              color: p.ink.withValues(alpha: 0.14)),
                          left: BorderSide(
                              color: p.ink.withValues(alpha: 0.14)),
                          right: BorderSide(
                              color: p.ink.withValues(alpha: 0.14)),
                        ),
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(115)),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 210,
                child: CustomPaint(painter: _DunesPainter()),
              ),
              SafeArea(
                // شاشة صغيرة/خط كبير: تمرير هادئ بدل فيض يكسر
                // التخطيط؛ على المقاس المعتمد لا تمرير فعليًا.
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: h - 80),
                    child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Image.asset(
                            foxTransparentAsset,
                            width: 36,
                            height: 36,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.adhanScreenBrand,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: _glass(
                              p,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.location_on,
                                      size: 14, color: p.muted),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      d.locationLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: p.muted, fontSize: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Semantics(
                            button: true,
                            label: l10n.adhanScreenClose,
                            child: InkWell(
                              onTap: widget.onClose,
                              borderRadius: BorderRadius.circular(999),
                              child: _glass(
                                p,
                                padding: const EdgeInsets.all(7),
                                child: Icon(Icons.close,
                                    size: 16, color: p.muted),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 84 * scale),
                      Text(
                        widget.finished
                            ? l10n.adhanScreenFinished
                            : l10n.adhanScreenKicker,
                        style: TextStyle(
                          color: p.accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        prayerName,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: (widget.finished ? 44 : 64) * scale,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          shadows: const [
                            Shadow(
                                color: Color(0x59000000),
                                blurRadius: 30,
                                offset: Offset(0, 6)),
                          ],
                        ),
                      ),
                      Text(
                        d.prayerKey == 'fajr'
                            ? l10n.adhanScreenPhraseFajr
                            : l10n.adhanScreenPhrase,
                        style: TextStyle(color: p.muted, fontSize: 15.5),
                      ),
                      const SizedBox(height: 14),
                      _glass(
                        p,
                        radius: 18,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 9),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              adhanClock(d.prayerTime, arabic: arabic),
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _period(l10n, d.prayerKey),
                              style: TextStyle(color: p.muted, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(color: p.muted, fontSize: 14),
                          children: nameAt < 0
                              ? [TextSpan(text: muezzinFull)]
                              : [
                                  TextSpan(
                                      text: muezzinFull.substring(0, nameAt)),
                                  TextSpan(
                                    text: d.muezzinName,
                                    style: TextStyle(
                                        color: p.ink,
                                        fontWeight: FontWeight.w700),
                                  ),
                                  TextSpan(
                                      text: muezzinFull.substring(
                                          nameAt + d.muezzinName.length)),
                                ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Opacity(
                        opacity: widget.finished ? 0.25 : 1,
                        child: SizedBox(
                        height: 44,
                        child: AnimatedBuilder(
                          animation: _wave,
                          builder: (context, _) {
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                for (int i = 0; i < 28; i++) ...[
                                  if (i > 0) const SizedBox(width: 4),
                                  _waveBar(p, i),
                                ],
                              ],
                            );
                          },
                        ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          height: 6,
                          color: p.ink.withValues(alpha: 0.18),
                          child: FractionallySizedBox(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: progress,
                            heightFactor: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                    colors: [p.accent2, p.accent]),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            adhanElapsed(widget.elapsed, arabic: arabic),
                            style: TextStyle(
                              color: p.muted,
                              fontSize: 12,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          Flexible(
                            child: Text(
                              statusText,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.muted, fontSize: 12),
                            ),
                          ),
                          Text(
                            adhanElapsed(
                                remain.isNegative ? Duration.zero : remain,
                                arabic: arabic),
                            style: TextStyle(
                              color: p.muted,
                              fontSize: 12,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (!widget.finished) ...[
                        _duaCard(
                          p,
                          label: l10n.adhanScreenVerseLabel,
                          text: _verse(l10n, d.prayerKey).$1,
                          source: _verse(l10n, d.prayerKey).$2,
                          done: false,
                        ),
                        const SizedBox(height: 10),
                        _primaryButton(
                          p,
                          label: widget.running
                              ? l10n.adhanScreenStop
                              : l10n.adhanScreenReplay,
                          onTap: widget.onStopReplay,
                        ),
                      ] else ...[
                        _duaCard(
                          p,
                          label: l10n.adhanScreenAfterDuaLabel,
                          text: l10n.adhanScreenAfterDua,
                          source: l10n.adhanScreenAfterDuaSource,
                          done: true,
                        ),
                        const SizedBox(height: 10),
                        _primaryButton(
                          p,
                          label: l10n.adhanScreenAdhkarAfter,
                          onTap: widget.onAdhkar,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _ghostButton(
                                p,
                                label: l10n.adhanScreenCloseShort,
                                onTap: widget.onClose,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _ghostButton(
                                p,
                                label: l10n.adhanScreenReplayShort,
                                onTap: widget.onStopReplay,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Spacer(),
                      if (d.dayTimes.isNotEmpty && !widget.finished) ...[
                        _glass(
                          p,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 7),
                          child: Text(
                            l10n.adhanScreenNext(
                              PrayerSettings.labelFor(l10n, d.nextKey),
                              '${adhanClock(d.nextTime, arabic: arabic)} '
                              '${_period(l10n, d.nextKey)}',
                            ),
                            style: TextStyle(color: p.muted, fontSize: 13),
                          ),
                        ),
                      ],
                      if (d.dayTimes.isNotEmpty) ...[
                        if (!widget.finished) const SizedBox(height: 12),
                        Row(
                          children: [
                            for (int i = 0; i < d.dayTimes.length; i++) ...[
                              if (i > 0) const SizedBox(width: 7),
                              Expanded(child: _chip(p, l10n, arabic, d.dayTimes[i])),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _waveBar(AdhanPalette p, int i) {
    final double height;
    final double opacity;
    if (_waveAnimating) {
      final phase = (_wave.value + i * 0.07 / 1.15) % 1.0;
      final k = math.sin(math.pi * phase);
      height = 10 + 28 * k;
      opacity = 0.55 + 0.45 * k;
    } else {
      // ساكنة عند الصامت/المكالمة/تقليل الحركة: موجة ثابتة هادئة.
      height = 10 + 14 * (0.5 + 0.5 * math.sin(i * 0.9));
      opacity = 0.55;
    }
    return Container(
      width: 4,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            p.accent.withValues(alpha: opacity),
            p.accent2.withValues(alpha: opacity),
          ],
        ),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  /// آية الفرض ومصدرها كما في المحاكاة المعدلة بالضبط.
  (String, String) _verse(AppLocalizations l10n, String key) =>
      switch (key) {
        'dhuhr' => (
            l10n.adhanScreenVerseDhuhr,
            l10n.adhanScreenVerseDhuhrSource
          ),
        'asr' => (l10n.adhanScreenVerseAsr, l10n.adhanScreenVerseAsrSource),
        'maghrib' => (
            l10n.adhanScreenVerseMaghrib,
            l10n.adhanScreenVerseMaghribSource
          ),
        'isha' => (l10n.adhanScreenVerseIsha, l10n.adhanScreenVerseIshaSource),
        _ => (l10n.adhanScreenVerseFajr, l10n.adhanScreenVerseFajrSource),
      };

  Widget _duaCard(
    AdhanPalette p, {
    required String label,
    required String text,
    required String source,
    required bool done,
  }) {
    return _glass(
      p,
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: p.accent,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.ink,
              fontSize: done ? 15.5 : 16.5,
              height: done ? 1.75 : 1.9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            source,
            style: TextStyle(color: p.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _primaryButton(
    AdhanPalette p, {
    required String label,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.accent, p.accent2],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: p.accent2.withValues(alpha: 0.38),
                  blurRadius: 34,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF2A1A0D),
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ghostButton(
    AdhanPalette p, {
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Ink(
          decoration: BoxDecoration(
            color: p.card,
            border: Border.all(color: p.line),
            borderRadius: BorderRadius.circular(17),
          ),
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Text(
            label,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.ink,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(
      AdhanPalette p, AppLocalizations l10n, bool arabic, AdhanDayTime t) {
    final active = t.key == widget.data.prayerKey;
    final chip = Container(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
      decoration: BoxDecoration(
        gradient: active
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [p.accent, p.accent2],
              )
            : null,
        color: active ? null : p.card,
        border: Border.all(color: active ? Colors.transparent : p.line),
        borderRadius: BorderRadius.circular(16),
        boxShadow: active
            ? [
                BoxShadow(
                  color: p.accent2.withValues(alpha: 0.35),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              PrayerSettings.labelFor(l10n, t.key),
              maxLines: 1,
              style: TextStyle(
                color: active ? const Color(0xFF2A1A0D) : p.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              adhanClock(t.time, arabic: arabic),
              maxLines: 1,
              style: TextStyle(
                color: active ? const Color(0xFF2A1A0D) : p.muted,
                fontSize: 11,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
    return active
        ? Transform.translate(offset: const Offset(0, -3), child: chip)
        : chip;
  }
}

class _StarsPainter extends CustomPainter {
  final double opacity;
  const _StarsPainter(this.opacity);

  // مواضع نجوم المحاكاة نفسها (نسب مئوية، نصف قطر).
  static const _stars = <(double, double, double)>[
    (0.12, 0.09, 1.5),
    (0.28, 0.16, 1),
    (0.46, 0.07, 1.5),
    (0.63, 0.13, 1),
    (0.79, 0.08, 1.5),
    (0.90, 0.19, 1),
    (0.18, 0.27, 1),
    (0.71, 0.25, 1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: opacity);
    for (final s in _stars) {
      canvas.drawCircle(
          Offset(size.width * s.$1, size.height * s.$2), s.$3 / 2 + 0.4, paint);
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) => old.opacity != opacity;
}

/// الكثبان والمسجد بمسارات SVG المحاكاة نفسها (viewBox 375x210).
class _DunesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 375;
    final sy = size.height / 210;
    Offset o(double x, double y) => Offset(x * sx, y * sy);

    Path dune(double y0, double cx1, double cy1, double x1, double y1,
        double cx2, double cy2, double x2, double y2) {
      return Path()
        ..moveTo(0, y0 * sy)
        ..quadraticBezierTo(cx1 * sx, cy1 * sy, x1 * sx, y1 * sy)
        ..quadraticBezierTo(cx2 * sx, cy2 * sy, x2 * sx, y2 * sy)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
    }

    canvas.drawPath(
      dune(120, 90, 70, 190, 105, 282, 97, 375, 95),
      Paint()..color = const Color(0x5918100C),
    );
    canvas.drawPath(
      dune(160, 110, 115, 220, 145, 297, 142, 375, 140),
      Paint()..color = const Color(0x8C120C09),
    );

    final mosque = Paint()..color = const Color(0xC70E0A08);
    // جسم المسجد وقبته وهلاله.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(150 * sx, 128 * sy, 76 * sx, 52 * sy),
        Radius.circular(4 * sx),
      ),
      mosque,
    );
    final dome = Path()
      ..moveTo(188 * sx, 82 * sy)
      ..quadraticBezierTo(214 * sx, 104 * sy, 218 * sx, 128 * sy)
      ..lineTo(158 * sx, 128 * sy)
      ..quadraticBezierTo(162 * sx, 104 * sy, 188 * sx, 82 * sy)
      ..close();
    canvas.drawPath(dome, mosque);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(186 * sx, 68 * sy, 4 * sx, 18 * sy),
        Radius.circular(2 * sx),
      ),
      mosque,
    );
    canvas.drawCircle(o(188, 64), 4 * sx, mosque);
    // المئذنتان.
    for (final x in [128.0, 238.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x * sx, 104 * sy, 10 * sx, 76 * sy),
          Radius.circular(3 * sx),
        ),
        mosque,
      );
      final tip = Path()
        ..moveTo((x + 5) * sx, 86 * sy)
        ..lineTo((x + 13) * sx, 104 * sy)
        ..lineTo((x - 3) * sx, 104 * sy)
        ..close();
      canvas.drawPath(tip, mosque);
    }
    // نافذتان مضيئتان.
    final window = Paint()..color = const Color(0xE6F3CF96);
    for (final x in [172.0, 196.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x * sx, 146 * sy, 9 * sx, 14 * sy),
          Radius.circular(4 * sx),
        ),
        window,
      );
    }
  }

  @override
  bool shouldRepaint(_DunesPainter old) => false;
}
