part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// بطاقة الآية: مقبض سحب ونص الآية ونسخ/مشاركة/علامة.
/// اتقصّت من quran_reader.dart زي ما هي، بلا أي تغيير.

extension _QuranReaderVerseSheet on _QuranPageReaderScreenState {
  /// بطاقة الآية مضغوطة على قد المحتوى: مقبض سحب، سطر مرجع
  /// واحد، نص الآية في المنتصف، وصف أزرار واحد (نسخ / تحرير
  /// للمشاركة / علامة). بلا طول مهدور؛ الآية الطويلة تُمرَّر
  /// داخل حدّ أقصى بدل ما تمدّ الورقة على الشاشة كلها.
  void _openVerseSheet(int surahNum, int verseNum) {
    final l10n = AppLocalizations.of(context);
    final verseText = quran.getVerse(surahNum, verseNum, verseEndSymbol: false);
    Haptics.selectionClick();
    setState(() => _selectedVerse = (surahNum, verseNum, verseText));
    _savePageVisit(_currentPage, surah: surahNum, verse: verseNum);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            final bookmarked =
                _verseMarks['$surahNum:$verseNum']?.bookmarked ?? false;
            final plain =
                '﴿$verseText﴾\n— ${l10n.mushafVerseRef(quran.getSurahNameArabic(surahNum), verseNum)}';
            // زر بسطر واحد لا ينكسر أبدًا («تحرير للمشاركة» كاملة).
            Widget actionLabel(String text) => FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(text, maxLines: 1, softWrap: false),
            );
            return SafeArea(
              child: Container(
                margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                decoration: BoxDecoration(
                  color: _isNight
                      ? ThalabPalette.nightCard
                      : const Color(0xFFFFFDF8),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: _isNight
                        ? ThalabPalette.nightSoft
                        : const Color(0xFFECDFC6),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _readerMuted.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 48),
                          child: Text(
                            _uiDigits(
                              context,
                              l10n.mushafVerseRef(
                                quran.getSurahNameArabic(surahNum),
                                verseNum,
                              ),
                            ),
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _readerInk,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          end: 0,
                          // أيقونة صغيرة هادئة كما في التصميم المضغوط،
                          // لكن هدف اللمس كامل ٤٨ وبتسمية إغلاق لقارئ
                          // الشاشة (tooltip) — لا compact يُصغّره.
                          child: IconButton(
                            tooltip: l10n.commonClose,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: ThalabTouch.min,
                              minHeight: ThalabTouch.min,
                            ),
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close_rounded, size: 19),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: _isNight
                              ? const [Color(0xFF2A2118), Color(0xFF211A12)]
                              : const [Color(0xFFFFF8E7), Color(0xFFFDF1D7)],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _isNight
                              ? ThalabPalette.nightSoft
                              : const Color(0xFFECD9AC),
                        ),
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * 0.42,
                        ),
                        child: SingleChildScrollView(
                          child: Text(
                            verseText,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.amiriQuran(
                              color: _readerInk,
                              fontSize: 24,
                              height: 1.9,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 10,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: plain),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.verseCopiedToast),
                                  ),
                                );
                            },
                            icon: const Icon(Icons.copy_rounded, size: 17),
                            label: actionLabel(l10n.verseToolbarCopy),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 14,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: ThalabPalette.orange,
                              foregroundColor: ThalabTheme.onAccent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _openShareEditor(surahNum, verseNum, verseText);
                            },
                            icon: const Icon(Icons.share_rounded, size: 17),
                            label: actionLabel(l10n.verseToolbarShare),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 10,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            onPressed: () async {
                              final saved = await _toggleVerseBookmark(
                                surahNum,
                                verseNum,
                              );
                              setSheetState(() {});
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      saved
                                          ? l10n.verseBookmarkSaved
                                          : l10n.verseBookmarkRemoved,
                                    ),
                                  ),
                                );
                            },
                            icon: Icon(
                              bookmarked
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              size: 17,
                              color: bookmarked ? ThalabPalette.orange : null,
                            ),
                            label: actionLabel(l10n.verseToolbarBookmark),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
