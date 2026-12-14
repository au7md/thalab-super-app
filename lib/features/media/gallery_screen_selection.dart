part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenSelection on _GalleryScreenState {
  void _toggleSelection(AssetEntity a) {
    Haptics.selectionClick();
    _refresh(() {
      if (_selected.containsKey(a.id)) {
        _selected.remove(a.id);
        if (_selected.isEmpty) _isSelectionMode = false;
      } else {
        _selected[a.id] = a;
        _isSelectionMode = true;
      }
    });
  }

  void _clearSelection() {
    _refresh(() {
      _isSelectionMode = false;
      _selected.clear();
    });
  }

  void _selectAll(List<AssetEntity> list) {
    _refresh(() {
      final allSelected =
          list.isNotEmpty && list.every((a) => _selected.containsKey(a.id));
      if (allSelected) {
        for (final a in list) {
          _selected.remove(a.id);
        }
        if (_selected.isEmpty) _isSelectionMode = false;
      } else {
        for (final a in list) {
          _selected[a.id] = a;
        }
        _isSelectionMode = true;
      }
    });
    Haptics.selectionClick();
  }

  void _toggleDay(List<AssetEntity> list, List<int> indices) {
    final items = indices.map((i) => list[i]).toList();
    final all = items.every((a) => _selected.containsKey(a.id));
    _refresh(() {
      if (all) {
        for (final a in items) {
          _selected.remove(a.id);
        }
        if (_selected.isEmpty) _isSelectionMode = false;
      } else {
        for (final a in items) {
          _selected[a.id] = a;
        }
        _isSelectionMode = true;
      }
    });
    Haptics.selectionClick();
  }

  void _snack(String msg, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(msg),
          action: action,
          duration: const Duration(seconds: 3)));
  }

  Future<void> _toggleFavoriteSelected() async {
    final removing = _allSelectedAreFav;
    final n = _selected.length;
    _refresh(() {
      if (removing) {
        _favoriteIds.removeAll(_selected.keys);
      } else {
        _favoriteIds.addAll(_selected.keys);
      }
      _isSelectionMode = false;
      _selected.clear();
    });
    await _saveFavs();
    await _loadFavAssets();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    _snack(removing
        ? l10n.galleryFavRemovedCount(n)
        : l10n.galleryFavAddedCount(n));
  }

  Future<void> _shareSelected() async {
    final items = _selected.values.toList();
    if (items.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    _snack(l10n.gallerySharePreparing);
    final files = <XFile>[];
    for (final a in items) {
      try {
        final f = await a.originFile ?? await a.file;
        if (f != null) files.add(XFile(f.path));
      } catch (e) {
        debugPrint('share prepare ${a.id}: $e');
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (files.isEmpty) {
      _snack(l10n.galleryShareFailed);
      return;
    }
    try {
      await Share.shareXFiles(files);
    } catch (e) {
      _snack('${l10n.galleryShareFailed}: $e');
      return;
    }
    if (files.length < items.length) {
      _snack(l10n.gallerySharePartial(files.length, items.length));
    }
    _clearSelection();
  }

  Future<void> _deleteSelected() async {
    final items = _selected.values.toList();
    if (items.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(l10n.galleryDeleteOptionsTitle(items.length),
            style: const TextStyle(fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (Platform.isAndroid) ...[
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, 'trash'),
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(l10n.galleryMoveToTrash),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 14),
                child: Text(l10n.galleryMoveToTrashHint,
                    style: TextStyle(
                        color: thalabMuted(ctx), fontSize: 12.5, height: 1.5)),
              ),
            ],
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, 'forever'),
              icon: Icon(Icons.delete_forever_rounded,
                  color: thalabDangerOnSurface(
                      isDark: Theme.of(ctx).brightness == Brightness.dark)),
              label: Text(l10n.galleryTrashDeleteForever,
                  style: TextStyle(
                      color: thalabDangerOnSurface(
                          isDark:
                              Theme.of(ctx).brightness == Brightness.dark))),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(l10n.galleryDeleteForeverHint,
                  style: TextStyle(
                      color: thalabMuted(ctx), fontSize: 12.5, height: 1.5)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'trash') {
      await _moveSelectedToTrash(items);
    } else {
      await _deleteSelectedForever(items);
    }
  }

  Future<List<String>> _moveSelectedToTrash(List<AssetEntity> items) async {
    final l10n = AppLocalizations.of(context);
    List<String> trashed;
    try {
      trashed = await PhotoManager.editor.android.moveToTrash(items);
    } catch (e) {
      debugPrint('moveToTrash: $e');
      _snack(l10n.galleryTrashUnsupported);
      return const <String>[];
    }
    if (!mounted) return const <String>[];
    final outcome = bulkOutcome(items.map((a) => a.id).toList(), trashed);
    if (outcome.noneDone) {
      _snack(l10n.galleryTrashedNone);
      return const <String>[];
    }
    // نسجل فقط ما نقله النظام فعلًا، وإلا صارت الاستعادة وهمًا.
    final now = DateTime.now();
    await const GalleryTrashStore().add(items
        .where((a) => outcome.doneIds.contains(a.id))
        .map((a) => TrashRecord.fromAsset(a, now))
        .toList());
    // مصغّرات المنقولات للسلة لا تبقى في كاش الذاكرة/القرص.
    for (final id in outcome.doneIds) {
      ThumbCache.instance.invalidate(id);
    }
    _tags = _tags.forgetAssets(outcome.doneIds);
    await _saveTags();
    _applyRemovedFromGallery(outcome);
    _snack(outcome.allDone
        ? l10n.galleryTrashedDone(outcome.done)
        : l10n.galleryTrashedPartial(outcome.done, outcome.remaining));
    _loadAssets(silent: true);
    return outcome.doneIds;
  }

  Future<void> _openCompareCull() async {
    final l10n = AppLocalizations.of(context);
    final assets = _selected.values
        .where((a) => a.type == AssetType.image)
        .toList();
    if (assets.length < 2) return;
    if (assets.length > cullSessionCap) {
      _snack(l10n.galleryCompareTooMany(cullSessionCap));
    }
    await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => GalleryCompareScreen(
          assets: assets,
          onTrash: _moveSelectedToTrash,
        ),
      ),
    );
    if (mounted) _clearSelection();
  }

  Future<void> _deleteSelectedForever(List<AssetEntity> items) async {
    final l10n = AppLocalizations.of(context);
    List<String> deleted;
    try {
      deleted = await PhotoManager.editor
          .deleteWithIds(items.map((a) => a.id).toList());
    } catch (e) {
      _snack('${l10n.galleryDeletedNone} ($e)');
      return;
    }
    if (!mounted) return;
    final outcome = bulkOutcome(items.map((a) => a.id).toList(), deleted);
    if (outcome.noneDone) {
      _snack(l10n.galleryDeletedNone);
      return;
    }
    _applyRemovedFromGallery(outcome);
    _snack(outcome.allDone
        ? l10n.galleryDeletedDone(outcome.done)
        : l10n.galleryDeletedPartial(outcome.done, outcome.remaining));
    _loadAssets(silent: true);
  }

  void _applyRemovedFromGallery(BulkOutcome outcome) {
    final done = outcome.doneIds.toSet();
    _refresh(() {
      _allAssets.removeWhere((a) => done.contains(a.id));
      _albumAssets.removeWhere((a) => done.contains(a.id));
      _favAssets.removeWhere((a) => done.contains(a.id));
      _favoriteIds.removeAll(done);
      _allTotal = math.max(0, _allTotal - outcome.done);
      _selected.removeWhere((id, _) => done.contains(id));
      if (_selected.isEmpty) _isSelectionMode = false;
    });
    _saveFavs();
  }

  Future<void> _exportSelectedImagesToPdf() async {
    if (_isExportingPdf) return;
    final selected = _selected.values
        .where((a) => a.type == AssetType.image)
        .toList()
      ..sort((a, b) => a.createDateTime.compareTo(b.createDateTime));
    if (selected.isEmpty) return;
    const maxPdfImages = 60;
    final l10n = AppLocalizations.of(context);
    if (selected.length > maxPdfImages) {
      _snack(l10n.galleryPdfMaxImages(maxPdfImages));
      return;
    }

    _refresh(() => _isExportingPdf = true);
    try {
      final pdf = pw.Document();
      for (final asset in selected) {
        const maxSide = 2000;
        final w = asset.orientatedWidth;
        final h = asset.orientatedHeight;
        final longest = w > h ? w : h;
        final scale = longest > maxSide ? maxSide / longest : 1.0;
        final tw = (w * scale).round().clamp(1, maxSide).toInt();
        final th = (h * scale).round().clamp(1, maxSide).toInt();
        final bytes = await asset.thumbnailDataWithSize(ThumbnailSize(tw, th),
            quality: 85);
        if (bytes != null) {
          final image = pw.MemoryImage(bytes);
          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(16),
              build: (_) =>
                  pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
            ),
          );
        }
      }

      final saved = await savePdfToDevice(
        'Thalab_Images_${DateTime.now().millisecondsSinceEpoch}.pdf',
        await pdf.save(),
      );
      final file = saved.file;

      if (mounted) {
        _clearSelection();
        _snack(
          saved.inDownloads
              ? l10n.galleryPdfSavedTo(file.path)
              : l10n.galleryPdfSavedAppFolder,
          action: SnackBarAction(
            label: l10n.commonShare,
            textColor: ThalabTheme.foxOrange,
            onPressed: () => Share.shareXFiles([XFile(file.path)]),
          ),
        );
      }
    } catch (e) {
      _snack(l10n.galleryPdfCreateFailed('$e'));
    } finally {
      if (mounted) _refresh(() => _isExportingPdf = false);
    }
  }

  Future<void> _openViewer(List<AssetEntity> list, int initialIndex) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MediaViewerScreen(assets: list, initialIndex: initialIndex),
      ),
    );
    // تحديث بصمت: بدون سبينر ولا قفز في التمرير
    if (mounted) await _loadAssets(silent: true);
  }
}
