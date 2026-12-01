import 'dart:async';

enum EqualizerPreset {
  balanced('متوازن (افتراضي)'),
  voiceBoost('نقاء التلاوة والكلام'),
  nightCalm('الوضع الليلي الهادئ'),
  deepBass('صوت محيطي عميق');

  final String label;
  const EqualizerPreset(this.label);
}

class SleepTimerController {
  Timer? _timer;
  Duration remaining = Duration.zero;
  bool isActive = false;

  void start({
    required Duration duration,
    required void Function(Duration remaining, double volumeFactor) onTick,
    required void Function() onComplete,
  }) {
    cancel();
    remaining = duration;
    isActive = true;

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (remaining.inSeconds <= 1) {
        cancel();
        onComplete();
      } else {
        remaining -= const Duration(seconds: 1);
        // تلاشي تدريجي للصوت خلال آخر 30 ثانية قبل الإغلاق
        double volumeFactor = 1.0;
        if (remaining.inSeconds <= 30) {
          volumeFactor = (remaining.inSeconds / 30.0).clamp(0.1, 1.0);
        }
        onTick(remaining, volumeFactor);
      }
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    remaining = Duration.zero;
    isActive = false;
  }
}
