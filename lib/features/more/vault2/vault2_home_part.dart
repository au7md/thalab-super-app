part of 'vault2_screen.dart';

/// رئيسية الخزنة المفتوحة — «رفّ واحد»: بحث حقيقي فوري، شريط
/// حالة، رفّ الأدراج الأربعة بأعدادها، بطاقات أدراج ٢×٢، أقرب
/// كبسولة، وأحدث العناصر للوصول السريع. فتح أي درج يبقي الرفّ
/// والبحث والهيكل كما هم (vault2_browse_part.dart).
extension _Vault2HomePart on _Vault2ScreenState {
  Widget _buildVaultHome(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = _store.items;
    final searching = _query.trim().isNotEmpty;
    final results = searching ? _searchItems(_query) : const <Vault2Item>[];
    // وصول سريع واحد بلا قسمين مكررين: المثبّت أولًا ثم الأحدث.
    final recent = [...items]
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.addedAtMs.compareTo(a.addedAtMs);
      });

    return _vaultShell(
      context,
      subtitle: '',
      leadingIcon: Icons.lock_outline_rounded,
      actions: [
        _vaultIconButton(
          context,
          icon: Icons.settings_outlined,
          tooltip: l10n.commonSettings,
          onPressed: _showVaultSettings,
        ),
        _vaultIconButton(
          context,
          icon: Icons.lock_outline_rounded,
          tooltip: l10n.vaultLockTooltip,
          onPressed: _lockNow,
        ),
      ],
      // زر ＋ العائم كما في التصور؛ عند الفراغ زر الحالة وحده.
      floatingButton: items.isEmpty
          ? null
          : _vaultFab(context, onPressed: _busy ? null : _showAddSheet),
      body: items.isEmpty
          ? _vaultEmptyState(
              context,
              icon: Icons.lock_outline_rounded,
              title: l10n.vaultEmptyTitle,
              subtitle: l10n.vaultEmptySubtitle,
              actionLabel: l10n.vaultFirstItem,
              onAction: _showAddSheet,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _vaultHero(
                  context,
                  title: l10n.vaultOpenNowTitle,
                  subtitle: l10n.vaultOpenSubtitleMinutes(_autoLockMinutes),
                  pill: l10n.vaultItemsInDrawers(items.length),
                ),
                const SizedBox(height: 12),
                _vaultSearchField(context),
                if (searching) ...[
                  const SizedBox(height: 10),
                  Text(
                    l10n.vaultSearchResultsCount(results.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: ThalabPalette.muted(context),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Expanded(
                  child: searching
                      ? _searchResultsList(context, results)
                      : ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            Text(
                              l10n.vaultYourDrawers,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: ThalabPalette.text(context),
                              ),
                            ),
                            const SizedBox(height: 9),
                            Row(
                              children: [
                                Expanded(child: _drawerCard(context, 0)),
                                const SizedBox(width: 10),
                                Expanded(child: _drawerCard(context, 1)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(child: _drawerCard(context, 2)),
                                const SizedBox(width: 10),
                                Expanded(child: _drawerCard(context, 3)),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              l10n.vaultRecentItems,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: ThalabPalette.text(context),
                              ),
                            ),
                            const SizedBox(height: 9),
                            Container(
                              decoration: _vaultCardDecoration(context),
                              child: Column(
                                children: [
                                  for (
                                    var i = 0;
                                    i < recent.take(4).length;
                                    i++
                                  ) ...[
                                    if (i > 0)
                                      Divider(
                                        height: 1,
                                        indent: 64,
                                        color: ThalabPalette.border(context),
                                      ),
                                    _itemRow(context, recent[i], flat: true),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 76),
                          ],
                        ),
                ),
              ],
            ),
    );
  }

  /// حقل بحث الخزنة الواحد (رئيسية ودرج): بحث بعد الفتح فقط،
  /// ويُمسح مع أي قفل فلا يبقى أثر لما كان يُبحث عنه.
  Widget _vaultSearchField(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (v) => _setState(() => _query = v),
      decoration: _vaultFieldDecoration(
        context,
        hint: l10n.vaultSearchInsideHint,
        prefixIcon: Icons.search_rounded,
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.vaultSearchClear,
                icon: const Icon(Icons.close_rounded, size: 19),
                onPressed: () => _setState(_clearSearch),
              ),
      ),
    );
  }

  Widget _searchResultsList(BuildContext context, List<Vault2Item> results) {
    final l10n = AppLocalizations.of(context);
    if (results.isEmpty) {
      return _vaultEmptyState(
        context,
        icon: Icons.search_off_rounded,
        title: l10n.vaultSearchNoResults,
        subtitle: l10n.vaultSearchNoResultsHint,
        actionLabel: l10n.vaultSearchClear,
        onAction: () => _setState(_clearSearch),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: results.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) => _itemRow(context, results[i]),
    );
  }

  /// بطاقة درج ملوّنة ممتلئة كما في التصور: أيقونة واسم
  /// وعدد ووصف حي، وكل درج بلونه الذي يكمل داخله.
  Widget _drawerCard(BuildContext context, int tab) {
    final l10n = AppLocalizations.of(context);
    final count = _drawerCount(tab);
    final color = _drawerCardColor(context, tab);
    var desc = _drawerDesc(l10n, tab);
    if (tab == 3) {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final upcoming =
          _store.items
              .where((i) => i.kind == Vault2Kind.capsule && i.openAtMs > nowMs)
              .toList()
            ..sort((a, b) => a.openAtMs.compareTo(b.openAtMs));
      if (upcoming.isNotEmpty) {
        final days =
            (upcoming.first.openAtMs - nowMs) / Duration.millisecondsPerDay;
        desc = days < 1
            ? l10n.vaultCapsuleOpensTomorrow
            : l10n.vaultCapsuleOpensInDays(days.ceil());
      }
    }
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openDrawer(tab),
        child: Container(
          constraints: const BoxConstraints(minHeight: 104),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Icon(
                  _drawerIcon(tab),
                  size: 24,
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _drawerName(l10n, tab),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$count · $desc',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.45,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
