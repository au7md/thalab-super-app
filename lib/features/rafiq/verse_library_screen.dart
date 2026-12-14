// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../widgets/v6_entrance.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran/quran.dart' as quran;

import '../../core/design_tokens.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'verse_library.dart';

/// مكتبة «آياتي»: كل آية حفظها المستخدم أو ظلّلها أو كتب عليها ملاحظة،
/// في مكان واحد قابل للفلترة، والضغط يفتح صفحتها في المصحف.
class VerseLibraryScreen extends StatefulWidget {
  final ValueChanged<int> onOpenPage;

  const VerseLibraryScreen({super.key, required this.onOpenPage});

  @override
  State<VerseLibraryScreen> createState() => _VerseLibraryScreenState();
}

class _VerseLibraryScreenState extends State<VerseLibraryScreen> {
  List<VerseMark> _marks = [];
  bool _loading = true;
  int _filter = 0; // 0 الكل، 1 محفوظة، 2 مظللة، 3 ملاحظات

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final marks = await VerseLibraryStore.load();
    if (!mounted) return;
    final list = marks.values.toList()
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    setState(() {
      _marks = list;
      _loading = false;
    });
  }

  List<VerseMark> get _visible => _marks.where((m) {
        return switch (_filter) {
          1 => m.bookmarked,
          2 => m.highlighted,
          3 => m.note.isNotEmpty,
          _ => true,
        };
      }).toList();

  Future<void> _delete(VerseMark mark) async {
    Haptics.mediumImpact();
    await VerseLibraryStore.update(
      mark.surah,
      mark.verse,
      (m) => m.copyWith(bookmarked: false, highlighted: false, note: ''),
    );
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).myVersesRemoved),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;
    final cardBg =
        isDark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;
    final border = isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    final visible = _visible;

    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(
        title: Text(l10n.myVersesTitle,
            style: const TextStyle(fontWeight: FontWeight.w900)),
        centerTitle: true,
      ),
      body: V6Entrance(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(ThalabSpacing.xxxl,
                          ThalabSpacing.xl, ThalabSpacing.xxxl, 0),
                      child: Row(
                        children: [
                          for (final (i, label) in [
                            (0, l10n.commonAll),
                            (1, l10n.myVersesFilterSaved),
                            (2, l10n.myVersesFilterHighlighted),
                            (3, l10n.myVersesFilterNotes),
                          ])
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                  end: ThalabSpacing.md),
                              child: ChoiceChip(
                                label: Text(label),
                                selected: _filter == i,
                                selectedColor:
                                    RafiqV6.purple.withValues(alpha: 0.18),
                                side: BorderSide(
                                  color: _filter == i ? RafiqV6.purple : border,
                                ),
                                labelStyle: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color:
                                      _filter == i ? RafiqV6.purple : textColor,
                                ),
                                onSelected: (_) => setState(() => _filter = i),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: visible.isEmpty
                          ? FoxEmptyState(
                              mood: FoxMood.sleepy,
                              title: l10n.myVersesEmptyTitle,
                              subtitle: l10n.myVersesEmptySubtitle,
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(ThalabSpacing.xxxl),
                              itemCount: visible.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: ThalabSpacing.xl),
                              itemBuilder: (context, i) {
                                final mark = visible[i];
                                final verseText = quran.getVerse(
                                    mark.surah, mark.verse,
                                    verseEndSymbol: false);
                                return FadeSlideIn(
                                  delay: Duration(
                                      milliseconds: 60 * (i.clamp(0, 8))),
                                  child: PressableScale(
                                    semanticLabel: l10n.myVersesSemantic(
                                      quran.getSurahNameArabic(mark.surah),
                                      mark.verse,
                                    ),
                                    onTap: () {
                                      Navigator.pop(context);
                                      widget.onOpenPage(quran.getPageNumber(
                                          mark.surah, mark.verse));
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(
                                          ThalabSpacing.xxxl),
                                      decoration: BoxDecoration(
                                        color: cardBg,
                                        borderRadius: ThalabRadius.cardAll,
                                        border: Border.all(color: border),
                                        boxShadow: ThalabElevation.card(
                                            RafiqV6.purple),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  l10n.mushafVerseRef(
                                                    quran.getSurahNameArabic(
                                                        mark.surah),
                                                    mark.verse,
                                                  ),
                                                  style: TextStyle(
                                                    fontWeight: ThalabType.bold,
                                                    color: RafiqV6.purple,
                                                  ),
                                                ),
                                              ),
                                              if (mark.bookmarked)
                                                Icon(Icons.bookmark_rounded,
                                                    size: 18,
                                                    color: RafiqV6.purple),
                                              if (mark.highlighted)
                                                Icon(Icons.highlight_rounded,
                                                    size: 18,
                                                    color: RafiqV6.purple),
                                              IconButton(
                                                tooltip:
                                                    l10n.myVersesRemoveTooltip,
                                                icon: Icon(
                                                    Icons
                                                        .delete_outline_rounded,
                                                    size: 19,
                                                    color:
                                                        thalabMuted(context)),
                                                onPressed: () => _delete(mark),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            '﴿$verseText﴾',
                                            style: GoogleFonts.amiriQuran(
                                              fontSize: 19,
                                              height: 1.9,
                                              color: textColor,
                                              backgroundColor: mark.highlighted
                                                  ? RafiqV6.purple
                                                      .withValues(alpha: 0.18)
                                                  : null,
                                            ),
                                          ),
                                          if (mark.note.isNotEmpty) ...[
                                            const SizedBox(
                                                height: ThalabSpacing.md),
                                            Container(
                                              padding: const EdgeInsets.all(
                                                  ThalabSpacing.xl),
                                              decoration: BoxDecoration(
                                                color: RafiqV6.purple
                                                    .withValues(alpha: 0.08),
                                                borderRadius:
                                                    ThalabRadius.mdAll,
                                              ),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Icon(Icons.edit_note_rounded,
                                                      size: 17,
                                                      color: RafiqV6.purple),
                                                  const SizedBox(
                                                      width: ThalabSpacing.md),
                                                  Expanded(
                                                    child: Text(
                                                      mark.note,
                                                      style: TextStyle(
                                                        fontSize:
                                                            ThalabType.body,
                                                        height: 1.6,
                                                        color: textColor,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                )),
    );
  }
}
