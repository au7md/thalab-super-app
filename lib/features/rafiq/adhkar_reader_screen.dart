// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_data.dart';
import '../../core/haptics.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';

/// قارئ الذكر: الذكر الحالي ذهبي، والمقروء بيطلع فوق بشكل متحرك، والتالي بيحل مكانه.
class AdhkarReaderScreen extends StatefulWidget {
  final String title;
  final String categoryKey;
  final List<DhikrItem> items;
  final Color accent;

  const AdhkarReaderScreen({
    super.key,
    required this.title,
    required this.categoryKey,
    required this.items,
    required this.accent,
  });

  @override
  State<AdhkarReaderScreen> createState() => _AdhkarReaderScreenState();
}

class _AdhkarReaderScreenState extends State<AdhkarReaderScreen> {
  bool _loaded = false;
  int _doneCount = 0;
  int _tap = 0;
  double _font = 22;
  bool _doneOpen = false;

  String get _dateKey {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  String get _storeKey => 'adhkar_v2_${widget.categoryKey}_$_dateKey';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final v = p.getInt(_storeKey) ?? 0;
    if (!mounted) return;
    setState(() {
      _doneCount = v.clamp(0, widget.items.length);
      _loaded = true;
    });
  }

  Future<void> _save(int v) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_storeKey, v);
  }

  void _tapCurrent() {
    if (_doneCount >= widget.items.length) return;
    final item = widget.items[_doneCount];
    Haptics.selectionClick();
    var completed = false;
    setState(() {
      _tap++;
      if (_tap >= item.count) {
        completed = true;
        _tap = 0;
        _doneCount++;
      }
    });
    if (completed) {
      Haptics.lightImpact();
      _save(_doneCount);
    }
  }

  void _reset() {
    setState(() {
      _doneCount = 0;
      _tap = 0;
    });
    _save(0);
  }

  /// يقسم نص الذكر على الفقرات (الآيات والسور المفصولة بسطر جديد).
  List<String> _paragraphs(String text) {
    return text
        .split(RegExp(r'(\\n|\n)'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.items.length;
    final finished = _loaded && _doneCount >= total;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            ThalabScreenHeader(
              title: widget.title,
              actions: [
                IconButton(
                  tooltip: 'تصغير الخط',
                  icon: const Icon(Icons.text_decrease_rounded),
                  onPressed: () =>
                      setState(() => _font = (_font - 2).clamp(16, 36)),
                ),
                IconButton(
                  tooltip: 'تكبير الخط',
                  icon: const Icon(Icons.text_increase_rounded),
                  onPressed: () =>
                      setState(() => _font = (_font + 2).clamp(16, 36)),
                ),
                IconButton(
                  tooltip: 'إعادة من البداية',
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: _reset,
                ),
              ],
            ),
            Expanded(child: _body(total, finished)),
          ],
        ),
      ),
      bottomNavigationBar: (!_loaded || finished)
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    ThalabSpace.x4, 0, ThalabSpace.x4, ThalabSpace.x3),
                child: _counterBar(),
              ),
            ),
    );
  }

  Widget _body(int total, bool finished) {
    return !_loaded
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.fromLTRB(
                ThalabSpace.x4, ThalabSpace.x2, ThalabSpace.x4, 130),
            children: [
              _progressHeader(total),
              const SizedBox(height: ThalabSpace.x3),
              if (finished)
                _finishedCard()
              else
                AnimatedSwitcher(
                  duration: ThalabMotion.respect(context, ThalabMotion.enter),
                  switchInCurve: ThalabMotion.decelerate,
                  switchOutCurve: ThalabMotion.accelerate,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.12),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey('current_$_doneCount'),
                    child: _currentCard(
                        _doneCount, widget.items[_doneCount], total),
                  ),
                ),
              const SizedBox(height: ThalabSpace.x3),
              for (var i = _doneCount + 1; i < total; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: ThalabSpace.x2),
                  child: _upcomingCard(i, widget.items[i], total),
                ),
              if (_doneCount > 0) _doneSection(),
            ],
          );
  }

  /// الأذكار المقروءة: مطوية في سطر واحد، وتتفتح لو المستخدم عايز يراجعها.
  Widget _doneSection() {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _doneOpen = !_doneOpen),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: widget.accent.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: widget.accent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'تم قراءة $_doneCount ${_doneCount == 1 ? 'ذكر' : 'أذكار'}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _doneOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 300),
                    child:
                        Icon(Icons.expand_more_rounded, color: widget.accent),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _doneOpen
                ? Column(
                    children: [
                      const SizedBox(height: 10),
                      for (var i = 0; i < _doneCount; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _doneCard(i, widget.items[i]),
                        ),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _progressHeader(int total) {
    final ratio = total == 0 ? 0.0 : (_doneCount / total).clamp(0.0, 1.0);
    return ThalabCard(
      kind: CardKind.hisn,
      padding: const EdgeInsets.all(ThalabSpace.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'تم $_doneCount من $total',
                  style: ThalabType.bodySm.copyWith(
                    fontWeight: FontWeight.w800,
                    color: ThalabPalette.ink(context),
                  ),
                ),
              ),
              Text(
                '${(ratio * 100).round()}%',
                style: ThalabType.number.copyWith(
                  fontSize: 15,
                  color: widget.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: ThalabSpace.x2),
          ThalabProgressBar(value: ratio, color: widget.accent, height: 7),
        ],
      ),
    );
  }

  Widget _doneCard(int i, DhikrItem item) {
    return AnimatedOpacity(
      duration: ThalabMotion.respect(context, ThalabMotion.base),
      opacity: 0.85,
      child: ThalabCard(
        kind: CardKind.hisn,
        padding: const EdgeInsets.symmetric(
            horizontal: ThalabSpace.x3, vertical: ThalabSpace.x2),
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: widget.accent, size: 20),
            const SizedBox(width: ThalabSpace.x2),
            Expanded(
              child: Text(
                'الذكر ${i + 1} · تمّ',
                style: ThalabType.bodySm.copyWith(
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.ink(context),
                ),
              ),
            ),
            Text(
              item.reference.split(' — ').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ThalabType.caption.copyWith(
                color: ThalabPalette.inkTertiary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _currentCard(int i, DhikrItem item, int total) {
    final paras = _paragraphs(item.text);
    final gold = ThalabPalette.gold(context);
    return ThalabCard(
      kind: CardKind.hisn,
      padding: const EdgeInsets.fromLTRB(
          ThalabSpace.x4, ThalabSpace.x4, ThalabSpace.x4, ThalabSpace.x4),
      radius: ThalabRadius.hero,
      tint: gold,
      borderColor: gold.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'الذكر ${i + 1} من $total',
                  style: ThalabType.label.copyWith(
                    fontWeight: FontWeight.w900,
                    color: ThalabPalette.ink(context),
                  ),
                ),
              ),
              ThalabPill(
                text: '${item.count} ${item.count == 1 ? 'مرة' : 'مرات'}',
                color: gold,
              ),
            ],
          ),
          const SizedBox(height: ThalabSpace.x3),
          for (var p = 0; p < paras.length; p++) ...[
            if (p > 0) _ornament(),
            _paragraphText(paras[p], ThalabPalette.ink(context), bold: p == 0),
          ],
          const SizedBox(height: ThalabSpace.x3),
          _referenceLine(item.reference, ThalabPalette.inkSecondary(context)),
        ],
      ),
    );
  }

  Widget _upcomingCard(int i, DhikrItem item, int total) {
    final paras = _paragraphs(item.text);
    final muted = ThalabPalette.inkTertiary(context);
    return Opacity(
      opacity: 0.7,
      child: ThalabCard(
        kind: CardKind.hisn,
        padding: const EdgeInsets.fromLTRB(
            ThalabSpace.x4, ThalabSpace.x3, ThalabSpace.x4, ThalabSpace.x3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الذكر ${i + 1} من $total',
              style: ThalabType.caption.copyWith(
                color: muted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: ThalabSpace.x2),
            if (paras.isNotEmpty)
              Text(
                paras.first,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.amiri(
                  fontSize: _font * 0.85,
                  height: 1.9,
                  color: muted,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _paragraphText(String text, Color color, {bool bold = false}) {
    final isBasmala = text.startsWith('بِسْمِ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        text,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: GoogleFonts.amiri(
          fontSize: isBasmala ? _font * 0.9 : _font,
          height: 2.0,
          fontWeight: bold || isBasmala ? FontWeight.w700 : FontWeight.w400,
          color: isBasmala ? ThalabPalette.gold(context) : color,
        ),
      ),
    );
  }

  Widget _ornament() {
    final line = ThalabPalette.gold(context).withValues(alpha: 0.25);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Container(height: 1, color: line)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '✦',
              style: TextStyle(
                color: ThalabPalette.gold(context).withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
          ),
          Expanded(child: Container(height: 1, color: line)),
        ],
      ),
    );
  }

  Widget _referenceLine(String reference, Color color) {
    return Text(
      reference,
      textAlign: TextAlign.end,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
    );
  }

  Widget _finishedCard() {
    return ThalabEntrance(
      child: ThalabCard(
        kind: CardKind.hisn,
        padding: const EdgeInsets.all(ThalabSpace.x6),
        radius: ThalabRadius.hero,
        tint: widget.accent,
        borderColor: widget.accent.withValues(alpha: 0.4),
        child: Column(
          children: [
            ThalabIconChip(
              icon: Icons.verified_rounded,
              color: widget.accent,
              size: 48,
            ),
            const SizedBox(height: ThalabSpace.x3),
            Text(
              'أتممت هذه الأذكار',
              style: ThalabType.h2.copyWith(
                fontSize: 18,
                color: ThalabPalette.ink(context),
              ),
            ),
            const SizedBox(height: ThalabSpace.x2),
            TextButton(
              onPressed: _reset,
              child: Text(
                'إعادة من البداية',
                style: TextStyle(
                    color: widget.accent, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _counterBar() {
    final item = widget.items[_doneCount];
    final remaining = item.count - _tap;
    return ThalabPressable(
      onTap: _tapCurrent,
      child: Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: ThalabSpace.x4),
        decoration: BoxDecoration(
          color: widget.accent,
          borderRadius: BorderRadius.circular(ThalabRadius.card),
          boxShadow: [
            BoxShadow(
              color: widget.accent.withValues(alpha: 0.32),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: Text(
                '$remaining',
                style: ThalabType.number.copyWith(
                  fontSize: 20,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: ThalabSpace.x3),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'اضغط للتسبيح',
                    style: ThalabType.body.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'الذكر ${_doneCount + 1} · المتبقي $remaining من ${item.count}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ThalabType.caption.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
