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

/// شاشة الأذان بعد إعادة بنائها هادئة ومترابطة: مشهد صغير
/// متمركز بألوان كل فرض المعتمدة نفسها، عبارة النداء بارزة
/// في بطاقة سطحية، اسم فرض معتدل، بطاقة واحدة للوقت
/// والمؤذن والموجة والتقدّم والحالة، بطاقة آية موثقة بحجم
/// محتواها لا تتمدد مع الشاشة، وإيقاف فعلي عبر قناة الأذان
/// الحالية. القياسات متجاوبة مع الارتفاع والعرض ومقياس
/// الخط، والمواقيت الستة ظاهرة دائمًا بلا قص ولا تمرير.
/// عند انتهاء الأذان تتحول الشاشة لدعاء بعد الأذان وزرّين
/// فقط: أذكار بعد الصلاة وبجانبه إغلاق (بلا إعادة أذان،
/// وبلا كتم ولا تذكير لاحق). تظهر من إشعار كامل الشاشة عند
/// وقت الأذان (payload ‏adhan:key:whenMs) وفوق القفل عند الإمكان.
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

/// قياسات الشاشة المتجاوبة: تُشتق من ارتفاع الشاشة وعرضها
/// ومقياس الخط معًا، لا من نسبة واحدة تفرض نفس الشكل على
/// كل هاتف. الشاشة القصيرة أو الخط الكبير يضغطان المشهد
/// والمسافات أولًا ويحميان النص والأزرار والمواقيت، والشاشة
/// الطويلة توزّع الفراغ حول بطاقات ثابتة الحجم بدل تمديد
/// بطاقة الآية حتى تفرغ.
class _AdhanMetrics {
  final double padH;
  final double padTop;
  final double padBottom;
  final double gap;
  final double sceneH;
  final double sceneW;
  final double phraseSize;
  final double nameSize;
  final double kickerSize;
  final double timeSize;
  final double verseSize;
  final double verseH;
  final double waveH;
  final double buttonH;
  final double chipH;
  final double cardPad;
  final bool compact;
  final bool tall;
  final bool largeText;

