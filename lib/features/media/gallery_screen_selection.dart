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
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          action: action,
          duration: const Duration(seconds: 3),
        ),
      );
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
    _snack(
      removing ? l10n.galleryFavRemovedCount(n) : l10n.galleryFavAddedCount(n),
    );
  }

  /// المشاركة الجماعية بنفس حوار العارض الفردي: أصل بتحذير
  /// صريح من بيانات الموقع/الجهاز، أو نسخ آمنة منزوعة
  /// EXIF لكل صورة. الفيديو والمتحرك لا نسخة آمنة لهما:
  /// يُتخطيان في الآمنة ويُقال العدد، ولا يخرج أصل صامتًا.
  Future<void> _shareSelected() async {
    final items = _selected.values.toList();
    if (items.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    bool safeEligible(AssetEntity a) =>
        a.type == AssetType.image && !isAnimatedImageName(a.title);
    final anySafe = items.any(safeEligible);
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: ThalabPalette.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.galleryViewerShare,
                    style: TextStyle(
                      color: ThalabPalette.text(ctx),
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              ListTile(
                key: const ValueKey('gallery-share-original'),
                leading: CircleAvatar(
                  backgroundColor: ThalabPalette.accent(ctx)
                      .withValues(alpha: 0.12),
                  child: Icon(
                    Icons.share_outlined,
                    color: ThalabPalette.accentIcon(ctx),
                  ),
                ),
                title: Text(
                  l10n.galleryViewerShareOriginal,
                  style: TextStyle(
                    color: ThalabPalette.text(ctx),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  l10n.galleryViewerShareOriginalSub,
                  style: TextStyle(color: ThalabPalette.muted(ctx)),
                ),
                onTap: () => Navigator.pop(ctx, 'original'),
              ),
              ListTile(
                key: const ValueKey('gallery-share-safe'),
                enabled: anySafe,
                leading: CircleAvatar(
                  backgroundColor: anySafe
                      ? ThalabPalette.accent(ctx)
                      : ThalabPalette.border(ctx),
                  child: Icon(
                    Icons.shield_outlined,
                    color: anySafe
                        ? ThalabPalette.onAccent(ctx)
                        : ThalabPalette.muted(ctx),
                  ),
                ),
                title: Text(
                  l10n.galleryViewerShareSafe,
                  style: TextStyle(
                    color: anySafe
                        ? ThalabPalette.text(ctx)
                        : ThalabPalette.muted(ctx),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  anySafe
                      ? l10n.galleryViewerShareSafeSub
                      : l10n.galleryViewerShareSafeUnavailableVideo,
                  style: TextStyle(color: ThalabPalette.muted(ctx)),
                ),
                onTap: anySafe ? () => Navigator.pop(ctx, 'safe') : null,
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'safe') {
      await _shareSelectedSafe(items, safeEligible);
    } else {
      await _shareSelectedOriginal(items);
    }
  }

  Future<void> _shareSelectedOriginal(List<AssetEntity> items) async {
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
      debugPrint('share selected: $e');
      _snack(l10n.galleryShareFailed);
      return;
    }
    if (files.length < items.length) {
      _snack(l10n.gallerySharePartial(files.length, items.length));
    }
    _clearSelection();
  }

  Future<void> _shareSelectedSafe(
    List<AssetEntity> items,
    bool Function(AssetEntity) safeEligible,
  ) async {
    final l10n = AppLocalizations.of(context);
    _snack(l10n.gallerySharePreparing);
    final temps = <File>[];
    final files = <XFile>[];
    Directory? dir;
    try {
      final base = await getTemporaryDirectory();
      dir = await Directory(
        '${base.path}/thalab_safe_share_${DateTime.now().microsecondsSinceEpoch}',
      ).create(recursive: true);
      for (final a in items) {
        if (!safeEligible(a)) continue;
        try {
          final prepared = await prepareSafeShareFile(a, dir);
          final file = prepared.file;
          if (file != null) {
            temps.add(file);
            files.add(XFile(file.path, mimeType: prepared.mimeType));
          }
        } catch (e) {
          debugPrint('safe share prepare ${a.id}: $e');
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (files.isEmpty) {
        _snack(l10n.galleryViewerShareSafeFailed);
        return;
      }
      await Share.shareXFiles(files);
      if (files.length < items.length) {
        _snack(l10n.gallerySharePartial(files.length, items.length));
      }
      _clearSelection();
    } catch (e) {
      debugPrint('safe share selected: $e');
      if (mounted) _snack(l10n.galleryViewerShareSafeFailed);
    } finally {
      for (final f in temps) {
        try {
          if (await f.exists()) await f.delete();
        } catch (e) {
          ErrorLog.recordSwallowed(e, where: 'media:bulk-share-temp-cleanup');
        }
      }
      try {
        if (dir != null && await dir.exists()) {
          await dir.delete(recursive: true);
        }
      } catch (e) {
        ErrorLog.recordSwallowed(e, where: 'media:bulk-share-dir-cleanup');
      }
    }
  }

  Future<void> _deleteSelected() async {
    final items = _selected.values.toList();
    if (items.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    // GAL-16: السلة من API 30 فقط؛ تحتها (أو SDK مجهول) يُخفى
    // الخيار ويبقى الحذف النهائي وحده بدل نقل يفشل حتمًا.
    final showTrash = galleryTrashSupported(
      isAndroid: Platform.isAndroid,
      sdkInt: Platform.isAndroid ? await galleryAndroidSdkInt() : null,
    );
    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.galleryDeleteOptionsTitle(items.length),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showTrash) ...[
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, 'trash'),
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(l10n.galleryMoveToTrash),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 14),
                child: Text(
                  l10n.galleryMoveToTrashHint,
                  style: TextStyle(
                    color: thalabMuted(ctx),
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ),
            ],
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, 'forever'),
              icon: Icon(
                Icons.delete_forever_rounded,
                color: thalabDangerOnSurface(
                  isDark: Theme.of(ctx).brightness == Brightness.dark,
                ),
              ),
              label: Text(
                l10n.galleryTrashDeleteForever,
                style: TextStyle(
                  color: thalabDangerOnSurface(
                    isDark: Theme.of(ctx).brightness == Brightness.dark,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.galleryDeleteForeverHint,
                style: TextStyle(
                  color: thalabMuted(ctx),
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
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
    final BulkOutcome outcome;
    try {
      // GAL-15: سجل معلّق قبل طلب النظام، تأكيد/تنظيف بعده داخل
      // المساعد — حتى لو غادرت الشاشة أثناء حوار النظام لا يضيع
      // سجل ما نُقل فعلًا.
      outcome = await moveAssetsToTrashWithJournal(
        items: items,
        moveToTrash: PhotoManager.editor.android.moveToTrash,
      );
    } on TrashJournalWriteException catch (e) {
      // لم يُطلب النقل أصلًا فلا شيء نُقل — لا «غير مدعوم».
      debugPrint('moveToTrash journal: $e');
      _snack(l10n.galleryTrashedNone);
      return const <String>[];
    } catch (e) {
      debugPrint('moveToTrash: $e');
      _snack(l10n.galleryTrashUnsupported);
      return const <String>[];
    }
    if (!mounted) return outcome.doneIds;
    if (outcome.noneDone) {
      _snack(l10n.galleryTrashedNone);
      return const <String>[];
    }
    // مصغّرات المنقولات للسلة لا تبقى في كاش الذاكرة/القرص.
    for (final id in outcome.doneIds) {
      ThumbCache.instance.invalidate(id);
    }
    // الوسوم والمفضلة تبقى حتى الحذف النهائي: الاستعادة من
    // السلة يجب أن تعيد العنصر كما كان، لا مجردًا من تنظيمه.
    _applyRemovedFromGallery(outcome, forever: false);
    _snack(
      outcome.allDone
          ? l10n.galleryTrashedDone(outcome.done)
          : l10n.galleryTrashedPartial(outcome.done, outcome.remaining),
    );
    _loadAssets(silent: true);
    return outcome.doneIds;
  }

  Future<void> _deleteSelectedForever(List<AssetEntity> items) async {
    final l10n = AppLocalizations.of(context);
    List<String> deleted;
    try {
      deleted = await PhotoManager.editor.deleteWithIds(
        items.map((a) => a.id).toList(),
      );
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
    // تنظيف مشترك مع شاشة السلة: مصغّرات ووسوم ومفضلة.
    await cleanupDeletedForever(outcome.doneIds);
    if (!mounted) return;
    _tags = _tags.forgetAssets(outcome.doneIds);
    _applyRemovedFromGallery(outcome, forever: true);
    _snack(
      outcome.allDone
          ? l10n.galleryDeletedDone(outcome.done)
          : l10n.galleryDeletedPartial(outcome.done, outcome.remaining),
    );
    _loadAssets(silent: true);
  }

  /// إزالة من قوائم العرض بعد نقل للسلة أو حذف نهائي. المفضلة
  /// (معرّفاتها) لا تُنسى إلا في الحذف النهائي [forever]؛ النقل
  /// للسلة يخفي من العرض فقط حتى تعود الاستعادة بكل شيء.
  void _applyRemovedFromGallery(BulkOutcome outcome, {required bool forever}) {
    final done = outcome.doneIds.toSet();
    _refresh(() {
      _allAssets.removeWhere((a) => done.contains(a.id));
      _albumAssets.removeWhere((a) => done.contains(a.id));
      _favAssets.removeWhere((a) => done.contains(a.id));
      if (forever) _favoriteIds.removeAll(done);
      _allTotal = math.max(0, _allTotal - outcome.done);
      _selected.removeWhere((id, _) => done.contains(id));
      if (_selected.isEmpty) _isSelectionMode = false;
    });
    if (forever) _saveFavs();
  }

  Future<void> _exportSelectedImagesToPdf() async {
    if (_isExportingPdf) return;
    final selected =
        _selected.values.where((a) => a.type == AssetType.image).toList()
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
      var added = 0;
      for (final asset in selected) {
        // فشل صورة واحدة يتخطاها وحدها ولا يوقع التصدير كله.
        try {
          const maxSide = 2000;
          final w = asset.orientatedWidth;
          final h = asset.orientatedHeight;
          final longest = w > h ? w : h;
          final scale = longest > maxSide ? maxSide / longest : 1.0;
          final tw = (w * scale).round().clamp(1, maxSide).toInt();
          final th = (h * scale).round().clamp(1, maxSide).toInt();
          final bytes = await asset.thumbnailDataWithSize(
            ThumbnailSize(tw, th),
            quality: 85,
          );
          if (bytes != null && bytes.isNotEmpty) {
            added++;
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
        } catch (e) {
          debugPrint('pdf skip ${asset.id}: $e');
        }
      }

      // كل الصور فشلت: لا ملف فارغ ولا ادعاء نجاح، والتحديد يبقى.
      if (added == 0) {
        _snack(l10n.galleryViewerPdfReadFailed);
        return;
      }
      final saved = await savePdfToDevice(
        'Thalab_Images_${DateTime.now().millisecondsSinceEpoch}.pdf',
        await pdf.save(),
      );
      final file = saved.file;

      if (mounted) {
        // نجاح جزئي يُقال بعدده ويبقى التحديد لإعادة محاولة الباقي.
        if (added == selected.length) _clearSelection();
        _snack(
          (saved.inDownloads
                  ? l10n.galleryPdfSavedTo(file.path)
                  : l10n.galleryPdfSavedAppFolder) +
              (added < selected.length ? ' ($added/${selected.length})' : ''),
          action: SnackBarAction(
            label: l10n.commonShare,
            textColor: ThalabPalette.accent(context),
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
      ThalabPageRoute(
        builder: (_) =>
            MediaViewerScreen(assets: list, initialIndex: initialIndex),
      ),
    );
    // تحديث بصمت: بدون سبينر ولا قفز في التمرير
    if (mounted) await _loadAssets(silent: true);
  }
}
