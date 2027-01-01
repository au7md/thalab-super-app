// منطق تشغيل فيديو نقي قابل للاختبار: تراكم ±10 وتنسيق الزمن
// ومهلة التهيئة وبوابة إيقاف الخلفية.

import 'dart:async';
import 'dart:ui' show AppLifecycleState;

/// بوابة إيقاف فيديو المعرض عند مغادرة التطبيق (طلب أحمد):
/// أي انتقال لغير مرئي/موقوف (inactive/paused/hidden/detached)
/// يوقف الفيديو فورًا، والعودة للمقدمة (resumed) لا تستأنفه
/// أبدًا من تلقاء نفسها — الاستئناف بضغطة تشغيل صريحة فقط.
///
/// البوابة تسدّ كل مسارات التشغيل التلقائي لا مسار العودة وحده:
/// اكتمال التهيئة أثناء الخلفية، وإعادة بناء الصفحة
/// (didUpdateWidget)، وإغلاق ورقة الخيارات — كلها تسأل
/// [allowsAutoPlay] قبل أي play تلقائي.
class VideoBackgroundPauseGate {
  bool _backgrounded = false;
  bool _awaitingUserPlay = false;

  /// التطبيق حاليًا في غير المقدمة المرئية.
  bool get isBackgrounded => _backgrounded;

  /// أُوقف الفيديو بسبب مغادرة التطبيق وينتظر ضغطة تشغيل.
  bool get awaitingUserPlay => _awaitingUserPlay;

  /// هل يجوز أي تشغيل تلقائي الآن؟ لا أثناء الخلفية، ولا بعد
  /// العودة منها حتى يضغط المستخدم تشغيل بنفسه.
  bool get allowsAutoPlay => !_backgrounded && !_awaitingUserPlay;

  /// هل هذه الحالة مغادرة للمقدمة تستوجب إيقافًا فوريًا؟
  static bool isBackgroundState(AppLifecycleState state) =>
      state == AppLifecycleState.inactive ||
      state == AppLifecycleState.paused ||
      state == AppLifecycleState.hidden ||
      state == AppLifecycleState.detached;

  /// يسجّل انتقال دورة حياة ويعيد true إذا وجب على المستدعي
  /// إيقاف المشغل الآن. resumed تعيد false دائمًا: لا تشغيل
  /// تلقائي عند العودة، وانتظار ضغطة المستخدم يبقى قائمًا.
  ///
  /// الانتظار يُفرض حتى لو لم يكن الفيديو يعمل لحظة المغادرة
  /// (تهيئة لم تكتمل بعد مثلًا) حتى لا يبدأ وحده عند العودة.
  bool onLifecycle(AppLifecycleState state) {
    if (isBackgroundState(state)) {
      _backgrounded = true;
      _awaitingUserPlay = true;
      return true;
    }
    if (state == AppLifecycleState.resumed) {
      _backgrounded = false;
    }
    return false;
  }

  /// ضغطة تشغيل/إعادة صريحة من المستخدم: وحدها تفتح البوابة.
  void onExplicitUserPlay() {
    _awaitingUserPlay = false;
  }
}

/// مهلة تهيئة فيديو محلي: صيغة غير مدعومة قد لا ترمي خطأ أبدًا
/// فيدور مؤشر التحميل للأبد (GAL-11)؛ ١٥ ثانية سخية لملف محلي.
const Duration kVideoInitTimeout = Duration(seconds: 15);

/// نتيجة تهيئة فيديو مصنّفة لعرض رسالة صادقة بدل دوّار أبدي.
enum VideoInitOutcome { ready, failed, timedOut }

