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

/// شاشة الأذان v3 المعتمدة (adhan-v3.html) منفّذة حرفيًا:
/// مشهد قوس مضغوط بقرص ومسجد لكل فرض بألوان المحاكاة نفسها،
/// كل المقاسات متناسبة مع عرض الشاشة فتظهر المواقيت الستة
/// بلا قص ولا رفع، وآية موثقة لكل فرض، وإيقاف فعلي عبر قناة
/// الأذان الحالية. عند انتهاء الأذان تتحول الشاشة لدعاء بعد
/// الأذان وزرّين فقط: أذكار بعد الصلاة وبجانبه إغلاق (بلا إعادة
/// أذان، وبلا كتم ولا تذكير لاحق). تظهر من إشعار كامل الشاشة عند وقت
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
            AdhanDayTime('fajr', times['fajr']!),
            AdhanDayTime('sunrise', pt.sunrise),
            for (final k in adhanScreenPrayerKeys.skip(1))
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

/// عرض شاشة الأذان وحده (بيانات جاهزة) لاختبار الواجهة.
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
  double _u = 1;
  late final AnimationController _wave;

  bool get _waveAnimating =>
      widget.running &&
      !widget.finished &&
      !widget.muted &&
      !widget.silent &&
      !widget.callMuted &&
      !MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncWave();
  }

  @override
  void didUpdateWidget(AdhanScreenView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncWave();
  }

  void _syncWave() {
    if (_waveAnimating) {
      if (!_wave.isAnimating) _wave.repeat();
    } else if (_wave.isAnimating) {
      _wave.stop();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  Widget _glass(
    AdhanPalette p, {
    double? radius,
    required EdgeInsetsGeometry padding,
    required Widget child,
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.card,
        border: Border.all(color: p.line),
        borderRadius: BorderRadius.circular(radius ?? 999),
      ),
      child: child,
    );
  }

  /// عبارة النداء في حبة هادئة مستقلة فوق اسم الفرض،
  /// مزخرفة بخطين ومعينين، لا لاصقة في الاسم.
  Widget _callPhrase(AdhanPalette p, AppLocalizations l10n, String key) {
    final u = _u;
    Widget diamond() => Transform.rotate(
          angle: 0.7853981633974483,
          child: Container(
            width: 7 * u,
            height: 7 * u,
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(1.5 * u),
            ),
          ),
        );
    Widget line(bool fromStart) => Container(
          height: 1.5,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: fromStart
                  ? [p.accent.withValues(alpha: 0), p.accent]
                  : [p.accent, p.accent.withValues(alpha: 0)],
            ),
            borderRadius: BorderRadius.circular(99),
          ),
        );
    return Row(
      key: const Key('adhan-call-phrase'),
      children: [
        Expanded(child: line(true)),
        SizedBox(width: 11 * u),
        diamond(),
        SizedBox(width: 11 * u),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding:
                  EdgeInsets.symmetric(horizontal: 24 * u, vertical: 8 * u),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    p.accent.withValues(alpha: 0.10),
                    p.accent.withValues(alpha: 0.20),
                    p.accent.withValues(alpha: 0.10),
                  ],
                ),
                border: Border.all(color: p.accent.withValues(alpha: 0.22)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                key == 'fajr'
                    ? l10n.adhanScreenPhraseFajr
                    : l10n.adhanScreenPhrase,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: p.accent,
                  fontSize: 19 * u,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: 11 * u),
        diamond(),
        SizedBox(width: 11 * u),
        Expanded(child: line(false)),
      ],
    );
  }

  String _period(AppLocalizations l10n, String key) => switch (key) {
        'fajr' => l10n.adhanPeriodMorning,
        'dhuhr' => l10n.adhanPeriodMidday,
        'asr' => l10n.adhanPeriodAfternoon,
        _ => l10n.adhanPeriodEvening,
      };

  @override
  Widget build(BuildContext context) {
    // الشاشة تُدفع فوق أي شاشة بلا Scaffold: بلا Material
    // كانت النصوص ترث زخرفة صفراء تحتها. Material شفاف
    // وإلغاء صريح لأي زخرفة نص في الشاشة كلها.
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle.merge(
        style: const TextStyle(decoration: TextDecoration.none),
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
    final remain = widget.total - widget.elapsed;
    final progress = widget.finished
        ? 1.0
        : widget.total.inMilliseconds <= 0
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
    final muezzinLabel =
        nameAt > 0 ? muezzinFull.substring(0, nameAt).trim() : muezzinFull;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(minScaleFactor: 0.85, maxScaleFactor: 1.15),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          final w = constraints.maxWidth;
          // كل المقاسات بوحدة عرض الحاوية كما في v3 (cqw):
          // الشاشة كلها تتناسب مع أي حجم بلا قص ولا رفع.
          final u = math.min(w / 375, h / 812).clamp(0.62, 1.15);
          _u = u;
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
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(22.5 * u, 20 * u, 22.5 * u, 18 * u),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // الشريط العلوي: ثعلب شفاف وموقع وإغلاق.
                      SizedBox(
                        height: 37 * u,
                        child: Row(
                          children: [
                            Container(
                              width: 33 * u,
                              height: 33 * u,
                              decoration: BoxDecoration(
                                color: p.card,
                                border: Border.all(color: p.line),
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(4 * u),
                                child: Image.asset(
                                  foxTransparentAsset,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            SizedBox(width: 9 * u),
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
                                    fontSize: 16 * u,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 7 * u),
                            Flexible(
                              flex: 4,
                              child: _glass(
                                p,
                                padding: EdgeInsets.symmetric(
                                    horizontal: 11 * u, vertical: 7 * u),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.location_on,
                                        size: 14 * u, color: p.accent),
                                    SizedBox(width: 4 * u),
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
                                              fontSize: 13.5 * u,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: 7 * u),
                            Semantics(
                              button: true,
                              label: l10n.adhanScreenClose,
                              child: InkWell(
                                onTap: widget.onClose,
                                borderRadius: BorderRadius.circular(999),
                                child: _glass(
                                  p,
                                  padding: EdgeInsets.all(8 * u),
                                  child: Icon(Icons.close,
                                      size: 16 * u, color: p.ink),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // المشهد المضغوط: قوس وقرص/هلال ونجوم ومسجد.
                      SizedBox(
                        height: 97 * u,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: 30 * u,
                              right: 30 * u,
                              top: 0,
                              bottom: 0,
                              child: IgnorePointer(
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border(
                                      top: BorderSide(
                                          color: p.arch, width: 1.5),
                                      left: BorderSide(
                                          color: p.arch, width: 1.5),
                                      right: BorderSide(
                                          color: p.arch, width: 1.5),
                                    ),
                                    borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(150 * u)),
                                  ),
                                ),
                              ),
                            ),
                            if (p.starsOpacity > 0)
                              Positioned.fill(
                                child: CustomPaint(
                                    painter: _StarsPainter(p.starsOpacity)),
                              ),
                            Positioned(
                              top: 10 * u,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Container(
                                  width: 50 * u,
                                  height: 50 * u,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      center: p.moon
                                          ? const Alignment(0.55, -0.35)
                                          : const Alignment(-0.24, -0.32),
                                      colors: p.moon
                                          ? [Colors.transparent, p.orb.last]
                                          : p.orb,
                                      stops: p.moon
                                          ? const [0.58, 0.62]
                                          : const [0, 1],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                          color: p.glow,
                                          blurRadius: 34 * u,
                                          spreadRadius: 9 * u),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              height: 69 * u,
                              child: CustomPaint(painter: _ScenePainter(p)),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 13 * u),
                      _callPhrase(p, l10n, d.prayerKey),
                      SizedBox(height: 12 * u),
                      Text(
                        widget.finished
                            ? l10n.adhanScreenFinished
                            : l10n.adhanScreenKicker,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: p.accent,
                          fontSize: 16 * u,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        prayerName,
                        key: const Key('adhan-prayer-name'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 50 * u,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 12 * u),
                      // بطاقة زجاجية واحدة: الوقت والمؤذن بفاصل.
                      _glass(
                        p,
                        radius: 20.5 * u,
                        padding: EdgeInsets.symmetric(
                            horizontal: 18 * u, vertical: 10.5 * u),
                        child: Row(
                          children: [
                            Text(
                              adhanClock(d.prayerTime, arabic: arabic),
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 30 * u,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                            SizedBox(width: 6 * u),
                            Text(
                              _period(l10n, d.prayerKey),
                              style: TextStyle(
                                  color: p.muted,
                                  fontSize: 15 * u,
                                  fontWeight: FontWeight.w600),
                            ),
                            Container(
                              width: 1,
                              height: 38 * u,
                              margin:
                                  EdgeInsets.symmetric(horizontal: 17 * u),
                              color: p.line,
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment:
                                        AlignmentDirectional.centerStart,
                                    child: Text(
                                      muezzinLabel,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                          color: p.muted, fontSize: 14 * u),
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment:
                                        AlignmentDirectional.centerStart,
                                    child: Text(
                                      d.muezzinName,
                                      key: const Key('adhan-muezzin-name'),
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                          color: p.ink,
                                          fontSize: 16.5 * u,
                                          fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 10 * u),
                      Opacity(
                        opacity: widget.finished ? 0.45 : 1,
                        child: SizedBox(
                          key: const Key('adhan-wave'),
                          height: (widget.finished ? 16 : 21) * u,
                          child: AnimatedBuilder(
                            animation: _wave,
                            builder: (context, _) {
                              return Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  for (int i = 0; i < 16; i++) ...[
                                    if (i > 0) SizedBox(width: 4.3 * u),
                                    _waveBar(p, i),
                                  ],
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      SizedBox(height: 8 * u),
                      SizedBox(
                        key: const Key('adhan-progress-track'),
                        width: double.infinity,
                        height: 8 * u < 8 ? 8 : 8 * u,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ColoredBox(
                                  color:
                                      p.accent.withValues(alpha: 0.20)),
                              FractionallySizedBox(
                                alignment:
                                    AlignmentDirectional.centerStart,
                                widthFactor: progress.clamp(0.02, 1.0),
                                heightFactor: 1,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                        colors: [p.btnHi, p.orb.last]),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 7 * u),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            adhanElapsed(widget.elapsed, arabic: arabic),
                            style: TextStyle(
                              color: p.muted,
                              fontSize: 14 * u,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                (widget.running &&
                                        !widget.muted &&
                                        !widget.silent &&
                                        !widget.callMuted)
                                    ? l10n.adhanScreenRemains(adhanElapsed(
                                        remain.isNegative
                                            ? Duration.zero
                                            : remain,
                                        arabic: arabic))
                                    : statusText,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                    color: p.accent,
                                    fontSize: 14 * u,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          Text(
                            adhanElapsed(widget.total, arabic: arabic),
                            style: TextStyle(
                              color: p.muted,
                              fontSize: 14 * u,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12 * u),
                      // بطاقة الآية/الدعاء تتمدد لملء الباقي بلا فراغ.
                      Expanded(
                        child: widget.finished
                            ? _duaCard(
                                p,
                                label:
                                    '${l10n.adhanScreenAfterDuaLabel} · ${l10n.adhanScreenAfterDuaSource}',
                                text: l10n.adhanScreenAfterDua,
                                source: '',
                                done: true,
                              )
                            : _duaCard(
                                p,
                                label: l10n.adhanScreenVerseLabel,
                                text: _verse(l10n, d.prayerKey).$1,
                                source: _verse(l10n, d.prayerKey).$2,
                                done: false,
                              ),
                      ),
                      SizedBox(height: 12 * u),
                      if (!widget.finished)
                        _primaryButton(
                          p,
                          label: l10n.adhanScreenStop,
                          onTap: widget.onStopReplay,
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              flex: 17,
                              child: _primaryButton(
                                p,
                                label: l10n.adhanScreenAdhkarAfter,
                                onTap: widget.onAdhkar,
                              ),
                            ),
                            SizedBox(width: 11 * u),
                            Expanded(
                              flex: 10,
                              child: _ghostButton(
                                p,
                                label: l10n.adhanScreenCloseShort,
                                onTap: widget.onClose,
                              ),
                            ),
                          ],
                        ),
                      if (d.dayTimes.isNotEmpty) ...[
                        SizedBox(height: 10 * u),
                        Row(
                          children: [
                            for (int i = 0; i < d.dayTimes.length; i++) ...[
                              if (i > 0) SizedBox(width: 7.5 * u),
                              Expanded(
                                  child:
                                      _chip(p, l10n, arabic, d.dayTimes[i])),
                            ],
                          ],
                        ),
                      ],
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

  Widget _waveBar(AdhanPalette p, int i) {
    // ارتفاعات أعمدة المحاكاة الستة عشر نفسها (نسب مئوية).
    const pattern = [
      0.35, 0.60, 0.85, 0.55, 1.0, 0.70, 0.45, 0.90,
      0.60, 0.80, 0.40, 0.65, 0.95, 0.50, 0.75, 0.38,
    ];
    final base = pattern[i % pattern.length];
    final double k;
    final double opacity;
    if (_waveAnimating) {
      final phase = (_wave.value + i * 0.07 / 1.15) % 1.0;
      k = 0.72 + 0.28 * math.sin(math.pi * phase);
      opacity = 0.65 + 0.35 * k;
    } else {
      k = 1;
      opacity = 0.55;
    }
    return Container(
      width: 4.7 * _u,
      height: 21 * _u * base * k,
      decoration: BoxDecoration(
        color: p.accent.withValues(alpha: opacity),
        borderRadius: BorderRadius.circular(99),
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
    final u = _u;
    return _glass(
      p,
      radius: 22.5 * u,
      padding: EdgeInsets.symmetric(horizontal: 22.5 * u, vertical: 13.5 * u),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Container(
              padding:
                  EdgeInsets.symmetric(horizontal: 15 * u, vertical: 4 * u),
              decoration: BoxDecoration(
                border: Border.all(color: p.line),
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
                    fontSize: 14 * u,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 300 * u,
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: (done ? 17.5 : 21) * u,
                        height: done ? 1.8 : 1.95,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (source.isNotEmpty) ...[
              SizedBox(height: 5 * u),
              Text(
                source,
                style: TextStyle(color: p.muted, fontSize: 14.5 * u),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _primaryButton(
    AdhanPalette p, {
    required String label,
    required VoidCallback onTap,
  }) {
    final u = _u;
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18.5 * u),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.btnHi, p.btn],
              ),
              borderRadius: BorderRadius.circular(18.5 * u),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 22 * u,
                  offset: Offset(0, 11 * u),
                ),
              ],
            ),
            padding: EdgeInsets.symmetric(vertical: 13.5 * u, horizontal: 8 * u),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: p.btnInk,
                  fontSize: 18.75 * u,
                  fontWeight: FontWeight.w800,
                ),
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
    final u = _u;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18.5 * u),
        child: Ink(
          decoration: BoxDecoration(
            color: p.card,
            border: Border.all(color: p.line, width: 1.5),
            borderRadius: BorderRadius.circular(18.5 * u),
          ),
          padding: EdgeInsets.symmetric(vertical: 13.5 * u, horizontal: 8 * u),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: p.ink,
                fontSize: 18.75 * u,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(
      AdhanPalette p, AppLocalizations l10n, bool arabic, AdhanDayTime t) {
    final u = _u;
    final active = t.key == widget.data.prayerKey;
    return Container(
      padding: EdgeInsets.fromLTRB(2 * u, 7 * u, 2 * u, 6.5 * u),
      decoration: BoxDecoration(
        color: active ? p.btn : p.card,
        border: Border.all(color: active ? Colors.transparent : p.line),
        borderRadius: BorderRadius.circular(15 * u),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              t.key == 'sunrise'
                  ? l10n.prayerSunrise
                  : PrayerSettings.labelFor(l10n, t.key),
              maxLines: 1,
              style: TextStyle(
                color: active ? p.btnInk : p.ink,
                fontSize: 14 * u,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(height: 2 * u),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              adhanClock(t.time, arabic: arabic),
              maxLines: 1,
              style: TextStyle(
                color: active ? p.btnInk : p.muted,
                fontSize: 14.5 * u,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StarsPainter extends CustomPainter {
  final double opacity;
  const _StarsPainter(this.opacity);

  // مواضع نجوم المحاكاة نفسها (نسب مئوية، نصف قطر).
  static const _stars = <(double, double, double)>[
    (0.18, 0.14, 1.6),
    (0.30, 0.30, 1.6),
    (0.70, 0.10, 1.6),
    (0.82, 0.26, 1.6),
    (0.60, 0.20, 1.6),
    (0.24, 0.42, 1.6),
    (0.76, 0.44, 1.6),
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

/// تل ومسجد المشهد بمسارات SVG محاكاة v4 نفسها
/// (viewBox 200x92) متمركزًا بعرض ٤٠٪ من الشاشة.
class _ScenePainter extends CustomPainter {
  final AdhanPalette p;
  const _ScenePainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final hill = Path()
      ..moveTo(0, size.height)
      ..quadraticBezierTo(
          size.width / 2, size.height - 34, size.width, size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = p.hill);

    final mw = size.width * 0.45;
    final mh = mw * 92 / 200;
    final ox = (size.width - mw) / 2;
    final oy = size.height - mh;
    final sx = mw / 200;
    final sy = mh / 92;
    Offset o(double x, double y) => Offset(ox + x * sx, oy + y * sy);
    Rect r(double x, double y, double w, double h) =>
        Rect.fromLTWH(ox + x * sx, oy + y * sy, w * sx, h * sy);
    final mosque = Paint()..color = p.mosque;
    for (final x in [18.0, 175.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r(x, 34, 7, 58), Radius.circular(2 * sx)),
        mosque,
      );
      final tip = Path()
        ..moveTo(o(x - 4, 36).dx, o(x - 4, 36).dy)
        ..lineTo(o(x + 3.5, 16).dx, o(x + 3.5, 16).dy)
        ..lineTo(o(x + 11, 36).dx, o(x + 11, 36).dy)
        ..close();
      canvas.drawPath(tip, mosque);
    }
    canvas.drawRect(r(48, 62, 104, 30), mosque);
    final dome = Path()
      ..moveTo(o(52, 62).dx, o(52, 62).dy)
      ..cubicTo(o(60, 40).dx, o(60, 40).dy, o(82, 34).dx, o(82, 34).dy,
          o(100, 18).dx, o(100, 18).dy)
      ..cubicTo(o(118, 34).dx, o(118, 34).dy, o(140, 40).dx, o(140, 40).dy,
          o(148, 62).dx, o(148, 62).dy)
      ..close();
    canvas.drawPath(dome, mosque);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r(98.6, 6, 2.8, 14), Radius.circular(1.4 * sx)),
      mosque,
    );
    canvas.drawCircle(o(100, 5), 3.2 * sx, mosque);
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.p != p;
}
