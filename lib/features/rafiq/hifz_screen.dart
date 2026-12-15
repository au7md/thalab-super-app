// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import 'package:quran/quran.dart' as quran;

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../music/voice_recorder_screen.dart';
import 'hifz.dart';

/// شاشة «حفظي»: خطة مقاطع، مستحق اليوم أولًا، وجلسة تسميع ذاتي
/// بإخفاء تدريجي للكلمات. النص من مصحف التطبيق وقت العرض فقط.
class HifzScreen extends StatefulWidget {
  const HifzScreen({super.key});

  @override
  State<HifzScreen> createState() => _HifzScreenState();
}

class _HifzScreenState extends State<HifzScreen> {
  List<HifzItem> _items = [];
  bool _loading = true;

  int get _today => hifzDayNumber(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await HifzStore.load();
    if (!mounted) return;
    items.sort((a, b) {
      final byDue = a.dueDay.compareTo(b.dueDay);
      if (byDue != 0) return byDue;
      final bySurah = a.surah.compareTo(b.surah);
      return bySurah != 0 ? bySurah : a.fromVerse.compareTo(b.fromVerse);
    });
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _addSheet() async {
    final l10n = AppLocalizations.of(context);
    var surah = 1;
    final fromCtl = TextEditingController(text: '1');
    final toCtl = TextEditingController(text: '5');
    String? error;
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            20,
            22,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.hifzAdd,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                initialValue: surah,
                decoration: InputDecoration(labelText: l10n.hifzSurah),
                items: [
                  for (var s = 1; s <= 114; s++)
                    DropdownMenuItem(
                      value: s,
                      child: Text('$s. ${quran.getSurahNameArabic(s)}'),
                    ),
                ],
                onChanged: (v) => setSheet(() {
                  surah = v ?? 1;
                  error = null;
                }),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: fromCtl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.hifzFromVerse,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: toCtl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.hifzToVerse),
                    ),
                  ),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RafiqV6.purple,
                    foregroundColor: ThalabTheme.onAccent,
                    minimumSize: const Size(0, 50),
                  ),
                  onPressed: () async {
                    final count = quran.getVerseCount(surah);
                    final from = int.tryParse(fromCtl.text.trim());
                    final to = int.tryParse(toCtl.text.trim());
                    if (from == null ||
                        to == null ||
                        from < 1 ||
                        to < from ||
                        to > count) {
                      setSheet(() => error = l10n.hifzRangeError(count));
                      return;
                    }
                    final ok = await HifzStore.add(surah, from, to);
                    if (!sheetContext.mounted) return;
                    if (!ok) {
                      setSheet(() => error = l10n.hifzAlreadyAdded);
                      return;
                    }
                    Navigator.pop(sheetContext, true);
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.hifzAdd),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    fromCtl.dispose();
    toCtl.dispose();
    if (added == true && mounted) {
      Haptics.selectionClick();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).hifzAdded)),
      );
    }
  }

  Future<void> _delete(HifzItem item) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l10n.hifzDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              MaterialLocalizations.of(dialogContext).cancelButtonLabel,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.hifzDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await HifzStore.remove(item.id);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).hifzDeleted)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final due = HifzStore.dueCount(_items, _today);
    final mastered = _items.where((e) => e.isMastered).length;
    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(title: Text(l10n.hifzTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addSheet,
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.hifzAdd),
      ),
      body: V6Entrance(
          child: _loading
              ? const ThalabLoading()
              : _items.isEmpty
                  ? FoxEmptyState(
                      mood: FoxMood.studying,
                      title: l10n.hifzEmptyTitle,
                      subtitle: l10n.hifzEmptySubtitle,
                      action: ElevatedButton.icon(
                        onPressed: _addSheet,
                        icon: const Icon(Icons.add_rounded),
                        label: Text(l10n.hifzAdd),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
                      children: [
                        Text(
                          l10n.hifzSubtitle,
                          style: TextStyle(color: thalabMuted(context)),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(
                              avatar: const Icon(Icons.today_rounded, size: 18),
                              label: Text(l10n.hifzDueToday(due)),
                            ),
                            Chip(
                              avatar:
                                  const Icon(Icons.menu_book_rounded, size: 18),
                              label:
                                  Text(l10n.hifzTotalPassages(_items.length)),
                            ),
                            Chip(
                              avatar:
                                  const Icon(Icons.verified_rounded, size: 18),
                              label: Text(l10n.hifzMastered(mastered)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        for (final item in _items)
                          Card(
                            child: ListTile(
                              minTileHeight: 64,
                              leading: Icon(
                                item.isDueOn(_today)
                                    ? Icons.record_voice_over_rounded
                                    : Icons.schedule_rounded,
                                color: RafiqV6.purple,
                              ),
                              title: Text(
                                l10n.hifzPassageLabel(
                                  quran.getSurahNameArabic(item.surah),
                                  item.fromVerse,
                                  item.toVerse,
                                ),
                              ),
                              subtitle: Text(
                                '${item.isDueOn(_today) ? l10n.hifzDueNow : l10n.hifzDueInDays(item.dueDay - _today)}'
                                ' • ${l10n.hifzBoxLabel(item.box)}',
                              ),
                              trailing: IconButton(
                                tooltip: l10n.hifzDelete,
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: () => _delete(item),
                              ),
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        HifzSessionScreen(item: item),
                                  ),
                                );
                                await _load();
                              },
                            ),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.hifzHonestyNote,
                          style: TextStyle(
                              fontSize: 12, color: thalabMuted(context)),
                        ),
                      ],
                    )),
    );
  }
}

