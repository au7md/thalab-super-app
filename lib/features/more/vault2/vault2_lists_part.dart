part of 'vault2_screen.dart';

/// قوائم الخزنة: صور وملفات وملاحظات وكبسولات ومجلدات.
///
/// تقسيم ملفات فقط (phase4-batch4): نفس الحالة والمنطق حرفيًا،
/// بلا أي تغيير سلوك — الامتداد على حالة الشاشة نفسها.
extension _Vault2ListsPart on _Vault2ScreenState {
  Widget _body() {
    switch (_tab) {
      case 0:
        return _photosGrid(_itemsOf(Vault2Kind.photo));
      case 1:
        return _filesList(_itemsOf(Vault2Kind.file));
      case 2:
        return _notesList(_itemsOf(Vault2Kind.note));
      case 3:
        return _capsulesList(_itemsOf(Vault2Kind.capsule));
      default:
        return _foldersList();
    }
  }

  Widget _empty(String title, String subtitle) =>
      FoxEmptyState(mood: FoxMood.idle, title: title, subtitle: subtitle);

  Widget _photosGrid(List<Vault2Item> photos) {
    final l10n = AppLocalizations.of(context);
    if (photos.isEmpty) {
      return _empty(l10n.vaultEmptyPhotosTitle, l10n.vaultEmptyPhotosSub);
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: photos.length,
      itemBuilder: (c, i) {
        final item = photos[i];
        return GestureDetector(
          onTap: () => _openPhoto(item),
          onLongPress: () => _itemActions(item),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              color: Theme.of(context).cardColor,
              child: FutureBuilder<Uint8List?>(
                future: _store.readThumb(item.id),
                builder: (c, snap) {
                  final bytes = snap.data;
                  if (bytes == null) {
                    return const Center(
                      child: Icon(Icons.lock_rounded, size: 18),
                    );
                  }
                  return Image.memory(bytes, fit: BoxFit.cover);
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _filesList(List<Vault2Item> files) {
    final l10n = AppLocalizations.of(context);
    if (files.isEmpty) {
      return _empty(l10n.vaultEmptyFilesTitle, l10n.vaultEmptyFilesSub);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: files.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final item = files[i];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.12),
              child: Icon(
                _iconFor(item),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            title: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${vault2SizeLabel(item.size)} • ${vault2DateLabel(item.addedAtMs)}',
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
            onTap: () => _itemActions(item),
            onLongPress: () => _confirmDelete(item),
          ),
        );
      },
    );
  }

  Widget _notesList(List<Vault2Item> notes) {
    final l10n = AppLocalizations.of(context);
    if (notes.isEmpty) {
      return _empty(l10n.vaultEmptyNotesTitle, l10n.vaultEmptyNotesSub);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: notes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final item = notes[i];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              item.pinned
                  ? Icons.push_pin_rounded
                  : Icons.sticky_note_2_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              item.text.trim().isEmpty
                  ? vault2DateLabel(item.addedAtMs)
                  : '${item.text.trim()}\n${vault2DateLabel(item.addedAtMs)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: thalabMuted(context)),
            ),
            isThreeLine: item.text.trim().isNotEmpty,
            onTap: () => _noteEditor(existing: item),
            onLongPress: () => _itemActions(item),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------- الكبسولات

  Widget _capsulesList(List<Vault2Item> caps) {
    final l10n = AppLocalizations.of(context);
    if (caps.isEmpty) {
      return _empty(l10n.vaultEmptyCapsulesTitle, l10n.vaultEmptyCapsulesSub);
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: caps.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final item = caps[i];
        final open = vaultCapsuleIsOpen(item, now);
        final daysLeft = vaultCapsuleDaysLeft(item, now);
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              open ? Icons.mark_email_read_rounded : Icons.lock_clock_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              open
                  ? (item.text.trim().isEmpty
                        ? l10n.vaultCapsuleOpen
                        : item.text.trim())
                  : l10n.vaultCapsuleOpensOn(
                      vault2DayLabel(item.openAtMs),
                      daysLeft <= 1
                          ? l10n.vaultCapsuleOpensTomorrow
                          : l10n.vaultCapsuleOpensInDays(daysLeft),
                    ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: thalabMuted(context)),
            ),
            isThreeLine: open && item.text.trim().isNotEmpty,
            onTap: () => _openCapsule(item, open),
            onLongPress: () => _itemActions(item),
          ),
        );
      },
    );
  }

