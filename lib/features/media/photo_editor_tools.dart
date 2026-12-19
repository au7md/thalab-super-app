part of 'photo_editor_screen.dart';

/// أدوات الرسم والقص والضبط والفلاتر — اتقصّوا زي ما هم.
extension _PhotoEditorTools on _ProPhotoEditorScreenState {
  Widget _drawTools() {
    final l10n = AppLocalizations.of(context);
    if (_textEditing || _tool == _DrawTool.text) return _textTools();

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
      _DrawTool.text => l10n.editorTextToolHint,
      _DrawTool.blur => l10n.editorBlurHint,
      _DrawTool.eraser => l10n.editorEraserHint,
    };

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
              if (tool == _DrawTool.text) {
                _beginTextEditing();
                return;
              }
              _refresh(() {
                _tool = tool;
                _draft = null;
                _selectedText = null;
              });
            },
            child: AnimatedContainer(
              duration: ThalabMotion.effective(context, ThalabMotion.press),
              curve: ThalabMotion.micro,
              height: 48,
              decoration: BoxDecoration(
                color: active ? GallerySunny.orange : Colors.white10,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: active ? GallerySunny.orange : Colors.white24,
                ),
              ),
              child: ExcludeSemantics(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color: active ? GallerySunny.ink : Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: TextStyle(
                              color: active ? GallerySunny.ink : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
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
              _DrawTool.text,
              Icons.text_fields_rounded,
              l10n.editorToolText,
            ),
            const SizedBox(width: 8),
            toolBtn(_DrawTool.blur, Icons.blur_on_rounded, l10n.editorToolBlur),
            const SizedBox(width: 8),
            toolBtn(
              _DrawTool.eraser,
              Icons.cleaning_services_rounded,
              l10n.editorToolEraser,
            ),
          ],
        ),
        if (_tool == _DrawTool.brush) ...[
          const SizedBox(height: 10),
          _colorRow(
            // 7 ألوان كما في المحاكاة، بأهداف لمس 44.
            indices: const [2, 0, 1, 3, 5, 6, 4],
            selected: _brushColorIdx,
            names: colorNames,
          ),
        ],
        _annotationSizeSlider(l10n),
        Row(
          children: [
            Expanded(
              child: Text(
                hint,
                style: const TextStyle(
                  color: GallerySunny.mutedDark,
                  fontSize: 10.5,
                ),
              ),
            ),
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

  Widget _colorRow({
    required List<int> indices,
    required int selected,
    required List<String> names,
  }) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        for (final i in indices)
          Expanded(
            child: Semantics(
              button: true,
              selected: selected == i,
              label: l10n.editorColorLabel(names[i]),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Haptics.selectionClick();
                  _setToolColor(i);
                },
                child: SizedBox(
                  height: 44,
                  child: Center(
                    child: AnimatedContainer(
                      duration: ThalabMotion.effective(
                        context,
                        ThalabMotion.press,
                      ),
                      curve: ThalabMotion.micro,
                      width: selected == i ? 36 : 32,
                      height: selected == i ? 36 : 32,
                      decoration: BoxDecoration(
                        color: Color(annotationPalette[i]),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected == i
                              ? GallerySunny.orange
                              : Colors.white24,
                          width: selected == i ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _textTools() {
    final l10n = AppLocalizations.of(context);
    final a = _selectedTextAnnotation;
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

    Widget alignBtn(PhotoTextAlign align, String label) {
      final active = (a?.align ?? PhotoTextAlign.center) == align;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _updateSelectedText((t) => t.copyWith(align: align)),
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? GallerySunny.orange : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: active ? GallerySunny.ink : Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget toggleBtn(String label, bool active, VoidCallback onTap) {
      return Expanded(
        child: Semantics(
          button: true,
          toggled: active,
          label: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? GallerySunny.orange : Colors.white10,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: active ? GallerySunny.orange : Colors.white24,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: active ? GallerySunny.ink : Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _textController,
          focusNode: _textFocus,
          maxLength: 200,
          maxLines: 1,
          textInputAction: TextInputAction.done,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            hintText: l10n.editorTextHint,
            hintStyle: const TextStyle(color: GallerySunny.mutedDark),
            counterText: '',
            filled: true,
            fillColor: const Color(0xFF14100D),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white24),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white24),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: GallerySunny.orange),
            ),
          ),
          onChanged: _onTextChanged,
          onSubmitted: (_) => _finishTextEditing(),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 6,
              child: _colorRow(
                indices: const [0, 2, 1, 4, 5, 3],
                selected: _textColorIdx,
                names: colorNames,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF14100D),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    alignBtn(PhotoTextAlign.center, l10n.editorTextAlignCenter),
                    alignBtn(PhotoTextAlign.right, l10n.editorTextAlignRight),
                    alignBtn(PhotoTextAlign.left, l10n.editorTextAlignLeft),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        _textSlider(
          label: l10n.editorTextSize,
          value: a?.fontSize ?? _textFont,
          min: annotationMinFont,
          max: annotationMaxFont,
          display: '${((a?.fontSize ?? _textFont) * 100).toStringAsFixed(1)}%',
          onChanged: (v) {
            _textFont = v;
            _updateSelectedText((t) => t.copyWith(fontSize: v));
          },
        ),
        _textSlider(
          label: l10n.editorTextRotation,
          value: (a?.rotationDeg ?? 0).clamp(-45.0, 45.0).toDouble(),
          min: -45,
          max: 45,
          display: '${(a?.rotationDeg ?? 0).round()}°',
          onChanged: (v) =>
              _updateSelectedText((t) => t.copyWith(rotationDeg: v)),
        ),
        Row(
          children: [
            toggleBtn(
              l10n.editorTextBackground,
              a?.background ?? false,
              () => _updateSelectedText(
                (t) => t.copyWith(background: !t.background),
              ),
            ),
            const SizedBox(width: 8),
            toggleBtn(
              l10n.editorTextBorder,
              a?.border ?? false,
              () => _updateSelectedText((t) => t.copyWith(border: !t.border)),
            ),
            const SizedBox(width: 8),
            toggleBtn(
              l10n.editorTextShadow,
              a?.shadow ?? true,
              () => _updateSelectedText((t) => t.copyWith(shadow: !t.shadow)),
            ),
            const SizedBox(width: 8),
            toggleBtn(l10n.editorDeleteText, false, _deleteSelectedText),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          l10n.editorTextLiveHint,
          style: const TextStyle(color: GallerySunny.mutedDark, fontSize: 10.5),
        ),
      ],
    );
  }

  Widget _textSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String display,
    required ValueChanged<double> onChanged,
  }) {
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
              child: SizedBox(
                height: 40,
                child: Slider(
                  value: value.clamp(min, max).toDouble(),
                  min: min,
                  max: max,
                  activeColor: GallerySunny.orange,
                  inactiveColor: Colors.white24,
                  semanticFormatterCallback: (_) => display,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(
            '\u200E$display',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: GallerySunny.orange,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _annotationSizeSlider(AppLocalizations l10n) {
    final isBlur = _tool == _DrawTool.blur;
    final value = switch (_tool) {
      _DrawTool.brush => _brushWidth,
      _DrawTool.eraser => _eraserWidth,
      _DrawTool.blur => _blurStrength,
      _DrawTool.text => _textFont,
    };
    final label = isBlur ? l10n.editorBlurStrength : l10n.editorBrushSize;
    final display = isBlur
        ? '${(value * 100).round()}%'
        : '${(value * 100).toStringAsFixed(1)}%';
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
                min: isBlur ? 0.25 : annotationMinWidth,
                max: isBlur ? 2.0 : annotationMaxWidth,
                activeColor: GallerySunny.orange,
                inactiveColor: Colors.white24,
                semanticFormatterCallback: (_) => display,
                onChanged: (v) {
                  _refresh(() {
                    switch (_tool) {
                      case _DrawTool.brush:
                        _brushWidth = v;
                      case _DrawTool.eraser:
                        _eraserWidth = v;
                      case _DrawTool.blur:
                        _blurStrength = v;
                      case _DrawTool.text:
                        _textFont = v;
                    }
                  });
                },
              ),
            ),
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(
            '\u200E$display',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: GallerySunny.orange,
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
    final c = sel ? GallerySunny.ink : Colors.white70;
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
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            gradient: sel
                ? LinearGradient(
                    colors: [GallerySunny.orange, GallerySunny.peach],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
          ),
          child: ExcludeSemantics(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: c, size: 18),
                  const SizedBox(width: 4),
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
                color: _state.flip ? GallerySunny.orange : Colors.white,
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
                      color: GallerySunny.orange,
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
              activeColor: GallerySunny.orange,
              inactiveColor: Colors.white24,
              semanticFormatterCallback: (v) => '${v.round()}°',
              onChanged: (v) =>
                  _live(_state.copyWith(angleDeg: v.abs() < 1.0 ? 0 : v)),
              onChangeEnd: (_) => _commit(),
            ),
          ),
        ),
        Row(
          children: [
            for (var i = 0; i < aspectLabels.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: _state.aspectIdx == i,
                  label: aspectLabels[i],
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _commit(_state.withAspect(i, _imgSize)),
                    child: Container(
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _state.aspectIdx == i
                            ? GallerySunny.orange
                            : GallerySunny.nightCard,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _state.aspectIdx == i
                              ? GallerySunny.orange
                              : Colors.white24,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          aspectLabels[i],
                          maxLines: 1,
                          style: TextStyle(
                            color: _state.aspectIdx == i
                                ? GallerySunny.ink
                                : Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: Colors.white38,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.editorSaveNoteShort,
                style: const TextStyle(
                  color: GallerySunny.mutedDark,
                  fontSize: 10.5,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _dirty
                  ? () {
                      _selectedText = null;
                      _draft = null;
                      _commit(PhotoEditState.initial);
                    }
                  : null,
              icon: const Icon(Icons.restore_rounded, size: 16),
              label: Text(l10n.editorReset),
            ),
          ],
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
                child: SizedBox(
                  height: 36,
                  child: Slider(
                    value: v,
                    min: min,
                    max: max,
                    activeColor: GallerySunny.orange,
                    inactiveColor: Colors.white24,
                    semanticFormatterCallback: (_) =>
                        '${pct > 0 ? '+' : ''}$pct',
                    onChanged: (nv) =>
                        onLive(snapNeutral(nv, neutral, snapEps)),
                    onChangeEnd: (_) => _commit(),
                  ),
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
                    color: pct == 0 ? Colors.white38 : GallerySunny.orange,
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
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _autoEnhance,
                icon: const Icon(Icons.auto_fix_high_rounded, size: 17),
                label: Text(l10n.editorAutoEnhance),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _commit(
                  _state.copyWith(
                    brightness: 0,
                    contrast: 1,
                    saturation: 1,
                    warmth: 0,
                  ),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 17),
                label: Text(l10n.editorResetSection),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _autoEnhance() async {
    final img = _img;
    if (img == null) return;
    try {
      final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null || !mounted) return;
      final bytes = data.buffer.asUint8List();
      final pixelCount = img.width * img.height;
      final step = math.max(1, pixelCount ~/ 4096);
      var count = 0;
      var sum = 0.0;
      var sumSq = 0.0;
      var colorSum = 0.0;
      for (var i = 0; i < pixelCount; i += step) {
        final o = i * 4;
        if (o + 2 >= bytes.length) break;
        final r = bytes[o] / 255;
        final g = bytes[o + 1] / 255;
        final b = bytes[o + 2] / 255;
        final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        sum += lum;
        sumSq += lum * lum;
        colorSum += (math.max(r, math.max(g, b)) - math.min(r, math.min(g, b)))
            .abs();
        count++;
      }
      if (count == 0 || !mounted) return;
      final mean = sum / count;
      final variance = math.max(0.0, sumSq / count - mean * mean);
      final values = autoEnhanceValues(
        meanLuminance: mean,
        luminanceStdDev: math.sqrt(variance),
        colorfulness: colorSum / count,
      );
      _commit(
        _state.copyWith(
          brightness: values.brightness,
          contrast: values.contrast,
          saturation: values.saturation,
        ),
      );
    } catch (e) {
      debugPrint('photo editor auto enhance: $e');
    }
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 92,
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
                                  ? GallerySunny.orange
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
                                _state.copyWith(filterIdx: i),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          names[i],
                          style: TextStyle(
                            color: active
                                ? GallerySunny.orange
                                : Colors.white70,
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
        ),
        Row(
          children: [
            SizedBox(
              width: 72,
              child: Text(
                l10n.editorFilterStrength,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
            Expanded(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Semantics(
                  label: l10n.editorFilterStrength,
                  child: Slider(
                    value: _state.filterStrength,
                    min: 0,
                    max: 1,
                    activeColor: GallerySunny.orange,
                    inactiveColor: Colors.white24,
                    semanticFormatterCallback: (v) => '${(v * 100).round()}%',
                    onChanged: (v) => _live(_state.copyWith(filterStrength: v)),
                    onChangeEnd: (_) => _commit(),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(
                '‎${(_state.filterStrength * 100).round()}%',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: GallerySunny.orange,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
