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
        final state = _compare ? PhotoEditState.initial : _state;
        final f = state.frameSize(_imgSize);

        // في تبويب القص نعرض الإطار كاملًا؛ في غيره نعرض النتيجة المقصوصة
        final showFull = showCropUi || _compare;
        final cropSize = showFull
            ? f
            : Size(_state.crop.width * f.width, _state.crop.height * f.height);
        final aspect = cropSize.width / cropSize.height;
        final w = math.min(aw, ah * aspect);
        final h = w / aspect;
        final disp = Size(w, h);

        return Center(
          child: SizedBox(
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
          ),
        );
      },
    );
  }

  Widget _buildPanel(ui.Image img) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        14 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: GallerySunny.night,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            curve: ThalabMotion.micro,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: ThalabMotion.effective(context, ThalabMotion.navItem),
              switchInCurve: ThalabMotion.enter,
              switchOutCurve: ThalabMotion.exit,
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: switch (_tab) {
                  0 => _cropTools(),
                  1 => _adjustTools(),
                  3 => _drawTools(),
                  _ => _filterTools(img),
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _tabBtn(
                      0, Icons.crop_rotate_rounded, l10n.editorTabCrop)),
              Expanded(
                  child: _tabBtn(1, Icons.tune_rounded, l10n.editorTabAdjust)),
              Expanded(
                  child: _tabBtn(
                      2, Icons.filter_vintage_rounded, l10n.editorTabFilters)),
              Expanded(
                  child: _tabBtn(3, Icons.brush_rounded, l10n.editorTabDraw)),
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
                  l10n.editorSaveNote,
                  style: const TextStyle(color: GallerySunny.mutedDark, fontSize: 10.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
