part of 'vault2_screen.dart';

/// داخل الدرج وإعدادات الخزنة — نفس هيكل الرئيسية ورفّها وبحثها،
/// فالدرج ليس شاشة ثانية بل الرفّ نفسه ودرجٌ محدد فيه. فلاتر
/// لكل درج وفرز وإضافة سياقية، وإعدادات (رمز/بصمة/إخفاء/
/// تصدير/استيراد/مسح) في ورقة واحدة بنفس النظام.
extension _Vault2BrowsePart on _Vault2ScreenState {
  /// بحث داخل الخزنة المفتوحة فقط. كلمة سر الحساب لا تُبحث
  /// أبدًا، ونص الكبسولة المقفولة لا يُبحث حتى لا يتسرب محتواها
  /// من نتيجة بحث قبل موعدها.
  List<Vault2Item> _searchItems(String rawQuery, {int? onlyTab}) {
    final q = rawQuery.trim().toLowerCase();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    bool matches(Vault2Item i) {
      if (q.isEmpty) return true;
      if (i.name.toLowerCase().contains(q)) return true;
      if (i.kind == Vault2Kind.account &&
          i.secretUser.toLowerCase().contains(q)) {
        return true;
      }
      final textSearchable =
          i.kind == Vault2Kind.note ||
          (i.kind == Vault2Kind.capsule && i.openAtMs <= nowMs);
      return textSearchable && i.text.toLowerCase().contains(q);
    }

    return _store.items
        .where(
          (i) =>
              (onlyTab == null || _drawerKinds(onlyTab).contains(i.kind)) &&
              matches(i),
        )
        .toList();
  }

  /// خيارات فلتر كل درج: (قيمة، اسم). ٠ = الكل دائمًا.
  List<(int, String)> _filterOptions(AppLocalizations l10n, int tab) {
    return switch (tab) {
      0 => [(0, l10n.galleryFilterAll), (1, l10n.vaultFilterPinned)],
      1 => [
          (0, l10n.galleryFilterAll),
          (1, l10n.vaultFilterPinned),
          (2, vaultTagLabel(l10n, vaultTagPersonalCode)),
          (3, vaultTagLabel(l10n, vaultTagAccountsCode)),
          (4, vaultTagLabel(l10n, vaultTagStudyCode)),
        ],
      2 => [
          (0, l10n.galleryFilterAll),
          (1, l10n.vaultKindPhoto),
          (2, l10n.vaultKindFile),
        ],
      _ => [
          (0, l10n.galleryFilterAll),
          (1, l10n.vaultFilterLocked),
          (2, l10n.vaultFilterOpen),
        ],
    };
  }

  bool _passesFilter(Vault2Item i, int tab, int filter) {
    if (filter == 0) return true;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return switch ((tab, filter)) {
      (0, 1) || (1, 1) => i.pinned,
      (1, 2) => vaultTagCode(i.tag) == vaultTagPersonalCode,
      (1, 3) => vaultTagCode(i.tag) == vaultTagAccountsCode,
      (1, 4) => vaultTagCode(i.tag) == vaultTagStudyCode,
      (2, 1) => i.kind == Vault2Kind.photo,
      (2, 2) => i.kind == Vault2Kind.file,
      (3, 1) => i.openAtMs > nowMs,
      (3, 2) => i.openAtMs <= nowMs,
      _ => true,
    };
  }

