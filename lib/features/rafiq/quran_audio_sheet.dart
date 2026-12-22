part of 'quran_screen.dart';

// شيت «التلاوة» بوضعين: «آية بآية» (الافتراضي — تشغيل متتابع من الآية
// اللي المستخدم واقف عليها مع تتبّع الآية الحالية) و«السورة كاملة».
// الصوت مش محزَّم — كله من AlQuran Cloud ويُحفظ في مستندات التطبيق
// (QuranAudioStore)، وكاش الآيات في نفس مجلد السور.

/// وضع التشغيل في شيت التلاوة.
enum _QuranAudioMode { ayah, surah }

extension _QuranReaderAudioSheet on _QuranPageReaderScreenState {
  /// يفتح شيت التلاوة للسورة الحالية. [surahNum] سورة الصفحة المفتوحة،
  /// و[startVerse] الآية اللي الوضع الافتراضي يبدأ منها.
  Future<void> _openQuranAudioSheet(int surahNum, {int startVerse = 1}) async {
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
            startVerse: startVerse,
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
  final int startVerse;
  final String surahName;
  final bool isNight;
  final AppLocalizations l10n;
  final VoidCallback onChanged;

  const _QuranAudioSheetBody({
    required this.surahNum,
    required this.startVerse,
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

  // الوضع الافتراضي: آية بآية — بيشتغل من غير أي تنزيل مسبق.
  _QuranAudioMode _mode = _QuranAudioMode.ayah;
  late final int _ayahCount = quran.getVerseCount(widget.surahNum);
  late int _ayah = widget.startVerse.clamp(
    1,
    quran.getVerseCount(widget.surahNum),
  );

  /// الآية المحمَّلة حاليًا في المشغّل (بالترقيم داخل السورة)، أو null
  /// لو المحمَّل سورة كاملة. بيمنع إعادة تحميل نفس المصدر.
  int? _loadedAyah;
  bool _loadedSurah = false;
  bool _advancing = false;
  File? _protectedFile;

  void _protectFile(File? file) {
    final old = _protectedFile;
    if (old != null && old.path != file?.path) {
      QuranAudioStore.unprotect(old);
    }
    _protectedFile = file;
    if (file != null) {
      QuranAudioStore.protect(file);
      QuranAudioStore.markUsed(file);
    }
  }

  Set<int> _cachedAyahs = const {};
  bool _ayahDownloading = false;
  int _ayahDone = 0;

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
      final completed = state.processingState == ProcessingState.completed;
      setState(() {
        _playing = state.playing && !completed;
        _duration = _player.duration;
      });
      // وضع الآية: ننتقل للآية اللي بعدها لوحدنا لحد آخر السورة.
      if (completed && _mode == _QuranAudioMode.ayah) _advanceAyah();
    });
  }

  @override
  void dispose() {
    // الصوت ما يفضلش شغال بعد قفل الشيت.
    _player.stop();
    _protectFile(null);
    _player.dispose();
    super.dispose();
  }

  /// تشغيل/إيقاف: في وضع الآية نشغّل الآية الحالية، وفي وضع السورة
  /// الملف المنزَّل أولًا وإلا بث من نفس المصدر.
  Future<void> _togglePlay() async {
    try {
      if (_playing) {
        await _player.pause();
        return;
      }
      if (_mode == _QuranAudioMode.ayah) {
        if (_loadedAyah == _ayah) {
          if (_player.processingState == ProcessingState.completed) {
            await _player.seek(Duration.zero);
          }
          await _player.play();
        } else {
          await _playAyah(_ayah);
        }
        return;
      }
      if (!_loadedSurah) {
        final file = await QuranAudioStore.fileForSurah(widget.surahNum);
        if (await file.exists()) {
          _protectFile(file);
          await _player.setFilePath(file.path);
        } else {
          _protectFile(null);
          await _player.setUrl(quranSurahAudioUrl(widget.surahNum));
        }
        _loadedAyah = null;
        _loadedSurah = true;
      } else if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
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

  /// يحمّل آية (من الكاش لو موجودة، وإلا بث) ويشغّلها.
  Future<void> _playAyah(int verse) async {
    final global = quranGlobalAyahNumber(widget.surahNum, verse);
    setState(() {
      _ayah = verse;
      _position = Duration.zero;
      _duration = null;
    });
    final file = await QuranAudioStore.fileForAyah(global);
    if (await file.exists()) {
      _protectFile(file);
      await _player.setFilePath(file.path);
    } else {
      _protectFile(null);
      await _player.setUrl(quranAyahAudioUrl(global));
    }
    _loadedAyah = verse;
    _loadedSurah = false;
    await _player.play();
  }

  /// الآية اللي بعدها تلقائيًا؛ آخر آية بتوقف التشغيل.
  Future<void> _advanceAyah() async {
    if (_advancing) return;
    if (_ayah >= _ayahCount) return;
    _advancing = true;
    try {
      await _playAyah(_ayah + 1);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(widget.l10n.quranAudioPlayFailed)),
        );
    } finally {
      _advancing = false;
    }
  }

  Future<void> _stepAyah(int delta) async {
    final next = (_ayah + delta).clamp(1, _ayahCount);
    if (next == _ayah) return;
    Haptics.selectionClick();
    if (_playing) {
      try {
        await _playAyah(next);
        return;
      } catch (e) {
        if (!mounted) return;
      }
    }
    setState(() {
      _ayah = next;
      _position = Duration.zero;
      _duration = null;
    });
  }

  void _setMode(_QuranAudioMode mode) {
    if (mode == _mode) return;
    Haptics.selectionClick();
    _player.stop();
    _protectFile(null);
    _loadedAyah = null;
    _loadedSurah = false;
    setState(() {
      _mode = mode;
      _position = Duration.zero;
      _duration = null;
      _playing = false;
    });
    _refresh();
  }

