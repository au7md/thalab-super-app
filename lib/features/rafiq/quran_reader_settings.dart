part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// إعدادات المصحف ظاهرة داخل «المزيد» (الوضع الليلي، إبقاء
/// الشاشة، التنزيل) وتنزيل نطاق جزء أو سورة.

extension _QuranReaderSettings on _QuranPageReaderScreenState {
  /// محتوى إعدادات المصحف ظاهرًا داخل «المزيد» نفسه: مظهر
  /// الصفحة وإبقاء الشاشة وعلامة الصفحة ومشاركتها وتنزيلها،
  /// مرتبًا ومتكاملًا بلا صفحة إعدادات منفصلة.
  Widget _readerMoreSettings(BuildContext sheetContext, VoidCallback refresh) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.mushafPageAppearance,
          style: TextStyle(color: _readerInk, fontWeight: FontWeight.w900),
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
            if (!mounted) return;
            setState(() => _readerTheme = sel.first);
            refresh();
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
            if (!mounted) return;
            setState(() => _keepAwake = value);
            refresh();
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
                  if (mounted) refresh();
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
                  Navigator.pop(sheetContext);
                  unawaited(_shareCurrentPageImage());
                },
                icon: Icon(Icons.share_rounded, color: _accent),
                label: Text(l10n.mushafSharePageTooltip),
              ),
            ),
          ],
        ),
        // تنزيل الكل ظاهر دائمًا: عند الاكتمال هو مسار التحقق
        // والإصلاح، فلا يُحبس المستخدم بلا إصلاح لو فسد ملف.
        if (!_offlineReady) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(sheetContext);
              _openDownloadRangeSheet();
            },
            icon: Icon(Icons.download_rounded, color: _accent),
            label: Text(l10n.mushafDownloadByPart),
          ),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(sheetContext);
            widget.onDownloadAllRequested();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.mushafDownloadStartedOffline)),
            );
          },
          icon: Icon(Icons.download_for_offline_rounded, color: _accent),
          label: Text(l10n.mushafDownloadAllPages),
        ),
      ],
    );
  }

  /// نطاق صفحات جزء (١–٣٠): أول وآخر صفحة أول آية فيها من الجزء.
  (int, int)? _pageRangeForJuz(int juz) {
    int? from;
    int? to;
    for (var p = 1; p <= 604; p++) {
      final first = quran.getPageData(p).first;
      final pageJuz = quran.getJuzNumber(
        first['surah'] as int,
        first['start'] as int,
      );
      if (pageJuz == juz) {
        from ??= p;
        to = p;
      }
    }
    return from == null ? null : (from, to!);
  }

  /// نطاق صفحات سورة: أول وآخر صفحة فيها آية منها.
  (int, int)? _pageRangeForSurah(int surahNum) {
    int? from;
    int? to;
    for (var p = 1; p <= 604; p++) {
      final has = quran
          .getPageData(p)
          .any((seg) => (seg['surah'] as int) == surahNum);
      if (has) {
        from ??= p;
        to = p;
      }
    }
    return from == null ? null : (from, to!);
  }

  /// تنزيل جزء أو سورة بدل «كل الصفحات»: نفس دالة التنزيل بالنطاق.
  void _openDownloadRangeSheet() {
    final l10n = AppLocalizations.of(context);
    var bySurah = false;
    showModalBottomSheet<void>(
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
          final items = bySurah
              ? [for (var s = 1; s <= 114; s++) s]
              : [for (var j = 1; j <= 30; j++) j];
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.72,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Text(
                    l10n.mushafDownloadByPart,
                    style: TextStyle(
                      color: _readerInk,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final surahTab in [false, true]) ...[
                        OutlinedButton(
                          onPressed: () =>
                              setSheetState(() => bySurah = surahTab),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: bySurah == surahTab
                                ? ThalabPalette.orange
                                : Colors.transparent,
                            foregroundColor: bySurah == surahTab
                                ? ThalabTheme.onAccent
                                : _readerInk,
                            side: BorderSide(
                              color: ThalabPalette.orange.withValues(
                                alpha: 0.5,
                              ),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          child: Text(
                            surahTab ? l10n.mushafSurahTab : l10n.mushafJuzTab,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final n = items[index];
                        final range = bySurah
                            ? _pageRangeForSurah(n)
                            : _pageRangeForJuz(n);
                        if (range == null) return const SizedBox.shrink();
                        final title = bySurah
                            ? quran.getSurahNameArabic(n)
                            : l10n.mushafJuzOrdinal('$n');
                        return ListTile(
                          title: Text(
                            title,
                            style: TextStyle(
                              color: _readerInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            _uiDigits(
                              context,
                              l10n.mushafPagesRange(range.$1, range.$2),
                            ),
                            style: TextStyle(color: _readerMuted),
                          ),
                          trailing: Icon(
                            Icons.download_rounded,
                            color: _accent,
                          ),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            widget.onDownloadRangeRequested?.call(
                              range.$1,
                              range.$2,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  l10n.mushafDownloadStartedOffline,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
