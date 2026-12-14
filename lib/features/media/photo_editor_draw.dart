part of 'photo_editor_screen.dart';

/// الرسم والتحرير المباشر على الصورة — اتقصّوا زي ما هم.
extension _PhotoEditorDraw on _ProPhotoEditorScreenState {
  void _setToolColor(int idx) {
    _refresh(() {
      switch (_tool) {
        case _DrawTool.brush:
          _brushColorIdx = idx;
        case _DrawTool.cover:
          _coverColorIdx = idx;
        case _DrawTool.text:
          _textColorIdx = idx;
          final sel = _selectedText;
          if (sel != null && sel < _state.annotations.length) {
            _commit(
              _state.replaceAnnotation(
                sel,
                _state.annotations[sel].copyWith(
                  colorValue: annotationPalette[idx],
                ),
              ),
            );
          }
        case _DrawTool.blur:
          break;
      }
    });
  }

  Offset _toFrameNorm(Offset local, Size disp) => clampNormPoint(
        Offset(
          _state.crop.left + local.dx / disp.width * _state.crop.width,
          _state.crop.top + local.dy / disp.height * _state.crop.height,
        ),
      );

  Widget _drawOverlay(Size disp) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.editorDrawCanvas,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          if (_tool != _DrawTool.text) return;
          final p = _toFrameNorm(d.localPosition, disp);
          final tol = math.max(
            44 / disp.width * _state.crop.width,
            44 / disp.height * _state.crop.height,
          );
          final hit = hitTextAnnotation(_state.annotations, p, tol);
          if (hit != null) {
            Haptics.selectionClick();
            _refresh(() {
              _selectedText = hit;
              _textFont = _state.annotations[hit].fontSize;
              final ci = annotationPalette.indexOf(
                _state.annotations[hit].colorValue,
              );
              if (ci >= 0) _textColorIdx = ci;
            });
          } else {
            _editTextDialog(at: p);
          }
        },
        onPanStart: (d) {
          final p = _toFrameNorm(d.localPosition, disp);
          switch (_tool) {
            case _DrawTool.brush:
            case _DrawTool.cover:
              _refresh(() {
                _dragStart = p;
                _draft = PhotoAnnotation.stroke(
                  points: [p],
                  colorValue: annotationPalette[_toolColorIdx],
                  width: _tool == _DrawTool.cover ? _coverWidth : _brushWidth,
                  cover: _tool == _DrawTool.cover,
                );
              });
            case _DrawTool.blur:
              _refresh(() {
                _dragStart = p;
                _draft = PhotoAnnotation.blur(rect: Rect.fromPoints(p, p));
              });
            case _DrawTool.text:
              final tol = math.max(
                44 / disp.width * _state.crop.width,
                44 / disp.height * _state.crop.height,
              );
              final hit = hitTextAnnotation(_state.annotations, p, tol);
              _refresh(() {
                _selectedText = hit;
                _draggingText = hit != null;
              });
          }
        },
        onPanUpdate: (d) {
          final p = _toFrameNorm(d.localPosition, disp);
          switch (_tool) {
            case _DrawTool.brush:
            case _DrawTool.cover:
              final draft = _draft;
              if (draft == null) return;
              _refresh(
                () => _draft = draft.copyWith(points: [...draft.points, p]),
              );
            case _DrawTool.blur:
              final start = _dragStart;
              if (start == null) return;
              _refresh(
                () => _draft = PhotoAnnotation.blur(
                  rect: Rect.fromLTRB(
                    math.min(start.dx, p.dx),
                    math.min(start.dy, p.dy),
                    math.max(start.dx, p.dx),
                    math.max(start.dy, p.dy),
                  ),
                ),
              );
            case _DrawTool.text:
              final sel = _selectedText;
              if (!_draggingText || sel == null) return;
              _live(
                _state.replaceAnnotation(
                  sel,
                  _state.annotations[sel].copyWith(center: p),
                ),
              );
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
      case _DrawTool.cover:
        final draft = _draft;
        if (draft != null) {
          _commit(
            _state.withAnnotation(
              draft.copyWith(points: simplifyStrokePoints(draft.points)),
            ),
          );
        }
      case _DrawTool.blur:
        final draft = _draft;
        if (draft != null && draft.isValid) {
          _commit(_state.withAnnotation(draft));
        }
      case _DrawTool.text:
        if (_draggingText) _commit();
    }
    _refresh(() {
      _draft = null;
      _dragStart = null;
      _draggingText = false;
    });
  }

  Future<void> _editTextDialog({int? index, Offset? at}) async {
    final existing = index == null ? null : _state.annotations[index];
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _TextAnnotationDialog(
        initial: existing?.text ?? '',
        isNew: index == null,
      ),
    );
    if (!mounted || result == null || result.trim().isEmpty) return;
    final text = result.trim();
    if (index != null && existing != null) {
      _commit(_state.replaceAnnotation(index, existing.copyWith(text: text)));
      _refresh(() => _selectedText = index);
    } else {
      final center = at ??
          Offset(
            _state.crop.left + _state.crop.width / 2,
            _state.crop.top + _state.crop.height / 2,
          );
      final newIndex = _state.annotations.length;
      _commit(
        _state.withAnnotation(
          PhotoAnnotation.text(
            text: text,
            center: clampNormPoint(center),
            colorValue: annotationPalette[_textColorIdx],
            fontSize: _textFont,
          ),
        ),
      );
      _refresh(() => _selectedText = newIndex);
    }
  }
}
