import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../rafiq/adhkar_screen.dart';
import '../../rafiq/quran_screen.dart';

// =========================================================================
// 1. واحة التركيز (بومودورو متكامل مع المواد الدراسية + أصوات التركيز المحيطية)
// =========================================================================
class PomodoroProScreen extends StatefulWidget {
  final String? initialSubject;
  const PomodoroProScreen({super.key, this.initialSubject});

  @override
  State<PomodoroProScreen> createState() => _PomodoroProScreenState();
}

class _PomodoroProScreenState extends State<PomodoroProScreen> {
  final _hub = ThalabHubService.instance;
  final List<int> _workPresets = [25, 45, 60];
  final List<int> _breakPresets = [5, 10, 15];

  int _selectedWorkMin = 25;
  int _selectedBreakMin = 5;
  bool _isWorkMode = true;
  int _secondsLeft = 25 * 60;
  bool _isRunning = false;
  String? _selectedSubject;
  Timer? _timer;

  // أصوات التركيز المحيطية (Ambient Focus Audio)
  AudioPlayer? _ambientPlayer;
  String _selectedSoundId = 'none';
  bool _soundLoading = false;

  static const List<Map<String, String>> _ambientSounds = [
    {'id': 'none', 'label': 'بدون صوت', 'icon': '🔇', 'url': ''},
    {
      'id': 'rain',
      'label': 'مطر هادئ',
      'icon': '🌧️',
      'url': 'https://cdn.pixabay.com/download/audio/2022/05/13/audio_257112ce99.mp3'
    },
    {
      'id': 'forest',
      'label': 'طبيعة وغابة',
      'icon': '🌿',
      'url': 'https://cdn.pixabay.com/download/audio/2021/09/06/audio_37906725a5.mp3'
    },
    {
      'id': 'fire',
      'label': 'موقد دافئ',
      'icon': '🔥',
      'url': 'https://cdn.pixabay.com/download/audio/2022/03/10/audio_c8c8a73467.mp3'
    },
  ];

  @override
  void initState() {
    super.initState();
    _selectedSubject = widget.initialSubject;
    _hub.init();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ambientPlayer?.dispose();
    super.dispose();
  }

