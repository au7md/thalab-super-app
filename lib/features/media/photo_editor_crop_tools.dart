part of 'photo_editor_screen.dart';

// جزء من مكتبة photo_editor_screen.dart، فالدوال دي أعضاء في
// _ProPhotoEditorScreenState وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// أدوات القص والضبط والتحسين التلقائي والفلاتر في محرر الصور — نقل
/// حرفي من photo_editor_tools.dart بلا أي تغيير سلوك.
extension _PhotoEditorCropTools on _ProPhotoEditorScreenState {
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
                color: _state.flip
                    ? ThalabPalette.accent(context)
                    : Colors.white,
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
                      color: ThalabPalette.accent(context),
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
              activeColor: ThalabPalette.accent(context),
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
                            ? ThalabPalette.accent(context)
                            : ThalabPalette.nightCard,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _state.aspectIdx == i
                              ? ThalabPalette.accent(context)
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
                                ? ThalabPalette.ink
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
                  color: ThalabPalette.mutedDark,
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
                    activeColor: ThalabPalette.accent(context),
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
                    color: pct == 0
                        ? Colors.white38
                        : ThalabPalette.accent(context),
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
                                  ? ThalabPalette.accent(context)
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
                                ? ThalabPalette.accent(context)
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
                    activeColor: ThalabPalette.accent(context),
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
                  color: ThalabPalette.accent(context),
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
