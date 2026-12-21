part of 'photo_editor_screen.dart';

/// تحرير النص الحي داخل لوحة المحرر — لا حوار منفصل ولا حقل فاتح
/// بنص أبيض. كل حرف وخيار ينعكس على الصورة فورًا بنفس الرسّام الذي
/// يحفظ، و«تم» يثبّت الجلسة كلها خطوة سجل واحدة.
extension _PhotoEditorText on _ProPhotoEditorScreenState {
  PhotoAnnotation? get _selectedTextAnnotation {
    final sel = _selectedText;
    if (sel == null || sel < 0 || sel >= _state.annotations.length) {
      return null;
    }
    final a = _state.annotations[sel];
    return a.kind == PhotoAnnotationKind.text ? a : null;
  }

  void _syncTextControls(int index) {
    final a = _state.annotations[index];
    _textController.value = TextEditingValue(
      text: a.text,
      selection: TextSelection.collapsed(offset: a.text.length),
    );
    _textFont = a.fontSize;
    final ci = annotationPalette.indexOf(a.colorValue);
    if (ci >= 0) _textColorIdx = ci;
  }

  void _beginTextEditing({int? index, Offset? at, bool focus = true}) {
    _refresh(() {
      _tool = _DrawTool.text;
      _textEditing = true;
      _draft = null;
      if (index != null &&
          index >= 0 &&
          index < _state.annotations.length &&
          _state.annotations[index].kind == PhotoAnnotationKind.text) {
        _selectedText = index;
        _pendingTextCenter = null;
        _syncTextControls(index);
      } else if (_selectedTextAnnotation == null) {
        _selectedText = null;
        _pendingTextCenter =
            at ??
            Offset(
              _state.crop.left + _state.crop.width / 2,
              _state.crop.top + _state.crop.height / 2,
            );
        _textController.clear();
      } else if (at == null && _selectedText != null) {
        _syncTextControls(_selectedText!);
      } else if (at != null) {
        // نقر مكان فارغ أثناء تحرير نص قائم: نص جديد هناك، بعد
        // تثبيت الحالي حتى لا تضيع جلسته من السجل.
        if (_textEditDirty) _commit();
        _selectedText = null;
        _pendingTextCenter = at;
        _textController.clear();
      }
    });
    if (focus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _textEditing) _textFocus.requestFocus();
      });
    }
  }

  void _onTextChanged(String value) {
    final text = value.trim();
    final sel = _selectedText;
    _refresh(() {
      _textEditDirty = true;
      if (text.isEmpty) {
        if (sel != null && _selectedTextAnnotation != null) {
          _state = _state.removeAnnotation(sel);
          _selectedText = null;
          _pendingTextCenter ??= Offset(
            _state.crop.left + _state.crop.width / 2,
            _state.crop.top + _state.crop.height / 2,
          );
        }
        return;
      }
      if (sel != null && _selectedTextAnnotation != null) {
        _state = _state.replaceAnnotation(
          sel,
          _selectedTextAnnotation!.copyWith(text: text),
        );
      } else {
        final center =
            _pendingTextCenter ??
            Offset(
              _state.crop.left + _state.crop.width / 2,
              _state.crop.top + _state.crop.height / 2,
            );
        _state = _state.withAnnotation(
          PhotoAnnotation.text(
            text: text,
            center: clampNormPoint(center),
            colorValue: annotationPalette[_textColorIdx],
            fontSize: _textFont,
          ),
        );
        _selectedText = _state.annotations.length - 1;
        _pendingTextCenter = null;
      }
    });
  }

  void _updateSelectedText(PhotoAnnotation Function(PhotoAnnotation) update) {
    final sel = _selectedText;
    final current = _selectedTextAnnotation;
    if (sel == null || current == null) return;
    _refresh(() {
      _textEditDirty = true;
      _state = _state.replaceAnnotation(sel, update(current));
    });
  }

  void _finishTextEditing({bool exitTool = true}) {
    if (_textEditDirty) _commit();
    _textFocus.unfocus();
    _refresh(() {
      _textEditing = false;
      _textEditDirty = false;
      _pendingTextCenter = null;
      if (exitTool) {
        _tool = _DrawTool.brush;
        _selectedText = null;
      }
    });
  }

  void _deleteSelectedText() {
    final sel = _selectedText;
    if (sel == null || _selectedTextAnnotation == null) return;
    _commit(_state.removeAnnotation(sel));
    _textFocus.unfocus();
    _refresh(() {
      _selectedText = null;
      _textEditing = false;
      _textEditDirty = false;
      _pendingTextCenter = null;
      _tool = _DrawTool.brush;
      _textController.clear();
    });
  }
}