  String _clock(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    final mm = _uiDigits(context, m.toString().padLeft(2, '0'));
    final ss = _uiDigits(context, s.toString().padLeft(2, '0'));
    return '$mm:$ss';
  }

  String _num(int n) => _uiDigits(context, '$n');

  Future<void> _refresh() async {
    final downloaded = await QuranAudioStore.downloadedSurahs();
    final bytes = await QuranAudioStore.totalBytes();
    final ayahs = _mode == _QuranAudioMode.ayah
        ? await QuranAudioStore.cachedAyahsOfSurah(widget.surahNum)
        : const <int>{};
    if (!mounted) return;
    setState(() {
      _downloaded = downloaded;
      _cachedBytes = bytes;
      _cachedAyahs = ayahs;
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

  /// تنزيل آيات السورة واحدة واحدة (المحفوظ بيتخطّى).
  Future<void> _downloadAyahs() async {
    if (_ayahDownloading) return;
    setState(() {
      _ayahDownloading = true;
      _ayahDone = 0;
    });
    try {
      for (var v = 1; v <= _ayahCount; v++) {
        final global = quranGlobalAyahNumber(widget.surahNum, v);
        if (!_cachedAyahs.contains(global)) {
          await QuranAudioStore.downloadAyah(global);
        }
        if (!mounted) return;
        setState(() => _ayahDone = v);
      }
      await _refresh();
      widget.onChanged();
    } on QuranAudioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(widget.l10n.quranAudioDownloadFailed(e.code))),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(widget.l10n.quranAudioDownloadFailed('download')),
          ),
        );
    } finally {
      if (mounted) setState(() => _ayahDownloading = false);
    }
  }

  Future<void> _delete(int surah) async {
    await QuranAudioStore.deleteSurah(surah);
    await _refresh();
    widget.onChanged();
  }

  Future<void> _deleteAyahs() async {
    await QuranAudioStore.deleteAyahsOfSurah(widget.surahNum);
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

  /// زرّ وضع في المبدّل العلوي.
  Widget _modeTab(_QuranAudioMode mode, String label) {
    final active = _mode == mode;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          onTap: () => _setMode(mode),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active
                  ? (widget.isNight
                        ? ThalabPalette.nightSoft
                        : const Color(0xFFEADFC9))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active
                    ? _ink.withValues(alpha: 0.28)
                    : _muted.withValues(alpha: 0.22),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: active ? _ink : _muted,
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// بطاقة الآية الحالية في وضع التتبّع: مرجع، نص، وشريط تقدّم.
  Widget _ayahCard(AppLocalizations l10n) {
    final verseText = quran.getVerse(
      widget.surahNum,
      _ayah,
      verseEndSymbol: false,
    );
    final progress = (_duration != null && _duration!.inMilliseconds > 0)
        ? (_position.inMilliseconds / _duration!.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: widget.isNight
            ? ThalabPalette.nightSoft.withValues(alpha: 0.35)
            : const Color(0xFFF7EFE1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _ink.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TextButton(
                onPressed: _ayah > 1 ? () => _stepAyah(-1) : null,
                child: Text(
                  l10n.quranAudioAyahPrev,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Expanded(
                child: Text(
                  l10n.quranAudioAyahLine(_num(_ayah), _num(_ayahCount)),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton(
                onPressed: _ayah < _ayahCount ? () => _stepAyah(1) : null,
                child: Text(
                  l10n.quranAudioAyahNext,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            verseText,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _ink, fontSize: 15, height: 1.9),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: progress, minHeight: 4),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final isDownloaded = _downloaded.contains(widget.surahNum);
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
    final ayahMode = _mode == _QuranAudioMode.ayah;
    final cachedAyahCount = ayahMode ? _cachedAyahs.length : 0;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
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
                  ayahMode
                      ? l10n.quranAudioSurahLineAyah(widget.surahName)
                      : l10n.quranAudioSurahLine(widget.surahName),
                  style: TextStyle(color: _muted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _modeTab(_QuranAudioMode.ayah, l10n.quranAudioModeAyah),
                    const SizedBox(width: 8),
                    _modeTab(_QuranAudioMode.surah, l10n.quranAudioModeSurah),
                  ],
                ),
                const SizedBox(height: 14),
                if (ayahMode) ...[
                  _ayahCard(l10n),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _togglePlay,
                        icon: Icon(
                          _playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 20,
                        ),
                        label: Text(
                          _playing ? l10n.quranAudioPause : l10n.quranAudioPlay,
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
                  const SizedBox(height: 12),
                  if (_ayahDownloading) ...[
                    LinearProgressIndicator(
                      value: _ayahCount > 0
                          ? (_ayahDone / _ayahCount).clamp(0.0, 1.0)
                          : null,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.quranAudioAyahDownloading(
                        _num(_ayahDone),
                        _num(_ayahCount),
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ] else ...[
                    Text(
                      l10n.quranAudioAyahCached(
                        _num(cachedAyahCount),
                        _num(_ayahCount),
                      ),
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    if (cachedAyahCount >= _ayahCount)
                      OutlinedButton.icon(
                        onPressed: _deleteAyahs,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                        ),
                        label: Text(l10n.quranAudioAyahDelete),
                      )
                    else
                      FilledButton.icon(
                        onPressed: _downloadAyahs,
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(l10n.quranAudioAyahDownload),
                      ),
                  ],
                ] else ...[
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
                          _playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 20,
                        ),
                        label: Text(
                          _playing ? l10n.quranAudioPause : l10n.quranAudioPlay,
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
                ],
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
                const SizedBox(height: 12),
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
        ),
      ),
    );
  }
}
