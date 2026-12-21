// منطق تشغيل فيديو نقي قابل للاختبار: تراكم ±10 وتنسيق الزمن.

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
