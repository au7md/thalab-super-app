// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_data.dart';
import '../../core/adhkar_progress.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'adhkar_scene.dart';

/// قارئ الذكر (درجة أ المعتمدة): مشهد القسم فوق، بطاقة ذكر مرنة تملأ
/// الشاشة، والاختصارات ثلاثة فقط — تصغير الخط وتكبيره والنسخ — دوائر
/// صغيرة في سطر المصدر. لا ليلي ولا إعادة ولا مشاركة. إكمال الذكر
/// ينقل للتالي على طول، والأسهم الجانبية تتنقل للعرض بلا تغيير التقدم.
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

class _AdhkarReaderScreenState extends State<AdhkarReaderScreen>
    with SingleTickerProviderStateMixin {
  static const Color _ember = Color(0xFFB83A18);
  static const Color _ember2 = Color(0xFFF36B21);
  static const Color _gold = Color(0xFFD59A2A);
  static const Color _peach = Color(0xFFFFE3CC);
  static const String _fontPrefsKey = 'adhkar_font_size';

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _ink => _isDark ? const Color(0xFFFFF3E6) : const Color(0xFF33261A);

  bool _loaded = false;
  String _loadedDateKey = '';
  Set<String> _favoriteKeys = {};
  int _doneCount = 0;
  int _tap = 0;
  double _font = 20;
  int _viewIndex = 0;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  String get _dateKey {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  String get _storeKey => 'adhkar_v2_${widget.categoryKey}_$_dateKey';
  bool get _finished => _loaded && _doneCount >= widget.items.length;
  bool get _viewingCurrent => _viewIndex == _doneCount && !_finished;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // نبض حلقة العدّ يقف مع تقليل حركة النظام.
    if (ThalabMotion.reduced(context)) {
      _pulse.stop();
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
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
      _loadedDateKey = _dateKey;
      _doneCount = v.clamp(0, widget.items.length);
      _viewIndex = _doneCount.clamp(0, widget.items.length - 1);
      _favoriteKeys = favs;
      _font = (p.getDouble(_fontPrefsKey) ?? 20).clamp(17, 30);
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
      duration: const Duration(seconds: 1),
    ));
  }

  Future<void> _setFont(double v) async {
    setState(() => _font = v.clamp(17, 30));
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_fontPrefsKey, _font);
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
    // عبور منتصف الليل والشاشة مفتوحة: أعد التحميل ليوم جديد
    // بدل كتابة عدّ الأمس تحت مفتاح اليوم.
    if (_loaded && _loadedDateKey != _dateKey) {
      _loaded = false;
      _load();
      return;
    }
    if (_finished) return;
    if (!_viewingCurrent) {
      setState(() => _viewIndex = _doneCount);
      return;
    }
    final item = widget.items[_doneCount];
    Haptics.selectionClick();
    var completed = false;
    setState(() {
      _tap++;
      if (_tap >= item.count) {
        completed = true;
        _tap = 0;
        _doneCount++;
        // إكمال الذكر ينقل للتالي على طول.
        _viewIndex = _doneCount.clamp(0, widget.items.length - 1);
      }
    });
    if (completed) {
      Haptics.lightImpact();
      _save(_doneCount);
    }
  }

  void _reset() {
    if (_loaded && _loadedDateKey != _dateKey) {
      _loaded = false;
      _load();
      return;
    }
    setState(() {
      _doneCount = 0;
      _tap = 0;
      _viewIndex = 0;
    });
    _save(0);
  }

  void _viewStep(int delta) {
    final next = (_viewIndex + delta).clamp(0, widget.items.length - 1);
    if (next == _viewIndex) return;
    Haptics.selectionClick();
    setState(() => _viewIndex = next);
  }

  /// يقسم نص الذكر على الفقرات (الآيات والسور المفصولة بسطر جديد).
  List<String> _paragraphs(String text) {
    return text
        .split(RegExp(r'(\\n|\n)'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String _sceneGreeting(AppLocalizations l10n) => switch (widget.categoryKey) {
        'masaa' => l10n.adhkarSceneMasaa,
        'salah' => l10n.adhkarSceneSalah,
        'nawm' => l10n.adhkarSceneNawm,
        'istiqaz' => l10n.adhkarSceneIstiqaz,
        'ruqyah' => l10n.adhkarSceneRuqyah,
        'asma' => l10n.adhkarSceneAsma,
        'favorites' => l10n.adhkarSceneFavorites,
        'safar' => l10n.adhkarSceneSafar,
        'manzil' => l10n.adhkarSceneManzil,
        'taam' => l10n.adhkarSceneTaam,
        'hamm' => l10n.adhkarSceneHamm,
        'istighfar' => l10n.adhkarSceneIstighfar,
        'qurani' => l10n.adhkarSceneQurani,
        _ => l10n.adhkarSceneSabah,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = widget.items.length;
    final item = widget.items[_viewIndex];
    final isFav = _favoriteKeys.contains(item.text.hashCode.toString());
    return Scaffold(
      backgroundColor:
          _isDark ? const Color(0xFF211E1A) : const Color(0xFFFDF8EF),
      body: SafeArea(
        child: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: _isDark
                                    ? const Color(0xFF2A211B)
                                    : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: const Color(0xFFEFE0CB)
                                        .withValues(alpha: _isDark ? 0.25 : 1)),
                                boxShadow: [
                                  BoxShadow(
                                      color: const Color(0xFF784614)
                                          .withValues(alpha: 0.09),
                                      blurRadius: 14,
                                      offset: const Offset(0, 5)),
                                ],
                              ),
                              child: const BackButton(color: Color(0xFFB84A12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // العنوان كامل بلا قص.
                              Text(
                                widget.title,
                                style: TextStyle(
                                  fontSize: 20,
                                  height: 1.2,
                                  fontWeight: FontWeight.w900,
                                  color: _isDark ? _peach : _ember,
                                ),
                              ),
                              // العنوان الفرعي يلتفّ كاملًا بلا قصّ.
                              Text(
                                l10n.adhkarReaderSubtitle,
                                maxLines: 2,
                                softWrap: true,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.4,
                                  color: _ink.withValues(alpha: 0.62),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 9),
                        _circleButton(
                          tooltip:
                              isFav ? l10n.mushafFavRemove : l10n.mushafFavAdd,
                          onTap: () => _toggleFavorite(item),
                          child: Icon(
                            isFav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 20,
                            color: isFav
                                ? Colors.redAccent
                                : const Color(0xFF8A5A34),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _sceneStrip(l10n),
                    const SizedBox(height: 13),
                    _progressCard(total),
                    const SizedBox(height: 13),
                    Expanded(
                      child: _finished
                          ? _finishedCard()
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _sideArrow(
                                  tooltip: l10n.adhkarPrevDhikr,
                                  icon: thalabBackChevron(context),
                                  enabled: _viewIndex > 0,
                                  onTap: () => _viewStep(-1),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: AnimatedSwitcher(
                                    duration: ThalabMotion.effective(
                                        context, ThalabMotion.entrance),
                                    switchInCurve: Curves.easeOutCubic,
                                    switchOutCurve: Curves.easeIn,
                                    transitionBuilder: (child, anim) =>
                                        FadeTransition(
                                      opacity: anim,
                                      child: SlideTransition(
                                        position: Tween<Offset>(
                                          begin: const Offset(0, 0.06),
                                          end: Offset.zero,
                                        ).animate(anim),
                                        child: child,
                                      ),
                                    ),
                                    child: KeyedSubtree(
                                      key: ValueKey('dhikr_$_viewIndex'),
                                      child:
                                          _dhikrCard(_viewIndex, item, total),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                _sideArrow(
                                  tooltip: l10n.adhkarNextDhikr,
                                  icon: thalabForwardChevron(context),
                                  enabled: _viewIndex < total - 1,
                                  onTap: () => _viewStep(1),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 14),
                    _actionRow(total),
                    // زر العودة يظهر فقط عند التنقّل بعيدًا عن
                    // الذكر الحالي غير المكتمل.
                    if (!_finished && !_viewingCurrent) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () =>
                            setState(() => _viewIndex = _doneCount),
                        icon: const Icon(Icons.my_location_rounded, size: 17),
                        label: Text(l10n.adhkarBackToCurrent,
                            style:
                                const TextStyle(fontWeight: FontWeight.w900)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFB84A12),
                          side: const BorderSide(color: Color(0xFFF2CF9F)),
                          backgroundColor: _isDark ? null : Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  /// زر دائري بمنطقة لمس ٤٨ حول دائرة ٤٢.
  Widget _circleButton({
    required String tooltip,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _isDark ? const Color(0xFF2A211B) : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: const Color(0xFFEFE0CB)
                          .withValues(alpha: _isDark ? 0.25 : 1)),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF784614).withValues(alpha: 0.07),
                        blurRadius: 12,
                        offset: const Offset(0, 4)),
                  ],
                ),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// شريط مشهد القسم مرسومًا داخل التطبيق، وعليه تحيته.
  Widget _sceneStrip(AppLocalizations l10n) {
    return Container(
      height: 104,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF785A14).withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AdhkarScene(categoryKey: widget.categoryKey),
          PositionedDirectional(
            start: 14,
            bottom: 11,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFAF0).withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _sceneGreeting(l10n),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF7A4410),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// تقدم الورد مضغوط في سطر واحد وشريط.
  Widget _progressCard(int total) {
    final l10n = AppLocalizations.of(context);
    final ratio = total == 0 ? 0.0 : (_doneCount / total).clamp(0.0, 1.0);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.adhkarItemOf(_viewIndex + 1, total),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: _ink.withValues(alpha: 0.78)),
              ),
            ),
            Text(
              '${(ratio * 100).round()}%',
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFB84A12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio),
            duration: ThalabMotion.effective(context, ThalabMotion.entrance),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => LinearProgressIndicator(
              value: v,
              minHeight: 7,
              backgroundColor: const Color(0xFFF1E4CF),
              valueColor: const AlwaysStoppedAnimation<Color>(_ember2),
            ),
          ),
        ),
      ],
    );
  }

  /// بطاقة الذكر المرنة: النص يتمرّر داخلها إن طال، وسطر المصدر ثابت
  /// تحتها وفيه الدوائر الثلاث فقط.
  Widget _dhikrCard(int i, DhikrItem item, int total) {
    final l10n = AppLocalizations.of(context);
    final paras = _paragraphs(item.text);
    return Semantics(
      button: true,
      label: l10n.adhkarCounterSemantic(
          i + 1, item.count - (_viewingCurrent ? _tap : 0), item.count),
      onTap: _tapCurrent,
      child: GestureDetector(
        onTap: _tapCurrent,
        child: Container(
          padding: const EdgeInsets.fromLTRB(15, 16, 15, 13),
          decoration: BoxDecoration(
            color: _isDark ? const Color(0xFF2A211B) : Colors.white,
            borderRadius: BorderRadius.circular(23),
            border: Border.all(
                color: const Color(0xFFF0E2CD)
                    .withValues(alpha: _isDark ? 0.22 : 1)),
            boxShadow: [
              BoxShadow(
                  color: const Color(0xFF784614).withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: constraints.maxHeight),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var p = 0; p < paras.length; p++) ...[
                                if (p > 0) _ornament(),
                                _paragraphText(paras[p], bold: p == 0),
                              ],
                              if (item.reference.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  item.reference,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _ink.withValues(alpha: 0.66),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.only(top: 11),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                        color: const Color(0xFFEAD9BD)
                            .withValues(alpha: _isDark ? 0.3 : 1)),
                  ),
                ),
                // سطر للمصدر بعرض البطاقة حتى لا تنكسر كلمته ولا
                // يفيض، وسطر تحته للاختصارات الثلاثة فقط.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _sourceBadge(item),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Spacer(),
                        // الاختصارات ثلاثة فقط: تصغير، تكبير، نسخ.
                        _shortcutCircle(
                          tooltip: l10n.adhkarFontDecrease,
                          onTap: () => _setFont(_font - 2),
                          child: const Text('A−',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF8A5A34))),
                        ),
                        _shortcutCircle(
                          tooltip: l10n.adhkarFontIncrease,
                          onTap: () => _setFont(_font + 2),
                          child: const Text('A+',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF8A5A34))),
                        ),
                        _shortcutCircle(
                          tooltip: l10n.adhkarCopyTooltip,
                          onTap: () => _copyItem(item),
                          copy: true,
                          child: const Icon(Icons.copy_rounded,
                              size: 16, color: Color(0xFFB84A12)),
                        ),
                      ],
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

  /// دائرة اختصار صغيرة ٣٨ بمنطقة لمس ٤٨ حولها.
  Widget _shortcutCircle({
    required String tooltip,
    required VoidCallback onTap,
    required Widget child,
    bool copy = false,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: copy
                        ? const [Color(0xFFFFF7EC), Color(0xFFFDEEDD)]
                        : const [Color(0xFFFFFDF8), Color(0xFFFDF3E2)],
                  ),
                  border: Border.all(
                      color: copy
                          ? const Color(0xFFF2CF9F)
                          : const Color(0xFFECD9BA)),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF784614).withValues(alpha: 0.10),
                        blurRadius: 8,
                        offset: const Offset(0, 3)),
                  ],
                ),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// شارة المصدر: الموثّق برقمه، وغير الموثّق يُقال صراحة بلا عزو مختلق.
  Widget _sourceBadge(DhikrItem item) {
    if (item.sourceStatus == DhikrSourceStatus.notApplicable) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final verified = item.hasVerifiedSource;
    final value = verified ? item.source : l10n.adhkarSourceUnverified;
    final label = '${l10n.adhkarSourceLabel}: $value';
    final ink = _isDark
        ? _peach
        : (verified ? const Color(0xFF5F7A45) : const Color(0xFFB84A12));
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: verified
                    ? const Color(0xFFEEF4E2)
                        .withValues(alpha: _isDark ? 0.25 : 1)
                    : _peach.withValues(alpha: _isDark ? 0.20 : 0.65),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                // يملأ المساحة المتاحة فيلتفّ نص المصدر بدل الفيض،
                // وتبقى كلمة «المصدر» وحدها بلا انكسار.
                mainAxisSize: MainAxisSize.max,
                children: [
                  Icon(
                      verified
                          ? Icons.verified_rounded
                          : Icons.help_outline_rounded,
                      size: 15,
                      color: verified
                          ? const Color(0xFF5F7A45)
                          : const Color(0xFFB84A12)),
                  const SizedBox(width: 6),
                  // «المصدر» كلمة واحدة على سطر واحد دائمًا،
                  // لا تنكسر أبدًا (إصلاح عيب الم/صد).
                  Text(
                    '${l10n.adhkarSourceLabel}:',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: ink,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      value,
                      maxLines: 2,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (item.count > 1) ...[
              const SizedBox(height: 5),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: _peach.withValues(alpha: _isDark ? 0.20 : 0.65),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    l10n.adhkarRepeatCount(item.count),
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFB84A12),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _paragraphText(String text, {bool bold = false}) {
    final isBasmala = text.startsWith('بِسْمِ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        text,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: GoogleFonts.amiri(
          fontSize: isBasmala ? _font * 0.9 : _font,
          height: 2.05,
          fontWeight: bold || isBasmala ? FontWeight.w700 : FontWeight.w400,
          color: isBasmala ? _gold : _ink,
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

  Widget _finishedCard() {
    final l10n = AppLocalizations.of(context);
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(30),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF2A211B) : Colors.white,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(
              color: const Color(0xFFF0E2CD)
                  .withValues(alpha: _isDark ? 0.22 : 1)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(-0.3, -0.4),
                  colors: [Color(0xFFF7C873), Color(0xFFE86A17)],
                ),
                boxShadow: [
                  BoxShadow(
                      color: Color(0x59E86A17),
                      blurRadius: 34,
                      offset: Offset(0, 16)),
                ],
              ),
              child: const Icon(Icons.check_rounded,
                  color: Colors.white, size: 50),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.adhkarFinishedWirdTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Color(0xFFB84A12),
                  fontSize: 24,
                  fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 9),
            Text(
              l10n.adhkarFinishedBody(widget.title),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  height: 1.9,
                  color: _ink.withValues(alpha: 0.78)),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _reset,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE86A17),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
                child: Text(l10n.adhkarRestartWird,
                    style: const TextStyle(
                        fontSize: 15.5, fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFB84A12),
                  side: const BorderSide(color: Color(0xFFEAD9BD)),
                  backgroundColor: _isDark ? null : Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
                child: Text(l10n.adhkarBackToHub,
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// منطقة العدّ بالمحاكاة: حلقة ٨٦ بجانبها العنوان والتلميح ولمحة التالي.
  Widget _actionRow(int total) {
    final l10n = AppLocalizations.of(context);
    final item = widget.items[_doneCount.clamp(0, total - 1)];
    final remaining = _finished ? 0 : item.count - _tap;
    final nextText = _doneCount < total - 1
        ? widget.items[_doneCount + 1].text.replaceAll(RegExp(r'(\\n|\n)'), ' ')
        : null;
    return Row(
      children: [
        Semantics(
          button: true,
          label: _finished
              ? l10n.adhkarFinishedTitle
              : l10n.adhkarCounterSemantic(
                  _doneCount + 1, remaining, item.count),
          onTap: _finished ? null : _tapCurrent,
          child: ExcludeSemantics(
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _finished ? null : _tapCurrent,
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (_, child) => Transform.scale(
                  scale: 1 + 0.04 * Curves.easeInOut.transform(_pulse.value),
                  child: child,
                ),
                child: SizedBox(
                  width: 86,
                  height: 86,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color:
                              _isDark ? const Color(0xFF2A211B) : Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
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
                          strokeWidth: 7,
                          backgroundColor: const Color(0xFFF1E4CF),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFD96A16)),
                        ),
                      ),
                      Center(
                        child: Text(
                          '$remaining',
                          style: const TextStyle(
                              color: Color(0xFFB84A12),
                              fontSize: 27,
                              fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _finished
                    ? l10n.adhkarFinishedTitle
                    : _viewingCurrent
                        ? l10n.adhkarTapToCount
                        : l10n.adhkarBackToCurrent,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 3),
              Text(
                item.count == 1
                    ? l10n.adhkarCountOnce
                    : l10n.adhkarRemainingLine(remaining, item.count),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    color: _ink.withValues(alpha: 0.62)),
              ),
              const SizedBox(height: 7),
              Text(
                nextText == null
                    ? l10n.adhkarLastInWird
                    : l10n.adhkarNextPeek(nextText.length > 34
                        ? '${nextText.substring(0, 34)}…'
                        : nextText),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11.5, color: _ink.withValues(alpha: 0.58)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// سهم جانبي بجانب بطاقة الذكر: ٣٤×٥٢ كما بالمحاكاة.
  Widget _sideArrow({
    required String tooltip,
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Align(
      alignment: Alignment.center,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        onTap: enabled ? onTap : null,
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? onTap : null,
            child: Container(
              width: 34,
              height: 52,
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF2A211B) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: const Color(0xFFEFE0CB)
                        .withValues(alpha: _isDark ? 0.22 : 1)),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF784614).withValues(alpha: 0.08),
                      blurRadius: 13,
                      offset: const Offset(0, 5)),
                ],
              ),
              child: Icon(icon,
                  size: 17,
                  color: const Color(0xFFA08B72)
                      .withValues(alpha: enabled ? 1 : 0.35)),
            ),
          ),
        ),
      ),
    );
  }
}
