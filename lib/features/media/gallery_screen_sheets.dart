part of 'gallery_screen.dart';

/// جزء منقسم من gallery_screen.dart — نقل حرفي بلا تغيير سلوك.
extension _GalleryScreenSheets on _GalleryScreenState {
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
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ThalabRadius.sheet),
        ),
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
                      fontWeight: ThalabType.heavy,
                    ),
                  ),
                ),
                const SizedBox(height: ThalabSpacing.xl),
                if (_tags.allTags.isEmpty)
                  Text(
                    l10n.galleryTagsEmptySheet,
                    style: TextStyle(color: thalabMuted(sheetCtx)),
                  )
                else
                  Wrap(
                    spacing: ThalabSpacing.md,
                    runSpacing: ThalabSpacing.md,
                    children: [
                      for (final entry in _tags.allTags)
                        Semantics(
                          label: l10n.galleryTagChipSemantics(
                            entry.tag,
                            '${entry.count}',
                          ),
                          child: FilterChip(
                            label: Text(entry.tag),
                            selected: _tags.allHaveTag(ids, entry.tag),
                            onSelected: (on) => apply(
                              on
                                  ? _tags.addTags(ids, [entry.tag])
                                  : _tags.removeTag(ids, entry.tag),
                            ),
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
