part of 'media_viewer_screen.dart';

/// أفعال المشاهد: مفضلة، مشاركة، حذف، تنقّل، استخدام، نقل — اتقصّت زي ما هي.
extension _MediaViewerActions on _MediaViewerScreenState {
  Future<void> _toggleFavorite(AssetEntity asset) async {
    Haptics.selectionClick();
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('viewer favorite: $e');
      if (mounted) {
        _toast(AppLocalizations.of(context).galleryViewerTransferFailed);
      }
      return;
    }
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
      backgroundColor: GallerySunny.night,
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
                  backgroundColor: GallerySunny.nightSoft,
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
                      ? GallerySunny.orange
                      : GallerySunny.nightCard,
                  child: Icon(Icons.shield_outlined,
                      color: safeAvailable ? GallerySunny.ink : Colors.white54),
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
    try {
      final file = await asset.originFile ?? await asset.file;
      if (file == null) {
        if (mounted) {
          _toast(AppLocalizations.of(context).galleryViewerShareFailed);
        }
        return;
      }
      await Share.shareXFiles([XFile(file.path)]);
    } catch (e) {
      debugPrint('viewer share original: $e');
      if (mounted) {
        _toast(AppLocalizations.of(context).galleryViewerShareFailed);
      }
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
        backgroundColor: GallerySunny.night,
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
                    color: GallerySunny.ember, fontWeight: FontWeight.bold)),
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

    Future<void> copyValue(String value) async {
      try {
        await Clipboard.setData(ClipboardData(text: value));
        _toast(l10n.galleryViewerInfoCopied);
      } catch (e) {
        debugPrint('viewer info copy: $e');
        _toast(l10n.galleryViewerTransferFailed);
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: GallerySunny.card(context),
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
                      color: GallerySunny.orange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.location_on_outlined,
                            color: GallerySunny.orange, size: 20),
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
    final l10n = AppLocalizations.of(context);
    try {
      final file = await asset.originFile ?? await asset.file;
      if (!mounted) return;
      if (file == null) {
        _toast(asset.type == AssetType.video
            ? l10n.videoStudioOpenFailed
            : l10n.editorLoadFailed);
        return;
      }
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
    } catch (e) {
      debugPrint('viewer open editor: $e');
      if (mounted) {
        _toast(asset.type == AssetType.video
            ? l10n.videoStudioOpenFailed
            : l10n.editorLoadFailed);
      }
    }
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
    if (_chromeVisible) {
      _chromeTimer?.cancel();
      _refresh(() => _chromeVisible = false);
    } else {
      _showChrome();
    }
  }

  void _startSlideshow() {
    _slideTimer?.cancel();
    // لا صور أصلًا: لا نبدأ عرضًا فارغًا.
    if (!_items.any((a) => a.type == AssetType.image)) {
      _toast(AppLocalizations.of(context).galleryViewerTransferFailed);
      return;
    }
    _chromeTimer?.cancel();
    _refresh(() {
      _slideshow = true;
      _chromeVisible = false;
    });
    ScreenAwake.apply(true);
    _toast(AppLocalizations.of(context).galleryViewerSlideshowRunning);
    _slideTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || _items.isEmpty) {
        _stopSlideshow(announce: true);
        return;
      }
      // الصورة التالية مع تخطي الفيديوهات، والدوران لبداية القائمة
      // بدل التوقف عند آخر عنصر.
      for (var step = 1; step <= _items.length; step++) {
        final idx = (_currentIndex + step) % _items.length;
        if (_items[idx].type == AssetType.image) {
          if (idx == _currentIndex) {
            // صورة وحيدة: العرض انتهى فعليًا.
            _stopSlideshow(announce: true);
          } else {
            _pageController.animateToPage(
              idx,
              duration: ThalabMotion.effective(
                  context, const Duration(milliseconds: 280)),
              curve: ThalabMotion.enter,
            );
          }
          return;
        }
      }
      _stopSlideshow(announce: true);
    });
  }

  void _stopSlideshow({bool announce = false}) {
    _slideTimer?.cancel();
    ScreenAwake.apply(false);
    if (!mounted) return;
    final wasRunning = _slideshow;
    _refresh(() {
      _slideshow = false;
      _chromeVisible = true;
    });
    _scheduleChromeHide();
    if (announce && wasRunning) {
      // لا مفتاح «انتهى العرض» في ARB: نعيد رسالة العرض نفسها
      // كإشارة إغلاق بدل اختراع نص غير موطّن.
      _toast(AppLocalizations.of(context).galleryViewerSlideshow);
    }
  }

  /// إخفاء/إظهار العنصر الحالي في «ألبومي الخاص» من العارض نفسه،
  /// بنفس صدق المعرض: أول إخفاء يحتاج مصادقة ناجحة حتى لا تُحبس
  /// العناصر بلا وسيلة فتح، والتأكيد يشرح أنه إخفاء لا تشفير.
  Future<void> _togglePrivateHidden(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final prefs = await SharedPreferences.getInstance();
    var data = PrivateAlbumStore.decode(
      prefs.getStringList(PrivateAlbumStore.assetIdsKey),
      prefs.getStringList(PrivateAlbumStore.albumIdsKey),
    );
    if (!mounted) return;
    if (data.assetIds.contains(asset.id)) {
      data = data.copyWith(
        assetIds: {...data.assetIds}..remove(asset.id),
      );
      await PrivateAlbumStore.save(data);
      if (!mounted) return;
      _refresh(() => _privateAssetIds = data.assetIds);
      MediaEvents.bump();
      _toast(l10n.privateAlbumUnhiddenCount(1));
      return;
    }
    if (data.isEmpty) {
      final ok = await authenticatePrivateAlbum(
        reason: l10n.privateAlbumAuthReason,
      );
      if (!mounted) return;
      if (!ok) {
        _toast(l10n.privateAlbumUnlockFailed);
        return;
      }
    } else if (!await privateAlbumGateAvailable()) {
      if (mounted) _toast(l10n.privateAlbumGateUnavailable);
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GallerySunny.night,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.privateAlbumHideConfirmTitle,
          style:
              const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
        ),
        content: Text(
          l10n.privateAlbumHideConfirmBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.privateAlbumHideAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    data = data.copyWith(assetIds: {...data.assetIds, asset.id});
    await PrivateAlbumStore.save(data);
    if (!mounted) return;
    _refresh(() => _privateAssetIds = data.assetIds);
    MediaEvents.bump();
    _toast(l10n.privateAlbumHiddenCount(1));
  }

  Future<void> _useAs(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _MediaViewerScreenState._toolsChannel
          .invokeMethod('useAs', {'id': asset.id, 'video': false});
    } catch (e) {
      debugPrint('viewer useAs: $e');
      _toast(l10n.galleryViewerUseAsFailed);
    }
  }

  Future<void> _openWith(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _MediaViewerScreenState._toolsChannel.invokeMethod(
          'openWith', {'id': asset.id, 'video': asset.type == AssetType.video});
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
        // اتجاه الصفحة يتبع الصورة: العريضة على A4 أفقي لا مضغوطة
        // في عمودي.
        pageFormat: w > h ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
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
            textColor: GallerySunny.orange,
            onPressed: () => Share.shareXFiles([XFile(file.path)]),
          ),
        ));
    } catch (e) {
      debugPrint('viewer pdf: $e');
      _toast(l10n.galleryViewerTransferFailed);
    }
  }

  Future<_AlbumChoice?> _pickAlbumDir(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    // ألبوم مخفي كاملًا لا يظهر حتى كوجهة نقل/نسخ باسمه وعدده.
    final prefs = await SharedPreferences.getInstance();
    final privateAlbumIds =
        (prefs.getStringList(PrivateAlbumStore.albumIdsKey) ?? const <String>[])
            .toSet();
    final paths =
        (await PhotoManager.getAssetPathList(type: RequestType.common))
            .where((p) => !p.isAll && !privateAlbumIds.contains(p.id))
            .toList();
    final currentDir = asset.relativePath == null
        ? null
        : VideoStudioLogic.normalizeAlbumDir(asset.relativePath!,
            isVideo: isVideo);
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
        choices.add(_AlbumChoice(p.name, dir, c,
            isCurrent: currentDir != null && dir == currentDir, path: p));
      } catch (e) {
        debugPrint('media_viewer_screen.dart: enumerate albums failed: $e');
      }
    }
    if (!mounted) return null;
    final picked = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: GallerySunny.night,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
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
                  backgroundColor: GallerySunny.orange,
                  child: Icon(Icons.add_rounded, color: GallerySunny.ink),
                ),
                title: Text(l10n.galleryViewerNewAlbum,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                onTap: () => Navigator.pop(ctx, '__new__'),
              ),
              for (final c in choices)
                ListTile(
                  // ألبوم الملف الحالي معطّل: النقل/النسخ إليه لا معنى له.
                  enabled: !c.isCurrent,
                  leading: CircleAvatar(
                    backgroundColor: GallerySunny.nightSoft,
                    child: Icon(Icons.photo_album_rounded,
                        color: c.isCurrent ? Colors.white38 : Colors.white70),
                  ),
                  title: Text(c.name,
                      style: TextStyle(
                          color: c.isCurrent ? Colors.white38 : Colors.white)),
                  // مسار الوجهة الفعلي + العدد (يشمل 0 للفارغ).
                  subtitle: Text('${c.dir} • ${c.count}',
                      style: const TextStyle(color: Colors.white54)),
                  trailing: c.isCurrent
                      ? const Icon(Icons.check_rounded,
                          color: Colors.white38, size: 20)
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
              backgroundColor: GallerySunny.night,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22)),
              title: Text(l10n.galleryViewerNewAlbumName,
                  style: const TextStyle(color: Colors.white)),
              content: TextField(
                controller: ctrl,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                    hintText: l10n.galleryViewerNewAlbumHint, errorText: error),
                onChanged: (_) {
                  if (error != null) setDlg(() => error = null);
                },
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(l10n.commonCancel)),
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
                  child: Text(l10n.galleryViewerCreate,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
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
        isVideo: isVideo);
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
          final existing =
              await path.getAssetListRange(start: 0, end: dest.count);
          name = VideoStudioLogic.uniqueFileName(
              name, existing.map((e) => e.title).whereType<String>().toSet());
        } catch (e) {
          debugPrint('copyToDir collision check: $e');
        }
      }
      if (isVideo) {
        final f = await a.originFile ?? await a.file;
        if (f == null) return null;
        return await PhotoManager.editor
            .saveVideo(f, title: name, relativePath: dest.dir);
      }
      final f = await a.originFile ?? await a.file;
      if (f != null) {
        return await PhotoManager.editor
            .saveImageWithPath(f.path, title: name, relativePath: dest.dir);
      }
      final bytes = await a.originBytes;
      if (bytes == null) return null;
      return await PhotoManager.editor.saveImage(bytes,
          filename: name, title: name, relativePath: dest.dir);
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
                'gallery_favorite_ids', _favoriteIds.toList());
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
