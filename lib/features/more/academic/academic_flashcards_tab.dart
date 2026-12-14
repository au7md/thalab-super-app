part of 'academic_hub.dart';

/// تبويب البطاقات — اتقصّت من academic_hub.dart زي ما هي.

class _FlashcardsTab extends StatefulWidget {
  const _FlashcardsTab();

  @override
  State<_FlashcardsTab> createState() => _FlashcardsTabState();
}
class _FlashcardsTabState extends State<_FlashcardsTab> {
  static const _kCards = 'thalab_flashcards_json';

  List<Map<String, dynamic>> _cards = [];
  bool _loaded = false;
  bool _studying = false;
  List<int> _order = [];
  int _pos = 0;
  bool _flipped = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final cards = parseFlashcards(prefs.getString(_kCards));
    if (mounted) {
      setState(() {
        _cards = cards;
        _loaded = true;
      });
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCards, jsonEncode(_cards));
  }

  void _addCardDialog() {
    final l10n = AppLocalizations.of(context);
    final frontCtrl = TextEditingController();
    final backCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.studentsCardsAdd),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: frontCtrl,
              decoration: InputDecoration(labelText: l10n.studentsCardsFront),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: backCtrl,
              maxLines: 3,
              decoration: InputDecoration(labelText: l10n.studentsCardsBack),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ThalabTheme.foxOrange,
              foregroundColor: ThalabTheme.onAccent,
            ),
            onPressed: () async {
              final front = frontCtrl.text.trim();
              final back = backCtrl.text.trim();
              if (front.isEmpty || back.isEmpty) return;
              setState(
                () =>
                    _cards.add({'front': front, 'back': back, 'known': false}),
              );
              await _save();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.commonAdd),
          ),
        ],
      ),
    );
  }

  void _startStudy({bool shuffle = false}) {
    if (_cards.isEmpty) return;
    final order = List<int>.generate(_cards.length, (i) => i);
    if (shuffle) order.shuffle(Random());
    setState(() {
      _order = order;
      _pos = 0;
      _flipped = false;
      _studying = true;
    });
  }

  void _move(int delta) {
    if (_order.isEmpty) return;
    setState(() {
      _pos = (_pos + delta) % _order.length;
      if (_pos < 0) _pos += _order.length;
      _flipped = false;
    });
  }

  Future<void> _markKnown(bool known) async {
    final idx = _order[_pos];
    setState(() => _cards[idx]['known'] = known);
    await _save();
    _move(1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    if (_studying && _cards.isNotEmpty) return _studyView(context);
    final known = _cards.where((c) => c['known'] == true).length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ThalabTheme.foxOrange,
        foregroundColor: ThalabTheme.onAccent,
        onPressed: _addCardDialog,
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.studentsCardsAdd),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          if (_cards.isEmpty)
            FoxEmptyState(
              mood: FoxMood.studying,
              title: l10n.studentsCardsEmptyTitle,
              subtitle: l10n.studentsCardsEmptySubtitle,
            )
          else ...[
            Text(
              l10n.studentsCardsKnownCount('$known', '${_cards.length}'),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14.5,
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: l10n.studentsCardsKnownCount('$known', '${_cards.length}'),
              child: ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: known / _cards.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: Theme.of(context).dividerColor,
                  color: ThalabTheme.foxOrange,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThalabTheme.foxOrange,
                      foregroundColor: ThalabTheme.onAccent,
                    ),
                    onPressed: () => _startStudy(),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.studentsCardsStudy),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: l10n.studentsCardsShuffle,
                  onPressed: () => _startStudy(shuffle: true),
                  icon: const Icon(Icons.shuffle_rounded),
                ),
                IconButton(
                  tooltip: l10n.studentsCardsResetKnown,
                  onPressed: () async {
                    setState(() {
                      for (final c in _cards) {
                        c['known'] = false;
                      }
                    });
                    await _save();
                  },
                  icon: const Icon(Icons.restart_alt_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < _cards.length; i++) _cardRow(context, i),
          ],
        ],
      ),
    );
  }

  Widget _cardRow(BuildContext context, int i) {
    final l10n = AppLocalizations.of(context);
    final card = _cards[i];
    final known = card['known'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: known ? ThalabTheme.foxOrange : Theme.of(context).dividerColor,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${card['front']}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  '${card['back']}',
                  style: TextStyle(color: thalabMuted(context), fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (known)
            Chip(
              label: Text(
                l10n.studentsCardsKnownBadge,
                style: const TextStyle(fontSize: 11),
              ),
              visualDensity: VisualDensity.compact,
            ),
          IconButton(
            tooltip: l10n.studentsCardsDelete,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Colors.redAccent,
              size: 20,
            ),
            onPressed: () async {
              setState(() => _cards.removeAt(i));
              await _save();
            },
          ),
        ],
      ),
    );
  }

  Widget _studyView(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final card = _cards[_order[_pos]];
    final text = _flipped ? '${card['back']}' : '${card['front']}';
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.commonClose,
                onPressed: () => setState(() => _studying = false),
                icon: const Icon(Icons.close_rounded),
              ),
              Expanded(
                child: Text(
                  l10n.studentsCardsPosition('${_pos + 1}', '${_order.length}'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Semantics(
              button: true,
              label:
                  '$text — ${_flipped ? l10n.studentsCardsShowQuestion : l10n.studentsCardsShowAnswer}',
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () {
                  Haptics.selectionClick();
                  setState(() => _flipped = !_flipped);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: _flipped
                          ? ThalabTheme.foxOrange
                          : Theme.of(context).dividerColor,
                      width: _flipped ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      // تقليل الحركة: ظهور فوري بلا تلاشي/تكبير.
                      duration: ThalabMotion.effective(
                        context,
                        ThalabMotion.navItem,
                      ),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 0.96,
                            end: 1,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: Column(
                        key: ValueKey('$_pos-$_flipped'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: Text(
                              text,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ExcludeSemantics(
                            child: Text(
                              l10n.studentsCardsFlipHint,
                              style: TextStyle(
                                color: thalabMuted(context),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton(
                tooltip: l10n.studentsCardsPrev,
                onPressed: () => _move(-1),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _markKnown(false),
                  child: Text(l10n.studentsCardsDontKnow),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThalabTheme.foxOrange,
                    foregroundColor: ThalabTheme.onAccent,
                  ),
                  onPressed: () => _markKnown(true),
                  child: Text(l10n.studentsCardsKnow),
                ),
              ),
              IconButton(
                tooltip: l10n.studentsCardsNext,
                onPressed: () => _move(1),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
