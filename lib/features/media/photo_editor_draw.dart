part of 'photo_editor_screen.dart';

/// الرسم والتحرير المباشر على الصورة: فرشاة/نص حي/تمويه/ممحاة.
/// لا «إخفاء»: الخصوصية بالتمويه، والممحاة تمسح التعليقات فقط.
extension _PhotoEditorDraw on _ProPhotoEditorScreenState {
  void _setToolColor(int idx) {
    if (_tool == _DrawTool.text) {
      _refresh(() => _textColorIdx = idx);
      _updateSelectedText(
        (a) => a.copyWith(colorValue: annotationPalette[idx]),
      );
      return;
    }
    _refresh(() {
      if (_tool == _DrawTool.brush) _brushColorIdx = idx;
    });
  }

  /// من نقطة عرض داخل المعاينة المقصوصة إلى إحداثيات الإطار
  /// المُطبَّعة، مع عكس التدوير الدقيق حتى تلتصق اللمسة بالمحتوى.
  Offset _toFrameNorm(Offset local, Size disp) {
    final cropPoint = Offset(
      _state.crop.left + local.dx / disp.width * _state.crop.width,
      _state.crop.top + local.dy / disp.height * _state.crop.height,
    );
    if (_state.angleDeg == 0) return clampNormPoint(cropPoint);
    final f = _state.frameSize(_imgSize);
    final px = Offset(cropPoint.dx * f.width, cropPoint.dy * f.height);
    final center = Offset(f.width / 2, f.height / 2);
    final cover = fineAngleCoverScale(f, _state.angleDeg);
    final d = (px - center) / cover;
    final th = -_state.angleDeg * math.pi / 180;
    final rotated = Offset(
      d.dx * math.cos(th) - d.dy * math.sin(th),
      d.dx * math.sin(th) + d.dy * math.cos(th),
    );
    final back = center + rotated;
    return clampNormPoint(Offset(back.dx / f.width, back.dy / f.height));
  }

  int? _hitText(Offset p) {
    final f = _state.frameSize(_imgSize);
    return hitRotatedTextAnnotation(
      _state.annotations,
      p,
      f,
      fontFamily: Theme.of(context).textTheme.bodyLarge?.fontFamily,
    );
  }

  bool _nearTextHandle(Offset p, Size disp) {
    final a = _selectedTextAnnotation;
    if (a == null) return false;
    final f = _state.frameSize(_imgSize);
    final handle = textHandleNorm(
      a,
      f,
      fontFamily: Theme.of(context).textTheme.bodyLarge?.fontFamily,
    );
    // مسافة ببكسل العرض لا بالمُطبَّع حتى يبقى الهدف 44 تقريبًا.
    final dx =
        (p.dx - handle.dx) *
        f.width /
        _state.crop.width *
        (disp.width / f.width);
    final dy =
        (p.dy - handle.dy) *
        f.height /
        _state.crop.height *
        (disp.height / f.height);
    return math.sqrt(dx * dx + dy * dy) <= 30;
  }

