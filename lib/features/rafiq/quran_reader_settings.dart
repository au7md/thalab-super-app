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
      ],
    );
  }

  /// بطاقة تنزيل مميزة بثلاثة اختيارات واضحة: المصحف كاملًا
  /// أو جزء أو سورة، كل اختيار بأيقونته ونطاقه، بلا تكرار
  /// أزرار تنزيل في الإعدادات.
  Widget _downloadChoicesCard(BuildContext sheetContext) {
    final l10n = AppLocalizations.of(context);
    final pageData = quran.getPageData(_currentPage);
    final firstSurah = pageData.first['surah'] as int;
    final firstVerse = pageData.first['start'] as int;
    final juz = quran.getJuzNumber(firstSurah, firstVerse);
    Widget choice({
      required Key key,
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      bool primary = false,
    }) {
      return Expanded(
        child: Material(
          color: primary
              ? ThalabPalette.orange
              : (_isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8)),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              Navigator.pop(sheetContext);
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              child: Column(
                children: [
                  Icon(
                    icon,
                    size: 26,
                    color: primary ? ThalabTheme.onAccent : _accent,
                  ),
                  const SizedBox(height: 7),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: primary ? ThalabTheme.onAccent : _readerInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: primary
                            ? ThalabTheme.onAccent.withValues(alpha: 0.85)
                            : _readerMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        choice(
          key: const Key('mushaf_download_full'),
          icon: Icons.auto_stories_rounded,
          title: l10n.mushafDownloadAllPages.split('(').first.trim(),
          subtitle: _uiDigits(context, '604'),
          primary: true,
          onTap: () {
            widget.onDownloadAllRequested();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(l10n.mushafDownloadStartedOffline)),
            );
          },
        ),
        const SizedBox(width: 8),
        choice(
          key: const Key('mushaf_download_juz'),
          icon: Icons.menu_book_rounded,
          title: l10n.mushafJuzTab,
          subtitle: _uiDigits(context, l10n.mushafJuzTitle(juz)),
          onTap: () => _openDownloadRangeSheet(bySurah: false),
        ),
        const SizedBox(width: 8),
        choice(
          key: const Key('mushaf_download_surah'),
          icon: Icons.bookmark_rounded,
          title: l10n.mushafSurahTab,
          subtitle: quran.getSurahNameArabic(firstSurah),
          onTap: () => _openDownloadRangeSheet(bySurah: true),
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
  void _openDownloadRangeSheet({bool bySurah = false}) {
    final l10n = AppLocalizations.of(context);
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
