part of 'vault2_screen.dart';

/// إجراءات العناصر: إضافة واستيراد ومجلدات وملاحظات ومشاركة وحذف ونقل.
///
/// تقسيم ملفات فقط (phase4-batch4): نفس الحالة والمنطق حرفيًا،
/// بلا أي تغيير سلوك — الامتداد على حالة الشاشة نفسها.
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
              leading: const Icon(Icons.sticky_note_2_rounded),
              title: Text(l10n.vaultNewNote),
              onTap: () {
                Navigator.pop(ctx);
                _noteEditor();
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
            ListTile(
              leading: const Icon(Icons.create_new_folder_rounded),
              title: Text(l10n.vaultNewFolder),
              onTap: () {
                Navigator.pop(ctx);
                _folderDialog();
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
      final target = (_folder.isEmpty || _folder == 'root') ? '' : _folder;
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
            folderId: target,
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
      // النسخ الصريحة تُحذف مهما حدث أثناء الاستيراد.
      await Vault2Picker.cleanup(picked);
      _pauseLock = false;
      if (mounted) _setState(() => _busy = false);
    }
  }

  Future<void> _folderDialog() async {
    final l10n = AppLocalizations.of(context);
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultNewFolder),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.vaultFolderNameLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(l10n.vaultCreate),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final f = await _store.addFolder(name);
    if (!mounted) return;
    if (f == null) {
      _toast(l10n.vaultFolderCreateFailed);
    } else {
      _toast(l10n.vaultFolderCreated);
    }
  }

  void _noteEditor({Vault2Item? existing}) {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController(text: existing?.name ?? '');
    final body = TextEditingController(text: existing?.text ?? '');
    // الوسم يُخزَّن رمزًا ثابتًا؛ الوسوم العربية القديمة تُطبَّع للرمز
    // حتى لا تنكسر الشارة المختارة عند تبديل لغة الواجهة.
    String tag = vaultTagCode(existing?.tag ?? vaultTagPersonalCode);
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
                          folderId: (_folder.isEmpty || _folder == 'root')
                              ? ''
                              : _folder,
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
    return value;
  }

  // ------------------------------------------------------------- عرض العناصر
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

  Future<void> _shareItem(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final path = await _store.exportToTemp(item.id);
    if (path == null) {
      _toast(l10n.vaultFilePrepareFailed);
      return;
    }
    _pauseLock = true;
    try {
      await Share.shareXFiles([XFile(path)], subject: item.name);
    } catch (e) {
      _toast(l10n.vaultShareFailed);
    } finally {
      _pauseLock = false;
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
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await _store.deleteItem(item.id);
    if (!mounted) return;
    _toast(done ? l10n.vaultDeleted : l10n.vaultDeleteFailed);
  }

  Future<void> _itemActions(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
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
            ListTile(
              leading: const Icon(Icons.ios_share_rounded),
              title: Text(l10n.vaultShareCopy),
              subtitle: Text(l10n.vaultShareCopySub),
              onTap: () => Navigator.pop(ctx, 'share'),
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_rounded),
              title: Text(l10n.vaultMoveToFolder),
              onTap: () => Navigator.pop(ctx, 'move'),
            ),
            if (item.kind == Vault2Kind.note)
              ListTile(
                leading: const Icon(Icons.push_pin_rounded),
                title: Text(item.pinned ? l10n.vaultUnpin : l10n.vaultPinTop),
                onTap: () => Navigator.pop(ctx, 'pin'),
              ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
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
        break;
      case 'move':
        await _moveDialog(item);
        break;
      case 'pin':
        await _store.togglePin(item.id);
        break;
      case 'delete':
        await _confirmDelete(item);
        break;
    }
  }

  Future<void> _moveDialog(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.vaultMoveToFolder),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'root'),
            child: Text(l10n.vaultNoFolder),
          ),
          for (final f in _store.folders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f.id),
              child: Text(f.name),
            ),
        ],
      ),
    );
    if (choice == null) return;
    final ok = await _store.moveItem(item.id, choice == 'root' ? '' : choice);
    if (!mounted) return;
    _toast(ok ? l10n.vaultMoved : l10n.vaultMoveFailed);
  }
}
