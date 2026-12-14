part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenSheets on _GalleryScreenState {
  Future<void> _unlockPrivate() async {
    if (_privateAuthBusy) return;
    final l10n = AppLocalizations.of(context);
    _privateAuthBusy = true;
    final available = widget.privateAuthOverride != null ||
        await privateAlbumGateAvailable();
    if (!available) {
      _privateAuthBusy = false;
      if (mounted) _snack(l10n.privateAlbumGateUnavailable);
      return;
    }
    final ok = await authenticatePrivateAlbum(
      reason: l10n.privateAlbumAuthReason,
      override: widget.privateAuthOverride,
    );
    _privateAuthBusy = false;
    if (!mounted) return;
    if (ok) {
      Haptics.selectionClick();
      _refresh(() => _privateUnlocked = true);
      await _loadPrivateAssets();
    } else {
      _snack(l10n.privateAlbumUnlockFailed);
    }
  }

  void _lockPrivate() {
    _refresh(() {
      _privateUnlocked = false;
      _isSelectionMode = false;
      _selected.clear();
    });
    Haptics.selectionClick();
  }

  Future<bool> _privateGateReady() async {
    if (widget.privateAuthOverride != null) return true;
    if (await privateAlbumGateAvailable()) return true;
    if (mounted) {
      _snack(AppLocalizations.of(context).privateAlbumGateUnavailable);
    }
    return false;
  }

  Future<bool> _confirmHide(String actionLabel) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.privateAlbumHideConfirmTitle),
        content: Text(l10n.privateAlbumHideConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return ok == true && mounted;
  }

  Future<void> _hideSelected() async {
    if (_selected.isEmpty) return;
    if (!await _privateGateReady() || !mounted) return;
    final l10n = AppLocalizations.of(context);
    if (!await _confirmHide(l10n.privateAlbumHideAction)) return;
    final ids = _selected.keys.toSet();
    _private = _private.copyWith(assetIds: {..._private.assetIds, ...ids});
    await PrivateAlbumStore.save(_private);
    if (!mounted) return;
    _refresh(() {
      _isSelectionMode = false;
      _selected.clear();
    });
    await _loadPrivateAssets();
    if (mounted) _snack(l10n.privateAlbumHiddenCount(ids.length));
  }

  Future<void> _unhideSelected() async {
    if (_selected.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final ids = _selected.keys.toSet();
    _private = _private.copyWith(
      assetIds: {..._private.assetIds}..removeAll(ids),
    );
    await PrivateAlbumStore.save(_private);
    if (!mounted) return;
    final stillHidden = ids.where(_privateAlbumMembers.contains).length;
    _refresh(() {
      _isSelectionMode = false;
      _selected.clear();
    });
    await _loadPrivateAssets();
    if (!mounted) return;
    _snack(stillHidden > 0
        ? l10n.privateAlbumStillHiddenByAlbum
        : l10n.privateAlbumUnhiddenCount(ids.length));
  }

  Future<void> _hideAlbum(AlbumMeta meta) async {
    if (meta.path.isAll) return;
    if (!await _privateGateReady() || !mounted) return;
    final l10n = AppLocalizations.of(context);
    if (!await _confirmHide(l10n.privateAlbumHideAlbum)) return;
    _private = _private.copyWith(
      albumIds: {..._private.albumIds, meta.path.id},
    );
    await PrivateAlbumStore.save(_private);
    if (!mounted) return;
    _refresh(() {
      _selectedAlbum = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    await _loadAssets(silent: true);
    if (mounted) {
      _snack(l10n.privateAlbumAlbumHidden(galleryAlbumTitle(l10n, meta)));
    }
  }

  Future<void> _unhideAlbum(String albumId) async {
    final l10n = AppLocalizations.of(context);
    final name = _privateAlbumNames[albumId] ?? '';
    _private = _private.copyWith(
      albumIds: {..._private.albumIds}..remove(albumId),
    );
    await PrivateAlbumStore.save(_private);
    if (!mounted) return;
    await _loadAssets(silent: true);
    if (mounted) _snack(l10n.privateAlbumAlbumUnhidden(name));
  }

  Future<void> _createOrEditSmartAlbum([SmartAlbumRule? existing]) async {
    // المعاينة والعضوية يحتاجان المكتبة كلها لا أول صفحة.
    await _loadEverything();
    if (!mounted) return;
    // بيانات المعاينة تُبنى مرة واحدة؛ كل ضغطة في الورقة تعيد
    // المطابقة فقط لا ترجمة المكتبة كلها من جديد.
    final metas = _allAssets.map(_smartMetaOf).toList();
    final saved = await showSmartAlbumEditor(
      context,
      existing: existing,
      loadedCount: metas.length,
      countMatches: (draft) => smartAlbumMembers(draft, metas, (m) => m).length,
    );
    if (saved == null || !mounted) return;
    final next = _smartAlbums.upsert(saved);
    if (identical(next, _smartAlbums) && existing == null) return;
    _refresh(() {
      _smartAlbums = next;
      _selectedCategory = 10;
      _selectedSmartAlbumId = saved.id;
      _selectedAlbum = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    await _saveSmartAlbums();
    if (mounted) _snack(AppLocalizations.of(context).gallerySmartSaved);
  }

  Future<void> _deleteSmartAlbum(SmartAlbumRule rule) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(l10n.gallerySmartDeleteTitle,
            style: const TextStyle(fontWeight: FontWeight.w900)),
        content: Text(l10n.gallerySmartDeleteBody(rule.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _refresh(() {
      _smartAlbums = _smartAlbums.remove(rule.id);
      if (_selectedSmartAlbumId == rule.id) _selectedSmartAlbumId = null;
    });
    await _saveSmartAlbums();
    _snack(l10n.gallerySmartDeleted(rule.name));
  }

  void _openSmartAlbum(SmartAlbumRule rule) {
    _refresh(() {
      _selectedCategory = 10;
      _selectedSmartAlbumId = rule.id;
      _selectedAlbum = null;
      _isSelectionMode = false;
      _selected.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _loadEverything();
  }

  Future<void> _showTagsSheet() async {
    final ids = _selected.keys.toList();
    if (ids.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          Future<void> apply(GalleryTags next) async {
            _refresh(() => _tags = next);
            setSheet(() {});
            await _saveTags();
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              ThalabSpacing.xxxl,
              ThalabSpacing.xxl,
              ThalabSpacing.xxxl,
              MediaQuery.of(sheetCtx).viewInsets.bottom + ThalabSpacing.xxxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.galleryTagsSheetTitle('${ids.length}'),
                    style: const TextStyle(
                        fontSize: ThalabType.title,
                        fontWeight: ThalabType.heavy),
                  ),
                ),
                const SizedBox(height: ThalabSpacing.xl),
                if (_tags.allTags.isEmpty)
                  Text(l10n.galleryTagsEmptySheet,
                      style: TextStyle(color: thalabMuted(sheetCtx)))
                else
                  Wrap(
                    spacing: ThalabSpacing.md,
                    runSpacing: ThalabSpacing.md,
                    children: [
                      for (final entry in _tags.allTags)
                        Semantics(
                          label: l10n.galleryTagChipSemantics(
                              entry.tag, '${entry.count}'),
                          child: FilterChip(
                            label: Text(entry.tag),
                            selected: _tags.allHaveTag(ids, entry.tag),
                            onSelected: (on) => apply(on
                                ? _tags.addTags(ids, [entry.tag])
                                : _tags.removeTag(ids, entry.tag)),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: ThalabSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        textInputAction: TextInputAction.done,
                        maxLength: galleryTagMaxLength * 3,
                        decoration: InputDecoration(
                          hintText: l10n.galleryTagsHint,
                          counterText: '',
                          prefixIcon: const Icon(Icons.sell_rounded),
                        ),
                        onSubmitted: (_) async {
                          final parsed = parseGalleryTagsInput(ctrl.text);
                          if (parsed.isEmpty) return;
                          ctrl.clear();
                          await apply(_tags.addTags(ids, parsed));
                        },
                      ),
                    ),
                    const SizedBox(width: ThalabSpacing.md),
                    FilledButton(
                      onPressed: () async {
                        final parsed = parseGalleryTagsInput(ctrl.text);
                        if (parsed.isEmpty) return;
                        ctrl.clear();
                        await apply(_tags.addTags(ids, parsed));
                      },
                      child: Text(l10n.galleryTagsAdd),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    ctrl.dispose();
    if (mounted) _snack(l10n.galleryTagsSaved);
  }
}
