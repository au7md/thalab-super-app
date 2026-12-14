part of 'vault2_screen.dart';

/// تصفح الخزنة: الترويسة والبحث والتبويبات والمجلدات.
///
/// تقسيم ملفات فقط (phase4-batch4): نفس الحالة والمنطق حرفيًا،
/// بلا أي تغيير سلوك — الامتداد على حالة الشاشة نفسها.
extension _Vault2BrowsePart on _Vault2ScreenState {
  Widget _buildVault(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(l10n.vaultTitle),
            actions: [
              IconButton(
                tooltip: l10n.vaultLockTooltip,
                icon: Icon(Icons.lock_outline_rounded, color: primary),
                onPressed: () {
                  _store.lock();
                  _setState(() {
                    _unlocked = false;
                    _entered = '';
                    _clearSearch();
                  });
                },
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'bio') _toggleBio();
                  if (v == 'pin') _changePinFlow();
                  if (v == 'old') _openOldVault();
                  if (v == 'migrate') _migrateLegacyFlow();
                  if (v == 'drop') _deleteOldCopyFlow();
                  if (v == 'wipe') _wipeFlow();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'bio',
                    child: Text(
                      _bioEnabled
                          ? l10n.vaultDisableBiometric
                          : l10n.vaultEnableBiometric,
                    ),
                  ),
                  PopupMenuItem(value: 'pin', child: Text(l10n.vaultChangePin)),
                  PopupMenuItem(
                    value: 'migrate',
                    child: Text(l10n.vaultMigrateAllMenu),
                  ),
                  PopupMenuItem(
                    value: 'old',
                    child: Text(l10n.vaultOpenLegacyMenu),
                  ),
                  PopupMenuItem(
                    value: 'drop',
                    child: Text(l10n.vaultDeleteLegacyMenu),
                  ),
                  PopupMenuItem(value: 'wipe', child: Text(l10n.vaultWipeMenu)),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: primary,
            foregroundColor: ThalabTheme.onAccent,
            onPressed: _busy ? null : _showAddSheet,
            icon: const Icon(Icons.add_rounded),
            label: Text(l10n.commonAdd),
          ),
          body: Column(
            children: [
              if (_legacyCount > 0 || _legacyCapsCount > 0) _legacyBanner(),
              _searchField(context),
              if (_query.trim().isEmpty) ...[
                _tabsRow(),
                if (_tab != 4) _folderRow(),
              ],
              Expanded(
                child: AnimatedSwitcher(
                  duration: ThalabMotion.effective(context, ThalabMotion.press),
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
        );
      },
    );
  }

