import 'dart:async';
import 'dart:math' as math;

// material_ui migration is blocked: see lib/main.dart note.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/transitions.dart';
import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhan_sounds.dart';
import '../../core/fox_mascot.dart';
import '../../core/prayer_calc.dart';
import '../../core/prayer_settings.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../l10n/app_localizations.dart';
import 'adhkar_hub_screen.dart';
import 'qibla_screen.dart';

/// شاشة الأذان «مدار الشمس» (فكرة ٥) بخط SA Hazm:
/// الفرض ووقته في قلب قرص شمسي والمواقيت الستة أقمار
/// حوله، المؤذن، الآية بشكل ويدجت، أذكار بعد الصلاة
/// أسطوانية وجنبها القبلة دائرية بدرجتها الحقيقية،
/// وإيقاف فعلي عبر قناة الأذان الحالية. بلا عبارة نداء
/// وبلا موجة ولا عدّاد ولا شريط تقدم. القياسات متجاوبة
/// مع الارتفاع والعرض ومقياس الخط بلا قص ولا تمرير.
/// عند انتهاء الأذان: دعاء بعد الأذان وأذكار وإغلاق
/// (بلا إعادة أذان، وبلا كتم ولا تذكير لاحق). تظهر من
/// إشعار كامل الشاشة (payload ‏adhan:key:whenMs) وفوق
/// القفل عند الإمكان.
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

/// لوحة فرض واحد كما في محاكاة v3 المعتمدة بالضبط.
class AdhanPalette {
  final List<Color> sky;
  final List<double> skyStops;
  final double starsOpacity;
  final List<Color> orb;
  final Color glow;
  final Color accent;
  final Color accent2;
  final Color ink;
  final Color muted;
  final Color card;
  final Color line;
  final Color arch;
  final Color mosque;
  final Color hill;
  final Color door;
  final Color btn;
  final Color btnHi;
  final Color btnInk;
  final bool moon;

  const AdhanPalette({
    required this.sky,
    required this.skyStops,
    required this.starsOpacity,
    required this.orb,
    required this.glow,
    required this.accent,
    required this.accent2,
    required this.ink,
    required this.muted,
    required this.card,
    required this.line,
    required this.arch,
    required this.mosque,
    required this.hill,
    required this.door,
    required this.btn,
    required this.btnHi,
    required this.btnInk,
    this.moon = false,
  });

