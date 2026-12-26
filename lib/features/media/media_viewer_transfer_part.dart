part of 'media_viewer_screen.dart';

// جزء من مكتبة media_viewer_screen.dart، فالدوال دي أعضاء في
// _MediaViewerScreenState وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// فتح بمشاركة، تحويل الصورة إلى PDF، اختيار ألبوم، ونسخ/نقل الملف —
/// نقل حرفي من media_viewer_actions.dart بلا أي تغيير سلوك.
extension _MediaViewerTransfer on _MediaViewerScreenState {
  Future<void> _openWith(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _MediaViewerScreenState._toolsChannel.invokeMethod('openWith', {
        'id': asset.id,
        'video': asset.type == AssetType.video,
      });
    } catch (e) {
      debugPrint('viewer openWith: $e');
      _toast(l10n.galleryViewerOpenWithFailed);
    }
  }

  Future<void> _imageToPdf(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      _toast(l10n.galleryViewerPdfCreating);
      const maxSide = 2000;
      final w = asset.orientatedWidth;
      final h = asset.orientatedHeight;
      if (w <= 0 || h <= 0) {
        _toast(l10n.galleryViewerPdfReadFailed);
        return;
      }
      final longest = w > h ? w : h;
      final scale = longest > maxSide ? maxSide / longest : 1.0;
      final bytes = await asset.thumbnailDataWithSize(
        ThumbnailSize(
          (w * scale).round().clamp(1, maxSide).toInt(),
          (h * scale).round().clamp(1, maxSide).toInt(),
        ),
        quality: 88,
      );
      if (bytes == null) {
        _toast(l10n.galleryViewerPdfReadFailed);
        return;
      }
      final pdf = pw.Document();
      final image = pw.MemoryImage(bytes);
      pdf.addPage(
        pw.Page(
          // اتجاه الصفحة يتبع الصورة: العريضة على A4 أفقي لا مضغوطة
          // في عمودي.
          pageFormat: w > h ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(16),
          build: (_) =>
              pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
        ),
      );
      final saved = await savePdfToDevice(
        'Thalab_Image_${DateTime.now().millisecondsSinceEpoch}.pdf',
        await pdf.save(),
      );
      final file = saved.file;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              saved.inDownloads
                  ? l10n.galleryViewerPdfSavedTo(file.path)
                  : l10n.galleryViewerPdfSavedAppFolder,
            ),
            action: SnackBarAction(
              label: l10n.commonShare,
              textColor: ThalabPalette.accent(context),
              onPressed: () => Share.shareXFiles([XFile(file.path)]),
            ),
          ),
        );
    } catch (e) {
      debugPrint('viewer pdf: $e');
      _toast(l10n.galleryViewerTransferFailed);
    }
  }

  Future<_AlbumChoice?> _pickAlbumDir(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    final paths = (await PhotoManager.getAssetPathList(
      type: RequestType.common,
    )).where((p) => !p.isAll).toList();
    final currentDir = asset.relativePath == null
        ? null
        : VideoStudioLogic.normalizeAlbumDir(
            asset.relativePath!,
            isVideo: isVideo,
          );
    final choices = <_AlbumChoice>[];
    for (final p in paths) {
      try {
        final c = await p.assetCountAsync;
        // الألبومات الفارغة وجهات مشروعة: تظهر بعدد 0 لا تُخفى.
        String? dir;
        if (c > 0) {
          final first = await p.getAssetListRange(start: 0, end: 1);
          dir = first.isEmpty ? null : first.first.relativePath;
        }
        dir ??= '${isVideo ? 'Movies' : 'Pictures'}/${p.name}';
        dir = VideoStudioLogic.normalizeAlbumDir(dir, isVideo: isVideo);
        choices.add(
          _AlbumChoice(
            p.name,
            dir,
            c,
            isCurrent: currentDir != null && dir == currentDir,
            path: p,
          ),
        );
      } catch (e) {
        debugPrint('media_viewer_screen.dart: enumerate albums failed: $e');
      }
    }
    if (!mounted) return null;
    final picked = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: ThalabPalette.night,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  l10n.galleryViewerPickAlbum,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: ThalabPalette.accent(context),
                  child: Icon(Icons.add_rounded, color: ThalabPalette.ink),
                ),
                title: Text(
                  l10n.galleryViewerNewAlbum,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, '__new__'),
              ),
              for (final c in choices)
                ListTile(
                  // ألبوم الملف الحالي معطّل: النقل/النسخ إليه لا معنى له.
                  enabled: !c.isCurrent,
                  leading: CircleAvatar(
                    backgroundColor: ThalabPalette.nightSoft,
                    child: Icon(
                      Icons.photo_album_rounded,
                      color: c.isCurrent ? Colors.white38 : Colors.white70,
                    ),
                  ),
                  title: Text(
                    c.name,
                    style: TextStyle(
                      color: c.isCurrent ? Colors.white38 : Colors.white,
                    ),
                  ),
                  // مسار الوجهة الفعلي + العدد (يشمل 0 للفارغ).
                  subtitle: Text(
                    '${c.dir} • ${c.count}',
                    style: const TextStyle(color: Colors.white54),
                  ),
                  trailing: c.isCurrent
                      ? const Icon(
                          Icons.check_rounded,
                          color: Colors.white38,
                          size: 20,
                        )
                      : null,
                  onTap: c.isCurrent ? null : () => Navigator.pop(ctx, c),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked is _AlbumChoice) return picked;
    if (picked != '__new__') return null;
    if (!mounted) return null;
    final ctrl = TextEditingController();
    String? name;
    try {
      name = await showDialog<String>(
        context: context,
        builder: (ctx) {
          String? error;
          return StatefulBuilder(
            builder: (ctx, setDlg) => AlertDialog(
              backgroundColor: ThalabPalette.night,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: Text(
                l10n.galleryViewerNewAlbumName,
                style: const TextStyle(color: Colors.white),
              ),
              content: TextField(
                controller: ctrl,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: l10n.galleryViewerNewAlbumHint,
                  errorText: error,
                ),
                onChanged: (_) {
                  if (error != null) setDlg(() => error = null);
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.commonCancel),
                ),
                TextButton(
                  onPressed: () {
                    // رفض ../. وفواصل المسارات صراحة داخل الحوار.
                    final safe = VideoStudioLogic.sanitizeAlbumName(ctrl.text);
                    if (safe == null) {
                      setDlg(() => error = l10n.galleryViewerTransferFailed);
                      return;
                    }
                    Navigator.pop(ctx, safe);
                  },
                  child: Text(
                    l10n.galleryViewerCreate,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          );
        },
      );
    } finally {
      ctrl.dispose();
    }
    if (name == null || name.isEmpty) return null;
    final dir = VideoStudioLogic.normalizeAlbumDir(
      '${isVideo ? 'Movies' : 'Pictures'}/$name',
      isVideo: isVideo,
    );
    return _AlbumChoice(name, dir, 0);
  }

  /// ينسخ ملفًا لمجلد وجهة ويعيد الكيان الجديد (لنقل المفضلة إليه).
  /// الصور الكبيرة تُنسخ ملفًا لملف لا بايتات في الذاكرة، والفيديو
  /// يرجع لنسخة الكاش إن غاب الأصل. اسم متصادم في الوجهة يُفرّد.
  Future<AssetEntity?> _copyToDir(AssetEntity a, _AlbumChoice dest) async {
    try {
      final isVideo = a.type == AssetType.video;
      var name = a.title ?? 'Thalab_${DateTime.now().millisecondsSinceEpoch}';
      if (!name.contains('.')) name += isVideo ? '.mp4' : '.jpg';
      final path = dest.path;
      if (path != null && dest.count > 0) {
        try {
          final existing = await path.getAssetListRange(
            start: 0,
            end: dest.count,
          );
          name = VideoStudioLogic.uniqueFileName(
            name,
            existing.map((e) => e.title).whereType<String>().toSet(),
          );
        } catch (e) {
          debugPrint('copyToDir collision check: $e');
        }
      }
      if (isVideo) {
        final f = await a.originFile ?? await a.file;
        if (f == null) return null;
        return await PhotoManager.editor.saveVideo(
          f,
          title: name,
          relativePath: dest.dir,
        );
      }
      final f = await a.originFile ?? await a.file;
      if (f != null) {
        return await PhotoManager.editor.saveImageWithPath(
          f.path,
          title: name,
          relativePath: dest.dir,
        );
      }
      final bytes = await a.originBytes;
      if (bytes == null) return null;
      return await PhotoManager.editor.saveImage(
        bytes,
        filename: name,
        title: name,
        relativePath: dest.dir,
      );
    } catch (e) {
      debugPrint('copyToDir: $e');
      return null;
    }
  }

  Future<void> _transfer(AssetEntity asset, {required bool move}) async {
    final l10n = AppLocalizations.of(context);
    final dest = await _pickAlbumDir(asset);
    if (dest == null || !mounted) return;
    _toast(move ? l10n.galleryViewerMoving : l10n.galleryViewerCopying);
    final saved = await _copyToDir(asset, dest);
    if (saved == null) {
      _toast(l10n.galleryViewerTransferFailed);
      return;
    }
    if (move) {
      List<String> deleted = [];
      try {
        deleted = await PhotoManager.editor.deleteWithIds([asset.id]);
      } catch (e) {
        debugPrint('media_viewer_screen.dart: delete photo failed: $e');
      }
      if (deleted.isNotEmpty) {
        // المفضلة تنتقل للمعرّف الجديد، والقديم الميت يُنظّف.
        if (_favoriteIds.contains(asset.id)) {
          _refresh(() {
            _favoriteIds.remove(asset.id);
            _favoriteIds.add(saved.id);
          });
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setStringList(
              'gallery_favorite_ids',
              _favoriteIds.toList(),
            );
          } catch (e) {
            debugPrint('viewer move favorite: $e');
          }
        }
        _removeItem(asset.id);
        _toast(l10n.galleryViewerMovedTo(dest.dir.split('/').last));
      } else {
        _toast(l10n.galleryViewerCopiedOriginalKept);
      }
    } else {
      _toast(l10n.galleryViewerCopiedTo(dest.dir.split('/').last));
    }
    MediaEvents.bump();
  }
}
