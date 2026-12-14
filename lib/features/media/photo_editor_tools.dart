part of 'photo_editor_screen.dart';

/// أدوات الرسم والقص والضبط والفلاتر — اتقصّوا زي ما هم.
extension _PhotoEditorTools on _ProPhotoEditorScreenState {
  Widget _drawTools() {
    final l10n = AppLocalizations.of(context);
    final colorNames = [
      l10n.editorColorWhite,
      l10n.editorColorBlack,
      l10n.editorColorOrange,
      l10n.editorColorRed,
      l10n.editorColorYellow,
      l10n.editorColorGreen,
      l10n.editorColorBlue,
      l10n.editorColorPurple,
    ];
    final hint = switch (_tool) {
      _DrawTool.brush => l10n.editorDrawHint,
      _DrawTool.cover => l10n.editorCoverHint,
      _DrawTool.text => l10n.editorTextToolHint,
      _DrawTool.blur => l10n.editorBlurHint,
    };
    final sel = _selectedText;
    final hasSelectedText = sel != null &&
        sel < _state.annotations.length &&
        _state.annotations[sel].kind == PhotoAnnotationKind.text;

    Widget toolBtn(_DrawTool tool, IconData icon, String label) {
      final active = _tool == tool;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Haptics.selectionClick();
              _refresh(() {
                _tool = tool;
                _draft = null;
                if (tool != _DrawTool.text) _selectedText = null;
              });
            },
            child: AnimatedContainer(
              duration: ThalabMotion.effective(context, ThalabMotion.press),
              curve: ThalabMotion.micro,
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: active ? ThalabTheme.foxOrange : Colors.white10,
                borderRadius: BorderRadius.circular(14),
              ),
              child: ExcludeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 19, color: Colors.white),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            toolBtn(_DrawTool.brush, Icons.brush_rounded, l10n.editorToolBrush),
            const SizedBox(width: 8),
            toolBtn(
              _DrawTool.cover,
              Icons.visibility_off_rounded,
              l10n.editorToolCover,
            ),
            const SizedBox(width: 8),
            toolBtn(
              _DrawTool.text,
              Icons.text_fields_rounded,
              l10n.editorToolText,
            ),
            const SizedBox(width: 8),
            toolBtn(_DrawTool.blur, Icons.blur_on_rounded, l10n.editorToolBlur),
          ],
        ),
        if (_tool != _DrawTool.blur) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < annotationPalette.length; i++)
                Semantics(
                  button: true,
                  selected: _toolColorIdx == i,
                  label: l10n.editorColorLabel(colorNames[i]),
                  child: GestureDetector(
                    onTap: () {
                      Haptics.selectionClick();
                      _setToolColor(i);
                    },
                    child: AnimatedContainer(
                      duration: ThalabMotion.effective(
                        context,
                        ThalabMotion.press,
                      ),
                      curve: ThalabMotion.micro,
                      width: _toolColorIdx == i ? 34 : 28,
                      height: _toolColorIdx == i ? 34 : 28,
                      decoration: BoxDecoration(
                        color: Color(annotationPalette[i]),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _toolColorIdx == i
                              ? ThalabTheme.foxOrange
                              : Colors.white24,
                          width: _toolColorIdx == i ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          _annotationSizeSlider(l10n),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                hint,
                style: const TextStyle(color: Colors.white38, fontSize: 10.5),
              ),
            ),
            if (_tool == _DrawTool.text)
              TextButton.icon(
                onPressed: () => _editTextDialog(),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(l10n.editorAddText),
              ),
            if (_tool == _DrawTool.text && hasSelectedText) ...[
              IconButton(
                tooltip: l10n.editorEditText,
                icon: const Icon(Icons.edit_rounded, color: Colors.white70),
                onPressed: () => _editTextDialog(index: sel),
              ),
              IconButton(
                tooltip: l10n.editorDeleteText,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                ),
                onPressed: () {
                  _commit(_state.removeAnnotation(sel));
                  _refresh(() => _selectedText = null);
                },
              ),
            ],
            if (_state.annotations.isNotEmpty)
              IconButton(
                tooltip: l10n.editorClearAnnotations,
                icon: const Icon(
                  Icons.layers_clear_rounded,
                  color: Colors.white70,
                ),
                onPressed: () {
                  _commit(_state.withoutAnnotations());
                  _refresh(() => _selectedText = null);
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _annotationSizeSlider(AppLocalizations l10n) {
    final isText = _tool == _DrawTool.text;
    final value = switch (_tool) {
      _DrawTool.brush => _brushWidth,
      _DrawTool.cover => _coverWidth,
      _DrawTool.text => _textFont,
      _DrawTool.blur => _brushWidth,
    };
    final label = isText ? l10n.editorTextSize : l10n.editorBrushSize;
    final pct = (value * 100).toStringAsFixed(1);
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        Expanded(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Semantics(
              label: label,
              child: Slider(
                value: value,
                min: isText ? annotationMinFont : annotationMinWidth,
                max: isText ? annotationMaxFont : annotationMaxWidth,
                activeColor: ThalabTheme.foxOrange,
                inactiveColor: Colors.white24,
                semanticFormatterCallback: (_) => '$pct%',
                onChanged: (v) {
                  _refresh(() {
                    switch (_tool) {
                      case _DrawTool.brush:
                        _brushWidth = v;
                      case _DrawTool.cover:
                        _coverWidth = v;
                      case _DrawTool.text:
                        _textFont = v;
                        final sel = _selectedText;
                        if (sel != null && sel < _state.annotations.length) {
                          _state = _state.replaceAnnotation(
                            sel,
                            _state.annotations[sel].copyWith(fontSize: v),
                          );
                        }
                      case _DrawTool.blur:
                        break;
                    }
                  });
                },
                onChangeEnd: (_) {
                  if (isText && _selectedText != null) _commit();
                },
              ),
            ),
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            '\u200E$pct%',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ThalabTheme.foxOrange,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _tabBtn(int i, IconData icon, String label) {
    final sel = _tab == i;
    final c = sel ? Colors.white : Colors.white60;
    return Semantics(
      button: true,
      selected: sel,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Haptics.selectionClick();
          _refresh(() {
            _tab = i;
            _draft = null;
            _dragStart = null;
          });
        },
        child: AnimatedContainer(
          duration: ThalabMotion.effective(context, ThalabMotion.navItem),
          curve: ThalabMotion.micro,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            gradient: sel
                ? LinearGradient(
                    colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
          ),
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: c, size: 22),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: c,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cropTools() {
    final l10n = AppLocalizations.of(context);
    final aspectLabels = [
      l10n.editorAspectFree,
      l10n.editorAspectOriginal,
      '1:1',
      '4:3',
      '3:4',
      '16:9',
      '9:16',
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: l10n.editorRotateLeft,
              icon: const Icon(Icons.rotate_left_rounded, color: Colors.white),
              onPressed: () {
                Haptics.selectionClick();
                _commit(_state.rotated(-1, _imgSize));
              },
            ),
            IconButton(
              tooltip: l10n.editorFlip,
              icon: Icon(
                Icons.flip_rounded,
                color: _state.flip ? ThalabTheme.foxOrange : Colors.white,
              ),
              onPressed: () => _commit(_state.flipped()),
            ),
            Semantics(
              button: true,
              label: l10n.editorAngleReset,
              child: GestureDetector(
                onTap: () => _commit(_state.copyWith(angleDeg: 0)),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '\u200E${_state.angleDeg.round()}°',
                    style: TextStyle(
                      color: ThalabTheme.foxOrange,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.editorRotateRight,
              icon: const Icon(Icons.rotate_right_rounded, color: Colors.white),
              onPressed: () {
                Haptics.selectionClick();
                _commit(_state.rotated(1, _imgSize));
              },
            ),
          ],
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Semantics(
            label: l10n.editorAngleLabel,
            child: Slider(
              value: _state.angleDeg,
              min: -45,
              max: 45,
              activeColor: ThalabTheme.foxOrange,
              inactiveColor: Colors.white24,
              semanticFormatterCallback: (v) => '${v.round()}°',
              onChanged: (v) =>
                  _live(_state.copyWith(angleDeg: v.abs() < 1.0 ? 0 : v)),
              onChangeEnd: (_) => _commit(),
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: aspectLabels.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final active = _state.aspectIdx == i;
              return ChoiceChip(
                label: Text(
                  aspectLabels[i],
                  style: TextStyle(
                    color: active ? Colors.white : Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                selected: active,
                selectedColor: ThalabTheme.foxOrange,
                backgroundColor: const Color(0xFF282828),
                showCheckmark: false,
                onSelected: (_) => _commit(_state.withAspect(i, _imgSize)),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _adjustTools() {
    final l10n = AppLocalizations.of(context);
    Widget row(
      String label,
      double v,
      double min,
      double max,
      double neutral,
      double snapEps,
      ValueChanged<double> onLive,
    ) {
      final pct = (((v - neutral) / (max - min)) * 200).round();
      return Row(
        children: [
          SizedBox(
            width: 62,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Semantics(
                label: label,
                child: Slider(
                  value: v,
                  min: min,
                  max: max,
                  activeColor: ThalabTheme.foxOrange,
                  inactiveColor: Colors.white24,
                  semanticFormatterCallback: (_) => '${pct > 0 ? '+' : ''}$pct',
                  onChanged: (nv) => onLive(snapNeutral(nv, neutral, snapEps)),
                  onChangeEnd: (_) => _commit(),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: l10n.editorResetValue(label),
            child: GestureDetector(
              onTap: () {
                onLive(neutral);
                _commit();
              },
              child: SizedBox(
                width: 38,
                child: Text(
                  '\u200E${pct > 0 ? '+' : ''}$pct',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: pct == 0 ? Colors.white38 : ThalabTheme.foxOrange,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row(
          l10n.editorBrightness,
          _state.brightness,
          -0.4,
          0.4,
          0,
          0.02,
          (v) => _live(_state.copyWith(brightness: v)),
        ),
        row(
          l10n.editorContrast,
          _state.contrast,
          0.6,
          1.5,
          1,
          0.02,
          (v) => _live(_state.copyWith(contrast: v)),
        ),
        row(
          l10n.editorSaturation,
          _state.saturation,
          0,
          1.8,
          1,
          0.04,
          (v) => _live(_state.copyWith(saturation: v)),
        ),
        row(
          l10n.editorWarmth,
          _state.warmth,
          -1,
          1,
          0,
          0.05,
          (v) => _live(_state.copyWith(warmth: v)),
        ),
      ],
    );
  }

  Widget _filterTools(ui.Image img) {
    final l10n = AppLocalizations.of(context);
    final names = [
      l10n.editorFilterOriginal,
      l10n.editorFilterWarm,
      l10n.editorFilterCool,
      l10n.editorFilterCinematic,
      l10n.editorFilterMono,
      l10n.editorFilterVivid,
      l10n.editorFilterVintage,
      l10n.editorFilterFaded,
    ];
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: names.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final active = _state.filterIdx == i;
          return Semantics(
            button: true,
            selected: active,
            label: l10n.editorFilterLabel(names[i]),
            child: GestureDetector(
              onTap: () {
                Haptics.selectionClick();
                _commit(_state.copyWith(filterIdx: i));
              },
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: ThalabMotion.effective(
                        context,
                        ThalabMotion.press,
                      ),
                      curve: ThalabMotion.micro,
                      width: 66,
                      height: 66,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: active
                              ? ThalabTheme.foxOrange
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        // المصغّرة تعرض الفلتر فوق بقية التعديلات الحالية:
                        // ما تراه هو ما ستحصل عليه.
                        child: CustomPaint(
                          painter: _FilterThumbPainter(
                            img,
                            _state.matrixWithFilter(i),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      names[i],
                      style: TextStyle(
                        color: active ? ThalabTheme.foxOrange : Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
