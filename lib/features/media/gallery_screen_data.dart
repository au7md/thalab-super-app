part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenData on _GalleryScreenState {
  void _onSavedAsset(AssetEntity asset) {
    if (_disposed || !mounted) return;
    _recentSaves[asset.id] = DateTime.now();
    if (_allAssets.any((a) => a.id == asset.id)) return;
    _refresh(() {
      _allAssets = [asset, ..._allAssets];
      _allTotal += 1;
      if (asset.type == AssetType.image) _imageTotal += 1;
      if (asset.type == AssetType.video) _videoTotal += 1;
    });
  }

  void _onRevision() {
    _changeDebounce?.cancel();
    _changeDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!_disposed && mounted) _loadAssets(silent: true);
    });
  }

  void _onMediaChanged(MethodCall call) {
    _changeDebounce?.cancel();
    _changeDebounce = Timer(const Duration(milliseconds: 700), () {
      if (!_disposed && mounted) _loadAssets(silent: true);
    });
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels > pos.maxScrollExtent - 1400) _loadMore();
  }

  Future<void> _saveTags() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(galleryTagsPrefsKey, _tags.encode());
  }

  Future<void> _saveSmartAlbums() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(gallerySmartAlbumsPrefsKey, _smartAlbums.encode());
  }

  bool _isHidden(String id) => isPrivateHidden(
        id,
        assetIds: _private.assetIds,
        albumMemberIds: _privateAlbumMembers,
      );

  String _categoryLabel(AppLocalizations l10n, int idx) => switch (idx) {
        1 => l10n.galleryCategoryPhotos,
        2 => l10n.galleryCategoryVideos,
        3 => l10n.galleryCategoryAlbums,
        4 => l10n.galleryCategoryFavorites,
        5 => l10n.galleryCategoryScreenshots,
        6 => l10n.galleryCategoryThalabEdits,
        7 => l10n.galleryTagsCategory,
        8 => l10n.galleryMemoriesCategory,
        9 => l10n.galleryDuplicatesCategory,
        10 => l10n.gallerySmartCategory,
        11 => l10n.storiesTitle,
        12 => l10n.privateAlbumTitle,
        _ => l10n.commonAll,
      };

  GalleryAssetMeta _assetMetaOf(AssetEntity a) => GalleryAssetMeta(
        id: a.id,
        title: a.title ?? '',
        isVideo: a.type == AssetType.video,
        created: a.createDateTime,
        width: a.orientatedWidth,
        height: a.orientatedHeight,
        durationSeconds: a.type == AssetType.video ? a.duration : 0,
      );

  SmartAlbumAssetMeta _smartMetaOf(AssetEntity a) => SmartAlbumAssetMeta(
        media: GalleryMediaMeta(
          title: a.title ?? '',
          folder: a.relativePath ?? '',
          isVideo: a.type == AssetType.video,
          created: a.createDateTime,
          width: a.orientatedWidth,
          height: a.orientatedHeight,
          durationSeconds: a.duration,
          isFavorite: _favoriteIds.contains(a.id),
        ),
        tags: _tags.tagsFor(a.id),
        hasLocation: a.latLng != null
            ? true
            : (Platform.isIOS || Platform.isMacOS ? false : null),
      );

  List<AssetEntity> _smartMembers(SmartAlbumRule rule) => smartAlbumMembers(
        rule,
        _allAssets.where((a) => !_isHidden(a.id)).toList(),
        _smartMetaOf,
      );

  GalleryMediaMeta _metaOf(AssetEntity a) => GalleryMediaMeta(
        title: a.title ?? '',
        folder: (a.relativePath?.isNotEmpty ?? false)
            ? a.relativePath!
            : (_inAlbumView ? _selectedAlbum!.path.name : ''),
        isVideo: a.type == AssetType.video,
        created: a.createDateTime,
        width: a.orientatedWidth,
        height: a.orientatedHeight,
        durationSeconds: a.duration,
        isFavorite: _favoriteIds.contains(a.id),
      );
}
