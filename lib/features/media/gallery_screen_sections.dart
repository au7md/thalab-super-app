part of 'gallery_screen.dart';

/// امتداد حالة المعرض: الحالات الفارغة/الإذن، بطاقات الألبومات
/// العادية وشبكتها، وشبكة الوسائط. نقل حرفي من
/// gallery_screen.dart (تقسيم ملف كبير) بلا تغيير سلوك — الامتداد
/// في نفس المكتبة فيصل للخصوصيات كما كانت داخل الصنف.
extension _GalleryScreenSections on _GalleryScreenState {
  Widget _emptyState() {
    final l10n = AppLocalizations.of(context);
    String msg;
    if (_searching && (_query.trim().isNotEmpty || _filter.isActive)) {
      msg = AppLocalizations.of(context).gallerySearchNoResults;
    } else if (_selectedCategory == 5) {
      msg = l10n.galleryEmptyScreenshots;
    } else if (_selectedCategory == 6) {
      msg = l10n.galleryEmptyThalabEdits;
    } else if (_selectedCategory == 4) {
      msg = l10n.galleryEmptyFavorites;
    } else if (_selectedCategory == 7) {
      msg = _selectedTag == null
          ? l10n.galleryTagsEmpty
          : l10n.galleryTagsEmptyForTag(_selectedTag!);
    } else if (_selectedCategory == 8) {
      msg = AppLocalizations.of(context).galleryMemoriesEmpty;
    } else if (_selectedCategory == 9) {
      msg = AppLocalizations.of(context).galleryDuplicatesEmpty;
    } else {
      msg = l10n.galleryEmptySection;
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FoxMascot(size: 96, mood: FoxMood.sleepy),
            const SizedBox(height: 14),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: thalabMuted(context),
                fontSize: 14,
                height: 1.6,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionPlaceholder() {
    final l10n = AppLocalizations.of(context);
    // حالة موحدة قابلة للتمرير بدل عمود ثابت يفيض شاشة صغيرة/خطًا مكبرًا.
    return FoxEmptyState(
      mood: FoxMood.camera,
      title: l10n.galleryPermissionTitle,
      subtitle: l10n.galleryPermissionBody,
      action: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: ThalabPalette.accent(context),
          foregroundColor: ThalabPalette.onAccent(context),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: () async {
          final ps = await PhotoManager.requestPermissionExtend();
          if (!ps.isAuth && !ps.hasAccess) {
            // GAL-02: الإعدادات خارج التطبيق، والتحميل الآن
            // يسبق أي منح؛ إعادة الفحص عند العودة (resumed)
            // في الشاشة تتكفل بمن منح من هناك.
            await PhotoManager.openSetting();
            return;
          }
          _loadAssets();
        },
        icon: const Icon(Icons.lock_open_rounded),
        label: Text(
          l10n.galleryPermissionGrant,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  /// الألبومات العادية كما هي بتصميمها.
  Widget _albumsSliver() {
    if (_albums.isEmpty) {
      return SliverFillRemaining(hasScrollBody: false, child: _emptyState());
    }
    return _regularAlbumsSliver();
  }

  Widget _regularAlbumsSliver() {
    // ترتيب العرض فقط؛ _albums تبقى كما حُمّلت حتى لا يضيع الغلاف/العدد
    final order = sortedAlbumIndices(
      _albums
          .map(
            (m) => GalleryAlbumSortKey(
              name: galleryAlbumTitle(AppLocalizations.of(context), m),
              isAll: m.path.isAll,
              count: m.count,
              latest: m.cover?.createDateTime,
            ),
          )
          .toList(),
      _albumSort,
    );
    final albums = order.map((i) => _albums[i]).toList();
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.92,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final meta = albums[index];
          return FadeSlideIn(
            delay: Duration(milliseconds: (index % 8) * 45),
            child: PressableScale(
              semanticLabel: AppLocalizations.of(context)
                  .galleryAlbumCardSemantic(
                    galleryAlbumTitle(AppLocalizations.of(context), meta),
                    galleryCountLabel(AppLocalizations.of(context), meta.count),
                  ),
              onTap: () => _openAlbum(meta),
              child: Container(
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(21),
                        ),
                        child: meta.cover == null
                            ? Container(
                                decoration: BoxDecoration(
                                  gradient: ThalabPalette.heroGradient(context),
                                ),
                                child: Icon(
                                  Icons.folder_rounded,
                                  size: 42,
                                  color: ThalabPalette.onHero(context),
                                ),
                              )
                            : AssetThumb(asset: meta.cover!, size: 360),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            galleryAlbumTitle(
                              AppLocalizations.of(context),
                              meta,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ThalabPalette.accent(context)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              galleryCountLabel(
                                AppLocalizations.of(context),
                                meta.count,
                              ),
                              style: TextStyle(
                                color: thalabReadableOnSurface(
                                  ThalabPalette.accent(context),
                                  isDark: _isDark,
                                ),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (meta.cover != null) ...[
                            const SizedBox(height: 5),
                            Text(
                              AppLocalizations.of(context).galleryAlbumLatest(
                                galleryDayMonthLabel(
                                  AppLocalizations.of(context),
                                  meta.cover!.createDateTime,
                                  now: DateTime.now(),
                                ),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: thalabMuted(context),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }, childCount: albums.length),
      ),
    );
  }

  Widget _gridSliver(
    List<AssetEntity> list,
    List<int> indices, {
    Object? positionCacheKey,
  }) {
    // مفتاح بالمعرّف: حالة البلاطة (مصغّرة/فشل) تتبع الأصل عند
    // إعادة الترتيب أو الحذف، لا موضعها في الشبكة. الخريطة
    // مخزَّنة بهوية مفتاحها وقائمتها وطول مؤشراتها: بناؤها من
    // جديد (مفاتيح نصية بحجم المكتبة) في كل إعادة بناء كان
    // كلفة صامتة مع كل تحديد عنصر.
    final cacheKey = positionCacheKey ?? indices;
    final slot = identityHashCode(cacheKey);
    final hit = _posCache[slot];
    final Map<String, int> positionById;
    if (hit != null &&
        identical(hit.$1, cacheKey) &&
        identical(hit.$2, list) &&
        hit.$3 == indices.length) {
      positionById = hit.$4;
    } else {
      positionById = {
        for (var j = 0; j < indices.length; j++) list[indices[j]].id: j,
      };
      if (_posCache.length >= 128) _posCache.clear();
      _posCache[slot] = (cacheKey, list, indices.length, positionById);
    }
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _gridColumns,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, j) => GalleryMediaTile(
          key: ValueKey(list[indices[j]].id),
          asset: list[indices[j]],
          isFav: _favoriteIds.contains(list[indices[j]].id),
          isSelected: _selected.containsKey(list[indices[j]].id),
          selectionMode: _isSelectionMode,
          columns: _gridColumns,
          onToggle: _toggleSelection,
          onOpen: () => _openViewer(list, indices[j]),
        ),
        childCount: indices.length,
        findChildIndexCallback: (key) =>
            key is ValueKey<String> ? positionById[key.value] : null,
      ),
    );
  }
}

class _PinnedBarDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Color background;
  final Widget child;
  _PinnedBarDelegate({
    required this.height,
    required this.background,
    required this.child,
  });

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: overlapsContent
          ? background.withValues(alpha: 0.96)
          : Colors.transparent,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedBarDelegate old) =>
      old.child != child ||
      old.background != background ||
      old.height != height;
}

class _MiniStatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String count;
  final VoidCallback onTap;

  const _MiniStatChip({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: ConstrainedBox(
        // هدف لمس لا يقل عن 48×48 رغم صغر المحتوى البصري
        constraints: const BoxConstraints(
          minWidth: ThalabTouch.min,
          minHeight: ThalabTouch.min,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: ThalabPalette.onHero(context)),
                  const SizedBox(width: 4),
                  Text(
                    count,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: ThalabPalette.onHero(context),
                    ),
                  ),
                ],
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: ThalabPalette.onHero(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
