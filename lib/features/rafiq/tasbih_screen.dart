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
import '../../core/fox_mascot.dart';
import '../../core/theme.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/ui_kit.dart';

class _TasbihPhraseItem {
  final String text;
  final int target;

  const _TasbihPhraseItem({required this.text, required this.target});
}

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
  int _todayTasbih = 0;
  Timer? _celebrateTimer;

  late AnimationController _beadAnimController;
  final List<_TasbihPhraseItem> _customPhrases = [];

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  static const List<_TasbihPhraseItem> _defaultPhrases = [
    _TasbihPhraseItem(text: 'سُبْحَانَ اللَّهِ', target: 33),
    _TasbihPhraseItem(text: 'الْحَمْدُ لِلَّهِ', target: 33),
    _TasbihPhraseItem(text: 'اللَّهُ أَكْبَرُ', target: 34),
    _TasbihPhraseItem(
        text: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
        target: 100),
    _TasbihPhraseItem(
        text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ',
        target: 100),
    _TasbihPhraseItem(
        text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
        target: 100),
    _TasbihPhraseItem(
        text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
        target: 100),
    _TasbihPhraseItem(
        text: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ', target: 100),
  ];

  static const List<int> _presetTargets = [33, 34, 99, 100, 500, 1000];

  List<_TasbihPhraseItem> get _allPhrases => [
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
    final savedCustom = prefs.getStringList('tasbih_custom_phrases') ?? [];
    final List<_TasbihPhraseItem> parsedCustom = [];
    for (final item in savedCustom) {
      final sep = item.lastIndexOf('::');
      if (sep > 0) {
        final txt = item.substring(0, sep);
        final tgt = int.tryParse(item.substring(sep + 2)) ?? 33;
        parsedCustom.add(_TasbihPhraseItem(text: txt, target: tgt));
      }
    }

    setState(() {
      _customPhrases
        ..clear()
        ..addAll(parsedCustom);
      _selectedStyleIndex = prefs.getInt('tasbih_style_idx') ?? 0;
      _vibrationEnabled = prefs.getBool('tasbih_vibration') ?? true;
      _selectedPhraseIndex = (prefs.getInt('tasbih_phrase_idx') ?? 0)
          .clamp(0, _allPhrases.length - 1);
      final target = prefs.getInt('tasbih_custom_target') ??
          _allPhrases[_selectedPhraseIndex].target;
      _tasbihTarget = target > 0 ? target : 33;

      final savedCurrent = prefs.getInt('tasbih_current') ?? 0;
      _tasbihCount = savedCurrent >= _tasbihTarget ? 0 : savedCurrent;
      _completedRounds = prefs.getInt('tasbih_rounds') ?? 0;
      _totalLifetimeTasbih = prefs.getInt('tasbih_lifetime') ?? 0;
      final now = DateTime.now();
      _todayTasbih = prefs.getInt(_dayKey(now)) ?? 0;
    });
  }

  /// مفتاح حفظ عدد اليوم.
  String _dayKey(DateTime d) => 'tasbih_daily_${d.year}_${d.month}_${d.day}';

  Future<void> _incrementTasbih() async {
    _beadAnimController.forward(from: 0.0);
    if (_vibrationEnabled) {
      Haptics.lightImpact();
    }

    final prefs = await SharedPreferences.getInstance();
    bool roundJustCompleted = false;

    final todayKey = _dayKey(DateTime.now());
    final newToday = (prefs.getInt(todayKey) ?? 0) + 1;
    await prefs.setInt(todayKey, newToday);
    setState(() {
      _todayTasbih = newToday;
    });

    setState(() {
      _totalLifetimeTasbih++;
      if (_tasbihCount + 1 >= _tasbihTarget) {
        _tasbihCount = 0;
        _completedRounds++;
        roundJustCompleted = true;
      } else {
        _tasbihCount++;
      }
    });

    if (roundJustCompleted) {
      if (_vibrationEnabled) Haptics.heavyImpact();
      _celebrateTimer?.cancel();
      setState(() => _celebrating = true);
      _celebrateTimer = Timer(const Duration(milliseconds: 3200), () {
        if (mounted) setState(() => _celebrating = false);
      });

      // إتمام الذكر ينقل تلقائياً للذكر التالي في القائمة (ويعود للأول بعد آخر ذكر).
      final phrases = _allPhrases;
      final nextIdx = (_selectedPhraseIndex + 1) % phrases.length;
      final nextTarget = phrases[nextIdx].target;
      setState(() {
        _selectedPhraseIndex = nextIdx;
        _tasbihTarget = nextTarget;
        _tasbihCount = 0;
        _completedRounds = 0;
      });
      await prefs.setInt('tasbih_phrase_idx', nextIdx);
      await prefs.setInt('tasbih_custom_target', nextTarget);
      await prefs.setInt('tasbih_current', 0);
      await prefs.setInt('tasbih_rounds', 0);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('تم إتمام الذكر، ننتقل إلى: ${phrases[nextIdx].text}')),
        );
      }
    }

    await prefs.setInt('tasbih_current', _tasbihCount);
    await prefs.setInt('tasbih_rounds', _completedRounds);
    await prefs.setInt('tasbih_lifetime', _totalLifetimeTasbih);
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
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _tasbihTarget = newTarget;
      _tasbihCount = 0;
    });
    await prefs.setInt('tasbih_custom_target', newTarget);
    await prefs.setInt('tasbih_current', 0);
  }

  void _openAddCustomPhraseDialog() {
    final textController = TextEditingController();
    int selectedTarget = 33;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: ThalabPalette.scrim(context),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => ThalabSheet(
          title: 'إضافة ذكر خاص',
          subtitle: 'الذكر بيتحفظ على الجهاز ويفضل معاك بعد ما تقفل التطبيق',
          padding: EdgeInsets.fromLTRB(
            18,
            8,
            18,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: textController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText:
                      'اكتب الذكر هنا (مثال: رَبِّ اغْفِرْ لِي وَتُبْ عَلَيَّ)...',
                  filled: true,
                  fillColor: ThalabPalette.surfaceSunken(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.inner),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('الهدف المطلوب للحلقة',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.inkSecondary(context))),
              const SizedBox(height: 8),
              LayoutBuilder(builder: (context, cons) {
                // ستة اختيارات في شبكة 3×2 متساوية بدل wrap بيخلي واحد لوحده.
                final w = (cons.maxWidth - 16) / 3;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _presetTargets.map((t) {
                    final active = selectedTarget == t;
                    return SizedBox(
                      width: w,
                      child: ChoiceChip(
                        label: Text('$t'),
                        selected: active,
                        selectedColor: ThalabPalette.accent(context),
                        backgroundColor: ThalabPalette.surfaceSunken(context),
                        labelStyle: TextStyle(
                          color: active
                              ? ThalabPalette.onAccent(context)
                              : _textColor,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) =>
                            setSheetState(() => selectedTarget = t),
                      ),
                    );
                  }).toList(),
                );
              }),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.inner),
                  ),
                ),
                onPressed: () async {
                  final txt = textController.text.trim();
                  if (txt.isEmpty) return;
                  final prefs = await SharedPreferences.getInstance();
                  setState(() {
                    _customPhrases.add(
                        _TasbihPhraseItem(text: txt, target: selectedTarget));
                    _selectedPhraseIndex = _allPhrases.length - 1;
                    _tasbihTarget = selectedTarget;
                    _tasbihCount = 0;
                    _completedRounds = 0;
                  });
                  final encoded = _customPhrases
                      .map((e) => '${e.text}::${e.target}')
                      .toList();
                  await prefs.setStringList('tasbih_custom_phrases', encoded);
                  await prefs.setInt('tasbih_phrase_idx', _selectedPhraseIndex);
                  await prefs.setInt('tasbih_custom_target', _tasbihTarget);
                  await prefs.setInt('tasbih_current', 0);
                  await prefs.setInt('tasbih_rounds', 0);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('حفظ وبدء التسبيح',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openTargetSelectorSheet() {
    final customTargetController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: ThalabPalette.scrim(context),
      builder: (ctx) => ThalabSheet(
        title: 'عدد حبات الحلقة',
        subtitle: 'الهدف اللي بتوقف عنده الحلقة وتُحسب لك دورة كاملة',
        padding: EdgeInsets.fromLTRB(
          18,
          8,
          18,
          MediaQuery.of(ctx).viewInsets.bottom + 26,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('الهدف الحالي',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.inkSecondary(context))),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color:
                        ThalabPalette.accent(context).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'الحالي: $_tasbihTarget',
                    style: TextStyle(
                      color: ThalabPalette.accentInk(context),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, cons) {
              final w = (cons.maxWidth - 20) / 3;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _presetTargets.map((target) {
                  final isSelected = _tasbihTarget == target;
                  return SizedBox(
                    width: w,
                    child: ChoiceChip(
                      label: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        child: Text(
                          '$target تسبيحة',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? ThalabPalette.onAccent(context)
                                : _textColor,
                          ),
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: ThalabPalette.accent(context),
                      backgroundColor: ThalabPalette.surfaceSunken(context),
                      onSelected: (_) async {
                        await _applyNewTarget(target);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    ),
                  );
                }).toList(),
              );
            }),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: customTargetController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      hintText: 'أو اكتب هدفاً مخصصاً (مثل 70)...',
                      filled: true,
                      fillColor: ThalabPalette.surfaceSunken(context),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(ThalabRadius.inner),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThalabPalette.accent(context),
                    foregroundColor: ThalabPalette.onAccent(context),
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
                  child: const Text('تطبيق',
                      style: TextStyle(fontWeight: FontWeight.bold)),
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
    final progress = (_tasbihCount / _tasbihTarget).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('السبحة الإلكترونية'),
        actions: [
          IconButton(
            tooltip: _vibrationEnabled ? 'إيقاف الاهتزاز' : 'تفعيل الاهتزاز',
            icon: Icon(
              _vibrationEnabled
                  ? Icons.vibration_rounded
                  : Icons.smartphone_rounded,
              color: _vibrationEnabled
                  ? ThalabPalette.accent(context)
                  : thalabMuted(context),
            ),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              setState(() => _vibrationEnabled = !_vibrationEnabled);
              await prefs.setBool('tasbih_vibration', _vibrationEnabled);
            },
          ),
          IconButton(
            tooltip: 'إضافة ذكر مخصص',
            icon: Icon(Icons.add_circle_outline_rounded,
                color: ThalabPalette.accent(context)),
            onPressed: _openAddCustomPhraseDialog,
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
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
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
                                return ChoiceChip(
                                  label: Text(
                                    phrases[idx].text,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: selected
                                          ? ThalabPalette.onAccent(context)
                                          : _textColor,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: ThalabPalette.accent(context),
                                  backgroundColor: _cardBg,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    side: BorderSide(
                                      color: selected
                                          ? ThalabPalette.accent(context)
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
                                      _completedRounds = 0;
                                    });
                                    await prefs.setInt(
                                        'tasbih_phrase_idx', idx);
                                    await prefs.setInt(
                                        'tasbih_custom_target', newTarget);
                                    await prefs.setInt('tasbih_current', 0);
                                    await prefs.setInt('tasbih_rounds', 0);
                                  },
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          ThalabCard(
                            // لون التمييز مش لون النطاق: الزيتي بيخانق
                            // البرتقالي اللي الشاشة كلها ماشية عليه.
                            signature: ThalabPalette.accent(context),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            child: Column(
                              children: [
                                // الذكر هو البطل هنا: مفيش ماسكوت فوقه.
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
                                      label: 'الدورات',
                                      value: '$_completedRounds',
                                    ),
                                    InkWell(
                                      onTap: _openTargetSelectorSheet,
                                      borderRadius: BorderRadius.circular(12),
                                      child: _StatBadge(
                                        label: 'الهدف',
                                        value: '$_tasbihCount / $_tasbihTarget',
                                        highlight: true,
                                      ),
                                    ),
                                    _StatBadge(
                                      label: 'اليوم',
                                      value: '$_todayTasbih',
                                    ),
                                    _StatBadge(
                                      label: 'الإجمالي العام',
                                      value: '$_totalLifetimeTasbih',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: ThalabPalette.surfaceSunken(context),
                              borderRadius:
                                  BorderRadius.circular(ThalabRadius.inner + 2),
                              border: Border.all(
                                  color: ThalabPalette.line(context)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _StyleToggleBtn(
                                    title: 'سبحة الخرز التفاعلية',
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
                                    title: 'خاتم التسبيح الرقمي',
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
                                  foregroundColor:
                                      ThalabPalette.accent(context),
                                  side: BorderSide(
                                      color: ThalabPalette.accent(context)),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 11),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                          ThalabRadius.pill)),
                                ),
                                onPressed: _resetTasbih,
                                icon:
                                    const Icon(Icons.refresh_rounded, size: 19),
                                label: const Text('تصفير العداد',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 12),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _textColor,
                                  side: BorderSide(color: _borderColor),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 11),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                          ThalabRadius.pill)),
                                ),
                                onPressed: _openTargetSelectorSheet,
                                icon: Icon(Icons.flag_rounded,
                                    size: 19,
                                    color: ThalabPalette.accent(context)),
                                label: Text('الهدف: $_tasbihTarget',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ))),
          if (_celebrating) Positioned.fill(child: FoxConfetti()),
        ],
      ),
    );
  }

  Widget _buildBeadedRosaryWidget(double progress) {
    return GestureDetector(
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
                      primaryColor: ThalabPalette.accent(context),
                      secondaryColor: const Color(0xFFD97724),
                    ),
                  ),
                  SizedBox(
                    width: 192,
                    height: 192,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                          begin: 0, end: progress.clamp(0.0, 1.0).toDouble()),
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => CircularProgressIndicator(
                        value: v,
                        strokeWidth: 4,
                        backgroundColor:
                            const Color(0xFFD4AF37).withValues(alpha: 0.14),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFFD4AF37)),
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
                        color: const Color(0xFFD4AF37),
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: ThalabPalette.accent(context)
                              .withValues(alpha: 0.28),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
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
                              color: Color(0xFFD4AF37),
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'المس للتسبيح',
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
    );
  }

  Widget _buildDigitalRingCounterWidget(double progress) {
    return GestureDetector(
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
                border:
                    Border.all(color: ThalabPalette.accent(context), width: 3),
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
                          AlwaysStoppedAnimation(ThalabPalette.accent(context)),
                    ),
                  ),
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          ThalabPalette.accent(context),
                          ThalabPalette.accentBright(context)
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: Colors.white24, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: ThalabPalette.accent(context)
                              .withValues(alpha: 0.45),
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
    );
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
    final accent = ThalabPalette.accent(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlight
            ? accent.withValues(alpha: isDark ? 0.18 : 0.10)
            : ThalabPalette.surfaceSunken(context),
        borderRadius: BorderRadius.circular(ThalabRadius.inner),
        border: Border.all(
            color: highlight
                ? accent.withValues(alpha: isDark ? 0.45 : 0.30)
                : ThalabPalette.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: ThalabPalette.inkTertiary(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              height: 1.1,
              color: highlight
                  ? ThalabPalette.accentInk(context)
                  : ThalabPalette.ink(context),
            ),
          ),
        ],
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ThalabRadius.inner - 2),
      child: AnimatedContainer(
        duration: ThalabMotion.respect(context, ThalabMotion.base),
        curve: ThalabMotion.standard,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? ThalabPalette.accent(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(ThalabRadius.inner - 2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? ThalabPalette.onAccent(context)
                  : ThalabTheme.mutedSlate,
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
                      ? ThalabPalette.onAccent(context)
                      : (isDark
                          ? ThalabTheme.darkTextPrimary
                          : ThalabTheme.darkSlate),
                ),
              ),
            ),
          ],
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
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.55)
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
