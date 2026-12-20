part of 'vault2_screen.dart';

/// رئيسية الخزنة المفتوحة — «رفّ واحد»: بحث حقيقي فوري، شريط
/// حالة، رفّ الأدراج الأربعة بأعدادها، بطاقات أدراج ٢×٢، أقرب
/// كبسولة، وأحدث العناصر للوصول السريع. فتح أي درج يبقي الرفّ
/// والبحث والهيكل كما هم (vault2_browse_part.dart).
extension _Vault2HomePart on _Vault2ScreenState {
  Widget _buildVaultHome(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = _store.items;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final upcoming =
        items
            .where((i) => i.kind == Vault2Kind.capsule && i.openAtMs > nowMs)
            .toList()
          ..sort((a, b) => a.openAtMs.compareTo(b.openAtMs));
    final nextCapsule = upcoming.isEmpty ? null : upcoming.first;
    final searching = _query.trim().isNotEmpty;
    final results = searching ? _searchItems(_query) : const <Vault2Item>[];
    final recent = [...items]
      ..sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));

    return _vaultShell(
      context,
      subtitle: l10n.vaultOpenSubtitle,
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
      bottomBar: Row(
        children: [
          Expanded(
            child: _vaultPrimaryButton(
              context,
              label: l10n.vaultAddToVault,
              icon: Icons.add_rounded,
              onPressed: _busy ? null : _showAddSheet,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 56,
            child: _vaultGhostButton(
              context,
              label: '',
              icon: Icons.lock_outline_rounded,
              onPressed: _lockNow,
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _vaultSearchField(context),
          const SizedBox(height: 10),
          Row(
            children: [
              _vaultPill(
                context,
                label: l10n.vaultEncryptedOnDevice,
                icon: Icons.shield_outlined,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  searching
                      ? l10n.vaultSearchResultsCount(results.length)
                      : l10n.vaultItemsInDrawers(items.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: ThalabPalette.muted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _drawerRail(context),
          const SizedBox(height: 14),
          Expanded(
            child: searching
                ? _searchResultsList(context, results)
                : ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            l10n.vaultYourDrawers,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: ThalabPalette.text(context),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            l10n.vaultEachDrawerPlace,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: ThalabPalette.muted(context),
                            ),
                          ),
                        ],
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
                      if (nextCapsule != null) ...[
                        const SizedBox(height: 12),
                        _nextCapsuleCard(context, nextCapsule, nowMs),
                      ],
                      if (recent.isNotEmpty) ...[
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
                        for (final item in recent.take(4)) ...[
                          _itemRow(context, item),
                          const SizedBox(height: 8),
                        ],
                      ] else ...[
                        const SizedBox(height: 8),
                        _vaultEmptyState(
                          context,
                          icon: Icons.lock_outline_rounded,
                          title: l10n.vaultEmptyTitle,
                          subtitle: l10n.vaultEmptySubtitle,
                          actionLabel: l10n.vaultAddToVault,
                          onAction: _showAddSheet,
                        ),
                      ],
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

  /// بطاقة درج في الرئيسية: نفس بطاقة النظام، شارة بلون الدرج،
  /// وصف قصير وعدد حي وسهم — بلا مقبض مفتعل ولا ألوان صارخة.
  Widget _drawerCard(BuildContext context, int tab) {
    final l10n = AppLocalizations.of(context);
    final count = _drawerCount(tab);
    return Material(
      color: ThalabPalette.card(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openDrawer(tab),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: _vaultCardDecoration(context).copyWith(
            color: Colors.transparent,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _vaultBadge(context, tab),
                  const Spacer(),
                  _vaultPill(
                    context,
                    label: '$count',
                    color: _drawerTint(context, tab),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                _drawerName(l10n, tab),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.text(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _drawerDesc(l10n, tab),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: ThalabPalette.muted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// أقرب كبسولة: موعد حقيقي وعدّ تنازلي بالأيام، بلا شريط
  /// تقدّم مفتعل لا يعرف تاريخ الإنشاء.
  Widget _nextCapsuleCard(
    BuildContext context,
    Vault2Item capsule,
    int nowMs,
  ) {
    final l10n = AppLocalizations.of(context);
    final openAt = DateTime.fromMillisecondsSinceEpoch(capsule.openAtMs);
    final days = (capsule.openAtMs - nowMs) / Duration.millisecondsPerDay;
    final when = days < 1
        ? l10n.vaultCapsuleOpensTomorrow
        : l10n.vaultCapsuleOpensInDays(days.ceil());
    final date = '${openAt.day}/${openAt.month}/${openAt.year}';
    return Material(
      color: ThalabPalette.card(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openDrawer(3),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: _vaultCardDecoration(context).copyWith(
            color: Colors.transparent,
          ),
          child: Row(
            children: [
              _vaultBadge(context, 3),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.vaultNextCapsule,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                    Text(
                      '${capsule.name} — $date',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              _vaultPill(
                context,
                label: when,
                icon: Icons.hourglass_empty_rounded,
                color: _drawerTint(context, 3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
