import 'dart:async';
import 'dart:math' as math;
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/haptics.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/motion.dart';
import '../../core/tasbih_stats.dart';
import '../../l10n/app_localizations.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';

class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen>
    with SingleTickerProviderStateMixin {
  int _tasbihCount = 0;
  int _tasbihTarget = 33;
  int _completedRounds = 0;
  int _totalLifetimeTasbih = 0;
  int _selectedPhraseIndex = 0;
  int _selectedStyleIndex = 0;
  bool _vibrationEnabled = true;
  bool _celebrating = false;
  bool _loaded = false;
  int _todayTasbih = 0;
  List<int> _last7Days = const [];
  Timer? _celebrateTimer;

  late AnimationController _beadAnimController;
  final List<TasbihPhrase> _customPhrases = [];

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  static const List<TasbihPhrase> _defaultPhrases = [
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

  static const List<int> _presetTargets = [33, 34, 99, 100, 500, 1000];

  List<TasbihPhrase> get _allPhrases => [
        ..._defaultPhrases,
        ..._customPhrases,
      ];

  @override
  void initState() {
    super.initState();
    _beadAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _loadTasbihData();
  }

  @override
  void dispose() {
    _celebrateTimer?.cancel();
    _beadAnimController.dispose();
    super.dispose();
  }

  Future<void> _loadTasbihData() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final parsedCustom = TasbihPhrase.decodeCustomList(
        prefs.getStringList('tasbih_custom_phrases') ?? []);
    setState(() {
      _customPhrases
        ..clear()
        ..addAll(parsedCustom);
      _selectedStyleIndex = (prefs.getInt('tasbih_style_idx') ?? 0).clamp(0, 1);
      _vibrationEnabled = prefs.getBool('tasbih_vibration') ?? true;
      _selectedPhraseIndex = (prefs.getInt('tasbih_phrase_idx') ?? 0)
          .clamp(0, _allPhrases.length - 1);
      _tasbihTarget = TasbihPhrase.sanitizeTarget(
        prefs.getInt('tasbih_custom_target'),
        fallback: _allPhrases[_selectedPhraseIndex].target,
      );
      final savedCurrent = prefs.getInt('tasbih_current') ?? 0;
      _tasbihCount = (savedCurrent < 0 || savedCurrent >= _tasbihTarget)
          ? 0
          : savedCurrent;
      _completedRounds = prefs.getInt('tasbih_rounds') ?? 0;
      _totalLifetimeTasbih = prefs.getInt('tasbih_lifetime') ?? 0;
      final now = DateTime.now();
      _todayTasbih = prefs.getInt(_dayKey(now)) ?? 0;
      _last7Days = TasbihStats.lastDays(prefs.getInt, now: now);
      _loaded = true;
    });
  }

  /// مفتاح حفظ عدد اليوم.
  String _dayKey(DateTime d) => TasbihStats.dayKey(d);

  Future<void> _incrementTasbih() async {
    if (!_loaded) return; // ضغطة قبل قراءة الحفظ كانت ستصفّر إحصاء اليوم
    if (ThalabMotion.reduced(context)) {
      _beadAnimController.value = 0;
    } else {
      _beadAnimController.forward(from: 0.0);
    }
    // الاهتزاز المحلي للسبحة فوق مفتاح الإعدادات العام داخل Haptics:
    // إيقاف أيٍّ منهما يوقف الاهتزاز.
    if (_vibrationEnabled) Haptics.lightImpact();

    // الحالة أولًا وبشكل متزامن: الضغطات السريعة لا تضيع بين قراءات
    // SharedPreferences المتداخلة، والحفظ يتبع الحالة لا العكس.
    final step = TasbihStats.step(_tasbihCount, _tasbihTarget);
    final phrases = _allPhrases;
    final nextIdx = step.roundCompleted
        ? (_selectedPhraseIndex + 1) % phrases.length
        : _selectedPhraseIndex;
    setState(() {
      _totalLifetimeTasbih++;
      _todayTasbih++;
      if (_last7Days.isNotEmpty) {
        _last7Days = [..._last7Days.take(6), _todayTasbih];
      }
      if (step.roundCompleted) {
        // الدورات تراكمية ولا تُصفَّر بالانتقال التلقائي للذكر التالي
        // (كانت تُصفَّر فور إتمامها فلا تظهر أبدًا في الإحصاء).
        _completedRounds++;
        _selectedPhraseIndex = nextIdx;
        _tasbihTarget = phrases[nextIdx].target;
        _tasbihCount = 0;
        _celebrating = true;
      } else {
        _tasbihCount = step.count;
      }
    });

    if (step.roundCompleted) {
      if (_vibrationEnabled) Haptics.heavyImpact();
      _celebrateTimer?.cancel();
      _celebrateTimer = Timer(const Duration(milliseconds: 3200), () {
        if (mounted) setState(() => _celebrating = false);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)
                .tasbihCompletedNext(phrases[nextIdx].text)),
          ),
        );
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_dayKey(DateTime.now()), _todayTasbih);
    await prefs.setInt('tasbih_current', _tasbihCount);
    await prefs.setInt('tasbih_rounds', _completedRounds);
    await prefs.setInt('tasbih_lifetime', _totalLifetimeTasbih);
    await prefs.setInt('tasbih_phrase_idx', _selectedPhraseIndex);
    await prefs.setInt('tasbih_custom_target', _tasbihTarget);
  }

  Future<void> _resetTasbih() async {
    if (_vibrationEnabled) {
      Haptics.mediumImpact();
    }
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _tasbihCount = 0;
      _completedRounds = 0;
    });
    await prefs.setInt('tasbih_current', 0);
    await prefs.setInt('tasbih_rounds', 0);
  }

  Future<void> _applyNewTarget(int newTarget) async {
    if (newTarget <= 0) return;
    newTarget = TasbihPhrase.sanitizeTarget(newTarget);
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _tasbihTarget = newTarget;
      _tasbihCount = 0;
    });
    await prefs.setInt('tasbih_custom_target', newTarget);
    await prefs.setInt('tasbih_current', 0);
  }

  /// ورقة إضافة ذكر مخصص أو تحريره/حذفه ([editCustomIndex] موضعه في
  /// قائمة المخصصة). النص من المستخدم وحده؛ لا محتوى جاهز يُضاف.
  void _openCustomPhraseSheet({int? editCustomIndex}) {
    final editing =
        editCustomIndex != null ? _customPhrases[editCustomIndex] : null;
    final textController = TextEditingController(text: editing?.text ?? '');
    int selectedTarget = editing?.target ?? 33;
    final l10n = AppLocalizations.of(context);

    Future<void> persistCustom() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'tasbih_custom_phrases',
        _customPhrases.map((e) => e.encodeCustom()).toList(),
      );
      await prefs.setInt('tasbih_phrase_idx', _selectedPhraseIndex);
      await prefs.setInt('tasbih_custom_target', _tasbihTarget);
      await prefs.setInt('tasbih_current', _tasbihCount);
      await prefs.setInt('tasbih_rounds', _completedRounds);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            ThalabSpacing.mega,
            ThalabSpacing.mega,
            ThalabSpacing.mega,
            MediaQuery.of(context).viewInsets.bottom + ThalabSpacing.page,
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
                    fontSize: ThalabType.title, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: ThalabSpacing.xl),
              TextField(
                controller: textController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: l10n.tasbihCustomHint,
                  filled: true,
                  fillColor: _innerBg,
                  border: OutlineInputBorder(
                    borderRadius: ThalabRadius.mdAll,
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: ThalabSpacing.xl),
              Text(
                l10n.tasbihGoalForRound,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Wrap(
                spacing: ThalabSpacing.md,
                children: _presetTargets.map((t) {
                  final active = selectedTarget == t;
                  return ChoiceChip(
                    label: Text('$t'),
                    selected: active,
                    selectedColor: const Color(0xFFB83A18),
                    backgroundColor: _innerBg,
                    labelStyle: TextStyle(
                      color: active ? ThalabTheme.onAccent : _textColor,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) => setSheetState(() => selectedTarget = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: ThalabSpacing.xxxl),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB83A18),
                  foregroundColor: ThalabTheme.onAccent,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: ThalabRadius.mdAll,
                  ),
                ),
                onPressed: () async {
                  final txt = textController.text.trim();
                  if (txt.isEmpty) return;
                  setState(() {
                    final phrase =
                        TasbihPhrase(text: txt, target: selectedTarget);
                    if (editCustomIndex != null) {
                      _customPhrases[editCustomIndex] = phrase;
                      _selectedPhraseIndex =
                          _defaultPhrases.length + editCustomIndex;
                    } else {
                      _customPhrases.add(phrase);
                      _selectedPhraseIndex = _allPhrases.length - 1;
                    }
                    _tasbihTarget = selectedTarget;
                    _tasbihCount = 0;
                  });
                  await persistCustom();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(
                  editing == null
                      ? l10n.tasbihSaveAndStart
                      : l10n.tasbihSaveChanges,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              if (editCustomIndex != null) ...[
                const SizedBox(height: ThalabSpacing.md),
                TextButton.icon(
                  onPressed: () async {
                    setState(() {
                      _customPhrases.removeAt(editCustomIndex);
                      // بعد الحذف نرجع لأول ذكر افتراضي بهدفه.
                      _selectedPhraseIndex = 0;
                      _tasbihTarget = _defaultPhrases.first.target;
                      _tasbihCount = 0;
                    });
                    await persistCustom();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(l10n.tasbihDeleteCustom),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openTargetSelectorSheet() {
    final customTargetController = TextEditingController();
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 26,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    l10n.tasbihTargetSheetTitle,
                    style: const TextStyle(
                        fontSize: 16.5, fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFB83A18).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    l10n.tasbihCurrentTarget('$_tasbihTarget'),
                    style: TextStyle(
                      color: const Color(0xFFB83A18),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _presetTargets.map((target) {
                final isSelected = _tasbihTarget == target;
                return ChoiceChip(
                  label: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Text(
                      l10n.tasbihTargetCount('$target'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isSelected ? ThalabTheme.onAccent : _textColor,
                      ),
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: const Color(0xFFB83A18),
                  backgroundColor: _innerBg,
                  onSelected: (_) async {
                    await _applyNewTarget(target);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: customTargetController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      hintText: l10n.tasbihCustomTargetHint,
                      filled: true,
                      fillColor: _innerBg,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB83A18),
                    foregroundColor: ThalabTheme.onAccent,
                    minimumSize: const Size(84, 48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    final parsed =
                        int.tryParse(customTargetController.text.trim());
                    if (parsed != null && parsed > 0) {
                      await _applyNewTarget(parsed);
                      if (ctx.mounted) Navigator.pop(ctx);
                    }
                  },
                  child: Text(l10n.tasbihApply,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final phrases = _allPhrases;
    final currentPhrase = phrases[_selectedPhraseIndex].text;
    final progress = TasbihStats.progress(_tasbihCount, _tasbihTarget);
    final l10n = AppLocalizations.of(context);
    final selectedCustomIndex = _selectedPhraseIndex - _defaultPhrases.length;

    return Scaffold(
      backgroundColor:
          _isDark ? const Color(0xFF211E1A) : const Color(0xFFFFF7ED),
      appBar: AppBar(
        title: Text(l10n.tasbihTitle),
        actions: [
          IconButton(
            tooltip: _vibrationEnabled
                ? l10n.tasbihVibrationOff
                : l10n.tasbihVibrationOn,
            icon: Icon(
              _vibrationEnabled
                  ? Icons.vibration_rounded
                  : Icons.smartphone_rounded,
              color: _vibrationEnabled
                  ? const Color(0xFFB83A18)
                  : thalabMuted(context),
            ),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              setState(() => _vibrationEnabled = !_vibrationEnabled);
              await prefs.setBool('tasbih_vibration', _vibrationEnabled);
            },
          ),
          if (selectedCustomIndex >= 0)
            IconButton(
              tooltip: l10n.tasbihEditCustom,
              icon: Icon(Icons.edit_outlined, color: const Color(0xFFB83A18)),
              onPressed: () =>
                  _openCustomPhraseSheet(editCustomIndex: selectedCustomIndex),
            ),
          IconButton(
            tooltip: l10n.tasbihAddCustom,
            icon: Icon(Icons.add_circle_outline_rounded,
                color: const Color(0xFFB83A18)),
            onPressed: () => _openCustomPhraseSheet(),
          ),
        ],
      ),
      body: Stack(
        children: [
          LayoutBuilder(
              builder: (ctx, box) => SingleChildScrollView(
                      child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          SizedBox(
                            height: 44,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: phrases.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                final selected = _selectedPhraseIndex == idx;
                                final chip = ChoiceChip(
                                  label: Text(
                                    phrases[idx].text,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: selected
                                          ? ThalabTheme.onAccent
                                          : _textColor,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: const Color(0xFFB83A18),
                                  backgroundColor: _cardBg,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    side: BorderSide(
                                      color: selected
                                          ? const Color(0xFFB83A18)
                                          : _borderColor,
                                    ),
                                  ),
                                  onSelected: (_) async {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    final newTarget = phrases[idx].target;
                                    setState(() {
                                      _selectedPhraseIndex = idx;
                                      _tasbihTarget = newTarget;
                                      _tasbihCount = 0;
                                    });
                                    await prefs.setInt(
                                        'tasbih_phrase_idx', idx);
                                    await prefs.setInt(
                                        'tasbih_custom_target', newTarget);
                                    await prefs.setInt('tasbih_current', 0);
                                  },
                                );
                                // ضغطة مطولة على ذكر مخصص تفتح تحريره/حذفه.
                                if (idx < _defaultPhrases.length) return chip;
                                return GestureDetector(
                                  onLongPress: () => _openCustomPhraseSheet(
                                      editCustomIndex:
                                          idx - _defaultPhrases.length),
                                  child: chip,
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: _cardBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: const Color(0xFFD59A2A)
                                      .withValues(alpha: 0.55),
                                  width: 1.3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black
                                      .withValues(alpha: _isDark ? 0.16 : 0.03),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                FoxMascot(
                                  size: 62,
                                  mood: _celebrating
                                      ? FoxMood.happy
                                      : (_completedRounds > 0
                                          ? FoxMood.idle
                                          : FoxMood.praying),
                                  showBadge: false,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  currentPhrase,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.amiri(
                                    fontSize: 23,
                                    fontWeight: FontWeight.bold,
                                    height: 1.75,
                                    color: _textColor,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  alignment: WrapAlignment.spaceEvenly,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  runSpacing: 8,
                                  spacing: 8,
                                  children: [
                                    _StatBadge(
                                      label: l10n.tasbihRounds,
                                      value: '$_completedRounds',
                                    ),
                                    Semantics(
                                      button: true,
                                      label: l10n.tasbihGoalSemantics(
                                          '$_tasbihCount', '$_tasbihTarget'),
                                      child: InkWell(
                                        onTap: _openTargetSelectorSheet,
                                        borderRadius: ThalabRadius.smAll,
                                        child: ExcludeSemantics(
                                          child: _StatBadge(
                                            label: l10n.tasbihGoalTap,
                                            value:
                                                '$_tasbihCount / $_tasbihTarget',
                                            highlight: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                    _StatBadge(
                                      label: l10n.tasbihToday,
                                      value: '$_todayTasbih',
                                    ),
                                    _StatBadge(
                                      label: l10n.tasbihLifetime,
                                      value: '$_totalLifetimeTasbih',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: ThalabSpacing.xl),
                          _buildProgressAndHistory(l10n),
                          const SizedBox(height: ThalabSpacing.xl),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: _cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _StyleToggleBtn(
                                    title: l10n.tasbihStyleBeads,
                                    icon: Icons.blur_circular_rounded,
                                    selected: _selectedStyleIndex == 0,
                                    onTap: () async {
                                      final prefs =
                                          await SharedPreferences.getInstance();
                                      setState(() => _selectedStyleIndex = 0);
                                      await prefs.setInt('tasbih_style_idx', 0);
                                    },
                                  ),
                                ),
                                Expanded(
                                  child: _StyleToggleBtn(
                                    title: l10n.tasbihStyleRing,
                                    icon: Icons.watch_rounded,
                                    selected: _selectedStyleIndex == 1,
                                    onTap: () async {
                                      final prefs =
                                          await SharedPreferences.getInstance();
                                      setState(() => _selectedStyleIndex = 1);
                                      await prefs.setInt('tasbih_style_idx', 1);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_selectedStyleIndex == 0)
                            _buildBeadedRosaryWidget(progress)
                          else
                            _buildDigitalRingCounterWidget(progress),
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFB83A18),
                                  side: BorderSide(
                                      color: const Color(0xFFB83A18)),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 11),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                ),
                                onPressed: _resetTasbih,
                                icon:
                                    const Icon(Icons.refresh_rounded, size: 19),
                                label: Text(l10n.tasbihReset,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 12),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _textColor,
                                  side: BorderSide(color: _borderColor),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 11),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                ),
                                onPressed: _openTargetSelectorSheet,
                                icon: Icon(Icons.flag_rounded,
                                    size: 19, color: const Color(0xFFB83A18)),
                                label: Text(
                                    l10n.tasbihGoalButton('$_tasbihTarget'),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ))),
          if (_celebrating && !ThalabMotion.reduced(context))
            Positioned.fill(child: FoxConfetti()),
        ],
      ),
    );
  }

  /// تقدّم الهدف الحالي وسجل آخر ٧ أيام من مفاتيح اليوم المحفوظة أصلًا.
  Widget _buildProgressAndHistory(AppLocalizations l10n) {
    final week = _last7Days.length == 7 ? _last7Days : List.filled(7, 0);
    final total = TasbihStats.sum(week);
    final best = TasbihStats.bestDay(week);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
          horizontal: ThalabSpacing.xxxl, vertical: ThalabSpacing.xl),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: ThalabRadius.cardAll,
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.tasbihProgressLine(
                  '${TasbihStats.progressPercent(_tasbihCount, _tasbihTarget)}',
                  '${TasbihStats.remaining(_tasbihCount, _tasbihTarget)}',
                ),
                style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    fontWeight: FontWeight.bold,
                    color: _textColor),
              ),
              Text(
                l10n.tasbihWeekTotal('$total'),
                style: TextStyle(
                    fontSize: ThalabType.bodySm, color: thalabMuted(context)),
              ),
            ],
          ),
          const SizedBox(height: ThalabSpacing.md),
          ClipRRect(
            borderRadius: ThalabRadius.pillAll,
            child: LinearProgressIndicator(
              value: TasbihStats.progress(_tasbihCount, _tasbihTarget),
              minHeight: 6,
              backgroundColor: const Color(0xFFB83A18).withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation(const Color(0xFFB83A18)),
            ),
          ),
          const SizedBox(height: ThalabSpacing.xl),
          Semantics(
            label: l10n.tasbihHistorySemantics('$total', '$best'),
            child: ExcludeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < week.length; i++)
                    Expanded(
                      child: Column(
                        children: [
                          Text('${week[i]}',
                              style: TextStyle(
                                  fontSize: ThalabType.caption,
                                  fontWeight: i == week.length - 1
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: _textColor)),
                          const SizedBox(height: ThalabSpacing.xs),
                          AnimatedContainer(
                            duration: ThalabMotion.effective(
                                context, ThalabMotion.navItem),
                            curve: ThalabMotion.enter,
                            height: best == 0 ? 4 : 4 + 36 * (week[i] / best),
                            margin: const EdgeInsets.symmetric(
                                horizontal: ThalabSpacing.xs),
                            decoration: BoxDecoration(
                              color: i == week.length - 1
                                  ? const Color(0xFFB83A18)
                                  : const Color(0xFFB83A18)
                                      .withValues(alpha: 0.35),
                              borderRadius: ThalabRadius.pillAll,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: ThalabSpacing.sm),
          Text(l10n.tasbihLast7Days,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: ThalabType.caption, color: thalabMuted(context))),
        ],
      ),
    );
  }

  /// غلاف وصول للعدّاد: زر واحد يعلن الذكر والعدد والهدف.
  Widget _counterSemantics(Widget child) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.tasbihCounterSemantics(
        _allPhrases[_selectedPhraseIndex].text,
        '$_tasbihCount',
        '$_tasbihTarget',
      ),
      onTap: _incrementTasbih,
      child: ExcludeSemantics(child: child),
    );
  }

  Widget _buildBeadedRosaryWidget(double progress) {
    return _counterSemantics(GestureDetector(
      onTap: _incrementTasbih,
      child: AnimatedBuilder(
        animation: _beadAnimController,
        builder: (context, child) {
          final bounce =
              1.0 - (math.sin(_beadAnimController.value * math.pi) * 0.045);
          return Transform.scale(
            scale: bounce,
            child: SizedBox(
              width: 268,
              height: 268,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(268, 268),
                    painter: _TasbihBeadsPainter(
                      totalBeads: 33,
                      activeCount: _tasbihCount,
                      animPhase: _beadAnimController.value,
                      primaryColor: const Color(0xFFB83A18),
                      secondaryColor: const Color(0xFFD97724),
                    ),
                  ),
                  SizedBox(
                    width: 192,
                    height: 192,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                          begin: 0, end: progress.clamp(0.0, 1.0).toDouble()),
                      duration: ThalabMotion.effective(
                          context, ThalabMotion.navIndicator),
                      curve: ThalabMotion.enter,
                      builder: (_, v, __) => CircularProgressIndicator(
                        value: v,
                        strokeWidth: 4,
                        backgroundColor:
                            const Color(0xFFD59A2A).withValues(alpha: 0.14),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFFD59A2A)),
                      ),
                    ),
                  ),
                  Container(
                    width: 178,
                    height: 178,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2B231D), Color(0xFF4A3728)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: const Color(0xFFD59A2A),
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFFB83A18).withValues(alpha: 0.28),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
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
                            child: ScaleTransition(scale: anim, child: child),
                          ),
                          child: Text(
                            '$_tasbihCount',
                            key: ValueKey<int>(_tasbihCount),
                            style: const TextStyle(
                              color: Color(0xFFFFE6B8),
                              fontSize: 48,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$_tasbihCount / $_tasbihTarget',
                            style: const TextStyle(
                              color: Color(0xFFD59A2A),
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppLocalizations.of(context).tasbihTapToCount,
                          style:
                              TextStyle(color: Colors.white70, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ));
  }

  Widget _buildDigitalRingCounterWidget(double progress) {
    return _counterSemantics(GestureDetector(
      onTap: _incrementTasbih,
      child: AnimatedBuilder(
        animation: _beadAnimController,
        builder: (context, _) {
          final pressScale =
              1.0 - (math.sin(_beadAnimController.value * math.pi) * 0.04);
          return Transform.scale(
            scale: pressScale,
            child: Container(
              width: 235,
              height: 265,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1F242D), Color(0xFF323946)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(48),
                border: Border.all(color: const Color(0xFFB83A18), width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF9EB398),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: const Color(0xFF5A6956), width: 2.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'ROUND $_completedRounds',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E291C),
                              ),
                            ),
                            Text(
                              'TARGET $_tasbihTarget',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E291C),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _tasbihCount.toString().padLeft(4, '0'),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 38,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            color: Color(0xFF141E12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: Colors.white12,
                      valueColor:
                          AlwaysStoppedAnimation(const Color(0xFFB83A18)),
                    ),
                  ),
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFFB83A18),
                          const Color(0xFFF36B21)
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: Colors.white24, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFFB83A18).withValues(alpha: 0.45),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.fingerprint_rounded,
                      color: Colors.white,
                      size: 46,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ));
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _StatBadge({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: '$label: $value',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: highlight
                ? const Color(0xFFB83A18).withValues(alpha: 0.12)
                : Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: const TextStyle(
                    fontSize: 10.5, color: ThalabTheme.mutedSlate),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: highlight
                      ? const Color(0xFFB83A18)
                      : (isDark
                          ? ThalabTheme.darkTextPrimary
                          : ThalabTheme.darkSlate),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StyleToggleBtn extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _StyleToggleBtn({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: ThalabRadius.smAll,
          child: AnimatedContainer(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFB83A18) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color:
                      selected ? ThalabTheme.onAccent : ThalabTheme.mutedSlate,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: selected
                          ? ThalabTheme.onAccent
                          : (isDark
                              ? ThalabTheme.darkTextPrimary
                              : ThalabTheme.darkSlate),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TasbihBeadsPainter extends CustomPainter {
  final int totalBeads;
  final int activeCount;
  final double animPhase;
  final Color primaryColor;
  final Color secondaryColor;

  _TasbihBeadsPainter({
    required this.totalBeads,
    required this.activeCount,
    required this.animPhase,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = (size.width / 2) - 18;

    final stringPaint = Paint()
      ..color = const Color(0xFFD59A2A).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawCircle(center, ringRadius, stringPaint);

    final activeBeadIndex = activeCount % totalBeads;
    final stepAngle = (2 * math.pi) / totalBeads;
    final rotationOffset =
        (activeCount * stepAngle) + (animPhase * stepAngle * 0.35);

    for (int i = 0; i < totalBeads; i++) {
      final angle = -math.pi / 2 + (i * stepAngle) + rotationOffset;
      final bx = center.dx + math.cos(angle) * ringRadius;
      final by = center.dy + math.sin(angle) * ringRadius;
      final beadCenter = Offset(bx, by);

      final isDivider = i % 11 == 0;
      final isHighlighted = i == (activeBeadIndex % totalBeads);
      final beadRadius = isDivider ? 8.5 : (isHighlighted ? 8.0 : 6.4);

      final beadPaint = Paint()
        ..shader = RadialGradient(
          colors: isDivider
              ? [const Color(0xFFFFE082), const Color(0xFFB8860B)]
              : isHighlighted
                  ? [Colors.white, primaryColor]
                  : [primaryColor, secondaryColor],
          center: const Alignment(-0.35, -0.35),
        ).createShader(Rect.fromCircle(center: beadCenter, radius: beadRadius));

      canvas.drawCircle(beadCenter, beadRadius, beadPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TasbihBeadsPainter oldDelegate) =>
      oldDelegate.activeCount != activeCount ||
      oldDelegate.animPhase != animPhase;
}
