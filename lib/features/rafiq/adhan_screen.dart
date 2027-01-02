import 'dart:async';
import 'dart:math' as math;

// material_ui migration is blocked: see lib/main.dart note.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/transitions.dart';
import '../../core/pausable_ticker.dart';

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
import '../../core/error_log.dart';

/// شاشة الأذان كما في محاكاة widgets-adhan-v2 بالضبط:
/// قرص ملوّن حسب الصلاة حوله مدار منقّط يدور ببطء ونقطة
/// مضيئة وتنفّس هادئ مع احترام تقليل الحركة، الصلاة والوقت
/// داخل القرص والمؤذن تحته، ست خلايا مواقيت الحالية مظلّلة،
/// بطاقة محتوى موثّق يتبدّل كل أذان (آية العنكبوت ٤٥، دعاء
/// بعد الأذان بخاري ٦١٤، حديث الصلاة على وقتها متفق عليه)،
/// إيقاف أحمر خفيف بجانبه قبلة أسطوانية بارزة بالدرجة،
/// وتحتهما أذكار بعد الصلاة عريضة بتلوين خفيف (فكرة ٥)،
/// والإغلاق في الأعلى فقط. بلا عبارة نداء وبلا مؤشّر جارٍ. القياسات متجاوبة مع العرض والارتفاع ومقياس
/// الخط بلا قصّ ولا تمرير وأهداف لمس ٤٨ فأكثر. تظهر من
/// إشعار كامل الشاشة (payload ‏adhan:key:whenMs) وفوق القفل
/// عند الإمكان، ومنطق الظهور/الصامت/المكالمة/الإيقاف قائم
/// كما هو.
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

/// لوحة فرض واحد كما في محاكاة widgets-adhan-v2 بالضبط:
/// خلفية داكنة هادئة بتوهّج من لون القرص، وقرص ملوّن حسب
/// الصلاة (مغرب برتقالي، فجر أخضر مائي، عشاء بنفسجي، وظهر
/// ذهبي وعصر وردي ترابي هادئان منسقان مع الباقي).
class AdhanPalette {
  /// تدرّج الخلفية الداكنة من الأعلى للأسفل.
  final List<Color> sky;
  final List<double> skyStops;

  /// تدرّج القرص الشعاعي (فاتح في الأعلى ثم اللون ثم الأعمق).
  final List<Color> disc;

  /// لون التوهّج خلف القرص وجهته (يسار/يمين الأعلى).
  final Color glow;
  final Alignment glowAlignment;

  /// لون الزر الأسطواني ولون التمييز الفاتح (شارة/نقطة/خلية).
  final Color accent;
  final Color accentLight;

  final Color ink;
  final Color muted;
  final Color card;
  final Color line;

  /// نص داخل القرص: الوقت، والاسم/الفترة الأفتح منه.
  final Color discInk;
  final Color discSoft;

  const AdhanPalette({
    required this.sky,
    required this.skyStops,
    required this.disc,
    required this.glow,
    required this.glowAlignment,
    required this.accent,
    required this.accentLight,
    required this.ink,
    required this.muted,
    required this.card,
    required this.line,
    required this.discInk,
    required this.discSoft,
  });

  static const _ink = Color(0xFFF6ECDB);
  static const _muted = Color(0xFFB9AC97);
  static const _card = Color(0x12F6ECDB);
  static const _line = Color(0x21F6ECDB);

