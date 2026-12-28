part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenOrganize on _GalleryScreenState {
  Widget _organizeHeader(
    List<AssetEntity> list,
    List<GalleryDuplicateGroup> dupGroups,
  ) {
    final l10n = AppLocalizations.of(context);
    if (_selectedCategory == 7) {
      final tags = _tags.allTags;
      if (tags.isEmpty) return const SizedBox.shrink();
      Widget chip(
        String label,
        bool selected,
        VoidCallback onTap, {
        String? semantics,
      }) => Semantics(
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
          ThalabSpacing.xxxl,
          ThalabSpacing.md,
          ThalabSpacing.xxxl,
          0,
        ),
        child: Row(
          children: [
            chip(
              l10n.galleryTagsAll,
              _selectedTag == null,
              () => _refresh(() => _selectedTag = null),
            ),
            for (final entry in tags) ...[
              const SizedBox(width: ThalabSpacing.md),
              chip(
                '${entry.tag} (${entry.count})',
                _selectedTag != null &&
                    galleryTagKey(_selectedTag!) == galleryTagKey(entry.tag),
                () => _refresh(() => _selectedTag = entry.tag),
                semantics: l10n.galleryTagChipSemantics(
                  entry.tag,
                  '${entry.count}',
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
      final groups = dupGroups;
      title = l10n.galleryDuplicatesHeader(
        '${groups.length}',
        '${list.length}',
      );
      note = l10n.galleryDuplicatesNote;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ThalabSpacing.xxxl,
        ThalabSpacing.md,
        ThalabSpacing.xxxl,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: ThalabType.bodyLg,
                fontWeight: ThalabType.heavy,
              ),
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: ThalabSpacing.xs),
            Text(
              note,
              style: TextStyle(
                color: thalabMuted(context),
                fontSize: ThalabType.captionLg,
                height: 1.5,
              ),
            ),
          ],
          // GAL-18: المسح بالحجم متاح ولو لا مجموعات وصفية أصلًا —
          // المعاد تسميته وحده سبب وجوده، فشرطه وجود أصول لا قائمة.
          if (_selectedCategory == 9 && _allAssets.isNotEmpty)
            _dupVerifyControls(list, dupGroups),
        ],
      ),
    );
  }

  Widget _dupVerifyControls(
    List<AssetEntity> list,
    List<GalleryDuplicateGroup> groups,
  ) {
    final l10n = AppLocalizations.of(context);
    final reclaimable = galleryDupReclaimableBytes([
      for (final g in groups)
        (
          plan: galleryDupKeepPlan(g.items, _favoriteIds),
          verdict: assessGalleryDupGroup(
            g.items.map((m) => m.id).toList(),
            _dupEvidence,
            unreadableIds: _dupUnreadable,
          ),
        ),
    ], _dupEvidence);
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
                              '$_verifyDone',
                              '$_verifyTotal',
                            ),
                            style: const TextStyle(
                              fontSize: ThalabType.bodySm,
                              fontWeight: ThalabType.semibold,
                            ),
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
                      onPressed: () => _verifyDuplicates(groups),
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
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// مسح GAL-18 + تحقق، بضغطة صريحة فقط وقابل للإلغاء:
  /// (1) جلب حجم من يشارك غيره الأبعاد والمدة فقط (بيانات وصفية
  /// من MediaStore، بلا قراءة محتوى) وتجميع المتساوين حجمًا
  /// وأبعادًا ومدة — فيدخل المعاد تسميته بتاريخ مختلف؛
  /// (2) بصمة عينة (أول/وسط/آخر) لمرشحي الحجم والمجموعات
  /// الوصفية فقط، فلا تُقرأ المكتبة كلها ولا يُعرض مرشح حجم
  /// مكررًا قبل تطابق عينته. ما جُلب/قُرئ يبقى عند الإلغاء.
  Future<void> _verifyDuplicates(List<GalleryDuplicateGroup> groups) async {
    if (_verifyingDups) return;
    final l10n = AppLocalizations.of(context);
    final byId = {for (final a in _allAssets) a.id: a};
    final metas = _allAssets.map(_assetMetaOf).toList();
    final sizeScan = galleryDupSizeScanCandidateIds(metas)
        .where(
          (id) => !_dupSizes.containsKey(id) && !_dupEvidence.containsKey(id),
        )
        .map((id) => byId[id])
        .whereType<AssetEntity>()
        .toList();
    bool evidenceKnown(String id) => _dupEvidence.containsKey(id);
    final knownEvidenceNeeded = <String>{
      for (final g in groups) ...g.items.map((m) => m.id),
      for (final g in findGalleryDuplicateCandidatesBySize(metas))
        ...g.items.map((m) => m.id),
    }.where((id) => !evidenceKnown(id)).length;
    if (sizeScan.isEmpty && knownEvidenceNeeded == 0) {
      _snack(l10n.galleryDupVerifyDone('${_dupEvidence.length}'));
      return;
    }
    final token = ++_verifyToken;
    var done = 0;
    _refresh(() {
      _verifyingDups = true;
      _verifyDone = 0;
      _verifyTotal = sizeScan.length + knownEvidenceNeeded;
    });

    // (1) أحجام متشابهي الأبعاد فقط، دفعات صغيرة حتى لا تتحول
    // مكتبة كبيرة إلى آلاف النداءات المتسلسلة أو دفعة واحدة ضاغطة.
    const batchSize = 32;
    for (var i = 0; i < sizeScan.length; i += batchSize) {
      if (_disposed || token != _verifyToken) break;
      final batch = sizeScan.skip(i).take(batchSize).toList();
      final sizes = await Future.wait([
        for (final asset in batch) asset.fileSize.catchError((Object e) => 0),
      ]);
      if (_disposed) break;
      done += batch.length;
      if (mounted) {
        _refresh(() {
          for (var j = 0; j < batch.length; j++) {
            // صفر = سُئل ولم يُعرف؛ يُحفظ حتى لا يُعاد سؤاله كل مرة.
            _dupSizes[batch[j].id] = sizes[j] > 0 ? sizes[j] : 0;
          }
          _dupDataVersion++;
          _verifyDone = done;
        });
      }
    }

    // (2) عينة المرشحين فقط: مرشحو الحجم الجدد + الوصفية.
    if (!_disposed && token == _verifyToken) {
      final freshMetas = _allAssets.map(_assetMetaOf).toList();
      final candidateIds = <String>{
        for (final g in findGalleryDuplicates(freshMetas))
          ...g.items.map((m) => m.id),
        for (final g in findGalleryDuplicateCandidatesBySize(freshMetas))
          ...g.items.map((m) => m.id),
      };
      final candidates = candidateIds
          .map((id) => byId[id])
          .whereType<AssetEntity>()
          // ما تعذّرت قراءته سابقًا يُعاد محاولته بضغطة جديدة صريحة
          .where((a) => !_dupEvidence.containsKey(a.id))
          .toList();
      if (mounted) {
        _refresh(() {
          _dupUnreadable.removeAll(candidates.map((a) => a.id));
          _verifyTotal = done + candidates.length;
        });
      }
      for (final asset in candidates) {
        if (_disposed || token != _verifyToken) break;
        final evidence = await _readDupEvidence(asset);
        if (_disposed || token != _verifyToken) break;
        done++;
        if (mounted) {
          _refresh(() {
            if (evidence != null) {
              _dupEvidence[asset.id] = evidence;
              _dupSizes[asset.id] = evidence.sizeBytes;
            } else {
              _dupUnreadable.add(asset.id);
            }
            _dupDataVersion++;
            _verifyDone = done;
          });
        }
      }
    }
    if (_disposed || !mounted) return;
    final cancelled = token != _verifyToken;
    _refresh(() => _verifyingDups = false);
    _snack(
      cancelled
          ? l10n.galleryDupVerifyCancelled
          : l10n.galleryDupVerifyDone('$done'),
    );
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
    final extras = plan.extraIds
        .map((id) => byId[id])
        .whereType<AssetEntity>()
        .toList();
    if (extras.isEmpty) return;
    Haptics.selectionClick();
    _refresh(() {
      for (final a in extras) {
        _selected[a.id] = a;
      }
      _isSelectionMode = true;
    });
    _snack(
      AppLocalizations.of(context).galleryDupExtrasSelected('${extras.length}'),
    );
  }

  Widget _organizeSectionsSliver(
    List<AssetEntity> list,
    List<GalleryDuplicateGroup> dupGroups,
  ) {
    final indexById = {for (var i = 0; i < list.length; i++) list[i].id: i};
    List<int> indicesOf(Iterable<String> ids) =>
        ids.map((id) => indexById[id]).whereType<int>().toList();
    if (_selectedCategory == 8) {
      final sections = groupGalleryMemoriesByYear(
        galleryMemoriesOnThisDay(
          _allAssets.map(_assetMetaOf).toList(),
          today: DateTime.now(),
        ),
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
    final groups = dupGroups;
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
    final label =
        '${_yearsAgoLabel(section.yearsAgo)} — '
        '${galleryDayMonthLabel(l10n, section.anchor, now: DateTime.now())}';
    return Semantics(
      header: true,
      label: l10n.galleryMemorySectionSemantic(
        label,
        '${section.items.length}',
      ),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 18,
                color: thalabReadableOnSurface(
                  ThalabPalette.goldDeep,
                  isDark: _isDark,
                ),
              ),
              const SizedBox(width: ThalabSpacing.md),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: ThalabType.heavy,
                ),
              ),
              const SizedBox(width: ThalabSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: ThalabPalette.goldDeep.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${section.items.length}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: ThalabType.bold,
                    color: thalabReadableOnSurface(
                      ThalabPalette.goldDeep,
                      isDark: _isDark,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: ThalabSpacing.lg),
              Expanded(
                child: Container(
                  height: 1.2,
                  color: ThalabPalette.goldDeep.withValues(alpha: 0.2),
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
    final reason = switch (group.reason) {
      GalleryDuplicateReason.sameNameAndDimensions => l10n.galleryDupReasonName,
      GalleryDuplicateReason.sameMomentAndDimensions =>
        l10n.galleryDupReasonMoment,
      GalleryDuplicateReason.sameSizeAndDimensions => l10n.galleryDupReasonSize,
    };
    final keepLabel = plan.keepIsFavorite
        ? l10n.galleryDupKeepFavorite(keep.title)
        : l10n.galleryDupKeepOldest(keep.title);
    final first = group.items.first;
    final dims =
        '${first.width}×${first.height}'
        '${first.isVideo ? ' • ${galleryFormatDuration(first.durationSeconds)}' : ''}';
    final (verdictText, verdictColor) = switch (verdict) {
      GalleryDupVerdict.sameSizeAndSample => (
        l10n.galleryDupVerdictSame,
        thalabReadableOnSurface(ThalabPalette.sageDeep, isDark: _isDark),
      ),
      GalleryDupVerdict.differentSize => (
        l10n.galleryDupVerdictDiffSize,
        thalabReadableOnSurface(ThalabPalette.goldDeep, isDark: _isDark),
      ),
      GalleryDupVerdict.differentSample => (
        l10n.galleryDupVerdictDiffSample,
        thalabReadableOnSurface(ThalabPalette.goldDeep, isDark: _isDark),
      ),
      GalleryDupVerdict.unreadable => (
        l10n.galleryDupVerdictUnreadable,
        thalabMuted(context),
      ),
      GalleryDupVerdict.unverified => (null, thalabMuted(context)),
    };
    final knownSizes = group.items
        .map((m) => _dupEvidence[m.id]?.sizeBytes)
        .whereType<int>()
        .toSet();
    // تحديد الزائد بضغطة واحدة لا يكون إلا لمجموعة متحقق منها
    // (حجم وعينة متطابقان)؛ غير المتحقق يبقى تحديده يدويًا واعيًا.
    final canSelectExtras =
        plan.extraIds.isNotEmpty &&
        verdict == GalleryDupVerdict.sameSizeAndSample;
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
                      Icon(
                        Icons.content_copy_rounded,
                        size: 18,
                        color: thalabReadableOnSurface(
                          ThalabPalette.sageDeep,
                          isDark: _isDark,
                        ),
                      ),
                      const SizedBox(width: ThalabSpacing.md),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: ThalabType.bodyLg,
                            fontWeight: ThalabType.heavy,
                          ),
                        ),
                      ),
                      Text(
                        dims,
                        style: TextStyle(
                          color: thalabMuted(context),
                          fontSize: ThalabType.captionLg,
                          fontWeight: ThalabType.semibold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: ThalabSpacing.xs),
                  Text(
                    '$reason • $keepLabel',
                    style: TextStyle(
                      color: thalabMuted(context),
                      fontSize: ThalabType.captionLg,
                      height: 1.5,
                    ),
                  ),
                  if (knownSizes.length == 1)
                    Text(
                      l10n.galleryDupSizeEach(_formatBytes(knownSizes.single)),
                      style: TextStyle(
                        color: thalabMuted(context),
                        fontSize: ThalabType.captionLg,
                        height: 1.5,
                      ),
                    ),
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
                            child: Text(
                              verdictText,
                              style: TextStyle(
                                color: verdictColor,
                                fontSize: ThalabType.captionLg,
                                fontWeight: ThalabType.semibold,
                                height: 1.5,
                              ),
                            ),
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
                onPressed: canSelectExtras
                    ? () => _selectDupExtras(plan)
                    : null,
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: Text(
                  l10n.galleryDupSelectExtras('${plan.extraIds.length}'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
