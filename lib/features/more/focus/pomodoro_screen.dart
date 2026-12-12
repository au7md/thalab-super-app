import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/haptics.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/ui_kit.dart';

/// متحكم المؤقت: singleton بيفضل شغّال حتى لو خرجت من الشاشة.
class FocusTimerController extends ChangeNotifier {
  FocusTimerController._();
  static final FocusTimerController instance = FocusTimerController._();

  static const ambient = <Map<String, String>>[
    {'id': 'none', 'label': 'بدون صوت', 'icon': '🔇', 'url': ''},
    {
      'id': 'rain',
      'label': 'مطر هادئ',
      'icon': '🌧️',
      'url':
          'https://cdn.pixabay.com/download/audio/2022/05/13/audio_257112ce99.mp3',
    },
    {
      'id': 'forest',
      'label': 'غابة',
      'icon': '🌿',
      'url':
          'https://cdn.pixabay.com/download/audio/2021/09/06/audio_37906725a5.mp3',
    },
    {
      'id': 'fire',
      'label': 'موقد دافئ',
      'icon': '🔥',
      'url':
          'https://cdn.pixabay.com/download/audio/2022/03/10/audio_c8c8a73467.mp3',
    },
  ];

  int workMin = 25;
  int breakMin = 5;
  bool isWork = true;
  int secondsLeft = 25 * 60;
  bool running = false;
  String? subject;
  String soundId = 'none';
  bool soundLoading = false;
  String? soundError;
  int sessionsThisRun = 0;

  Timer? _timer;
  AudioPlayer? _player;

  int get totalSeconds => (isWork ? workMin : breakMin) * 60;
  double get progress =>
      totalSeconds == 0 ? 0 : (1 - secondsLeft / totalSeconds).clamp(0.0, 1.0);

  void setSubject(String? s) {
    if (running) return;
    subject = s;
    notifyListeners();
  }

  void setWork(int min) {
    _reset(work: true, min: min);
  }

  void setBreak(int min) {
    _reset(work: false, min: min);
  }

  void _reset({required bool work, required int min}) {
    _timer?.cancel();
    running = false;
    isWork = work;
    if (work) {
      workMin = min;
    } else {
      breakMin = min;
    }
    secondsLeft = min * 60;
    notifyListeners();
  }

  void toggle() {
    Haptics.lightImpact();
    if (running) {
      _timer?.cancel();
      running = false;
      notifyListeners();
      return;
    }
    running = true;
    notifyListeners();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _tick() async {
    if (secondsLeft > 0) {
      secondsLeft--;
      notifyListeners();
      return;
    }
    _timer?.cancel();
    running = false;
    Haptics.heavyImpact();
    if (isWork) {
      sessionsThisRun++;
      await ThalabHubService.instance.completeFocusSession(
        minutes: workMin,
        linkedSubjectName: subject,
      );
      isWork = false;
      secondsLeft = breakMin * 60;
    } else {
      isWork = true;
      secondsLeft = workMin * 60;
    }
    notifyListeners();
  }

  void reset() {
    _timer?.cancel();
    running = false;
    secondsLeft = totalSeconds;
    notifyListeners();
  }

  Future<void> selectSound(String id, String url) async {
    Haptics.selectionClick();
    if (id == 'none' || soundId == id) {
      await _player?.stop();
      soundId = 'none';
      soundError = null;
      notifyListeners();
      return;
    }
    soundId = id;
    soundLoading = true;
    soundError = null;
    notifyListeners();
    try {
      _player ??= AudioPlayer();
      await _player!.setLoopMode(LoopMode.one);
      await _player!.setUrl(url);
      await _player!.play();
    } catch (_) {
      soundId = 'none';
      soundError = 'تعذر تشغيل الصوت المحيطي (تأكد من الإنترنت)';
    } finally {
      soundLoading = false;
      notifyListeners();
    }
  }

  /// يوقف الصوت لما تطفي التطبيق بالكامل (مش مجرد الخروج من الشاشة).
  Future<void> disposeAudio() async {
    await _player?.dispose();
    _player = null;
  }
}

/// واحة التركيز (بومودورو): المؤقت بيفضل شغّال بعد ما تخرج من الشاشة.
class PomodoroProScreen extends StatefulWidget {
  final String? initialSubject;
  const PomodoroProScreen({super.key, this.initialSubject});