  static AdhanPalette forKey(String key) => switch (key) {
    'dhuhr' => const AdhanPalette(
      sky: [Color(0xFF34302A), Color(0xFF26231F), Color(0xFF171512)],
      skyStops: [0, 0.52, 1],
      disc: [Color(0xFFF7E3A1), Color(0xFFD9A84E), Color(0xFFA9762E)],
      glow: Color(0x47ECC987),
      glowAlignment: Alignment(1, -1),
      accent: Color(0xFFB9852F),
      accentLight: Color(0xFFECC987),
      ink: _ink,
      muted: _muted,
      card: _card,
      line: _line,
      discInk: Color(0xFFFFFBEC),
      discSoft: Color(0xFFFFF0C4),
    ),
    'asr' => const AdhanPalette(
      sky: [Color(0xFF382E2C), Color(0xFF2A2220), Color(0xFF191414)],
      skyStops: [0, 0.52, 1],
      disc: [Color(0xFFF2C9AE), Color(0xFFD18A6B), Color(0xFF9C5F47)],
      glow: Color(0x42EEBD9F),
      glowAlignment: Alignment(-1, -1),
      accent: Color(0xFFB96F4E),
      accentLight: Color(0xFFEEBD9F),
      ink: _ink,
      muted: _muted,
      card: _card,
      line: _line,
      discInk: Color(0xFFFFF8F0),
      discSoft: Color(0xFFFFE7D2),
    ),
    'maghrib' => const AdhanPalette(
      sky: [Color(0xFF2C3833), Color(0xFF1D2823), Color(0xFF141A17)],
      skyStops: [0, 0.52, 1],
      disc: [Color(0xFFF7C98A), Color(0xFFE08A3C), Color(0xFFB85F22)],
      glow: Color(0x52F0B27A),
      glowAlignment: Alignment(-1, -1),
      accent: Color(0xFFE08A3C),
      accentLight: Color(0xFFF0B27A),
      ink: _ink,
      muted: _muted,
      card: _card,
      line: _line,
      discInk: Color(0xFFFFFAF0),
      discSoft: Color(0xFFFFE9C9),
    ),
    'isha' => const AdhanPalette(
      sky: [Color(0xFF2E2A3D), Color(0xFF211E2E), Color(0xFF15131E)],
      skyStops: [0, 0.52, 1],
      disc: [Color(0xFFCFC0EE), Color(0xFF9682C8), Color(0xFF66549C)],
      glow: Color(0x42C3B2E8),
      glowAlignment: Alignment(-1, -1),
      accent: Color(0xFF9682C8),
      accentLight: Color(0xFFC3B2E8),
      ink: _ink,
      muted: _muted,
      card: _card,
      line: _line,
      discInk: Color(0xFFFBF9FF),
      discSoft: Color(0xFFE6DDFB),
    ),
    // الفجر (والافتراضي لأي مفتاح غريب).
    _ => const AdhanPalette(
      sky: [Color(0xFF26343A), Color(0xFF1B272C), Color(0xFF12181B)],
      skyStops: [0, 0.52, 1],
      disc: [Color(0xFFA8DCC9), Color(0xFF5CA896), Color(0xFF35705F)],
      glow: Color(0x478FD0BD),
      glowAlignment: Alignment(1, -1),
      accent: Color(0xFF5CA896),
      accentLight: Color(0xFF8FD0BD),
      ink: _ink,
      muted: _muted,
      card: _card,
      line: _line,
      discInk: Color(0xFFF4FFFB),
      discSoft: Color(0xFFD7F3E8),
    ),
  };
}

