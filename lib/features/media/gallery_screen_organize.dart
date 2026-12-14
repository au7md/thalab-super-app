part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenOrganize on _GalleryScreenState {
  Widget _organizeHeader(List<AssetEntity> list) {
    final l10n = AppLocalizations.of(context);
    if (_selectedCategory == 10) {
      final rule = _selectedSmartAlbum;
      if (rule == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(
            ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                smartAlbumRuleSummary(l10n, rule),
                style: const TextStyle(
                    fontSize: ThalabType.bodyLg, fontWeight: ThalabType.heavy),
              ),
            ),
            const SizedBox(height: ThalabSpacing.xs),
            Text(l10n.gallerySmartHeaderNote,
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5)),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _createOrEditSmartAlbum(rule),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(l10n.gallerySmartEditAction(rule.name)),
                ),
                TextButton.icon(
                  onPressed: () => _deleteSmartAlbum(rule),
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 18,
                      color: thalabDangerOnSurface(isDark: _isDark)),
                  label: Text(l10n.gallerySmartDeleteAction(rule.name),
                      style: TextStyle(
                          color: thalabDangerOnSurface(isDark: _isDark))),
                ),
              ],
            ),
          ],
        ),
      );
    }
    if (_selectedCategory == 7) {
      final tags = _tags.allTags;
      if (tags.isEmpty) return const SizedBox.shrink();
      Widget chip(String label, bool selected, VoidCallback onTap,
              {String? semantics}) =>
          Semantics(
            label: semantics,
            button: true,
            selected: selected,
            child: AnimatedContainer(
              duration: ThalabMotion.effective(context, ThalabMotion.press),
              curve: ThalabMotion.enter,
              child: ChoiceChip(
                label: Text(label),
                selected: selected,
                onSelected: (_) => onTap(),
              ),
            ),
          );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
            ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
        child: Row(
          children: [
            chip(l10n.galleryTagsAll, _selectedTag == null,
                () => _refresh(() => _selectedTag = null)),
            for (final entry in tags) ...[
              const SizedBox(width: ThalabSpacing.md),
              // عدّاد الشريحة بلا المخفي: عدّ يشمله كان سيسرّب
              // وجود عناصر مخفية موسومة بهذا الوسم.
              chip(
                '${entry.tag} (${_tags.assetIdsForTag(entry.tag).where((id) => !_isHidden(id)).length})',
                _selectedTag != null &&
                    galleryTagKey(_selectedTag!) == galleryTagKey(entry.tag),
                () => _refresh(() => _selectedTag = entry.tag),
                semantics: l10n.galleryTagChipSemantics(
                  entry.tag,
                  '${_tags.assetIdsForTag(entry.tag).where((id) => !_isHidden(id)).length}',
                ),
              ),
            ],
          ],
        ),
      );
    }
    final String title;
    final String? note;
    if (_selectedCategory == 8) {
      title = l10n.galleryMemoriesHeader('${list.length}');
      note = list.isEmpty
          ? null
          : galleryDayMonthLabel(l10n, DateTime.now(), now: DateTime.now());
    } else {
      final groups =
          findGalleryDuplicates(_allAssets
            .where((a) => !_isHidden(a.id))
            .map(_assetMetaOf)
            .toList());
      title =
          l10n.galleryDuplicatesHeader('${groups.length}', '${list.length}');
      note = l10n.galleryDuplicatesNote;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          ThalabSpacing.xxxl, ThalabSpacing.md, ThalabSpacing.xxxl, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(title,
                style: const TextStyle(
                    fontSize: ThalabType.bodyLg, fontWeight: ThalabType.heavy)),
          ),
          if (note != null) ...[
            const SizedBox(height: ThalabSpacing.xs),
            Text(note,
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5)),
          ],
          if (_selectedCategory == 9 && list.isNotEmpty)
            _dupVerifyControls(list),
        ],
      ),
    );
  }

  Widget _dupVerifyControls(List<AssetEntity> list) {
    final l10n = AppLocalizations.of(context);
    final groups = findGalleryDuplicates(_allAssets
            .where((a) => !_isHidden(a.id))
            .map(_assetMetaOf)
            .toList());
    final reclaimable = galleryDupReclaimableBytes(
      [
        for (final g in groups) galleryDupKeepPlan(g.items, _favoriteIds),
      ],
      _dupEvidence,
    );
    return Padding(
      padding: const EdgeInsets.only(top: ThalabSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            switchInCurve: ThalabMotion.enter,
            switchOutCurve: ThalabMotion.exit,
            child: _verifyingDups
                ? Row(
                    key: const ValueKey('verifying'),
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: ThalabSpacing.md),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            l10n.galleryDupVerifying(
                                '$_verifyDone', '$_verifyTotal'),
                            style: const TextStyle(
                                fontSize: ThalabType.bodySm,
                                fontWeight: ThalabType.semibold),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _verifyToken++,
                        child: Text(l10n.commonCancel),
                      ),
                    ],
                  )
                : Semantics(
                    key: const ValueKey('verify'),
                    button: true,
                    label: l10n.galleryDupVerify,
                    child: OutlinedButton.icon(
                      onPressed: _verifyDuplicates,
                      icon: const Icon(Icons.fact_check_rounded, size: 18),
                      label: Text(l10n.galleryDupVerify),
                    ),
                  ),
          ),
          if (reclaimable != null) ...[
            const SizedBox(height: ThalabSpacing.sm),
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.galleryDupReclaimable(_formatBytes(reclaimable)),
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _verifyDuplicates() async {
    if (_verifyingDups) return;
    final l10n = AppLocalizations.of(context);
    final byId = {for (final a in _allAssets) a.id: a};
    final candidates =
        findGalleryDuplicates(_allAssets
            .where((a) => !_isHidden(a.id))
            .map(_assetMetaOf)
            .toList())
            .expand((g) => g.items)
            .map((m) => byId[m.id])
            .whereType<AssetEntity>()
            // ما تعذّرت قراءته سابقًا يُعاد محاولته بضغطة جديدة صريحة
            .where((a) => !_dupEvidence.containsKey(a.id))
            .toList();
    if (candidates.isEmpty) {
      _snack(l10n.galleryDupVerifyDone('${_dupEvidence.length}'));
      return;
    }
    final token = ++_verifyToken;
    _refresh(() {
      _dupUnreadable.removeAll(candidates.map((a) => a.id));
      _verifyingDups = true;
      _verifyDone = 0;
      _verifyTotal = candidates.length;
    });
    var done = 0;
    for (final asset in candidates) {
      if (_disposed || token != _verifyToken) break;
      final evidence = await _readDupEvidence(asset);
      if (_disposed || token != _verifyToken) break;
      done++;
      if (mounted) {
        _refresh(() {
          if (evidence != null) {
            _dupEvidence[asset.id] = evidence;
          } else {
            _dupUnreadable.add(asset.id);
          }
          _verifyDone = done;
        });
      }
    }
    if (_disposed || !mounted) return;
    final cancelled = token != _verifyToken;
    _refresh(() => _verifyingDups = false);
    _snack(cancelled
        ? l10n.galleryDupVerifyCancelled
        : l10n.galleryDupVerifyDone('$done'));
  }

  Future<GalleryDupEvidence?> _readDupEvidence(AssetEntity asset) async {
    try {
      final File? file = await asset.originFile ?? await asset.file;
      if (file == null) return null;
      final size = await file.length();
      if (size <= 0) return null;
      final chunks = <List<int>>[];
      for (final (start, end) in galleryDupSampleRanges(size)) {
        final bytes = <int>[];
        await for (final part in file.openRead(start, end)) {
          bytes.addAll(part);
          if (bytes.length > end - start) break;
        }
        if (bytes.length != end - start) return null; // ملف تغيّر أثناء القراءة
        chunks.add(bytes);
      }
      return GalleryDupEvidence(size, galleryDupFingerprint(size, chunks));
    } catch (e) {
      debugPrint('dup evidence ${asset.id}: $e');
      return null;
    }
  }

  void _selectDupExtras(GalleryDupKeepPlan plan) {
    final byId = {for (final a in _allAssets) a.id: a};
    final extras =
        plan.extraIds.map((id) => byId[id]).whereType<AssetEntity>().toList();
    if (extras.isEmpty) return;
    Haptics.selectionClick();
    _refresh(() {
      for (final a in extras) {
        _selected[a.id] = a;
      }
      _isSelectionMode = true;
    });
    _snack(AppLocalizations.of(context)
        .galleryDupExtrasSelected('${extras.length}'));
  }

  Widget _organizeSectionsSliver(List<AssetEntity> list) {
    final indexById = {for (var i = 0; i < list.length; i++) list[i].id: i};
    List<int> indicesOf(Iterable<String> ids) =>
        ids.map((id) => indexById[id]).whereType<int>().toList();
    if (_selectedCategory == 8) {
      final sections = groupGalleryMemoriesByYear(
        galleryMemoriesOnThisDay(_allAssets.map(_assetMetaOf).toList(),
            today: DateTime.now()),
        today: DateTime.now(),
      );
      return SliverMainAxisGroup(
        slivers: [
          for (final section in sections) ...[
            SliverToBoxAdapter(child: _memorySectionHeader(section)),
            _gridSliver(list, indicesOf(section.items.map((m) => m.id))),
          ],
        ],
      );
    }
    final groups = findGalleryDuplicates(_allAssets
            .where((a) => !_isHidden(a.id))
            .map(_assetMetaOf)
            .toList());
    return SliverMainAxisGroup(
      slivers: [
        for (final group in groups) ...[
          SliverToBoxAdapter(child: _dupGroupHeader(group)),
          _gridSliver(list, indicesOf(group.items.map((m) => m.id))),
        ],
      ],
    );
  }

  Widget _memorySectionHeader(GalleryMemorySection section) {
    final l10n = AppLocalizations.of(context);
    final label = '${_yearsAgoLabel(section.yearsAgo)} — '
        '${galleryDayMonthLabel(l10n, section.anchor, now: DateTime.now())}';
    return Semantics(
      header: true,
      label:
          l10n.galleryMemorySectionSemantic(label, '${section.items.length}'),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
          child: Row(
            children: [
              Icon(Icons.history_rounded,
                  size: 18,
                  color: thalabReadableOnSurface(const Color(0xFFDB2777),
                      isDark: _isDark)),
              const SizedBox(width: ThalabSpacing.md),
              Text(label,
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: ThalabType.heavy)),
              const SizedBox(width: ThalabSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFDB2777).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('${section.items.length}',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: ThalabType.bold,
                        color: thalabReadableOnSurface(
                            const Color(0xFFDB2777),
                            isDark: _isDark))),
              ),
              const SizedBox(width: ThalabSpacing.lg),
              Expanded(
                child: Container(
                  height: 1.2,
                  color: const Color(0xFFDB2777).withValues(alpha: 0.2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dupGroupHeader(GalleryDuplicateGroup group) {
    final l10n = AppLocalizations.of(context);
    final plan = galleryDupKeepPlan(group.items, _favoriteIds);
    final keep = group.items.firstWhere((m) => m.id == plan.keepId);
    final verdict = assessGalleryDupGroup(
      group.items.map((m) => m.id).toList(),
      _dupEvidence,
      unreadableIds: _dupUnreadable,
    );
    final title = l10n.galleryDupGroupTitle('${group.items.length}');
    final reason = group.reason == GalleryDuplicateReason.sameNameAndDimensions
        ? l10n.galleryDupReasonName
        : l10n.galleryDupReasonMoment;
    final keepLabel = plan.keepIsFavorite
        ? l10n.galleryDupKeepFavorite(keep.title)
        : l10n.galleryDupKeepOldest(keep.title);
    final first = group.items.first;
    final dims = '${first.width}×${first.height}'
        '${first.isVideo ? ' • ${galleryFormatDuration(first.durationSeconds)}' : ''}';
    final (verdictText, verdictColor) = switch (verdict) {
      GalleryDupVerdict.sameSizeAndSample => (
          l10n.galleryDupVerdictSame,
          thalabReadableOnSurface(const Color(0xFF1E7E6C), isDark: _isDark)
        ),
      GalleryDupVerdict.differentSize => (
          l10n.galleryDupVerdictDiffSize,
          thalabReadableOnSurface(const Color(0xFFB45309), isDark: _isDark)
        ),
      GalleryDupVerdict.differentSample => (
          l10n.galleryDupVerdictDiffSample,
          thalabReadableOnSurface(const Color(0xFFB45309), isDark: _isDark)
        ),
      GalleryDupVerdict.unreadable => (
          l10n.galleryDupVerdictUnreadable,
          thalabMuted(context)
        ),
      GalleryDupVerdict.unverified => (null, thalabMuted(context)),
    };
    final knownSizes = group.items
        .map((m) => _dupEvidence[m.id]?.sizeBytes)
        .whereType<int>()
        .toSet();
    final canSelectExtras = plan.extraIds.isNotEmpty &&
        verdict != GalleryDupVerdict.differentSize &&
        verdict != GalleryDupVerdict.differentSample;
    return Container(
      margin: const EdgeInsets.fromLTRB(0, 14, 0, 8),
      padding: const EdgeInsets.all(ThalabSpacing.xl),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(ThalabRadius.md),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: l10n.galleryDupGroupSemantic(title, reason, keepLabel),
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.content_copy_rounded,
                          size: 18,
                          color: thalabReadableOnSurface(
                              const Color(0xFF475569),
                              isDark: _isDark)),
                      const SizedBox(width: ThalabSpacing.md),
                      Expanded(
                        child: Text(title,
                            style: const TextStyle(
                                fontSize: ThalabType.bodyLg,
                                fontWeight: ThalabType.heavy)),
                      ),
                      Text(dims,
                          style: TextStyle(
                              color: thalabMuted(context),
                              fontSize: ThalabType.captionLg,
                              fontWeight: ThalabType.semibold)),
                    ],
                  ),
                  const SizedBox(height: ThalabSpacing.xs),
                  Text('$reason • $keepLabel',
                      style: TextStyle(
                          color: thalabMuted(context),
                          fontSize: ThalabType.captionLg,
                          height: 1.5)),
                  if (knownSizes.length == 1)
                    Text(
                        l10n.galleryDupSizeEach(
                            _formatBytes(knownSizes.single)),
                        style: TextStyle(
                            color: thalabMuted(context),
                            fontSize: ThalabType.captionLg,
                            height: 1.5)),
                ],
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            switchInCurve: ThalabMotion.enter,
            switchOutCurve: ThalabMotion.exit,
            child: verdictText == null
                ? const SizedBox.shrink(key: ValueKey('no-verdict'))
                : Padding(
                    key: ValueKey(verdict),
                    padding: const EdgeInsets.only(top: ThalabSpacing.sm),
                    child: Semantics(
                      liveRegion: true,
                      child: Row(
                        children: [
                          Icon(
                            verdict == GalleryDupVerdict.sameSizeAndSample
                                ? Icons.check_circle_rounded
                                : Icons.info_rounded,
                            size: 16,
                            color: verdictColor,
                          ),
                          const SizedBox(width: ThalabSpacing.sm),
                          Expanded(
                            child: Text(verdictText,
                                style: TextStyle(
                                    color: verdictColor,
                                    fontSize: ThalabType.captionLg,
                                    fontWeight: ThalabType.semibold,
                                    height: 1.5)),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          if (plan.extraIds.isNotEmpty) ...[
            const SizedBox(height: ThalabSpacing.md),
            Semantics(
              button: true,
              enabled: canSelectExtras,
              label: l10n.galleryDupSelectExtras('${plan.extraIds.length}'),
              child: FilledButton.tonalIcon(
                onPressed:
                    canSelectExtras ? () => _selectDupExtras(plan) : null,
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: Text(
                    l10n.galleryDupSelectExtras('${plan.extraIds.length}')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