  @override
  State<PomodoroProScreen> createState() => _PomodoroProScreenState();
}

class _PomodoroProScreenState extends State<PomodoroProScreen> {
  final _c = FocusTimerController.instance;
  final _hub = ThalabHubService.instance;
  static const _workPresets = [25, 45, 60];
  static const _breakPresets = [5, 10, 15];

  @override
  void initState() {
    super.initState();
    _hub.init();
    if (widget.initialSubject != null && !_c.running) {
      _c.setSubject(widget.initialSubject);
    }
  }

  String _mmss(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final teal = const Color(0xFF0D9488);
    final card = Theme.of(context).cardColor;
    final border = Theme.of(context).dividerColor;

    return AnimatedBuilder(
      animation: Listenable.merge([_c, _hub]),
      builder: (context, _) {
        final active = _c.isWork ? primary : teal;
        final subjects = _hub.subjects.map((e) => e['name'] as String).toList();
        final goal = _hub.dailyFocusGoalMinutes;
        final today = _hub.focusTodayMinutes;

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: const Text('واحة التركيز (بومودورو)')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
            children: [
              _box(
                card,
                border,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'اليوم: $today د من $goal د',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      '${(_hub.focusTodayProgress * 100).round()}%',
                      style: TextStyle(
                        color: primary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _box(
                card,
                border,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: subjects.contains(_c.subject) ? _c.subject : null,
                    hint: const Text('تركيز عام (بدون مادة)'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('تركيز عام (بدون مادة)'),
                      ),
                      ...subjects.map(
                        (n) => DropdownMenuItem<String?>(
                          value: n,
                          child: Text('📚 مذاكرة: $n'),
                        ),
                      ),
                    ],
                    onChanged: _c.running ? null : (v) => _c.setSubject(v),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _box(
                card,
                border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'أصوات التركيز الخلفية',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final s in FocusTimerController.ambient)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: ChoiceChip(
                                label: Text('${s['icon']} ${s['label']}'),
                                selected: _c.soundId == s['id'],
                                showCheckmark: false,
                                selectedColor: primary,
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _c.soundId == s['id']
                                      ? Colors.white
                                      : Theme.of(context).colorScheme.onSurface,
                                ),
                                onSelected: (_) =>
                                    _c.selectSound(s['id']!, s['url']!),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_c.soundLoading)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    if (_c.soundError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _c.soundError!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _box(
                card,
                border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'جلسة العمل (دقيقة)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _presetRow(
                      _workPresets,
                      _c.workMin,
                      _c.isWork,
                      primary,
                      _c.running ? null : _c.setWork,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'الاستراحة (دقيقة)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _presetRow(
                      _breakPresets,
                      _c.breakMin,
                      !_c.isWork,
                      teal,
                      _c.running ? null : _c.setBreak,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: SizedBox(
                  width: 230,
                  height: 230,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 220,
                        height: 220,
                        child: CircularProgressIndicator(
                          value: _c.progress,
                          strokeWidth: 11,
                          backgroundColor: border,
                          color: active,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _c.isWork ? 'تركيز' : 'استراحة',
                            style: TextStyle(
                              color: active,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _mmss(_c.secondsLeft),
                            style: const TextStyle(
                              fontSize: 44,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (_c.sessionsThisRun > 0)
                            Text(
                              'جلسات هذه الجولة: ${_c.sessionsThisRun}',
                              style: TextStyle(
                                fontSize: 11,
                                color: thalabMuted(context),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: active,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _c.toggle,
                      icon: Icon(
                        _c.running
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(_c.running ? 'إيقاف مؤقت' : 'ابدأ'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: _c.reset,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('إعادة'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'المؤقت بيفضل شغّال لما تخرج من الشاشة، والجلسة بتتسجل تلقائياً عند انتهائها.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: thalabMuted(context)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _box(Color card, Color border, {required Widget child}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: child,
      );

  Widget _presetRow(
    List<int> presets,
    int selected,
    bool modeActive,
    Color color,
    void Function(int)? onPick,
  ) {
    return Row(
      children: [
        for (final m in presets)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Center(child: Text('$m د')),
                selected: modeActive && selected == m,
                showCheckmark: false,
                selectedColor: color,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: (modeActive && selected == m)
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurface,
                ),
                onSelected: onPick == null ? null : (_) => onPick(m),
              ),
            ),
          ),
      ],
    );
  }
}
