part of 'music_sheets.dart';

/// إعادة تسمية المسار وتأكيد الحذف.
/// اتقصّ من music_sheets.dart زي ما هو، بلا أي تغيير.

Future<void> showRenameDialog(
  BuildContext context,
  ThalabAudioTrack track,
) async {
  final c = MusicController.instance;
  final ctrl = TextEditingController(text: c.titleOf(track));
  final res = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(AppLocalizations.of(ctx).musicTrackRename),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: ctrl, autofocus: true),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(ctx).musicRenameNote,
            style: TextStyle(color: ThalabPalette.muted(ctx), fontSize: 11.5),
          ),
        ],
      ),
      actions: [
        if (c.customTitles.containsKey(track.id))
          TextButton(
            onPressed: () => Navigator.pop(ctx, '\u0000reset'),
            child: Text(AppLocalizations.of(ctx).musicOriginalName),
          ),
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
  if (res == null || res.isEmpty) return;
  if (res == '\u0000reset') {
    await c.resetTitle(track);
  } else {
    await c.renameTrack(track, res);
  }
}

Future<bool> confirmDeleteTracks(
  BuildContext context,
  List<ThalabAudioTrack> list,
) async {
  final c = MusicController.instance;
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        list.length == 1
            ? l10n.musicDeleteTrackTitle
            : l10n.musicDeleteTracksTitle(list.length),
      ),
      content: Text(
        list.length == 1
            ? l10n.musicDeleteTrackBody(c.titleOf(list.first))
            : l10n.musicDeleteTracksBody,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.commonDelete),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  Haptics.mediumImpact();
  final n = await c.deleteTracks(list);
  messenger.showSnackBar(
    SnackBar(
      content: Text(n > 0 ? l10n.musicDeletedCount(n) : l10n.musicDeleteFailed),
    ),
  );
  return n > 0;
}
