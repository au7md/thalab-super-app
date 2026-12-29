part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenLoad on _GalleryScreenState {
  Future<void> _loadAssets({bool silent = false}) async {
    // كل تحميل تحديثٌ للمعرض (بما فيه السحب للتحديث الصامت): فشل
    // المصغّرات يُمسح فتعيد البلاطات الفاشلة المحاولة فورًا.
    ThumbCache.instance.clearFailed();
    if (!silent) {
      _refresh(() => _isLoading = true);
    }
    late final SharedPreferences prefs;
    late final PermissionState ps;
    late final Set<String> savedFavs;
    late final GalleryTags savedTags;
    late final int savedCols;
    late final int savedSortIdx;
    late final GalleryGrouping savedGrouping;
    late final GalleryAlbumSort savedAlbumSort;
    try {
      prefs = await SharedPreferences.getInstance();
      savedFavs = (prefs.getStringList(_GalleryScreenState._favKey) ?? [])
          .toSet();
      savedTags = GalleryTags.decode(prefs.getString(galleryTagsPrefsKey));
      savedCols = (prefs.getInt('gallery_grid_cols') ?? 3).clamp(2, 6).toInt();
      savedSortIdx = prefs.getInt('gallery_sort_type') ?? 0;
      savedGrouping =
          GalleryGrouping.values[(prefs.getInt('gallery_grouping') ?? 0).clamp(
            0,
            GalleryGrouping.values.length - 1,
          )];
      savedAlbumSort =
          GalleryAlbumSort.values[(prefs.getInt('gallery_album_sort') ?? 0)
              .clamp(0, GalleryAlbumSort.values.length - 1)];

      ps = await PhotoManager.requestPermissionExtend();
    } catch (e) {
      debugPrint('gallery permission load failed: $e');
      if (mounted) _refresh(() => _isLoading = false);
      return;
    }
    if (!ps.isAuth && !ps.hasAccess) {
      if (!mounted) return;
      _refresh(() {
        _favoriteIds = savedFavs;
        _tags = savedTags;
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
          const OrderOption(type: OrderOptionType.createDate, asc: false),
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
      int loadedFromPath = 0;
      if (allPath != null) {
        total = await allPath.assetCountAsync;
        // التحديث الصامت تفاضلي أولًا (GAL-04): لا جلب لكل
        // المحمل عند كل تغير وسائط. أي التباس يعيد null
        // فيجري الجلب الكامل القديم كما هو.
        final diff = silent
            ? await _differentialRefresh(
                path: allPath,
                current: _allAssets,
                oldTotal: _allTotal,
                newTotal: total,
              )
            : null;
        if (diff != null) {
          loaded = diff.assets;
          loadedFromPath = diff.loadedFromPath;
        } else {
          final want = silent
              ? math.max(_allAssets.length, galleryScrollPageSize)
              : galleryScrollPageSize;
          final end = math.min(total, want);
          if (end > 0) {
            loaded = await allPath.getAssetListRange(start: 0, end: end);
          }
          loadedFromPath = loaded.length;
        }
      }
      // لو الفهرس لسه ما شافش أصل اتحفظ دلوقتي، نحتفظ بيه في القائمة
      if (loaded.isNotEmpty || _recentSaves.isNotEmpty) {
        final ids = loaded.map((a) => a.id).toSet();
        final now = DateTime.now();
        _recentSaves.removeWhere(
          (_, t) => now.difference(t) > const Duration(minutes: 2),
        );
        final keep = _allAssets
            .where((a) => _recentSaves.containsKey(a.id) && !ids.contains(a.id))
            .toList();
        if (keep.isNotEmpty) loaded = [...keep, ...loaded];
      }

      // عدّادات حقيقية لكل نوع (مش بس اللي اتحمّل)
      int imgs = 0, vids = 0;
      try {
        final ip = await PhotoManager.getAssetPathList(
          type: RequestType.image,
          onlyAll: true,
          filterOption: filter,
        );
        if (ip.isNotEmpty) imgs = await ip.first.assetCountAsync;
        final vp = await PhotoManager.getAssetPathList(
          type: RequestType.video,
          onlyAll: true,
          filterOption: filter,
        );
        if (vp.isNotEmpty) vids = await vp.first.assetCountAsync;
      } catch (e) {
        debugPrint('gallery counts: $e');
      }

      if (!mounted) return;
      _refresh(() {
        _favoriteIds = savedFavs;
        _tags = savedTags;
        _gridColumns = savedCols;
        _sortType = GallerySort
            .values[savedSortIdx.clamp(0, GallerySort.values.length - 1)];
        _grouping = savedGrouping;
        _albumSort = savedAlbumSort;
        _hasPermission = true;
        _isLimited = ps == PermissionState.limited;
        _allPath = allPath;
        _allAssets = loaded;
        // GAL-19: ملف تغيّر منذ تحقق المكررات يُبطل دليله فورًا
        // فلا يبقى حكم «متطابق» بائتًا يتيح تحديد زائد.
        _pruneStaleDupEvidence(loaded);
        _allLoadedFromPath = loadedFromPath;
        _allTotal = total;
        _imageTotal = imgs;
        _videoTotal = vids;
        _isLoading = false;
      });

      // الألبومات: عدد + غلاف مرة واحدة (بدل FutureBuilder يتكرر مع كل إعادة بناء)
      // بتوازٍ محدود (GAL-05): لا متتابعًا ألبومًا بعد ألبوم
      // ولا الكل معًا بلا سقف. الترتيب محفوظ قبل الفرز، وفشل
      // ألبوم أو فراغه يتخطاه وحده كما كان.
      final loadedMetas = await galleryMapBounded<AssetPathEntity, AlbumMeta?>(
        paths,
        concurrency: galleryAlbumMetaConcurrency,
        task: (p) async {
          try {
            final c = await p.assetCountAsync;
            if (c == 0) return null;
            final first = await p.getAssetListRange(start: 0, end: 1);
            return AlbumMeta(p, c, first.isEmpty ? null : first.first);
          } catch (e) {
            debugPrint('album meta: $e');
            return null;
          }
        },
      );
      final metas = loadedMetas.whereType<AlbumMeta>().toList();
      metas.sort((a, b) {
        if (a.path.isAll != b.path.isAll) return a.path.isAll ? -1 : 1;
        return b.count.compareTo(a.count);
      });

      if (!mounted) return;
      _refresh(() {
        _albums = metas;
        if (_selectedAlbum != null) {
          final still = metas.where(
            (m) => m.path.id == _selectedAlbum!.path.id,
          );
          _selectedAlbum = still.isEmpty ? null : still.first;
        }
      });
      if (_selectedAlbum != null) await _reloadAlbum(silent: true);
      await _loadFavAssets();
      if (_selectedCategory >= 7) {
        _loadEverything();
      }
      // ترتيب محفوظ غير «الأحدث» (ومنها «الأقدم») يحتاج المكتبة
      // كلها، وإلا كان أقدمَ أول 240 فقط عند إعادة الفتح.
      // المفضلة تُحلّ بمعرّفاتها كاملة، وقائمة الألبومات
      // لا شبكة فيها (الألبوم نفسه يُحمَّل كاملًا عند فتحه).
      if (_sortType != GallerySort.newest &&
          _selectedCategory != 4 &&
          !(_selectedCategory == 3 && _selectedAlbum == null)) {
        _loadEverything();
      }
    } catch (e) {
      debugPrint('gallery load failed: $e');
      if (mounted) _refresh(() => _isLoading = false);
    }
  }

  /// [bulk] للتحميل الكلي وحده: صفحة كبيرة فلا تتحول مكتبة
  /// 20 ألفًا إلى نحو 84 جلبًا وإعادة بناء (GAL-03). نداء
  /// التمرير الافتراضي يبقى بصفحة التمرير الصغيرة.
  Future<void> _loadMore({bool bulk = false}) async {
    if (_loadingMore) return;
    final inAlbum = _selectedCategory == 3 && _selectedAlbum != null;
    final path = inAlbum ? _selectedAlbum!.path : _allPath;
    final have = inAlbum ? _albumLoadedFromPath : _allLoadedFromPath;
    final total = inAlbum ? _albumTotal : _allTotal;
    if (path == null || have >= total) return;
    _loadingMore = true;
    try {
      final end = galleryNextPageEnd(
        have: have,
        total: total,
        pageSize: bulk ? galleryBulkPageSize : galleryScrollPageSize,
      );
      final more = await path.getAssetListRange(start: have, end: end);
      if (!mounted) return;
      // تبديل الألبوم أثناء التحميل: نتيجة الألبوم القديم لا
      // تُضاف لقائمة الجديد ولا تحدّث عدّاده.
      if (inAlbum &&
          (_selectedCategory != 3 || _selectedAlbum?.path.id != path.id)) {
        return;
      }
      _refresh(() {
        if (inAlbum) {
          _albumLoadedFromPath = end;
        } else {
          _allLoadedFromPath = end;
        }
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
    final albumId = inAlbum ? _selectedAlbum!.path.id : null;
    // بلا سقف صامت: المكتبة كلها مهما كبرت، بدفعات كبيرة
    // (GAL-03)، والتوقف فقط عند الاكتمال أو غياب أي تقدم
    // (حماية من حلقة لا تنتهي) أو تبديل الألبوم أثناء التحميل.
    // جلب تمرير جارٍ لا يلغي التحميل الكلي: ننتظره بسقف ثم نكمل،
    // وإلا بقي الفرز/الفلترة على مكتبة ناقصة بصمت.
    var waits = 0;
    while (mounted) {
      if (inAlbum &&
          (_selectedCategory != 3 || _selectedAlbum?.path.id != albumId)) {
        break;
      }
      final have = inAlbum ? _albumLoadedFromPath : _allLoadedFromPath;
      final total = inAlbum ? _albumTotal : _allTotal;
      if (have >= total) break;
      if (_loadingMore) {
        if (++waits > 200) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        continue;
      }
      waits = 0;
      await _loadMore(bulk: true);
      final after = inAlbum ? _albumLoadedFromPath : _allLoadedFromPath;
      if (after <= have) break;
    }
  }

  Future<void> _openAlbum(AlbumMeta meta) async {
    _refresh(() {
      _selectedAlbum = meta;
      _isLoading = true;
    });
    await _reloadAlbum();
    // «الأقدم»/غير الزمني داخل ألبوم يحتاج الألبوم كله لا أول صفحة.
    if (_sortType != GallerySort.newest) await _loadEverything();
    if (mounted) _refresh(() => _isLoading = false);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _reloadAlbum({bool silent = false}) async {
    final meta = _selectedAlbum;
    if (meta == null) return;
    final total = await meta.path.assetCountAsync;
    // صامت الألبوم تفاضلي كالمكتبة (GAL-04)، والالتباس
    // يرجع للجلب الكامل القديم.
    final diff = silent
        ? await _differentialRefresh(
            path: meta.path,
            current: _albumAssets,
            oldTotal: _albumTotal,
            newTotal: total,
          )
        : null;
    if (diff != null) {
      if (!mounted) return;
      _refresh(() {
        _albumAssets = diff.assets;
        _albumLoadedFromPath = diff.loadedFromPath;
        _albumTotal = total;
      });
      return;
    }
    final want = silent
        ? math.max(_albumAssets.length, galleryScrollPageSize)
        : galleryScrollPageSize;
    final end = math.min(total, want);
    final list = end > 0
        ? await meta.path.getAssetListRange(start: 0, end: end)
        : <AssetEntity>[];
    if (!mounted) return;
    _refresh(() {
      _albumAssets = list;
      _albumLoadedFromPath = list.length;
      _albumTotal = total;
    });
  }

  /// تحديث صامت تفاضلي (GAL-04): نافذة رأس وفرق إجمالي
  /// يحسمان لا-تغير/إضافة-رأس/حذف بلا جلب كل المحمل.
  /// يعيد null عند أي التباس فيجري النداء الجلب الكامل
  /// القديم، فلا قائمة ناقصة أو بائتة بصمت. القائمة
  /// المعادة عناصرها من المحمل نفسه بهويتها (عدا جديد
  /// الرأس)، فلا إعادة بناء مصغّرات ولا حسابات عرض.
  Future<({List<AssetEntity> assets, int loadedFromPath})?>
  _differentialRefresh({
    required AssetPathEntity path,
    required List<AssetEntity> current,
    required int oldTotal,
    required int newTotal,
  }) async {
    try {
      final delta = newTotal - oldTotal;
      final headWant = math.min(
        newTotal,
        galleryHeadWindowSize + (delta > 0 ? delta : 0),
      );
      if (headWant <= 0) return null;
      final head = await path.getAssetListRange(start: 0, end: headWant);
      final oldHeadIds = current
          .take(galleryHeadWindowSize)
          .map((a) => a.id)
          .toList();
      final plan = galleryPlanRefresh(
        oldTotal: oldTotal,
        newTotal: newTotal,
        loaded: current.length,
        oldHeadIds: oldHeadIds,
        newHeadIds: head.map((a) => a.id).toList(),
      );
      switch (plan) {
        case GalleryDiffAction.refetch:
          return null;
        case GalleryDiffAction.unchanged:
          // رأس مطابق وإجمالي ثابت؛ مجسا وسط وذيل يحرّسان
          // تبديلًا صافيًا صفرًا خارج النافذة قبل إبقاء القائمة.
          for (final i in [current.length ~/ 2, current.length - 1]) {
            final probe = await path.getAssetListRange(start: i, end: i + 1);
            if (probe.isEmpty || probe.first.id != current[i].id) {
              return null;
            }
          }
          return (assets: current, loadedFromPath: current.length);
        case GalleryDiffAction.prepend:
          return (
            assets: [...head.take(delta), ...current],
            loadedFromPath: current.length + delta,
          );
        case GalleryDiffAction.spliceDeleted:
          final splicedIds = await gallerySpliceDeleted(
            oldIds: current.map((a) => a.id).toList(),
            oldTotal: oldTotal,
            newTotal: newTotal,
            probe: (i) async {
              final one = await path.getAssetListRange(start: i, end: i + 1);
              return one.isEmpty ? null : one.first.id;
            },
          );
          if (splicedIds == null) return null;
          // تحقق أخير: رأس الملصوق يطابق النافذة المجلبة،
          // وذيله يطابق مجسًا مفردًا، وإلا جلب كامل.
          final check = math.min(splicedIds.length, head.length);
          for (var i = 0; i < check; i++) {
            if (splicedIds[i] != head[i].id) return null;
          }
          if (splicedIds.isNotEmpty) {
            final tail = await path.getAssetListRange(
              start: splicedIds.length - 1,
              end: splicedIds.length,
            );
            if (tail.isEmpty || tail.first.id != splicedIds.last) {
              return null;
            }
          }
          final byId = {for (final a in current) a.id: a};
          final assets = <AssetEntity>[];
          for (final id in splicedIds) {
            final asset = byId[id];
            if (asset == null) return null;
            assets.add(asset);
          }
          return (assets: assets, loadedFromPath: assets.length);
      }
    } catch (e) {
      debugPrint('gallery differential refresh: $e');
      return null;
    }
  }

  Future<void> _loadFavAssets() async {
    final ids = _favoriteIds.toList();
    final byId = {for (final a in _allAssets) a.id: a};
    final out = <AssetEntity>[];
    for (final id in ids) {
      final a = byId[id];
      if (a != null) {
        out.add(a);
        continue;
      }
      try {
        final fetched = await AssetEntity.fromId(id);
        if (fetched != null) out.add(fetched);
        // fromId فارغ لا يعني الحذف: وصول محدود، أو في السلة، أو
        // فهرس لم يلحق بعد. المعرّف يبقى في المفضلة ولا يُقلم إلا
        // بحذف نهائي صريح أو إلغاء مفضلة من المستخدم.
      } catch (_) {
        // كما فوق: غياب مؤقت لا يمسح مفضلة المستخدم.
      }
    }
    if (!mounted) return;
    _refresh(() => _favAssets = out);
  }

  Future<void> _saveFavs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _GalleryScreenState._favKey,
      _favoriteIds.toList(),
    );
  }
}