  static AdhanPalette forKey(String key) => switch (key) {
        'dhuhr' => const AdhanPalette(
            sky: [Color(0xFF8FC7E8), Color(0xFFC4E2F2), Color(0xFFF2E3C2)],
            skyStops: [0, 0.48, 1],
            starsOpacity: 0,
            orb: [Color(0xFFFFF3B0), Color(0xFFFFD968)],
            glow: Color(0x8CFFD664),
            accent: Color(0xFF9A6224),
            accent2: Color(0xFFC9853E),
            ink: Color(0xFF2E2417),
            muted: Color(0xCC2E2417),
            card: Color(0x8CFFFCF4),
            line: Color(0x33785A32),
            arch: Color(0x4D785A32),
            mosque: Color(0xFF7A5A36),
            hill: Color(0x8CA8C8A0),
            door: Color(0xFFFFF3D6),
            btn: Color(0xFFC9853E),
            btnHi: Color(0xFFE6AC63),
            btnInk: Color(0xFFFFF8EC),
          ),
        'asr' => const AdhanPalette(
            sky: [Color(0xFF7FB2D9), Color(0xFFD9C49A), Color(0xFFF0C184)],
            skyStops: [0, 0.55, 1],
            starsOpacity: 0,
            orb: [Color(0xFFFFE9A8), Color(0xFFFFC95E)],
            glow: Color(0x8CFFBE5A),
            accent: Color(0xFF96590F),
            accent2: Color(0xFFC07C2E),
            ink: Color(0xFF33240F),
            muted: Color(0xCC33240F),
            card: Color(0x85FFFAEE),
            line: Color(0x38825A28),
            arch: Color(0x52825A28),
            mosque: Color(0xFF6E4F2A),
            hill: Color(0x8CB5A06A),
            door: Color(0xFFFFE9BD),
            btn: Color(0xFFC07C2E),
            btnHi: Color(0xFFE0A355),
            btnInk: Color(0xFFFFF8EC),
          ),
        'maghrib' => const AdhanPalette(
            sky: [
              Color(0xFF2E2A55),
              Color(0xFF6B4470),
              Color(0xFFC96F4E),
              Color(0xFFEDA35F)
            ],
            skyStops: [0, 0.48, 0.82, 1],
            starsOpacity: 0.35,
            orb: [Color(0xFFFFDCA8), Color(0xFFFFB26B)],
            glow: Color(0x80FFA05A),
            accent: Color(0xFFF4C184),
            accent2: Color(0xFFE08E4C),
            ink: Color(0xFFF9EEDE),
            muted: Color(0xCCF9EEDE),
            card: Color(0x1CFFF0DC),
            line: Color(0x3DFFF0DC),
            arch: Color(0x61FFE2BE),
            mosque: Color(0xFF241D42),
            hill: Color(0x8C3A2A52),
            door: Color(0xFFF4C184),
            btn: Color(0xFFE08E4C),
            btnHi: Color(0xFFF4B878),
            btnInk: Color(0xFF331D0A),
          ),
        'isha' => const AdhanPalette(
            sky: [Color(0xFF0D1526), Color(0xFF1C2C4D), Color(0xFF33486E)],
            skyStops: [0, 0.55, 1],
            starsOpacity: 1,
            orb: [Color(0xFFFFFAF0), Color(0xFFF0E2C0)],
            glow: Color(0x52E6D2AA),
            accent: Color(0xFFE3B978),
            accent2: Color(0xFFC98F4A),
            ink: Color(0xFFF2E9D8),
            muted: Color(0xCCF2E9D8),
            card: Color(0x17F0E8D6),
            line: Color(0x33F0E8D6),
            arch: Color(0x52F0E2C4),
            mosque: Color(0xFF0A1120),
            hill: Color(0x8C16233D),
            door: Color(0xFFE3B978),
            btn: Color(0xFFC98F4A),
            btnHi: Color(0xFFE5B878),
            btnInk: Color(0xFF2A1A08),
            moon: true,
          ),
        // الفجر (والافتراضي لأي مفتاح غريب).
        _ => const AdhanPalette(
            sky: [
              Color(0xFF141F38),
              Color(0xFF2C3D63),
              Color(0xFF7A5A63),
              Color(0xFFC98A5E)
            ],
            skyStops: [0, 0.46, 0.78, 1],
            starsOpacity: 0.9,
            orb: [Color(0xFFFFF6E2), Color(0xFFF3D9AE)],
            glow: Color(0x59F3C98C),
            accent: Color(0xFFEEBD8A),
            accent2: Color(0xFFD99A55),
            ink: Color(0xFFF6ECDD),
            muted: Color(0xCCF6ECDD),
            card: Color(0x1AFFF6E6),
            line: Color(0x38FFF6E6),
            arch: Color(0x59FFF0D6),
            mosque: Color(0xFF101A30),
            hill: Color(0x8C1B2745),
            door: Color(0xFFEEBD8A),
            btn: Color(0xFFD99A55),
            btnHi: Color(0xFFF0BC7E),
            btnInk: Color(0xFF2C1C0D),
            moon: true,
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
  final double qiblaDegrees;

  const AdhanScreenData({
    required this.prayerKey,
    required this.prayerTime,
    required this.muezzinName,
    required this.locationLabel,
    required this.dayTimes,
    required this.nextKey,
    required this.nextTime,
    this.qiblaDegrees = 136,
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
            AdhanDayTime('fajr', times['fajr']!),
            AdhanDayTime('sunrise', pt.sunrise),
            for (final k in adhanScreenPrayerKeys.skip(1))
              AdhanDayTime(k, times[k]!),
          ],
          nextKey: nextKey,
          nextTime: nextTime,
          qiblaDegrees: Qibla(Coordinates(lat, lng)).direction,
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
            qiblaDegrees: d.qiblaDegrees,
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
      ThalabPageRoute(
        builder: (_) => const AdhkarHubScreen(initialCategoryKey: 'salah'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final done = _finished || _stopped;
    final elapsed = done
        ? _duration
        : DateTime.now().difference(_startedAt);
    return Stack(
      fit: StackFit.expand,
      children: [
        AdhanScreenView(
          data: d,
          elapsed: elapsed.isNegative ? Duration.zero : elapsed,
          total: _duration,
          running: _running,
          finished: done,
          muted: _muted,
          silent: _silent,
          callMuted: _callMuted,
          onStopReplay: _onStopReplay,
          onAdhkar: _onAdhkar,
          onQibla: () => Navigator.of(context).push(
            ThalabPageRoute(builder: (_) => const QiblaScreen()),
          ),
          onClose: () => Navigator.of(context).maybePop(),
        ),
        if (_toast != null)
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: IgnorePointer(
              child: Center(
                child: Material(
                  color: Colors.black.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    child: Text(
                      _toast!,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// قياسات مدار الشمس (فكرة ٥): القطر من العرض والارتفاع
/// ومقياس الخط معًا، والأقمار الستة حول الفرض بلا قص.
class _AdhanMetrics {
  final double padH;
  final double gap;
  final double orbit;
  final double satellite;
  final double verseH;
  final double verseSize;
  final double buttonH;
  final bool compact;
  final bool tall;

  const _AdhanMetrics({
    required this.padH,
    required this.gap,
    required this.orbit,
    required this.satellite,
    required this.verseH,
    required this.verseSize,
    required this.buttonH,
    required this.compact,
    required this.tall,
  });

  factory _AdhanMetrics.of({
    required double width,
    required double height,
    required double textScale,
    required bool finished,
  }) {
    final largeText = textScale > 1.12;
    final compact = height < 680 || largeText;
    final tall = height >= 880;
    var orbit = math.min(width - 72, height * (compact ? 0.335 : 0.372));
    if (largeText) orbit -= 18;
    return _AdhanMetrics(
      padH: width < 340 ? 16 : 22,
      gap: compact ? 7 : tall ? 16 : 12,
      orbit: orbit.clamp(168.0, tall ? 322.0 : 302.0),
      satellite: compact ? 50 : 60,
      verseH: (compact ? 92.0 : tall ? 152.0 : 132.0) +
          (finished && !compact ? 18 : 0),
      verseSize: compact ? 16 : tall ? 20.5 : 19,
      buttonH: compact ? 52 : 60,
      compact: compact,
      tall: tall,
    );
  }
}

/// عرض شاشة الأذان «مدار الشمس» (فكرة ٥ بخط SA Hazm):
/// الفرض ووقته في قلب قرص شمسي، والمواقيت الستة أقمار
/// حوله والجاري مميز، ثم المؤذن، فالآية بشكل ويدجت،
/// فأذكار بعد الصلاة أسطوانية وجنبها القبلة دائرية
/// بدرجتها الحقيقية، وزر الإيقاف (أو الإغلاق بعد الانتهاء)
/// تحتها. بلا عبارة نداء وبلا موجة ولا عدّاد ولا شريط.
/// الحالة الصامتة/المكالمة/الكتم تظهر سطرًا هادئًا فقط.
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
  final VoidCallback? onQibla;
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
    this.onQibla,
    required this.onClose,
  });

  @override
  State<AdhanScreenView> createState() => _AdhanScreenViewState();
}

class _AdhanScreenViewState extends State<AdhanScreenView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter;
  bool _entered = false;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceMotion) {
      _enter.value = 1;
      _entered = true;
    } else if (!_entered) {
      _entered = true;
      _enter.forward();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  Color _surface(AdhanPalette p, [double boost = 0]) {
    final alpha = (p.card.a + 0.30 + boost).clamp(0.0, 1.0);
    return Color.alphaBlend(p.card.withValues(alpha: alpha), p.sky[1]);
  }

  Widget _reveal(Widget child, double begin) {
    return AnimatedBuilder(
      animation: _enter,
      child: child,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(
          Interval(begin, math.min(1.0, begin + 0.55)).transform(_enter.value),
        );
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 10),
            child: child,
          ),
        );
      },
    );
  }

  Widget _topBar(AdhanPalette p, AppLocalizations l10n, AdhanScreenData d) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Image.asset(foxTransparentAsset, width: 38, height: 38),
          const SizedBox(width: 8),
          Flexible(
            flex: 3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                l10n.adhanScreenBrand,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: _surface(p),
                border: Border.all(color: p.accent.withValues(alpha: 0.22)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_on, size: 14, color: p.accent),
                  const SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        d.locationLabel,
                        key: const Key('adhan-location'),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onClose,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _surface(p),
                    border:
                        Border.all(color: p.accent.withValues(alpha: 0.22)),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close, size: 18, color: p.ink),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _period(AppLocalizations l10n, String key) => switch (key) {
        'fajr' => l10n.adhanPeriodMorning,
        'dhuhr' => l10n.adhanPeriodMidday,
        'asr' => l10n.adhanPeriodAfternoon,
        _ => l10n.adhanPeriodEvening,
      };

  /// مدار الشمس: قرص الفرض في القلب والأقمار الستة حوله.
  Widget _orbit(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanScreenData d,
    _AdhanMetrics m,
    String prayerName,
  ) {
    final size = m.orbit + m.satellite;
    final core = m.orbit - m.satellite * 0.72;
    return Center(
      child: SizedBox(
        key: const Key('adhan-orbit'),
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // حلقة المدار المنقطة.
            Positioned(
              left: m.satellite / 2,
              top: m.satellite / 2,
              width: m.orbit,
              height: m.orbit,
              child: CustomPaint(
                painter: _OrbitRingPainter(p.accent.withValues(alpha: 0.45)),
              ),
            ),
            if (p.starsOpacity > 0)
              Positioned.fill(
                child: CustomPaint(painter: _StarsPainter(p.starsOpacity)),
              ),
            // قلب الشمس: التمهيد والفرض والوقت.
            Center(
              child: Container(
                width: core,
                height: core,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.25, -0.3),
                    colors: [p.orb.first, p.orb.last, p.btn],
                    stops: const [0, 0.62, 1],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: p.glow,
                      blurRadius: 34,
                      spreadRadius: 8,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.finished
                            ? l10n.adhanScreenFinished
                            : l10n.adhanScreenKicker,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: p.btnInk.withValues(alpha: 0.85),
                          fontSize: m.compact ? 12.5 : 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        prayerName,
                        key: const Key('adhan-prayer-name'),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: p.btnInk,
                          fontSize: m.compact ? 38 : 54,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${adhanClock(d.prayerTime, arabic: arabic)} '
                        '${_period(l10n, d.prayerKey)}',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: p.btnInk,
                          fontSize: m.compact ? 15 : 19,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // الأقمار الستة على محيط المدار.
            for (int i = 0; i < d.dayTimes.length && i < 6; i++)
              _satellite(p, l10n, arabic, d.dayTimes[i], i, m, size),
          ],
        ),
      ),
    );
  }

  Widget _satellite(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanDayTime t,
    int index,
    _AdhanMetrics m,
    double size,
  ) {
    final active = t.key == widget.data.prayerKey;
    final angle = -math.pi / 2 + index * math.pi / 3;
    final radius = m.orbit / 2;
    final cx = size / 2 + radius * math.cos(angle);
    final cy = size / 2 + radius * math.sin(angle);
    return Positioned(
      left: cx - m.satellite / 2,
      top: cy - m.satellite / 2,
      width: m.satellite,
      height: m.satellite,
      child: Container(
        key: ValueKey<String>('adhan-day-${t.key}'),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: active
              ? LinearGradient(colors: [p.btnHi, p.btn])
              : null,
          color: active ? null : _surface(p, 0.18),
          border: Border.all(
            color: p.accent.withValues(alpha: active ? 0.65 : 0.35),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  t.key == 'sunrise'
                      ? l10n.prayerSunrise
                      : PrayerSettings.labelFor(l10n, t.key),
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: active ? p.btnInk : p.muted,
                    fontSize: m.compact ? 11 : 12.5,
                    height: 1.25,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  adhanClock(t.time, arabic: arabic),
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: active ? p.btnInk : p.ink,
                    fontSize: m.compact ? 12 : 13.5,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// الآية/الدعاء بشكل ويدجت: شارة فوق ونص ومصدر.
  Widget _verseWidget(
    AdhanPalette p,
    _AdhanMetrics m, {
    required String label,
    required String text,
    required String source,
    required bool done,
  }) {
    return Container(
      key: const Key('adhan-verse-card'),
      width: double.infinity,
      height: m.verseH,
      padding: EdgeInsets.symmetric(
        horizontal: 18,
        vertical: m.compact ? 9 : 14,
      ),
      decoration: BoxDecoration(
        color: _surface(p),
        border: Border.all(color: p.accent.withValues(alpha: 0.22)),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: p.accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: m.compact ? 240 : 300,
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: done ? m.verseSize - 1.5 : m.verseSize,
                      height: 1.9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (source.isNotEmpty)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                source,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(color: p.muted, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }

  /// أذكار بعد الصلاة أسطوانية وجنبها القبلة دائرية بدرجتها.
  Widget _adhkarQiblaRow(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanScreenData d,
    _AdhanMetrics m,
  ) {
    final degrees = _digits(
      '${d.qiblaDegrees.round()}°',
      arabic,
    );
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: l10n.adhanScreenAdhkarAfter,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onAdhkar,
                borderRadius: BorderRadius.circular(999),
                child: Ink(
                  height: m.buttonH + 4,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [p.btnHi, p.btn]),
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: p.btn.withValues(alpha: 0.35),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          l10n.adhanScreenAdhkarAfter,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: p.btnInk,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: l10n.prayerWidgetShortcutQibla,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('adhan-qibla'),
              onTap: widget.onQibla,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: m.buttonH + 4,
                height: m.buttonH + 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _surface(p, 0.10),
                  border: Border.all(
                    color: p.accent.withValues(alpha: 0.40),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.explore_rounded, size: 19, color: p.accent),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          degrees,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 13,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          l10n.prayerWidgetShortcutQibla,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: p.muted,
                            fontSize: 11,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stopCloseButton(
    AdhanPalette p,
    AppLocalizations l10n,
    _AdhanMetrics m,
  ) {
    final label =
        widget.finished ? l10n.adhanScreenCloseShort : l10n.adhanScreenStop;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.finished ? widget.onClose : widget.onStopReplay,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            height: m.buttonH - 4,
            decoration: BoxDecoration(
              color: _surface(p),
              border: Border.all(color: p.accent.withValues(alpha: 0.30)),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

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

  @override
  Widget build(BuildContext context) {
    // الشاشة تُدفع فوق أي شاشة بلا Scaffold: Material شفاف
    // وإلغاء زخرفة النص، وخط SA Hazm صراحة على الشاشة كلها.
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle.merge(
        style: const TextStyle(
          decoration: TextDecoration.none,
          fontFamily: 'SA Hazm',
        ),
        child: Builder(builder: _buildBody),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final d = widget.data;
    final p = AdhanPalette.forKey(d.prayerKey);
    final prayerName = PrayerSettings.labelFor(l10n, d.prayerKey);
    // بلا «جارٍ الآن»: الحالة تظهر فقط صامت/مكالمة/كتم/اكتمل.
    final statusText = widget.finished
        ? l10n.adhanScreenCompleted
        : widget.callMuted
            ? l10n.adhanScreenCallMuted
            : widget.silent
                ? l10n.adhanScreenSilent
                : widget.muted
                    ? l10n.adhanScreenAudioMuted
                    : null;
    final statusIcon = widget.finished
        ? Icons.check_circle_outline
        : widget.callMuted
            ? Icons.call_outlined
            : widget.silent
                ? Icons.notifications_off_outlined
                : Icons.volume_off_outlined;
    final muezzinFull = l10n.adhanScreenMuezzin(d.muezzinName);
    final nameAt = muezzinFull.indexOf(d.muezzinName);
    final muezzinLabel =
        nameAt > 0 ? muezzinFull.substring(0, nameAt).trim() : '';
    final maxScale = MediaQuery.sizeOf(context).height < 680 ? 1.15 : 1.3;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(minScaleFactor: 0.9, maxScaleFactor: maxScale),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          final w = constraints.maxWidth;
          final textScale = MediaQuery.textScalerOf(context).scale(100) / 100;
          final m = _AdhanMetrics.of(
            width: w,
            height: h,
            textScale: textScale,
            finished: widget.finished,
          );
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
              Positioned(
                top: h * 0.06,
                left: w * 0.08,
                right: w * 0.08,
                height: h * 0.46,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          p.glow.withValues(alpha: 0.30),
                          p.glow.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(m.padH, 12, m.padH, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _topBar(p, l10n, d),
                      const Spacer(),
                      _reveal(
                          _orbit(p, l10n, arabic, d, m, prayerName), 0),
                      SizedBox(height: m.gap),
                      _reveal(
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (muezzinLabel.isNotEmpty) ...[
                                    Text(
                                      muezzinLabel,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        color: p.muted,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    d.muezzinName,
                                    key: const Key('adhan-muezzin-name'),
                                    maxLines: 1,
                                    softWrap: false,
                                    style: TextStyle(
                                      color: p.ink,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (statusText != null) ...[
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(statusIcon,
                                        size: 15, color: p.accent),
                                    const SizedBox(width: 5),
                                    Text(
                                      statusText,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        color: p.accent,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        0.14,
                      ),
                      SizedBox(height: m.gap),
                      _reveal(
                        AnimatedSwitcher(
                          duration: _reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 350),
                          child: KeyedSubtree(
                            key: ValueKey<bool>(widget.finished),
                            child: widget.finished
                                ? _verseWidget(
                                    p,
                                    m,
                                    label:
                                        '${l10n.adhanScreenAfterDuaLabel} · ${l10n.adhanScreenAfterDuaSource}',
                                    text: l10n.adhanScreenAfterDua,
                                    source: '',
                                    done: true,
                                  )
                                : _verseWidget(
                                    p,
                                    m,
                                    label: l10n.adhanScreenVerseLabel,
                                    text: _verse(l10n, d.prayerKey).$1,
                                    source: _verse(l10n, d.prayerKey).$2,
                                    done: false,
                                  ),
                          ),
                        ),
                        0.24,
                      ),
                      SizedBox(height: m.gap),
                      _reveal(_adhkarQiblaRow(p, l10n, arabic, d, m), 0.34),
                      SizedBox(height: m.gap * 0.85),
                      _reveal(_stopCloseButton(p, l10n, m), 0.42),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// حلقة مدار منقطة حول قرص الشمس.
class _OrbitRingPainter extends CustomPainter {
  final Color color;
  const _OrbitRingPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const dashes = 72;
    for (int i = 0; i < dashes; i += 2) {
      final start = i / dashes * 2 * math.pi;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        math.pi / dashes,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_OrbitRingPainter old) => old.color != color;
}

class _StarsPainter extends CustomPainter {
  final double opacity;
  const _StarsPainter(this.opacity);

  static const _stars = <(double, double, double)>[
    (0.16, 0.16, 1.6),
    (0.30, 0.34, 1.6),
    (0.70, 0.12, 1.6),
    (0.84, 0.30, 1.6),
    (0.60, 0.24, 1.6),
    (0.22, 0.48, 1.6),
    (0.78, 0.50, 1.6),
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
