// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_data.dart';
import '../../core/adhkar_progress.dart';
import '../../core/design/thalab_design.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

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
  static const Color _purple = Color(0xFFB83A18);
  static const Color _purple2 = Color(0xFFF36B21);
  static const Color _gold = Color(0xFFD59A2A);
  static const Color _lavender = Color(0xFFFFE3CC);

  bool get _isDark => _night || Theme.of(context).brightness == Brightness.dark;
  Color get _ink => _isDark ? const Color(0xFFFFF3E6) : const Color(0xFF2B211B);

  bool _loaded = false;
  Set<String> _favoriteKeys = {};
  int _doneCount = 0;
  int _tap = 0;
  double _font = 22;
  bool _doneOpen = false;
  bool _night = false;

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
    // دخول مباشر (بحث شامل مثلًا) يرحّل تقدّم الشاشة القديمة أيضًا.
    await AdhkarProgress.migrateLegacyDailyProgress(p,
        itemsByCategory: {widget.categoryKey: widget.items});
    final v = p.getInt(_storeKey) ?? 0;
    final favs =
        (p.getStringList(AdhkarProgress.favoritesPrefsKey) ?? const []).toSet();
    if (!mounted) return;
    setState(() {
      _doneCount = v.clamp(0, widget.items.length);
      _favoriteKeys = favs;
      _loaded = true;
    });
  }

  /// المفضلة بمفتاح الشاشة القديمة نفسه (`adhkar_favorites`).
  Future<void> _toggleFavorite(DhikrItem item) async {
    Haptics.selectionClick();
    final id = item.text.hashCode.toString();
    setState(() {
      if (_favoriteKeys.contains(id)) {
        _favoriteKeys.remove(id);
      } else {
        _favoriteKeys.add(id);
      }
    });
    final p = await SharedPreferences.getInstance();
    await p.setStringList(
        AdhkarProgress.favoritesPrefsKey, _favoriteKeys.toList());
  }

  void _copyItem(DhikrItem item) {
    Clipboard.setData(ClipboardData(text: item.text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(AppLocalizations.of(context).adhkarCopied),
      duration: Duration(seconds: 1),
    ));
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

  /// تراجع خطوة: عدّة داخل الذكر، أو رجوع للذكر السابق مكتملًا إلا عدّة.
  void _undo() {
    if (_tap > 0) {
      setState(() => _tap--);
    } else if (_doneCount > 0) {
      setState(() {
        _doneCount--;
        _tap = (widget.items[_doneCount].count - 1).clamp(0, 1 << 30);
      });
      _save(_doneCount);
    }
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
    final l10n = AppLocalizations.of(context);
    final total = widget.items.length;
    final finished = _loaded && _doneCount >= total;
    return Scaffold(
      backgroundColor:
          _isDark ? const Color(0xFF211E1A) : const Color(0xFFFFF7ED),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(widget.title,
            style: TextStyle(
                color: _isDark ? _lavender : _purple,
                fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: l10n.adhkarFontDecrease,
            icon: const Icon(Icons.text_decrease_rounded),
            onPressed: () => setState(() => _font = (_font - 2).clamp(16, 36)),
          ),
          IconButton(
            tooltip: l10n.adhkarFontIncrease,
            icon: const Icon(Icons.text_increase_rounded),
            onPressed: () => setState(() => _font = (_font + 2).clamp(16, 36)),
          ),
          IconButton(
            tooltip: l10n.adhkarNightMode,
            icon: Icon(
                _night ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            onPressed: () => setState(() => _night = !_night),
          ),
          IconButton(
            tooltip: l10n.adhkarRestart,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _reset,
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 130),
              children: [
                _progressHeader(total),
                const SizedBox(height: 14),
                // الذكر الحالي دايمًا في أول الشاشة، ويتبدّل بحركة لما يتقري
                if (finished)
                  _finishedCard()
                else
                  AnimatedSwitcher(
                    duration:
                        ThalabMotion.effective(context, ThalabMotion.entrance),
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
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        children: [
          Semantics(
            button: true,
            expanded: _doneOpen,
            label: _doneOpen
                ? l10n.adhkarHideDone(_doneCount)
                : l10n.adhkarShowDone(_doneCount),
            onTap: () => setState(() => _doneOpen = !_doneOpen),
            child: ExcludeSemantics(
              child: InkWell(
                borderRadius: ThalabRadius.mdAll,
                onTap: () => setState(() => _doneOpen = !_doneOpen),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: widget.accent.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_rounded,
                          color: thalabColorOnSurface(
                              widget.accent,
                              Theme.of(context).brightness == Brightness.dark,
                              3.2),
                          size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.adhkarReadCount(_doneCount),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _doneOpen ? 0.5 : 0,
                        duration: ThalabMotion.effective(
                            context, ThalabMotion.navItem),
                        child: Icon(Icons.expand_more_rounded,
                            color: thalabColorOnSurface(
                                widget.accent,
                                Theme.of(context).brightness == Brightness.dark,
                                3.2)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration:
                ThalabMotion.effective(context, ThalabMotion.navIndicator),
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
    final l10n = AppLocalizations.of(context);
    final ratio = total == 0 ? 0.0 : (_doneCount / total).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF2A211B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _purple.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.adhkarProgressDone(_doneCount, total),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
              Text(
                '${(ratio * 100).round()}%',
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: thalabColorOnSurface(widget.accent,
                        Theme.of(context).brightness == Brightness.dark, 4.5)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio),
              duration: ThalabMotion.effective(context, ThalabMotion.entrance),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 7,
                backgroundColor: widget.accent.withValues(alpha: 0.15),
                valueColor: const AlwaysStoppedAnimation<Color>(_gold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _doneCard(int i, DhikrItem item) {
    final l10n = AppLocalizations.of(context);
    // بلا شفافية كلية/أبيض ثابت: كانت تهبط بالنص تحت AA داكنًا.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded,
              color: thalabColorOnSurface(widget.accent,
                  Theme.of(context).brightness == Brightness.dark, 3.2),
              size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.adhkarItemDone(i + 1),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
          Text(
            item.reference.split(' — ').first,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }

  Widget _currentCard(int i, DhikrItem item, int total) {
    final l10n = AppLocalizations.of(context);
    final paras = _paragraphs(item.text);
    return Semantics(
      button: true,
      label: l10n.adhkarCounterSemantic(i + 1, item.count - _tap, item.count),
      onTap: _tapCurrent,
      child: GestureDetector(
        onTap: _tapCurrent,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          decoration: BoxDecoration(
            color: _isDark ? const Color(0xFF2A211B) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: _gold.withValues(alpha: 0.65), width: 1.4),
            boxShadow: [
              BoxShadow(
                  color: _purple.withValues(alpha: 0.14),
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
                      l10n.adhkarItemOf(i + 1, total),
                      style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 13),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color:
                          _isDark ? _purple.withValues(alpha: 0.55) : _lavender,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      l10n.adhkarRepeatCount(item.count),
                      style: TextStyle(
                          color: _ink,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800),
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
              _sourceLine(item, _ink.withValues(alpha: 0.75)),
              const SizedBox(height: ThalabSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: l10n.adhkarUndo,
                    icon: Icon(Icons.undo_rounded,
                        size: 20, color: _ink.withValues(alpha: 0.7)),
                    onPressed: (_tap == 0 && _doneCount == 0) ? null : _undo,
                  ),
                  IconButton(
                    tooltip:
                        _favoriteKeys.contains(item.text.hashCode.toString())
                            ? l10n.mushafFavRemove
                            : l10n.mushafFavAdd,
                    icon: Icon(
                      _favoriteKeys.contains(item.text.hashCode.toString())
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 20,
                      color:
                          _favoriteKeys.contains(item.text.hashCode.toString())
                              ? Colors.redAccent
                              : _ink.withValues(alpha: 0.7),
                    ),
                    onPressed: () => _toggleFavorite(item),
                  ),
                  IconButton(
                    tooltip: l10n.adhkarShareTooltip,
                    icon: Icon(Icons.share_rounded,
                        size: 19, color: _ink.withValues(alpha: 0.7)),
                    onPressed: () => Share.share(l10n.adhkarShareText(
                        item.text, item.reference, _shareSourceSuffix(item))),
                  ),
                  IconButton(
                    tooltip: l10n.adhkarCopyTooltip,
                    icon: Icon(Icons.copy_rounded,
                        size: 19, color: _ink.withValues(alpha: 0.7)),
                    onPressed: () => _copyItem(item),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(l10n.adhkarTapCardHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11, color: _ink.withValues(alpha: 0.6))),
              const SizedBox(height: 8),
              // نقاط تقدم الأذكار: المنجز ذهبي والحالي برتقالي.
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var d = 0; d < total; d++)
                    Container(
                      width: d == i ? 14 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: d < i
                            ? _gold
                            : d == i
                                ? _purple2
                                : _ink.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(99),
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

  Widget _upcomingCard(int i, DhikrItem item, int total) {
    final l10n = AppLocalizations.of(context);
    final paras = _paragraphs(item.text);
    final theme = Theme.of(context);
    final muted = thalabMuted(context);
    return Container(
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
            l10n.adhkarItemOf(i + 1, total),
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
          color: isBasmala ? _gold : color,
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

  /// سطر المصدر/التخريج: الموثّق برقمه، وغير الموثّق يُقال صراحة
  /// «لم يُوثق مصدره بعد» بلا أي عزو مختلق. الأسماء الحسنى بلا سطر.
  Widget _sourceLine(DhikrItem item, Color color) {
    if (item.sourceStatus == DhikrSourceStatus.notApplicable) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final value =
        item.hasVerifiedSource ? item.source : l10n.adhkarSourceUnverified;
    final label = '${l10n.adhkarSourceLabel}: $value';
    final verified = item.hasVerifiedSource;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        container: true,
        label: label,
        child: ExcludeSemantics(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: verified
                    ? _gold.withValues(alpha: _isDark ? 0.22 : 0.16)
                    : _lavender.withValues(alpha: _isDark ? 0.20 : 0.65),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color:
                        (verified ? _gold : _purple2).withValues(alpha: 0.55)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                      verified
                          ? Icons.verified_rounded
                          : Icons.help_outline_rounded,
                      size: 15,
                      color: verified ? _gold : _purple2),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _shareSourceSuffix(DhikrItem item) {
    if (item.sourceStatus == DhikrSourceStatus.notApplicable) return '';
    final l10n = AppLocalizations.of(context);
    final value =
        item.hasVerifiedSource ? item.source : l10n.adhkarSourceUnverified;
    return '\n${l10n.adhkarSourceLabel}: $value';
  }

  Widget _finishedCard() {
    final l10n = AppLocalizations.of(context);
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          // تدرّج مُغمَّق حتى يبقى الأبيض ≥4.5:1 عند الطرفين
          // (الخام E8793A يعطي 2.9:1 وطرف alpha أضعف).
          gradient: const LinearGradient(
            colors: [Color(0xFFB83A18), Color(0xFFF18A3C)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.star_rounded, color: _gold, size: 20),
                SizedBox(width: 8),
                Icon(Icons.verified_rounded, color: Colors.white, size: 44),
                SizedBox(width: 8),
                Icon(Icons.star_rounded, color: _gold, size: 20),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.adhkarFinishedTitle,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _reset,
              child: Text(l10n.adhkarRestart,
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _counterBar() {
    final l10n = AppLocalizations.of(context);
    final item = widget.items[_doneCount];
    final remaining = item.count - _tap;
    return Semantics(
      button: true,
      label: l10n.adhkarCounterSemantic(_doneCount + 1, remaining, item.count),
      onTap: _tapCurrent,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: ThalabRadius.xxlAll,
            onTap: _tapCurrent,
            child: Container(
              height: 88,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [_purple, _purple2],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                      color: _purple.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6)),
                ],
              ),
              child: Row(
                children: [
                  TweenAnimationBuilder<double>(
                    key: ValueKey('ring_$_tap'),
                    tween: Tween(begin: 1.10, end: 1.0),
                    duration: ThalabMotion.effective(
                        context, const Duration(milliseconds: 260)),
                    curve: Curves.easeOutBack,
                    builder: (_, s, child) =>
                        Transform.scale(scale: s, child: child),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(
                                begin: 0,
                                end: item.count == 0
                                    ? 0
                                    : (_tap / item.count).clamp(0.0, 1.0)),
                            duration: ThalabMotion.effective(
                                context, const Duration(milliseconds: 300)),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, __) => CircularProgressIndicator(
                              value: v,
                              strokeWidth: 6,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.22),
                              valueColor:
                                  const AlwaysStoppedAnimation<Color>(_gold),
                            ),
                          ),
                          Center(
                            child: Text(
                              '$remaining',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.adhkarTapToCount,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900),
                        ),
                        Text(
                          l10n.adhkarCounterLine(
                              _doneCount + 1, remaining, item.count),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11.5),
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
    );
  }
}
