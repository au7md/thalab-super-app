part of 'photo_editor_screen.dart';

/// الحفظ والتأكيد قبل الخروج — اتقصّوا زي ما هم.
extension _PhotoEditorSave on _ProPhotoEditorScreenState {
  Future<void> _save() async {
    final img = _img;
    if (img == null || _saving) return;
    final l10n = AppLocalizations.of(context);
    final fontFamily = Theme.of(context).textTheme.bodyLarge?.fontFamily;
    final plan = PhotoSavePlan.forSave(
      sourcePath: widget.imageFile.path,
      dirty: _dirty,
      originalSize: _originalSize,
      maxSide: _ProPhotoEditorScreenState._maxSide,
      traits: _sourceTraits,
    );
    // بلا تعديلات الحفظ إعادة ترميز تنزع البيانات وتقلّل الجودة،
    // وبأي فقد (حركة/شفافية مسطّحة/EXIF/تغيّر صيغة) النسخة تخسر
    // شيئًا من الأصل: لا يحدث أيٌّ منهما إلا بموافقة صريحة بعد
    // شرحه، في حوار واحد لا حوارين متتاليين. الحفظ العادي بلا فقد
    // يمر مباشرة بلا إزعاج.
    if (plan.needsNoChangeConfirm || plan.needsLossyConfirm) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: ThalabPalette.night,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            plan.needsNoChangeConfirm
                ? l10n.editorNoChangeTitle
                : l10n.editorLossyTitle,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: Text(
            [
              if (plan.needsNoChangeConfirm)
                l10n.editorNoChangeBody
              else
                l10n.editorLossyBody,
              if (plan.losesAnimation) l10n.editorLossyAnimated,
              if (plan.flattensTransparency) l10n.editorLossyTransparency,
              // نص «لا تعديلات» يشرح نزع EXIF أصلًا فلا يُكرَّر.
              if (plan.stripsMetadata && !plan.needsNoChangeConfirm)
                l10n.editorLossyMetadata,
              if (plan.formatChanged) l10n.editorLossyFormatChanged,
              if (plan.downscaled) l10n.editorNoChangeDownscaled,
            ].join('\n\n'),
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                l10n.editorSaveCopyAnyway,
                style: TextStyle(
                  color: ThalabPalette.accent(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    _refresh(() => _saving = true);
    try {
      final (:cropPx, :width, :height) = cropPixels(_state, _imgSize);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      );
      // JPEG بلا شفافية: التسطيح على أبيض معلن، لا أسود صامت.
      if (plan.flattenOnWhite) {
        canvas.drawRect(
          Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          Paint()..color = Colors.white,
        );
      }
      canvas.translate(-cropPx.left, -cropPx.top);
      _paintEdit(canvas, img, _state, FilterQuality.high);
      // الرسم/النص/التمويه يُدمج في البكسلات قبل الترميز: النسخة
      // المحفوظة مسطّحة بلا طبقات وبلا EXIF، كأي حفظ آخر هنا.
      _paintAnnotations(
        canvas,
        img,
        _state,
        _state.annotations,
        FilterQuality.high,
        fontFamily: fontFamily,
      );
      final pic = recorder.endRecording();
      final out = await pic.toImage(width, height);
      pic.dispose();

      // GAL-07: تُحرَّر صورة الإخراج فور أخذ بايتاتها، لا بعد انتهاء
      // ترميز JPEG في العزلة؛ بقاؤها كان نسخة RGBA كاملة زائدة في
      // ذروة الحفظ طوال الترميز.
      final ByteData? bd;
      try {
        bd = await out.toByteData(
          format: plan.extension == 'png'
              ? ui.ImageByteFormat.png
              : ui.ImageByteFormat.rawStraightRgba,
        );
      } finally {
        out.dispose();
      }
      if (bd == null) throw StateError('${plan.extension} encode null');
      final raw = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
      final encoded = plan.extension == 'png'
          ? raw
          : await compute(_encodeJpgIsolate, {
              'bytes': raw,
              'w': width,
              'h': height,
            });

      final stamp = DateTime.now().millisecondsSinceEpoch;
      final saved = await PhotoManager.editor.saveImage(
        encoded,
        filename: 'Thalab_Edit_$stamp.${plan.extension}',
        title: 'Thalab_Edit_$stamp.${plan.extension}',
        relativePath: 'Pictures/Thalab',
      );
      MediaEvents.savedAsset(saved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            [
              l10n.editorSavedNewCopy,
              if (plan.downscaled) l10n.editorSavedDownscaled,
              if (plan.formatChanged) l10n.editorSavedFormatChanged,
            ].join(' '),
          ),
        ),
      );
      Navigator.pop<AssetEntity?>(context, saved);
    } catch (e) {
      debugPrint('photo editor save: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.editorSaveFailed)));
      }
    } finally {
      if (mounted) _refresh(() => _saving = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ThalabPalette.night,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.editorDiscardTitle,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Text(
          l10n.editorDiscardBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.editorKeepEditing),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.editorDiscard,
              style: TextStyle(
                color: ThalabPalette.accentReadable(context),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }
}
