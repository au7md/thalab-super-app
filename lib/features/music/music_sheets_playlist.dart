part of 'music_sheets.dart';

/// الإضافة لقائمة تشغيل وطلب اسم القائمة.
/// اتقصّ من music_sheets.dart زي ما هو، بلا أي تغيير.

Future<void> showAddToPlaylistSheet(
  BuildContext context,
  List<ThalabAudioTrack> list,
) {
  final c = MusicController.instance;
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(26),
    builder: (ctx) => AnimatedBuilder(
      animation: c,
      builder: (ctx, _) {
        final l = AppLocalizations.of(ctx);
        final names = c.playlists.keys.toList();
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.7,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _handle(ctx),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          list.length == 1
                              ? l.musicAddToPlaylist
                              : l.musicAddManyToPlaylist(list.length),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final name = await _askName(
                            ctx,
                            l.musicPlaylistNew,
                            '',
                            l.musicPlaylistNameHint,
                          );
                          if (name == null || name.isEmpty) return;
                          final ok = await c.createPlaylist(name);
                          if (!ok) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(l.musicPlaylistNameTaken)),
                            );
                            return;
                          }
                          await c.addToPlaylist(name, list.map((t) => t.id));
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(l.musicAddedToPlaylist(name)),
                            ),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        icon: Icon(
                          Icons.add_rounded,
                          color: ThalabPalette.accent(context),
                        ),
                        label: Text(
                          l.musicPlaylistNewShort,
                          style: TextStyle(
                            color: ThalabPalette.accent(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (names.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          l.musicNoPlaylistsYet,
                          style: TextStyle(color: ThalabPalette.muted(ctx)),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: names.map((n) {
                          final ids = c.playlists[n] ?? <String>[];
                          final all = list.every((t) => ids.contains(t.id));
                          return ListTile(
                            leading: Icon(
                              all
                                  ? Icons.check_circle_rounded
                                  : Icons.queue_music_rounded,
                              color: ThalabPalette.accent(context),
                            ),
                            title: Text(
                              n,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              tracksCountLocalized(
                                AppLocalizations.of(ctx),
                                ids.length,
                              ),
                            ),
                            onTap: () async {
                              if (list.length == 1 && all) {
                                await c.removeFromPlaylist(n, list.first.id);
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      l.musicRemovedFromPlaylist(n),
                                    ),
                                  ),
                                );
                              } else {
                                await c.addToPlaylist(n, list.map((t) => t.id));
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(l.musicAddedToPlaylist(n)),
                                  ),
                                );
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Future<String?> _askName(
  BuildContext context,
  String title,
  String initial,
  String hint,
) async {
  final ctrl = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(AppLocalizations.of(ctx).commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
          ),
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: Text(AppLocalizations.of(ctx).commonSave),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

Future<String?> askPlaylistName(BuildContext context, {String initial = ''}) {
  final l = AppLocalizations.of(context);
  return _askName(
    context,
    initial.isEmpty ? l.musicPlaylistNew : l.musicPlaylistRename,
    initial,
    l.musicPlaylistNameHint,
  );
}

// =====================================================================
// مؤقّت النوم
// =====================================================================
