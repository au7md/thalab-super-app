// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/transitions.dart';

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
import '../../core/error_log.dart';

/// قارئ الذكر بمحاكاة «قارئ الذكر المستقل» المعتمدة حرفيًا:
/// لا أسهم جانبية أبدًا، بطاقة ذكر بعرض الشاشة (هامش ١٤ وحشو
/// سخي) ونص عربي كبير يتمرّر داخلها، رأس مشهد متدرج فيه الرجوع
/// و«١ من ٦» وسطر حالة بعدد المُتمّ وشريط تقدم ونقاط موضع،
/// شارة مصدر بسطر واحد وتحتها سطر التكرار، أدوات A−/A+/نسخ
/// تعمل فعليًا، وعدّاد دائري كبير ١٢٨ أسفل البطاقة: الضغط يعدّ
/// باهتزاز خفيف، وعند الهدف يخضرّ بـ✓ وينتقل وحده بعد لحظة
/// لأول ذكر غير مُتمّ، وآخر ذكر يُظهر «تقبل الله». الضغط على
/// عدّاد ذكر مُتمّ يعيد عدّه من الصفر، والعدّ محفوظ لكل ذكر
/// عند التنقل ذهابًا وإيابًا. السابق/التالي صف نحيف أسفل
/// الشاشة، و«عودة للذكر الحالي» زر عائم يظهر فقط عند التصفح
/// بعيدًا عن أول ذكر غير مُتمّ (ويذكر رقمه)، وبعد إتمام الكل
/// يتحول لإعادة الأذكار من البداية. «إنهاء الأذكار» في الأخير
/// يرجع لأي ذكر غير مُتمّ بدل الإنهاء الكاذب.
class AdhkarReaderScreen extends StatefulWidget {
  final String title;
  final String categoryKey;
  final List<DhikrItem> items;
  final Color accent;

  /// ذكر بعينه يُفتح عليه القارئ (نتيجة بحث شامل مثلًا) بدل
  /// أول ذكر لم يُتمّ.
  final int? initialIndex;

  const AdhkarReaderScreen({
    super.key,
    required this.title,
    required this.categoryKey,
    required this.items,
    required this.accent,
    this.initialIndex,
  });

  @override
  State<AdhkarReaderScreen> createState() => _AdhkarReaderScreenState();
}

class _AdhkarReaderScreenState extends State<AdhkarReaderScreen> {
  static const Color _gold = Color(0xFFD59A2A);
  static const Color _peach = Color(0xFFFFE3CC);
  static const Color _green = Color(0xFF176B5B);
  static const String _fontPrefsKey = 'adhkar_font_size';
  static const double _fontMin = 19;
  static const double _fontMax = 31;
  static const double _fontDefault = 24;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _ink => _isDark ? ThalabPalette.nightText : const Color(0xFF33261A);

  bool _loaded = false;
  String _loadedDateKey = '';
  Set<String> _favoriteKeys = {};

  /// عدّ كل ذكر على حدة (لا بادئة تسلسلية): التنقل ذهابًا
  /// وإيابًا لا يضيّع عدًّا، وإتمام ذكر خارج الترتيب يبقى.
  List<int> _counts = const [];
  double _font = _fontDefault;
  int _viewIndex = 0;

  /// لحظة الانتقال التلقائي بعد إتمام ذكر: العدّاد يقف خلالها
  /// حتى لا تُحسب ضغطة زائدة على الذكر التالي.
  bool _advancing = false;
  Timer? _advanceTimer;
  bool _counterPressed = false;

