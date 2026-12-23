part of 'academic_hub.dart';

/// تبويب بطاقات المراجعة بلغة «لوحة حية»: كارت ملخص مخصص
/// بتقدم «أعرفها» الفعلي وأزرار المراجعة، وبحث وتصفية
/// (الكل/المحفوظة/غير المحفوظة)، وتعديل وإضافة جماعية، ومراجعة
/// غير المحفوظة فقط، وعكس الاتجاه، ونتيجة جولة فعلية، وكل
/// بطاقة كارت مستقل بلون حالتها، ووجه مراجعة كبير يقلب بحركة
/// هادئة تحترم تقليل الحركة وينتقل بالسحب. التخزين كما هو:
/// `thalab_flashcards_json` بشكل {front, back, known}.

class _FlashcardsTab extends StatefulWidget {
  const _FlashcardsTab();

  @override
  State<_FlashcardsTab> createState() => _FlashcardsTabState();
}

class _FlashcardsTabState extends State<_FlashcardsTab>
    with AutomaticKeepAliveClientMixin {
  static const _kCards = 'thalab_flashcards_json';

  List<Map<String, dynamic>> _cards = [];
  bool _loaded = false;
  bool _studying = false;
  List<int> _order = [];
  int _pos = 0;
  bool _flipped = false;
  bool _reversed = false;
  int _sessionKnown = 0;
  int _sessionUnknown = 0;
  String _query = '';
  int _filter = 0; // 0 الكل، 1 المحفوظة، 2 غير المحفوظة

  @override
  bool get wantKeepAlive => true;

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

  void _snack(String message, {VoidCallback? onUndo}) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: onUndo == null
              ? null
              : SnackBarAction(label: l10n.studentsUndo, onPressed: onUndo),
        ),
      );
  }

  void _cardDialog({int? editIndex}) {
    final l10n = AppLocalizations.of(context);
    final editing = editIndex != null;
    final current = editing ? _cards[editIndex] : null;
    final frontCtrl = TextEditingController(text: '${current?['front'] ?? ''}');
    final backCtrl = TextEditingController(text: '${current?['back'] ?? ''}');
    showDialog(
      context: context,
      builder: (ctx) => _cornerDialog(
        ctx,
        title: editing ? l10n.studentsCardsEdit : l10n.studentsCardsAdd,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: frontCtrl,
              decoration: _cornerFieldDecoration(
                ctx,
                accent: ThalabPalette.accentSecondary(context),
                labelText: l10n.studentsCardsFront,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: backCtrl,
              maxLines: 3,
              decoration: _cornerFieldDecoration(
                ctx,
                accent: ThalabPalette.sage,
                labelText: l10n.studentsCardsBack,
              ),
            ),
          ],
        ),
        actions: [
          _cornerCancelButton(
            ctx,
            label: l10n.commonCancel,
            onPressed: () => Navigator.pop(ctx),
          ),
          _cornerConfirmButton(
            accent: ThalabPalette.accentSecondary(context),
            label: editing ? l10n.commonSave : l10n.commonAdd,
            onPressed: () async {
              final front = frontCtrl.text.trim();
              final back = backCtrl.text.trim();
              if (front.isEmpty || back.isEmpty) return;
              setState(() {
                if (editing) {
                  _cards[editIndex]['front'] = front;
                  _cards[editIndex]['back'] = back;
                } else {
                  _cards.add({'front': front, 'back': back, 'known': false});
                }
              });
              await _save();
              if (ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _bulkDialog() {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => _cornerDialog(
        ctx,
        title: l10n.studentsCardsBulkAdd,
        content: TextField(
          controller: ctrl,
          maxLines: 8,
          decoration: _cornerFieldDecoration(
            ctx,
            accent: ThalabPalette.accentSecondary(context),
            hintText: l10n.studentsCardsBulkHint,
          ),
        ),
        actions: [
          _cornerCancelButton(
            ctx,
            label: l10n.commonCancel,
            onPressed: () => Navigator.pop(ctx),
          ),
          _cornerConfirmButton(
            accent: ThalabPalette.accentSecondary(context),
            label: l10n.commonAdd,
            onPressed: () async {
              final parsed = parseBulkFlashcards(ctrl.text);
              if (parsed.isEmpty) {
                _snack(l10n.studentsCardsBulkNone);
                return;
              }
              // لا تكرار لما هو محفوظ أصلًا بنفس الوجه والظهر.
              String keyOf(Map<String, dynamic> c) =>
                  '${c['front']}\u0000${c['back']}';
              final existing = {for (final c in _cards) keyOf(c)};
              final fresh = parsed
                  .where((c) => !existing.contains(keyOf(c)))
                  .toList();
              setState(() => _cards.addAll(fresh));
              await _save();
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                _snack(l10n.studentsCardsBulkAdded('${fresh.length}'));
              }
            },
          ),
        ],
      ),
    );
  }

  void _startStudy({bool shuffle = false, bool unknownOnly = false}) {
    final l10n = AppLocalizations.of(context);
    final order = unknownOnly
        ? filterFlashcardIndexes(_cards, filter: 2)
        : List<int>.generate(_cards.length, (i) => i);
    if (order.isEmpty) {
      if (unknownOnly && _cards.isNotEmpty) {
        _snack(l10n.studentsCardsAllKnown);
      }
      return;
    }
    if (shuffle) order.shuffle(Random());
    setState(() {
      _order = order;
      _pos = 0;
      _flipped = false;
      _sessionKnown = 0;
      _sessionUnknown = 0;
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
    final l10n = AppLocalizations.of(context);
    final idx = _order[_pos];
    setState(() {
      _cards[idx]['known'] = known;
      if (known) {
        _sessionKnown++;
      } else {
        _sessionUnknown++;
      }
    });
    await _save();
    if (!mounted) return;
    if (_pos >= _order.length - 1) {
      // نهاية الجولة: نتيجة فعلية بدل الدوران الصامت للأبد.
      final result = l10n.studentsCardsSessionResult(
        '$_sessionKnown',
        '$_sessionUnknown',
      );
      setState(() => _studying = false);
      _snack(result);
    } else {
      _move(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    if (!_loaded) {
      return Center(
        child: CircularProgressIndicator(
          color: ThalabPalette.accentSecondary(context),
        ),
      );
    }
    if (_studying && _cards.isNotEmpty) return _studyView(context);
    final known = _cards.where((c) => c['known'] == true).length;
    final visible = filterFlashcardIndexes(
      _cards,
      query: _query,
      filter: _filter,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _cornerAddFab(
        accent: ThalabPalette.accentSecondary(context),
        label: l10n.studentsCardsAdd,
        onPressed: () => _cardDialog(),
      ),
      // رأس صغير + بطاقات كسولة: مجموعة كبيرة كانت تُبنى كلها
      // دفعة واحدة في أول إطار مهما كان عدد البطاقات.
      body: ListView.builder(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 96),
        itemCount: _cards.isEmpty ? 1 : 4 + visible.length,
        itemBuilder: (context, index) {
          if (_cards.isEmpty) {
            return _cornerPanel(
              context,
              accent: ThalabPalette.accentSecondary(context),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: FoxEmptyState(
                mood: FoxMood.studying,
                title: l10n.studentsCardsEmptyTitle,
                subtitle: l10n.studentsCardsEmptySubtitle,
              ),
            );
          }
          switch (index) {
            case 0:
              return _summaryCard(context, l10n, known);
            case 1:
              return const SizedBox(height: 14);
            case 2:
              return _controlsSection(context, l10n);
            case 3:
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MoreCornerSectionTitle(
                    title: l10n.studentsTabCards,
                    icon: Icons.style_rounded,
                  ),
                  if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        l10n.studentsNoSearchResults,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ThalabPalette.muted(context)),
                      ),
                    ),
                ],
              );
            default:
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _cardRow(context, visible[index - 4]),
              );
          }
        },
      ),
    );
  }

  /// أدوات البطاقات داخل لغة الركن: مراجعة غير المحفوظة، عكس
  /// الاتجاه، إضافة جماعية، ثم بحث وتصفية الحالة.
  Widget _controlsSection(BuildContext context, AppLocalizations l10n) {
    Widget actionChip(IconData icon, String label, VoidCallback onTap) =>
        ActionChip(
          avatar: Icon(
            icon,
            size: 16,
            color: ThalabPalette.readable(
              context,
              ThalabPalette.accentSecondary(context),
            ),
          ),
          label: Text(label),
          backgroundColor: ThalabPalette.card(context),
          side: BorderSide(color: ThalabPalette.border(context)),
          labelStyle: TextStyle(
            fontWeight: ThalabType.bold,
            color: ThalabPalette.text(context),
          ),
          onPressed: onTap,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            actionChip(
              Icons.school_rounded,
              l10n.studentsCardsStudyUnknown,
              () => _startStudy(unknownOnly: true),
            ),
            FilterChip(
              avatar: Icon(
                Icons.swap_horiz_rounded,
                size: 16,
                color: _reversed
                    ? ThalabPalette.ink
                    : ThalabPalette.readable(
                        context,
                        ThalabPalette.accentSecondary(context),
                      ),
              ),
              label: Text(l10n.studentsCardsReverse),
              selected: _reversed,
              showCheckmark: false,
              selectedColor: ThalabPalette.accentSecondary(context),
              backgroundColor: ThalabPalette.card(context),
              side: BorderSide(color: ThalabPalette.border(context)),
              labelStyle: TextStyle(
                fontWeight: ThalabType.bold,
                color: _reversed
                    ? ThalabPalette.ink
                    : ThalabPalette.text(context),
              ),
              onSelected: (v) => setState(() => _reversed = v),
            ),
            actionChip(
              Icons.playlist_add_rounded,
              l10n.studentsCardsBulkAdd,
              _bulkDialog,
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration:
              _cornerFieldDecoration(
                context,
                accent: ThalabPalette.accentSecondary(context),
                hintText: l10n.studentsCardsSearch,
              ).copyWith(
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: ThalabPalette.muted(context),
                ),
              ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (value, label) in [
              (0, l10n.commonAll),
              (1, l10n.studentsCardsFilterKnown),
              (2, l10n.studentsCardsFilterUnknown),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _filter == value,
                showCheckmark: false,
                selectedColor: ThalabPalette.accentSecondary(context),
                backgroundColor: ThalabPalette.card(context),
                side: BorderSide(color: ThalabPalette.border(context)),
                labelStyle: TextStyle(
                  fontWeight: ThalabType.bold,
                  color: _filter == value
                      ? ThalabPalette.ink
                      : ThalabPalette.text(context),
                ),
                onSelected: (_) => setState(() => _filter = value),
              ),
          ],
        ),
      ],
    );
  }

  Widget _summaryCard(BuildContext context, AppLocalizations l10n, int known) {
    return _cornerPanel(
      context,
      accent: ThalabPalette.accentSecondary(context),
      emphasized: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MoreCornerIcon(
                icon: Icons.style_rounded,
                accent: ThalabPalette.accentSecondary(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.studentsCardsKnownCount('$known', '${_cards.length}'),
                  style: TextStyle(
                    fontWeight: ThalabType.heavy,
                    fontSize: ThalabType.title,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            label: l10n.studentsCardsKnownCount('$known', '${_cards.length}'),
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(ThalabRadius.pill),
                child: LinearProgressIndicator(
                  value: known / _cards.length,
                  minHeight: 9,
                  backgroundColor: ThalabPalette.border(context),
                  color: ThalabPalette.sage,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MoreCornerColors.students,
                    foregroundColor: ThalabPalette.ink,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ThalabRadius.md),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: ThalabType.heavy,
                      fontSize: ThalabType.bodyLg,
                    ),
                  ),
                  onPressed: () => _startStudy(),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(l10n.studentsCardsStudy),
                ),
              ),
              const SizedBox(width: 8),
              _cornerIconButton(
                context,
                icon: Icons.shuffle_rounded,
                accent: ThalabPalette.gold,
                tooltip: l10n.studentsCardsShuffle,
                onPressed: () => _startStudy(shuffle: true),
              ),
              const SizedBox(width: 6),
              _cornerIconButton(
                context,
                icon: Icons.restart_alt_rounded,
                accent: ThalabPalette.accentClay(context),
                tooltip: l10n.studentsCardsResetKnown,
                onPressed: () async {
                  setState(() {
                    for (final c in _cards) {
                      c['known'] = false;
                    }
                  });
                  await _save();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cardRow(BuildContext context, int i) {
    final l10n = AppLocalizations.of(context);
    final card = _cards[i];
    final known = card['known'] == true;
    final accent = known
        ? ThalabPalette.sage
        : ThalabPalette.accentSecondary(context);
    final dark = ThalabPalette.isDark(context);
    return _cornerPanel(
      context,
      accent: accent,
      emphasized: known,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
      radius: ThalabRadius.xl,
      child: Row(
        children: [
          MoreCornerIcon(
            icon: known
                ? Icons.check_circle_rounded
                : Icons.help_outline_rounded,
            accent: accent,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${card['front']}',
                  style: TextStyle(
                    fontWeight: ThalabType.bold,
                    fontSize: ThalabType.bodyLg,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${card['back']}',
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: ThalabType.bodySm,
                    fontWeight: ThalabType.medium,
                    height: ThalabType.captionLineHeight,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (known) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: ThalabPalette.sage.withValues(alpha: dark ? 0.26 : 0.16),
                borderRadius: BorderRadius.circular(ThalabRadius.pill),
              ),
              child: Text(
                l10n.studentsCardsKnownBadge,
                style: TextStyle(
                  color: ThalabPalette.readable(context, ThalabPalette.sage),
                  fontSize: ThalabType.captionLg,
                  fontWeight: ThalabType.heavy,
                ),
              ),
            ),
          ],
          _cornerIconButton(
            context,
            icon: Icons.edit_outlined,
            accent: accent,
            tooltip: l10n.studentsCardsEdit,
            onPressed: () => _cardDialog(editIndex: i),
          ),
          const SizedBox(width: 6),
          _cornerIconButton(
            context,
            icon: Icons.delete_outline_rounded,
            accent: ThalabPalette.accentReadable(context),
            tooltip: l10n.studentsCardsDelete,
            onPressed: () async {
              final removed = Map<String, dynamic>.from(card);
              setState(() => _cards.removeAt(i));
              await _save();
              if (!mounted) return;
              _snack(
                l10n.studentsCardsDeleted,
                onUndo: () async {
                  setState(
                    () => _cards.insert(i.clamp(0, _cards.length), removed),
                  );
                  await _save();
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _studyView(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final card = _cards[_order[_pos]];
    // عكس الاتجاه: يبدأ بالجواب ويقلب للسؤال.
    final first = _reversed ? '${card['back']}' : '${card['front']}';
    final second = _reversed ? '${card['front']}' : '${card['back']}';
    final text = _flipped ? second : first;
    final showingAnswer = _flipped != _reversed;
    final accent = showingAnswer
        ? ThalabPalette.sage
        : ThalabPalette.accentSecondary(context);
    final dark = ThalabPalette.isDark(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 24),
      child: Column(
        children: [
          Row(
            children: [
              _cornerIconButton(
                context,
                icon: Icons.close_rounded,
                accent: ThalabPalette.accentClay(context),
                tooltip: l10n.commonClose,
                onPressed: () => setState(() => _studying = false),
              ),
              Expanded(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: dark ? 0.24 : 0.15),
                      borderRadius: BorderRadius.circular(ThalabRadius.pill),
                    ),
                    child: Text(
                      l10n.studentsCardsPosition(
                        '${_pos + 1}',
                        '${_order.length}',
                      ),
                      style: TextStyle(
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.readable(context, accent),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            label: l10n.studentsCardsPosition(
              '${_pos + 1}',
              '${_order.length}',
            ),
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(ThalabRadius.pill),
                child: LinearProgressIndicator(
                  value: _order.isEmpty ? 0 : (_pos + 1) / _order.length,
                  minHeight: 7,
                  backgroundColor: ThalabPalette.border(context),
                  color: accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GestureDetector(
              // سحب أفقي للتنقل بين البطاقات (مع الأزرار أسفل).
              onHorizontalDragEnd: (details) {
                final v = details.primaryVelocity ?? 0;
                if (v < -250) {
                  _move(1);
                } else if (v > 250) {
                  _move(-1);
                }
              },
              child: Semantics(
                button: true,
                label:
                    '$text — ${showingAnswer ? l10n.studentsCardsShowQuestion : l10n.studentsCardsShowAnswer}',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(ThalabRadius.sheet),
                    onTap: () {
                      Haptics.selectionClick();
                      setState(() => _flipped = !_flipped);
                    },
                    child: AnimatedContainer(
                      duration: MediaQuery.of(context).disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      width: double.infinity,
                      padding: const EdgeInsets.all(26),
                      decoration: moreCornerCardDecoration(
                        context,
                        accent: accent,
                        radius: ThalabRadius.sheet,
                        emphasized: true,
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
                          child: SingleChildScrollView(
                            key: ValueKey('$_pos-$_flipped-$_reversed'),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MoreCornerIcon(
                                  icon: showingAnswer
                                      ? Icons.lightbulb_outline_rounded
                                      : Icons.help_outline_rounded,
                                  accent: accent,
                                  size: 52,
                                ),
                                const SizedBox(height: 18),
                                ExcludeSemantics(
                                  child: Text(
                                    text,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 21,
                                      fontWeight: ThalabType.bold,
                                      color: ThalabPalette.text(context),
                                      height: 1.55,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ExcludeSemantics(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.touch_app_rounded,
                                        size: 16,
                                        color: ThalabPalette.muted(context),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        l10n.studentsCardsFlipHint,
                                        style: TextStyle(
                                          color: ThalabPalette.muted(context),
                                          fontSize: ThalabType.bodySm,
                                          fontWeight: ThalabType.semibold,
                                        ),
                                      ),
                                    ],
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
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _cornerIconButton(
                context,
                icon: Icons.arrow_back_rounded,
                accent: ThalabPalette.accentSecondary(context),
                tooltip: l10n.studentsCardsPrev,
                onPressed: () => _move(-1),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ThalabPalette.readable(
                      context,
                      ThalabPalette.accentReadable(context),
                    ),
                    side: BorderSide(
                      color: ThalabPalette.accentReadable(context)
                          .withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ThalabRadius.md),
                    ),
                    textStyle: const TextStyle(fontWeight: ThalabType.heavy),
                  ),
                  onPressed: () => _markKnown(false),
                  child: Text(l10n.studentsCardsDontKnow),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThalabPalette.sage,
                    foregroundColor: ThalabPalette.ivory,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ThalabRadius.md),
                    ),
                    textStyle: const TextStyle(fontWeight: ThalabType.heavy),
                  ),
                  onPressed: () => _markKnown(true),
                  child: Text(l10n.studentsCardsKnow),
                ),
              ),
              const SizedBox(width: 8),
              _cornerIconButton(
                context,
                icon: Icons.arrow_forward_rounded,
                accent: ThalabPalette.accentSecondary(context),
                tooltip: l10n.studentsCardsNext,
                onPressed: () => _move(1),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
