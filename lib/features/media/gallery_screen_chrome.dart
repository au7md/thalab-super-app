part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenChrome on _GalleryScreenState {
  void _startSearch() {
    _refresh(() => _searching = true);
    // بحث «ألبومي الخاص» المفتوح داخل عناصره المحلولة فقط.
    if (!_inPrivateCategory) _loadEverything();
  }

  void _stopSearch() {
    _refresh(() {
      _searching = false;
      _query = '';
      _filter = const GalleryFilter();
      _searchCtrl.clear();
    });
  }

  void _setFilter(GalleryFilter f) {
    Haptics.selectionClick();
    _refresh(() => _filter = f);
    if (f.isActive) _loadEverything(); // الفلترة تحتاج كل العناصر
  }

  Future<void> _setColumns(int n, {bool force = false}) async {
    final v = n.clamp(2, 6).toInt();
    if (v == _gridColumns && !force) return;
    _refresh(() => _gridColumns = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gallery_grid_cols', v);
  }

  Future<void> _setGrouping(GalleryGrouping v) async {
    if (v == _grouping) return;
    _refresh(() => _grouping = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gallery_grouping', v.index);
  }

  Future<void> _setAlbumSort(GalleryAlbumSort v) async {
    if (v == _albumSort) return;
    _refresh(() => _albumSort = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gallery_album_sort', v.index);
  }

  String _groupLabel(GalleryDateGroup g) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    return switch (g.kind) {
      GalleryGroupKind.today => l10n.galleryDateToday,
      GalleryGroupKind.yesterday => l10n.galleryDateYesterday,
      GalleryGroupKind.dayBeforeYesterday => l10n.galleryDateDayBeforeYesterday,
      GalleryGroupKind.recentWeekday => '${galleryWeekdayName(l10n, g.anchor)} '
          '${galleryDayMonthLabel(l10n, g.anchor, now: now)}',
      GalleryGroupKind.date => galleryDayMonthLabel(l10n, g.anchor, now: now),
      GalleryGroupKind.thisMonth => l10n.galleryDateThisMonth,
      GalleryGroupKind.lastMonth => l10n.galleryDateLastMonth,
      GalleryGroupKind.month => galleryMonthYearLabel(l10n, g.anchor),
    };
  }

  double _pinchDistance() {
    final pts = _pointers.values.toList();
    return (pts[0] - pts[1]).distance;
  }

  void _onPointerDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) {
      _pinchStartDist = _pinchDistance();
      _pinchStartCols = _gridColumns;
      _refresh(() => _pinching = true);
    }
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2 &&
        _pinchStartDist != null &&
        _pinchStartDist! > 10) {
      final ratio = _pinchDistance() / _pinchStartDist!;
      final target = (_pinchStartCols / ratio).round().clamp(2, 6).toInt();
      if (target != _gridColumns) {
        Haptics.selectionClick();
        _refresh(() => _gridColumns = target);
      }
    }
  }

  void _onPointerEnd(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2 && _pinching) {
      _pinchStartDist = null;
      _refresh(() => _pinching = false);
      // الأعمدة تغيّرت حيًا أثناء القرص، فالحفظ يجب أن يُفرض وإلا
      // ردّه شرط التساوي في _setColumns وضاع عند أول تحميل تالٍ.
      _setColumns(_gridColumns, force: true);
    }
  }

  String _formatBytes(int bytes) {
    final l10n = AppLocalizations.of(context);
    return formatMediaBytes(bytes, [
      l10n.galleryViewerUnitByte,
      l10n.galleryViewerUnitKilobyte,
      l10n.galleryViewerUnitMegabyte,
      l10n.galleryViewerUnitGigabyte,
    ]);
  }

  String _yearsAgoLabel(int years) {
    final l10n = AppLocalizations.of(context);
    return switch (years) {
      1 => l10n.galleryMemoryYearsAgoOne,
      2 => l10n.galleryMemoryYearsAgoTwo,
      _ => l10n.galleryMemoryYearsAgoMany('$years'),
    };
  }

  Widget _limitedBanner() {
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: GallerySunny.gold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GallerySunny.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded,
              color:
                  thalabReadableOnSurface(GallerySunny.gold, isDark: _isDark),
              size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(l10n.galleryLimitedAccess,
                style: const TextStyle(fontSize: 12.5, height: 1.4)),
          ),
          TextButton(
            onPressed: () async {
              await PhotoManager.presentLimited();
              _loadAssets(silent: true);
            },
            child: Text(l10n.galleryManageAccess,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _statsCard() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: GallerySunnyEntrance(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            // بطل مشمس موحّد: برتقالي ← خوخي، والنص فوقه حبر
            // (5.91:1 و7.19:1) لا أبيض.
            gradient: const LinearGradient(
              colors: [GallerySunny.orange, GallerySunny.peach],
              begin: AlignmentDirectional.topEnd,
              end: AlignmentDirectional.bottomStart,
            ),
            borderRadius: BorderRadius.circular(25),
            border:
                Border.all(color: GallerySunny.ember.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: GallerySunny.orange.withValues(alpha: 0.30),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              const FoxMascot(size: 46, mood: FoxMood.camera),
              _MiniStatChip(
                icon: Icons.photo_rounded,
                label: l10n.galleryCategoryPhotos,
                count:
                    '${_imageTotal - _privateAssets.where((a) => a.type == AssetType.image).length}',
                onTap: () => _goCategory(1),
              ),
              Container(
                  width: 1,
                  height: 22,
                  color: GallerySunny.ink.withValues(alpha: 0.35)),
              _MiniStatChip(
                icon: Icons.videocam_rounded,
                label: l10n.galleryStatVideo,
                count:
                    '${_videoTotal - _privateAssets.where((a) => a.type == AssetType.video).length}',
                onTap: () => _goCategory(2),
              ),
              Container(
                  width: 1,
                  height: 22,
                  color: GallerySunny.ink.withValues(alpha: 0.35)),
              _MiniStatChip(
                icon: Icons.favorite_rounded,
                label: l10n.galleryCategoryFavorites,
                count: '${_favoriteIds.where((id) => !_isHidden(id)).length}',
                onTap: () => _goCategory(4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
