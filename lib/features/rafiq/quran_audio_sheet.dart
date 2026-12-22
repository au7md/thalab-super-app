part of 'quran_screen.dart';

// شيت «التلاوة»: تنزيل سورة كاملة عند الطلب مع تقدّم بالبايت، وحذف
// التنزيل، وإدارة كل ما نُزِّل. الصوت مش محزَّم — كله من AlQuran Cloud
// ويُحفظ في مستندات التطبيق (QuranAudioStore).

extension _QuranReaderAudioSheet on _QuranPageReaderScreenState {
  /// يفتح شيت التلاوة للسورة الحالية. [surahNum] سورة الصفحة المفتوحة.
  Future<void> _openQuranAudioSheet(int surahNum) async {
    final l10n = AppLocalizations.of(context);
    final surahName = quran.getSurahNameArabic(surahNum);
    Haptics.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isNight
          ? ThalabPalette.nightCard
          : const Color(0xFFFFFDF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return _QuranAudioSheetBody(
            surahNum: surahNum,
            surahName: surahName,
            isNight: _isNight,
            l10n: l10n,
            onChanged: () => setSheetState(() {}),
          );
        },
      ),
    );
  }
}

class _QuranAudioSheetBody extends StatefulWidget {
  final int surahNum;
  final String surahName;
  final bool isNight;
  final AppLocalizations l10n;
  final VoidCallback onChanged;

  const _QuranAudioSheetBody({
    required this.surahNum,
    required this.surahName,
    required this.isNight,
    required this.l10n,
    required this.onChanged,
  });

  @override
  State<_QuranAudioSheetBody> createState() => _QuranAudioSheetBodyState();
}

class _QuranAudioSheetBodyState extends State<_QuranAudioSheetBody> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _busy = false;
  int _received = 0;
  int _total = 0;
  int _cachedBytes = 0;
  Set<int> _downloaded = const {};

  Color get _ink =>
      widget.isNight ? ThalabPalette.nightText : ThalabPalette.ink;
  Color get _muted =>
      widget.isNight ? const Color(0xFFD8C7B2) : const Color(0xFF6B5B47);

  @override
  void initState() {
    super.initState();
    _refresh();
    _player.positionStream.listen((p) {
      if (!mounted) return;
      setState(() => _position = p);
    });
    _player.playerStateStream.listen((state) {
      if (!mounted) return;
      setState(() {
        _playing =
            state.playing && state.processingState != ProcessingState.completed;
        _duration = _player.duration;
      });
    });
  }

  @override
  void dispose() {
    // الصوت ما يفضلش شغال بعد قفل الشيت.
    _player.stop();
    _player.dispose();
    super.dispose();
  }

  /// تشغيل/إيقاف: الملف المنزَّل أولًا، وإلا بث من نفس المصدر.
  Future<void> _togglePlay() async {
    try {
      if (_playing) {
        await _player.pause();
        return;
      }
      if (_player.audioSource == null) {
        final file = await QuranAudioStore.fileForSurah(widget.surahNum);
        if (await file.exists()) {
          await _player.setFilePath(file.path);
        } else {
          await _player.setUrl(quranSurahAudioUrl(widget.surahNum));
        }
      }
      await _player.play();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(widget.l10n.quranAudioPlayFailed)),
        );
    }
  }

  String _clock(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    final mm = _uiDigits(context, m.toString().padLeft(2, '0'));
    final ss = _uiDigits(context, s.toString().padLeft(2, '0'));
    return '$mm:$ss';
  }

  Future<void> _refresh() async {
    final downloaded = await QuranAudioStore.downloadedSurahs();
    final bytes = await QuranAudioStore.totalBytes();
    if (!mounted) return;
    setState(() {
      _downloaded = downloaded;
      _cachedBytes = bytes;
    });
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _received = 0;
      _total = 0;
    });
    try {
      await QuranAudioStore.downloadSurah(
        widget.surahNum,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
          });
        },
      );
      await _refresh();
      widget.onChanged();
    } on QuranAudioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(widget.l10n.quranAudioDownloadFailed(e.code))),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(int surah) async {
    await QuranAudioStore.deleteSurah(surah);
    await _refresh();
    widget.onChanged();
  }

  Future<void> _deleteAll() async {
    await QuranAudioStore.deleteAll();
    await _refresh();
    widget.onChanged();
  }

  String _size(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) {
      return '${mb.toStringAsFixed(1)} ${widget.l10n.quranAudioMegabyte}';
    }
    final kb = (bytes / 1024).round();
    return '$kb ${widget.l10n.quranAudioKilobyte}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final isDownloaded = _downloaded.contains(widget.surahNum);
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.quranAudioTitle,
              style: TextStyle(
                color: _ink,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.quranAudioSurahLine(widget.surahName),
              style: TextStyle(color: _muted, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: widget.isNight
                    ? ThalabPalette.nightSoft.withValues(alpha: 0.35)
                    : const Color(0xFFF7EFE1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.quranAudioReciterLine(
                      Localizations.localeOf(context).languageCode == 'ar'
                          ? kQuranAudioReciterAr
                          : kQuranAudioReciterEn,
                    ),
                    style: TextStyle(
                      color: _ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.quranAudioNote,
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11.5,
                      height: 1.7,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_busy) ...[
              LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                progress == null
                    ? l10n.quranAudioDownloadingUnknown
                    : l10n.quranAudioDownloadingPercent(
                        _uiDigits(context, '${(progress * 100).round()}'),
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ] else if (isDownloaded)
              OutlinedButton.icon(
                onPressed: () => _delete(widget.surahNum),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(l10n.quranAudioDeleteSurah),
              )
            else
              FilledButton.icon(
                onPressed: _download,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(l10n.quranAudioDownloadSurah),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: _togglePlay,
                  icon: Icon(
                    _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 20,
                  ),
                  label: Text(
                    _playing
                        ? widget.l10n.quranAudioPause
                        : widget.l10n.quranAudioPlay,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _duration == null
                        ? _clock(_position)
                        : '${_clock(_position)} / ${_clock(_duration!)}',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.quranAudioCachedTotal(_size(_cachedBytes)),
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                ),
                if (_cachedBytes > 0)
                  TextButton(
                    onPressed: _deleteAll,
                    child: Text(l10n.quranAudioDeleteAll),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
