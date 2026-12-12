// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_data.dart';
import '../../core/adhkar_progress.dart';
import '../../core/haptics.dart';
import '../../core/ui_kit.dart';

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
  static const Color _gold1 = Color(0xFFB8860B);
  static const Color _gold2 = Color(0xFFFFD166);
  static const Color _ink = Color(0xFF3B2A05);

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
    // حفظ موحّد: بانر رفيق وعادة الأذكار يحتسبان قراءة هذا القارئ.
    await AdhkarProgress.recordCategoryDone(
      p,
      categoryKey: widget.categoryKey,
      doneCount: v,
    );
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
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'تصغير الخط',
            icon: const Icon(Icons.text_decrease_rounded),
            onPressed: () => setState(() => _font = (_font - 2).clamp(16, 36)),
          ),
          IconButton(
            tooltip: 'تكبير الخط',
            icon: const Icon(Icons.text_increase_rounded),
            onPressed: () => setState(() => _font = (_font + 2).clamp(16, 36)),
          ),
          IconButton(
            tooltip: 'إعادة من البداية',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _reset,
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 130),
              children: [
                _progressHeader(total),
                const SizedBox(height: 14),
                // الذكر الحالي دايمًا في أول الشاشة، ويتبدّل بحركة لما يتقري
                if (finished)
                  _finishedCard()
                else
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 450),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.18),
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
                const SizedBox(height: 14),
                for (var i = _doneCount + 1; i < total; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _upcomingCard(i, widget.items[i], total),
                  ),
                if (_doneCount > 0) _doneSection(),
              ],
            ),
      bottomNavigationBar: (!_loaded || finished)
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _counterBar(),
              ),
            ),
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
    final theme = Theme.of(context);
    final ratio = total == 0 ? 0.0 : (_doneCount / total).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: widget.accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'تم $_doneCount من $total',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
              Text(
                '${(ratio * 100).round()}%',
                style: TextStyle(
                    fontWeight: FontWeight.w900, color: widget.accent),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 7,
                backgroundColor: widget.accent.withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(widget.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _doneCard(int i, DhikrItem item) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: 0.8,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: widget.accent.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: widget.accent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'الذكر ${i + 1} · تمّ',
                style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: Color(0xFF5B4A2A)),
              ),
            ),
            Text(
              item.reference.split(' — ').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _currentCard(int i, DhikrItem item, int total) {
    final paras = _paragraphs(item.text);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_gold1, _gold2],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color: _gold1.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'الذكر ${i + 1} من $total',
                  style: const TextStyle(
                      color: _ink, fontWeight: FontWeight.w900, fontSize: 13),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${item.count} ${item.count == 1 ? 'مرة' : 'مرات'}',
                  style: const TextStyle(
                      color: _ink, fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var p = 0; p < paras.length; p++) ...[
            if (p > 0) _ornament(),
            _paragraphText(paras[p], _ink, bold: p == 0),
          ],
          const SizedBox(height: 14),
          _referenceLine(item.reference, _ink.withValues(alpha: 0.75)),
        ],
      ),
    );
  }

  Widget _upcomingCard(int i, DhikrItem item, int total) {
    final paras = _paragraphs(item.text);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    return Opacity(
      opacity: 0.62,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: widget.accent.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الذكر ${i + 1} من $total',
              style: TextStyle(
                  color: muted, fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            if (paras.isNotEmpty)
              Text(
                paras.first,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.amiri(
                    fontSize: _font * 0.85, height: 1.9, color: muted),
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
          color: isBasmala ? const Color(0xFF7A5200) : color,
        ),
      ),
    );
  }

  Widget _ornament() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
              child: Container(height: 1, color: _ink.withValues(alpha: 0.2))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('✦',
                style: TextStyle(
                    color: _ink.withValues(alpha: 0.5), fontSize: 12)),
          ),
          Expanded(
              child: Container(height: 1, color: _ink.withValues(alpha: 0.2))),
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
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [widget.accent, widget.accent.withValues(alpha: 0.6)],
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            const Icon(Icons.verified_rounded, color: Colors.white, size: 40),
            const SizedBox(height: 8),
            const Text(
              'أتممت هذه الأذكار',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _reset,
              child: const Text('إعادة من البداية',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _counterBar() {
    final item = widget.items[_doneCount];
    final remaining = item.count - _tap;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: _tapCurrent,
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_gold1, _gold2]),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                  color: _gold1.withValues(alpha: 0.3),
                  blurRadius: 14,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$remaining',
                  style: const TextStyle(
                      color: _ink, fontSize: 20, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'اضغط للتسبيح',
                      style: TextStyle(
                          color: _ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w900),
                    ),
                    Text(
                      'الذكر ${_doneCount + 1} · المتبقي $remaining من ${item.count}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: _ink.withValues(alpha: 0.75), fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
