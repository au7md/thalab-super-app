part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenAppBar on _GalleryScreenState {
  PreferredSizeWidget _buildAppBar(List<AssetEntity> list) {
    final l10n = AppLocalizations.of(context);
    if (_isSelectionMode) {
      final allSel =
          list.isNotEmpty && list.every((a) => _selected.containsKey(a.id));
      // الشريط الأساسي: إغلاق/عنوان/تحديد الكل/مشاركة/حذف فقط؛
      // بقية إجراءات التحديد في قائمة فائض بعناوينها حتى لا
      // يفيض الشريط على الشاشات الضيقة.
      Widget overflowItem(IconData icon, String label, {Color? iconColor}) =>
          Row(
            children: [
              Icon(
                icon,
                size: 20,
                color:
                    iconColor ??
                    ThalabPalette.readable(
                      context,
                      Theme.of(context).colorScheme.primary,
                    ),
              ),
              const SizedBox(width: 10),
              Text(label),
            ],
          );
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
              color: ThalabPalette.readable(
                context,
                Theme.of(context).colorScheme.primary,
              ),
            ),
            onPressed: () => _selectAll(list),
          ),
          IconButton(
            tooltip: l10n.galleryShareSelected,
            icon: Icon(
              Icons.share_rounded,
              color: ThalabPalette.readable(
                context,
                Theme.of(context).colorScheme.primary,
              ),
            ),
            onPressed: _shareSelected,
          ),
          IconButton(
            tooltip: l10n.galleryDeleteSelected,
            icon: Icon(
              Icons.delete_outline_rounded,
              color: thalabDangerOnSurface(isDark: _isDark),
            ),
            onPressed: _deleteSelected,
          ),
          PopupMenuButton<String>(
            tooltip: l10n.galleryViewerMore,
            icon: Icon(
              Icons.more_vert_rounded,
              color: ThalabPalette.readable(
                context,
                Theme.of(context).colorScheme.primary,
              ),
            ),
            color: _cardBg,
            onSelected: (v) async {
              switch (v) {
                case 'collage':
                  final assets = _selected.values.toList();
                  await Navigator.push(
                    context,
                    ThalabPageRoute(
                      builder: (_) => GalleryCollageScreen(assets: assets),
                    ),
                  );
                  if (mounted) _clearSelection();
                case 'pdf':
                  _exportSelectedImagesToPdf();
                case 'favorite':
                  _toggleFavoriteSelected();
                case 'tags':
                  _showTagsSheet();
              }
            },
            itemBuilder: (_) => [
              if (_onlyImagesSelected &&
                  _selected.length >= 2 &&
                  _selected.length <= 9)
                PopupMenuItem(
                  value: 'collage',
                  child: overflowItem(
                    Icons.dashboard_rounded,
                    l10n.collageAction,
                  ),
                ),
              if (_onlyImagesSelected)
                PopupMenuItem(
                  value: 'pdf',
                  enabled: !_isExportingPdf,
                  child: Row(
                    children: [
                      if (_isExportingPdf)
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: ThalabPalette.accent(context),
                          ),
                        )
                      else
                        Icon(
                          Icons.picture_as_pdf_rounded,
                          size: 20,
                          color: ThalabPalette.readable(
                            context,
                            ThalabPalette.accent(context),
                          ),
                        ),
                      const SizedBox(width: 10),
                      Text(l10n.galleryConvertToPdf),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'favorite',
                child: overflowItem(
                  _allSelectedAreFav
                      ? Icons.favorite_border_rounded
                      : Icons.favorite_rounded,
                  _allSelectedAreFav
                      ? l10n.galleryViewerFavoriteRemove
                      : l10n.galleryViewerFavoriteAdd,
                  iconColor: thalabDangerOnSurface(isDark: _isDark),
                ),
              ),
              PopupMenuItem(
                value: 'tags',
                child: overflowItem(Icons.sell_rounded, l10n.galleryTagsAction),
              ),
            ],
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
      // العنوان عند حافة البداية لا منتصف الشريط، فلا ينزاح نحو الاختصارات.
      centerTitle: false,
      titleSpacing: _inAlbumView ? 0 : 16,
      leading: _inAlbumView
          ? IconButton(
              tooltip: l10n.commonBack,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => _refresh(() => _selectedAlbum = null),
            )
          : null,
      title: Text(
        _inAlbumView
            ? galleryAlbumTitle(l10n, _selectedAlbum!)
            : l10n.gallerySmartTitle,
      ),
      actions: [
        // قائمة الألبومات بلا بحث: الزر هناك كان بلا أثر.
        if (!(_selectedCategory == 3 && _selectedAlbum == null))
          IconButton(
            tooltip: l10n.commonSearch,
            icon: Icon(
              Icons.search_rounded,
              color: ThalabPalette.readable(
                context,
                Theme.of(context).colorScheme.primary,
              ),
            ),
            onPressed: _startSearch,
          ),
        PopupMenuButton<GallerySort>(
          tooltip: l10n.gallerySortTooltip,
          icon: Icon(
            Icons.sort_rounded,
            color: ThalabPalette.readable(
              context,
              Theme.of(context).colorScheme.primary,
            ),
          ),
          color: _cardBg,
          initialValue: _sortType,
          onSelected: (val) async {
            _refresh(() => _sortType = val);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt('gallery_sort_type', val.index);
            if (val != GallerySort.newest) {
              // «الأقدم» وغير الزمني يحتاجان كل العناصر، وإلا كان
              // «الأقدم» أقدمَ أول صفحة محمّلة فقط.
              _loadEverything();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: GallerySort.newest,
              child: Text(l10n.gallerySortNewest),
            ),
            PopupMenuItem(
              value: GallerySort.oldest,
              child: Text(l10n.gallerySortOldest),
            ),
            PopupMenuItem(
              value: GallerySort.nameAsc,
              child: Text(l10n.gallerySortNameAsc),
            ),
            PopupMenuItem(
              value: GallerySort.nameDesc,
              child: Text(l10n.gallerySortNameDesc),
            ),
            PopupMenuItem(
              value: GallerySort.largest,
              child: Text(l10n.gallerySortLargest),
            ),
            PopupMenuItem(
              value: GallerySort.longest,
              child: Text(l10n.gallerySortLongest),
            ),
          ],
        ),
        PopupMenuButton<String>(
          icon: Icon(
            Icons.more_vert_rounded,
            color: ThalabPalette.readable(
              context,
              Theme.of(context).colorScheme.primary,
            ),
          ),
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
                GalleryAlbumSort.values[int.parse(v.substring(11))],
              );
            }
            if (v == 'trash') {
              Navigator.push(
                context,
                ThalabPageRoute(builder: (_) => const GalleryTrashScreen()),
              ).then((_) {
                if (mounted) _loadAssets(silent: true);
              });
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'select',
              child: Row(
                children: [
                  const Icon(Icons.checklist_rounded, size: 20),
                  const SizedBox(width: 10),
                  Text(l10n.galleryMenuSelect),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'cols',
              child: Row(
                children: [
                  const Icon(Icons.grid_view_rounded, size: 20),
                  const SizedBox(width: 10),
                  Text(l10n.galleryMenuThumbSize(_gridColumns)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'trash',
              child: Row(
                children: [
                  const Icon(Icons.delete_outline_rounded, size: 20),
                  const SizedBox(width: 10),
                  Text(AppLocalizations.of(context).galleryTrashTitle),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'refresh',
              child: Row(
                children: [
                  const Icon(Icons.refresh_rounded, size: 20),
                  const SizedBox(width: 10),
                  Text(l10n.galleryMenuRefresh),
                ],
              ),
            ),
            const PopupMenuDivider(),
            for (final g in GalleryGrouping.values)
              PopupMenuItem(
                value: 'group_${g.index}',
                child: Row(
                  children: [
                    Icon(
                      _grouping == g
                          ? Icons.check_rounded
                          : Icons.calendar_view_month_rounded,
                      size: 20,
                      color: _grouping == g
                          ? ThalabPalette.accent(context)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Text(switch (g) {
                      GalleryGrouping.day => AppLocalizations.of(
                        context,
                      ).galleryGroupByDay,
                      GalleryGrouping.month => AppLocalizations.of(
                        context,
                      ).galleryGroupByMonth,
                      GalleryGrouping.none => AppLocalizations.of(
                        context,
                      ).galleryGroupNone,
                    }),
                  ],
                ),
              ),
            if (_selectedCategory == 3 && _selectedAlbum == null) ...[
              const PopupMenuDivider(),
              for (final a in GalleryAlbumSort.values)
                PopupMenuItem(
                  value: 'album_sort_${a.index}',
                  child: Row(
                    children: [
                      Icon(
                        _albumSort == a
                            ? Icons.check_rounded
                            : Icons.photo_album_rounded,
                        size: 20,
                        color: _albumSort == a
                            ? ThalabPalette.accent(context)
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Text(switch (a) {
                        GalleryAlbumSort.countDesc => AppLocalizations.of(
                          context,
                        ).galleryAlbumSortCount,
                        GalleryAlbumSort.nameAsc => AppLocalizations.of(
                          context,
                        ).galleryAlbumSortName,
                        GalleryAlbumSort.recentFirst => AppLocalizations.of(
                          context,
                        ).galleryAlbumSortRecent,
                      }),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildBody(
    List<AssetEntity> list,
    List<GalleryDuplicateGroup> dupGroups,
  ) {
    final showAlbums = _selectedCategory == 3 && _selectedAlbum == null;
    // لو المحتوى المفلتر (فيديوهات/بحث...) أقصر من الشاشة نكمّل التحميل تلقائيًا
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || showAlbums || _loadingMore || !_hasMoreToLoad) {
        return;
      }
      if (_scroll.hasClients && _scroll.position.maxScrollExtent < 700) {
        _loadMore();
      }
    });
    // التجميع الزمني لا معنى له مع ترتيب الاسم، ولا عند اختيار «بدون تجميع»
    final grouped =
        !showAlbums &&
        list.isNotEmpty &&
        !_flatSort &&
        _grouping != GalleryGrouping.none &&
        _selectedCategory != 8 &&
        _selectedCategory != 9;
    // أقسام الذكريات بالسنة / المكررات بالمجموعة (بلا بحث؛ البحث شبكة مسطحة)
    final sectioned =
        !showAlbums &&
        !_searching &&
        list.isNotEmpty &&
        (_selectedCategory == 8 || _selectedCategory == 9);
    // التجميع الزمني مخزَّن بهوية القائمة المعروضة (ثابتة من
    // ذاكرة _displayedAssets ما لم تتغير المدخلات) ونوع التجميع
    // واليوم، فلا يُعاد مسح تواريخ المكتبة في كل إعادة بناء.
    final List<GalleryDateGroup> groups;
    if (!grouped) {
      groups = const <GalleryDateGroup>[];
    } else {
      final now = DateTime.now();
      final key = (list, _grouping, now.year, now.month, now.day);
      if (key == _groupsKey) {
        groups = _groupsCache;
      } else {
        groups = groupGalleryIndices(
          list.map((a) => a.createDateTime).toList(),
          _grouping,
          now: now,
        );
        _groupsKey = key;
        _groupsCache = groups;
      }
    }

    return Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: RefreshIndicator(
        color: ThalabPalette.accent(context),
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
              if (!_inAlbumView && !_searching)
                SliverToBoxAdapter(child: _statsCard()),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedBarDelegate(
                  height: 58,
                  background: ThalabPalette.background(context),
                  child: _categoryBar(),
                ),
              ),
              if (_searching && !showAlbums)
                SliverToBoxAdapter(child: _filterBar(list.length)),
              if (!_inAlbumView && !_searching && _selectedCategory >= 7)
                SliverToBoxAdapter(child: _organizeHeader(list, dupGroups)),
              if (showAlbums)
                _albumsSliver()
              else if (list.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _emptyState())
              else if (sectioned)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
                  sliver: _organizeSectionsSliver(list, dupGroups),
                )
              else if (!grouped)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
                  sliver: _gridSliver(
                    list,
                    List<int>.generate(list.length, (i) => i),
                    positionCacheKey: list,
                  ),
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
                                  galleryCountLabel(
                                    AppLocalizations.of(context),
                                    g.indices.length,
                                  ),
                                ),
                            allSelected:
                                _isSelectionMode &&
                                g.indices.every(
                                  (i) => _selected.containsKey(list[i].id),
                                ),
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
                          strokeWidth: 2,
                          color: ThalabPalette.accent(context),
                        ),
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