  /// تنبيه واضح: فيه محتوى في الخزنة القديمة لسه ما اتنقلش.
  Widget _legacyBanner() {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.move_down_rounded, color: primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.vaultLegacyBanner(_legacyCount, _legacyCapsCount),
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : _migrateLegacyFlow,
            child: Text(l10n.vaultMigrateAction),
          ),
        ],
      ),
    );
  }

  /// حقل البحث: يظهر داخل الخزنة المفتوحة فقط (لا وجود له في شاشة
  /// القفل)، والبحث نفسه في الذاكرة على الفهرس المفكوك أصلاً.
  Widget _searchField(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (v) => _setState(() => _query = v),
        decoration: InputDecoration(
          hintText: l10n.vaultSearchHint,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: l10n.vaultSearchClear,
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: () => _setState(_clearSearch),
                ),
          filled: true,
          fillColor: Theme.of(context).cardColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  String _kindLabel(AppLocalizations l10n, Vault2Kind kind) => switch (kind) {
    Vault2Kind.photo => l10n.vaultKindPhoto,
    Vault2Kind.file => l10n.vaultKindFile,
    Vault2Kind.note => l10n.vaultKindNote,
    Vault2Kind.capsule => l10n.vaultKindCapsule,
  };

  IconData _kindIcon(Vault2Item item) => switch (item.kind) {
    Vault2Kind.photo => Icons.photo_library_rounded,
    Vault2Kind.file => _iconFor(item),
    Vault2Kind.note =>
      item.pinned ? Icons.push_pin_rounded : Icons.sticky_note_2_rounded,
    Vault2Kind.capsule => Icons.lock_clock_rounded,
  };

  void _openSearchResult(Vault2Item item) {
    switch (item.kind) {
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

  /// نتائج موحّدة من كل أنواع الخزنة. الكبسولة المقفولة لا يظهر منها
  /// إلا عنوانها وموعد فتحها — لا مقتطف من محتواها أبداً.
  Widget _searchResults(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().millisecondsSinceEpoch;
    final results = searchVaultItems(
      _store.items,
      _query,
      nowMs: now,
      folderNames: {for (final f in _store.folders) f.id: f.name},
    );
    if (results.isEmpty) {
      return _empty(l10n.vaultSearchNoResults, l10n.vaultSearchNoResultsHint);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
          child: Semantics(
            liveRegion: true,
            child: Text(
              l10n.vaultSearchResultsCount(results.length),
              style: TextStyle(fontSize: 12, color: thalabMuted(context)),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
            itemCount: results.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (c, i) {
              final item = results[i];
              final open = vaultCapsuleIsOpen(item, now);
              final detail = switch (item.kind) {
                Vault2Kind.note => item.text.trim(),
                Vault2Kind.capsule =>
                  open
                      ? item.text.trim()
                      : l10n.vaultCapsuleLockedUntil(
                          vault2DayLabel(item.openAtMs),
                        ),
                Vault2Kind.photo || Vault2Kind.file =>
                  '${vault2SizeLabel(item.size)} • '
                      '${vault2DateLabel(item.addedAtMs)}',
              };
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(
                    _kindIcon(item),
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    detail.isEmpty
                        ? _kindLabel(l10n, item.kind)
                        : '${_kindLabel(l10n, item.kind)} • $detail',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                  ),
                  onTap: () => _openSearchResult(item),
                  onLongPress: () => _itemActions(item),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _tabsRow() {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final labels = [
      l10n.vaultTabPhotos,
      l10n.vaultTabFiles,
      l10n.vaultTabNotes,
      l10n.vaultTabCapsules,
      l10n.vaultTabFolders,
    ];
    final icons = [
      Icons.photo_library_rounded,
      Icons.insert_drive_file_rounded,
      Icons.sticky_note_2_rounded,
      Icons.lock_clock_rounded,
      Icons.folder_rounded,
    ];
    final counts = [
      _store.photoCount,
      _store.fileCount,
      _store.noteCount,
      _store.capsuleCount,
      _store.folders.length,
    ];
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (c, i) => ChoiceChip(
          avatar: Icon(
            icons[i],
            size: 16,
            color: _tab == i ? Colors.white : primary,
          ),
          label: Text('${labels[i]} (${counts[i]})'),
          selected: _tab == i,
          showCheckmark: false,
          selectedColor: primary,
          labelStyle: TextStyle(
            color: _tab == i ? Colors.white : null,
            fontWeight: FontWeight.w700,
          ),
          onSelected: (_) => _setState(() {
            _tab = i;
            if (i == 4) _folder = '';
          }),
        ),
      ),
    );
  }

  Widget _folderRow() {
    final l10n = AppLocalizations.of(context);
    final entries = <MapEntry<String, String>>[
      MapEntry<String, String>('', l10n.commonAll),
      MapEntry<String, String>('root', l10n.vaultNoFolder),
      for (final f in _store.folders) MapEntry<String, String>(f.id, f.name),
    ];
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        itemCount: entries.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (c, i) {
          final e = entries[i];
          return ChoiceChip(
            label: Text(e.value),
            selected: _folder == e.key,
            onSelected: (_) => _setState(() => _folder = e.key),
          );
        },
      ),
    );
  }

  bool _inFolder(Vault2Item i) {
    if (_folder.isEmpty) return true;
    if (_folder == 'root') return i.folderId.isEmpty;
    return i.folderId == _folder;
  }

  List<Vault2Item> _itemsOf(Vault2Kind kind) {
    final list = _store.items
        .where((i) => i.kind == kind && _inFolder(i))
        .toList();
    if (kind == Vault2Kind.note) {
      list.sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.addedAtMs.compareTo(a.addedAtMs);
      });
    } else if (kind == Vault2Kind.capsule) {
      return sortCapsulesForDisplay(
        list,
        DateTime.now().millisecondsSinceEpoch,
      );
    } else {
      list.sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
    }
    return list;
  }
}
