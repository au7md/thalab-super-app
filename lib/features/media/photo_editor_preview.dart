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
                      draftRevision: _draftRevision,
                      fontFamily: fontFamily,
                      selectedText: showDrawUi ? _selectedText : null,
                      selectionColor: ThalabPalette.accent(context),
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
        // «قارن» انتقلت عينًا فقط إلى الشريط العلوي؛ لا شيء يطفو
        // فوق الصورة هنا.
        return Center(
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
        );
      },
    );
  }

  /// صف اختصارات مصغّر متمركز تحت العنوان وفوق الصورة (لا يتداخل
  /// معها ولا أسماء تحته؛ الاسم في التلميح/قارئ الشاشة فقط):
  /// تراجع، إعادة، إعادة ضبط، ثم فرشاة وتمويه. الفرشاة تفتح لوحة
  /// الرسم والنص معًا (أدواتها المسمّاة: فرشاة/نص/تمويه/ممحاة)،
  /// والتمويه يفتحها على أداة التمويه مباشرة؛ لذلك لا تبويب
  /// «رسم ونص» بجانب فلاتر. الخروج من اللوحة بأي تبويب آخر.
  Widget _shortcutBar() {
    final l10n = AppLocalizations.of(context);
    void openDraw(_DrawTool tool) {
      Haptics.selectionClick();
      if (_textEditing) _finishTextEditing();
      _refresh(() {
        _tab = 3;
        _tool = tool;
        _draft = null;
        _dragStart = null;
        _selectedText = null;
      });
    }

    Widget btn({
      required IconData icon,
      required String label,
      required VoidCallback? onPressed,
      bool active = false,
    }) {
      return IconButton(
        tooltip: label,
        icon: Icon(icon),
        iconSize: 20,
        // أيقونة صغيرة بصريًا وهدف لمس كامل 48.
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        padding: EdgeInsets.zero,
        color: active ? ThalabPalette.accent(context) : Colors.white70,
        disabledColor: Colors.white24,
        style: active
            ? IconButton.styleFrom(
                backgroundColor: ThalabPalette.accent(context)
                    .withValues(alpha: 0.16),
              )
            : null,
        onPressed: onPressed,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFF241B14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              btn(
                icon: Icons.undo_rounded,
                label: l10n.editorUndo,
                onPressed: _history.canUndo && !_saving ? _undo : null,
              ),
              btn(
                icon: Icons.redo_rounded,
                label: l10n.editorRedo,
                onPressed: _history.canRedo && !_saving ? _redo : null,
              ),
              btn(
                icon: Icons.restore_rounded,
                label: l10n.editorReset,
                onPressed: _dirty && !_saving
                    ? () {
                        Haptics.selectionClick();
                        if (_textEditing) _finishTextEditing();
                        _selectedText = null;
                        _draft = null;
                        _commit(PhotoEditState.initial);
                      }
                    : null,
              ),
              Container(
                width: 1,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: Colors.white12,
              ),
              btn(
                icon: Icons.brush_rounded,
                label: l10n.editorToolBrush,
                active: _tab == 3 && _tool != _DrawTool.blur,
                onPressed: _saving ? null : () => openDraw(_DrawTool.brush),
              ),
              btn(
                icon: Icons.blur_on_rounded,
                label: l10n.editorToolBlur,
                active: _tab == 3 && _tool == _DrawTool.blur,
                onPressed: _saving ? null : () => openDraw(_DrawTool.blur),
              ),
            ],
          ),
        ),
      ),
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
                      0,
                      Icons.crop_rotate_rounded,
                      l10n.editorTabCrop,
                    ),
                  ),
                  Expanded(
                    child: _tabBtn(1, Icons.tune_rounded, l10n.editorTabAdjust),
                  ),
                  Expanded(
                    child: _tabBtn(
                      2,
                      Icons.filter_vintage_rounded,
                      l10n.editorTabFilters,
                    ),
                  ),
                  // لا تبويب «رسم ونص»: الفرشاة/التمويه اختصاران في
                  // الصف المصغّر تحت العنوان يفتحان لوحة الرسم والنص.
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
