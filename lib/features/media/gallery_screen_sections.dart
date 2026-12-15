part of 'gallery_screen.dart';

/// امتداد حالة المعرض: الحالات الفارغة/الإذن، بطاقات الألبومات
/// العادية والذكية وشبكتها، وشبكة الوسائط. نقل حرفي من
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
    } else if (_selectedCategory == 10) {
      final l10n = AppLocalizations.of(context);
      final rule = _selectedSmartAlbum;
      msg = rule == null
          ? l10n.gallerySmartEmpty
          : l10n.gallerySmartAlbumEmpty(rule.name);
    } else if (_inPrivateCategory) {
      msg = '${l10n.privateAlbumEmptyTitle}\n${l10n.privateAlbumEmptyBody}';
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
                  fontWeight: FontWeight.w600),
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
          backgroundColor: GallerySunny.orange,
          foregroundColor: GallerySunny.ink,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: () async {
          final ps = await PhotoManager.requestPermissionExtend();
          if (!ps.isAuth && !ps.hasAccess) {
            await PhotoManager.openSetting();
          }
          _loadAssets();
        },
        icon: const Icon(Icons.lock_open_rounded),
        label: Text(l10n.galleryPermissionGrant,
            style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  /// بطاقة ألبوم ذكي: غلاف أول عضو مطابق، شارة «ذكي»، عدد الأعضاء
  /// في المحمّل (بـ«+» إن لم تكتمل المكتبة)، وملخص القواعد نفسه.
  /// أزرار التحرير/الحذف خارج منطقة الفتح دلاليًا حتى يصلها قارئ
  /// الشاشة زرًّا زرًّا.
  Widget _smartAlbumCard(SmartAlbumRule rule, int index) {
    final l10n = AppLocalizations.of(context);
    final members = _smartMembers(rule);
    final partial = _allAssets.length < _allTotal;
    final countLabel = partial
        ? l10n.gallerySmartCountPartial('${members.length}')
        : galleryCountLabel(l10n, members.length);
    final summary = smartAlbumRuleSummary(l10n, rule);
    return FadeSlideIn(
      delay: Duration(milliseconds: (index % 8) * 45),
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
              child: PressableScale(
                semanticLabel: l10n.gallerySmartCardSemantic(
                    rule.name, countLabel, summary),
                onTap: () => _openSmartAlbum(rule),
                onLongPress: () => _createOrEditSmartAlbum(rule),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(21)),
                        child: members.isEmpty
                            ? Container(
                                color: _borderColor.withValues(alpha: 0.3),
                                child: Icon(Icons.auto_awesome_rounded,
                                    size: 42, color: GallerySunny.orange),
                              )
                            : AssetThumb(asset: members.first, size: 360),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  rule.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: GallerySunny.ember
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome_rounded,
                                        size: 12,
                                        color: thalabReadableOnSurface(
                                            GallerySunny.ember,
                                            isDark: _isDark)),
                                    const SizedBox(width: 3),
                                    Text(l10n.gallerySmartBadge,
                                        style: TextStyle(
                                            color: thalabReadableOnSurface(
                                                GallerySunny.ember,
                                                isDark: _isDark),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(countLabel,
                              style: TextStyle(
                                  color: thalabReadableOnSurface(
                                      GallerySunny.orange,
                                      isDark: _isDark),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(
                            summary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: thalabMuted(context),
                                fontSize: 10.5,
                                height: 1.4,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _createOrEditSmartAlbum(rule),
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: Text(l10n.gallerySmartEditAction(rule.name),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                IconButton(
                  tooltip: l10n.gallerySmartDeleteAction(rule.name),
                  onPressed: () => _deleteSmartAlbum(rule),
                  icon: Icon(Icons.delete_outline_rounded,
                      color: thalabDangerOnSurface(isDark: _isDark)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _smartAlbumsGridSliver() {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) =>
              _smartAlbumCard(_smartAlbums.albums[index], index),
          childCount: _smartAlbums.length,
        ),
      ),
    );
  }

  /// فئة الألبومات الذكية: شرح صادق، زر إنشاء، وبطاقات الألبومات.
  Widget _smartAlbumsSliver() {
    final l10n = AppLocalizations.of(context);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(l10n.gallerySmartSectionTitle,
                      style: const TextStyle(
                          fontSize: ThalabType.bodyLg,
                          fontWeight: ThalabType.heavy)),
                ),
                const SizedBox(height: ThalabSpacing.xs),
                Text(l10n.gallerySmartHeaderNote,
                    style: TextStyle(
                        color: thalabMuted(context),
                        fontSize: ThalabType.captionLg,
                        height: 1.5)),
                const SizedBox(height: ThalabSpacing.md),
                FilledButton.icon(
                  onPressed: () => _createOrEditSmartAlbum(),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.gallerySmartCreate),
                ),
                if (_smartAlbums.isEmpty) ...[
                  const SizedBox(height: ThalabSpacing.huge),
                  Text(l10n.gallerySmartEmpty,
                      style: TextStyle(
                          color: thalabMuted(context),
                          fontSize: ThalabType.body,
                          height: 1.6,
                          fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
        ),
        if (!_smartAlbums.isEmpty) _smartAlbumsGridSliver(),
        const SliverToBoxAdapter(child: SizedBox(height: 112)),
      ],
    );
  }

  /// شاشة قفل «ألبومي الخاص»: لا مصغّرات ولا أعداد ولا أسماء
  /// ملفات قبل المصادقة — أيقونة ونص صادق وزر فتح فقط.
  Widget _privateLocked() {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 110),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GallerySunnyEntrance(
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [GallerySunny.orange, GallerySunny.peach],
                    begin: AlignmentDirectional.topEnd,
                    end: AlignmentDirectional.bottomStart,
                  ),
                  border: Border.all(
                      color: GallerySunny.gold.withValues(alpha: 0.65),
                      width: 2),
                ),
                child: const Icon(
                  Icons.lock_rounded,
                  size: 48,
                  color: GallerySunny.ink,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                l10n.privateAlbumLockedTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.privateAlbumLockedBody,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: thalabMuted(context),
                fontSize: 14,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: GallerySunny.orange,
                foregroundColor: GallerySunny.ink,
                minimumSize: const Size(0, 52),
                padding: const EdgeInsets.symmetric(horizontal: 24),
              ),
              onPressed: _privateAuthBusy ? null : _unlockPrivate,
              icon: const Icon(Icons.fingerprint_rounded),
              label: Text(l10n.privateAlbumUnlock),
            ),
          ],
        ),
      ),
    );
  }

  /// رأس «ألبومي الخاص» مفتوحًا: صدق الإخفاء، قفل فوري، وقائمة
  /// الألبومات المخفية كاملة بإظهار كلٍّ منها.
  Widget _privateHeader() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.visibility_off_rounded, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.privateAlbumHonestNote,
                  style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _lockPrivate,
                icon: const Icon(Icons.lock_rounded, size: 18),
                label: Text(l10n.privateAlbumLockNow),
              ),
            ],
          ),
          if (_private.albumIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Semantics(
              header: true,
              child: Text(
                l10n.privateAlbumHiddenAlbumsTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final albumId in _private.albumIds)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_album_rounded),
                title: Text(_privateAlbumNames[albumId] ?? albumId),
                trailing: TextButton(
                  onPressed: () => _unhideAlbum(albumId),
                  child: Text(l10n.privateAlbumUnhideAlbum),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// الألبومات العادية، وقبلها الألبومات الذكية بشارتها (G1: تظهر
  /// بجانب الألبومات العادية لا في جزيرة منفصلة).
  Widget _albumsSliver() {
    if (_albums.isEmpty && _smartAlbums.isEmpty) {
      return SliverFillRemaining(hasScrollBody: false, child: _emptyState());
    }
    final l10n = AppLocalizations.of(context);
    return SliverMainAxisGroup(
      slivers: [
        if (!_smartAlbums.isEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
              child: Semantics(
                header: true,
                child: Text(l10n.gallerySmartSectionTitle,
                    style: const TextStyle(
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.heavy)),
              ),
            ),
          ),
          _smartAlbumsGridSliver(),
        ],
        if (_albums.isNotEmpty) _regularAlbumsSliver(),
      ],
    );
  }

  Widget _regularAlbumsSliver() {
    // ترتيب العرض فقط؛ _albums تبقى كما حُمّلت حتى لا يضيع الغلاف/العدد
    final order = sortedAlbumIndices(
      _albums
          .map((m) => GalleryAlbumSortKey(
                name: galleryAlbumTitle(AppLocalizations.of(context), m),
                isAll: m.path.isAll,
                count: m.count,
                latest: m.cover?.createDateTime,
              ))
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
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final meta = albums[index];
            return FadeSlideIn(
              delay: Duration(milliseconds: (index % 8) * 45),
              child: PressableScale(
                semanticLabel:
                    AppLocalizations.of(context).galleryAlbumCardSemantic(
                  galleryAlbumTitle(AppLocalizations.of(context), meta),
                  galleryCountLabel(AppLocalizations.of(context), meta.count),
                ),
                onTap: () => _openAlbum(meta),
                onLongPress:
                    meta.path.isAll ? null : () => _hideAlbum(meta),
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
                              top: Radius.circular(21)),
                          child: meta.cover == null
                              ? Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        GallerySunny.orange,
                                        GallerySunny.peach
                                      ],
                                      begin: AlignmentDirectional.topEnd,
                                      end: AlignmentDirectional.bottomStart,
                                    ),
                                  ),
                                  child: const Icon(Icons.folder_rounded,
                                      size: 42, color: GallerySunny.ink),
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
                                  AppLocalizations.of(context), meta),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: GallerySunny.orange
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                galleryCountLabel(
                                    AppLocalizations.of(context), meta.count),
                                style: TextStyle(
                                    color: thalabReadableOnSurface(
                                        GallerySunny.orange,
                                        isDark: _isDark),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700),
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
                                    fontWeight: FontWeight.w600),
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
          },
          childCount: albums.length,
        ),
      ),
    );
  }

  Widget _gridSliver(List<AssetEntity> list, List<int> indices) {
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _gridColumns,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, j) => GalleryMediaTile(
          asset: list[indices[j]],
          isFav: _favoriteIds.contains(list[indices[j]].id),
          isSelected: _selected.containsKey(list[indices[j]].id),
          selectionMode: _isSelectionMode,
          columns: _gridColumns,
          onToggle: _toggleSelection,
          onOpen: () => _openViewer(list, indices[j]),
        ),
        childCount: indices.length,
      ),
    );
  }
}

class _PinnedBarDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Color background;
  final Widget child;
  _PinnedBarDelegate(
      {required this.height, required this.background, required this.child});

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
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
            minWidth: ThalabTouch.min, minHeight: ThalabTouch.min),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: GallerySunny.emberDeep),
                const SizedBox(width: 4),
                Text(count,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: GallerySunny.ink)),
              ],
            ),
            Text(label,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: GallerySunny.ink)),
            ],
          ),
        ),
      ),
    );
  }
}
