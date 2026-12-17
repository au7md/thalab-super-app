part of 'photo_editor_screen.dart';

/// المعاينة ولوحة الأدوات — اتقصّوا زي ما هم.
extension _PhotoEditorPreview on _ProPhotoEditorScreenState {
  Widget _buildPreview(ui.Image img) {
    return LayoutBuilder(
      builder: (context, c) {
        const pad = 22.0;
        final aw = math.max(40.0, c.maxWidth - pad * 2);
        final ah = math.max(40.0, c.maxHeight - pad * 2);
        final showCropUi = _tab == 0 && !_compare;
        final showDrawUi = _tab == 3 && !_compare;
        final fontFamily = Theme.of(context).textTheme.bodyLarge?.fontFamily;
        // مقارنة بنفس التأطير: نفس القص/التدوير/القلب، بلا ضبط أو
        // فلتر أو تعليقات، فلا تقفز الصورة عند الضغط المطوّل.
        final state = _compare
            ? _state.copyWith(
                angleDeg: 0,
                brightness: 0,
                contrast: 1,
                saturation: 1,
                warmth: 0,
                filterIdx: 0,
                annotations: const [],
              )
            : _state;
        final f = state.frameSize(_imgSize);

        // في تبويب القص نعرض الإطار كاملًا؛ في غيره نعرض النتيجة المقصوصة
        final showFull = showCropUi;
        final cropSize = showFull
            ? f
            : Size(_state.crop.width * f.width, _state.crop.height * f.height);
        final aspect = cropSize.width / cropSize.height;
        final w = math.min(aw, ah * aspect);
        final h = w / aspect;
        final disp = Size(w, h);

        final preview = SizedBox(
          width: disp.width,
          height: disp.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _EditPainter(
                      img,
                      state,
                      showFull,
                      draft: showDrawUi ? _draft : null,
                      fontFamily: fontFamily,
                      selectedText: showDrawUi ? _selectedText : null,
                    ),
                  ),
                ),
              ),
              if (showDrawUi) Positioned.fill(child: _drawOverlay(disp)),
              if (showCropUi)
                Positioned.fill(
                  child: _CropOverlay(
                    size: disp,
                    norm: _state.crop,
                    ratio: _state.cropRatio(_imgSize),
                    onChanged: (r) => _live(_state.copyWith(crop: r)),
                    onChangeEnd: () => _commit(),
                  ),
                ),
            ],
          ),
        );
        return Stack(
          children: [
            Positioned.fill(
              child: Center(
                // تكبير معاينة بالقرص في الإضاءة/الفلاتر؛ في القص
                // والرسم تبقى الإيماءة للمقابض والإصبع بلا صراع.
                child: (_tab == 1 || _tab == 2)
                    ? InteractiveViewer(
                        minScale: 1,
                        maxScale: 4,
                        panEnabled: true,
                        boundaryMargin: const EdgeInsets.all(80),
                        child: preview,
                      )
                    : preview,
              ),
            ),
            Positioned(
              left: 12,
              top: 12,
              child: Semantics(
                button: true,
                toggled: _compare,
                label: AppLocalizations.of(context).editorCompare,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPressStart: (_) {
                    Haptics.selectionClick();
                    _refresh(() => _compare = true);
                  },
                  onLongPressEnd: (_) => _refresh(() => _compare = false),
                  onLongPressCancel: () => _refresh(() => _compare = false),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _compare ? GallerySunny.orange : Colors.white38,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _compare
                              ? Icons.visibility_rounded
                              : Icons.visibility_outlined,
                          color: _compare ? GallerySunny.orange : Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppLocalizations.of(context).editorCompareShort,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPanel(ui.Image img) {
    final l10n = AppLocalizations.of(context);
    final textMode = _tab == 3 && (_textEditing || _tool == _DrawTool.text);
    // لوحة ثابتة الارتفاع كما في المحاكاة: 238، و262 لوضع النص،
    // فلا تقفز المعاينة بين الأقسام. المحتوى الزائد يتمرر داخلها.
    final panelHeight =
        (textMode ? 262.0 : 238.0) + MediaQuery.of(context).padding.bottom;
    return Container(
      height: panelHeight,
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1712),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Column(
        children: [
          if (!textMode) ...[
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF14100D),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                      child: _tabBtn(
                          0, Icons.crop_rotate_rounded, l10n.editorTabCrop)),
                  Expanded(
                      child:
                          _tabBtn(1, Icons.tune_rounded, l10n.editorTabAdjust)),
                  Expanded(
                      child: _tabBtn(2, Icons.filter_vintage_rounded,
                          l10n.editorTabFilters)),
                  Expanded(
                      child:
                          _tabBtn(3, Icons.brush_rounded, l10n.editorTabDraw)),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Expanded(
            child: SingleChildScrollView(
              child: AnimatedSwitcher(
                duration: ThalabMotion.effective(context, ThalabMotion.navItem),
                switchInCurve: ThalabMotion.enter,
                switchOutCurve: ThalabMotion.exit,
                child: KeyedSubtree(
                  key: ValueKey(textMode ? 'text' : _tab),
                  child: switch (_tab) {
                    0 => _cropTools(),
                    1 => _adjustTools(),
                    3 => _drawTools(),
                    _ => _filterTools(img),
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
