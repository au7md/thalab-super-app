part of 'media_viewer_screen.dart';

/// أفعال المشاهد: مفضلة، مشاركة، حذف، تنقّل، استخدام، نقل — اتقصّت زي ما هي.
extension _MediaViewerActions on _MediaViewerScreenState {
  Future<void> _toggleFavorite(AssetEntity asset) async {
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _refresh(() {
      if (_favoriteIds.contains(asset.id)) {
        _favoriteIds.remove(asset.id);
      } else {
        _favoriteIds.add(asset.id);
      }
    });
    await prefs.setStringList('gallery_favorite_ids', _favoriteIds.toList());
  }

  Future<void> _shareCurrent(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    final isGif = !isVideo && isAnimatedImageName(asset.title);
    final safeAvailable = !isVideo && !isGif;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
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
                  child: Text(l10n.galleryViewerShare,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold)),
                ),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF333333),
                  child: Icon(Icons.share_outlined, color: Colors.white70),
                ),
                title: Text(l10n.galleryViewerShareOriginal,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                subtitle: Text(l10n.galleryViewerShareOriginalSub,
                    style: const TextStyle(color: Colors.white54)),
                onTap: () => Navigator.pop(ctx, 'original'),
              ),
              ListTile(
                enabled: safeAvailable,
                leading: CircleAvatar(
                  backgroundColor: safeAvailable
                      ? ThalabTheme.foxOrange
                      : const Color(0xFF2A2A2A),
                  child: Icon(Icons.shield_outlined,
                      color:
                          safeAvailable ? ThalabTheme.onAccent : Colors.white54),
                ),
                title: Text(l10n.galleryViewerShareSafe,
                    style: TextStyle(
                        color: safeAvailable ? Colors.white : Colors.white54,
                        fontWeight: FontWeight.w700)),
                subtitle: Text(
                  isVideo
                      ? l10n.galleryViewerShareSafeUnavailableVideo
                      : isGif
                          ? l10n.galleryViewerShareSafeUnavailableGif
                          : l10n.galleryViewerShareSafeSub,
                  style: const TextStyle(color: Colors.white54),
                ),
                onTap: safeAvailable ? () => Navigator.pop(ctx, 'safe') : null,
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == 'original') {
      await _shareOriginal(asset);
    } else if (choice == 'safe') {
      await _shareSafe(asset);
    }
  }

  Future<void> _shareOriginal(AssetEntity asset) async {
    final file = await asset.originFile ?? await asset.file;
    if (file != null) {
      await Share.shareXFiles([XFile(file.path)]);
    } else if (mounted) {
      _toast(AppLocalizations.of(context).galleryViewerShareFailed);
    }
  }

  Future<void> _shareSafe(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    _toast(l10n.galleryViewerSharePreparing);
    File? temp;
    try {
      final bytes = await asset.originBytes;
      if (bytes == null) throw StateError('no origin bytes');
      final safe = await compute(stripImageMetadataIsolate, bytes);
      if (safe == null) throw StateError('strip failed');
      final dir = await getTemporaryDirectory();
      temp =
          File('${dir.path}/${safeShareFileName(asset.title, safe.extension)}');
      await temp.writeAsBytes(safe.bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await Share.shareXFiles(
        [XFile(temp.path, mimeType: safe.mimeType)],
      );
    } catch (e) {
      debugPrint('viewer safe share: $e');
      if (mounted) _toast(l10n.galleryViewerShareSafeFailed);
    } finally {
      try {
        if (temp != null && await temp.exists()) await temp.delete();
      } catch (_) {}
    }
  }

  Future<void> _deleteCurrent(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(l10n.galleryViewerDeleteTitle,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w900)),
        content: Text(
          isVideo
              ? l10n.galleryViewerDeleteVideoBody
              : l10n.galleryViewerDeletePhotoBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete,
                style: const TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    List<String> deleted = [];
    try {
      deleted = await PhotoManager.editor.deleteWithIds([asset.id]);
    } catch (e) {
      debugPrint('viewer delete: $e');
    }
    if (!mounted) return;
    if (deleted.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.galleryViewerDeleteFailed)),
      );
      return;
    }
    final i = _items.indexWhere((a) => a.id == asset.id);
    if (i < 0) return;
    if (_items.length == 1) {
      Navigator.pop(context);
      return;
    }
    _refresh(() {
      _items.removeAt(i);
      if (_currentIndex >= _items.length) _currentIndex = _items.length - 1;
      _favoriteIds.remove(asset.id);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('gallery_favorite_ids', _favoriteIds.toList());
  }

  void _goToNext() {
    if (_currentIndex + 1 < _items.length) {
      _pageController.nextPage(
        duration:
            ThalabMotion.effective(context, const Duration(milliseconds: 280)),
        curve: ThalabMotion.enter,
      );
    }
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      _pageController.previousPage(
        duration:
            ThalabMotion.effective(context, const Duration(milliseconds: 280)),
        curve: ThalabMotion.enter,
      );
    }
  }

  Future<void> _showMediaDetails(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    // الأصل لا نسخة الكاش: الحجم والمسار المعروضان يجب أن يخصّا
    // الملف الحقيقي على الجهاز.
    final file = await asset.originFile ?? await asset.file;
    final sizeBytes =
        file != null && await file.exists() ? await file.length() : null;
    // كشف موقع EXIF من ترويسة JPEG فقط (أول 256KB) دون فكّ الصورة.
    var hasGps = false;
    if (!isVideo && file != null) {
      try {
        final head = await file
            .openRead(0, 262144)
            .fold<List<int>>([], (acc, chunk) => acc..addAll(chunk));
        hasGps = jpegHasGps(Uint8List.fromList(head));
      } catch (e) {
        debugPrint('viewer gps check: $e');
      }
    }
    if (!mounted) return;

    String dateTimeLabel(DateTime d) => '${_dateLabel(d)} • ${_timeLabel(d)}';
    final w = asset.orientatedWidth;
    final h = asset.orientatedHeight;
    final aspect = aspectRatioLabel(w, h);
    final mp = megapixelsLabel(w, h);
    final dimensions = [
      '$w × $h',
      if (aspect != null) aspect,
      if (mp != null) mp,
    ].join(' • ');
    final created = asset.createDateTime;
    final modified = asset.modifiedDateTime;
    final album = asset.relativePath?.trim();

    void copyValue(String value) {
      Clipboard.setData(ClipboardData(text: value));
      _toast(l10n.galleryViewerInfoCopied);
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.82),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(l10n.galleryViewerInfoTitle,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 14),
                if (hasGps) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.location_on_outlined,
                            color: ThalabTheme.foxOrange, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(l10n.galleryViewerInfoLocationWarning,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                _InfoLine(
                  label: l10n.galleryViewerInfoName,
                  value: asset.title ?? '-',
                  copyLabel: l10n.galleryViewerInfoCopy,
                  onCopy: asset.title == null
                      ? null
                      : () => copyValue(asset.title!),
                ),
                _InfoLine(
                  label: l10n.galleryViewerInfoType,
                  value: isVideo
                      ? l10n.galleryViewerInfoTypeVideo
                      : l10n.galleryViewerInfoTypeImage,
                ),
                _InfoLine(
                    label: l10n.galleryViewerInfoDimensions, value: dimensions),
                if (sizeBytes != null)
                  _InfoLine(
                    label: l10n.galleryViewerInfoSize,
                    value: formatMediaBytes(sizeBytes, [
                      l10n.galleryViewerUnitByte,
                      l10n.galleryViewerUnitKilobyte,
                      l10n.galleryViewerUnitMegabyte,
                      l10n.galleryViewerUnitGigabyte,
                    ]),
                  ),
                if (isVideo)
                  _InfoLine(
                    label: l10n.galleryViewerInfoDuration,
                    value:
                        formatMediaDuration(Duration(seconds: asset.duration)),
                  ),
                _InfoLine(
                    label: l10n.galleryViewerInfoCreated,
                    value: dateTimeLabel(created)),
                if (modified.difference(created).abs() >
                    const Duration(minutes: 1))
                  _InfoLine(
                      label: l10n.galleryViewerInfoModified,
                      value: dateTimeLabel(modified)),
                if (album != null && album.isNotEmpty)
                  _InfoLine(label: l10n.galleryViewerInfoAlbum, value: album),
                if (file != null)
                  _InfoLine(
                    label: l10n.galleryViewerInfoPath,
                    value: file.path,
                    copyLabel: l10n.galleryViewerInfoCopy,
                    onCopy: () => copyValue(file.path),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEditor(AssetEntity asset) async {
    final file = await asset.file;
    if (file == null || !mounted) return;

    if (asset.type == AssetType.image) {
      final saved = await Navigator.push<AssetEntity?>(
        context,
        MaterialPageRoute(
          builder: (_) => ProPhotoEditorScreen(imageFile: file),
        ),
      );
      // النسخة المعدّلة تظهر فورًا في مكان الصورة، والأصل يبقى بجانبها
      if (saved != null && mounted) {
        _refresh(() => _items.insert(_currentIndex, saved));
      }
      return;
    } else if (asset.type == AssetType.video) {
      final saved = await Navigator.push<AssetEntity?>(
        context,
        MaterialPageRoute(
          builder: (_) => _ProVideoStudioScreen(videoFile: file),
        ),
      );
      if (saved != null && mounted) {
        _refresh(() => _items.insert(_currentIndex, saved));
      }
      return;
    }
    if (mounted) _refresh(() => _reloadToken++);
  }

  String _dateLabel(DateTime d) =>
      '${d.day} ${LocaleFormat.monthName(AppLocalizations.of(context), d.month)} ${d.year}';

  String _timeLabel(DateTime d) {
    final l10n = AppLocalizations.of(context);
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final suffix = d.hour < 12 ? l10n.commonAm : l10n.commonPm;
    return '$h:${d.minute.toString().padLeft(2, '0')} $suffix';
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _removeItem(String id) {
    final i = _items.indexWhere((a) => a.id == id);
    if (i < 0) return;
    if (_items.length == 1) {
      Navigator.pop(context);
      return;
    }
    _refresh(() {
      _items.removeAt(i);
      if (_currentIndex >= _items.length) _currentIndex = _items.length - 1;
    });
  }

  void _onPageTap() {
    if (_slideshow) {
      _stopSlideshow();
      return;
    }
    _refresh(() => _chromeVisible = !_chromeVisible);
  }

  void _startSlideshow() {
    _slideTimer?.cancel();
    _refresh(() {
      _slideshow = true;
      _chromeVisible = false;
    });
    _toast(AppLocalizations.of(context).galleryViewerSlideshowRunning);
    _slideTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final cur = _items[_currentIndex];
      if (cur.type == AssetType.video || _currentIndex + 1 >= _items.length) {
        _stopSlideshow();
        return;
      }
      _goToNext();
    });
  }

  void _stopSlideshow() {
    _slideTimer?.cancel();
    if (!mounted) return;
    _refresh(() {
      _slideshow = false;
      _chromeVisible = true;
    });
  }

  Future<void> _useAs(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _MediaViewerScreenState._toolsChannel.invokeMethod('useAs', {'id': asset.id, 'video': false});
    } on PlatformException catch (e) {
      _toast(e.message ?? l10n.galleryViewerUseAsFailed);
    }
  }

  Future<void> _openWith(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _MediaViewerScreenState._toolsChannel.invokeMethod(
          'openWith', {'id': asset.id, 'video': asset.type == AssetType.video});
    } on PlatformException catch (e) {
      _toast(e.message ?? l10n.galleryViewerOpenWithFailed);
    }
  }

  Future<void> _imageToPdf(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      _toast(l10n.galleryViewerPdfCreating);
      const maxSide = 2000;
      final w = asset.orientatedWidth;
      final h = asset.orientatedHeight;
      final longest = w > h ? w : h;
      final scale = longest > maxSide ? maxSide / longest : 1.0;
      final bytes = await asset.thumbnailDataWithSize(
        ThumbnailSize((w * scale).round().clamp(1, maxSide).toInt(),
            (h * scale).round().clamp(1, maxSide).toInt()),
        quality: 88,
      );
      if (bytes == null) {
        _toast(l10n.galleryViewerPdfReadFailed);
        return;
      }
      final pdf = pw.Document();
      final image = pw.MemoryImage(bytes);
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ));
      final saved = await savePdfToDevice(
        'Thalab_Image_${DateTime.now().millisecondsSinceEpoch}.pdf',
        await pdf.save(),
      );
      final file = saved.file;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(saved.inDownloads
              ? l10n.galleryViewerPdfSavedTo(file.path)
              : l10n.galleryViewerPdfSavedAppFolder),
          action: SnackBarAction(
            label: l10n.commonShare,
            textColor: ThalabTheme.foxOrange,
            onPressed: () => Share.shareXFiles([XFile(file.path)]),
          ),
        ));
    } catch (e) {
      _toast(l10n.galleryViewerPdfCreateFailed('$e'));
    }
  }

  Future<String?> _pickAlbumDir(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    // ألبوم مخفي كاملًا لا يظهر حتى كوجهة نقل/نسخ باسمه وعدده.
    final prefs = await SharedPreferences.getInstance();
    final privateAlbumIds =
        (prefs.getStringList(PrivateAlbumStore.albumIdsKey) ??
                const <String>[])
            .toSet();
    final paths = (await PhotoManager.getAssetPathList(type: RequestType.common))
        .where((p) => !p.isAll && !privateAlbumIds.contains(p.id))
        .toList();
    final choices = <_AlbumChoice>[];
    for (final p in paths) {
      try {
        final c = await p.assetCountAsync;
        if (c == 0) continue;
        final first = await p.getAssetListRange(start: 0, end: 1);
        var dir = first.isEmpty ? null : first.first.relativePath;
        dir ??= '${isVideo ? 'Movies' : 'Pictures'}/${p.name}';
        if (dir.endsWith('/')) dir = dir.substring(0, dir.length - 1);
        choices.add(_AlbumChoice(p.name, dir, c));
      } catch (e) { debugPrint('media_viewer_screen.dart: enumerate albums failed: $e'); }
    }
    if (!mounted) return null;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(l10n.galleryViewerPickAlbum,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: ThalabTheme.foxOrange,
                  child: Icon(Icons.add_rounded, color: ThalabTheme.onAccent),
                ),
                title: Text(l10n.galleryViewerNewAlbum,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                onTap: () => Navigator.pop(ctx, '__new__'),
              ),
              for (final c in choices)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF333333),
                    child: Icon(Icons.photo_album_rounded, color: Colors.white70),
                  ),
                  title: Text(c.name, style: const TextStyle(color: Colors.white)),
                  subtitle: Text('${c.count}', style: const TextStyle(color: Colors.white54)),
                  onTap: () => Navigator.pop(ctx, c.dir),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != '__new__') return picked;
    if (!mounted) return null;
    final ctrl = TextEditingController();
    String? name;
    try {
      name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(l10n.galleryViewerNewAlbumName,
            style: const TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(hintText: l10n.galleryViewerNewAlbumHint),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(l10n.galleryViewerCreate,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      );
    } finally {
      ctrl.dispose();
    }
    if (name == null || name.isEmpty) return null;
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return '${isVideo ? 'Movies' : 'Pictures'}/$safe';
  }

  Future<bool> _copyToDir(AssetEntity a, String dir) async {
    try {
      final isVideo = a.type == AssetType.video;
      var name = a.title ?? 'Thalab_${DateTime.now().millisecondsSinceEpoch}';
      if (!name.contains('.')) name += isVideo ? '.mp4' : '.jpg';
      if (isVideo) {
        final f = await a.originFile;
        if (f == null) return false;
        await PhotoManager.editor.saveVideo(f, title: name, relativePath: dir);
      } else {
        final bytes = await a.originBytes;
        if (bytes == null) return false;
        await PhotoManager.editor.saveImage(bytes, filename: name, title: name, relativePath: dir);
      }
      return true;
    } catch (e) {
      debugPrint('copyToDir: $e');
      return false;
    }
  }

  Future<void> _transfer(AssetEntity asset, {required bool move}) async {
    final l10n = AppLocalizations.of(context);
    final dir = await _pickAlbumDir(asset);
    if (dir == null || !mounted) return;
    _toast(move ? l10n.galleryViewerMoving : l10n.galleryViewerCopying);
    final ok = await _copyToDir(asset, dir);
    if (!ok) {
      _toast(l10n.galleryViewerTransferFailed);
      return;
    }
    if (move) {
      List<String> deleted = [];
      try {
        deleted = await PhotoManager.editor.deleteWithIds([asset.id]);
      } catch (e) { debugPrint('media_viewer_screen.dart: delete photo failed: $e'); }
      if (deleted.isNotEmpty) {
        _removeItem(asset.id);
        _toast(l10n.galleryViewerMovedTo(dir.split('/').last));
      } else {
        _toast(l10n.galleryViewerCopiedOriginalKept);
      }
    } else {
      _toast(l10n.galleryViewerCopiedTo(dir.split('/').last));
    }
    MediaEvents.bump();
  }
}
