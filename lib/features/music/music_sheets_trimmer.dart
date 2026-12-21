part of 'music_sheets.dart';

/// فتح شاشة تقطيع المسار.
/// اتقصّ من music_sheets.dart زي ما هو، بلا أي تغيير.

Future<void> openTrimmerFor(
  BuildContext context,
  ThalabAudioTrack track,
) async {
  final c = MusicController.instance;
  await c.pause();
  if (!context.mounted) return;
  final saved = await Navigator.push<bool>(
    context,
    MaterialPageRoute<bool>(
      builder: (_) => AudioTrimmerStudioScreen(
        filePath: track.path,
        initialTitle: c.titleOf(track),
      ),
    ),
  );
  if (saved == true) await c.loadLibrary(silent: true);
}

// =====================================================================
// إعادة التسمية / الحذف / التفاصيل
// =====================================================================
