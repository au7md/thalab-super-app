part of 'media_viewer_screen.dart';

/// واجهة المشاهد: الأزرار، القائمة، الشريط العلوي والسفلي — اتقصّت زي ما هي.
extension _MediaViewerChrome on _MediaViewerScreenState {
  Widget _circleBtn(
    IconData icon,
    VoidCallback? onTap, {
    required String label,
    double size = 50,
    Color color = Colors.white,
  }) {
    // هدف لمس لا يقل عن 48 مهما طلب المستدعي، وصبغة عائمة كثيفة
    // حتى يبقى الأبيض مقروءًا فوق صورة فاتحة (طبقة وظيفية فقط).
    final effectiveSize = size < ThalabTouch.min ? ThalabTouch.min : size;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.black.withValues(alpha: 0.62),
          shape: const CircleBorder(side: BorderSide(color: Colors.white12)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: effectiveSize,
              height: effectiveSize,
              child: Icon(icon, color: color, size: 24),
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    IconData icon,
    String text, {
    Color? color,
  }) {
    return PopupMenuItem<String>(
      value: value,
      height: 50,
      child: Row(
        children: [
          Icon(icon, color: color ?? Colors.white70, size: 21),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              softWrap: true,
              style: TextStyle(
                color: color ?? Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onMenu(String val, AssetEntity a) {
    // حارس إعادة دخول + مؤشر فوري عبر _runGuarded، وتعليق صوت
    // الفيديو طوال أي ورقة/حوار/تطبيق خارجي تفتحه القائمة.
    _runGuarded(() async {
      try {
        switch (val) {
          case 'copyAlbum':
            await _withVideoSuspended(() => _transfer(a, move: false));
            break;
          case 'moveAlbum':
            await _withVideoSuspended(() => _transfer(a, move: true));
            break;
          case 'pdf':
            await _withVideoSuspended(() => _imageToPdf(a));
            break;
          case 'openWith':
            await _withVideoSuspended(() => _openWith(a));
            break;
          case 'slideshow':
            _startSlideshow();
            break;
          case 'copyName':
            final name = a.title?.trim();
            if (name == null || name.isEmpty) {
              _toast(AppLocalizations.of(context).galleryViewerTransferFailed);
              break;
            }
            await Clipboard.setData(ClipboardData(text: name));
            if (mounted) {
              _toast(AppLocalizations.of(context).galleryViewerFileNameCopied);
            }
            break;
        }
      } finally {
        _setMenuSuspendingVideo(false);
      }
    });
  }

  Widget _topBar(AssetEntity a) {
    final l10n = AppLocalizations.of(context);
    final dt = a.createDateTime;
    final isImage = a.type == AssetType.image;
    return Container(
      padding: EdgeInsets.fromLTRB(
        14,
        MediaQuery.of(context).padding.top + 8,
        14,
        22,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xE6000000), Color(0x00000000)],
        ),
      ),
      child: Row(
        children: [
          _circleBtn(
            Icons.arrow_back_rounded,
            () => Navigator.maybePop(context),
            label: l10n.commonBack,
            size: 44,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _dateLabel(dt),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_timeLabel(dt)}  •  ${l10n.galleryViewerCounter(_safeIndex(_currentIndex) + 1, _items.length)}',
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          // ترس إعدادات المشغل بجانب الثلاث شرط بنفس الحجم
          // والمحاذاة (طلب أحمد بعد #104)، للفيديو الحالي فقط؛
          // الصور بلا ترس لأن لا مشغل لها.
          if (!isImage &&
              _videoSettingsOpener != null &&
              _videoSettingsAssetId == a.id) ...[
            _circleBtn(
              Icons.settings_rounded,
              _busy
                  ? null
                  : () {
                      _showChrome();
                      _videoSettingsOpener!();
                    },
              label: l10n.commonSettings,
              size: 48,
            ),
            const SizedBox(width: 10),
          ],
          PopupMenuButton<String>(
            tooltip: l10n.galleryViewerMore,
            offset: const Offset(0, 52),
            color: ThalabPalette.nightCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            enabled: !_busy,
            onOpened: () => _setMenuSuspendingVideo(true),
            onCanceled: () => _setMenuSuspendingVideo(false),
            onSelected: (v) => _onMenu(v, a),
            child: Container(
              width: ThalabTouch.min,
              height: ThalabTouch.min,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.62),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white12),
              ),
              child: const Icon(Icons.more_vert_rounded, color: Colors.white),
            ),
            // خيارات متصلة بلا عناوين تقسيم ولا فواصل: الكارت أقصر
            // وأوضح. «تحويل إلى PDF» و«عرض الشرائح» للصور فقط؛
            // خيارات تشغيل الفيديو من ترس الشريط العلوي بجانبها.
            itemBuilder: (_) => [
              _menuItem(
                'copyAlbum',
                Icons.folder_copy_outlined,
                l10n.galleryViewerCopyToAlbum,
              ),
              _menuItem(
                'moveAlbum',
                Icons.drive_file_move_outline,
                l10n.galleryViewerMoveToAlbum,
              ),
              if (isImage)
                _menuItem(
                  'pdf',
                  Icons.picture_as_pdf_outlined,
                  l10n.galleryConvertToPdf,
                ),
              if (isImage)
                _menuItem(
                  'slideshow',
                  Icons.slideshow_rounded,
                  l10n.galleryViewerSlideshow,
                ),
              _menuItem(
                'openWith',
                Icons.open_in_new_rounded,
                l10n.galleryViewerOpenWith,
              ),
              _menuItem(
                'copyName',
                Icons.content_copy_rounded,
                l10n.galleryViewerCopyFileName,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(AssetEntity a, bool isFav) {
    final l10n = AppLocalizations.of(context);
    final isVideo = a.type == AssetType.video;
    return Container(
      key: const ValueKey('viewer-fixed-bottom-row'),
      padding: EdgeInsets.fromLTRB(
        16,
        18,
        16,
        14 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: isVideo ? 0.0 : 0.72),
          ],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _circleBtn(
            Icons.share_outlined,
            _busy
                ? null
                : () => _runGuarded(
                    () => _withVideoSuspended(() => _shareCurrent(a)),
                  ),
            label: l10n.galleryViewerShare,
            size: 52,
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.68),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  iconSize: 25,
                  tooltip: isFav
                      ? l10n.galleryViewerFavoriteRemove
                      : l10n.galleryViewerFavoriteAdd,
                  icon: Icon(
                    isFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFav
                        ? ThalabPalette.accentReadable(context)
                        : Colors.white,
                  ),
                  onPressed: () => _toggleFavorite(a),
                ),
                const SizedBox(width: 4),
                IconButton(
                  iconSize: 25,
                  tooltip: isVideo
                      ? l10n.galleryViewerEditVideo
                      : l10n.galleryViewerEditPhoto,
                  icon: Icon(
                    isVideo ? Icons.content_cut_rounded : Icons.edit_outlined,
                    color: Colors.white,
                  ),
                  onPressed: _busy
                      ? null
                      : () => _runGuarded(
                          () => _withVideoSuspended(() => _openEditor(a)),
                        ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  iconSize: 25,
                  tooltip: l10n.commonDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.white,
                  ),
                  onPressed: _busy
                      ? null
                      : () => _runGuarded(
                          () => _withVideoSuspended(() => _deleteCurrent(a)),
                        ),
                ),
              ],
            ),
          ),
          _circleBtn(
            Icons.info_outline_rounded,
            _busy
                ? null
                : () => _runGuarded(
                    () => _withVideoSuspended(() => _showMediaDetails(a)),
                  ),
            label: l10n.galleryViewerInfoTitle,
            size: 52,
          ),
        ],
      ),
    );
  }
}