  Widget _drawOverlay(Size disp) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.editorDrawCanvas,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          if (_tool != _DrawTool.text) return;
          final p = _toFrameNorm(d.localPosition, disp);
          final hit = _hitText(p);
          Haptics.selectionClick();
          if (hit != null) {
            _beginTextEditing(index: hit);
          } else {
            _beginTextEditing(at: p);
          }
        },
        onDoubleTapDown: (d) {
          if (_tool != _DrawTool.text) return;
          final p = _toFrameNorm(d.localPosition, disp);
          final hit = _hitText(p);
          if (hit != null) _beginTextEditing(index: hit);
        },
        onPanStart: (d) {
          final p = _toFrameNorm(d.localPosition, disp);
          switch (_tool) {
            case _DrawTool.brush:
              _refresh(() {
                _dragStart = p;
                _draftPoints = StrokePointsBuilder(p);
                _draftRevision++;
                _draft = PhotoAnnotation.stroke(
                  points: _draftPoints!.points,
                  colorValue: annotationPalette[_brushColorIdx],
                  width: _brushWidth,
                );
              });
            case _DrawTool.eraser:
              _refresh(() {
                _dragStart = p;
                _draftPoints = StrokePointsBuilder(p);
                _draftRevision++;
                _draft = PhotoAnnotation.eraser(
                  points: _draftPoints!.points,
                  width: _eraserWidth,
                );
              });
            case _DrawTool.blur:
              _refresh(() {
                _dragStart = p;
                _draft = PhotoAnnotation.blur(
                  rect: Rect.fromPoints(p, p),
                  strength: _blurStrength,
                );
              });
            case _DrawTool.text:
              if (_nearTextHandle(p, disp) && _selectedTextAnnotation != null) {
                final a = _selectedTextAnnotation!;
                final f = _state.frameSize(_imgSize);
                final centerPx = Offset(
                  a.center.dx * f.width,
                  a.center.dy * f.height,
                );
                final pPx = Offset(p.dx * f.width, p.dy * f.height);
                _refresh(() {
                  _scalingText = true;
                  _draggingText = false;
                  _textScaleStartFont = a.fontSize;
                  _textScaleStartRotation = a.rotationDeg;
                  _textScaleStartDistance = math.max(
                    1.0,
                    (pPx - centerPx).distance,
                  );
                  _textScaleStartAngle = math.atan2(
                    pPx.dy - centerPx.dy,
                    pPx.dx - centerPx.dx,
                  );
                });
                return;
              }
              final hit = _hitText(p);
              _refresh(() {
                if (hit != null) {
                  _selectedText = hit;
                  _textEditing = true;
                  _syncTextControls(hit);
                  // إزاحة إمساك: النص لا يقفز تحت الإصبع.
                  _textGrabOffset = _state.annotations[hit].center - p;
                }
                _draggingText = hit != null;
                _scalingText = false;
              });
          }
        },
        onPanUpdate: (d) {
          final p = _toFrameNorm(d.localPosition, disp);
          switch (_tool) {
            case _DrawTool.brush:
            case _DrawTool.eraser:
              final builder = _draftPoints;
              if (_draft == null || builder == null) return;
              // إضافة في مكانها بمسافة دنيا: لا نسخ للقائمة كل حركة،
              // ولا إعادة بناء أصلًا إن سقطت النقطة لقربها.
              if (builder.add(p)) {
                _refresh(() => _draftRevision++);
              }
            case _DrawTool.blur:
              final start = _dragStart;
              if (start == null) return;
              _refresh(
                () => _draft = PhotoAnnotation.blur(
                  rect:
                      normalizedBlurRect(start, p) ?? Rect.fromPoints(start, p),
                  strength: _blurStrength,
                ),
              );
            case _DrawTool.text:
              final sel = _selectedText;
              final current = _selectedTextAnnotation;
              if (sel == null || current == null) return;
              if (_scalingText) {
                final f = _state.frameSize(_imgSize);
                final centerPx = Offset(
                  current.center.dx * f.width,
                  current.center.dy * f.height,
                );
                final pPx = Offset(p.dx * f.width, p.dy * f.height);
                final distance = math.max(1.0, (pPx - centerPx).distance);
                final angle = math.atan2(
                  pPx.dy - centerPx.dy,
                  pPx.dx - centerPx.dx,
                );
                final font =
                    (_textScaleStartFont * distance / _textScaleStartDistance)
                        .clamp(annotationMinFont, annotationMaxFont)
                        .toDouble();
                final rotation = normalizeTextRotation(
                  _textScaleStartRotation +
                      (angle - _textScaleStartAngle) * 180 / math.pi,
                );
                _textFont = font;
                _updateSelectedText(
                  (a) => a.copyWith(fontSize: font, rotationDeg: rotation),
                );
              } else if (_draggingText) {
                _textEditDirty = true;
                _live(
                  _state.replaceAnnotation(
                    sel,
                    current.copyWith(
                      center: clampNormPoint(p + _textGrabOffset),
                    ),
                  ),
                );
              }
          }
        },
        onPanEnd: (_) => _finishDrawGesture(),
        onPanCancel: _finishDrawGesture,
        child: const SizedBox.expand(),
      ),
    );
  }

  void _finishDrawGesture() {
    switch (_tool) {
      case _DrawTool.brush:
      case _DrawTool.eraser:
        final draft = _draft;
        if (draft != null) {
          _commit(
            _state.withAnnotation(
              draft.copyWith(
                points: simplifyStrokePoints(
                  _draftPoints?.finish() ?? draft.points,
                ),
              ),
            ),
          );
        }
      case _DrawTool.blur:
        final draft = _draft;
        if (draft != null && draft.isValid) {
          _commit(_state.withAnnotation(draft));
        }
      case _DrawTool.text:
        if ((_draggingText || _scalingText) && _textEditDirty) {
          // السحب/المقبض خطوة واحدة عند الإفلات، وبقية جلسة النص
          // (كتابة/ألوان) تُثبَّت معها لأنها نفس التعديل الظاهر.
          _commit();
          _textEditDirty = false;
        }
    }
    _refresh(() {
      _draft = null;
      _draftPoints = null;
      _dragStart = null;
      _draggingText = false;
      _scalingText = false;
    });
  }
}
