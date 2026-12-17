part of 'vault2_screen.dart';

/// إجراءات عناصر الجيب: إضافة وحسابات وملاحظات ومشاركة وحذف.
/// مشاركة الحساب ممنوعة مقصودًا (سر لا يخرج)، ومشاركة الملاحظة
/// والكبسولة المفتوحة نصية تعمل، والملف/الصورة نسخة مؤقتة.
extension _Vault2ActionsPart on _Vault2ScreenState {
  // ------------------------------------------------------------- الإضافة
  void _showAddSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.key_rounded),
              title: Text(l10n.vaultAccountDataTitle),
              onTap: () {
                Navigator.pop(ctx);
                _accountEditor();
              },
            ),
            ListTile(
              leading: const Icon(Icons.sticky_note_2_rounded),
              title: Text(l10n.vaultNewNote),
              onTap: () {
                Navigator.pop(ctx);
                _noteEditor();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(l10n.vaultAddPhoto),
              subtitle: Text(l10n.vaultAddPhotoSub),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndImport(imagesOnly: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file_rounded),
              title: Text(l10n.vaultAddFile),
              subtitle: Text(l10n.vaultAddFileSub),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndImport(imagesOnly: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock_clock_rounded),
              title: Text(l10n.vaultKindCapsule),
              subtitle: Text(l10n.vaultCapsuleSub),
              onTap: () {
                Navigator.pop(ctx);
                _addCapsuleSheet();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndImport({required bool imagesOnly}) async {
    final l10n = AppLocalizations.of(context);
    if (_busy) return;
    _setState(() => _busy = true);
    _pauseLock = true;
    var picked = const <Vault2PickedFile>[];
    try {
      picked = await Vault2Picker.pick(imagesOnly: imagesOnly);
      if (picked.isEmpty) return;
      var ok = 0;
      final errors = <String>[];
      for (final f in picked) {
        try {
          final file = File(f.path);
          final len = await file.length();
          if (len > Vault2Store.maxFileBytes) {
            errors.add(l10n.vaultImportTooBig(f.name));
            continue;
          }
          final bytes = await file.readAsBytes();
          await _store.importBytes(
            bytes: bytes,
            name: f.name,
            mime: f.mime,
            preferPhoto: imagesOnly,
          );
          ok++;
        } catch (e) {
          errors.add('${f.name}: $e');
        }
      }
      if (!mounted) return;
      if (ok > 0) {
        Haptics.mediumImpact();
        _toast(l10n.vaultImportedCount(ok));
      }
      if (errors.isNotEmpty) _toast(errors.first);
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      await Vault2Picker.cleanup(picked);
      _pauseLock = false;
      _armAutoLock();
      if (mounted) _setState(() => _busy = false);
    }
  }

  /// شرائح الانتهاء الذاتي الاختياري (حساب/ملاحظة).
  Widget _expiryChips(
    AppLocalizations l10n,
    int? hours,
    ValueChanged<int?> onPick,
  ) {
    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: Text(l10n.vaultNoSelfDestruct),
          selected: hours == null,
          onSelected: (_) => onPick(null),
        ),
        for (final h in const [1, 24])
          ChoiceChip(
            label: Text(l10n.vaultDestroyAfter(h)),
            selected: hours == h,
            onSelected: (_) => onPick(h),
          ),
        ChoiceChip(
          label: Text(l10n.vaultDestroyWeek),
          selected: hours == 168,
          onSelected: (_) => onPick(168),
        ),
      ],
    );
  }

  int? _expiryHoursOf(Vault2Item? item) {
    final exp = item?.expiresAtMs ?? 0;
    if (exp <= 0) return null;
    final leftMs = exp - DateTime.now().millisecondsSinceEpoch;
    if (leftMs <= 0) return null;
    final hours = (leftMs / 3600000).ceil();
    return hours <= 1 ? 1 : (hours <= 24 ? 24 : 168);
  }

  int _expiryMs(int? hours) => hours == null
      ? 0
      : DateTime.now().add(Duration(hours: hours)).millisecondsSinceEpoch;

  // ------------------------------------------------------------- الحسابات
  void _accountEditor({Vault2Item? existing}) {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController(text: existing?.name ?? '');
    final user = TextEditingController(text: existing?.secretUser ?? '');
    final pass = TextEditingController(text: existing?.secretPass ?? '');
    final note = TextEditingController(text: existing?.text ?? '');
    var expiry = _expiryHoursOf(existing);
    var showPass = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.vaultAccountDataTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: title,
                  decoration: InputDecoration(labelText: l10n.vaultTitleLabel),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: user,
                  decoration:
                      InputDecoration(labelText: l10n.vaultUsernameLabel),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: pass,
                  obscureText: !showPass,
                  decoration: InputDecoration(
                    labelText: l10n.vaultPasswordLabel,
                    suffixIcon: IconButton(
                      tooltip: showPass ? l10n.vaultHide : l10n.vaultShow,
                      icon: Icon(showPass
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded),
                      onPressed: () => setS(() => showPass = !showPass),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: note,
                  maxLines: 2,
                  decoration:
                      InputDecoration(labelText: l10n.vaultContentLabel),
                ),
                const SizedBox(height: 12),
                _expiryChips(l10n, expiry, (h) => setS(() => expiry = h)),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: ThalabTheme.onAccent,
                    ),
                    onPressed: () async {
                      if (title.text.trim().isEmpty &&
                          user.text.trim().isEmpty &&
                          pass.text.isEmpty) {
                        return;
                      }
                      Navigator.pop(ctx);
                      final ok = existing == null
                          ? await _store.addAccount(
                                title: title.text,
                                user: user.text,
                                pass: pass.text,
                                note: note.text,
                                expiresAtMs: _expiryMs(expiry),
                              ) !=
                              null
                          : await _store.updateAccount(
                              existing.id,
                              title: title.text,
                              user: user.text,
                              pass: pass.text,
                              note: note.text,
                              expiresAtMs: _expiryMs(expiry),
                            );
                      if (mounted) {
                        _toast(ok ? l10n.vaultNoteSaved : l10n.vaultNoteSaveFailed);
                      }
                    },
                    child: Text(
                      existing == null ? l10n.commonSave : l10n.vaultUpdate,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// نسخ سر للحافظة يمسحها بعد 30 ثانية إن لم تتغير.
  Future<void> _copySecret(String label, String value) async {
    final l10n = AppLocalizations.of(context);
    if (value.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: value));
    _toast(l10n.vaultCopied(label));
    _clipTimer?.cancel();
    _clipTimer = Timer(const Duration(seconds: 30), () async {
      final cur = await Clipboard.getData(Clipboard.kTextPlain);
      if (cur?.text == value) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }

  /// عرض حساب: المستخدم وكلمة السر مقنّعة حتى الإظهار، ونسخ لكلٍّ.
  void _openAccount(Vault2Item item) {
    final l10n = AppLocalizations.of(context);
    var revealed = false;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
              ),
              if (item.expiresAtMs > 0) ...[
                const SizedBox(height: 4),
                Text(
                  _expiryLabel(l10n, item),
                  style: TextStyle(fontSize: 12, color: MoreSunny.goldDeep),
                ),
              ],
              const SizedBox(height: 12),
              _secretRow(
                l10n.vaultUserLabel,
                item.secretUser,
                item.secretUser,
                null,
              ),
              _secretRow(
                l10n.vaultPasswordLabel,
                revealed ? item.secretPass : '••••••••',
                item.secretPass,
                IconButton(
                  tooltip: revealed ? l10n.vaultHide : l10n.vaultShow,
                  icon: Icon(revealed
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded),
                  onPressed: () => setS(() => revealed = !revealed),
                ),
              ),
              if (item.text.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(item.text, style: const TextStyle(height: 1.6)),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _accountEditor(existing: item);
                      },
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: Text(l10n.vaultEditAction),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: MoreSunny.ember,
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _confirmDelete(item);
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(l10n.commonDelete),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _secretRow(
    String label,
    String shown,
    String value,
    Widget? trailing,
  ) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 12)),
      subtitle: Text(
        shown.isEmpty ? '—' : shown,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailing != null) trailing,
          IconButton(
            tooltip: l10n.vaultCopy,
            icon: const Icon(Icons.copy_rounded, size: 20),
            onPressed:
                value.isEmpty ? null : () => _copySecret(label, value),
          ),
        ],
      ),
    );
  }

  String _expiryLabel(AppLocalizations l10n, Vault2Item item) {
    final leftMs =
        item.expiresAtMs - DateTime.now().millisecondsSinceEpoch;
    final hours = leftMs <= 0 ? 0 : (leftMs / 3600000).ceil();
    return l10n.vaultExpiresIn(hours);
  }

  // ------------------------------------------------------------- الملاحظات
  void _noteEditor({Vault2Item? existing}) {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController(text: existing?.name ?? '');
    final body = TextEditingController(text: existing?.text ?? '');
    String tag = vaultTagCode(existing?.tag ?? vaultTagPersonalCode);
    var expiry = _expiryHoursOf(existing);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: title,
                  decoration: InputDecoration(labelText: l10n.vaultTitleLabel),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: body,
                  maxLines: 5,
                  decoration: InputDecoration(
                    labelText: l10n.vaultContentLabel,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in const [
                      vaultTagPersonalCode,
                      vaultTagAccountsCode,
                      vaultTagStudyCode,
                    ])
                      ChoiceChip(
                        label: Text(vaultTagLabel(l10n, t)),
                        selected: tag == t,
                        onSelected: (_) => setS(() => tag = t),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _expiryChips(l10n, expiry, (h) => setS(() => expiry = h)),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: ThalabTheme.onAccent,
                    ),
                    onPressed: () async {
                      if (title.text.trim().isEmpty &&
                          body.text.trim().isEmpty) {
                        return;
                      }
                      Navigator.pop(ctx);
                      if (existing == null) {
                        final item = await _store.addNote(
                          title.text,
                          body.text,
                          tag: tag,
                          expiresAtMs: _expiryMs(expiry),
                        );
                        if (mounted) {
                          _toast(
                            item == null
                                ? l10n.vaultNoteSaveFailed
                                : l10n.vaultNoteSaved,
                          );
                        }
                      } else {
                        final ok = await _store.updateNote(
                          existing.id,
                          title: title.text,
                          body: body.text,
                          tag: tag,
                          expiresAtMs: _expiryMs(expiry),
                        );
                        if (mounted) {
                          _toast(
                            ok ? l10n.vaultUpdated : l10n.vaultUpdateFailed,
                          );
                        }
                      }
                    },
                    child: Text(
                      existing == null ? l10n.commonSave : l10n.vaultUpdate,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<String?> _askPin(String title, {int maxLength = 6}) async {
    final l10n = AppLocalizations.of(context);
    final c = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: maxLength,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(l10n.vaultConfirm),
          ),
        ],
      ),
    );
    c.dispose();
    return value;
  }

  // ------------------------------------------------------------- عرض ومشاركة
  Future<void> _openPhoto(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final bytes = await _store.readItemBytes(item.id);
    if (!mounted) return;
    if (bytes == null) {
      _toast(l10n.vaultPhotoDecryptFailed);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Vault2PhotoViewer(
          item: item,
          bytes: bytes,
          onShare: () => _shareItem(item),
          onDelete: () => _confirmDelete(item),
        ),
      ),
    );
  }

  /// مشاركة تعمل لكل درج إلا الحساب: ملاحظة/كبسولة مفتوحة نصًا،
  /// وصورة/ملف نسخة مؤقتة مفكوكة تُمسح عند القفل.
  Future<void> _shareItem(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    if (item.kind == Vault2Kind.account) return;
    _pauseLock = true;
    try {
      if (item.kind == Vault2Kind.note ||
          item.kind == Vault2Kind.capsule) {
        final open = item.kind == Vault2Kind.note ||
            vaultCapsuleIsOpen(
              item,
              DateTime.now().millisecondsSinceEpoch,
            );
        if (!open) {
          _toast(
            l10n.vaultCapsuleLockedUntil(vault2DayLabel(item.openAtMs)),
          );
          return;
        }
        final text = item.text.trim().isEmpty
            ? item.name
            : '${item.name}\n\n${item.text.trim()}';
        await Share.share(text, subject: item.name);
        return;
      }
      final path = await _store.exportToTemp(item.id);
      if (path == null) {
        _toast(l10n.vaultFilePrepareFailed);
        return;
      }
      await Share.shareXFiles([XFile(path)], subject: item.name);
    } catch (e) {
      _toast(l10n.vaultShareFailed);
    } finally {
      _pauseLock = false;
      _armAutoLock();
    }
  }

  Future<void> _confirmDelete(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultDeleteTitle),
        content: Text(l10n.vaultDeleteBody(item.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: MoreSunny.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await _store.deleteItem(item.id);
    if (done && item.kind == Vault2Kind.capsule) {
      await _syncCapsuleReminders();
    }
    if (!mounted) return;
    _toast(done ? l10n.vaultDeleted : l10n.vaultDeleteFailed);
  }

  Future<void> _itemActions(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final capsuleOpen = item.kind != Vault2Kind.capsule ||
        vaultCapsuleIsOpen(item, DateTime.now().millisecondsSinceEpoch);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.kind != Vault2Kind.account && capsuleOpen)
              ListTile(
                leading: const Icon(Icons.ios_share_rounded),
                title: Text(l10n.vaultShareCopy),
                subtitle: Text(l10n.vaultShareCopySub),
                onTap: () => Navigator.pop(ctx, 'share'),
              ),
            if (item.kind == Vault2Kind.account ||
                item.kind == Vault2Kind.note)
              ListTile(
                leading: const Icon(Icons.edit_rounded),
                title: Text(l10n.vaultEditAction),
                onTap: () => Navigator.pop(ctx, 'edit'),
              ),
            if (item.kind == Vault2Kind.note ||
                item.kind == Vault2Kind.account)
              ListTile(
                leading: const Icon(Icons.push_pin_rounded),
                title: Text(item.pinned ? l10n.vaultUnpin : l10n.vaultPinTop),
                onTap: () => Navigator.pop(ctx, 'pin'),
              ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: MoreSunny.ember,
              ),
              title: Text(l10n.commonDelete),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'share':
        await _shareItem(item);
      case 'edit':
        if (item.kind == Vault2Kind.account) {
          _accountEditor(existing: item);
        } else {
          _noteEditor(existing: item);
        }
      case 'pin':
        await _store.togglePin(item.id);
      case 'delete':
        await _confirmDelete(item);
    }
  }
}