String _digits(String s, bool arabic) {
  if (!arabic) return s;
  const eastern =
      '\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669';
  return s.replaceAllMapped(
    RegExp(r'\d'),
    (m) => eastern[int.parse(m.group(0)!)],
  );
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

  /// إغلاق X/رجوع مخصص من مالك الشاشة (جذر الفتح البارد أو
  /// مسار فوق القشرة): يقرر أصليًا الرجوع لما قبل الأذان إن
  /// كان الأذان هو من قدّم التطبيق، أو البقاء داخله إن كان
  /// المستخدم فيه أصلًا. الإغلاق لا يوقف الصوت؛ الإيقاف زرّه
  /// والإشعار كما كانا. بلا معالج: رجوع مسار عادي.
  final VoidCallback? onClose;

  /// معالج أذكار خاص من مالك الشاشة عند غياب قشرة تحتها
  /// (أذان الإقلاع البارد جذرًا وحيدًا): الاستبدال المباشر
  /// هناك كان يترك الأذكار بلا رئيسية تحتها ووضع فوق القفل
  /// مفعّلًا عليها. المالك يطفئ فوق القفل ويبني القشرة ثم
  /// يفتح الأذكار فوقها، فيطابق سلوك الأذان داخل التطبيق.
  /// بلا معالج: استبدال المسار الحالي كما كان.
  final VoidCallback? onAdhkar;

  const AdhanScreen({
    super.key,
    required this.prayerKey,
    required this.startedAt,
    this.onClose,
    this.onAdhkar,
  });

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen>
    with WidgetsBindingObserver, PausableTicker<AdhanScreen> {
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
  bool _closeRequested = false;
  final DateTime _openedAt = DateTime.now();

  bool get _running => !_finished && !_stopped;

  @override
  void initState() {
    super.initState();
    _startedAt = widget.startedAt;
    WidgetsBinding.instance.addObserver(this);
    _load();
    _poll();
    startTicker();
    bindTickerLifecycle();
  }

  @override
  void dispose() {
    unbindTickerLifecycle();
    _ticker?.cancel();
    _toastTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _poll());
  }

  @override
  void stopTicker() {
    _ticker?.cancel();
    _ticker = null;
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
      final lat =
          prefs.getDouble('saved_lat') ??
          prefs.getDouble('prayer_lat') ??
          30.0444;
      final lng =
          prefs.getDouble('saved_lng') ??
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
      final nextKey = adhanScreenPrayerKeys[(idx < 0 ? 0 : idx + 1) % 5];
      final nextTime = nextKey == 'fajr'
          ? tomorrowFajr(pt, now)
          : times[nextKey]!;
      // المؤذن المعروض: اختيار الفرض أو افتراضيه (إسلام صبحي
      // للفجر... إلخ)؛ اسم المجدول فعلًا يصل من لقطة الخدمة
      // في _poll ويتقدّم على هذا إن اختلفا.
      final selected =
          prefs.getString('prayer_muezzin_${widget.prayerKey}') ??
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
          locationLabel:
              prefs.getString('saved_loc_name') ??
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
    } catch (e) {
      // فشل تحميل المواقيت لا يكسر الشاشة: عرض احتياطي بوقت
      // البدء نفسه وشرائح فارغة تُخفى.
      ErrorLog.instance.record(
        'adhan screen: load times failed',
        StackTrace.current,
        kind: 'ui',
        where: 'adhan:screen-load',
        errorType: '${e.runtimeType}',
      );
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
        _silent =
            state['waitingSilent'] == true ||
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
          DateTime.now().difference(_openedAt) > const Duration(seconds: 20) &&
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
        final ok = await RafiqNotificationsService.instance.replayAdhan(
          widget.prayerKey,
        );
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

  /// X وزر/إيماءة الرجوع خروج واحد: الشاشة تتشال ويرجع
  /// المستخدم لما كان قبله (أو داخل التطبيق إن كان فيه)،
  /// بلا إيقاف صوت وبلا كشف الرئيسية. مرة واحدة فقط حتى
  /// لا يكرر لمس مزدوج طلب الإغلاق الأصلي.
  void _handleClose() {
    if (_closeRequested) return;
    // PopScope يمنع حتى Navigator.pop؛ طلب الإغلاق نفسه يفتح
    // الباب (canPop) بعد إعادة البناء، فيمر رجوع مالك الشاشة
    // المتحرك عند البقاء داخل التطبيق. معالج المالك غير
    // متزامن (قناة أصلية أولًا) فتكون إعادة البناء قد تمت.
    setState(() => _closeRequested = true);
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  void _onAdhkar() {
    if (_closeRequested) return;
    final onAdhkar = widget.onAdhkar;
    if (onAdhkar != null) {
      // مرة واحدة: لمس مزدوج لا يبني قشرتين ولا يكرر الحمولة.
      setState(() => _closeRequested = true);
      onAdhkar();
      return;
    }
    // أذكار بعد الصلاة هي قسم «salah» نفسه الذي تفتحه إشعارات
    // ما بعد الصلاة (adhkar:salah) — وجهة واحدة لا نسخة ثانية،
    // وبفرض هذا الأذان نفسه حتى يأخذ العدد سياقه (المعوذات
    // ثلاثًا بعد الفجر والمغرب).
    Navigator.of(context).pushReplacement(
      ThalabPageRoute(
        builder: (_) => AdhkarHubScreen(
          initialCategoryKey: 'salah',
          prayerKey: widget.prayerKey,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    // الرجوع النظامي لا يكشف ما تحت الشاشة من تلقاء نفسه:
    // يمر بمعالج X نفسه فيرجع لما قبل الأذان عند الحاجة.
    // دفع القبلة واستبدال الأذكار لا يتأثران (ليسا رجوعًا).
    if (d == null) {
      return PopScope(
        canPop: _closeRequested,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handleClose();
        },
        child: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    final done = _finished || _stopped;
    final elapsed = done ? _duration : DateTime.now().difference(_startedAt);
    return PopScope(
      canPop: _closeRequested,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleClose();
      },
      child: Stack(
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
            onQibla: () =>
                Navigator.of(context)
                    .push(ThalabPageRoute(builder: (_) => const QiblaScreen())),
            onClose: _handleClose,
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
                        horizontal: 18,
                        vertical: 10,
                      ),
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
      ),
    );
  }
}

/// قياسات شاشة الأذان: كل المقاسات مشتقة من العرض والارتفاع
/// ومقياس الخط معًا؛ القرص وبطاقة المحتوى يتقاسمان ما تبقّى
/// بعد العناصر الثابتة، فلا قصّ ولا تمرير في أي مقاس، وكل
/// أهداف اللمس ٤٨ فأكثر.
class _AdhanMetrics {
  final double padH;
  final double padV;
  final double muezzinH;
  final double orbit;
  final double contentH;
  final double cellsH;
  final double actionH;
  final double gapOrbit;
  final double gapMuezzin;
  final double gapCells;
  final double gapContent;
  final double gapStop;
  final bool compact;

  const _AdhanMetrics({
    required this.padH,
    required this.padV,
    required this.muezzinH,
    required this.orbit,
    required this.contentH,
    required this.cellsH,
    required this.actionH,
    required this.gapOrbit,
    required this.gapMuezzin,
    required this.gapCells,
    required this.gapContent,
    required this.gapStop,
    required this.compact,
  });

  factory _AdhanMetrics.of({
    required double width,
    required double height,
    required double textScale,
    required bool hasCells,
  }) {
    final compact = height < 700 || textScale > 1.15;
    final veryCompact = height < 600;
    final extreme = height < 520;
    final padH = width < 340 ? 16.0 : 24.0;
    final padV = extreme ? 8.0 : 14.0;
    final muezzinH = extreme ? 20.0 : 24.0;
    final actionH = extreme
        ? 48.0
        : veryCompact
        ? 48.0
        : compact
        ? 52.0
        : 60.0;
    final cellsH = hasCells
        ? (extreme
              ? 42.0
              : veryCompact
              ? 48.0
              : compact
              ? 50.0
              : 54.0)
        : 0.0;
    final gapOrbit = extreme
        ? 4.0
        : veryCompact
        ? 6.0
        : compact
        ? 8.0
        : 22.0;
    final gapMuezzin = extreme
        ? 4.0
        : veryCompact
        ? 6.0
        : compact
        ? 6.0
        : 14.0;
    final gapCells = hasCells
        ? (extreme
              ? 6.0
              : veryCompact
              ? 8.0
              : compact
              ? 8.0
              : 20.0)
        : 0.0;
    final gapContent = extreme
        ? 4.0
        : veryCompact
        ? 6.0
        : compact
        ? 10.0
        : 14.0;
    final gapStop = extreme
        ? 6.0
        : veryCompact
        ? 8.0
        : compact
        ? 10.0
        : 11.0;
    // الثابت: حشو رأسي + شريط علوي ٤٨ + مؤذن + خلايا +
    // صفا إجراءات فكرة ٥ (إيقاف/قبلة ثم أذكار) + الفجوات.
    // الباقي للقرص والمحتوى، فلا تمرير في أي مقاس.
    final fixed =
        padV * 2 +
        48 +
        muezzinH +
        cellsH +
        actionH * 2 +
        gapOrbit +
        gapMuezzin +
        gapCells +
        gapContent +
        gapStop;
    final remaining = math.max(96.0, height - fixed - 12);
    var orbit = math.min(width - padH * 2, remaining * 0.58);
    orbit = orbit.clamp(96.0, 256.0);
    var contentH = math.min(190.0, remaining - orbit);
    final contentMin = extreme ? 56.0 : 76.0;
    if (contentH < contentMin) {
      contentH = contentMin;
      orbit = math.max(48.0, remaining - contentH);
    }
    return _AdhanMetrics(
      padH: padH,
      padV: padV,
      muezzinH: muezzinH,
      orbit: orbit,
      contentH: contentH,
      cellsH: cellsH,
      actionH: actionH,
      gapOrbit: gapOrbit,
      gapMuezzin: gapMuezzin,
      gapCells: gapCells,
      gapContent: gapContent,
      gapStop: gapStop,
      compact: compact,
    );
  }
}

/// محتوى موثّق واحد في بطاقة الشاشة: شارة ونص ومصدره،
/// بالعربية والإنجليزية معًا فلا يظهر نص عربي في واجهة
/// إنجليزية ولا العكس.
class _AdhanContent {
  final String badge;
  final String text;
  final String source;
  final double textSize;
  final String badgeEn;
  final String textEn;
  final String sourceEn;
  final double textSizeEn;
  const _AdhanContent(
    this.badge,
    this.text,
    this.source,
    this.textSize, {
    required this.badgeEn,
    required this.textEn,
    required this.sourceEn,
    required this.textSizeEn,
  });
}

/// القائمة الموثّقة الوحيدة لبطاقة المحتوى، تتبدّل كل أذان
/// بالتناوب، ولا نصّ خارجها: آية العنكبوت ٤٥، دعاء بعد
/// الأذان (البخاري ٦١٤)، حديث الصلاة على وقتها (متفق عليه).
const List<_AdhanContent> _adhanContents = [
  _AdhanContent(
    'آية تتغير كل أذان',
    '﴿إِنَّ الصَّلَاةَ تَنْهَىٰ عَنِ الْفَحْشَاءِ وَالْمُنكَرِ ۗ '
        'وَلَذِكْرُ اللَّهِ أَكْبَرُ﴾',
    'سورة العنكبوت · الآية ٤٥',
    18.5,
    badgeEn: 'A verse that changes with each adhan',
    textEn:
        'Indeed, prayer prohibits immorality and wrongdoing, '
        'and the remembrance of Allah is greater.',
    sourceEn: 'Surah Al-Ankabut · Verse 45',
    textSizeEn: 15.5,
  ),
  _AdhanContent(
    'دعاء بعد الأذان',
    '«اللهم ربَّ هذه الدعوة التامة، والصلاة القائمة، آتِ محمدًا '
        'الوسيلة والفضيلة، وابعثه مقامًا محمودًا الذي وعدتَه»',
    'رواه البخاري · ٦١٤',
    17,
    badgeEn: 'Dua after the adhan',
    textEn:
        'O Allah, Lord of this perfect call and established '
        'prayer, grant Muhammad the wasilah and virtue, and raise '
        'him to the praised station You promised him.',
    sourceEn: 'Narrated by Al-Bukhari · 614',
    textSizeEn: 14.5,
  ),
  _AdhanContent(
    'حديث يتغير كل أذان',
    'قال ﷺ: «أحبُّ الأعمال إلى الله: الصلاةُ على وقتِها»',
    'متفق عليه · البخاري ٥٢٧ ومسلم ٨٥',
    18.5,
    badgeEn: 'A hadith that changes with each adhan',
    textEn:
        'The Prophet ﷺ said: “The most beloved deeds to Allah '
        'are prayer at its appointed time.”',
    sourceEn: 'Agreed upon · Al-Bukhari 527 and Muslim 85',
    textSizeEn: 15.5,
  ),
];

/// عرض شاشة الأذان كما في محاكاة widgets-adhan-v2 بالضبط:
/// ثعلب شفاف و«الثعلب · رفيق» والمدينة وإغلاق دائري، ثم قرص
/// ملوّن حسب الصلاة حوله مدار منقّط يدور ببطء ونقطة مضيئة
/// وتنفّس هادئ (يحترمان تقليل الحركة)، الصلاة والوقت داخل
/// القرص والمؤذن تحته، ست خلايا مواقيت الحالية مظلّلة، بطاقة
/// محتوى موثّق يتبدّل كل أذان، أذكار بعد الصلاة أسطوانية
/// بجانبها قبلة دائرية بالدرجة، وإيقاف الأذان/إغلاق. بلا
/// عبارة نداء وبلا مؤشّر جارٍ؛ الحالة تظهر فقط عند الصامت/
/// المكالمة/الكتم/الاكتمال، وعند الانتهاء تثبت البطاقة على
/// دعاء بعد الأذان.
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
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _orbitSpin;
  late final AnimationController _breathe;
  bool _entered = false;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    // مدار يدور دورة كاملة في ٤٦ ثانية كما في المحاكاة.
    _orbitSpin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 46),
    );
    // تنفّس هادئ: نصف الدورة ٢٫٥ ثانية ذهابًا وإيابًا.
    _breathe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceMotion) {
      _enter.value = 1;
      _entered = true;
      _orbitSpin.stop();
      _breathe.stop();
      _breathe.value = 0;
    } else {
      if (!_entered) {
        _entered = true;
        _enter.forward();
      }
      if (!_orbitSpin.isAnimating) _orbitSpin.repeat();
      if (!_breathe.isAnimating) _breathe.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _orbitSpin.dispose();
    _breathe.dispose();
    super.dispose();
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

  Widget _topBar(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanScreenData d,
    String prayerName,
    _AdhanMetrics m,
  ) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Image.asset(
            foxTransparentAsset,
            width: 38,
            height: 38,
            cacheWidth: (38 * MediaQuery.devicePixelRatioOf(context))
                .ceil()
                .clamp(1, 512),
          ),
          const SizedBox(width: 10),
          // Expanded (لا Flexible الرخو) حتى لا تتجمع المساحة
          // غير المستخدمة عند طرف الموقع والإغلاق وتتركهما
          // منزاحين عن حافة المحتوى؛ الفراغ يبقى بين العلامة
          // والموقع، والمجموعة الأخيرة ملاصقة للطرف.
          Expanded(
            flex: 3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.adhanScreenBrand,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    arabic ? 'أذان $prayerName' : 'Adhan · $prayerName',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(color: p.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              // كبسولة الموقع وزر الإغلاق بارتفاع بصري واحد
              // (٤٠ كما في فكرة ٥) داخل هدف لمس ٤٨ للإغلاق.
              child: Container(
                key: const Key('adhan-location-capsule'),
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: p.card,
                  border: Border.all(color: p.line),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 14,
                        color: p.accentLight,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        d.locationLabel,
                        key: const Key('adhan-location'),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: l10n.adhanScreenClose,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onClose,
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  key: const Key('adhan-close'),
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Container(
                      key: const Key('adhan-close-circle'),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.card,
                        border: Border.all(color: p.line),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.close, size: 17, color: p.ink),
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

  String _period(AppLocalizations l10n, bool arabic, String key) =>
      switch (key) {
        'fajr' =>
          arabic
              ? '${l10n.adhanPeriodMorning} · الصلاة خير من النوم'
              : l10n.adhanPeriodMorning,
        'dhuhr' => l10n.adhanPeriodMidday,
        'asr' => l10n.adhanPeriodAfternoon,
        'isha' => arabic ? 'ليلًا' : l10n.adhanPeriodEvening,
        _ => l10n.adhanPeriodEvening,
      };

  /// القرص الملوّن ومداره المنقّط الدوّار ونقطته المضيئة.
  Widget _orbit(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanScreenData d,
    _AdhanMetrics m,
    String prayerName,
  ) {
    final size = m.orbit;
    final disc = size * 200 / 248;
    final radius = size / 2 - 1;
    const dotAngle = -0.95;
    return Center(
      child: SizedBox(
        key: const Key('adhan-orbit'),
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            RotationTransition(
              turns: _orbitSpin,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _OrbitRingPainter(p.ink.withValues(alpha: 0.28)),
                    ),
                  ),
                  Positioned(
                    left: size / 2 + radius * math.cos(dotAngle) - 5.5,
                    top: size / 2 + radius * math.sin(dotAngle) - 5.5,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.accentLight,
                        boxShadow: [
                          BoxShadow(
                            color: p.accentLight.withValues(alpha: 0.9),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: ScaleTransition(
                scale: Tween<double>(begin: 1, end: 1.018).animate(
                  CurvedAnimation(parent: _breathe, curve: Curves.easeInOut),
                ),
                child: Container(
                  width: disc,
                  height: disc,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.36),
                      colors: p.disc,
                      stops: const [0, 0.58, 1],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.38),
                        blurRadius: 40,
                        offset: const Offset(0, 18),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          prayerName,
                          key: const Key('adhan-prayer-name'),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: p.discSoft,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          adhanClock(d.prayerTime, arabic: arabic),
                          key: const Key('adhan-prayer-time'),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: p.discInk,
                            fontSize: (size * 62 / 248).clamp(34.0, 62.0),
                            height: 1.12,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _period(l10n, arabic, d.prayerKey),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: p.discSoft,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// المؤذن تحت القرص، وبجانبه حالة الصامت/المكالمة/الكتم/
  /// الاكتمال فقط إن وُجدت — بلا مؤشّر جارٍ.
  Widget _muezzinRow(
    AdhanPalette p,
    AdhanScreenData d,
    String? statusText,
    IconData statusIcon,
    _AdhanMetrics m,
  ) {
    return SizedBox(
      height: m.muezzinH,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                d.muezzinName,
                key: const Key('adhan-muezzin-name'),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (statusText != null) ...[
                const SizedBox(width: 10),
                Icon(statusIcon, size: 14, color: p.accentLight),
                const SizedBox(width: 4),
                Text(
                  statusText,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: p.accentLight,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// ست خلايا مواقيت، الحالية مظلّلة بلون الصلاة.
  Widget _cells(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanScreenData d,
    _AdhanMetrics m,
  ) {
    return Row(
      children: [
        for (int i = 0; i < d.dayTimes.length && i < 6; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _cell(p, l10n, arabic, d.dayTimes[i], m)),
        ],
      ],
    );
  }

  Widget _cell(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanDayTime t,
    _AdhanMetrics m,
  ) {
    final active = t.key == widget.data.prayerKey;
    return Container(
      key: ValueKey<String>('adhan-day-${t.key}'),
      height: m.cellsH,
      decoration: BoxDecoration(
        color: active ? p.accent.withValues(alpha: 0.20) : p.card,
        border: Border.all(
          color: active ? p.accent.withValues(alpha: 0.55) : p.line,
        ),
        borderRadius: BorderRadius.circular(16),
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
                  color: active ? p.accentLight : p.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                adhanClock(t.time, arabic: arabic),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// فهرس المحتوى الموثّق: يتناوب مع كل أذان (يوم × ٥ فروض)،
  /// وعند الانتهاء يثبت على دعاء بعد الأذان.
  int _contentIndex(AdhanScreenData d) {
    if (widget.finished) return 1;
    final day = DateTime(
      d.prayerTime.year,
      d.prayerTime.month,
      d.prayerTime.day,
    ).difference(DateTime(2024)).inDays;
    final idx = adhanScreenPrayerKeys.indexOf(d.prayerKey);
    return (day * 5 + (idx < 0 ? 0 : idx)) % _adhanContents.length;
  }

  Widget _contentCard(
    AdhanPalette p,
    _AdhanMetrics m,
    double width,
    int index,
    bool arabic,
  ) {
    final c = _adhanContents[index];
    final badge = arabic ? c.badge : c.badgeEn;
    final text = arabic ? c.text : c.textEn;
    final source = arabic ? c.source : c.sourceEn;
    return Container(
      key: const Key('adhan-verse-card'),
      width: double.infinity,
      height: m.contentH,
      padding: EdgeInsets.symmetric(
        horizontal: 18,
        vertical: m.compact ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: p.card,
        border: Border.all(color: p.line),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                badge,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: p.accentLight,
                  fontSize: 11,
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
                  width: math.max(160.0, width - m.padH * 2 - 36),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: arabic ? c.textSize : c.textSizeEn,
                      height: arabic ? 1.85 : 1.55,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              source,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: p.muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// إجراءات فكرة ٥: إيقاف أحمر خفيف بجانبه قبلة أسطوانية
  /// بارزة، وتحتهما أذكار بعد الصلاة عريضة بتلوين خفيف.
  /// لا إغلاق سفلي؛ الإغلاق في الأعلى فقط. عند الانتهاء
  /// يتحول الإيقاف بهدوء إلى «اكتمل الأذان» بلا قفزة مقاس.
  Widget _actions(
    AdhanPalette p,
    AppLocalizations l10n,
    bool arabic,
    AdhanScreenData d,
    _AdhanMetrics m,
  ) {
    final degrees = _digits('${d.qiblaDegrees.round()}°', arabic);
    final stopLabel = widget.finished
        ? l10n.adhanScreenCompleted
        : l10n.adhanScreenStop;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: !widget.finished,
                label: stopLabel,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('adhan-stop'),
                    onTap: widget.finished ? null : widget.onStopReplay,
                    borderRadius: BorderRadius.circular(24),
                    child: AnimatedContainer(
                      // مفتاح بالمقاس: تغيير ارتفاع الشاشة يثبت
                      // فورًا بمحاذاة القبلة، واللون وحده يتحرك
                      // عند اكتمال الأذان بالمقاس نفسه.
                      key: ValueKey<double>(m.actionH),
                      duration: _reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                      height: m.actionH,
                      decoration: BoxDecoration(
                        color: widget.finished
                            ? p.accent.withValues(alpha: 0.12)
                            : const Color(0xFFE15A4B).withValues(alpha: 0.15),
                        border: Border.all(
                          color: widget.finished
                              ? p.accent.withValues(alpha: 0.40)
                              : const Color(0xFFFF9682).withValues(alpha: 0.55),
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  widget.finished
                                      ? Icons.check_circle_outline
                                      : Icons.stop_rounded,
                                  size: 19,
                                  color: widget.finished
                                      ? p.accentLight
                                      : const Color(0xFFFFC4B6),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  stopLabel,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: widget.finished
                                        ? p.accentLight
                                        : const Color(0xFFFFC4B6),
                                    fontSize: 15,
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
                ),
              ),
            ),
            const SizedBox(width: 11),
            Semantics(
              button: true,
              label: l10n.widgetShortcutQibla,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('adhan-qibla'),
                  onTap: widget.onQibla,
                  borderRadius: BorderRadius.circular(999),
                  child: Ink(
                    width: 118,
                    height: m.actionH,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          p.accentLight.withValues(alpha: 0.20),
                          p.accentLight.withValues(alpha: 0.07),
                        ],
                      ),
                      border: Border.all(
                        color: p.accentLight.withValues(alpha: 0.55),
                      ),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.10),
                          blurRadius: 0,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.explore_rounded,
                                size: 19,
                                color: p.accentLight,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${l10n.widgetShortcutQibla} · $degrees',
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  color: p.accentLight,
                                  fontSize: 13.5,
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
              ),
            ),
          ],
        ),
        SizedBox(height: m.gapStop),
        Semantics(
          button: true,
          label: l10n.adhanScreenAdhkarAfter,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('adhan-adhkar'),
              onTap: widget.onAdhkar,
              borderRadius: BorderRadius.circular(24),
              child: Ink(
                height: m.actionH - 2,
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.14),
                  border: Border.all(
                    color: p.accentLight.withValues(alpha: 0.40),
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.spa_outlined,
                            size: 19,
                            color: p.accentLight,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.adhanScreenAdhkarAfter,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: p.accentLight,
                              fontSize: 15.5,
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
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // الشاشة تُدفع فوق أي شاشة بلا Scaffold: Material شفاف
    // وإلغاء زخرفة النص، وخط التطبيق المختار على الشاشة كلها.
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
    // بلا مؤشّر جارٍ: الحالة تظهر فقط صامت/مكالمة/كتم/اكتمل.
    final statusText = widget.finished
        ? null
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
    final maxScale = MediaQuery.sizeOf(context).height < 680 ? 1.15 : 1.3;
    final contentIndex = _contentIndex(d);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(minScaleFactor: 0.9, maxScaleFactor: maxScale),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          final w = constraints.maxWidth;
          // القياسات على المساحة الآمنة حتى لا يفيض المحتوى
          // بمقدار شريطي الحالة والتنقّل، والخلفية كاملة الشاشة.
          final insets = MediaQuery.paddingOf(context);
          final safeW = w - insets.horizontal;
          final safeH = h - insets.vertical;
          final textScale = MediaQuery.textScalerOf(context).scale(100) / 100;
          final m = _AdhanMetrics.of(
            width: safeW,
            height: safeH,
            textScale: textScale,
            hasCells: d.dayTimes.isNotEmpty,
          );
          final glowSize = math.min(340.0, w * 0.92);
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
                top: -glowSize * 0.36,
                left: p.glowAlignment.x < 0 ? -glowSize * 0.2 : null,
                right: p.glowAlignment.x < 0 ? null : -glowSize * 0.2,
                width: glowSize,
                height: glowSize,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [p.glow, p.glow.withValues(alpha: 0)],
                        stops: const [0, 0.68],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 466),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        m.padH,
                        m.padV,
                        m.padH,
                        m.padV,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _topBar(p, l10n, arabic, d, prayerName, m),
                          SizedBox(height: m.gapOrbit),
                          _reveal(_orbit(p, l10n, arabic, d, m, prayerName), 0),
                          SizedBox(height: m.gapMuezzin),
                          _reveal(
                            _muezzinRow(p, d, statusText, statusIcon, m),
                            0.10,
                          ),
                          if (d.dayTimes.isNotEmpty) ...[
                            SizedBox(height: m.gapCells),
                            _reveal(_cells(p, l10n, arabic, d, m), 0.18),
                          ],
                          SizedBox(height: m.gapContent),
                          _reveal(
                            AnimatedSwitcher(
                              duration: _reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 350),
                              child: KeyedSubtree(
                                key: ValueKey<int>(contentIndex),
                                child: _contentCard(
                                  p,
                                  m,
                                  safeW,
                                  contentIndex,
                                  arabic,
                                ),
                              ),
                            ),
                            0.26,
                          ),
                          const Spacer(),
                          _reveal(_actions(p, l10n, arabic, d, m), 0.34),
                        ],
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
}

/// حلقة مدار منقّطة حول القرص، تدور مع النقطة المضيئة.
class _OrbitRingPainter extends CustomPainter {
  final Color color;
  const _OrbitRingPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 1;
    final circumference = 2 * math.pi * radius;
    final segments = math.max(24, (circumference / 12).round());
    final sweep = math.pi / segments;
    for (int i = 0; i < segments; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * 2 * sweep,
        sweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_OrbitRingPainter old) => old.color != color;
}
