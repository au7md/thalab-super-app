part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenLoad on _GalleryScreenState {
  Future<void> _loadAssets({bool silent = false}) async {
    if (!silent) {
      ThumbCache.instance.clearFailed();
      _refresh(() => _isLoading = true);
    }
    final prefs = await SharedPreferences.getInstance();
    final savedFavs = (prefs.getStringList(_GalleryScreenState._favKey) ?? []).toSet();
    final savedTags = GalleryTags.decode(prefs.getString(galleryTagsPrefsKey));
    final savedSmartAlbums =
        SmartAlbums.decode(prefs.getString(gallerySmartAlbumsPrefsKey));
    final savedPrivate = PrivateAlbumStore.decode(
      prefs.getStringList(PrivateAlbumStore.assetIdsKey),
      prefs.getStringList(PrivateAlbumStore.albumIdsKey),
    );
    final savedCols =
        (prefs.getInt('gallery_grid_cols') ?? 3).clamp(2, 6).toInt();
    final savedSortIdx = prefs.getInt('gallery_sort_type') ?? 0;
    final savedGrouping = GalleryGrouping.values[
        (prefs.getInt('gallery_grouping') ?? 0)
            .clamp(0, GalleryGrouping.values.length - 1)];
    final savedAlbumSort = GalleryAlbumSort.values[
        (prefs.getInt('gallery_album_sort') ?? 0)
            .clamp(0, GalleryAlbumSort.values.length - 1)];

    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.isAuth && !ps.hasAccess) {
      if (!mounted) return;
      _refresh(() {
        _favoriteIds = savedFavs;
        _tags = savedTags;
        _smartAlbums = savedSmartAlbums;
        _private = savedPrivate;
        _gridColumns = savedCols;
        _sortType = GallerySort
            .values[savedSortIdx.clamp(0, GallerySort.values.length - 1)];
        _grouping = savedGrouping;
        _albumSort = savedAlbumSort;
        _hasPermission = false;
        _isLoading = false;
      });
      return;
    }

    try {
      final filter = FilterOptionGroup(
        orders: [
          const OrderOption(type: OrderOptionType.createDate, asc: false)
        ],
      );
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        filterOption: filter,
      );
      final allPath = paths.isEmpty
          ? null
          : paths.firstWhere((p) => p.isAll, orElse: () => paths.first);

      int total = 0;
      List<AssetEntity> loaded = [];
      if (allPath != null) {
        total = await allPath.assetCountAsync;
        final want =
            silent ? math.max(_allAssets.length, _GalleryScreenState._pageSize) : _GalleryScreenState._pageSize;
        final end = math.min(total, want);
        if (end > 0) {
          loaded = await allPath.getAssetListRange(start: 0, end: end);
        }
      }

      // لو الفهرس لسه ما شافش أصل اتحفظ دلوقتي، نحتفظ بيه في القائمة
      if (loaded.isNotEmpty || _recentSaves.isNotEmpty) {
        final ids = loaded.map((a) => a.id).toSet();
        final now = DateTime.now();
        _recentSaves.removeWhere(
            (_, t) => now.difference(t) > const Duration(minutes: 2));
        final keep = _allAssets
            .where((a) => _recentSaves.containsKey(a.id) && !ids.contains(a.id))
            .toList();
        if (keep.isNotEmpty) loaded = [...keep, ...loaded];
      }

      // عدّادات حقيقية لكل نوع (مش بس اللي اتحمّل)
      int imgs = 0, vids = 0;
      try {
        final ip = await PhotoManager.getAssetPathList(
            type: RequestType.image, onlyAll: true, filterOption: filter);
        if (ip.isNotEmpty) imgs = await ip.first.assetCountAsync;
        final vp = await PhotoManager.getAssetPathList(
            type: RequestType.video, onlyAll: true, filterOption: filter);
        if (vp.isNotEmpty) vids = await vp.first.assetCountAsync;
      } catch (e) {
        debugPrint('gallery counts: $e');
      }

      if (!mounted) return;
      _refresh(() {
        _favoriteIds = savedFavs;
        _tags = savedTags;
        _smartAlbums = savedSmartAlbums;
        _private = savedPrivate;
        _gridColumns = savedCols;
        _sortType = GallerySort
            .values[savedSortIdx.clamp(0, GallerySort.values.length - 1)];
        _grouping = savedGrouping;
        _albumSort = savedAlbumSort;
        _hasPermission = true;
        _isLimited = ps == PermissionState.limited;
        _allPath = allPath;
        _allAssets = loaded;
        _allTotal = total;
        _imageTotal = imgs;
        _videoTotal = vids;
        _isLoading = false;
      });

      // عضوية الألبومات المخفية كاملة تُحسب الآن فتشمل ما أُضيف
      // إليها بعد إخفائها؛ والألبوم المخفي نفسه لا يظهر في القائمة.
      final privateMembers = <String>{};
      final privateNames = <String, String>{};
      for (final path in paths) {
        if (!savedPrivate.albumIds.contains(path.id) || path.isAll) {
          continue;
        }
        privateNames[path.id] = path.name;
        try {
          final count = await path.assetCountAsync;
          if (count > 0) {
            final members =
                await path.getAssetListRange(start: 0, end: count);
            privateMembers.addAll(members.map((a) => a.id));
          }
        } catch (e) {
          debugPrint('private album members: $e');
        }
      }
      final hiddenNow = {...savedPrivate.assetIds, ...privateMembers};

      // الألبومات: عدد + غلاف مرة واحدة (بدل FutureBuilder يتكرر مع كل إعادة بناء)
      // الغلاف أول عنصر غير مخفي: غلاف مخفي كان سيسرّب صورته.
      final metas = <AlbumMeta>[];
      for (final p in paths) {
        if (savedPrivate.albumIds.contains(p.id) && !p.isAll) continue;
        try {
          final c = await p.assetCountAsync;
          if (c == 0) continue;
          final first = await p.getAssetListRange(
            start: 0,
            end: math.min(c, hiddenNow.isEmpty ? 1 : 30),
          );
          final cover = first.where((a) => !hiddenNow.contains(a.id));
          metas.add(AlbumMeta(p, c, cover.isEmpty ? null : cover.first));
        } catch (e) {
          debugPrint('album meta: $e');
        }
      }
      metas.sort((a, b) {
        if (a.path.isAll != b.path.isAll) return a.path.isAll ? -1 : 1;
        return b.count.compareTo(a.count);
      });

      if (!mounted) return;
      _refresh(() {
        _privateAlbumMembers = privateMembers;
        _privateAlbumNames = privateNames;
        _albums = metas;
        if (_selectedAlbum != null) {
          final still =
              metas.where((m) => m.path.id == _selectedAlbum!.path.id);
          _selectedAlbum = still.isEmpty ? null : still.first;
        }
      });
      if (_selectedSmartAlbumId != null &&
          _smartAlbums.byId(_selectedSmartAlbumId) == null) {
        _selectedSmartAlbumId = null;
      }
      if (_selectedAlbum != null) await _reloadAlbum(silent: true);
      await _loadFavAssets();
      await _loadPrivateAssets();
      // «ألبومي الخاص» يُحلّ بمعرّفاته فقط؛ تحميل المكتبة كلها
      // عنده بلا حاجة ويوسّع ما في الذاكرة بلا داعٍ.
      if (_selectedCategory >= 7 && !_inPrivateCategory) {
        _loadEverything();
      }
    } catch (e) {
      debugPrint('gallery load failed: $e');
      if (mounted) _refresh(() => _isLoading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    final inAlbum = _selectedCategory == 3 && _selectedAlbum != null;
    final path = inAlbum ? _selectedAlbum!.path : _allPath;
    final have = inAlbum ? _albumAssets.length : _allAssets.length;
    final total = inAlbum ? _albumTotal : _allTotal;
    if (path == null || have >= total) return;
    _loadingMore = true;
    try {
      final end = math.min(total, have + _GalleryScreenState._pageSize);
      final more = await path.getAssetListRange(start: have, end: end);
      if (!mounted) return;
      _refresh(() {
        final target = inAlbum ? _albumAssets : _allAssets;
        final known = target.map((e) => e.id).toSet();
        target.addAll(more.where((e) => !known.contains(e.id)));
      });
    } catch (e) {
      debugPrint('loadMore: $e');
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> _loadEverything() async {
    final inAlbum = _selectedCategory == 3 && _selectedAlbum != null;
    var guard = 0;
    while (mounted && guard++ < 80) {
      final have = inAlbum ? _albumAssets.length : _allAssets.length;
      final total = inAlbum ? _albumTotal : _allTotal;
      if (have >= total || _loadingMore) break;
      await _loadMore();
    }
  }

  Future<void> _openAlbum(AlbumMeta meta) async {
    _refresh(() {
      _selectedAlbum = meta;
      _isLoading = true;
    });
    await _reloadAlbum();
    if (mounted) _refresh(() => _isLoading = false);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _reloadAlbum({bool silent = false}) async {
    final meta = _selectedAlbum;
    if (meta == null) return;
    final total = await meta.path.assetCountAsync;
    final want = silent ? math.max(_albumAssets.length, _GalleryScreenState._pageSize) : _GalleryScreenState._pageSize;
    final end = math.min(total, want);
    final list = end > 0
        ? await meta.path.getAssetListRange(start: 0, end: end)
        : <AssetEntity>[];
    if (!mounted) return;
    _refresh(() {
      _albumAssets = list;
      _albumTotal = total;
    });
  }

  Future<void> _loadFavAssets() async {
    final ids = _favoriteIds.toList();
    final byId = {for (final a in _allAssets) a.id: a};
    final out = <AssetEntity>[];
    final missing = <String>[];
    for (final id in ids) {
      final a = byId[id];
      if (a != null) {
        out.add(a);
        continue;
      }
      try {
        final fetched = await AssetEntity.fromId(id);
        if (fetched != null) {
          out.add(fetched);
        } else {
          missing.add(id); // الملف اتحذف من الجهاز
        }
      } catch (_) {
        missing.add(id);
      }
    }
    if (!mounted) return;
    if (missing.isNotEmpty) {
      _favoriteIds.removeAll(missing);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_GalleryScreenState._favKey, _favoriteIds.toList());
    }
    _refresh(() => _favAssets = out);
  }

  Future<void> _saveFavs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_GalleryScreenState._favKey, _favoriteIds.toList());
  }

  Future<void> _loadPrivateAssets() async {
    final ids = _hiddenIds.toList();
    if (ids.isEmpty) {
      if (mounted) _refresh(() => _privateAssets = []);
      return;
    }
    final byId = {for (final a in _allAssets) a.id: a};
    final out = <AssetEntity>[];
    final missingIndividual = <String>[];
    for (final id in ids) {
      final a = byId[id];
      if (a != null) {
        out.add(a);
        continue;
      }
      try {
        final fetched = await AssetEntity.fromId(id);
        if (fetched != null) {
          out.add(fetched);
        } else if (_private.assetIds.contains(id)) {
          missingIndividual.add(id);
        }
      } catch (_) {
        if (_private.assetIds.contains(id)) missingIndividual.add(id);
      }
    }
    out.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    if (!mounted) return;
    if (missingIndividual.isNotEmpty) {
      _private = _private.copyWith(
        assetIds: {..._private.assetIds}..removeAll(missingIndividual),
      );
      await PrivateAlbumStore.save(_private);
    }
    if (mounted) _refresh(() => _privateAssets = out);
  }
}