  Future<void> _selectAmbientSound(String id, String url) async {
    Haptics.selectionClick();
    if (id == 'none' || _selectedSoundId == id) {
      await _ambientPlayer?.stop();
      setState(() {
        _selectedSoundId = 'none';
        _soundLoading = false;
      });
      return;
    }

    setState(() {
      _selectedSoundId = id;
      _soundLoading = true;
    });

    try {
      _ambientPlayer ??= AudioPlayer();
      await _ambientPlayer!.setLoopMode(LoopMode.one);
      await _ambientPlayer!.setUrl(url);
      await _ambientPlayer!.play();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('تعذر تشغيل الصوت المحيطي (تأكد من الاتصال بالإنترنت)')),
        );
        setState(() => _selectedSoundId = 'none');
      }
    } finally {
      if (mounted) setState(() => _soundLoading = false);
    }
  }

  void _selectWorkMinutes(int min) {
    _timer?.cancel();
    setState(() {
      _selectedWorkMin = min;
      _isWorkMode = true;
      _isRunning = false;
      _secondsLeft = min * 60;
    });
  }

  void _selectBreakMinutes(int min) {
    _timer?.cancel();
    setState(() {
      _selectedBreakMin = min;
      _isWorkMode = false;
      _isRunning = false;
      _secondsLeft = min * 60;
    });
  }

  void _toggleTimer() {
    Haptics.lightImpact();
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (t) async {
        if (_secondsLeft > 0) {
          setState(() => _secondsLeft--);
        } else {
          t.cancel();
          Haptics.heavyImpact();
          setState(() => _isRunning = false);
          if (_isWorkMode) {
            await _hub.completeFocusSession(
              minutes: _selectedWorkMin,
              linkedSubjectName: _selectedSubject,
            );
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _selectedSubject != null
                        ? 'أتممت $_selectedWorkMin دقيقة في "$_selectedSubject" وتم تحديث تقدمك ✓'
                        : 'أتممت جلسة تركيز بنجاح! حان وقت الاستراحة ✓',
                  ),
                ),
              );
            }
            _selectBreakMinutes(_selectedBreakMin);
          } else {
            _selectWorkMinutes(_selectedWorkMin);
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final total = (_isWorkMode ? _selectedWorkMin : _selectedBreakMin) * 60;
        final progress =
            total > 0 ? (1.0 - (_secondsLeft / total)).clamp(0.0, 1.0) : 0.0;
        final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
        final s = (_secondsLeft % 60).toString().padLeft(2, '0');
        final activeColor = _isWorkMode ? primary : const Color(0xFF0D9488);
        final subjectNames =
            _hub.subjects.map((e) => e['name'] as String).toList();

        return Scaffold(backgroundColor: Colors.transparent, 
          appBar: AppBar(title: const Text('واحة التركيز (بومودورو)')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
            children: [
              // ربط الجلسة بمادة دراسية
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: primary.withOpacity(0.4)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: subjectNames.contains(_selectedSubject)
                        ? _selectedSubject
                        : null,
                    hint: Row(
                      children: [
                        Icon(Icons.link_rounded, color: primary, size: 20),
                        const SizedBox(width: 8),
                        const Text('ربط الجلسة بمادة دراسية (اختياري)',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('تركيز عام (بدون مادة)'),
                      ),
                      ...subjectNames.map(
                        (name) => DropdownMenuItem<String?>(
                          value: name,
                          child: Text('📚 مذاكرة: $name'),
                        ),
                      ),
                    ],
                    onChanged: _isRunning
                        ? null
                        : (v) => setState(() => _selectedSubject = v),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // شريط أصوات التركيز المحيطية (Ambient Focus Sounds)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.headphones_rounded, color: primary, size: 18),
                        const SizedBox(width: 6),
                        const Text('أصوات التركيز الخلفية (Ambient)',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12.5)),
                        if (_soundLoading) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: primary),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _ambientSounds.map((snd) {
                          final active = _selectedSoundId == snd['id'];
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: ChoiceChip(
                              label: Text('${snd['icon']} ${snd['label']}'),
                              selected: active,
                              selectedColor: primary,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: active
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                              onSelected: (_) => _selectAmbientSound(
                                  snd['id']!, snd['url']!),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // إعدادات الوقت
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('جلسات العمل (دقيقة)',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 8),
                    Row(
                      children: _workPresets.map((min) {
                        final selected = _isWorkMode && _selectedWorkMin == min;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              label: Center(child: Text('$min د')),
                              selected: selected,
                              selectedColor: primary,
                              labelStyle: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (_) => _selectWorkMinutes(min),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    const Text('مدة الاستراحة (دقيقة)',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 8),
                    Row(
                      children: _breakPresets.map((min) {
                        final selected =
                            !_isWorkMode && _selectedBreakMin == min;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              label: Center(child: Text('$min د')),
                              selected: selected,
                              selectedColor: const Color(0xFF0D9488),
                              labelStyle: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (_) => _selectBreakMinutes(min),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // حلقة المؤقت
              Center(
                child: Container(
                  width: 242,
                  height: 242,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).cardColor,
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withOpacity(0.15),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 218,
                        height: 218,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 11,
                          backgroundColor: Theme.of(context).dividerColor,
                          color: activeColor,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: activeColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _isWorkMode ? 'تركيز عميق' : 'استراحة هادئة',
                              style: TextStyle(
                                color: activeColor,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '$m:$s',
                            style: const TextStyle(
                              fontSize: 46,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                            ),
                          ),
                          if (_selectedSubject != null && _isWorkMode)
                            Text(
                              _selectedSubject!,
                              style: TextStyle(
                                  fontSize: 11, color: thalabMuted(context)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // أزرار التحكم
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    iconSize: 30,
                    tooltip: 'إعادة ضبط',
                    icon: const Icon(Icons.refresh_rounded,
                        color: ThalabTheme.mutedSlate),
                    onPressed: () => _isWorkMode
                        ? _selectWorkMinutes(_selectedWorkMin)
                        : _selectBreakMinutes(_selectedBreakMin),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: activeColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22)),
                    ),
                    onPressed: _toggleTimer,
                    icon: Icon(_isRunning
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded),
                    label: Text(
                      _isRunning ? 'إيقاف مؤقت' : 'ابدأ الجلسة',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // إحصائيات التركيز الموحدة
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _focusStat(
                        'الجلسات المكتملة', '${_hub.pomodoroCount} جلسة'),
                    Container(
                        width: 1,
                        height: 30,
                        color: Theme.of(context).dividerColor),
                    _focusStat(
                        'إجمالي التركيز', '${_hub.totalFocusMinutes} دقيقة'),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _focusStat(String label, String val) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        Text(val,
            style: TextStyle(
                color: primary, fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11.5, color: thalabMuted(context))),
      ],
    );
  }
}

// =========================================================================
// 3. متتبع العادات والمهام المتكامل (مربوط بـ ThalabHubService)
// =========================================================================
class IntegratedHabitScreen extends StatefulWidget {
  const IntegratedHabitScreen({super.key});

  @override
  State<IntegratedHabitScreen> createState() => _IntegratedHabitScreenState();
}

class _IntegratedHabitScreenState extends State<IntegratedHabitScreen> {
  final _hub = ThalabHubService.instance;
  final TextEditingController _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _hub.init();
  }

  void _openLinkedTask(String? route) {
    if (route == 'adhkar') {
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const AdhkarScreen()));
    } else if (route == 'quran') {
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const QuranScreen()));
    } else if (route == 'pomodoro') {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => const PomodoroProScreen()));
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final doneCount = _hub.completedHabitsCount;
        final total = _hub.habits.length;
        final pct = _hub.habitsProgress;

        return Scaffold(backgroundColor: Colors.transparent, 
          appBar: AppBar(title: const Text('متتبع العادات والمهام')),
          body: Column(
            children: [
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('إنجاز اليوم',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        Text('$doneCount من $total',
                            style: TextStyle(
                                color: primary, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: pct,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: Theme.of(context).dividerColor,
                      color: primary,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        decoration: InputDecoration(
                          hintText: 'أضف عادة جديدة...',
                          filled: true,
                          fillColor: Theme.of(context).cardColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                                color: Theme.of(context).dividerColor),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: primary),
                      onPressed: () {
                        final t = _ctrl.text.trim();
                        if (t.isNotEmpty) {
                          _hub.addHabit(t);
                          _ctrl.clear();
                        }
                      },
                      icon: const Icon(Icons.add_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: _hub.habits.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final item = _hub.habits[i];
                    final done = item['done'] == true;
                    final route = item['route'] as String?;
                    return Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: done
                              ? primary
                              : Theme.of(context).dividerColor,
                        ),
                      ),
                      child: ListTile(
                        leading: Checkbox(
                          activeColor: primary,
                          value: done,
                          onChanged: (v) {
                            Haptics.selectionClick();
                            _hub.toggleHabit(i, v ?? false);
                          },
                        ),
                        title: Text(
                          item['title'],
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            decoration:
                                done ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (route != null)
                              TextButton(
                                onPressed: () => _openLinkedTask(route),
                                child: Text('انتقل',
                                    style: TextStyle(
                                        color: primary,
                                        fontWeight: FontWeight.bold)),
                              ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.redAccent, size: 20),
                              onPressed: () => _hub.removeHabit(i),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