  Widget _buildVault(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tab = _tab;
    final searching = _query.trim().isNotEmpty;
    var visible = _searchItems(_query, onlyTab: tab)
        .where((i) => _passesFilter(i, tab, _vaultFilter))
        .toList();
    visible.sort((a, b) {
      // المثبت أولًا دائمًا، ثم الأحدث/الأقدم حسب اختيار الفرز،
      // والكبسولات القادمة بأقرب موعد فتح أولًا.
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      if (tab == 3) return a.openAtMs.compareTo(b.openAtMs);
      return _sortNewest
          ? b.addedAtMs.compareTo(a.addedAtMs)
          : a.addedAtMs.compareTo(b.addedAtMs);
    });
    final drawerTotal = _drawerCount(tab);

    return _vaultShell(
      context,
      subtitle: '${_drawerName(l10n, tab)} · $drawerTotal',
      onBack: () => _setState(() => _drawerOpen = false),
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
              onPressed: _busy ? null : () => _addForDrawer(tab),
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
          _drawerRail(context, selected: tab),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final o in _filterOptions(l10n, tab)) ...[
                        _vaultChip(
                          context,
                          label: o.$2,
                          selected: _vaultFilter == o.$1,
                          onTap: () => _setState(() => _vaultFilter = o.$1),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ),
              _vaultChip(
                context,
                label: _sortNewest
                    ? l10n.gallerySortNewest
                    : l10n.gallerySortOldest,
                icon: Icons.swap_vert_rounded,
                selected: false,
                onTap: () => _setState(() => _sortNewest = !_sortNewest),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _busy
                ? _vaultLoading(context, l10n.vaultVerifying)
                : visible.isEmpty
                ? _drawerEmptyState(context, tab, searching: searching)
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _itemRow(context, visible[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _drawerEmptyState(
    BuildContext context,
    int tab, {
    required bool searching,
  }) {
    final l10n = AppLocalizations.of(context);
    if (searching || _vaultFilter != 0) {
      return _vaultEmptyState(
        context,
        icon: Icons.search_off_rounded,
        title: l10n.vaultSearchNoResults,
        subtitle: l10n.vaultSearchNoResultsHint,
        actionLabel: l10n.vaultSearchClear,
        onAction: () => _setState(() {
          _clearSearch();
          _vaultFilter = 0;
        }),
      );
    }
    final (title, subtitle) = switch (tab) {
      0 => (l10n.vaultEmptyTitle, l10n.vaultDrawerAccountsDesc),
      1 => (l10n.vaultEmptyNotesTitle, l10n.vaultEmptyNotesSub),
      2 => (l10n.vaultEmptyFilesTitle, l10n.vaultEmptyFilesSub),
      _ => (l10n.vaultEmptyCapsulesTitle, l10n.vaultEmptyCapsulesSub),
    };
    return _vaultEmptyState(
      context,
      icon: _drawerIcon(tab),
      title: title,
      subtitle: subtitle,
      actionLabel: l10n.vaultAddToVault,
      onAction: () => _addForDrawer(tab),
    );
  }

  /// إضافة سياقية من داخل الدرج: نفس إجراءات الإضافة الحالية،
  /// بلا ورقة اختيار وسيطة حين الدرج معروف.
  void _addForDrawer(int tab) {
    switch (tab) {
      case 0:
        _accountEditor();
      case 1:
        _noteEditor();
      case 2:
        _showAddSheet();
      default:
        _addCapsuleSheet();
    }
  }

  /// إعدادات الخزنة في ورقة واحدة: تغيير الرمز، البصمة القوية،
  /// الإخفاء من المزيد، التصدير/الاستيراد المشفر، القفل الفوري
  /// والمسح — كل الإجراءات الحالية بلا حذف أيٍّ منها.
  void _showVaultSettings() {
    final l10n = AppLocalizations.of(context);
    _vaultSheet<void>(
      context,
      title: l10n.commonSettings,
      icon: Icons.settings_outlined,
      children: [
        _vaultActionRow(
          context,
          icon: Icons.password_rounded,
          title: l10n.vaultChangePin,
          subtitle: _methodName(l10n, _credMethod),
          onTap: () {
            Navigator.pop(context);
            _changePinFlow();
          },
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: _vaultCardDecoration(context),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(
                    alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12,
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.fingerprint,
                  size: 21,
                  color: ThalabPalette.accentIcon(context),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  _bioEnabled
                      ? l10n.vaultDisableBiometric
                      : l10n.vaultEnableBiometric,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
              Switch(
                value: _bioEnabled,
                onChanged: (_) async {
                  Navigator.pop(context);
                  await _toggleBio();
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<bool>(
          valueListenable: VaultVisibility.hidden,
          builder: (context, hidden, _) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: _vaultCardDecoration(context),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: ThalabPalette.accent(context).withValues(
                      alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.visibility_off_outlined,
                    size: 21,
                    color: ThalabPalette.accentIcon(context),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.settingsVaultHidden,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: ThalabPalette.text(context),
                        ),
                      ),
                      Text(
                        l10n.settingsVaultHiddenSub,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: hidden,
                  onChanged: (v) => VaultVisibility.setHidden(v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        _vaultActionRow(
          context,
          icon: Icons.ios_share_rounded,
          title: l10n.pocketExport,
          onTap: () {
            Navigator.pop(context);
            _exportFlow();
          },
        ),
        const SizedBox(height: 8),
        _vaultActionRow(
          context,
          icon: Icons.file_download_outlined,
          title: l10n.pocketImport,
          onTap: () {
            Navigator.pop(context);
            _importFlow();
          },
        ),
        const SizedBox(height: 8),
        _vaultActionRow(
          context,
          icon: Icons.lock_outline_rounded,
          title: l10n.vaultLockTooltip,
          onTap: () {
            Navigator.pop(context);
            _lockNow();
          },
        ),
        const SizedBox(height: 8),
        _vaultActionRow(
          context,
          icon: Icons.delete_outline_rounded,
          title: l10n.vaultWipeMenu,
          danger: true,
          onTap: () {
            Navigator.pop(context);
            _wipeFlow();
          },
        ),
      ],
    );
  }
}
