part of 'media_viewer_screen.dart';

/// إطار القص التفاعلي ورسّام القناع — اتقصّت من media_viewer_screen.dart زي ما هي.
class _InteractiveCropFrame extends StatefulWidget {
  final Widget child;
  final Rect normalizedRect;
  final double? lockedAspectRatio;
  final ValueChanged<Rect> onRectChanged;

  const _InteractiveCropFrame({
    required this.child,
    required this.normalizedRect,
    required this.lockedAspectRatio,
    required this.onRectChanged,
  });

  @override
  State<_InteractiveCropFrame> createState() => _InteractiveCropFrameState();
}

class _InteractiveCropFrameState extends State<_InteractiveCropFrame> {
  static const double _minSpan = 0.14;

  // منطقة لمس المقبض 48 (GEN-14) والنقطة البصرية 15 كما هي.
  static const double _handleTouchSize = 48;

  void _updateEdge({
    double dLeft = 0,
    double dTop = 0,
    double dRight = 0,
    double dBottom = 0,
  }) {
    final r = widget.normalizedRect;
    final target = widget.lockedAspectRatio;
    if (target == null || !target.isFinite || target <= 0) {
      final l = (r.left + dLeft).clamp(0.0, r.right - _minSpan);
      final t = (r.top + dTop).clamp(0.0, r.bottom - _minSpan);
      final ri = (r.right + dRight).clamp(l + _minSpan, 1.0);
      final b = (r.bottom + dBottom).clamp(t + _minSpan, 1.0);
      widget.onRectChanged(Rect.fromLTRB(l, t, ri, b));
      return;
    }

    // نسبة مقيدة: الطرف المقابل للمسحوب مرساة ثابتة، والبعد الآخر
    // يُشتق من البعد المسحوب — كل المقابض الثمانية حية، لا الأركان
    // اليمنى/السفلية فقط كما كان (المقابض اليسرى/العلوية كانت ميتة
    // لأن الاشتقاق كان يعيد كتابتها من l/t الثابتين).
    final dragL = dLeft != 0, dragR = dRight != 0;
    final dragT = dTop != 0, dragB = dBottom != 0;
    final minW = _minSpan > _minSpan * target ? _minSpan : _minSpan * target;

    // العرض المرشح من السحب الأفقي، أو من العمودي عبر النسبة.
    double candW;
    if ((dragL || dragR) && (dragT || dragB)) {
      // ركن: البعد الأكبر حركةً يقود، والآخر يتبعه.
      final wFromH = r.width + dRight - dLeft;
      final wFromV = (r.height + dBottom - dTop) * target;
      candW = (dRight - dLeft).abs() >= (dBottom - dTop).abs()
          ? wFromH
          : wFromV;
    } else if (dragL || dragR) {
      candW = r.width + dRight - dLeft;
    } else {
      candW = (r.height + dBottom - dTop) * target;
    }

    // حدود العرض بحسب المساحة المتاحة من المرساة لاتجاه السحب.
    final availW = dragL
        ? r.right
        : dragR
        ? 1.0 - r.left
        : 1.0;
    final availH = dragT
        ? r.bottom
        : dragB
        ? 1.0 - r.top
        : 1.0;
    var maxW = availW < availH * target ? availW : availH * target;
    if (maxW < minW) maxW = minW;
    final w = candW.clamp(minW, maxW);
    final h = w / target;

    // الموضع: مرساة مقابلة للركن/الحافة، وتمركز في البعد غير المسحوب.
    final double l;
    if (dragL) {
      l = r.right - w;
    } else if (dragR) {
      l = r.left;
    } else {
      l = (r.center.dx - w / 2).clamp(0.0, 1.0 - w);
    }
    final double t;
    if (dragT) {
      t = r.bottom - h;
    } else if (dragB) {
      t = r.top;
    } else {
      t = (r.center.dy - h / 2).clamp(0.0, 1.0 - h);
    }
    widget.onRectChanged(
      Rect.fromLTWH(l.clamp(0.0, 1.0 - w), t.clamp(0.0, 1.0 - h), w, h),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final rect = Rect.fromLTRB(
          widget.normalizedRect.left * w,
          widget.normalizedRect.top * h,
          widget.normalizedRect.right * w,
          widget.normalizedRect.bottom * h,
        );

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: widget.child),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _CropMaskPainter(cropRect: rect)),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: GestureDetector(
                onPanUpdate: (d) {
                  final dx = d.delta.dx / w;
                  final dy = d.delta.dy / h;
                  final r = widget.normalizedRect;
                  final cw = r.width;
                  final ch = r.height;
                  final nl = (r.left + dx).clamp(0.0, 1.0 - cw);
                  final nt = (r.top + dy).clamp(0.0, 1.0 - ch);
                  widget.onRectChanged(Rect.fromLTWH(nl, nt, cw, ch));
                },
                child: Container(color: Colors.transparent),
              ),
            ),
            _buildHandle(
              rect.left,
              rect.top,
              (d) => _updateEdge(dLeft: d.dx / w, dTop: d.dy / h),
            ),
            _buildHandle(
              rect.right,
              rect.top,
              (d) => _updateEdge(dRight: d.dx / w, dTop: d.dy / h),
            ),
            _buildHandle(
              rect.left,
              rect.bottom,
              (d) => _updateEdge(dLeft: d.dx / w, dBottom: d.dy / h),
            ),
            _buildHandle(
              rect.right,
              rect.bottom,
              (d) => _updateEdge(dRight: d.dx / w, dBottom: d.dy / h),
            ),
            _buildHandle(
              rect.center.dx,
              rect.top,
              (d) => _updateEdge(dTop: d.dy / h),
            ),
            _buildHandle(
              rect.center.dx,
              rect.bottom,
              (d) => _updateEdge(dBottom: d.dy / h),
            ),
            _buildHandle(
              rect.left,
              rect.center.dy,
              (d) => _updateEdge(dLeft: d.dx / w),
            ),
            _buildHandle(
              rect.right,
              rect.center.dy,
              (d) => _updateEdge(dRight: d.dx / w),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHandle(double x, double y, ValueChanged<Offset> onDrag) {
    return Positioned(
      left: x - _handleTouchSize / 2,
      top: y - _handleTouchSize / 2,
      width: _handleTouchSize,
      height: _handleTouchSize,
      child: GestureDetector(
        // opaque: المنطقة كلها تمسك المقبض، لا النقطة البصرية وحدها،
        // ولا يتسرّب السحب لتحريك إطار القص تحتها.
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) => onDrag(details.delta),
        child: Center(
          child: Container(
            width: 15,
            height: 15,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: ThalabPalette.accent(context),
                width: 2.5,
              ),
              boxShadow: const [
                BoxShadow(color: Colors.black54, blurRadius: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CropMaskPainter extends CustomPainter {
  final Rect cropRect;
  _CropMaskPainter({required this.cropRect});

  @override
  void paint(Canvas canvas, Size size) {
    final dimPaint = Paint()..color = Colors.black.withValues(alpha: 0.58);
    final outer = Path()..addRect(Offset.zero & size);
    final inner = Path()..addRect(cropRect);
    final mask = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(mask, dimPaint);

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRect(cropRect, borderPaint);

    final gridPaint = Paint()
      ..color = Colors.white38
      ..strokeWidth = 0.8;
    final thirdW = cropRect.width / 3;
    final thirdH = cropRect.height / 3;
    for (int i = 1; i <= 2; i++) {
      canvas.drawLine(
        Offset(cropRect.left + thirdW * i, cropRect.top),
        Offset(cropRect.left + thirdW * i, cropRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropRect.left, cropRect.top + thirdH * i),
        Offset(cropRect.right, cropRect.top + thirdH * i),
        gridPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CropMaskPainter oldDelegate) =>
      oldDelegate.cropRect != cropRect;
}
