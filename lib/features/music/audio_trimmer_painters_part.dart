part of 'audio_trimmer_screen.dart';

/// رسّام الموجة وأدوات الإطار (صندوق الوقت والزر) — نقل حرفي من
/// audio_trimmer_screen.dart بلا أي تغيير سلوك.
/// رسّام الموجة: أعمدة + تظليل التحديد + المقابض + المؤشر + العلامات.
class _WavePainter extends CustomPainter {
  final List<double> wave;
  final double total;
  final double start;
  final double end;
  final List<int> bookmarks;
  final ValueListenable<double> playhead;

  /// لون الثيم المختار للتحديد والأعمدة والمقابض.
  final Color accentColor;

  _WavePainter({
    required this.wave,
    required this.total,
    required this.start,
    required this.end,
    required this.bookmarks,
    required this.playhead,
    required this.accentColor,
  }) : super(repaint: playhead);

  /// الجزء الثابت (أعمدة/تحديد/مقابض/علامات) يُسجَّل مرة ويُعاد
  /// رسمه كصورة مع كل نبضة مؤشر، بدل إعادة رسم 96 عمودًا عشرات
  /// المرات في الثانية أثناء التشغيل. يتجدد فقط عند تغيّر مدخلاته.
  static ui.Picture? _cachedStatic;
  static Object? _cachedKey;

  @override
  void paint(Canvas canvas, Size size) {
    if (wave.isEmpty || total <= 0 || size.width <= 0) return;
    final key = (
      size,
      identityHashCode(wave),
      wave.length,
      total,
      start,
      end,
      identityHashCode(bookmarks),
      bookmarks.length,
      accentColor,
    );
    if (_cachedStatic == null || _cachedKey != key) {
      final recorder = ui.PictureRecorder();
      _paintStatic(Canvas(recorder), size);
      _cachedStatic?.dispose();
      _cachedStatic = recorder.endRecording();
      _cachedKey = key;
    }
    canvas.drawPicture(_cachedStatic!);
    // المؤشر وحده يتحرك كل نبضة.
    final px = trimWaveX(playhead.value, total: total, width: size.width);
    canvas.drawLine(
      Offset(px, 0),
      Offset(px, size.height),
      Paint()
        ..color = accentColor
        ..strokeWidth = 2.5,
    );
    canvas.drawCircle(
      Offset(px, size.height / 2),
      4,
      Paint()..color = accentColor,
    );
  }

  void _paintStatic(Canvas canvas, Size size) {
    if (wave.isEmpty || total <= 0 || size.width <= 0) return;
    final w = size.width;
    final h = size.height;
    final n = wave.length;
    final plotW = math.max(1.0, w - trimWaveInset * 2);
    final slot = plotW / n;
    final barW = math.max(2.0, slot * 0.58);
    final midY = h / 2;
    final maxBar = h * 0.66;

    final sx = trimWaveX(start, total: total, width: w);
    final ex = trimWaveX(end, total: total, width: w);

    // تظليل التحديد
    canvas.drawRect(
      Rect.fromLTRB(sx, 0, ex, h),
      Paint()..color = accentColor.withValues(alpha: 0.10),
    );

    final inPaint = Paint()..color = accentColor;
    final outPaint = Paint()..color = Colors.white24;
    for (var i = 0; i < n; i++) {
      final cx = trimWaveInset + (i + 0.5) * slot;
      final t = (i + 0.5) / n * total;
      final inside = t >= start && t <= end;
      final bh = math.max(5.0, wave[i] * maxBar);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, midY), width: barW, height: bh),
        const Radius.circular(3),
      );
      canvas.drawRRect(r, inside ? inPaint : outPaint);
    }

    // العلامات المرجعية
    final flagPaint = Paint()..color = ThalabPalette.gold;
    for (final s in bookmarks) {
      final x = trimWaveX(s.toDouble(), total: total, width: w);
      if (x < 0 || x > w) continue;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, 18),
        Paint()
          ..color = ThalabPalette.gold
          ..strokeWidth = 1.5,
      );
      final flagDir = x > w - trimWaveInset - 12 ? -1.0 : 1.0;
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 10 * flagDir, 4.5)
        ..lineTo(x, 9)
        ..close();
      canvas.drawPath(path, flagPaint);
    }

    // المقابض
    final linePaint = Paint()
      ..color = ThalabPalette.ivory
      ..strokeWidth = 3;
    canvas.drawLine(Offset(sx, 0), Offset(sx, h), linePaint);
    canvas.drawLine(Offset(ex, 0), Offset(ex, h), linePaint);
    final knobFill = Paint()..color = ThalabPalette.ivory;
    final knobRing = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawCircle(Offset(sx, 16), 9, knobFill);
    canvas.drawCircle(Offset(sx, 16), 9, knobRing);
    canvas.drawCircle(Offset(ex, h - 16), 9, knobFill);
    canvas.drawCircle(Offset(ex, h - 16), 9, knobRing);
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) {
    return old.wave != wave ||
        old.total != total ||
        old.start != start ||
        old.end != end ||
        old.bookmarks != bookmarks;
  }
}

class _TimeBox extends StatelessWidget {
  final String label;
  final String time;
  final Color cardBg;
  final Color borderColor;
  final bool highlight;

  const _TimeBox({
    required this.label,
    required this.time,
    required this.cardBg,
    required this.borderColor,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: highlight ? 1.5 : 1),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: highlight
                  ? ThalabPalette.accent(context)
                  : ThalabPalette.muted(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            time,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: highlight ? ThalabPalette.accent(context) : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.hint,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        // أصغر قليلًا: حشوة وأيقونة وخط أنحف مع بقاء هدف لمس مريح.
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.7)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              hint,
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
