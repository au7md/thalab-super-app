part of 'photo_editor_screen.dart';

/// رسّامو المحرر (التحرير، مصغّرات الفلاتر، إطار القص، القناع) — اتقصّوا زي ما هم.
class _EditPainter extends CustomPainter {
  final ui.Image img;
  final PhotoEditState state;
  final bool showFull;
  final PhotoAnnotation? draft;

  /// يزداد مع كل نقطة تُحفظ في مسودة السحب؛ قائمة نقاطها نامية في
  /// مكانها فلا تتغير هوية المسودة ولا مساواتها بين إطارين.
  final int draftRevision;
  final String? fontFamily;
  final int? selectedText;
  final Color selectionColor;
  _EditPainter(
    this.img,
    this.state,
    this.showFull, {
    this.draft,
    this.draftRevision = 0,
    this.fontFamily,
    this.selectedText,
    this.selectionColor = ThalabPalette.orange,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final f = state.frameSize(
      Size(img.width.toDouble(), img.height.toDouble()),
    );
    final crop = showFull
        ? Offset.zero & f
        : Rect.fromLTRB(
            state.crop.left * f.width,
            state.crop.top * f.height,
            state.crop.right * f.width,
            state.crop.bottom * f.height,
          );
    final scale = size.width / crop.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    canvas.translate(-crop.left, -crop.top);
    _paintEdit(canvas, img, state, FilterQuality.medium);
    _paintAnnotations(
      canvas,
      img,
      state,
      [...state.annotations, if (draft != null) draft!],
      FilterQuality.medium,
      fontFamily: fontFamily,
      selectedIndex: selectedText,
      selectionColor: selectionColor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EditPainter o) =>
      o.img != img ||
      o.state != state ||
      o.showFull != showFull ||
      o.draft != draft ||
      o.draftRevision != draftRevision ||
      o.fontFamily != fontFamily ||
      o.selectedText != selectedText ||
      o.selectionColor != selectionColor;
}

class _FilterThumbPainter extends CustomPainter {
  final ui.Image img;
  final PhotoEditState state;
  _FilterThumbPainter(this.img, this.state);

  @override
  void paint(Canvas canvas, Size size) {
    // المصغّرة من التأطير الحالي نفسه (قص/تدوير/قلب/زاوية وضبط)
    // مع الفلتر المرشح، فتطابق النتيجة لا صورة مربعة من المنتصف.
    final f = state.frameSize(
      Size(img.width.toDouble(), img.height.toDouble()),
    );
    final crop = Rect.fromLTRB(
      state.crop.left * f.width,
      state.crop.top * f.height,
      state.crop.right * f.width,
      state.crop.bottom * f.height,
    );
    final scale = math.max(size.width / crop.width, size.height / crop.height);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-crop.center.dx, -crop.center.dy);
    _paintEdit(canvas, img, state, FilterQuality.low);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FilterThumbPainter o) =>
      o.img != img || o.state != state;
}

class _CropOverlay extends StatelessWidget {
  final Size size;
  final Rect norm;
  final double? ratio;
  final ValueChanged<Rect> onChanged;
  final VoidCallback onChangeEnd;

  const _CropOverlay({
    required this.size,
    required this.norm,
    required this.ratio,
    required this.onChanged,
    required this.onChangeEnd,
  });

  Rect get _px => Rect.fromLTRB(
    norm.left * size.width,
    norm.top * size.height,
    norm.right * size.width,
    norm.bottom * size.height,
  );

  Rect _toNorm(Rect r) => Rect.fromLTRB(
    r.left / size.width,
    r.top / size.height,
    r.right / size.width,
    r.bottom / size.height,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rect = _px;
    Widget handle(int hx, int hy) {
      final x = hx == -1 ? rect.left : (hx == 1 ? rect.right : rect.center.dx);
      final y = hy == -1 ? rect.top : (hy == 1 ? rect.bottom : rect.center.dy);
      return Positioned(
        left: x - 22,
        top: y - 22,
        width: 44,
        height: 44,
        child: Semantics(
          label: l10n.editorCropHandle,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanUpdate: (d) => onChanged(
              _toNorm(resizeCropRect(rect, hx, hy, d.delta, size, ratio)),
            ),
            onPanEnd: (_) => onChangeEnd(),
            onPanCancel: onChangeEnd,
            child: Center(
              child: Container(
                width: 16,
                height: 16,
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
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IgnorePointer(
          child: CustomPaint(size: size, painter: _CropMaskPainter(rect)),
        ),
        Positioned.fromRect(
          rect: rect,
          child: Semantics(
            label: l10n.editorCropMove,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) =>
                  onChanged(_toNorm(moveCropRect(rect, d.delta, size))),
              onPanEnd: (_) => onChangeEnd(),
              onPanCancel: onChangeEnd,
              child: const SizedBox.expand(),
            ),
          ),
        ),
        handle(-1, -1),
        handle(1, -1),
        handle(-1, 1),
        handle(1, 1),
        handle(0, -1),
        handle(0, 1),
        handle(-1, 0),
        handle(1, 0),
      ],
    );
  }
}

class _CropMaskPainter extends CustomPainter {
  final Rect crop;
  _CropMaskPainter(this.crop);

  @override
  void paint(Canvas canvas, Size size) {
    final mask = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRect(crop),
    );
    canvas.drawPath(
      mask,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
    canvas.drawRect(
      crop,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    final grid = Paint()
      ..color = Colors.white38
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final x = crop.left + crop.width / 3 * i;
      final y = crop.top + crop.height / 3 * i;
      canvas.drawLine(Offset(x, crop.top), Offset(x, crop.bottom), grid);
      canvas.drawLine(Offset(crop.left, y), Offset(crop.right, y), grid);
    }
  }

  @override
  bool shouldRepaint(covariant _CropMaskPainter o) => o.crop != crop;
}