/// يشغّل [initialize] بمهلة [timeout] ويعيد النتيجة بلا رمي:
/// اكتمال في الوقت ready، ورمي failed مع الخطأ، وتجاوز المهلة
/// timedOut. إكمال أو خطأ متأخر بعد المهلة يُبتلع ولا يهرب
/// غير معالَج ولا يغيّر النتيجة، وعلى المستدعي التخلص من
/// المتحكم عند غير ready.
Future<({VideoInitOutcome outcome, Object? error})> initializeVideoWithTimeout(
  Future<void> Function() initialize, {
  Duration timeout = kVideoInitTimeout,
}) {
  final completer = Completer<({VideoInitOutcome outcome, Object? error})>();
  final timer = Timer(timeout, () {
    if (!completer.isCompleted) {
      completer.complete((outcome: VideoInitOutcome.timedOut, error: null));
    }
  });
  Future<void> run() async {
    try {
      await initialize();
      if (!completer.isCompleted) {
        completer.complete((outcome: VideoInitOutcome.ready, error: null));
      }
    } catch (e) {
      if (!completer.isCompleted) {
        completer.complete((outcome: VideoInitOutcome.failed, error: e));
      }
    } finally {
      timer.cancel();
    }
  }

  unawaited(run());
  return completer.future;
}

/// هدف بحث متراكم: نقرات سريعة متتالية تُبنى على الهدف السابق لا
/// على موضع المتحكم الذي لم يصل بعد، فيظهر المجموع (+20، -30...).
class CumulativeSeek {
  int _pendingSeconds = 0;
  int? _targetMs;
  DateTime? _lastTapAt;

  int get pendingSeconds => _pendingSeconds;

  /// يسجّل نقرة ±[seconds] ويعيد (الهدف بالمللي، المجموع بالثواني).
  ({int targetMs, int totalSeconds}) tap({
    required int seconds,
    required int positionMs,
    required int durationMs,
    required DateTime now,
  }) {
    final recent =
        _lastTapAt != null &&
        now.difference(_lastTapAt!) <= const Duration(milliseconds: 900);
    if (!recent || _targetMs == null) {
      _pendingSeconds = 0;
      _targetMs = positionMs;
    }
    _pendingSeconds += seconds;
    _lastTapAt = now;
    final maxMs = durationMs < 0 ? 0 : durationMs;
    _targetMs = (_targetMs! + seconds * 1000).clamp(0, maxMs).toInt();
    return (targetMs: _targetMs!, totalSeconds: _pendingSeconds);
  }

  void reset() {
    _pendingSeconds = 0;
    _targetMs = null;
    _lastTapAt = null;
  }
}

/// سرعات تشغيل فيديو المعرض المعروضة في زر السرعة وورقة
/// الإعدادات معًا — مصدر واحد حتى لا تختلف القائمتان.
const List<double> kVideoPlaybackSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

/// نص زر السرعة: 1x و2x بلا كسر، و0.75x و1.25x كما هي.
String formatPlaybackSpeed(double speed) {
  if (speed == speed.roundToDouble()) return '${speed.toInt()}x';
  return '${speed}x';
}

/// هل تجاوز تكبير الفيديو حدّ اعتبار الصفحة مكبّرة (قفل تمرير
/// الصفحات وإظهار زر إعادة الحجم)؟ نفس عتبة الصور.
bool isVideoZoomedScale(double scale) => scale > 1.02;

/// فعل النقرة المزدوجة على الفيديو بحسب التكبير وموضعها الأفقي.
enum VideoDoubleTapAction { seekBack, seekForward, zoomIn, resetZoom }

/// مكبّر: أي نقرة مزدوجة تعيد الحجم الطبيعي. غير مكبّر: الطرفان
/// بحث ±10 كما كان، والوسط تكبير عند نقطة النقر كالصور.
VideoDoubleTapAction videoDoubleTapAction({
  required bool zoomed,
  required double dxFraction,
}) {
  if (zoomed) return VideoDoubleTapAction.resetZoom;
  if (dxFraction < 0.4) return VideoDoubleTapAction.seekBack;
  if (dxFraction > 0.6) return VideoDoubleTapAction.seekForward;
  return VideoDoubleTapAction.zoomIn;
}

/// زمن فيديو: m:ss، وh:mm:ss عند ساعة فأكثر.
String formatVideoClock(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$ss';
  return '${m.toString().padLeft(2, '0')}:$ss';
}
