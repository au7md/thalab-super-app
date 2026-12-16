import 'dart:async';
import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/tasbih_stats.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

/// السبحة المعتمدة: بطاقة ذكر كبيرة بسهمين ونقاط، دائرة خرز بهدوء،
/// وثلاث أيقونات صغيرة تحتها (إعادة/الهدف/إضافة ذكر). بلا خط تقدّم
/// وبلا إحصاءات وبلا أصوات؛ إحساس العدّة نقر/اهتزاز/صامت من اختصار
/// فوق بأيقونة فقط.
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
  int _feel = 1; // 0 نقر، 1 اهتزاز، 2 صامت
  bool _loaded = false;
  bool _celebrating = false;
  Timer? _celebrateTimer;
  late final AnimationController _beadAnim;
  List<TasbihPhrase> _phrases = [..._defaults];
  final Set<String> _customTexts = {};

  static const _defaults = <TasbihPhrase>[
    TasbihPhrase(text: 'سُبْحَانَ اللَّهِ', target: 33),
    TasbihPhrase(text: 'الْحَمْدُ لِلَّهِ', target: 33),
    TasbihPhrase(text: 'اللَّهُ أَكْبَرُ', target: 34),
    TasbihPhrase(
        text: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
        target: 100),
    TasbihPhrase(
        text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ',
        target: 100),
    TasbihPhrase(
        text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
        target: 100),
    TasbihPhrase(
        text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
        target: 100),
    TasbihPhrase(
        text: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ', target: 100),
  ];
  static const _presets = [33, 100, 500, 1000];

  Color get _card => ThalabPalette.card(context);
  Color get _border => ThalabPalette.border(context);
  Color get _text => ThalabPalette.text(context);

  @override
  void initState() {
    super.initState();
    _beadAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 220));
    _load();
  }

  @override
  void dispose() {
    _celebrateTimer?.cancel();
    _beadAnim.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final custom = TasbihPhrase.decodeCustomList(
        prefs.getStringList('tasbih_custom_phrases') ?? []);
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
      _feel = prefs.getInt('tasbih_feel_mode') ??
          ((prefs.getBool('tasbih_vibration') ?? true) ? 1 : 2);
      _openTarget = prefs.getBool('tasbih_open_target') ?? false;
      _repeatRounds = prefs.getBool('tasbih_repeat_rounds') ?? false;
      _autoNext = prefs.getBool('tasbih_auto_next') ?? false;
      _selected =
          (prefs.getInt('tasbih_phrase_idx') ?? 0).clamp(0, phrases.length - 1);
      _target = TasbihPhrase.sanitizeTarget(
          prefs.getInt('tasbih_custom_target'),
          fallback: phrases[_selected].target);
      final saved = prefs.getInt('tasbih_current') ?? 0;
      _count = (!_openTarget && (saved < 0 || saved >= _target)) ? 0 : saved;
      _rounds = prefs.getInt('tasbih_rounds') ?? 0;
      _lifetime = prefs.getInt('tasbih_lifetime') ?? 0;
      _today = prefs.getInt(TasbihStats.dayKey(DateTime.now())) ?? 0;
      _loaded = true;
    });
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(TasbihStats.dayKey(DateTime.now()), _today);
    await prefs.setInt('tasbih_current', _count);
    await prefs.setInt('tasbih_rounds', _rounds);
    await prefs.setInt('tasbih_lifetime', _lifetime);
    await prefs.setInt('tasbih_phrase_idx', _selected);
    await prefs.setInt('tasbih_custom_target', _target);
    await prefs.setBool('tasbih_open_target', _openTarget);
    await prefs.setStringList(
        'tasbih_phrase_order', _phrases.map((e) => e.text).toList());
    await prefs.setStringList(
        'tasbih_custom_phrases',
        _phrases
            .where((e) => _customTexts.contains(e.text))
            .map((e) => e.encodeCustom())
            .toList());
  }

  void _feelPulse({bool strong = false}) {
    if (_feel == 2) return;
    if (strong) {
      Haptics.heavyImpact();
    } else if (_feel == 0) {
      Haptics.selectionClick();
    } else {
      Haptics.lightImpact();
    }
  }

  Future<void> _increment() async {
    if (!_loaded) return;
    if (ThalabMotion.reduced(context)) {
      _beadAnim.value = 0;
    } else {
      _beadAnim.forward(from: 0);
    }
    _feelPulse();
    final completedPhrase = _phrases[_selected];
    final step = _openTarget
        ? const TasbihStep(count: 0, roundCompleted: false)
        : TasbihStats.step(_count, _target);
    var showCompletion = false;
    setState(() {
      _lifetime++;
      _today++;
      if (_openTarget) {
        _count++;
      } else if (step.roundCompleted) {
        _rounds++;
        _count = 0;
        _celebrating = true;
        if (_autoNext) {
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
      _feelPulse(strong: true);
      _celebrateTimer?.cancel();
      _celebrateTimer = Timer(const Duration(milliseconds: 3200), () {
        if (mounted) setState(() => _celebrating = false);
      });
      if (_autoNext && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context)
                .tasbihCompletedNext(_phrases[_selected].text))));
      }
    }
    await _persist();
    // هدف السبحة اليومي (100): إشعار مرة واحدة عند بلوغه إن فعّله.
    if (_today == 100) {
      unawaited(
          RafiqNotificationsService.instance.showTasbihGoalReached(_today));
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
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.auto_awesome_rounded,
              color: ThalabPalette.gold, size: 34),
          const SizedBox(height: 10),
          Text(l10n.tasbihCompletedTitle,
              style:
                  const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(l10n.tasbihCompletedBody(_target, done.text),
              textAlign: TextAlign.center,
              style: TextStyle(color: thalabMuted(context), height: 1.6)),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.ember,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 50),
                  shape:
                      RoundedRectangleBorder(borderRadius: ThalabRadius.mdAll)),
              onPressed: () {
                Navigator.pop(ctx);
                _select((_selected + 1) % _phrases.length);
              },
              child: Text(l10n.tasbihNextPhraseButton(next.text),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(l10n.tasbihNewRound))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.maybePop(context);
                    },
                    child: Text(l10n.tasbihBackHome))),
          ]),
        ]),
      ),
    );
  }

  Future<void> _select(int idx) async {
    setState(() {
      _selected = idx;
      _target = _phrases[idx].target;
      _openTarget = false;
      _count = 0;
    });
    await _persist();
  }

  Future<void> _reset() async {
    _feelPulse();
    setState(() => _count = 0);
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final phrase = _phrases[_selected];
    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      appBar: AppBar(
        title: Text(l10n.tasbihTitle),
        actions: [
          IconButton(
            tooltip: l10n.tasbihFeelCycle(_feelLabel(l10n)),
            icon: Icon(
                switch (_feel) {
                  0 => Icons.touch_app_rounded,
                  1 => Icons.vibration_rounded,
                  _ => Icons.volume_off_rounded,
                },
                color: ThalabPalette.ember),
            onPressed: _cycleFeel,
          ),
          IconButton(
            tooltip: l10n.tasbihMyPhrases,
            icon: const Icon(Icons.format_list_bulleted_rounded,
                color: ThalabPalette.ember),
            onPressed: _phrasesSheet,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
        children: [
          Text(l10n.tasbihSubtitle,
              style: TextStyle(color: thalabMuted(context), fontSize: 13)),
          const SizedBox(height: 14),
          // بطاقة الذكر البطلة بسهمين صغيرين ونقاط مكان الذكر.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 18),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: ThalabRadius.cardAll,
              border: Border.all(color: _border),
              boxShadow: ThalabElevation.card(ThalabPalette.ember),
            ),
            child: Column(children: [
              Row(children: [
                IconButton(
                  tooltip: l10n.tasbihPrevPhrase,
                  icon: const Icon(Icons.chevron_right_rounded, size: 20),
                  color: thalabMuted(context),
                  onPressed: () => _select(
                      (_selected - 1 + _phrases.length) % _phrases.length),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration:
                        ThalabMotion.effective(context, ThalabMotion.navItem),
                    child: Text(phrase.text,
                        key: ValueKey(phrase.text),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.amiri(
                            fontSize: 25,
                            fontWeight: FontWeight.bold,
                            height: 1.8,
                            color: _text)),
                  ),
                ),
                IconButton(
                  tooltip: l10n.tasbihNextPhrase,
                  icon: const Icon(Icons.chevron_left_rounded, size: 20),
                  color: thalabMuted(context),
                  onPressed: () => _select((_selected + 1) % _phrases.length),
                ),
              ]),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _phrases.length; i++)
                    AnimatedContainer(
                      duration:
                          ThalabMotion.effective(context, ThalabMotion.navItem),
                      width: i == _selected ? 16 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(
                        color: i == _selected
                            ? ThalabPalette.orange
                            : ThalabPalette.gold.withValues(alpha: 0.35),
                        borderRadius: ThalabRadius.pillAll,
                      ),
                    ),
                ],
              ),
            ]),
          ),
          const SizedBox(height: 22),
          Center(child: _beadCircle(l10n)),
          const SizedBox(height: 18),
          // ثلاث أيقونات صغيرة تحت الدائرة: إعادة، الهدف، إضافة ذكر.
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _smallAction(Icons.refresh_rounded, l10n.tasbihReset, _reset),
            const SizedBox(width: 26),
            _smallAction(
                Icons.flag_rounded,
                _openTarget
                    ? l10n.tasbihGoalOpen
                    : l10n.tasbihGoalButton('$_target'),
                _goalSheet),
            const SizedBox(width: 26),
            _smallAction(
                Icons.add_rounded, l10n.tasbihAddCustom, () => _customSheet()),
          ]),
          if (_celebrating)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(l10n.tasbihCompletedTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: ThalabPalette.goldDeep,
                      fontWeight: FontWeight.w900)),
            ),
        ],
      ),
    );
  }

  Widget _smallAction(IconData icon, String label, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: ThalabRadius.mdAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                  color: _card,
                  shape: BoxShape.circle,
                  border: Border.all(color: _border)),
              child: Icon(icon, size: 19, color: ThalabPalette.ember),
            ),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: thalabMuted(context))),
          ]),
        ),
      ),
    );
  }

  Widget _beadCircle(AppLocalizations l10n) {
    return Semantics(
      button: true,
      label: l10n.tasbihCounterSemantics(
          _phrases[_selected].text, '$_count', _openTarget ? '∞' : '$_target'),
      onTap: _increment,
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: _increment,
          child: AnimatedBuilder(
            animation: _beadAnim,
            builder: (context, child) {
              final bounce = 1.0 - math.sin(_beadAnim.value * math.pi) * 0.045;
              return Transform.scale(scale: bounce, child: child);
            },
            child: SizedBox(
              width: 230,
              height: 230,
              child: Stack(alignment: Alignment.center, children: [
                CustomPaint(
                  size: const Size(230, 230),
                  painter: _BeadsPainter(
                      activeCount: _count, animPhase: _beadAnim.value),
                ),
                Container(
                  width: 152,
                  height: 152,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                        colors: [Color(0xFF241812), Color(0xFF4A3423)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                    border: Border.all(color: ThalabPalette.gold, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                          color: ThalabPalette.ember.withValues(alpha: 0.28),
                          blurRadius: 22,
                          offset: const Offset(0, 8)),
                    ],
                  ),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedSwitcher(
                          duration: ThalabMotion.effective(
                              context, ThalabMotion.press),
                          transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child:
                                  ScaleTransition(scale: anim, child: child)),
                          child: Text('$_count',
                              key: ValueKey(_count),
                              style: const TextStyle(
                                  color: Color(0xFFFFE6B8),
                                  fontSize: 46,
                                  fontWeight: FontWeight.w900)),
                        ),
                        Text(
                            _openTarget
                                ? l10n.tasbihGoalOpen
                                : '$_count / $_target',
                            style: const TextStyle(
                                color: ThalabPalette.gold,
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(l10n.tasbihTapToCount,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11)),
                      ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  void _goalSheet() {
    final l10n = AppLocalizations.of(context);
    final custom = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 28),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.tasbihTargetSheetTitle,
                    style: const TextStyle(
                        fontSize: 16.5, fontWeight: FontWeight.w900)),
                const SizedBox(height: 14),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final t in _presets)
                    ChoiceChip(
                      label: Text('$t'),
                      selected: !_openTarget && _target == t,
                      selectedColor: ThalabPalette.ember,
                      labelStyle: TextStyle(
                          color: !_openTarget && _target == t
                              ? Colors.white
                              : _text,
                          fontWeight: FontWeight.bold),
                      onSelected: (_) async {
                        setState(() {
                          _target = t;
                          _openTarget = false;
                          _count = 0;
                        });
                        setSheet(() {});
                        await _persist();
                      },
                    ),
                  ChoiceChip(
                    label: Text(l10n.tasbihGoalOpen),
                    selected: _openTarget,
                    selectedColor: ThalabPalette.ember,
                    labelStyle: TextStyle(
                        color: _openTarget ? Colors.white : _text,
                        fontWeight: FontWeight.bold),
                    onSelected: (_) async {
                      setState(() => _openTarget = true);
                      setSheet(() {});
                      await _persist();
                    },
                  ),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: custom,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        hintText: l10n.tasbihCustomTargetHint,
                        filled: true,
                        fillColor: ThalabPalette.background(context),
                        border: OutlineInputBorder(
                            borderRadius: ThalabRadius.mdAll,
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: ThalabPalette.ember,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(84, 48)),
                    onPressed: () async {
                      final v = int.tryParse(custom.text.trim());
                      if (v == null || v <= 0) return;
                      setState(() {
                        _target = TasbihPhrase.sanitizeTarget(v);
                        _openTarget = false;
                        _count = 0;
                      });
                      await _persist();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(l10n.tasbihApply),
                  ),
                ]),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.tasbihRepeatRounds),
                  subtitle: Text(l10n.tasbihRepeatRoundsSub),
                  value: _repeatRounds,
                  activeThumbColor: ThalabPalette.ember,
                  onChanged: (v) async {
                    setState(() => _repeatRounds = v);
                    setSheet(() {});
                    final p = await SharedPreferences.getInstance();
                    await p.setBool('tasbih_repeat_rounds', v);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.tasbihAutoNext),
                  subtitle: Text(l10n.tasbihAutoNextSub),
                  value: _autoNext,
                  activeThumbColor: ThalabPalette.ember,
                  onChanged: (v) async {
                    setState(() => _autoNext = v);
                    setSheet(() {});
                    final p = await SharedPreferences.getInstance();
                    await p.setBool('tasbih_auto_next', v);
                  },
                ),
              ]),
        ),
      ),
    );
  }

  void _phrasesSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                  child: Text(l10n.tasbihMyPhrases,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w900))),
              IconButton(
                  tooltip: l10n.tasbihAddCustom,
                  icon:
                      const Icon(Icons.add_rounded, color: ThalabPalette.ember),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _customSheet();
                  }),
            ]),
            Flexible(
              child: ReorderableListView.builder(
                shrinkWrap: true,
                itemCount: _phrases.length,
                onReorderItem: (oldIdx, newIdx) async {
                  final selectedText = _phrases[_selected].text;
                  setState(() {
                    final item = _phrases.removeAt(oldIdx);
                    _phrases.insert(newIdx, item);
                    _selected =
                        _phrases.indexWhere((e) => e.text == selectedText);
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
                        color: ThalabPalette.ember),
                    title: Text(p.text,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${l10n.tasbihGoalShort(p.target)}'
                        '${i == _selected ? ' • ${l10n.tasbihCurrentBadge}' : ''}'
                        '${custom ? ' • ${l10n.tasbihCustomBadge}' : ''}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (custom)
                        IconButton(
                          tooltip: l10n.tasbihEditCustom,
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _customSheet(editText: p.text);
                          },
                        ),
                      const Icon(Icons.drag_handle_rounded),
                    ]),
                    onTap: () {
                      Navigator.pop(ctx);
                      _select(i);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.tasbihReorderHint,
                style: TextStyle(
                    fontSize: 12, color: thalabMuted(context), height: 1.5)),
          ]),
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
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 28),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    editing == null
                        ? l10n.tasbihCustomSheetTitle
                        : l10n.tasbihCustomEditTitle,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: l10n.tasbihCustomHint,
                    filled: true,
                    fillColor: ThalabPalette.background(context),
                    border: OutlineInputBorder(
                        borderRadius: ThalabRadius.mdAll,
                        borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),
                Text(l10n.tasbihGoalForRound,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final t in _presets)
                    ChoiceChip(
                      label: Text('$t'),
                      selected: selectedTarget == t,
                      selectedColor: ThalabPalette.ember,
                      labelStyle: TextStyle(
                          color: selectedTarget == t ? Colors.white : _text,
                          fontWeight: FontWeight.bold),
                      onSelected: (_) => setSheet(() => selectedTarget = t),
                    ),
                ]),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: ThalabPalette.ember,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(
                          borderRadius: ThalabRadius.mdAll)),
                  onPressed: () async {
                    final txt = controller.text.trim();
                    if (txt.isEmpty) return;
                    setState(() {
                      final phrase =
                          TasbihPhrase(text: txt, target: selectedTarget);
                      if (editing != null) {
                        final i =
                            _phrases.indexWhere((e) => e.text == editing.text);
                        _customTexts.remove(editing.text);
                        _phrases[i] = phrase;
                        _selected = i;
                      } else {
                        _phrases.add(phrase);
                        _selected = _phrases.length - 1;
                      }
                      _customTexts.add(txt);
                      _target = selectedTarget;
                      _openTarget = false;
                      _count = 0;
                    });
                    await _persist();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(editing == null
                      ? l10n.tasbihSaveAndStart
                      : l10n.tasbihSaveChanges),
                ),
                if (editing != null)
                  TextButton.icon(
                    onPressed: () async {
                      setState(() {
                        _phrases.removeWhere((e) => e.text == editing.text);
                        _customTexts.remove(editing.text);
                        _selected = 0;
                        _target = _phrases.first.target;
                        _count = 0;
                      });
                      await _persist();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(l10n.tasbihDeleteCustom),
                  ),
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(AppLocalizations.of(context).commonCancel)),
              ]),
        ),
      ),
    );
  }
}