  String get _dateKey {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  String get _storeKey => 'adhkar_v2_${widget.categoryKey}_$_dateKey';

  /// عدّات اليوم لكل ذكر بمفتاح واحد لكل قسم (التاريخ داخل
  /// القيمة) فلا تتراكم مفاتيح مؤرخة، وبمفتاح نص الذكر حتى
  /// لا تختلّ المفضلة لو تغيّرت قائمتها في اليوم نفسه.
  String get _countsKey => 'adhkar_counts_v1_${widget.categoryKey}';

  int get _total => widget.items.length;
  int get _completedCount => _counts
      .asMap()
      .entries
      .where((e) => e.value >= widget.items[e.key].count)
      .length;

  /// أول ذكر لم يُتمّ بعد — «الذكر الحالي» الذي يعود إليه الزر
  /// العائم وينتقل إليه العدّاد بعد كل إتمام. ‎-١‎ يعني الكل تمّ.
  int get _firstIncomplete {
    for (var i = 0; i < _total; i++) {
      if (_counts[i] < widget.items[i].count) return i;
    }
    return -1;
  }

  bool get _finished => _loaded && _total > 0 && _firstIncomplete == -1;
  bool get _viewDone =>
      _total > 0 && _counts[_viewIndex] >= widget.items[_viewIndex].count;

  @override
  void initState() {
    super.initState();
    _counts = List<int>.filled(_total, 0);
    _load();
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    // دخول مباشر (بحث شامل مثلًا) يرحّل تقدّم الشاشة القديمة أيضًا.
    await AdhkarProgress.migrateLegacyDailyProgress(
      p,
      itemsByCategory: {widget.categoryKey: widget.items},
    );
    // هجرة مفضلة hashCode القديمة إلى مفاتيح ثابتة قبل القراءة؛
    // العناصر غير المعروفة تبقى كما هي (انظر migrateFavoriteKeys).
    final favs = (await AdhkarProgress.migrateFavoriteKeys(
      p,
      knownTexts: widget.items.map((i) => i.text),
    )).toSet();
    final counts = List<int>.filled(_total, 0);
    final saved = p.getString(_countsKey) ?? '';
    final sep = saved.indexOf('|');
    if (sep > 0 && saved.substring(0, sep) == _dateKey) {
      final byHash = <String, int>{};
      for (final part in saved.substring(sep + 1).split(',')) {
        final kv = part.split(':');
        if (kv.length == 2) {
          final v = int.tryParse(kv[1]);
          if (v != null) byHash[kv[0]] = v;
        }
      }
      for (var i = 0; i < _total; i++) {
        // عدّات اليوم المحفوظة بالمفتاح القديم تُقرأ أيضًا؛
        // الحفظ التالي يكتب المفتاح الثابت وحده.
        final v =
            byHash[AdhkarProgress.stableDhikrKey(widget.items[i].text)] ??
            byHash[AdhkarProgress.legacyDhikrKey(widget.items[i].text)] ??
            0;
        counts[i] = v.clamp(0, widget.items[i].count);
      }
    } else {
      // بلا عدّات محفوظة: تقدّم القارئ القديم بادئة مكتملة
      // بالترتيب، تُزرع كما هي حتى لا يضيع ورد اليوم.
      final done = (p.getInt(_storeKey) ?? 0).clamp(0, _total);
      for (var i = 0; i < done; i++) {
        counts[i] = widget.items[i].count;
      }
    }
    if (!mounted) return;
    setState(() {
      _loadedDateKey = _dateKey;
      _counts = counts;
      final cur = _firstIncomplete;
      _viewIndex =
          widget.initialIndex?.clamp(0, _total - 1) ??
          (cur == -1 ? _total - 1 : cur);
      _favoriteKeys = favs;
      _font = (p.getDouble(_fontPrefsKey) ?? _fontDefault).clamp(
        _fontMin,
        _fontMax,
      );
      _loaded = true;
    });
  }

  /// حفظ موحّد: عدّات كل ذكر، وعدد المُتمّ في مفتاح القسم
  /// اليومي الذي يقرأه مركز الأذكار وبانر رفيق وعادة الأذكار.
  Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    final encoded = [
      for (var i = 0; i < _total; i++)
        if (_counts[i] > 0)
          '${AdhkarProgress.stableDhikrKey(widget.items[i].text)}:${_counts[i]}',
    ].join(',');
    await p.setString(_countsKey, '$_dateKey|$encoded');
    await AdhkarProgress.recordCategoryDone(
      p,
      categoryKey: widget.categoryKey,
      doneCount: _completedCount,
    );
  }

  /// المفضلة في مفتاح التفضيلات نفسه (`adhkar_favorites`)
  /// وبمفتاح ثابت حتمي؛ إلغاء المفضلة يزيل الصيغتين معًا حتى
  /// لا «تعود» من بقية قديمة لم تُرحَّل بعد.
  Future<void> _toggleFavorite(DhikrItem item) async {
    Haptics.selectionClick();
    final id = AdhkarProgress.stableDhikrKey(item.text);
    final legacyId = AdhkarProgress.legacyDhikrKey(item.text);
    setState(() {
      if (_favoriteKeys.contains(id) || _favoriteKeys.contains(legacyId)) {
        _favoriteKeys.remove(id);
        _favoriteKeys.remove(legacyId);
      } else {
        _favoriteKeys.add(id);
      }
    });
    final p = await SharedPreferences.getInstance();
    await p.setStringList(
      AdhkarProgress.favoritesPrefsKey,
      _favoriteKeys.toList(),
    );
  }

