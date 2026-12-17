part of 'vault2_screen.dart';

/// تصفح الجيب المفتوح بلغة «لوحة حية»: ترويسة موحدة، بحث داخل
/// كارت، والأدراج الأربعة كبطاقات مستقلة بعدّادات صادقة من عناصر
/// الجيب نفسه وهو مفتوح فقط — لا عدّاد ولا بحث وهو مقفل أبدًا.
extension _Vault2BrowsePart on _Vault2ScreenState {
  Widget _buildVault(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: ThalabPalette.background(context),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: MoreCornerColors.vault,
            foregroundColor: ThalabPalette.ivory,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            onPressed: _busy ? null : _showAddSheet,
            icon: const Icon(Icons.add_rounded),
            label: Text(l10n.commonAdd),
          ),
          body: SafeArea(
            child: Column(
              children: [
                MoreCornerHeader(
                  title: l10n.pocketTitle,
                  action: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _headerCircleButton(
                        context,
                        tooltip: l10n.vaultLockTooltip,
                        icon: Icons.lock_outline_rounded,
                        onPressed: _lockNow,
                      ),
                      const SizedBox(width: 8),
                      _vaultMenu(context, l10n),
                    ],
                  ),
                ),
                _searchField(context),
                if (_query.trim().isEmpty) _drawersRow(),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: ThalabMotion.effective(
                      context,
                      ThalabMotion.press,
                    ),
                    switchInCurve: ThalabMotion.enter,
                    switchOutCurve: ThalabMotion.exit,
                    child: KeyedSubtree(
                      key: ValueKey<bool>(_query.trim().isNotEmpty),
                      child: _query.trim().isEmpty
                          ? _body()
                          : _searchResults(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// زر دائري في الترويسة بنفس لغة زر الرجوع الموحد.
  Widget _headerCircleButton(
    BuildContext context, {
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: ThalabPalette.card(context),
      shape: CircleBorder(
        side: BorderSide(color: ThalabPalette.border(context)),
      ),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon),
        color: moreCornerReadable(context, MoreCornerColors.vault),
        onPressed: onPressed,
      ),
    );
  }

  /// قائمة الجيب: بصمة، تغيير الرقم، تصدير/استيراد مشفر مستقل، مسح.
  Widget _vaultMenu(BuildContext context, AppLocalizations l10n) {
    Widget item(IconData icon, String label) => Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: moreCornerReadable(context, MoreCornerColors.vault),
            ),
            const SizedBox(width: 10),
            Text(label),
          ],
        );
    return Material(
      color: ThalabPalette.card(context),
      shape: CircleBorder(
        side: BorderSide(color: ThalabPalette.border(context)),
      ),
      child: PopupMenuButton<String>(
        icon: Icon(Icons.more_vert_rounded, color: ThalabPalette.text(context)),
        color: ThalabPalette.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onSelected: (v) {
          if (v == 'bio') _toggleBio();
          if (v == 'pin') _changePinFlow();
          if (v == 'export') _exportFlow();
          if (v == 'import') _importFlow();
          if (v == 'wipe') _wipeFlow();
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'bio',
            child: item(
              Icons.fingerprint_rounded,
              _bioEnabled
                  ? l10n.vaultDisableBiometric
                  : l10n.vaultEnableBiometric,
            ),
          ),
          PopupMenuItem(
            value: 'pin',
            child: item(Icons.pin_rounded, l10n.vaultChangePin),
          ),
          PopupMenuItem(
            value: 'export',
            child: item(Icons.ios_share_rounded, l10n.pocketExport),
          ),
          PopupMenuItem(
            value: 'import',
            child: item(Icons.download_rounded, l10n.pocketImport),
          ),
          PopupMenuItem(
            value: 'wipe',
            child: item(Icons.delete_forever_rounded, l10n.vaultWipeMenu),
          ),
        ],
      ),
    );
  }

  /// حقل البحث داخل كارت مستقل: يظهر داخل الجيب المفتوح فقط
  /// (لا وجود له في شاشة القفل)، والبحث في الذاكرة على الفهرس
  /// المفكوك أصلاً، ويُمسح مع أي قفل.
  Widget _searchField(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 20, 2),
      child: Container(
        decoration: moreCornerCardDecoration(
          context,
          accent: MoreCornerColors.vault,
          radius: 20,
        ),
        child: TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          style: TextStyle(
            fontSize: ThalabType.body,
            color: ThalabPalette.text(context),
          ),
          onChanged: (v) => _setState(() => _query = v),
          decoration: InputDecoration(
            hintText: l10n.vaultSearchHint,
            hintStyle: TextStyle(
              fontSize: ThalabType.bodySm,
              color: ThalabPalette.muted(context),
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: moreCornerReadable(context, MoreCornerColors.vault),
            ),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: l10n.vaultSearchClear,
                    icon: const Icon(Icons.clear_rounded),
                    color: ThalabPalette.muted(context),
                    onPressed: () => _setState(_clearSearch),
                  ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  String _kindLabel(AppLocalizations l10n, Vault2Kind kind) => switch (kind) {
        Vault2Kind.account => l10n.vaultTagAccounts,
        Vault2Kind.photo => l10n.vaultKindPhoto,
        Vault2Kind.file => l10n.vaultKindFile,
        Vault2Kind.note => l10n.vaultKindNote,
        Vault2Kind.capsule => l10n.vaultKindCapsule,
      };

  IconData _kindIcon(Vault2Item item) => switch (item.kind) {
        Vault2Kind.account => Icons.key_rounded,
        Vault2Kind.photo => Icons.photo_library_rounded,
        Vault2Kind.file => _iconFor(item),
        Vault2Kind.note =>
          item.pinned ? Icons.push_pin_rounded : Icons.sticky_note_2_rounded,
        Vault2Kind.capsule => Icons.lock_clock_rounded,
      };

  void _openSearchResult(Vault2Item item) {
    switch (item.kind) {
      case Vault2Kind.account:
        _openAccount(item);
      case Vault2Kind.photo:
        _openPhoto(item);
      case Vault2Kind.file:
        _itemActions(item);
      case Vault2Kind.note:
        _noteEditor(existing: item);
      case Vault2Kind.capsule:
        _openCapsule(
          item,
          vaultCapsuleIsOpen(item, DateTime.now().millisecondsSinceEpoch),
        );
    }
  }

  /// نتائج موحّدة من الأدراج الأربعة كبروت مستقلة بسهم فتح.
  /// الكبسولة المقفولة لا يظهر منها إلا عنوانها وموعدها،
  /// والحساب لا تظهر كلمة سره أبدًا.
  Widget _searchResults(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().millisecondsSinceEpoch;
    final results = searchVaultItems(_store.items, _query, nowMs: now);
    if (results.isEmpty) {
      return _empty(l10n.vaultSearchNoResults, l10n.vaultSearchNoResultsHint);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 4),
          child: Semantics(
            liveRegion: true,
            child: Text(
              l10n.vaultSearchResultsCount(results.length),
              style: TextStyle(
                fontSize: ThalabType.bodySm,
                fontWeight: ThalabType.semibold,
                color: ThalabPalette.muted(context),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 100),
            itemCount: results.length,
            separatorBuilder: (_, __) => moreCornerGap,
            itemBuilder: (c, i) {
              final item = results[i];
              final open = vaultCapsuleIsOpen(item, now);
              final detail = switch (item.kind) {
                Vault2Kind.account => item.secretUser,
                Vault2Kind.note => item.text.trim(),
                Vault2Kind.capsule => open
                    ? item.text.trim()
                    : l10n.vaultCapsuleLockedUntil(
                        vault2DayLabel(item.openAtMs),
                      ),
                Vault2Kind.photo ||
                Vault2Kind.file =>
                  '${vault2SizeLabel(item.size)} • '
                      '${vault2DateLabel(item.addedAtMs)}',
              };
              return _vaultItemCard(
                context,
                leading: MoreCornerIcon(
                  icon: _kindIcon(item),
                  accent: MoreCornerColors.vault,
                ),
                title: item.name,
                subtitle: detail.isEmpty
                    ? _kindLabel(l10n, item.kind)
                    : '${_kindLabel(l10n, item.kind)} • $detail',
                onTap: () => _openSearchResult(item),
                onLongPress: () => _itemActions(item),
              );
            },
          ),
        ),
      ],
    );
  }

  /// الأدراج الأربعة فقط كبطاقات مستقلة: حسابات، ملاحظات،
  /// ملفات، كبسولات. المختار مميز بإطار لون الجيب، والعدّاد
  /// تحت الاسم — بلا زحمة شرائح ولا ألوان غريبة.
  Widget _drawersRow() {
    final l10n = AppLocalizations.of(context);
    final labels = [
      l10n.vaultTagAccounts,
      l10n.vaultTabNotes,
      l10n.vaultTabFiles,
      l10n.vaultTabCapsules,
    ];
    final icons = [
      Icons.key_rounded,
      Icons.sticky_note_2_rounded,
      Icons.folder_rounded,
      Icons.lock_clock_rounded,
    ];
    final counts = [
      _store.accountCount,
      _store.noteCount,
      _store.filesDrawerCount,
      _store.capsuleCount,
    ];
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 20, 8),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (c, i) {
          final selected = _tab == i;
          return Semantics(
            button: true,
            selected: selected,
            label: '${labels[i]} · ${counts[i]}',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(ThalabRadius.card),
                onTap: () {
                  Haptics.selectionClick();
                  _setState(() => _tab = i);
                },
                child: Container(
                  width: 138,
                  decoration: moreCornerCardDecoration(
                    context,
                    accent: MoreCornerColors.vault,
                    emphasized: selected,
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
                  child: Row(
                    children: [
                      MoreCornerIcon(
                        icon: icons[i],
                        accent: MoreCornerColors.vault,
                        size: 40,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: ThalabType.body,
                                fontWeight: selected
                                    ? ThalabType.heavy
                                    : ThalabType.semibold,
                                color: ThalabPalette.text(context),
                              ),
                            ),
                            Text(
                              '${counts[i]}',
                              style: TextStyle(
                                fontSize: ThalabType.captionLg,
                                fontWeight: ThalabType.bold,
                                color: moreCornerReadable(
                                    context, MoreCornerColors.vault),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Vault2Item> _itemsOf(Vault2Kind kind) {
    final list = _store.items.where((i) => i.kind == kind).toList();
    if (kind == Vault2Kind.capsule) {
      return sortCapsulesForDisplay(
        list,
        DateTime.now().millisecondsSinceEpoch,
      );
    }
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.addedAtMs.compareTo(a.addedAtMs);
    });
    return list;
  }

  /// درج الملفات: صور وملفات معًا، الأحدث أولًا.
  List<Vault2Item> _filesDrawer() {
    final list = _store.items.where((i) => i.isBinary).toList()
      ..sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
    return list;
  }
}