  const _AdhanMetrics({
    required this.padH,
    required this.padTop,
    required this.padBottom,
    required this.gap,
    required this.sceneH,
    required this.sceneW,
    required this.phraseSize,
    required this.nameSize,
    required this.kickerSize,
    required this.timeSize,
    required this.verseSize,
    required this.verseH,
    required this.waveH,
    required this.buttonH,
    required this.chipH,
    required this.cardPad,
    required this.compact,
    required this.tall,
    required this.largeText,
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
    final shortLarge = largeText && height < 680;
    var sceneH = height < 600
        ? 28.0
        : height < 680
            ? 44.0
            : tall
                ? 88.0
                : 60.0;
    if (largeText) sceneH = math.max(24.0, sceneH - 12);
    // بعد الأذان الأولوية للدعاء والأزرار: المشهد ينكمش
    // أكثر في القصير بدل أن يزاحمهما.
    if (finished && height < 680) sceneH = math.max(16.0, sceneH - 12);
    return _AdhanMetrics(
      padH: width < 340 ? 16 : 20,
      padTop: compact ? 10 : tall ? 18 : 14,
      padBottom: compact ? 10 : tall ? 16 : 14,
      gap: shortLarge ? 4 : compact ? 5 : tall ? 14 : 9,
      sceneH: sceneH,
      sceneW: math.min(width * 0.64, tall ? 260.0 : 236.0),
      // عبارة النداء بحجم يقارب اسم الفرض أو يساويه،
      // على سطرين داخل بطاقتها، لا حبة صغيرة فوق اسم ضخم.
      phraseSize: shortLarge ? 22 : compact ? 24 : tall ? 34 : 32,
      nameSize: compact ? 27 : tall ? 34 : 32,
      kickerSize: compact ? 13.5 : 15,
      timeSize: compact ? 25 : tall ? 29 : 27,
      verseSize: compact ? 16 : tall ? 20.5 : 19,
      verseH: (shortLarge
              ? 84.0
              : compact
                  ? 92.0
                  : tall
                      ? 168.0
                      : 148.0) +
          (finished && height >= 680 ? 8.0 : 0.0) +
          (largeText && height >= 680 ? 14.0 : 0.0),
      waveH: finished && compact ? 12 : compact ? 16 : 22,
      buttonH: compact ? 50 : tall ? 58 : 54,
      chipH: compact ? 48 : tall ? 62 : 58,
      cardPad: compact ? 9 : tall ? 18 : 14,
      compact: compact,
      tall: tall,
      largeText: largeText,
    );
  }
}

/// عرض شاشة الأذان وحده (بيانات جاهزة) لاختبار الواجهة.
///
/// إعادة بناء هادئة: مشهد صغير متمركز، عبارة نداء بارزة في
/// بطاقة سطحية، اسم فرض معتدل، بطاقة «جارٍ الآن» واحدة تجمع
/// الوقت والمؤذن والموجة والتقدّم والعدّادات والحالة، بطاقة
/// آية/دعاء بحجم محتواها لا تتمدد مع الشاشة، أزرار بلمس
/// مريح، وشريط مواقيت ستة بخلايا مرتفعة واضحة النشط منها.
/// لا تمرير في أي مقاس: الفراغ الزائد يتوزع مسافات حول
/// البطاقات، والضغط يأكل المشهد والمسافات قبل النص.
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
    with TickerProviderStateMixin {
  _AdhanMetrics _m = _AdhanMetrics.of(
    width: 375,
    height: 812,
    textScale: 1,
    finished: false,
  );
  double _contentW = 335;
  late final AnimationController _wave;
  late final AnimationController _enter;
  bool _entered = false;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  bool get _waveAnimating =>
      widget.running &&
      !widget.finished &&
      !widget.muted &&
      !widget.silent &&
      !widget.callMuted &&
      !_reduceMotion;

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(AdhanScreenView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
  }

  void _syncMotion() {
    // تقليل الحركة: لا موجة ولا دخول متدرج ولا انتقالات،
    // الشاشة تظهر كاملة ساكنة فورًا.
    if (_reduceMotion) {
      _enter.value = 1;
      _entered = true;
      if (_wave.isAnimating) _wave.stop();
      return;
    }
    if (!_entered) {
      _entered = true;
      _enter.forward();
    }
    if (_waveAnimating) {
      if (!_wave.isAnimating) _wave.repeat();
    } else if (_wave.isAnimating) {
      _wave.stop();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    _enter.dispose();
    super.dispose();
  }

  /// سطح بطاقة شبه مصمت: لون البطاقة المعتمد مدموجًا فوق
  /// وسط سماء الفرض، فتبقى هوية كل فرض كما هي لكن النص
  /// لا يسبح فوق تدرّج متغير التباين.
  Color _surface(AdhanPalette p, [double boost = 0]) {
    final alpha = (p.card.a + 0.30 + boost).clamp(0.0, 1.0);
    return Color.alphaBlend(p.card.withValues(alpha: alpha), p.sky[1]);
  }

  BoxDecoration _cardDecoration(AdhanPalette p, double radius) {
    return BoxDecoration(
      color: _surface(p),
      border: Border.all(
        color: p.accent.withValues(alpha: 0.20),
      ),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  /// دخول متدرج هادئ للمجموعات (تلاشي ورفع بسيط)،
  /// يختفي كليًا مع تقليل الحركة لأن القيمة تُثبّت عند ١.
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
    final m = _m;
    return SizedBox(
      height: m.compact ? 38 : 44,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _surface(p),
              border: Border.all(color: p.accent.withValues(alpha: 0.20)),
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Image.asset(foxTransparentAsset, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(width: 9),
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
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: _surface(p),
                border: Border.all(color: p.accent.withValues(alpha: 0.20)),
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
                        Border.all(color: p.accent.withValues(alpha: 0.20)),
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

  /// مشهد صغير أنيق متمركز: قوس رفيع وقرص/هلال بنبض
  /// خفيف مع الموجة ومسجد صغير على تل ضحل، لا يزاحم النص.
  Widget _scene(AdhanPalette p) {
    final m = _m;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: Center(
          child: SizedBox(
            key: const Key('adhan-scene'),
            width: m.sceneW,
            height: m.sceneH,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 14,
                  right: 14,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: p.arch, width: 1.5),
                        left: BorderSide(color: p.arch, width: 1.5),
                        right: BorderSide(color: p.arch, width: 1.5),
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(m.sceneW / 2),
                      ),
                    ),
                  ),
                ),
                if (p.starsOpacity > 0)
                  Positioned.fill(
                    child: CustomPaint(painter: _StarsPainter(p.starsOpacity)),
                  ),
                Positioned(
                  top: 6,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _wave,
                      builder: (context, child) {
                        final scale = _waveAnimating
                            ? 1 + 0.03 * math.sin(2 * math.pi * _wave.value)
                            : 1.0;
                        return Transform.scale(scale: scale, child: child);
                      },
                      child: Container(
                        width: m.sceneH * 0.42,
                        height: m.sceneH * 0.42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            center: p.moon
                                ? const Alignment(0.55, -0.35)
                                : const Alignment(-0.24, -0.32),
                            colors: p.moon
                                ? [Colors.transparent, p.orb.last]
                                : p.orb,
                            stops: p.moon ? const [0.58, 0.62] : const [0, 1],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: p.glow,
                              blurRadius: 26,
                              spreadRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: m.sceneH * 0.62,
                  child: CustomPaint(painter: _ScenePainter(p)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// عبارة النداء: بطاقة سطحية بعرض المحتوى، زخرفة خطين
  /// ومعينين فوقها في المقاسات المريحة، ونصها بحجم يقارب
  /// اسم الفرض يلتف على سطرين بدل أن يُضغط صغيرًا.
  Widget _callPhrase(AdhanPalette p, AppLocalizations l10n, String key) {
    final m = _m;
    Widget diamond() => Transform.rotate(
          angle: 0.7853981633974483,
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(1.5),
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
    final surface = _surface(p, 0.08);
    return Container(
      key: const Key('adhan-call-phrase'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: 18,
        vertical: m.compact ? 4 : 10,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            surface,
            Color.alphaBlend(p.accent.withValues(alpha: 0.14), surface),
          ],
        ),
        border: Border.all(color: p.accent.withValues(alpha: 0.34)),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!m.compact) ...[
            Row(
              children: [
                Expanded(child: line(true)),
                const SizedBox(width: 11),
                diamond(),
                const SizedBox(width: 11),
                diamond(),
                const SizedBox(width: 11),
                Expanded(child: line(false)),
              ],
            ),
            const SizedBox(height: 7),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: math.max(0.0, _contentW - 36),
              child: Text(
                key == 'fajr'
                    ? l10n.adhanScreenPhraseFajr
                    : l10n.adhanScreenPhrase,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  color: p.accent,
                  fontSize: m.phraseSize,
                  height: 1.32,
                  fontWeight: FontWeight.w800,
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

  /// سطر التمهيد واسم الفرض: في القصير سطر واحد متمركز،
  /// وفي المريح تمهيد صغير فوق اسم معتدل لا يبتلع الشاشة.
  Widget _nameBlock(AdhanPalette p, AppLocalizations l10n, String prayerName) {
    final m = _m;
    final kicker = widget.finished
        ? l10n.adhanScreenFinished
        : l10n.adhanScreenKicker;
    final name = Text(
      prayerName,
      key: const Key('adhan-prayer-name'),
      textAlign: TextAlign.center,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        color: p.ink,
        fontSize: m.nameSize,
        height: 1.18,
        fontWeight: FontWeight.w800,
        shadows: [
          Shadow(
            color: p.sky.first.withValues(alpha: 0.35),
            blurRadius: 12,
          ),
        ],
      ),
    );
    if (m.compact && !widget.finished) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              kicker,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: p.accent,
                fontSize: m.kickerSize + 1,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 9),
            name,
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            kicker,
            textAlign: TextAlign.center,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: p.accent,
              fontSize: m.kickerSize,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(fit: BoxFit.scaleDown, child: name),
      ],
    );
  }

  /// بطاقة «جارٍ الآن» واحدة مترابطة: الوقت والمؤذن في
  /// صفها الأول، ثم الموجة، ثم شريط التقدّم، ثم العدّادات
  /// والحالة بأيقونتها — بدل عناصر متناثرة على التدرّج.
  Widget _nowCard(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanScreenData d, {
    required double progress,
    required String statusText,
    required String statusKey,
    required IconData statusIcon,
    required String muezzinLabel,
    required Duration remain,
  }) {
    final m = _m;
    final runningAudible = widget.running &&
        !widget.muted &&
        !widget.silent &&
        !widget.callMuted;
    final centerText = runningAudible
        ? l10n.adhanScreenRemains(
            adhanElapsed(
              remain.isNegative ? Duration.zero : remain,
              arabic: arabic,
            ),
          )
        : statusText;
    return Container(
      key: const Key('adhan-now-card'),
      width: double.infinity,
      padding: EdgeInsets.all(m.cardPad),
      decoration: _cardDecoration(p, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                adhanClock(d.prayerTime, arabic: arabic),
                style: TextStyle(
                  color: p.ink,
                  fontSize: m.timeSize,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _period(l10n, d.prayerKey),
                style: TextStyle(
                  color: p.muted,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                width: 1,
                height: 36,
                margin: const EdgeInsets.symmetric(horizontal: 15),
                color: p.accent.withValues(alpha: 0.22),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        muezzinLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(color: p.muted, fontSize: 13),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        d.muezzinName,
                        key: const Key('adhan-muezzin-name'),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: m.compact ? 6 : 10),
          Opacity(
            opacity: widget.finished ? 0.45 : 1,
            child: SizedBox(
              key: const Key('adhan-wave'),
              width: double.infinity,
              height: m.waveH,
              child: AnimatedBuilder(
                animation: _wave,
                builder: (context, _) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (int i = 0; i < 16; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        _waveBar(p, i),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
          SizedBox(height: m.compact ? 5 : 8),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: progress),
            duration: _reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return SizedBox(
                key: const Key('adhan-progress-track'),
                width: double.infinity,
                height: 7,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: p.accent.withValues(alpha: 0.20),
                      ),
                      FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: value.clamp(0.02, 1.0),
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient:
                                LinearGradient(colors: [p.btnHi, p.orb.last]),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Text(
                adhanElapsed(widget.elapsed, arabic: arabic),
                style: TextStyle(
                  color: p.muted,
                  fontSize: 13.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AnimatedSwitcher(
                  duration: _reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 300),
                  child: Row(
                    key: ValueKey<String>(statusKey),
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 15, color: p.accent),
                      const SizedBox(width: 5),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            centerText,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: p.accent,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                adhanElapsed(widget.total, arabic: arabic),
                style: TextStyle(
                  color: p.muted,
                  fontSize: 13.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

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
    final statusKey = widget.finished
        ? 'finished'
        : widget.callMuted
            ? 'call'
            : widget.silent
                ? 'silent'
                : widget.muted
                    ? 'muted'
                    : 'running';
    final statusIcon = widget.finished
        ? Icons.check_circle_outline
        : widget.callMuted
            ? Icons.call_outlined
            : widget.silent
                ? Icons.notifications_off_outlined
                : widget.muted
                    ? Icons.volume_off_outlined
                    : Icons.graphic_eq;
    final muezzinFull = l10n.adhanScreenMuezzin(d.muezzinName);
    final nameAt = muezzinFull.indexOf(d.muezzinName);
    final muezzinLabel =
        nameAt > 0 ? muezzinFull.substring(0, nameAt).trim() : muezzinFull;
    // خط كبير محترم حتى ١٫٣ في الشاشات المريحة، ويُحصر
    // عند ١٫١٥ في القصيرة حتى لا يُدفع محتوى خارجها؛
    // القياسات المضغوطة تعوّض الباقي بلا تمرير.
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
          _m = m;
          _contentW = w - m.padH * 2;
          final switchDuration = _reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 350);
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
              // توهّج دافئ خفيف خلف المشهد يربط أعلى الشاشة
              // ببطاقة النداء بدل قفزة لونية بينهما.
              Positioned(
                top: -h * 0.12,
                left: w * 0.08,
                right: w * 0.08,
                height: h * 0.42,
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
                  padding: EdgeInsets.fromLTRB(
                    m.padH,
                    m.padTop,
                    m.padH,
                    m.padBottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _topBar(p, l10n, d),
                      SizedBox(height: m.gap * 0.5),
                      const Spacer(flex: 2),
                      _reveal(_scene(p), 0),
                      SizedBox(height: m.gap),
                      _reveal(_callPhrase(p, l10n, d.prayerKey), 0.08),
                      SizedBox(height: m.gap * 0.8),
                      _reveal(_nameBlock(p, l10n, prayerName), 0.16),
                      SizedBox(height: m.gap * 0.5),
                      const Spacer(flex: 2),
                      _reveal(
                        _nowCard(
                          p,
                          l10n,
                          arabic,
                          d,
                          progress: progress,
                          statusText: statusText,
                          statusKey: statusKey,
                          statusIcon: statusIcon,
                          muezzinLabel: muezzinLabel,
                          remain: remain,
                        ),
                        0.24,
                      ),
                      SizedBox(height: m.gap),
                      _reveal(
                        AnimatedSwitcher(
                          duration: switchDuration,
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.04),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: KeyedSubtree(
                            key: ValueKey<bool>(widget.finished),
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
                        ),
                        0.32,
                      ),
                      SizedBox(height: m.gap * 0.5),
                      const Spacer(flex: 2),
                      _reveal(
                        AnimatedSwitcher(
                          duration: switchDuration,
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: child,
                            );
                          },
                          child: KeyedSubtree(
                            key: ValueKey<bool>(widget.finished),
                            child: !widget.finished
                                ? _primaryButton(
                                    p,
                                    label: l10n.adhanScreenStop,
                                    icon: Icons.stop_circle_outlined,
                                    onTap: widget.onStopReplay,
                                  )
                                : Row(
                                    children: [
                                      Expanded(
                                        flex: 17,
                                        child: _primaryButton(
                                          p,
                                          label: l10n.adhanScreenAdhkarAfter,
                                          icon: Icons.auto_stories_outlined,
                                          onTap: widget.onAdhkar,
                                        ),
                                      ),
                                      const SizedBox(width: 11),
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
                          ),
                        ),
                        0.40,
                      ),
                      if (d.dayTimes.isNotEmpty) ...[
                        SizedBox(height: m.gap),
                        _reveal(_dayStrip(p, l10n, arabic, d), 0.46),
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
    // ارتفاعات أعمدة الموجة الستة عشر المعتمدة (نسب مئوية).
    const pattern = [
      0.35, 0.60, 0.85, 0.55, 1.0, 0.70, 0.45, 0.90,
      0.60, 0.80, 0.40, 0.65, 0.95, 0.50, 0.75, 0.38,
    ];
    final base = pattern[i % pattern.length];
    final double k;
    final double opacity;
    if (_waveAnimating) {
      // موجة جيبية ناعمة تسري عبر الأعمدة لا قفزات متقطعة.
      final phase = (_wave.value + i * 0.045) % 1.0;
      k = 0.68 + 0.32 * math.sin(math.pi * phase);
      opacity = 0.60 + 0.40 * k;
    } else {
      // صامت/مكالمة/كتم/انتهاء: الموجة تنخفض وتخفت
      // فيُقرأ توقف الصوت بصريًا مع نص الحالة.
      k = 0.55;
      opacity = 0.45;
    }
    return Container(
      width: 4,
      height: math.max(3.0, _m.waveH * base * k),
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

  /// بطاقة الآية/الدعاء بحجم محتواها لكل مقاس: ترويسة
  /// واحدة (شارة ومصدر) ونص متمركز يملؤها، ولا تتمدد
  /// مع طول الشاشة فلا فراغ ضخم حول آية قصيرة. النص
  /// الطويل (الدعاء إنجليزيًا/بخط كبير) يصغر داخلها
  /// بدل أن يدفع بقية الشاشة أو يُقصّ.
  Widget _duaCard(
    AdhanPalette p, {
    required String label,
    required String text,
    required String source,
    required bool done,
  }) {
    final m = _m;
    return Container(
      key: const Key('adhan-verse-card'),
      width: double.infinity,
      height: m.verseH,
      padding: EdgeInsets.symmetric(
        horizontal: m.cardPad + 2,
        vertical: m.compact ? 9 : 14,
      ),
      decoration: _cardDecoration(p, 24),
      child: Column(
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
                  decoration: BoxDecoration(
                    border:
                        Border.all(color: p.accent.withValues(alpha: 0.30)),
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
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              if (source.isNotEmpty) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      source,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ],
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: math.max(0.0, _contentW - (m.cardPad + 2) * 2),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: done ? m.verseSize - 2 : m.verseSize,
                      height: done ? 1.65 : 1.72,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _primaryButton(
    AdhanPalette p, {
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            height: _m.buttonH,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.btnHi, p.btn],
              ),
              borderRadius: BorderRadius.circular(18),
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
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 20, color: p.btnInk),
                    const SizedBox(width: 8),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: p.btnInk,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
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
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            height: _m.buttonH,
            decoration: BoxDecoration(
              color: _surface(p),
              border: Border.all(
                color: p.accent.withValues(alpha: 0.30),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 17,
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

  /// شريط مواقيت اليوم الستة في حاوية سطحية واحدة:
  /// خلايا مرتفعة مريحة، والفرض الحالي مملوء بلون
  /// الزر، والباقي هادئ — لا شرائح مضغوطة متناثرة.
  Widget _dayStrip(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanScreenData d,
  ) {
    return Container(
      key: const Key('adhan-day-times'),
      width: double.infinity,
      padding: const EdgeInsets.all(6),
      decoration: _cardDecoration(p, 20),
      child: Row(
        children: [
          for (int i = 0; i < d.dayTimes.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: _chip(p, l10n, arabic, d.dayTimes[i])),
          ],
        ],
      ),
    );
  }

  Widget _chip(
      AdhanPalette p, AppLocalizations l10n, bool arabic, AdhanDayTime t) {
    final active = t.key == widget.data.prayerKey;
    return Container(
      key: ValueKey<String>('adhan-day-${t.key}'),
      height: _m.chipH,
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
      decoration: BoxDecoration(
        gradient: active
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [p.btnHi, p.btn],
              )
            : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              t.key == 'sunrise'
                  ? l10n.prayerSunrise
                  : PrayerSettings.labelFor(l10n, t.key),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: active ? p.btnInk : p.muted,
                fontSize: 12.5,
                height: 1.1,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              adhanClock(t.time, arabic: arabic),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: active ? p.btnInk : p.ink,
                fontSize: 14,
                height: 1.1,
                fontWeight: FontWeight.w800,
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

  // مواضع نجوم هادئة متناثرة حول القرص (نسب مئوية، نصف قطر).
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

/// تل ضحل ومسجد صغير متمركز داخل المشهد المضغوط
/// (مسارات viewBox 200x92 نفسها بعرض أصغر بكثير).
class _ScenePainter extends CustomPainter {
  final AdhanPalette p;
  const _ScenePainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final hill = Path()
      ..moveTo(0, size.height)
      ..quadraticBezierTo(
          size.width / 2, size.height - size.height * 0.34, size.width,
          size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = p.hill);

    final mw = size.width * 0.46;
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
    // باب مضيء صغير بلون الفرض يربط المسجد ببقية الشاشة.
    final door = Path()
      ..moveTo(o(93, 92).dx, o(93, 92).dy)
      ..lineTo(o(93, 76).dx, o(93, 76).dy)
      ..quadraticBezierTo(
          o(100, 68).dx, o(100, 68).dy, o(107, 76).dx, o(107, 76).dy)
      ..lineTo(o(107, 92).dx, o(107, 92).dy)
      ..close();
    canvas.drawPath(door, Paint()..color = p.door);
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.p != p;
}
