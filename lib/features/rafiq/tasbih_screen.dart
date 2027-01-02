import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/motion.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/tasbih_stats.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

/// السبحة بمحاكاة v2 المعتمدة: بطاقة ذكر بسهمين ونقاط ومعنى، دائرة
/// خرز 272، وشريط اختصارات واحد منظم (إعادة/الهدف/ذكر جديد/أذكاري)
/// كل خلية بأيقونة واسم ووصف. دائرة الخرز الحالية كما هي باعتماد
/// أحمد. وضع العدّ حقيقي: نقر مسموع/اهتزاز محسوس/صامت من كبسولة فوق.
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen>
    with SingleTickerProviderStateMixin {
  int _count = 0;
  int _target = 33;
  bool _openTarget = false;
  bool _repeatRounds = false;
  bool _autoNext = false;
  int _rounds = 0;
  int _lifetime = 0;
  int _today = 0;
  int _selected = 0;
  int _sessionRound = 1;
  int _feel = 1; // 0 نقر، 1 اهتزاز، 2 صامت
  bool _loaded = false;
  String _loadedDayKey = '';
  late final AnimationController _beadAnim;
  List<TasbihPhrase> _phrases = [..._defaults];
  final Set<String> _customTexts = {};

  static const _defaults = <TasbihPhrase>[
    TasbihPhrase(text: 'سُبْحَانَ اللَّهِ', target: 33),
    TasbihPhrase(text: 'الْحَمْدُ لِلَّهِ', target: 33),
    TasbihPhrase(text: 'اللَّهُ أَكْبَرُ', target: 34),
    TasbihPhrase(
      text: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
      target: 100,
    ),
    TasbihPhrase(
      text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ',
      target: 100,
    ),
    TasbihPhrase(
      text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      target: 100,
    ),
    TasbihPhrase(
      text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      target: 100,
    ),
    TasbihPhrase(
      text: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      target: 100,
    ),
  ];
  static const _presets = [33, 100, 500, 1000];

  Color get _card => ThalabPalette.card(context);
  Color get _border => ThalabPalette.border(context);
  Color get _text => ThalabPalette.text(context);

  @override
  void initState() {
    super.initState();
    _beadAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _load();
  }

  @override
  void dispose() {
    _beadAnim.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final custom = TasbihPhrase.decodeCustomList(
      prefs.getStringList('tasbih_custom_phrases') ?? [],
    );
    var phrases = [..._defaults, ...custom];
    final order = prefs.getStringList('tasbih_phrase_order') ?? const [];
    if (order.isNotEmpty) {
      final byText = {for (final p in phrases) p.text: p};
      final ordered = [
        for (final t in order)
          if (byText.containsKey(t)) byText.remove(t)!,
        ...byText.values,
      ];
      phrases = ordered;
    }
    setState(() {
      _phrases = phrases;
      _customTexts
        ..clear()
        ..addAll(custom.map((e) => e.text));
      // ترحيل مفتاح الاهتزاز القديم لإحساس العدّة الثلاثي.
      _feel =
          (prefs.getInt('tasbih_feel_mode') ??
                  ((prefs.getBool('tasbih_vibration') ?? true) ? 1 : 2))
              .clamp(0, 2);
      _openTarget = prefs.getBool('tasbih_open_target') ?? false;
      _repeatRounds = prefs.getBool('tasbih_repeat_rounds') ?? false;
      _autoNext = prefs.getBool('tasbih_auto_next') ?? false;
      _selected = (prefs.getInt('tasbih_phrase_idx') ?? 0).clamp(
        0,
        phrases.length - 1,
      );
      _target = TasbihPhrase.sanitizeTarget(
        prefs.getInt('tasbih_custom_target'),
        fallback: phrases[_selected].target,
      );
      final saved = prefs.getInt('tasbih_current') ?? 0;
      // السالب يُطهَّر في الحالتين؛ الهدف المفتوح وحده يتجاوز الهدف.
      _count = saved < 0
          ? 0
          : (!_openTarget && saved >= _target)
          ? 0
          : saved;
      _rounds = (prefs.getInt('tasbih_rounds') ?? 0).clamp(0, 1 << 62);
      _lifetime = (prefs.getInt('tasbih_lifetime') ?? 0).clamp(0, 1 << 62);
      _loadedDayKey = TasbihStats.dayKey(DateTime.now());
      _today = (prefs.getInt(_loadedDayKey) ?? 0).clamp(0, 1 << 62);
      _loaded = true;
    });
  }

  /// حفظ خفيف لكل عدّة: الأعداد فقط، بلا إعادة كتابة الترتيب
  /// والأذكار المخصصة والخيارات مع كل ضغطة.
  Future<void> _persistCount() async {
    final prefs = await SharedPreferences.getInstance();
    // المجموع يُكتب تحت يومه المحمّل نفسه: فحص اليوم وتبديله يحدث
    // قبل الزيادة في _increment، فلا يصفّر الحفظُ ضغطةَ عبور
    // منتصف الليل ولا يكتب مجموع الأمس تحت مفتاح اليوم.
    if (_loadedDayKey.isEmpty) {
      _loadedDayKey = TasbihStats.dayKey(DateTime.now());
    }
    await prefs.setInt(_loadedDayKey, _today);
    await prefs.setInt('tasbih_current', _count);
    await prefs.setInt('tasbih_rounds', _rounds);
    await prefs.setInt('tasbih_lifetime', _lifetime);
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await _persistCount();
    await prefs.setInt('tasbih_phrase_idx', _selected);
    await prefs.setInt('tasbih_custom_target', _target);
    await prefs.setBool('tasbih_open_target', _openTarget);
    await prefs.setStringList(
      'tasbih_phrase_order',
      _phrases.map((e) => e.text).toList(),
    );
    await prefs.setStringList(
      'tasbih_custom_phrases',
      _phrases
          .where((e) => _customTexts.contains(e.text))
          .map((e) => e.encodeCustom())
          .toList(),
    );
  }

  /// قناة أصلية للسبحة: اهتزاز Vibrator حقيقي بمدة (صلاحية
  /// VIBRATE في المانيفست) ونقرة SoundPool من أصل مولّد داخل
  /// المشروع `assets/audio/tasbih_click.wav` على مجرى الوسائط —
  /// لا HapticFeedback الخفيف الذي قد يكتمه إعداد اللمس، ولا
  /// SystemSound الذي قد يكتمه إعداد أصوات اللمس.
  static const MethodChannel _feedbackChannel = MethodChannel(
    'com.au7md.thalab_app/tasbih_feedback',
  );

  Future<void> _nativeFeedback(String method, [Map<String, int>? args]) async {
    try {
      await _feedbackChannel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // منصة بلا قناة (اختبار/غير أندرويد): بديل النظام.
      if (method == 'click') {
        await SystemSound.play(SystemSoundType.click);
      } else {
        await HapticFeedback.mediumImpact();
      }
    } on PlatformException {
      // فشل أصلي لا يكسر العدّ أبدًا.
    }
  }

  /// وضع العدّ حقيقي كما اختاره أحمد صراحة في السبحة، ويتجاوز
  /// مفتاح الاهتزاز العام في الإعدادات: اهتزاز = اهتزاز محسوس
  /// مباشر، نقر = صوت نقرة مسموع، صامت = لا شيء. الإتمام أقوى:
  /// اهتزاز مزدوج أو نقرتان.
  void _feelPulse({bool strong = false}) {
    switch (_feel) {
      case 0: // نقر مسموع
        unawaited(_nativeFeedback('click'));
        if (strong) {
          Future<void>.delayed(
            const Duration(milliseconds: 130),
            () => unawaited(_nativeFeedback('click')),
          );
        }
      case 1: // اهتزاز محسوس حقيقي
        unawaited(_nativeFeedback('vibrate', {'ms': strong ? 90 : 45}));
        if (strong) {
          Future<void>.delayed(
            const Duration(milliseconds: 160),
            () => unawaited(_nativeFeedback('vibrate', {'ms': 60})),
          );
        }
      default: // صامت
        break;
    }
  }

  Future<void> _increment() async {
    if (!_loaded) return;
    // فحص اليوم قبل الزيادة: شاشة مفتوحة عبر منتصف الليل تحمل
    // مجموع الأمس، فالضغطة الأولى في اليوم الجديد تبني على محفوظه
    // (قد يكون فيه عدّ من «رفيقي») لا على مجموع الأمس ثم تضيع.
    if (_loadedDayKey != TasbihStats.dayKey(DateTime.now())) {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final now = DateTime.now();
      _today = TasbihStats.todayBase(
        loadedDayKey: _loadedDayKey,
        loadedToday: _today,
        now: now,
        read: prefs.getInt,
      );
      _loadedDayKey = TasbihStats.dayKey(now);
    }
    if (!mounted) return;
    if (ThalabMotion.reduced(context)) {
      _beadAnim.value = 0;
    } else {
      _beadAnim.forward(from: 0);
    }
    final completedPhrase = _phrases[_selected];
    final step = _openTarget
        ? const TasbihStep(count: 0, roundCompleted: false)
        : TasbihStats.step(_count, _target);
    _feelPulse(strong: step.roundCompleted);
    var showCompletion = false;
    setState(() {
      _lifetime++;
      _today++;
      if (_openTarget) {
        _count++;
      } else if (step.roundCompleted) {
        _rounds++;
        _sessionRound++;
        _count = 0;
        if (_autoNext) {
          _sessionRound = 1;
          _selected = (_selected + 1) % _phrases.length;
          _target = _phrases[_selected].target;
        } else if (!_repeatRounds) {
          showCompletion = true;
        }
      } else {
        _count = step.count;
      }
    });
    if (step.roundCompleted) {
      if (_autoNext && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)
                  .tasbihCompletedNext(_phrases[_selected].text),
            ),
          ),
        );
      }
    }
    unawaited(_persistCount());
    // هدف السبحة اليومي (100): إشعار مرة واحدة عند بلوغه إن فعّله.
    // «>=» لا «==»: عدّ مستعاد فوق الهدف بلا إشعار اليوم لا يفوته.
    if (_today >= 100) {
      unawaited(
        RafiqNotificationsService.instance.showTasbihGoalReached(_today),
      );
    }
    if (showCompletion && mounted) _completionSheet(completedPhrase);
  }

  void _completionSheet(TasbihPhrase done) {
    final l10n = AppLocalizations.of(context);
    final next = _phrases[(_selected + 1) % _phrases.length];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ThalabRadius.sheet),
        ),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(-0.35, -0.35),
                  colors: [Color(0xFFFFE9BD), Color(0xFFE8A33D)],
                ),
              ),
              child: const Icon(
                Icons.eco_rounded,
                color: Color(0xFF6B4A12),
                size: 44,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.tasbihCompletedTitle,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.tasbihCompletedBody(_target, done.text),
              textAlign: TextAlign.center,
              style: TextStyle(color: thalabMuted(context), height: 1.6),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accentReadable(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                  minimumSize: const Size(0, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: ThalabRadius.mdAll,
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _select((_selected + 1) % _phrases.length);
                },
                child: Text(
                  l10n.tasbihNextPhraseButton(next.text),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(l10n.tasbihNewRound),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(l10n.tasbihStayHere),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _select(int idx) async {
    setState(() {
      _sessionRound = 1;
      _selected = idx;
      _target = _phrases[idx].target;
      _openTarget = false;
      _count = 0;
    });
    await _persist();
  }

  Future<void> _reset() async {
    _feelPulse();
    setState(() {
      _count = 0;
      _sessionRound = 1;
    });
    await _persist();
  }

  void _cycleFeel() async {
    setState(() => _feel = (_feel + 1) % 3);
    _feelPulse();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('tasbih_feel_mode', _feel);
    await prefs.setBool('tasbih_vibration', _feel != 2);
  }

  String _feelLabel(AppLocalizations l10n) => switch (_feel) {
    0 => l10n.tasbihFeelTap,
    1 => l10n.tasbihFeelVibrate,
    _ => l10n.tasbihFeelSilent,
  };

  String _meaning(AppLocalizations l10n, TasbihPhrase phrase) {
    final i = _defaults.indexWhere((e) => e.text == phrase.text);
    return switch (i) {
      0 => l10n.tasbihMeaning0,
      1 => l10n.tasbihMeaning1,
      2 => l10n.tasbihMeaning2,
      3 => l10n.tasbihMeaning3,
      4 => l10n.tasbihMeaning4,
      5 => l10n.tasbihMeaning5,
      6 => l10n.tasbihMeaning6,
      7 => l10n.tasbihMeaning7,
      _ => l10n.tasbihCustomBadge,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final phrase = _phrases[_selected];
    final dark = ThalabPalette.isDark(context);
    return Scaffold(
      backgroundColor: Colors.transparent, // خلفية التطبيق الموحّدة
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 16),
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _card,
                shape: BoxShape.circle,
                border: Border.all(color: _border),
              ),
              child: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                padding: EdgeInsets.zero,
                icon: Icon(thalabBackChevron(context), size: 20),
                color: ThalabPalette.readable(context, ThalabPalette.goldDeep),
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
          ),
        ),
        // العنوان منزاح يمينًا قليلًا كما طلب أحمد.
        title: Transform.translate(
          offset: const Offset(10, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.tasbihTitle,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                l10n.tasbihSubtitle,
                style: TextStyle(color: thalabMuted(context), fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(
              child: Semantics(
                button: true,
                label: l10n.tasbihFeelCycle(_feelLabel(l10n)),
                child: InkWell(
                  onTap: _cycleFeel,
                  borderRadius: ThalabRadius.pillAll,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: ThalabRadius.pillAll,
                      border: Border.all(color: _border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          switch (_feel) {
                            0 => Icons.touch_app_rounded,
                            1 => Icons.vibration_rounded,
                            _ => Icons.volume_off_rounded,
                          },
                          size: 16,
                          color: ThalabPalette.readable(
                            context,
                            ThalabPalette.goldDeep,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _feelLabel(l10n),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: ThalabPalette.readable(
                              context,
                              ThalabPalette.goldDeep,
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
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
        children: [
          // بطاقة الذكر البطلة: ذكرك الآن، المعنى، سهمان، نقاط.
          Container(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: dark
                    ? const [Color(0xFF211C18), Color(0xFF171310)]
                    : const [Color(0xFFFFFDF7), Color(0xFFFFEDD2)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _border),
              boxShadow: ThalabElevation.card(
                ThalabPalette.accentReadable(context),
                dark: dark,
              ),
            ),
            child: Stack(
              children: [
                PositionedDirectional(
                  start: -6,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _arrow(
                      thalabBackChevron(context),
                      l10n.tasbihPrevPhrase,
                      () => _select(
                        (_selected - 1 + _phrases.length) % _phrases.length,
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  end: -6,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _arrow(
                      thalabForwardChevron(context),
                      l10n.tasbihNextPhrase,
                      () => _select((_selected + 1) % _phrases.length),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 34),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8A33D)
                              .withValues(alpha: dark ? 0.18 : 0.16),
                          borderRadius: ThalabRadius.pillAll,
                        ),
                        child: Text(
                          l10n.tasbihNowLabel,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFA07A45),
                          ),
                        ),
                      ),
                      // مسافة واضحة حتى لا يركب نص الذكر فوق الشارة.
                      const SizedBox(height: 16),
                      AnimatedSwitcher(
                        duration: ThalabMotion.effective(
                          context,
                          ThalabMotion.navItem,
                        ),
                        child: Text(
                          phrase.text,
                          key: ValueKey(phrase.text),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.amiri(
                            fontSize: phrase.text.length > 30 ? 23 : 30,
                            fontWeight: FontWeight.bold,
                            height: 1.5,
                            color: _text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _meaning(l10n, phrase),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: thalabMuted(context),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _phrases.length; i++)
                            AnimatedContainer(
                              duration: ThalabMotion.effective(
                                context,
                                ThalabMotion.navItem,
                              ),
                              width: i == _selected ? 20 : 7,
                              height: 7,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: i == _selected
                                    ? ThalabPalette.readable(
                                        context,
                                        ThalabPalette.accent(context),
                                      )
                                    : ThalabPalette.border(context),
                                borderRadius: ThalabRadius.pillAll,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(child: _beadCircle(l10n)),
          const SizedBox(height: 8),
          Text(
            _sessionRound <= 1
                ? l10n.tasbihRoundFirst
                : l10n.tasbihRoundLabel(_sessionRound),
            textAlign: TextAlign.center,
            style: TextStyle(color: thalabMuted(context), fontSize: 13),
          ),
          const SizedBox(height: 14),
          // شريط الاختصارات المنظم: أربع خلايا متساوية.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _border),
              boxShadow: ThalabElevation.card(
                ThalabPalette.accentReadable(context),
                dark: dark,
              ),
            ),
            child: Row(
              children: [
                _shortcut(
                  Icons.refresh_rounded,
                  l10n.tasbihReset,
                  l10n.tasbihResetSub,
                  _reset,
                ),
                const SizedBox(width: 8),
                _shortcut(
                  Icons.track_changes_rounded,
                  l10n.tasbihGoalName,
                  _openTarget
                      ? l10n.tasbihGoalOpen
                      : l10n.tasbihTimesCount(_target),
                  _goalSheet,
                ),
                const SizedBox(width: 8),
                _shortcut(
                  Icons.add_rounded,
                  l10n.tasbihAddCustom,
                  l10n.tasbihAddSub,
                  () => _customSheet(),
                ),
                const SizedBox(width: 8),
                _shortcut(
                  Icons.format_list_bulleted_rounded,
                  l10n.tasbihMyPhrases,
                  l10n.tasbihPhrasesCount(_phrases.length),
                  _phrasesSheet,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.tasbihFeelNote(_feelLabel(l10n)),
            textAlign: TextAlign.center,
            style: TextStyle(color: thalabMuted(context), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _arrow(IconData icon, String tooltip, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        // هدف لمس ٤٨ عرضًا حول السهم المرئي ٣٤ كما هو.
        child: SizedBox(
          width: 48,
          height: 52,
          child: Center(
            child: Container(
              width: 34,
              height: 52,
              decoration: BoxDecoration(
                color: _card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
              ),
              child: Icon(icon, size: 20, color: const Color(0xFFC96A12)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _shortcut(
    IconData icon,
    String label,
    String sub,
    VoidCallback onTap,
  ) {
    final dark = ThalabPalette.isDark(context);
    return Expanded(
      child: Semantics(
        button: true,
        label: AppLocalizations.of(context).tasbihShortcutSemantics(label, sub),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.fromLTRB(2, 9, 2, 7),
            decoration: BoxDecoration(
              color: dark ? ThalabPalette.nightSoft : const Color(0xFFFFF8EC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _card,
                    shape: BoxShape.circle,
                    border: Border.all(color: _border),
                  ),
                  child: Icon(icon, size: 17, color: const Color(0xFFC96A12)),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: thalabMuted(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _beadCircle(AppLocalizations l10n) {
    return Semantics(
      button: true,
      label: l10n.tasbihCounterSemantics(
        _phrases[_selected].text,
        '$_count',
        _openTarget ? '∞' : '$_target',
      ),
      onTap: _increment,
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: _increment,
          child: AnimatedBuilder(
            animation: _beadAnim,
            builder: (context, child) {
              final bounce = 1.0 - math.sin(_beadAnim.value * math.pi) * 0.015;
              return Transform.scale(scale: bounce, child: child);
            },
            child: SizedBox(
              width: 272,
              height: 272,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 176,
                    height: 176,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        center: Alignment(0, -0.15),
                        colors: [Color(0xFF3A2C1E), Color(0xFF241A11)],
                      ),
                      border: Border.all(
                        color: ThalabPalette.gold.withValues(alpha: 0.35),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF3C230A)
                              .withValues(alpha: 0.25),
                          blurRadius: 36,
                          offset: const Offset(0, 18),
                        ),
                      ],
                    ),
                  ),
                  CustomPaint(
                    size: const Size(272, 272),
                    painter: _BeadsPainter(
                      count: _count,
                      target: _openTarget ? 33 : _target,
                    ),
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: ThalabMotion.effective(
                          context,
                          ThalabMotion.press,
                        ),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(scale: anim, child: child),
                        ),
                        child: Text(
                          '$_count',
                          key: ValueKey(_count),
                          style: const TextStyle(
                            color: Color(0xFFFFF7E8),
                            fontSize: 62,
                            height: 1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _openTarget
                            ? l10n.tasbihGoalOpen
                            : l10n.tasbihOfTarget(_target),
                        style: const TextStyle(
                          color: Color(0xFFE8CF9F),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.tasbihTapToCount,
                        style: const TextStyle(
                          color: Color(0xFFCBB28A),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _goalSheet() {
    final l10n = AppLocalizations.of(context);
    final custom = TextEditingController();
    var stagedTarget = _target;
    var stagedOpen = _openTarget;
    var stagedRepeat = _repeatRounds;
    var stagedAuto = _autoNext;
    // المتحكم يُتخلَّص منه عند إغلاق الورقة لا يتراكم مع كل فتح.
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ThalabRadius.sheet),
        ),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(context).viewInsets.bottom + 28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.tasbihTargetSheetTitle,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.tasbihGoalSheetDesc,
                style: TextStyle(color: thalabMuted(context), fontSize: 13),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _presets)
                    ChoiceChip(
                      label: Text('$t'),
                      selected: !stagedOpen && stagedTarget == t,
                      selectedColor: ThalabPalette.accent(context),
                      labelStyle: TextStyle(
                        color: !stagedOpen && stagedTarget == t
                            ? ThalabPalette.onAccent(context)
                            : _text,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => setSheet(() {
                        stagedTarget = t;
                        stagedOpen = false;
                      }),
                    ),
                  ChoiceChip(
                    label: Text(l10n.tasbihGoalOpen),
                    selected: stagedOpen,
                    selectedColor: ThalabPalette.accent(context),
                    labelStyle: TextStyle(
                      color: stagedOpen
                          ? ThalabPalette.onAccent(context)
                          : _text,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) => setSheet(() => stagedOpen = true),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: custom,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: l10n.tasbihCustomTargetHint,
                  filled: true,
                  fillColor: ThalabPalette.background(context),
                  border: OutlineInputBorder(
                    borderRadius: ThalabRadius.mdAll,
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) {
                  final parsed = int.tryParse(v.trim());
                  if (parsed != null && parsed > 0) {
                    setSheet(() {
                      stagedTarget = TasbihPhrase.sanitizeTarget(parsed);
                      stagedOpen = false;
                    });
                  }
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.tasbihRepeatRounds),
                value: stagedRepeat,
                onChanged: (v) => setSheet(() => stagedRepeat = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.tasbihAutoNext),
                subtitle: Text(l10n.tasbihAutoNextSub),
                value: stagedAuto,
                onChanged: (v) => setSheet(() => stagedAuto = v),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                  minimumSize: const Size(0, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () async {
                  setState(() {
                    _target = stagedTarget;
                    _openTarget = stagedOpen;
                    _repeatRounds = stagedRepeat;
                    _autoNext = stagedAuto;
                    if (!_openTarget && _count > _target) _count = _target;
                  });
                  final p = await SharedPreferences.getInstance();
                  await p.setBool('tasbih_repeat_rounds', stagedRepeat);
                  await p.setBool('tasbih_auto_next', stagedAuto);
                  await _persist();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(
                  l10n.tasbihSaveGoal,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(custom.dispose);
  }

  void _phrasesSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ThalabRadius.sheet),
        ),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.tasbihMyPhrases,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.tasbihAddCustom,
                    icon: Icon(
                      Icons.add_rounded,
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accentReadable(context),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _customSheet();
                    },
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l10n.tasbihMineDesc,
                  style: TextStyle(color: thalabMuted(context), fontSize: 13),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  itemCount: _phrases.length,
                  onReorderItem: (oldIdx, newIdx) async {
                    final selectedText = _phrases[_selected].text;
                    setState(() {
                      final item = _phrases.removeAt(oldIdx);
                      _phrases.insert(newIdx, item);
                      _selected = _phrases.indexWhere(
                        (e) => e.text == selectedText,
                      );
                    });
                    setSheet(() {});
                    await _persist();
                  },
                  itemBuilder: (context, i) {
                    final p = _phrases[i];
                    final custom = _customTexts.contains(p.text);
                    return ListTile(
                      key: ValueKey(p.text),
                      leading: Icon(
                        i == _selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: ThalabPalette.readable(
                          context,
                          ThalabPalette.accentReadable(context),
                        ),
                      ),
                      title: Text(
                        p.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${l10n.tasbihGoalShort(p.target)}'
                        '${i == _selected ? ' • ${l10n.tasbihCurrentBadge}' : ''}'
                        '${custom ? ' • ${l10n.tasbihCustomBadge}' : ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (custom) ...[
                            IconButton(
                              tooltip: l10n.tasbihEditCustom,
                              icon: const Icon(Icons.edit_outlined, size: 19),
                              onPressed: () {
                                Navigator.pop(ctx);
                                _customSheet(editText: p.text);
                              },
                            ),
                            IconButton(
                              tooltip: l10n.tasbihDeleteCustom,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                              ),
                              onPressed: () async {
                                // حذف من القائمة بضغطة واحدة بلا
                                // تراجع كان يفقد الذكر وعدّه فورًا؛
                                // تأكيد صريح باسمه أولًا.
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: Text(l10n.tasbihDeleteCustom),
                                    content: Text(p.text),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dCtx, false),
                                        child: Text(l10n.commonCancel),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(dCtx, true),
                                        child: Text(l10n.commonDelete),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok != true || !mounted) return;
                                setState(() {
                                  // حذف ذكر قبل المحدد كان يزيح المؤشر
                                  // لذكر آخر بعدّ وهدف لا يخصانه؛ وحذف
                                  // المحدد نفسه يبدأ عدًّا جديدًا لخليفته.
                                  final selectedText = _phrases[_selected].text;
                                  final wasSelected = selectedText == p.text;
                                  _phrases.removeWhere((e) => e.text == p.text);
                                  _customTexts.remove(p.text);
                                  if (wasSelected) {
                                    _selected = _selected.clamp(
                                      0,
                                      _phrases.length - 1,
                                    );
                                    _target = _phrases[_selected].target;
                                    _openTarget = false;
                                    _count = 0;
                                    _sessionRound = 1;
                                  } else {
                                    _selected = _phrases.indexWhere(
                                      (e) => e.text == selectedText,
                                    );
                                  }
                                });
                                setSheet(() {});
                                await _persist();
                              },
                            ),
                          ] else
                            const Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: Color(0xFFC9A24B),
                            ),
                          const Icon(Icons.drag_handle_rounded),
                        ],
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _select(i);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.tasbihReorderHint,
                style: TextStyle(
                  fontSize: 12,
                  color: thalabMuted(context),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.commonCancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _customSheet({String? editText}) {
    final l10n = AppLocalizations.of(context);
    final editing = editText == null
        ? null
        : _phrases.firstWhere((e) => e.text == editText);
    final controller = TextEditingController(text: editing?.text ?? '');
    var selectedTarget = editing?.target ?? 33;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ThalabRadius.sheet),
        ),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(context).viewInsets.bottom + 28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                editing == null
                    ? l10n.tasbihCustomSheetTitle
                    : l10n.tasbihCustomEditTitle,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.tasbihAddDesc,
                style: TextStyle(color: thalabMuted(context), fontSize: 13),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.tasbihPhraseTextLabel,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: l10n.tasbihCustomHint,
                  filled: true,
                  fillColor: ThalabPalette.background(context),
                  border: OutlineInputBorder(
                    borderRadius: ThalabRadius.mdAll,
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.tasbihSuggestedGoal,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in const [33, 100, 500])
                    ChoiceChip(
                      label: Text('$t'),
                      selected: selectedTarget == t,
                      selectedColor: ThalabPalette.accent(context),
                      labelStyle: TextStyle(
                        color: selectedTarget == t
                            ? ThalabPalette.onAccent(context)
                            : _text,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => setSheet(() => selectedTarget = t),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                  minimumSize: const Size(0, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () async {
                  final txt = controller.text.trim();
                  if (txt.isEmpty) return;
                  setState(() {
                    final phrase = TasbihPhrase(
                      text: txt,
                      target: selectedTarget,
                    );
                    final existing = _phrases.indexWhere((e) => e.text == txt);
                    if (editing != null) {
                      final i = _phrases.indexWhere(
                        (e) => e.text == editing.text,
                      );
                      final wasSelected = i == _selected;
                      _customTexts.remove(editing.text);
                      if (existing >= 0 && existing != i) {
                        // نص مكرر: لا مدخلان بمفتاح واحد يكسر
                        // القائمة؛ يبقى الموجود ويُحذف المعدَّل.
                        _phrases.removeAt(i);
                        _selected = _phrases.indexWhere((e) => e.text == txt);
                        _target = _phrases[_selected].target;
                        _openTarget = false;
                        _count = 0;
                        _sessionRound = 1;
                      } else {
                        _phrases[i] = phrase;
                        _customTexts.add(txt);
                        if (wasSelected) {
                          // عدّ المحدد يبقى؛ الهدف الجديد وحده
                          // يسري ويُحصر العدّ عنده إن تجاوزه.
                          _target = selectedTarget;
                          if (!_openTarget && _count > _target) {
                            _count = _target;
                          }
                        }
                      }
                    } else if (existing >= 0) {
                      // موجود أصلًا: يُختار بدل تكراره.
                      _selected = existing;
                      _target = _phrases[existing].target;
                      _openTarget = false;
                      _count = 0;
                      _sessionRound = 1;
                    } else {
                      _phrases.add(phrase);
                      _customTexts.add(txt);
                      _selected = _phrases.length - 1;
                      _target = selectedTarget;
                      _openTarget = false;
                      _count = 0;
                      _sessionRound = 1;
                    }
                  });
                  await _persist();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(
                  editing == null
                      ? l10n.tasbihSaveAndStart
                      : l10n.tasbihSaveChanges,
                ),
              ),
              if (editing != null)
                TextButton.icon(
                  onPressed: () async {
                    setState(() {
                      final selectedText = _phrases[_selected].text;
                      final wasSelected = selectedText == editing.text;
                      _phrases.removeWhere((e) => e.text == editing.text);
                      _customTexts.remove(editing.text);
                      if (wasSelected) {
                        _selected = _selected.clamp(0, _phrases.length - 1);
                        _target = _phrases[_selected].target;
                        _openTarget = false;
                        _count = 0;
                        _sessionRound = 1;
                      } else {
                        _selected = _phrases.indexWhere(
                          (e) => e.text == selectedText,
                        );
                      }
                    });
                    await _persist();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(l10n.tasbihDeleteCustom),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context).commonCancel),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(controller.dispose);
  }
}

/// خرز المحاكاة: حتى ٣٣ خرزة على نصف قطر ١١٨، ذهبية كل ١١،
/// المنجزة ممتلئة والباقية خافتة والحالية متوهجة أكبر.
class _BeadsPainter extends CustomPainter {
  final int count;
  final int target;
  const _BeadsPainter({required this.count, required this.target});

  @override
  void paint(Canvas canvas, Size size) {
    final total = math.min(target, 33);
    final done = target <= 0 ? 0 : (count / target * total).round();
    final center = Offset(size.width / 2, size.height / 2);
    const ring = 118.0;
    for (var k = 0; k < total; k++) {
      final angle = -math.pi / 2 + k / total * 2 * math.pi;
      final c = Offset(
        center.dx + math.cos(angle) * ring,
        center.dy + math.sin(angle) * ring,
      );
      final gold = (k + 1) % 11 == 0;
      final current = k == done && count < target;
      final r = current ? 11.9 : 9.5;
      if (current) {
        canvas.drawCircle(
          c,
          r + 3,
          Paint()..color = const Color(0xFFFFF3D6).withValues(alpha: 0.9),
        );
        canvas.drawCircle(
          c,
          r + 6,
          Paint()
            ..color = const Color(0xFFE8A33D).withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      final paint = Paint()
        ..shader = RadialGradient(
          colors: gold
              ? const [Color(0xFFFFF0BD), Color(0xFFC9A24B), Color(0xFF8F6D1F)]
              : const [Color(0xFFFFD9A8), Color(0xFFE86A17), Color(0xFFB84A08)],
          center: const Alignment(-0.35, -0.35),
        ).createShader(Rect.fromCircle(center: c, radius: r));
      if (k >= done && !current) {
        canvas.saveLayer(
          Rect.fromCircle(center: c, radius: r),
          Paint()..color = Colors.white.withValues(alpha: 0.28),
        );
        canvas.drawCircle(c, r, paint);
        canvas.restore();
      } else {
        canvas.drawCircle(c, r, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BeadsPainter old) =>
      old.count != count || old.target != target;
}
