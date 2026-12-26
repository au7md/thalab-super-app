part of 'music_sheets.dart';

/// تفاصيل المسار.
/// اتقصّ من music_sheets.dart زي ما هو، بلا أي تغيير.

Future<void> showTrackInfo(BuildContext context, ThalabAudioTrack t) {
  final c = MusicController.instance;
  var size = t.sizeBytes;
  if (size <= 0) {
    try {
      size = File(t.path).lengthSync();
    } catch (e) {
      ErrorLog.instance.record(
        'music: file size probe failed',
        StackTrace.current,
        kind: 'music',
        where: 'music:file-size-probe',
        errorType: '${e.runtimeType}',
      );
    }
  }
  final sizeText = size <= 0
      ? '—'
      : (size >= 1024 * 1024
            ? '${(size / (1024 * 1024)).toStringAsFixed(1)} MB'
            : '${(size / 1024).toStringAsFixed(0)} KB');
  final added = DateTime.fromMillisecondsSinceEpoch(t.dateAdded);
  String two(int v) => v.toString().padLeft(2, '0');
  final plays = c.playCounts[t.id] ?? 0;
  final l10n = AppLocalizations.of(context);
  final rows = <List<String>>[
    [l10n.musicInfoName, c.titleOf(t)],
    // بصدق: لا صف لفنان/ألبوم غير موجود في وسوم الملف.
    if (t.hasArtist) [l10n.musicArtist, t.artist],
    if (t.hasAlbum) [l10n.musicAlbum, t.album],
    [l10n.musicInfoDuration, fmtClockSeconds(t.durationSeconds)],
    [l10n.musicInfoSize, sizeText],
    [l10n.musicInfoFolder, t.folder],
    [
      l10n.musicInfoSource,
      t.sourceType == 'device'
          ? l10n.musicSourceDevice
          : (t.sourceType == 'recording'
                ? l10n.musicSourceRecording
                : l10n.musicSourceVideo),
    ],
    [
      l10n.musicInfoAdded,
      '${added.year}/${two(added.month)}/${two(added.day)}',
    ],
    [l10n.musicStatsTotalPlays, l10n.musicStatsPlayCount(plays)],
    [
      l10n.musicStatsListenedTime,
      formatListenedDuration(l10n, c.listenedSecondsOf(t)),
    ],
    [l10n.musicStatsLastPlayed, formatLastPlayed(l10n, c.lastPlayedMsOf(t))],
    [l10n.musicInfoLocation, t.path],
  ];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(26),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _handle(ctx),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        r[0],
                        style: TextStyle(
                          fontSize: 12,
                          color: ThalabPalette.muted(ctx),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        r[1],
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

// =====================================================================
// إضافة لقائمة تشغيل
// =====================================================================