  Future<void> _openCapsule(Vault2Item item, bool open) async {
    final l10n = AppLocalizations.of(context);
    if (!open) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(item.name),
          content: Text(
            l10n.vaultCapsuleLockedBody(vault2DayLabel(item.openAtMs)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.vaultOk),
            ),
          ],
        ),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.name),
        content: SingleChildScrollView(
          child: Text(
            item.text.trim().isEmpty ? l10n.vaultCapsuleEmpty : item.text,
            style: const TextStyle(height: 1.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.vaultOk),
          ),
        ],
      ),
    );
  }

  void _addCapsuleSheet() {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController();
    final body = TextEditingController();
    var when = DateTime.now().add(const Duration(days: 30));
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
                Text(
                  l10n.vaultKindCapsule,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: title,
                  decoration: InputDecoration(labelText: l10n.vaultTitleLabel),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: body,
                  maxLines: 5,
                  decoration: InputDecoration(
                    labelText: l10n.vaultMessageLabel,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_rounded),
                  title: Text(l10n.vaultCapsuleOpensAtLabel),
                  subtitle: Text(vault2DayLabel(when.millisecondsSinceEpoch)),
                  trailing: TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: when,
                        firstDate: DateTime.now().add(const Duration(days: 1)),
                        lastDate: DateTime.now().add(
                          const Duration(days: 365 * 30),
                        ),
                      );
                      if (picked != null) setS(() => when = picked);
                    },
                    child: Text(l10n.vaultChoose),
                  ),
                ),
                const SizedBox(height: 10),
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
                      final item = await _store.addCapsule(
                        title.text,
                        body.text,
                        openAtMs: when.millisecondsSinceEpoch,
                        folderId: (_folder.isEmpty || _folder == 'root')
                            ? ''
                            : _folder,
                      );
                      if (mounted) {
                        _toast(
                          item == null
                              ? l10n.vaultCapsuleSaveFailed
                              : l10n.vaultCapsuleSaved,
                        );
                      }
                    },
                    child: Text(l10n.vaultSaveCapsule),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _foldersList() {
    final l10n = AppLocalizations.of(context);
    if (_store.folders.isEmpty) {
      return _empty(l10n.vaultEmptyFoldersTitle, l10n.vaultEmptyFoldersSub);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: _store.folders.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final f = _store.folders[i];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              Icons.folder_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(f.name),
            subtitle: Text(
              l10n.vaultFolderItemCount(_store.itemsInFolder(f.id)),
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
            onTap: () => _setState(() {
              _folder = f.id;
              _tab = 0;
            }),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'rename') {
                  final name = await _askText(
                    l10n.vaultFolderNameLabel,
                    f.name,
                  );
                  if (name != null && name.trim().isNotEmpty) {
                    await _store.renameFolder(f.id, name);
                  }
                } else if (v == 'delete') {
                  await _deleteFolderFlow(f);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(l10n.vaultRename)),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(l10n.vaultDeleteFolder),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteFolderFlow(Vault2Folder folder) async {
    final l10n = AppLocalizations.of(context);
    final count = _store.itemsInFolder(folder.id);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultDeleteFolderTitle(folder.name)),
        content: Text(
          count == 0
              ? l10n.vaultDeleteFolderEmptyBody
              : l10n.vaultDeleteFolderBody(count),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          if (count > 0)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'move'),
              child: Text(l10n.vaultMoveItemsToNoFolder),
            ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: Text(l10n.vaultDeleteEverything),
          ),
        ],
      ),
    );
    if (choice == null) return;
    final ok = await _store.deleteFolder(
      folder.id,
      deleteItems: choice == 'delete',
    );
    if (!mounted) return;
    if (!ok) {
      _toast(l10n.vaultFolderDeleteFailed);
      return;
    }
    _setState(() {
      if (_folder == folder.id) _folder = '';
    });
    _toast(l10n.vaultFolderDeleted);
  }

  Future<String?> _askText(String label, [String initial = '']) async {
    final l10n = AppLocalizations.of(context);
    final c = TextEditingController(text: initial);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(l10n.vaultDone),
          ),
        ],
      ),
    );
    return value;
  }

  IconData _iconFor(Vault2Item item) {
    final m = item.mime.toLowerCase();
    final n = item.name.toLowerCase();
    if (m.startsWith('image/')) return Icons.image_rounded;
    if (m.startsWith('video/')) return Icons.videocam_rounded;
    if (m.startsWith('audio/') ||
        n.endsWith('.mp3') ||
        n.endsWith('.m4a') ||
        n.endsWith('.wav')) {
      return Icons.audiotrack_rounded;
    }
    if (n.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
    if (n.endsWith('.doc') || n.endsWith('.docx')) {
      return Icons.description_rounded;
    }
    if (n.endsWith('.xls') || n.endsWith('.xlsx')) {
      return Icons.table_chart_rounded;
    }
    if (n.endsWith('.zip') || n.endsWith('.rar') || n.endsWith('.7z')) {
      return Icons.folder_zip_rounded;
    }
    return Icons.insert_drive_file_rounded;
  }
}