/// جلسة تسميع مقطع واحد: إخفاء تدريجي، إظهار للمراجعة، ثم تقييم
/// ذاتي يحرّك صندوق التكرار المتباعد.
class HifzSessionScreen extends StatefulWidget {
  final HifzItem item;
  const HifzSessionScreen({super.key, required this.item});

  @override
  State<HifzSessionScreen> createState() => _HifzSessionScreenState();
}

class _HifzSessionScreenState extends State<HifzSessionScreen> {
  int _maskLevel = 1;
  bool _revealed = false;

  Future<void> _grade(HifzGrade grade) async {
    final l10n = AppLocalizations.of(context);
    final today = hifzDayNumber(DateTime.now());
    final next = widget.item.graded(grade, today);
    await HifzStore.replace(next);
    if (!mounted) return;
    Haptics.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.hifzNextReview(next.dueDay - today))),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final levels = [
      l10n.hifzMaskFull,
      l10n.hifzMaskAlternate,
      l10n.hifzMaskFirst,
      l10n.hifzMaskHidden,
    ];
    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(
        title: Text(
          l10n.hifzPassageLabel(
            quran.getSurahNameArabic(item.surah),
            item.fromVerse,
            item.toVerse,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
        children: [
          Text(
            l10n.hifzSessionTitle,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < levels.length; i++)
                ChoiceChip(
                  label: Text(levels[i]),
                  selected: _maskLevel == i && !_revealed,
                  onSelected: (_) => setState(() {
                    _maskLevel = i;
                    _revealed = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var v = item.fromVerse; v <= item.toVerse; v++) ...[
                    if (v > item.fromVerse) const SizedBox(height: 14),
                    Text(
                      maskVerseWords(
                        quran.getVerse(item.surah, v, verseEndSymbol: false),
                        _revealed ? 0 : _maskLevel,
                      ),
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontSize: 24, height: 1.9),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
            onPressed: () => setState(() => _revealed = true),
            icon: const Icon(Icons.visibility_rounded),
            label: Text(l10n.hifzReveal),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VoiceRecorderScreen()),
            ),
            icon: const Icon(Icons.mic_rounded),
            label: Text(l10n.hifzRecordSelf),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: () => _grade(HifzGrade.again),
                  child: Text(l10n.hifzGradeAgain),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: () => _grade(HifzGrade.good),
                  child: Text(l10n.hifzGradeGood),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RafiqV6.purple,
                    foregroundColor: ThalabTheme.onAccent,
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: () => _grade(HifzGrade.easy),
                  child: Text(l10n.hifzGradeEasy),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            l10n.hifzHonestyNote,
            style: TextStyle(fontSize: 12, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }
}
