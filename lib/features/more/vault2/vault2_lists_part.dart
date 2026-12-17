part of 'vault2_screen.dart';

/// قوائم أدراج الجيب الأربعة: حسابات وملاحظات وملفات وكبسولات.
extension _Vault2ListsPart on _Vault2ScreenState {
  Widget _body() {
    switch (_tab) {
      case 0:
        return _accountsList(_itemsOf(Vault2Kind.account));
      case 1:
        return _notesList(_itemsOf(Vault2Kind.note));
      case 2:
        return _filesList(_filesDrawer());
      default:
        return _capsulesList(_itemsOf(Vault2Kind.capsule));
    }
  }

  Widget _empty(String title, String subtitle) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 100),
        child: Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.vault,
          ),
          child: FoxEmptyState(
            mood: FoxMood.idle,
            title: title,
            subtitle: subtitle,
          ),
        ),
      );

  /// كارت عنصر جيب مستقل بلغة اللوحة: أيقونة موحدة أو مصغّرة،
  /// عنوان ووصف، وسهم فتح في الجنب الفاضي. الضغطة الطويلة
  /// للإجراءات كما كانت، بلا أي محتوى سري في الكارت نفسه.
  Widget _vaultItemCard(
    BuildContext context, {
    required Widget leading,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    return Semantics(
      button: true,
      label:
          subtitle == null || subtitle.isEmpty ? title : '$title · $subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.card),
          onTap: () {
            Haptics.selectionClick();
            onTap();
          },
          onLongPress: onLongPress,
          child: Container(
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.vault,
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: ThalabType.bodyLg,
                          fontWeight: ThalabType.heavy,
                          color: ThalabPalette.text(context),
                          height: 1.3,
                        ),
                      ),
                      if (subtitle != null && subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: ThalabType.bodySm,
                            color: ThalabPalette.muted(context),
                            height: ThalabType.captionLineHeight,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const MoreCornerArrow(accent: MoreCornerColors.vault),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountsList(List<Vault2Item> accounts) {
    final l10n = AppLocalizations.of(context);
    if (accounts.isEmpty) {
      return _empty(l10n.vaultEmptyTitle, l10n.vaultEmptySubtitle);
    }
    return ListView.separated(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 100),
      itemCount: accounts.length,
      separatorBuilder: (_, __) => moreCornerGap,
      itemBuilder: (c, i) {
        final item = accounts[i];
        return _vaultItemCard(
          context,
          leading: MoreCornerIcon(
            icon: item.pinned ? Icons.push_pin_rounded : Icons.key_rounded,
            accent: MoreCornerColors.vault,
          ),
          title: item.name,
          subtitle: [
            if (item.secretUser.isNotEmpty) item.secretUser,
            if (item.expiresAtMs > 0) _expiryLabel(l10n, item),
          ].join(' • '),
          onTap: () => _openAccount(item),
          onLongPress: () => _itemActions(item),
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
      padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 100),
      itemCount: notes.length,
      separatorBuilder: (_, __) => moreCornerGap,
      itemBuilder: (c, i) {
        final item = notes[i];
        final sub = [
          if (item.text.trim().isNotEmpty) item.text.trim(),
          vault2DateLabel(item.addedAtMs),
          if (item.expiresAtMs > 0) _expiryLabel(l10n, item),
        ].join('\n');
        return _vaultItemCard(
          context,
          leading: MoreCornerIcon(
            icon: item.pinned
                ? Icons.push_pin_rounded
                : Icons.sticky_note_2_rounded,
            accent: MoreCornerColors.vault,
          ),
          title: item.name,
          subtitle: sub,
          onTap: () => _noteEditor(existing: item),
          onLongPress: () => _itemActions(item),
        );
      },
    );
  }

  /// درج الملفات: صور بمصغّراتها وملفات معًا في قائمة واحدة.
  Widget _filesList(List<Vault2Item> files) {
    final l10n = AppLocalizations.of(context);
    if (files.isEmpty) {
      return _empty(l10n.vaultEmptyFilesTitle, l10n.vaultEmptyFilesSub);
    }
    return ListView.separated(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 100),
      itemCount: files.length,
      separatorBuilder: (_, __) => moreCornerGap,
      itemBuilder: (c, i) {
        final item = files[i];
        final isPhoto = item.kind == Vault2Kind.photo;
        return _vaultItemCard(
          context,
          leading: isPhoto
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: FutureBuilder<Uint8List?>(
                      future: _store.readThumb(item.id),
                      builder: (c, snap) {
                        final bytes = snap.data;
                        if (bytes == null) {
                          return Container(
                            color: ThalabPalette.card(context),
                            child: Icon(
                              Icons.lock_rounded,
                              size: 18,
                              color: moreCornerReadable(
                                  context, MoreCornerColors.vault),
                            ),
                          );
                        }
                        return Image.memory(bytes, fit: BoxFit.cover);
                      },
                    ),
                  ),
                )
              : MoreCornerIcon(
                  icon: _iconFor(item),
                  accent: MoreCornerColors.vault,
                ),
          title: item.name,
          subtitle: '${_kindLabel(l10n, item.kind)} • '
              '${vault2SizeLabel(item.size)} • '
              '${vault2DateLabel(item.addedAtMs)}',
          onTap: () => isPhoto ? _openPhoto(item) : _itemActions(item),
          onLongPress: () => _itemActions(item),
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
      padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 100),
      itemCount: caps.length,
      separatorBuilder: (_, __) => moreCornerGap,
      itemBuilder: (c, i) {
        final item = caps[i];
        final open = vaultCapsuleIsOpen(item, now);
        final daysLeft = vaultCapsuleDaysLeft(item, now);
        return _vaultItemCard(
          context,
          leading: MoreCornerIcon(
            icon:
                open ? Icons.mark_email_read_rounded : Icons.lock_clock_rounded,
            accent: MoreCornerColors.vault,
          ),
          title: item.name,
          subtitle: open
              ? (item.text.trim().isEmpty
                  ? l10n.vaultCapsuleOpen
                  : item.text.trim())
              : l10n.vaultCapsuleOpensOn(
                  vault2DayLabel(item.openAtMs),
                  daysLeft <= 1
                      ? l10n.vaultCapsuleOpensTomorrow
                      : l10n.vaultCapsuleOpensInDays(daysLeft),
                ),
          onTap: () => _openCapsule(item, open),
          onLongPress: () => _itemActions(item),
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
          backgroundColor: ThalabPalette.card(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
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
        backgroundColor: ThalabPalette.card(ctx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Text(item.name),
        content: SingleChildScrollView(
          child: Text(
            item.text.trim().isEmpty ? l10n.vaultCapsuleEmpty : item.text,
            style: const TextStyle(height: 1.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _shareItem(item);
            },
            child: Text(l10n.commonShare),
          ),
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
      backgroundColor: ThalabPalette.background(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                Row(
                  children: [
                    const MoreCornerIcon(
                      icon: Icons.lock_clock_rounded,
                      accent: MoreCornerColors.vault,
                      size: 42,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      l10n.vaultKindCapsule,
                      style: TextStyle(
                        fontWeight: ThalabType.heavy,
                        fontSize: ThalabType.title,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                  ],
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
                MoreCornerSettingRow(
                  icon: Icons.event_rounded,
                  accent: MoreCornerColors.vault,
                  title: l10n.vaultCapsuleOpensAtLabel,
                  subtitle: '${vault2DayLabel(when.millisecondsSinceEpoch)} '
                      '${when.hour.toString().padLeft(2, '0')}:'
                      '${when.minute.toString().padLeft(2, '0')}',
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: when,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(
                        const Duration(days: 365 * 30),
                      ),
                    );
                    if (picked == null || !ctx.mounted) return;
                    final time = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay.fromDateTime(when),
                    );
                    setS(() {
                      when = DateTime(
                        picked.year,
                        picked.month,
                        picked.day,
                        time?.hour ?? when.hour,
                        time?.minute ?? when.minute,
                      );
                    });
                  },
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MoreCornerColors.vault,
                      foregroundColor: ThalabPalette.ivory,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () async {
                      if (title.text.trim().isEmpty &&
                          body.text.trim().isEmpty) {
                        return;
                      }
                      if (!when.isAfter(DateTime.now())) {
                        _toast(l10n.vaultCapsuleOpensAtLabel);
                        return;
                      }
                      Navigator.pop(ctx);
                      final item = await _store.addCapsule(
                        title.text,
                        body.text,
                        openAtMs: when.millisecondsSinceEpoch,
                      );
                      // تنبيه عند حلول الموعد عبر خدمة الإشعارات.
                      if (item != null) await _syncCapsuleReminders();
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
