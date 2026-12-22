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
            final ref = l10n.mushafVerseRef(
              quran.getSurahNameArabic(surahNum),
              verseNum,
            );
            final plain = '﴿$verseText﴾\n— $ref';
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
                          child: _verseActionTile(
                            icon: Icons.copy_rounded,
                            label: l10n.verseToolbarCopy,
                            onTap: () async {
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
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _verseActionTile(
                            icon: Icons.share_rounded,
                            label: l10n.mushafActionShare,
                            primary: true,
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _openShareEditor(surahNum, verseNum, verseText);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _verseActionTile(
                            icon: bookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            label: l10n.verseToolbarBookmark,
                            active: bookmarked,
                            onTap: () async {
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
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _verseActionTile(
                            icon: Icons.menu_book_rounded,
                            label: l10n.mushafTafsir,
                            onTap: () => _openTafsirSheet(surahNum, verseNum),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _verseActionTile(
                            icon: Icons.graphic_eq_rounded,
                            label: l10n.quranAudioOpen,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              _openQuranAudioSheet(
                                surahNum,
                                startVerse: verseNum,
                              );
                            },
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

  /// زر فعل واحد في شيت الآية: أيقونة فوق النص في مربع هادئ،
  /// وهدف لمس كامل. الأساسي (مشاركة) بلون الثعلب.
  Widget _verseActionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool primary = false,
    bool active = false,
  }) {
    final bg = primary
        ? ThalabPalette.orange
        : (_isNight ? ThalabPalette.nightSoft : const Color(0xFFFFF3E2));
    final fg = primary
        ? ThalabTheme.onAccent
        : (active ? ThalabPalette.orange : _readerInk);
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Haptics.selectionClick();
            onTap();
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: ThalabTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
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

  /// شيت التفسير: نص الآية من «التفسير الميسر» المحزَّم، بنسبة صريحة
  /// للمجمع ومع سطر الحقوق ورابط بيانه، وأزرار نسخ ومشاركة كارت.
  Future<void> _openTafsirSheet(int surahNum, int verseNum) async {
    final l10n = AppLocalizations.of(context);
    final text = await loadTafsirText(_docsPath, surahNum, verseNum);
    if (!mounted) return;
    if (text == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.mushafTafsirLoadFailed)));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isNight
          ? ThalabPalette.nightCard
          : const Color(0xFFFFFDF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.mushafTafsirTitle,
                style: TextStyle(
                  color: _readerInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.mushafVerseRef(
                  quran.getSurahNameArabic(surahNum),
                  verseNum,
                ),
                style: TextStyle(color: _readerMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.46,
                ),
                child: SingleChildScrollView(
                  child: Text(
                    text,
                    style: TextStyle(
                      color: _readerInk,
                      fontSize: 14.5,
                      height: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.mushafTafsirRights,
                style: TextStyle(
                  color: _readerMuted.withValues(alpha: 0.9),
                  fontSize: 11,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 2),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _openTafsirRightsLink(sheetContext),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    minimumSize: const Size(0, 48),
                    foregroundColor: _readerMuted,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 14),
                  label: Text(
                    l10n.mushafTafsirRightsLink,
                    style: const TextStyle(
                      fontSize: 11,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _openTafsirShareEditor(surahNum, verseNum, text);
                      },
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: Text(l10n.mushafTafsirShare),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: text));
                        if (!sheetContext.mounted) return;
                        ScaffoldMessenger.of(sheetContext)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(content: Text(l10n.verseCopiedToast)),
                          );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(l10n.mushafTafsirCopy),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// رابط بيان الحقوق: يُفتح في المتصفح بعد تأكيد المستخدم نفسه؛
  /// لو تعذّر يُنسخ الرابط للحافظة ويُبلَّغ المستخدم بصراحة.
  Future<void> _openTafsirRightsLink(BuildContext sheetContext) async {
    final l10n = AppLocalizations.of(context);
    var opened = false;
    try {
      const channel = MethodChannel('com.au7md.thalab_app/audio_studio');
      opened =
          await channel.invokeMethod('openUserConfirmedUrl', {
            'url': kQuranComplexRightsUrl,
          }) ==
          true;
    } catch (e) {
      ErrorLog.instance.record(
        'quran: tafsir rights link failed',
        StackTrace.current,
        kind: 'quran',
        where: 'quran:tafsir-rights-link',
        errorType: '${e.runtimeType}',
      );
      opened = false;
    }
    if (opened) return;
    await Clipboard.setData(const ClipboardData(text: kQuranComplexRightsUrl));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.mushafTafsirRightsCopied)));
  }
}
