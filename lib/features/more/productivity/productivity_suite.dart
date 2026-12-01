import 'dart:async';
import 'package:flutter/material.dart';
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
// 1. واحة التركيز (بومودورو متكامل مع المواد الدراسية والعادات)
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

  @override
  void initState() {
    super.initState();
    _selectedSubject = widget.initialSubject;
    _hub.init();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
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
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final total = (_isWorkMode ? _selectedWorkMin : _selectedBreakMin) * 60;
        final progress = total > 0 ? (1.0 - (_secondsLeft / total)).clamp(0.0, 1.0) : 0.0;
        final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
        final s = (_secondsLeft % 60).toString().padLeft(2, '0');
        final activeColor = _isWorkMode ? ThalabTheme.foxOrange : const Color(0xFF0D9488);
        final subjectNames = _hub.subjects.map((e) => e['name'] as String).toList();

        return Scaffold(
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
                  border: Border.all(color: ThalabTheme.foxOrange.withOpacity(0.4)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: subjectNames.contains(_selectedSubject) ? _selectedSubject : null,
                    hint: const Row(
                      children: [
                        Icon(Icons.link_rounded, color: ThalabTheme.foxOrange, size: 20),
                        SizedBox(width: 8),
                        Text('ربط الجلسة بمادة دراسية (اختياري)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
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
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
                              selectedColor: ThalabTheme.foxOrange,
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
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 8),
                    Row(
                      children: _breakPresets.map((min) {
                        final selected = !_isWorkMode && _selectedBreakMin == min;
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
              const SizedBox(height: 24),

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
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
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
                              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // أزرار التحكم
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    iconSize: 30,
                    tooltip: 'إعادة ضبط',
                    icon: const Icon(Icons.refresh_rounded, color: ThalabTheme.mutedSlate),
                    onPressed: () => _isWorkMode
                        ? _selectWorkMinutes(_selectedWorkMin)
                        : _selectBreakMinutes(_selectedBreakMin),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: activeColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                    ),
                    onPressed: _toggleTimer,
                    icon: Icon(_isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    label: Text(
                      _isRunning ? 'إيقاف مؤقت' : 'ابدأ الجلسة',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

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
                    _focusStat('الجلسات المكتملة', '${_hub.pomodoroCount} جلسة'),
                    Container(width: 1, height: 30, color: Theme.of(context).dividerColor),
                    _focusStat('إجمالي التركيز', '${_hub.totalFocusMinutes} دقيقة'),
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
    return Column(
      children: [
        Text(val,
            style: const TextStyle(
                color: ThalabTheme.foxOrange, fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11.5, color: thalabMuted(context))),
      ],
    );
  }
}

// =========================================================================
// 2. خزنة الملاحظات السرية (مع بصمة حقيقية LocalAuthentication وتصنيفات)
// =========================================================================
class SecureNotesVaultScreen extends StatefulWidget {
  const SecureNotesVaultScreen({super.key});

  @override
  State<SecureNotesVaultScreen> createState() => _SecureNotesVaultScreenState();
}

class _SecureNotesVaultScreenState extends State<SecureNotesVaultScreen> {
  final _hub = ThalabHubService.instance;
  final LocalAuthentication _localAuth = LocalAuthentication();

  bool _isUnlocked = false;
  String? _savedPin;
  bool _biometricEnabled = false;
  String _enteredPin = '';
  String _selectedTag = 'الكل';

  @override
  void initState() {
    super.initState();
    _initVault();
  }

  Future<void> _initVault() async {
    await _hub.init();
    final prefs = await SharedPreferences.getInstance();
    final pin = prefs.getString('vault_pin_code');
    final bio = prefs.getBool('vault_biometric_enabled') ?? false;
    if (mounted) {
      setState(() {
        _savedPin = pin;
        _biometricEnabled = bio;
      });
      if (bio && pin != null) {
        _authenticateBiometric();
      }
    }
  }

  Future<void> _authenticateBiometric() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics || await _localAuth.isDeviceSupported();
      if (!canCheck) return;
      final didAuth = await _localAuth.authenticate(
        localizedReason: 'افتح خزنة ملاحظات الثعلب السرية',
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
      if (didAuth && mounted) {
        Haptics.mediumImpact();
        setState(() => _isUnlocked = true);
      }
    } catch (_) {}
  }

  void _onDigitTap(String digit) async {
    Haptics.selectionClick();
    if (_enteredPin.length >= 4) return;
    setState(() => _enteredPin += digit);

    if (_enteredPin.length == 4) {
      final prefs = await SharedPreferences.getInstance();
      if (_savedPin == null) {
        await prefs.setString('vault_pin_code', _enteredPin);
        setState(() {
          _savedPin = _enteredPin;
          _isUnlocked = true;
          _enteredPin = '';
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم تعيين الرقم السري للخزنة بنجاح ✓')),
          );
        }
      } else if (_enteredPin == _savedPin) {
        setState(() {
          _isUnlocked = true;
          _enteredPin = '';
        });
      } else {
        Haptics.heavyImpact();
        setState(() => _enteredPin = '');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('الرقم السري غير صحيح، حاول مجدداً')),
          );
        }
      }
    }
  }

  void _openWriteNoteSheet() {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String noteTag = 'شخصي';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ملاحظة سرية جديدة',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: ['شخصي', 'دراسة', 'إيمانيات', 'أفكار'].map((t) {
                  final active = noteTag == t;
                  return ChoiceChip(
                    label: Text(t),
                    selected: active,
                    selectedColor: ThalabTheme.foxOrange,
                    labelStyle: TextStyle(
                      color: active ? Colors.white : Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (_) => setSheetState(() => noteTag = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  hintText: 'عنوان الملاحظة...',
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bodyCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'اكتب تفاصيل ملاحظتك هنا...',
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThalabTheme.foxOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty && bodyCtrl.text.trim().isEmpty) return;
                    await _hub.addNote(titleCtrl.text, bodyCtrl.text, tag: noteTag);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('حفظ في الخزنة',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isUnlocked) {
      return Scaffold(
        appBar: AppBar(title: const Text('خزنة الملاحظات السرية')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_rounded, size: 54, color: ThalabTheme.foxOrange),
              const SizedBox(height: 14),
              Text(
                _savedPin == null
                    ? 'أنشئ رقماً سرياً (4 أرقام) لحماية ملاحظاتك'
                    : 'أدخل الرقم السري أو استخدم البصمة لفتح الخزنة',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (i) {
                  final filled = i < _enteredPin.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled ? ThalabTheme.foxOrange : Colors.transparent,
                      border: Border.all(color: ThalabTheme.foxOrange, width: 2),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 28),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 16,
                childAspectRatio: 1.45,
                children: [
                  ...List.generate(9, (i) => '${i + 1}').map((d) {
                    return ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).cardColor,
                        foregroundColor: Theme.of(context).colorScheme.onSurface,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: () => _onDigitTap(d),
                      child: Text(d,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    );
                  }),
                  if (_savedPin != null)
                    IconButton(
                      tooltip: 'الفتح بالبصمة',
                      icon: const Icon(Icons.fingerprint_rounded,
                          size: 34, color: ThalabTheme.foxOrange),
                      onPressed: _authenticateBiometric,
                    )
                  else
                    const SizedBox.shrink(),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).cardColor,
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () => _onDigitTap('0'),
                    child: const Text('0',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.backspace_outlined, color: ThalabTheme.mutedSlate),
                    onPressed: () {
                      if (_enteredPin.isNotEmpty) {
                        setState(() =>
                            _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1));
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final filtered = _selectedTag == 'الكل'
            ? _hub.notes
            : _hub.notes.where((n) => (n['tag'] ?? 'شخصي') == _selectedTag).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('خزنة الملاحظات'),
            actions: [
              IconButton(
                tooltip: _biometricEnabled ? 'تعطيل الفتح التلقائي بالبصمة' : 'تفعيل البصمة',
                icon: Icon(
                  Icons.fingerprint_rounded,
                  color: _biometricEnabled ? ThalabTheme.foxOrange : ThalabTheme.mutedSlate,
                ),
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  setState(() => _biometricEnabled = !_biometricEnabled);
                  await prefs.setBool('vault_biometric_enabled', _biometricEnabled);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(_biometricEnabled
                            ? 'تم تفعيل الفتح بالبصمة ✓'
                            : 'تم إيقاف الفتح التلقائي بالبصمة'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          body: Stack(
            children: [
              Column(
                children: [
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: ['الكل', 'شخصي', 'دراسة', 'إيمانيات', 'أفكار'].map((tag) {
                        final active = _selectedTag == tag;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text(tag),
                            selected: active,
                            selectedColor: ThalabTheme.foxOrange,
                            labelStyle: TextStyle(
                              color: active
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurface,
                            ),
                            onSelected: (_) => setState(() => _selectedTag = tag),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const FoxEmptyState(
                            mood: FoxMood.sleepy,
                            title: 'لا توجد ملاحظات هنا 🔒',
                            subtitle: 'اضغط على القلم بالأسفل لإضافة ملاحظة سرية جديدة.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final n = filtered[i];
                              final realIndex = _hub.notes.indexOf(n);
                              return Container(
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
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: ThalabTheme.foxOrange.withOpacity(0.14),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            n['tag'] ?? 'شخصي',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              color: ThalabTheme.foxOrange,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(n['title'] ?? '',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold, fontSize: 15)),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded,
                                              color: Colors.redAccent, size: 20),
                                          onPressed: () => _hub.removeNote(realIndex),
                                        ),
                                      ],
                                    ),
                                    if ((n['body'] ?? '').toString().isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(n['body'],
                                          style: TextStyle(
                                              color: thalabMuted(context), height: 1.4)),
                                    ],
                                    const SizedBox(height: 8),
                                    Text(n['date'] ?? '',
                                        style: const TextStyle(
                                            fontSize: 11, color: ThalabTheme.foxOrange)),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
              Positioned(
                left: 20,
                bottom: 24,
                child: FloatingActionButton(
                  backgroundColor: ThalabTheme.foxOrange,
                  foregroundColor: Colors.white,
                  onPressed: _openWriteNoteSheet,
                  child: const Icon(Icons.edit_rounded, size: 26),
                ),
              ),
            ],
          ),
        );
      },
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
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AdhkarScreen()));
    } else if (route == 'quran') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const QuranScreen()));
    } else if (route == 'pomodoro') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const PomodoroProScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final doneCount = _hub.completedHabitsCount;
        final total = _hub.habits.length;
        final pct = _hub.habitsProgress;

        return Scaffold(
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
                        const Text('إنجاز اليوم', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text('$doneCount من $total',
                            style: const TextStyle(
                                color: ThalabTheme.foxOrange, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: pct,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: Theme.of(context).dividerColor,
                      color: ThalabTheme.foxOrange,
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
                            borderSide: BorderSide(color: Theme.of(context).dividerColor),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: ThalabTheme.foxOrange),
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
                          color: done ? ThalabTheme.foxOrange : Theme.of(context).dividerColor,
                        ),
                      ),
                      child: ListTile(
                        leading: Checkbox(
                          activeColor: ThalabTheme.foxOrange,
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
                            decoration: done ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (route != null)
                              TextButton(
                                onPressed: () => _openLinkedTask(route),
                                child: const Text('انتقل',
                                    style: TextStyle(
                                        color: ThalabTheme.foxOrange,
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