  /// نسخ الذكر مع مصدره فعليًا، ورسالة صادقة لو النسخ غير متاح.
  Future<void> _copyItem(DhikrItem item) async {
    final l10n = AppLocalizations.of(context);
    final source = item.hasVerifiedSource
        ? item.source
        : item.sourceStatus == DhikrSourceStatus.notApplicable
        ? ''
        : l10n.adhkarSourceUnverified;
    final text = _paragraphs(item.text).join('\n');
    final payload = source.isEmpty ? text : '$text\n($source)';
    var ok = true;
    try {
      await Clipboard.setData(ClipboardData(text: payload));
    } catch (e) {
      ErrorLog.instance.record(
        'adhkar: clipboard copy failed',
        StackTrace.current,
        kind: 'adhkar',
        where: 'adhkar:copy-clipboard',
        errorType: '${e.runtimeType}',
      );
      ok = false;
    }
    if (!mounted) return;
    _toast(ok ? l10n.adhkarCopied : l10n.adhkarCopyFailed);
  }

  void _toast(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFFFBF6EC),
          ),
        ),
        duration: const Duration(milliseconds: 2200),
        // حبة عائمة فوق صف السابق/التالي حتى لا تحجبه أبدًا.
        behavior: SnackBarBehavior.floating,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        margin: const EdgeInsets.fromLTRB(24, 0, 24, 72),
        backgroundColor: const Color(0xFF2B2118),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
    );
  }

  Future<void> _setFont(double v) async {
    setState(() => _font = v.clamp(_fontMin, _fontMax));
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_fontPrefsKey, _font);
  }

  bool _dayRolledOver() {
    if (_loaded && _loadedDateKey != _dateKey) {
      // عبور منتصف الليل والشاشة مفتوحة: أعد التحميل ليوم
      // جديد بدل كتابة عدّ الأمس تحت مفتاح اليوم.
      _advanceTimer?.cancel();
      _advancing = false;
      _loaded = false;
      _load();
      return true;
    }
    return false;
  }

  void _goTo(int index) {
    // تنقّل يدوي يلغي انتقالًا تلقائيًا معلّقًا حتى لا يقفز
    // بالمستخدم بعيدًا عمّا اختاره بنفسه.
    _advanceTimer?.cancel();
    _advancing = false;
    final next = index.clamp(0, _total - 1);
    if (next == _viewIndex) {
      setState(() {});
      return;
    }
    Haptics.selectionClick();
    setState(() {
      _viewIndex = next;
    });
  }

  void _tapCounter() {
    if (_dayRolledOver() || _advancing || _total == 0) return;
    final l10n = AppLocalizations.of(context);
    final item = widget.items[_viewIndex];
    if (_counts[_viewIndex] >= item.count) {
      // الضغط على عدّاد ذكر مُتمّ يعيد عدّه من الصفر.
      Haptics.selectionClick();
      setState(() => _counts[_viewIndex] = 0);
      _persist();
      _toast(l10n.adhkarRecountStarted);
      return;
    }
    Haptics.selectionClick();
    var completed = false;
    setState(() {
      _counts[_viewIndex]++;
      completed = _counts[_viewIndex] >= item.count;
    });
    _persist();
    if (!completed) return;
    Haptics.lightImpact();
    _toast(l10n.adhkarItemDone(_viewIndex + 1));
    // يبقى العدّاد أخضر بـ✓ لحظة، ثم ينتقل وحده لأول ذكر
    // غير مُتمّ؛ وآخر ذكر يُظهر حالة «تقبل الله».
    _advancing = true;
    _advanceTimer?.cancel();
    _advanceTimer = Timer(const Duration(milliseconds: 950), () {
      if (!mounted) return;
      _advancing = false;
      final cur = _firstIncomplete;
      if (cur == -1) {
        setState(() {});
        _toast(l10n.adhkarCompletedAll(widget.title));
      } else {
        setState(() => _viewIndex = cur);
      }
    });
  }

  void _nextOrFinish() {
    if (_viewIndex < _total - 1) {
      _goTo(_viewIndex + 1);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final cur = _firstIncomplete;
    if (cur == -1) {
      _toast(l10n.adhkarCompletedAll(widget.title));
    } else {
      // «إنهاء الأذكار» لا يكذب: بقي ذكر غير مُتمّ فنرجع إليه.
      _goTo(cur);
      _toast(l10n.adhkarStillIncomplete);
    }
  }

  void _returnPillTap() {
    if (_dayRolledOver()) return;
    if (_finished) {
      // بعد إتمام الكل يتحول الزر العائم لإعادة من البداية.
      Haptics.selectionClick();
      setState(() {
        _counts = List<int>.filled(_total, 0);
        _viewIndex = 0;
      });
      _persist();
      _toast(AppLocalizations.of(context).adhkarRecountStarted);
      return;
    }
    _goTo(_firstIncomplete);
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
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : _total == 0
            ? _emptyState(l10n)
            : Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _sceneHeader(l10n),
                        const SizedBox(height: 12),
                        // البطاقة بعرض الشاشة كاملًا (هامش ١٤):
                        // لا أسهم جانبية تزاحمها من أي جانب.
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: ThalabMotion.effective(
                              context,
                              const Duration(milliseconds: 350),
                            ),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeIn,
                            transitionBuilder: (child, anim) => FadeTransition(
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
                              child: _dhikrCard(l10n),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _counterZone(l10n),
                        const SizedBox(height: 10),
                        _prevNextRow(l10n),
                      ],
                    ),
                  ),
                  // زر عائم فوق العدّاد: لا يزاحم البطاقة ولا
                  // يغيّر ارتفاع أي عنصر عند ظهوره واختفائه.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 170,
                    child: Center(child: _returnPill(l10n)),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _emptyState(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BackButton(color: Color(0xFFB84A12)),
          Expanded(
            child: Center(
              child: Text(
                l10n.adhkarFavoritesEmpty,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.9,
                  color: _ink.withValues(alpha: 0.78),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// رأس مشهد القسم: مشهده المرسوم تحت تدرج، فيه الرجوع
  /// والعنوان و«١ من ٦»، وسطر حالة بعدد المُتمّ، وشريط تقدم
  /// يعكس المُتمّ فعلًا، ونقاط موضع لكل ذكر.
  Widget _sceneHeader(AppLocalizations l10n) {
    final ratio = _total == 0
        ? 0.0
        : (_completedCount / _total).clamp(0.0, 1.0);
    return Container(
      key: const ValueKey('adhkar_scene_header'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            // ليلًا ظل أسود هادئ لا توهّج برتقالي.
            color: _isDark
                ? Colors.black.withValues(alpha: 0.36)
                : const Color(0xFFD96A1E).withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(child: AdhkarScene(categoryKey: widget.categoryKey)),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    widget.accent.withValues(alpha: _isDark ? 0.22 : 0.30),
                    (_isDark
                            ? ThalabPalette.warmBrown
                            : const Color(0xFFD96A1E))
                        .withValues(alpha: _isDark ? 0.55 : 0.72),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    // المساحة المحجوزة 48 أصلًا، لكن حاوية 34 كانت
                    // تضغط هدف لمس BackButton إليها. الشكل 34 كما
                    // هو، والزر الشفاف فوقه بكامل 48.
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                          const BackButton(color: Colors.white),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ThalabHero(
                        tag: 'adhkar-title-${widget.categoryKey}',
                        child: Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            shadows: [
                              Shadow(color: Color(0x66000000), blurRadius: 6),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Container(
                      key: const ValueKey('adhkar_position_pill'),
                      constraints: const BoxConstraints(minWidth: 64),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.adhkarPositionPill(_viewIndex + 1, _total),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _finished
                      ? l10n.adhkarCompletedAll(widget.title)
                      : l10n.adhkarStatusDone(_completedCount, _total),
                  key: const ValueKey('adhkar_status_line'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.95),
                    shadows: const [
                      Shadow(color: Color(0x66000000), blurRadius: 5),
                    ],
                  ),
                ),
                const SizedBox(height: 11),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: ratio),
                    duration: ThalabMotion.effective(
                      context,
                      const Duration(milliseconds: 450),
                    ),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      key: const ValueKey('adhkar_progress_bar'),
                      value: v,
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: 0.35),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                _positionDots(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// نقاط الموضع: المُتمّ أبيض، والحالي المعروض قرصًا أعرض،
  /// والباقي شفاف. الأقسام الطويلة (المفضلة/الأسماء) تنكمش
  /// نقاطها لشرائح مرنة حتى لا تفيض أبدًا.
  Widget _positionDots() {
    final duration = ThalabMotion.effective(
      context,
      const Duration(milliseconds: 300),
    );
    Color colorOf(int i) =>
        (i == _viewIndex || _counts[i] >= widget.items[i].count)
        ? Colors.white
        : Colors.white.withValues(alpha: 0.4);
    if (_total > 30) {
      return Row(
        key: const ValueKey('adhkar_position_dots'),
        children: [
          for (var i = 0; i < _total; i++)
            Expanded(
              child: AnimatedContainer(
                duration: duration,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: colorOf(i),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
        ],
      );
    }
    return Row(
      key: const ValueKey('adhkar_position_dots'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < _total; i++)
          AnimatedContainer(
            duration: duration,
            width: i == _viewIndex ? 20 : 7,
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: colorOf(i),
              borderRadius: BorderRadius.circular(99),
              boxShadow: i == _viewIndex
                  ? [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.35),
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
          ),
      ],
    );
  }

  /// بطاقة الذكر كاملة العرض: نص كبير متمركز يتمرّر داخلها إن
  /// طال، ثم شارة المصدر وسطر التكرار وأدوات الخط والنسخ.
  Widget _dhikrCard(AppLocalizations l10n) {
    final item = widget.items[_viewIndex];
    final paras = _paragraphs(item.text);
    final isFav = AdhkarProgress.isFavoriteKey(_favoriteKeys, item.text);
    // السور الثلاث: كل سورة بطاقة مستقلة وحدها بالسحب،
    // لا صفحات داخل بطاقة واحدة جامعة.
    if (_isThreeSurahs(item, paras)) {
      return _ThreeSurahCards(
        key: ValueKey('three-surahs-$_viewIndex'),
        paragraphs: paras,
        fontSize: _font,
        ink: _ink,
        gold: _gold,
        isDark: _isDark,
        repeatCount: item.count,
        sourceBadge: _sourceBadge(l10n, item),
        favoriteButton: _favoriteButton(l10n, item, isFav),
        onPageChanged: (_) {},
      );
    }
    return Container(
      key: const ValueKey('adhkar_card'),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
      decoration: BoxDecoration(
        color: _isDark ? ThalabPalette.nightSoft : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFEEE2CB).withValues(alpha: _isDark ? 0.10 : 1),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF785014).withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    key: const ValueKey('adhkar_card_scroll'),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Center(
                        child: Padding(
                          // مساحة علوية لقلب المفضلة في الركن حتى
                          // لا يغطي أول سطر من ذكر طويل.
                          padding: const EdgeInsets.fromLTRB(0, 30, 0, 8),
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
              const SizedBox(height: 16),
              _sourceBadge(l10n, item),
              const SizedBox(height: 10),
              Text(
                l10n.adhkarRepeatLine(item.count),
                key: const ValueKey('adhkar_repeat_line'),
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: _isDark
                      ? _peach.withValues(alpha: 0.8)
                      : const Color(0xFF8A7557),
                ),
              ),
            ],
          ),
          PositionedDirectional(
            top: -8,
            start: -8,
            child: _favoriteButton(l10n, item, isFav),
          ),
        ],
      ),
    );
  }

  Widget _favoriteButton(AppLocalizations l10n, DhikrItem item, bool isFav) {
    final tooltip = isFav ? l10n.mushafFavRemove : l10n.mushafFavAdd;
    return Semantics(
      button: true,
      label: tooltip,
      onTap: () => _toggleFavorite(item),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _toggleFavorite(item),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _isDark
                      ? ThalabPalette.nightCard
                      : const Color(0xFFFFF7EC),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFF2CF9F)
                        .withValues(alpha: _isDark ? 0.35 : 1),
                  ),
                ),
                child: Icon(
                  isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 18,
                  color: isFav ? Colors.redAccent : const Color(0xFF8A5A34),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// منطقة العدّ أسفل البطاقة: دائرة العدّ يمينًا (٩٦) وكبسولة
  /// أدوات أفقية بجانبها (تكبير/تصغير/نسخ) — البطاقة فوقهما
  /// أكبر، وبلا أدوات داخلها.
  Widget _counterZone(AppLocalizations l10n) {
    final item = widget.items[_viewIndex];
    return Row(
      key: const ValueKey('adhkar_counter_zone'),
      children: [
        _counter(l10n),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            key: const ValueKey('adhkar_tools_capsule'),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            decoration: BoxDecoration(
              color: _isDark ? ThalabPalette.nightSoft : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFF0DDC4)
                    .withValues(alpha: _isDark ? 0.35 : 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF785014).withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                _capsuleSegment(
                  tooltip: l10n.adhkarFontIncrease,
                  label: l10n.adhkarToolIncrease,
                  enabled: _font < _fontMax,
                  onTap: () => _setFont(_font + 2),
                  glyph: const Text('A+'),
                ),
                _capsuleDivider(),
                _capsuleSegment(
                  tooltip: l10n.adhkarFontDecrease,
                  label: l10n.adhkarToolDecrease,
                  enabled: _font > _fontMin,
                  onTap: () => _setFont(_font - 2),
                  glyph: const Text('A−'),
                ),
                _capsuleDivider(),
                _capsuleSegment(
                  tooltip: l10n.adhkarCopyTooltip,
                  label: l10n.adhkarToolCopy,
                  enabled: true,
                  onTap: () => _copyItem(item),
                  glyph: const Icon(Icons.copy_rounded, size: 15),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _capsuleDivider() {
    return Container(
      width: 1,
      height: 34,
      color: const Color(0xFFF3E5CD).withValues(alpha: _isDark ? 0.35 : 1),
    );
  }

  /// مقطع في كبسولة الأدوات: رمز صغير واسم تحته، وهدف لمس
  /// ٤٨ كامل رغم صغر الشكل، ويخفت عند حدّي حجم الخط.
  Widget _capsuleSegment({
    required String tooltip,
    required String label,
    required bool enabled,
    required VoidCallback onTap,
    required Widget glyph,
  }) {
    final ink = _isDark ? _peach : const Color(0xFF7A5A38);
    return Expanded(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        onTap: enabled ? onTap : null,
        child: Tooltip(
          message: tooltip,
          child: Opacity(
            opacity: enabled ? 1 : 0.35,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: enabled ? onTap : null,
              child: SizedBox(
                height: 48,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    DefaultTextStyle(
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                      child: IconTheme(
                        data: IconThemeData(color: ink),
                        child: glyph,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// شارة المصدر: سطر واحد لا ينكسر أبدًا (تصغر لتناسب بدل
  /// الالتفاف)، الموثّق برقمه وغير الموثّق يُقال صراحة.
  Widget _sourceBadge(AppLocalizations l10n, DhikrItem item) {
    if (item.sourceStatus == DhikrSourceStatus.notApplicable) {
      return const SizedBox.shrink();
    }
    final verified = item.hasVerifiedSource;
    final value = verified ? item.source : l10n.adhkarSourceUnverified;
    final label = '${l10n.adhkarSourceLabel}: $value';
    final ink = _isDark
        ? _peach
        : (verified ? _green : const Color(0xFFB84A12));
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Center(
          child: Container(
            key: const ValueKey('adhkar_source_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
            decoration: BoxDecoration(
              color: verified
                  ? const Color(0xFFEAF3EE)
                        .withValues(alpha: _isDark ? 0.25 : 1)
                  : _peach.withValues(alpha: _isDark ? 0.20 : 0.65),
              borderRadius: BorderRadius.circular(999),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    verified
                        ? Icons.verified_rounded
                        : Icons.help_outline_rounded,
                    size: 15,
                    color: ink,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${l10n.adhkarSourceLabel}:',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    value,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: ink,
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

  Widget _paragraphText(String text, {bool bold = false}) {
    final isBasmala = text.startsWith('بِسْمِ');
    return Text(
      text,
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
      style: GoogleFonts.amiri(
        fontSize: isBasmala ? _font * 0.9 : _font,
        height: 2.1,
        fontWeight: bold || isBasmala ? FontWeight.w700 : FontWeight.w400,
        color: isBasmala ? _gold : _ink,
      ),
    );
  }

  /// ذكر السور الثلاث (الإخلاص ثم الفلق ثم الناس) بفقراته
  /// الثلاث المنفصلة أصلًا في البيانات: يُعرض سورةً سورة.
  bool _isThreeSurahs(DhikrItem item, List<String> paras) =>
      paras.length == 3 &&
      item.text.contains('قُلْ هُوَ اللَّهُ أَحَدٌ') &&
      item.text.contains('الْفَلَقِ') &&
      item.text.contains('النَّاسِ');

  Widget _ornament() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Container(height: 1, color: _ink.withValues(alpha: 0.2)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '✦',
              style: TextStyle(
                color: _ink.withValues(alpha: 0.5),
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Container(height: 1, color: _ink.withValues(alpha: 0.2)),
          ),
        ],
      ),
    );
  }

  /// العدّاد الدائري ٩٦ يمين منطقة العدّ أسفل البطاقة: الضغط يعدّ، وعند
  /// الهدف يخضرّ بـ✓، والضغط عليه مُتمًّا يعيد العدّ من الصفر.
  Widget _counter(AppLocalizations l10n) {
    final item = widget.items[_viewIndex];
    final count = _counts[_viewIndex];
    final done = _viewDone;
    final remaining = item.count - count;
    return Semantics(
      button: true,
      label: done
          ? l10n.adhkarCounterDoneLine
          : l10n.adhkarCounterSemantic(_viewIndex + 1, remaining, item.count),
      onTap: _tapCounter,
      child: ExcludeSemantics(
        child: GestureDetector(
          key: const ValueKey('adhkar_counter'),
          onTap: _tapCounter,
          onTapDown: (_) => setState(() => _counterPressed = true),
          onTapUp: (_) => setState(() => _counterPressed = false),
          onTapCancel: () => setState(() => _counterPressed = false),
          child: AnimatedScale(
            scale: _counterPressed ? 0.93 : 1,
            duration: ThalabMotion.effective(
              context,
              const Duration(milliseconds: 80),
            ),
            child: SizedBox(
              width: 96,
              height: 96,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  Positioned(
                    left: -6,
                    top: -6,
                    right: -6,
                    bottom: -6,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          width: 3,
                          color:
                              (done
                                      ? _green
                                      : ThalabPalette.readable(
                                          context,
                                          ThalabPalette.accent(context),
                                        ))
                                  .withValues(alpha: 0.28),
                        ),
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: ThalabMotion.effective(
                      context,
                      const Duration(milliseconds: 300),
                    ),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(-0.3, -0.4),
                        colors: done
                            ? const [Color(0xFF2E9B7E), _green]
                            : const [Color(0xFFF59A4E), Color(0xFFE86A17)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (done
                                      ? _green
                                      : ThalabPalette.readable(
                                          context,
                                          ThalabPalette.accent(context),
                                        ))
                                  .withValues(alpha: 0.38),
                          blurRadius: 26,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (done)
                          const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 32,
                          )
                        else
                          Text(
                            '$count',
                            key: const ValueKey('adhkar_counter_number'),
                            style: const TextStyle(
                              fontSize: 30,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            done
                                ? l10n.adhkarCounterDoneLine
                                : l10n.adhkarCounterOfLine(item.count),
                            key: const ValueKey('adhkar_counter_sub'),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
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
    );
  }

  /// «عودة للذكر الحالي» العائم: يظهر فقط لو تصفحت ذكرًا غير
  /// أول ذكر لم تُتمّه (ويذكر رقمه)، ويختفي وأنت على الحالي،
  /// وبعد إتمام الكل يصير «إعادة الأذكار من البداية».
  Widget _returnPill(AppLocalizations l10n) {
    final cur = _firstIncomplete;
    final show = _finished || (cur != -1 && cur != _viewIndex);
    final label = _finished
        ? l10n.adhkarRestartAll
        : l10n.adhkarReturnToCurrentAt(
            (cur == -1 ? _viewIndex : cur) + 1,
            _total,
          );
    return AnimatedOpacity(
      key: const ValueKey('adhkar_return_pill_opacity'),
      opacity: show ? 1 : 0,
      duration: ThalabMotion.effective(
        context,
        const Duration(milliseconds: 300),
      ),
      child: AnimatedSlide(
        offset: show ? Offset.zero : const Offset(0, 0.25),
        duration: ThalabMotion.effective(
          context,
          const Duration(milliseconds: 300),
        ),
        child: IgnorePointer(
          ignoring: !show,
          child: ExcludeSemantics(
            excluding: !show,
            child: Semantics(
              button: true,
              label: label,
              onTap: _returnPillTap,
              child: Material(
                color: _green,
                borderRadius: BorderRadius.circular(999),
                elevation: 8,
                shadowColor: _green.withValues(alpha: 0.4),
                child: InkWell(
                  key: const ValueKey('adhkar_return_pill'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: _returnPillTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _finished ? Icons.replay_rounded : Icons.undo_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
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
    );
  }

  /// السابق/التالي صف نحيف أسفل الشاشة بعرض كامل لا يضغط
  /// البطاقة؛ وفي الأخير يصير التالي «إنهاء الأذكار».
  Widget _prevNextRow(AppLocalizations l10n) {
    final isLast = _viewIndex == _total - 1;
    return Row(
      children: [
        Expanded(
          child: _navButton(
            label: l10n.adhkarPrevDhikr,
            icon: thalabBackChevron(context),
            iconFirst: true,
            enabled: _viewIndex > 0,
            primary: false,
            onTap: () => _goTo(_viewIndex - 1),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _navButton(
            label: isLast ? l10n.adhkarFinish : l10n.adhkarNextDhikr,
            icon: isLast ? Icons.check_rounded : thalabForwardChevron(context),
            iconFirst: false,
            enabled: true,
            primary: true,
            onTap: _nextOrFinish,
          ),
        ),
      ],
    );
  }

  Widget _navButton({
    required String label,
    required IconData icon,
    required bool iconFirst,
    required bool enabled,
    required bool primary,
    required VoidCallback onTap,
  }) {
    final bg = primary
        ? const Color(0xFF2B2118)
        : (_isDark ? ThalabPalette.nightSoft : Colors.white);
    final fg = primary
        ? const Color(0xFFFBF6EC)
        : (_isDark ? _peach : const Color(0xFF5C4B36));
    final glyph = Icon(icon, size: 17, color: fg);
    final text = Flexible(
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: enabled ? onTap : null,
      child: Tooltip(
        message: label,
        child: Opacity(
          opacity: enabled ? 1 : 0.35,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: enabled ? onTap : null,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: primary
                      ? const Color(0xFF2B2118)
                      : const Color(0xFFE7D9BE)
                            .withValues(alpha: _isDark ? 0.35 : 1),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: iconFirst
                    ? [glyph, const SizedBox(width: 5), text]
                    : [text, const SizedBox(width: 5), glyph],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// السور الثلاث بطاقات مستقلة: الإخلاص بطاقتها وحدها، ثم
/// الفلق بطاقتها، ثم الناس بطاقتها — سحب أفقي بين البطاقات
/// ونقاط موضع تحتها، بلا بطاقة جامعة ولا تبويبات أسماء.
/// المصدر والتكرار داخل كل بطاقة؛ كل تكرار للثلاث معًا.
class _ThreeSurahCards extends StatefulWidget {
  final List<String> paragraphs;
  final double fontSize;
  final Color ink;
  final Color gold;
  final bool isDark;
  final int repeatCount;
  final Widget sourceBadge;
  final Widget favoriteButton;
  final ValueChanged<int> onPageChanged;

  const _ThreeSurahCards({
    super.key,
    required this.paragraphs,
    required this.fontSize,
    required this.ink,
    required this.gold,
    required this.isDark,
    required this.repeatCount,
    required this.sourceBadge,
    required this.favoriteButton,
    required this.onPageChanged,
  });

  @override
  State<_ThreeSurahCards> createState() => _ThreeSurahCardsState();
}

class _ThreeSurahCardsState extends State<_ThreeSurahCards> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final names = [
      l10n.adhkarSurahIkhlas,
      l10n.adhkarSurahFalaq,
      l10n.adhkarSurahNas,
    ];
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            key: const ValueKey('adhkar_surah_cards'),
            controller: _controller,
            itemCount: widget.paragraphs.length,
            onPageChanged: (index) {
              setState(() => _page = index);
              widget.onPageChanged(index);
            },
            itemBuilder: (context, index) => _surahCard(l10n, index, names),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < names.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: _page == i ? 18 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: _page == i
                      ? ThalabPalette.orange
                      : widget.ink.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// بطاقة سورة واحدة كاملة: نصها وحده، وشارة مصدرها وسطر
  /// تكرارها باسمها، وقلب المفضلة في ركنها.
  Widget _surahCard(AppLocalizations l10n, int index, List<String> names) {
    final text = widget.paragraphs[index];
    final colon = text.indexOf(':');
    final basmala = colon > 0 ? text.substring(0, colon).trim() : '';
    final body = colon > 0 ? text.substring(colon + 1).trim() : text;
    return Container(
      key: ValueKey('adhkar_surah_card_$index'),
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
      decoration: BoxDecoration(
        color: widget.isDark ? ThalabPalette.nightSoft : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFEEE2CB)
              .withValues(alpha: widget.isDark ? 0.10 : 1),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF785014).withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(0, 30, 0, 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (basmala.isNotEmpty)
                                Text(
                                  basmala,
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.rtl,
                                  style: GoogleFonts.amiri(
                                    fontSize: widget.fontSize * 0.9,
                                    height: 2.0,
                                    fontWeight: FontWeight.w700,
                                    color: widget.gold,
                                  ),
                                ),
                              Text(
                                body,
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.rtl,
                                style: GoogleFonts.amiri(
                                  fontSize: widget.fontSize,
                                  height: 2.1,
                                  fontWeight: FontWeight.w700,
                                  color: widget.ink,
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
              widget.sourceBadge,
              const SizedBox(height: 10),
              Text(
                '${l10n.adhkarRepeatLine(widget.repeatCount)} · '
                '${names[index]}',
                key: const ValueKey('adhkar_repeat_line'),
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: widget.isDark
                      ? const Color(0xFFFFE3CC).withValues(alpha: 0.8)
                      : const Color(0xFF8A7557),
                ),
              ),
            ],
          ),
          PositionedDirectional(
            top: -8,
            start: -8,
            child: widget.favoriteButton,
          ),
        ],
      ),
    );
  }
}
