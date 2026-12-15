part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenAppBar on _GalleryScreenState {
  PreferredSizeWidget _buildAppBar(List<AssetEntity> list) {
    final l10n = AppLocalizations.of(context);
    if (_isSelectionMode) {
      final allSel =
          list.isNotEmpty && list.every((a) => _selected.containsKey(a.id));
      return AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: l10n.gallerySelectionClear,
          icon: const Icon(Icons.close_rounded),
          onPressed: _clearSelection,
        ),
        title: Text(l10n.gallerySelectedCount(_selected.length)),
        actions: [
          IconButton(
            tooltip: allSel ? l10n.galleryDeselectAll : l10n.gallerySelectAll,
            icon: Icon(
                allSel ? Icons.deselect_rounded : Icons.select_all_rounded,
                color: GallerySunny.readable(context, GallerySunny.orange)),
            onPressed: () => _selectAll(list),
          ),
          if (_onlyImagesSelected &&
              _selected.length >= 2 &&
              _selected.length <= 9)
            IconButton(
              tooltip: AppLocalizations.of(context).collageAction,
              icon: Icon(Icons.dashboard_rounded,
                  color: GallerySunny.readable(context, GallerySunny.orange)),
              onPressed: () async {
                final assets = _selected.values.toList();
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GalleryCollageScreen(assets: assets),
                  ),
                );
                if (mounted) _clearSelection();
              },
            ),
          if (_onlyImagesSelected && _selected.length >= 2)
            IconButton(
              tooltip: l10n.galleryCompareAction,
              icon: Icon(Icons.compare_rounded,
                  color: GallerySunny.readable(context, GallerySunny.orange)),
              onPressed: _openCompareCull,
            ),
          if (_onlyImagesSelected)
            IconButton(
              tooltip: l10n.galleryConvertToPdf,
              icon: _isExportingPdf
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: GallerySunny.orange))
                  : Icon(Icons.picture_as_pdf_rounded,
                      color: GallerySunny.readable(context, GallerySunny.orange)),
              onPressed: _isExportingPdf ? null : _exportSelectedImagesToPdf,
            ),
          IconButton(
            tooltip: _allSelectedAreFav
                  ? l10n.galleryViewerFavoriteRemove
                  : l10n.galleryViewerFavoriteAdd,
            icon: Icon(
                _allSelectedAreFav
                    ? Icons.favorite_border_rounded
                    : Icons.favorite_rounded,
                color: thalabDangerOnSurface(isDark: _isDark)),
            onPressed: _toggleFavoriteSelected,
          ),
          if (_inPrivateCategory)
            IconButton(
              tooltip: l10n.privateAlbumUnhideAction,
              icon: Icon(Icons.visibility_rounded,
                  color: GallerySunny.readable(context, GallerySunny.orange)),
              onPressed: _unhideSelected,
            )
          else
            IconButton(
              tooltip: l10n.privateAlbumHideAction,
              icon: Icon(Icons.visibility_off_rounded,
                  color: GallerySunny.readable(context, GallerySunny.orange)),
              onPressed: _hideSelected,
            ),
          IconButton(
            tooltip: AppLocalizations.of(context).galleryTagsAction,
            icon: Icon(Icons.sell_rounded, color: GallerySunny.readable(context, GallerySunny.orange)),
            onPressed: _showTagsSheet,
          ),
          IconButton(
            tooltip: l10n.galleryShareSelected,
            icon: Icon(Icons.share_rounded, color: GallerySunny.readable(context, GallerySunny.orange)),
            onPressed: _shareSelected,
          ),
          IconButton(
            tooltip: l10n.galleryDeleteSelected,
            icon: Icon(Icons.delete_outline_rounded,
                color: thalabDangerOnSurface(isDark: _isDark)),
            onPressed: _deleteSelected,
          ),
        ],
      );
    }

    if (_searching) {
      return AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: l10n.gallerySearchEnd,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _stopSearch,
        ),
        title: TextField(
          controller: _searchCtrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l10n.gallerySearchHint,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
          onChanged: (v) => _refresh(() => _query = v),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              tooltip: l10n.gallerySearchClear,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => _refresh(() {
                _query = '';
                _searchCtrl.clear();
              }),
            ),
        ],
      );
    }

    return AppBar(
      backgroundColor: Colors.transparent,
      leading: (_inAlbumView || _inSmartAlbumView)
          ? IconButton(
              tooltip: l10n.commonBack,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => _refresh(() {
                _selectedAlbum = null;
                _selectedSmartAlbumId = null;
              }),
            )
          : null,
      title: Text(_inAlbumView
          ? galleryAlbumTitle(l10n, _selectedAlbum!)
          : _inSmartAlbumView
              ? _selectedSmartAlbum!.name
              : _inPrivateCategory
                  ? l10n.privateAlbumTitle
                  : l10n.gallerySmartTitle),
      actions: [
        if (_inAlbumView && !_selectedAlbum!.path.isAll)
          IconButton(
            tooltip: l10n.privateAlbumHideAlbum,
            icon: Icon(Icons.visibility_off_rounded,
                color: GallerySunny.readable(context, GallerySunny.orange)),
            onPressed: () => _hideAlbum(_selectedAlbum!),
          ),
        if (!_inPrivateCategory || _privateUnlocked)
          IconButton(
            tooltip: l10n.commonSearch,
            icon: Icon(Icons.search_rounded, color: GallerySunny.readable(context, GallerySunny.orange)),
            onPressed: _startSearch,
          ),
        PopupMenuButton<GallerySort>(
          tooltip: l10n.gallerySortTooltip,
          icon: Icon(Icons.sort_rounded, color: GallerySunny.readable(context, GallerySunny.orange)),
          color: _cardBg,
          initialValue: _sortType,
          onSelected: (val) async {
            _refresh(() => _sortType = val);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt('gallery_sort_type', val.index);
            if (val != GallerySort.newest && val != GallerySort.oldest) {
              _loadEverything(); // الترتيب غير الزمني يحتاج كل العناصر
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
                value: GallerySort.newest, child: Text(l10n.gallerySortNewest)),
            PopupMenuItem(
                value: GallerySort.oldest, child: Text(l10n.gallerySortOldest)),
            PopupMenuItem(
                value: GallerySort.nameAsc,
                child: Text(l10n.gallerySortNameAsc)),
            PopupMenuItem(
                value: GallerySort.nameDesc,
                child: Text(l10n.gallerySortNameDesc)),
            PopupMenuItem(
                value: GallerySort.largest,
                child: Text(l10n.gallerySortLargest)),
            PopupMenuItem(
                value: GallerySort.longest,
                child: Text(l10n.gallerySortLongest)),
          ],
        ),
        PopupMenuButton<String>(
          icon: Icon(Icons.more_vert_rounded, color: GallerySunny.readable(context, GallerySunny.orange)),
          color: _cardBg,
          onSelected: (v) {
            if (v == 'cols') {
              _setColumns(_gridColumns >= 5 ? 2 : _gridColumns + 1);
            }
            if (v == 'refresh') _loadAssets();
            if (v == 'select') {
              _refresh(() => _isSelectionMode = true);
            }
            if (v.startsWith('group_')) {
              _setGrouping(GalleryGrouping.values[int.parse(v.substring(6))]);
            }
            if (v.startsWith('album_sort_')) {
              _setAlbumSort(
                  GalleryAlbumSort.values[int.parse(v.substring(11))]);
            }
            if (v == 'trash') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const GalleryTrashScreen()),
              ).then((_) {
                if (mounted) _loadAssets(silent: true);
              });
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'select',
              child: Row(children: [
                const Icon(Icons.checklist_rounded, size: 20),
                const SizedBox(width: 10),
                Text(l10n.galleryMenuSelect)
              ]),
            ),
            PopupMenuItem(
              value: 'cols',
              child: Row(children: [
                const Icon(Icons.grid_view_rounded, size: 20),
                const SizedBox(width: 10),
                Text(l10n.galleryMenuThumbSize(_gridColumns)),
              ]),
            ),
            PopupMenuItem(
              value: 'trash',
              child: Row(children: [
                const Icon(Icons.delete_outline_rounded, size: 20),
                const SizedBox(width: 10),
                Text(AppLocalizations.of(context).galleryTrashTitle),
              ]),
            ),
            PopupMenuItem(
              value: 'refresh',
              child: Row(children: [
                const Icon(Icons.refresh_rounded, size: 20),
                const SizedBox(width: 10),
                Text(l10n.galleryMenuRefresh)
              ]),
            ),
            const PopupMenuDivider(),
            for (final g in GalleryGrouping.values)
              PopupMenuItem(
                value: 'group_${g.index}',
                child: Row(children: [
                  Icon(
                    _grouping == g
                        ? Icons.check_rounded
                        : Icons.calendar_view_month_rounded,
                    size: 20,
                    color: _grouping == g ? GallerySunny.orange : null,
                  ),
                  const SizedBox(width: 10),
                  Text(switch (g) {
                    GalleryGrouping.day =>
                      AppLocalizations.of(context).galleryGroupByDay,
                    GalleryGrouping.month =>
                      AppLocalizations.of(context).galleryGroupByMonth,
                    GalleryGrouping.none =>
                      AppLocalizations.of(context).galleryGroupNone,
                  }),
                ]),
              ),
            if (_selectedCategory == 3 && _selectedAlbum == null) ...[
              const PopupMenuDivider(),
              for (final a in GalleryAlbumSort.values)
                PopupMenuItem(
                  value: 'album_sort_${a.index}',
                  child: Row(children: [
                    Icon(
                      _albumSort == a
                          ? Icons.check_rounded
                          : Icons.photo_album_rounded,
                      size: 20,
                      color: _albumSort == a ? GallerySunny.orange : null,
                    ),
                    const SizedBox(width: 10),
                    Text(switch (a) {
                      GalleryAlbumSort.countDesc =>
                        AppLocalizations.of(context).galleryAlbumSortCount,
                      GalleryAlbumSort.nameAsc =>
                        AppLocalizations.of(context).galleryAlbumSortName,
                      GalleryAlbumSort.recentFirst =>
                        AppLocalizations.of(context).galleryAlbumSortRecent,
                    }),
                  ]),
                ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildBody(List<AssetEntity> list) {
    final showAlbums = _selectedCategory == 3 && _selectedAlbum == null;
    final showSmartAlbums =
        _selectedCategory == 10 && _selectedSmartAlbum == null;
    // لو المحتوى المفلتر (فيديوهات/بحث...) أقصر من الشاشة نكمّل التحميل تلقائيًا
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          showAlbums ||
          showSmartAlbums ||
          _loadingMore ||
          !_hasMoreToLoad) {
        return;
      }
      if (_scroll.hasClients && _scroll.position.maxScrollExtent < 700) {
        _loadMore();
      }
    });
    // التجميع الزمني لا معنى له مع ترتيب الاسم، ولا عند اختيار «بدون تجميع»
    final grouped = !showAlbums &&
        !showSmartAlbums &&
        list.isNotEmpty &&
        !_flatSort &&
        _grouping != GalleryGrouping.none &&
        _selectedCategory != 8 &&
        _selectedCategory != 9;
    // أقسام الذكريات بالسنة / المكررات بالمجموعة (بلا بحث؛ البحث شبكة مسطحة)
    final sectioned = !showAlbums &&
        !showSmartAlbums &&
        !_searching &&
        list.isNotEmpty &&
        (_selectedCategory == 8 || _selectedCategory == 9);
    final groups = grouped
        ? groupGalleryIndices(
            list.map((a) => a.createDateTime).toList(),
            _grouping,
            now: DateTime.now(),
          )
        : const <GalleryDateGroup>[];

    return Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: RefreshIndicator(
        color: GallerySunny.orange,
        onRefresh: () => _loadAssets(silent: true),
        child: Scrollbar(
          controller: _scroll,
          interactive: true,
          child: CustomScrollView(
            controller: _scroll,
            physics: _pinching
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (_isLimited) SliverToBoxAdapter(child: _limitedBanner()),
              if (!_inAlbumView &&
                  !_inSmartAlbumView &&
                  !_searching &&
                  !_inPrivateCategory)
                SliverToBoxAdapter(child: _statsCard()),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedBarDelegate(
                  height: 58,
                  background: GallerySunny.background(context),
                  child: _categoryBar(),
                ),
              ),
              if (_searching && !showAlbums)
                SliverToBoxAdapter(child: _filterBar(list.length)),
              if (!_inAlbumView &&
                  !_searching &&
                  _selectedCategory >= 7 &&
                  !_inPrivateCategory &&
                  !showSmartAlbums)
                SliverToBoxAdapter(child: _organizeHeader(list)),
              if (_inPrivateCategory && _privateUnlocked && !_searching)
                SliverToBoxAdapter(child: _privateHeader()),
              if (_inPrivateCategory && !_privateUnlocked)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _privateLocked(),
                )
              else if (showAlbums)
                _albumsSliver()
              else if (showSmartAlbums)
                _smartAlbumsSliver()
              else if (list.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _emptyState())
              else if (sectioned)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                  sliver: _organizeSectionsSliver(list),
                )
              else if (!grouped)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
                  sliver: _gridSliver(
                      list, List<int>.generate(list.length, (i) => i)),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      for (final g in groups) ...[
                        SliverToBoxAdapter(
                          child: GalleryDayHeader(
                            group: DayGroup(_groupLabel(g), g.indices),
                            semanticLabel: AppLocalizations.of(context)
                                .galleryGroupHeaderSemantic(
                              _groupLabel(g),
                              galleryCountLabel(AppLocalizations.of(context),
                                  g.indices.length),
                            ),
                            allSelected: _isSelectionMode &&
                                g.indices.every(
                                    (i) => _selected.containsKey(list[i].id)),
                            selectionMode: _isSelectionMode,
                            onToggleDay: () => _toggleDay(list, g.indices),
                          ),
                        ),
                        _gridSliver(list, g.indices),
                      ],
                    ],
                  ),
                ),
              if (_loadingMore || (!showAlbums && _hasMoreToLoad))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 120),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: GallerySunny.orange),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