/// خرز الدائرة: ٣٣ خرزة، ذهبية كل ١١، والحالية مميزة، على خيط ذهبي.
class _BeadsPainter extends CustomPainter {
  final int activeCount;
  final double animPhase;
  const _BeadsPainter({required this.activeCount, required this.animPhase});

  @override
  void paint(Canvas canvas, Size size) {
    const total = 33;
    final center = Offset(size.width / 2, size.height / 2);
    final ring = size.width / 2 - 16;
    canvas.drawCircle(
        center,
        ring,
        Paint()
          ..color = ThalabPalette.gold.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    final step = 2 * math.pi / total;
    final rotation = activeCount * step + animPhase * step * 0.35;
    for (var i = 0; i < total; i++) {
      final angle = -math.pi / 2 + i * step + rotation;
      final c = Offset(center.dx + math.cos(angle) * ring,
          center.dy + math.sin(angle) * ring);
      final divider = i % 11 == 0;
      final current = i == activeCount % total;
      final r = divider ? 8.0 : (current ? 7.5 : 5.8);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: divider
              ? const [Color(0xFFFFE08A), Color(0xFFC9971C)]
              : current
                  ? const [Colors.white, ThalabPalette.ember]
                  : const [ThalabPalette.orange, Color(0xFFD94F16)],
          center: const Alignment(-0.35, -0.35),
        ).createShader(Rect.fromCircle(center: c, radius: r));
      canvas.drawCircle(c, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BeadsPainter old) =>
      old.activeCount != activeCount || old.animPhase != animPhase;
}
