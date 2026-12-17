part of 'vault2_screen.dart';

/// تصفح الجيب المفتوح: الترويسة والبحث والأدراج الأربعة.
/// العدّادات صادقة: من عناصر الجيب نفسه وهو مفتوح فقط، ولا عدّاد
/// لأي محتوى قديم (القديمة محذوفة).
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
                onPressed: _lockNow,
              ),
              PopupMenuButton<String>(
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
                    child: Text(
                      _bioEnabled
                          ? l10n.vaultDisableBiometric
                          : l10n.vaultEnableBiometric,
                    ),
                  ),
                  PopupMenuItem(value: 'pin', child: Text(l10n.vaultChangePin)),
                  // تصدير/استيراد مشفر مستقل: تسميتاهما تحتاجان
                  // مفتاحي ARB جديدين (pocketExport/pocketImport)؛
                  // مؤقتًا أقرب مفاتيح قائمة بلا نص صلب.
                  PopupMenuItem(
                    value: 'export',
                    child: Text(l10n.vaultShareCopy),
                  ),
                  PopupMenuItem(
                    value: 'import',
                    child: Text(l10n.vaultAddFile),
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
              _searchField(context),
              if (_query.trim().isEmpty) _tabsRow(),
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

  /// حقل البحث: يظهر داخل الجيب المفتوح فقط (لا وجود له في شاشة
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

  /// نتائج موحّدة من الأدراج الأربعة. الكبسولة المقفولة لا يظهر
  /// منها إلا عنوانها وموعدها، والحساب لا تظهر كلمة سره أبدًا.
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
                Vault2Kind.account => item.secretUser,
                Vault2Kind.note => item.text.trim(),
                Vault2Kind.capsule => open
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

  /// الأدراج الأربعة فقط: حسابات، ملاحظات، ملفات، كبسولات.
  Widget _tabsRow() {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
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
          onSelected: (_) => _setState(() => _tab = i),
        ),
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
