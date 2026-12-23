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
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.mushafHighlightColor,
                style: TextStyle(color: _readerInk),
              ),
            ),
            for (var i = 0; i < 3; i++)
              Semantics(
                button: true,
                selected: _highlightColorIndex == i,
                label: l10n.mushafHighlightColor,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setInt('mushaf_highlight_color', i);
                    if (!mounted) return;
                    setState(() => _highlightColorIndex = i);
                    refresh();
                  },
                  child: Container(
                    width: 38,
                    height: 38,
                    margin: const EdgeInsetsDirectional.only(start: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const [
                        Color(0xFFE58A3C),
                        Color(0xFF7DBB9B),
                        Color(0xFFD7A3B5),
                      ][i],
                      border: Border.all(
                        color: _highlightColorIndex == i
                            ? _readerInk
                            : Colors.white,
                        width: _highlightColorIndex == i ? 3 : 2,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// حفظ الصفحة الحالية كعلامة في نفس مخزن الصفحات المحفوظة
  /// الذي تعرضه «علاماتي»، أو إزالتها إن كانت محفوظة.
  Future<void> _toggleCurrentPageBookmark() async {
    final l10n = AppLocalizations.of(context);
    final prefs = await SharedPreferences.getInstance();
    final raw = <String>[
      ...(prefs.getStringList('quran_bookmarks') ?? const []),
    ];
    final saved = raw.contains('$_currentPage');
    if (saved) {
      raw.remove('$_currentPage');
    } else {
      raw.add('$_currentPage');
    }
    await prefs.setStringList('quran_bookmarks', raw);
    if (!mounted) return;
    setState(() {
      _savedPageBookmarks = {for (final entry in raw) ?int.tryParse(entry)};
    });
    thalabToast(
      context,
      saved ? l10n.mushafPageBookmarkRemoved : l10n.mushafPageBookmarkSaved,
    );
  }

  /// مشاركة الصفحة الحالية صورة كما هي: المحلية إن وُجدت،
  /// وإلا تُجلب مرة واحدة لملف مؤقت ثم تُشارك، بلا نص بديل.
  Future<void> _shareCurrentPageImage() async {
    final l10n = AppLocalizations.of(context);
    try {
      File? file;
      if (_localPages.contains(_currentPage) && _docsPath.isNotEmpty) {
        final local = File(
          '$_docsPath/$kMushafPagesDirName/page_$_currentPage.webp',
        );
        if (await local.exists()) file = local;
      }
      if (file == null) {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 10);
        try {
          final request = await client
              .getUrl(Uri.parse(_mushafPageUrl(_currentPage)))
              .timeout(const Duration(seconds: 15));
          final response = await request.close().timeout(
            const Duration(seconds: 20),
          );
          if (response.statusCode != 200) {
            await response.drain<void>();
            throw const FileSystemException('mushaf page share download');
          }
          final bytes = <int>[];
          await for (final chunk in response) {
            bytes.addAll(chunk);
            if (bytes.length > kMushafPageMaxBytes) {
              throw const FileSystemException('mushaf page share too large');
            }
          }
          if (!isMushafWebpHeader(bytes)) {
            throw const FileSystemException('mushaf page share not webp');
          }
          final temp = await getTemporaryDirectory();
          file = File('${temp.path}/thalab_mushaf_page_$_currentPage.webp');
          await file.writeAsBytes(bytes, flush: true);
        } finally {
          client.close(force: true);
        }
      }
      await Share.shareXFiles([XFile(file.path, mimeType: 'image/webp')]);
    } catch (e) {
      debugPrint('mushaf page share: $e');
      if (mounted) thalabToast(context, l10n.mushafSharePageFailed);
    }
  }

  /// تفسير الصفحة آية آية في بطاقة هادئة واحدة، بمصدره فقط
  /// وأيقونة نسخ صغيرة لكل آية، بلا أزرار مشاركة أو حقوق.
  Future<void> _openPageTafsirSheet() async {
    final l10n = AppLocalizations.of(context);
    final verses = <(int, int)>[
      for (final segment in quran.getPageData(_currentPage))
        for (
          var verse = segment['start'] as int;
          verse <= (segment['end'] as int);
          verse++
        )
          (segment['surah'] as int, verse),
    ];
    final texts = await Future.wait([
      for (final verse in verses) loadTafsirText(_docsPath, verse.$1, verse.$2),
    ]);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _isNight
          ? ThalabPalette.nightCard
          : const Color(0xFFFFFDF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.86,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.mushafTafsirPage,
                  style: TextStyle(
                    color: _readerInk,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _uiDigits(context, '$_currentPage'),
                  style: TextStyle(color: _readerMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: verses.length,
                    separatorBuilder: (_, _) => Divider(
                      color: _readerMuted.withValues(alpha: 0.22),
                      height: 24,
                    ),
                    itemBuilder: (_, index) {
                      final verse = verses[index];
                      final text = texts[index] ?? l10n.mushafTafsirLoadFailed;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _uiDigits(
                                    context,
                                    l10n.mushafVerseRef(
                                      quran.getSurahNameArabic(verse.$1),
                                      verse.$2,
                                    ),
                                  ),
                                  style: TextStyle(
                                    color: _readerInk,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.verseToolbarCopy,
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: text),
                                  );
                                  if (sheetContext.mounted) {
                                    thalabToast(
                                      sheetContext,
                                      l10n.verseCopiedToast,
                                    );
                                  }
                                },
                                icon: Icon(
                                  Icons.copy_rounded,
                                  size: 18,
                                  color: _readerMuted,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            text,
                            style: TextStyle(
                              color: _readerInk,
                              fontSize: 14.5,
                              height: 1.95,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.mushafTafsirRights,
                  style: TextStyle(
                    color: _readerMuted,
                    fontSize: 11,
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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

    return SizedBox(
      height: 104,
      child: Row(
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
      ),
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
