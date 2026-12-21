import 'package:flutter/widgets.dart';

/// مؤقت شاشة بيتوقف لما التطبيق يخرج من المقدمة ويرجع يشتغل لما يرجع.
///
/// مؤقتات الواجهة (عدّاد الصلاة القادمة، عدّاد الإفطار، نبضة الساعة)
/// مالهاش لازمة وهي مش مشاهدة، وبتحرّك المعالج وتاكل بطارية كل ثانية
/// في الخلفية. الشاشة بتمزج [PausableTicker] وبتنفّذ [startTicker]
/// و[stopTicker]، وبتنادي [bindTickerLifecycle] في `initState`
/// و[unbindTickerLifecycle] في `dispose`.
///
/// التوقف والاستئناف idempotent: `AppLifecycleListener` بينادي أكتر من
/// نداء في نفس الانتقال (hidden ثم paused)، ومش عايزين مؤقتين.
mixin PausableTicker<T extends StatefulWidget> on State<T> {
  AppLifecycleListener? _lifecycle;
  bool _paused = false;

  /// يبدأ المؤقت أو يستأنفه.
  void startTicker();

  /// يوقف المؤقت بلا إتلاف حالته.
  void stopTicker();

  /// هل التطبيق في الخلفية الآن؟
  bool get tickerPaused => _paused;

  void bindTickerLifecycle() {
    _lifecycle ??= AppLifecycleListener(
      onPause: _pause,
      onHide: _pause,
      onDetach: _pause,
      onShow: _resume,
      onResume: _resume,
    );
  }

  void unbindTickerLifecycle() {
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  void _pause() {
    if (_paused) return;
    _paused = true;
    stopTicker();
  }

  void _resume() {
    if (!_paused) return;
    _paused = false;
    startTicker();
  }
}
