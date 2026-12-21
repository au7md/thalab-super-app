part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// كارت إعدادات المصحف (الوضع الليلي، إبقاء الشاشة، التنزيل).
/// اتقصّ من quran_reader.dart زي ما هو، بلا أي تغيير.

extension _QuranReaderSettings on _QuranPageReaderScreenState {
  void _openSettings() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isNight
          ? ThalabPalette.nightCard
          : const Color(0xFFFFFDF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: StatefulBuilder(
          builder: (context, setModalState) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.mushafSettingsTitle,
                    style: TextStyle(
                      color: _readerInk,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.mushafPageAppearance,
                    style: TextStyle(
                      color: _readerInk,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      foregroundColor: _readerInk,
                      backgroundColor: _isNight
                          ? ThalabPalette.nightSoft
                          : const Color(0xFFFFF3DC),
                      selectedBackgroundColor: ThalabPalette.orange,
                      selectedForegroundColor: ThalabTheme.onAccent,
                      side: BorderSide(
                        color: _isNight
                            ? const Color(0xFF4A3A2A)
                            : const Color(0xFFE3D5B8),
                      ),
                    ),
                    segments: [
                      ButtonSegment(
                        value: 'light',
                        label: Text(l10n.mushafAppearanceLight),
                        icon: const Icon(Icons.light_mode_rounded),
                      ),
                      ButtonSegment(
                        value: 'dark',
                        label: Text(l10n.mushafAppearanceDark),
                        icon: const Icon(Icons.dark_mode_rounded),
                      ),
                    ],
                    selected: {_readerTheme},
                    onSelectionChanged: (sel) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('quran_reader_theme', sel.first);
                      setState(() => _readerTheme = sel.first);
                      setModalState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: ThalabPalette.orange,
                    title: Text(
                      l10n.mushafKeepAwake,
                      style: TextStyle(color: _readerInk),
                    ),
                    value: _keepAwake,
                    onChanged: (value) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('mushaf_keep_awake', value);
                      setState(() => _keepAwake = value);
                      setModalState(() {});
                      unawaited(ScreenAwake.apply(value));
                    },
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await _toggleBookmark();
                            setModalState(() {});
                          },
                          icon: Icon(
                            _bookmarks.contains('$_currentPage')
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: _accent,
                          ),
                          label: Text(l10n.mushafBookmarkTooltip),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            unawaited(_shareCurrentPageImage());
                          },
                          icon: Icon(Icons.share_rounded, color: _accent),
                          label: Text(l10n.mushafSharePageTooltip),
                        ),
                      ),
                    ],
                  ),
                  if (!_offlineReady) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onDownloadAllRequested();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.mushafDownloadStartedOffline),
                          ),
                        );
                      },
                      icon: Icon(
                        Icons.download_for_offline_rounded,
                        color: _accent,
                      ),
                      label: Text(l10n.mushafDownloadAllPages),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
