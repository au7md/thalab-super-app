import 'dart:async';

import 'package:flutter/foundation.dart';

import 'audio_channel_hub.dart';

/// AUD-06: مصدر حالة المسجل الواحد.
///
/// قبلًا كانت الحالة (جارٍ/موقوف/عدّاد/فصول) محبوسة في شاشة
/// المسجل: حفظ أو إلغاء من الإشعار بلا شاشة مفتوحة يضيع الفصول
/// ويترك حالة شبحية، وشاشة جديدة لا تعرف أن تسجيلًا جاريًا أصلًا
/// فتعرض «ابدأ» ويفشل البدء بصمت. الآن هذا المتحكم المفرد يستمع
/// لأحداث الإشعار دائمًا (منذ أول استعمال) ويملك الحالة والعدّاد
/// والفصول، والشاشة تعرض منه فقط وتتفاعل مع أحداثه للتنبيه
/// وتحديث القائمة. وعند فتح الشاشة/عودة التطبيق يزامن من الأصلي
/// (`getRecordState`) فالأصلي هو الحقيقة الأخيرة.
class RecorderController {
  RecorderController({
    required Stream<String> actions,
    this._invoke,
    this._saveBookmarks,
  }) {
    _sub = actions.listen(handleAction);
  }

  static RecorderController? _instance;

  /// النسخة المشتركة: تستمع لقناة الصوتيات مرة واحدة طوال عمر
  /// التطبيق، لا مع عمر شاشة.
  static RecorderController get instance {
    var c = _instance;
    if (c == null) {
      final hub = AudioChannelHub.instance;
      hub.init();
      c = RecorderController(
        actions: hub.recActions,
        invoke: (method, [args]) =>
            AudioChannelHub.channel.invokeMethod<Object?>(method, args),
        saveBookmarks: AudioStudioUtils.saveBookmarks,
      );
      _instance = c;
    }
    return c;
  }

  final Future<Object?> Function(String method, [Object? args])? _invoke;
  final Future<void> Function(String path, List<int> marks)? _saveBookmarks;
  late final StreamSubscription<String> _sub;

  bool _isRecording = false;
  bool _isPaused = false;
  String _title = '';
  final List<int> _bookmarksSec = <int>[];
  final Stopwatch _stopwatch = Stopwatch();
  Duration _elapsedBase = Duration.zero;

  /// عملية بدء/إيقاف جارية: تمنع الازدواج وتمنع مزامنة تقطعها.
  bool busy = false;

  /// العدّاد المعروض: يتحرك من ساعة الإيقاف مباشرة بلا انتظار
  /// رد قناة النظام، كما كان في الشاشة.
  final ValueNotifier<Duration> elapsed = ValueNotifier<Duration>(
    Duration.zero,
  );

  final StreamController<String> _events = StreamController<String>.broadcast();

  /// أحداث الإشعار بعد تطبيقها على الحالة: الشاشة تستعملها
  /// للتنبيه وتحديث القائمة فقط، لا لاشتقاق الحالة.
  Stream<String> get events => _events.stream;

  bool get isRecording => _isRecording;
  bool get isPaused => _isPaused;
  String get title => _title;
  List<int> get bookmarksSec => _bookmarksSec;
  Duration get elapsedNow =>
      _isRecording ? _elapsedBase + _stopwatch.elapsed : Duration.zero;

  void refreshElapsed() {
    if (_isRecording && !_isPaused) elapsed.value = elapsedNow;
  }

  /// فصل عند الثانية الحالية: false لو مكرر أو بلغ السقف.
  bool addBookmark(int sec) {
    if (!_isRecording || _bookmarksSec.length >= 200) return false;
    if (_bookmarksSec.contains(sec)) return false;
    _bookmarksSec
      ..add(sec)
      ..sort();
    return true;
  }

  void markStarted({required String title}) {
    _isRecording = true;
    _isPaused = false;
    _title = title;
    _bookmarksSec.clear();
    _elapsedBase = Duration.zero;
    _stopwatch
      ..reset()
      ..start();
    elapsed.value = Duration.zero;
  }

  void markPaused() {
    if (!_isRecording || _isPaused) return;
    _stopwatch.stop();
    _isPaused = true;
    elapsed.value = elapsedNow;
  }

  void markResumed() {
    if (!_isRecording || !_isPaused) return;
    _isPaused = false;
    _stopwatch.start();
    elapsed.value = elapsedNow;
  }

  /// انتهى التسجيل وحُفظ في [savedPath] (فارغ = لم يُحفظ):
  /// الفصول تُحفظ هنا حتى لو لم توجد شاشة تسمع.
  Future<void> markStopped(String savedPath) async {
    final marks = List<int>.from(_bookmarksSec);
    _reset();
    if (savedPath.isNotEmpty) {
      await _saveBookmarks?.call(savedPath, marks);
    }
  }

  void markCancelled() => _reset();

  void _reset() {
    _isRecording = false;
    _isPaused = false;
    _title = '';
    _bookmarksSec.clear();
    _elapsedBase = Duration.zero;
    _stopwatch
      ..stop()
      ..reset();
    elapsed.value = Duration.zero;
  }

  /// حدث إشعار أصلي: يُطبَّق على الحالة دائمًا ثم يُعاد بثه
  /// للشاشة إن وجدت.
  void handleAction(String action) {
    if (action == 'paused') {
      markPaused();
    } else if (action == 'resumed') {
      markResumed();
    } else if (action.startsWith('stopped:')) {
      unawaited(markStopped(action.substring('stopped:'.length)));
    } else if (action == 'cancelled') {
      markCancelled();
    } else {
      return;
    }
    _events.add(action);
  }

  /// مزامنة من الأصلي عند فتح الشاشة/عودة التطبيق: تسجيل جارٍ
  /// لا تعرفه الحالة يُتبنّى بعدّاده وعنوانه (والفصول تبقى إن
  /// كان نفس التسجيل)، وحالة «جارٍ» بلا تسجيل أصلي تُصفَّر.
  Future<void> syncFromNative() async {
    final invoke = _invoke;
    if (invoke == null || busy) return;
    Object? raw;
    try {
      raw = await invoke('getRecordState');
    } catch (e) {
      debugPrint('recorder_controller.dart: getRecordState failed: $e');
      return;
    }
    if (raw is! Map) return;
    final recording = raw['recording'] == true;
    if (!recording) {
      if (_isRecording) {
        _reset();
        _events.add('synced-idle');
      }
      return;
    }
    final paused = raw['paused'] == true;
    final title = raw['title']?.toString() ?? '';
    final elapsedMs = (raw['elapsedMs'] as num?)?.toInt() ?? 0;
    if (!_isRecording || _title != title) {
      _bookmarksSec.clear();
    }
    _isRecording = true;
    _isPaused = paused;
    _title = title;
    _elapsedBase = Duration(milliseconds: elapsedMs < 0 ? 0 : elapsedMs);
    _stopwatch.reset();
    if (!paused) _stopwatch.start();
    elapsed.value = elapsedNow;
    _events.add('synced-recording');
  }

  @visibleForTesting
  Future<void> disposeForTest() async {
    await _sub.cancel();
    await _events.close();
    elapsed.dispose();
  }
}
