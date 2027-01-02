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
    final wasFavorite = _favoriteIds.contains(asset.id);
    _refresh(() {
      if (wasFavorite) {
        _favoriteIds.remove(asset.id);
      } else {
        _favoriteIds.add(asset.id);
      }
    });
    // كتابة فاشلة كانت تترك الواجهة تعرض حالة لم تُحفظ؛ تُراجَع
    // الحالة ويُقال للمستخدم بدل نجاح صامت كاذب.
    bool saved;
    try {
      saved = await prefs.setStringList(
        'gallery_favorite_ids',
        _favoriteIds.toList(),
      );
    } catch (e) {
      debugPrint('viewer favorite save: $e');
      saved = false;
    }
    if (!saved && mounted) {
      _refresh(() {
        if (wasFavorite) {
          _favoriteIds.add(asset.id);
        } else {
          _favoriteIds.remove(asset.id);
        }
      });
      _toast(AppLocalizations.of(context).galleryViewerTransferFailed);
    }
  }

  Future<void> _shareCurrent(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final isVideo = asset.type == AssetType.video;
    final isGif = !isVideo && isAnimatedImageName(asset.title);
    final safeAvailable = !isVideo && !isGif;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: ThalabPalette.night,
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
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: ThalabPalette.nightSoft,
                  child: Icon(Icons.share_outlined, color: Colors.white70),
                ),
                title: Text(
                  l10n.galleryViewerShareOriginal,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  l10n.galleryViewerShareOriginalSub,
                  style: const TextStyle(color: Colors.white54),
                ),
                onTap: () => Navigator.pop(ctx, 'original'),
              ),
              ListTile(
                enabled: safeAvailable,
                leading: CircleAvatar(
                  backgroundColor: safeAvailable
                      ? ThalabPalette.accent(context)
                      : ThalabPalette.nightCard,
                  child: Icon(
                    Icons.shield_outlined,
                    color: safeAvailable ? ThalabPalette.ink : Colors.white54,
                  ),
                ),
                title: Text(
                  l10n.galleryViewerShareSafe,
                  style: TextStyle(
                    color: safeAvailable ? Colors.white : Colors.white54,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
    // فحص قبل جلب البايتات (GAL-10): الأبعاد وحجم الملف والنوع من
    // البيانات الوصفية وحدها، فلا تُحمَّل صورة فوق السقف كاملة
    // ثم تُرفض. فشل قراءة الحجم لا يمنع وحده — طول الملف الفعلي
    // يُفحص قبل قراءته أدناه.
    int? fileSizeBytes;
    try {
      fileSizeBytes = await asset.fileSize;
    } catch (e) {
      debugPrint('viewer safe share size: $e');
    }
    if (!mounted) return;
    final preflight = safeSharePreflight(
      width: asset.width,
      height: asset.height,
      fileSizeBytes: fileSizeBytes,
      mimeType: asset.mimeType,
      title: asset.title,
    );
    if (preflight.block == SafeShareBlock.tooLarge) {
      _toast(l10n.galleryViewerShareSafeTooLarge);
      return;
    }
    if (preflight.block == SafeShareBlock.animated) {
      _toast(l10n.galleryViewerShareSafeUnavailableGif);
      return;
    }
    _toast(l10n.galleryViewerSharePreparing);
    File? temp;
    try {
      final Uint8List? bytes;
      if (preflight.needsSystemDecode) {
        // HEIC/HEIF/AVIF لا تفكّها حزمة image: النظام يفكّها JPEG
        // بالحجم الكامل، ثم نزع البيانات بإعادة الترميز كالمعتاد —
        // فلا يخرج الأصل ولا موقعه. جودة 95 قرب الأصل.
        bytes = await asset.thumbnailDataWithOption(
          ThumbnailOption(
            size: ThumbnailSize(asset.width, asset.height),
            format: ThumbnailFormat.jpeg,
            quality: 95,
          ),
        );
      } else {
        // ملف النظام أولًا: طوله يُفحص قبل قراءة بايت واحد، بدل
        // originBytes التي تجلب الكل عبر المنصة قبل أي فحص.
        final file = await asset.originFile ?? await asset.file;
        if (file != null) {
          if (await file.length() > kSafeShareMaxBytes) {
            if (mounted) _toast(l10n.galleryViewerShareSafeTooLarge);
            return;
          }
          bytes = await file.readAsBytes();
        } else {
          // لا ملف نظامي: الجلب عبر المنصة آخر حل، والسقف المسبق
          // من حجم البيانات الوصفية حكم عليه قبل الوصول هنا.
          bytes = await asset.originBytes;
        }
      }
      if (bytes == null || bytes.length > kSafeShareMaxBytes) {
        throw StateError('no safe-share bytes within cap');
      }
      final safe = await compute(stripImageMetadataIsolate, bytes);
      if (safe == null) throw StateError('strip failed');
      final dir = await getTemporaryDirectory();
      temp = File(
        '${dir.path}/${safeShareFileName(asset.title, safe.extension)}',
      );
      await temp.writeAsBytes(safe.bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await Share.shareXFiles([XFile(temp.path, mimeType: safe.mimeType)]);
    } catch (e) {
      debugPrint('viewer safe share: $e');
      if (mounted) _toast(l10n.galleryViewerShareSafeFailed);
    } finally {
      try {
        if (temp != null && await temp.exists()) await temp.delete();
      } catch (_) {}
    }
  }

  /// حذف العنصر الحالي بنفس مسار المعرض الموحّد (GAL-17): نقل لسلة
  /// نظام أندرويد قابل للاستعادة أو حذف نهائي صريح، وبنفس التنظيف —
  /// لا حذف نهائي مباشر من العارض ولا تنظيف ناقص.
  Future<void> _deleteCurrent(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    // نفس بوابة المعرض (GAL-16): السلة من API 30 فقط، وتحت
    // ذلك أو عند جهل SDK يُخفى الخيار بدل وعد بنقل يفشل حتمًا.
    final showTrash = galleryTrashSupported(
      isAndroid: Platform.isAndroid,
      sdkInt: Platform.isAndroid ? await galleryAndroidSdkInt() : null,
    );
    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ThalabPalette.night,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.galleryViewerDeleteTitle,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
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
                  style: const TextStyle(
                    color: Colors.white54,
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
                color: ThalabPalette.accentReadable(ctx),
              ),
              label: Text(
                l10n.galleryTrashDeleteForever,
                style: TextStyle(color: ThalabPalette.accentReadable(ctx)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.galleryDeleteForeverHint,
                style: const TextStyle(
                  color: Colors.white54,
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
      await _moveCurrentToTrash(asset);
    } else {
      await _deleteCurrentForever(asset);
    }
  }

  Future<void> _deleteCurrentForever(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    List<String> deleted = [];
    try {
      deleted = await PhotoManager.editor.deleteWithIds([asset.id]);
    } catch (e) {
      debugPrint('viewer delete: $e');
    }
    if (!mounted) return;
    if (!deleted.contains(asset.id)) {
      _toast(l10n.galleryViewerDeleteFailed);
      return;
    }
    // تنظيف مشترك مع المعرض وشاشة السلة: مصغّرات ووسوم ومفضلة —
    // قبل إزالة العنصر، فلا يضيع لو كان آخر عنصر في العارض.
    await cleanupDeletedForever([asset.id]);
    if (!mounted) return;
    _refresh(() => _favoriteIds.remove(asset.id));
    _toast(l10n.galleryDeletedDone(1));
    MediaEvents.bump();
    _removeItem(asset.id);
  }

  Future<void> _moveCurrentToTrash(AssetEntity asset) async {
    final l10n = AppLocalizations.of(context);
    final BulkOutcome outcome;
    try {
      // GAL-15: نفس سجل المعلّق المشترك مع المعرض — مكتوب قبل طلب
      // النظام ومحسوم بعده حتى لو غادر العارض أثناء الحوار.
      outcome = await moveAssetsToTrashWithJournal(
        items: [asset],
        moveToTrash: PhotoManager.editor.android.moveToTrash,
      );
    } on TrashJournalWriteException catch (e) {
      debugPrint('viewer moveToTrash journal: $e');
      if (mounted) _toast(l10n.galleryTrashedNone);
      return;
    } catch (e) {
      debugPrint('viewer moveToTrash: $e');
      if (mounted) _toast(l10n.galleryTrashUnsupported);
      return;
    }
    if (!mounted) return;
    if (!outcome.doneIds.contains(asset.id)) {
      _toast(l10n.galleryTrashedNone);
      return;
    }
    // مصغّرات المنقول للسلة لا تبقى في كاش الذاكرة/القرص، والوسوم
    // والمفضلة تبقى حتى الحذف النهائي: الاستعادة تعيده كما كان.
    ThumbCache.instance.invalidate(asset.id);
    if (!mounted) return;
    _toast(l10n.galleryTrashedDone(1));
    MediaEvents.bump();
    _removeItem(asset.id);
  }

  void _goToNext() {
    if (_currentIndex + 1 < _items.length) {
      _pageController.nextPage(
        duration: ThalabMotion.effective(
          context,
          const Duration(milliseconds: 280),
        ),
        curve: ThalabMotion.enter,
      );
    }
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      _pageController.previousPage(
        duration: ThalabMotion.effective(
          context,
          const Duration(milliseconds: 280),
        ),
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
    final sizeBytes = file != null && await file.exists()
        ? await file.length()
        : null;
    // كشف موقع EXIF من الترويسة فقط (أول 256KB، JPEG/PNG/WebP)
    // دون فكّ الصورة.
    var hasGps = false;
    if (!isVideo && file != null) {
      try {
        final head = await file
            .openRead(0, 262144)
            .fold<List<int>>([], (acc, chunk) => acc..addAll(chunk));
        hasGps = imageHeadHasGps(Uint8List.fromList(head));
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
      backgroundColor: ThalabPalette.card(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.galleryViewerInfoTitle,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (hasGps) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ThalabPalette.accent(context)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: ThalabPalette.accent(context),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.galleryViewerInfoLocationWarning,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
                  label: l10n.galleryViewerInfoDimensions,
                  value: dimensions,
                ),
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
                    value: formatMediaDuration(
                      Duration(seconds: asset.duration),
                    ),
                  ),
                _InfoLine(
                  label: l10n.galleryViewerInfoCreated,
                  value: dateTimeLabel(created),
                ),
                if (modified.difference(created).abs() >
                    const Duration(minutes: 1))
                  _InfoLine(
                    label: l10n.galleryViewerInfoModified,
                    value: dateTimeLabel(modified),
                  ),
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
        _toast(
          asset.type == AssetType.video
              ? l10n.videoStudioOpenFailed
              : l10n.editorLoadFailed,
        );
        return;
      }
      if (asset.type == AssetType.image) {
        final saved = await Navigator.push<AssetEntity?>(
          context,
          ThalabPageRoute(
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
          ThalabPageRoute(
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
        _toast(
          asset.type == AssetType.video
              ? l10n.videoStudioOpenFailed
              : l10n.editorLoadFailed,
        );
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
    _armSlideTimer();
  }

  /// تسليح مؤقت التقديم وحده، ليتوقف في الخلفية ويستأنف عند
  /// العودة بلا إعادة بدء العرض ولا رسالة جديدة.
  void _armSlideTimer() {
    _slideTimer?.cancel();
    _slideTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || _items.isEmpty) {
        _stopSlideshow(announce: true);
        return;
      }
      // ورقة/شاشة فوق العارض: لا تقديم خلفها، والعرض يستأنف
      // من الصورة نفسها عند إغلاقها.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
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
                context,
                const Duration(milliseconds: 280),
              ),
              curve: ThalabMotion.enter,
            );
          }
          return;
        }
      }
      _stopSlideshow(announce: true);
    });
  }

  /// الخلفية: المؤقت واليقظة يقفان والعرض يبقى «جارٍ» منطقيًا،
  /// فلا تقديم صور ولا علم يقظة بلا مشاهدة.
  void _suspendSlideshow() {
    if (!_slideshow) return;
    _slideTimer?.cancel();
    _slideTimer = null;
    ScreenAwake.apply(false);
  }

  void _resumeSlideshow() {
    if (!_slideshow || !mounted) return;
    ScreenAwake.apply(true);
    _armSlideTimer();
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
}
