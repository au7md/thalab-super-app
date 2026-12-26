part of 'music_sheets.dart';

/// شيت قائمة الانتظار.
/// اتقصّ من music_sheets.dart زي ما هو، بلا أي تغيير.

Future<void> showQueueSheet(BuildContext context) {
  final c = MusicController.instance;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    builder: (ctx) => AnimatedBuilder(
      animation: c,
      builder: (ctx, _) {
        final list = c.queueInPlayOrder;
        final pos = c.currentOrderPos;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.82,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _handle(ctx),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppLocalizations.of(ctx).musicQueueTitle(list.length),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (list.length > 1)
                        TextButton(
                          onPressed: c.clearQueueExceptCurrent,
                          child: Text(
                            AppLocalizations.of(ctx).musicClearRest,
                            style: TextStyle(
                              color: ThalabPalette.readable(
                                context,
                                ThalabPalette.accentReadable(context),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text(
                    AppLocalizations.of(ctx).musicQueueHint,
                    style: TextStyle(
                      color: ThalabPalette.muted(ctx),
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: list.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(30),
                            child: Text(
                              AppLocalizations.of(ctx).musicQueueEmpty,
                            ),
                          )
                        : ReorderableListView.builder(
                            shrinkWrap: true,
                            buildDefaultDragHandles: false,
                            itemCount: list.length,
                            onReorderItem: c.moveInQueue,
                            itemBuilder: (context, i) {
                              final t = list[i];
                              final isCur = i == pos;
                              return ListTile(
                                key: ValueKey('${t.id}#$i'),
                                dense: true,
                                minTileHeight: 48,
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: audioCoverColors(t.coverSeed),
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: ExcludeSemantics(
                                    child: Center(
                                      child: isCur
                                          ? const Icon(
                                              Icons.graphic_eq_rounded,
                                              color: ThalabPalette.ivory,
                                              size: 20,
                                            )
                                          : Text(
                                              t.coverInitial,
                                              style: const TextStyle(
                                                color: ThalabPalette.ivory,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                                title: Text(
                                  c.titleOf(t),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: isCur
                                        ? ThalabPalette.readable(
                                            context,
                                            ThalabPalette.accent(context),
                                          )
                                        : null,
                                  ),
                                ),
                                subtitle: Text(
                                  fmtClockSeconds(t.durationSeconds),
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onTap: () => c.jumpToOrderPos(i),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!isCur)
                                      IconButton(
                                        tooltip: AppLocalizations.of(ctx)
                                            .musicRemoveFromQueue,
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 20,
                                        ),
                                        onPressed: () => c.removeFromQueueAt(i),
                                      ),
                                    ReorderableDragStartListener(
                                      index: i,
                                      child: const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Icon(Icons.drag_handle_rounded),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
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

// =====================================================================
// المشغّل الكامل
// =====================================================================
