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
// 2. خزنة الثعلب الذكية (ملاحظات مشفرة + حسابات سرية + تدمير ذاتي + كبسولة الزمن)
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
  String _searchQuery = '';
  int _vaultTab = 0; // 0: الملاحظات والحسابات، 1: كبسولة الزمن
  final Set<String> _revealedPasswords = {};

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
      final canCheck = await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (!canCheck) return;
      final didAuth = await _localAuth.authenticate(
        localizedReason: 'افتح خزنة الثعلب السرية',
        options:
            const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
      if (didAuth && mounted) {
        Haptics.mediumImpact();
        setState(() => _isUnlocked = true);
      }
    } catch (e) {
      // لا نبتلع الخطأ: يظهر في logcat ويسهّل تشخيص مشاكل البصمة
      debugPrint('Biometric auth failed: $e');
    }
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
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();

    String noteTag = 'شخصي';
    bool isSecretAccount = false;
    bool pinned = false;
    int? expiresHours;

    final primary = Theme.of(context).colorScheme.primary;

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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSecretAccount
                          ? 'حفظ حساب / كلمة مرور سرية'
                          : 'ملاحظة سرية جديدة',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                    IconButton(
                      tooltip: pinned ? 'إلغاء التثبيت' : 'تثبيت في الأعلى',
                      icon: Icon(
                        pinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        color: pinned ? primary : ThalabTheme.mutedSlate,
                      ),
                      onPressed: () => setSheetState(() => pinned = !pinned),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // تبديل نوع الإدخال (ملاحظة عادية / حساب سري)
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('📝 ملاحظة مشفرة')),
                        selected: !isSecretAccount,
                        selectedColor: primary,
                        labelStyle: TextStyle(
                          color: !isSecretAccount
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) =>
                            setSheetState(() => isSecretAccount = false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('🔑 حساب / باسورد')),
                        selected: isSecretAccount,
                        selectedColor: primary,
                        labelStyle: TextStyle(
                          color: isSecretAccount
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) => setSheetState(() {
                          isSecretAccount = true;
                          noteTag = 'حسابات';
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (!isSecretAccount) ...[
                  Wrap(
                    spacing: 8,
                    children: ['شخصي', 'دراسة', 'إيمانيات', 'أفكار'].map((t) {
                      final active = noteTag == t;
                      return ChoiceChip(
                        label: Text(t),
                        selected: active,
                        selectedColor: primary,
                        labelStyle: TextStyle(
                          color: active
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                        onSelected: (_) => setSheetState(() => noteTag = t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                ],

                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    hintText: isSecretAccount
                        ? 'اسم الموقع أو التطبيق (مثال: حساب الجامعة)...'
                        : 'عنوان الملاحظة...',
                    filled: true,
                    fillColor: Theme.of(context).cardColor,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),

                if (isSecretAccount) ...[
                  TextField(
                    controller: userCtrl,
                    decoration: InputDecoration(
                      hintText: 'اسم المستخدم أو البريد الإلكتروني...',
                      prefixIcon: const Icon(Icons.alternate_email_rounded),
                      filled: true,
                      fillColor: Theme.of(context).cardColor,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    decoration: InputDecoration(
                      hintText: 'كلمة المرور السرية...',
                      prefixIcon: const Icon(Icons.key_rounded),
                      filled: true,
                      fillColor: Theme.of(context).cardColor,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                TextField(
                  controller: bodyCtrl,
                  maxLines: isSecretAccount ? 2 : 4,
                  decoration: InputDecoration(
                    hintText: isSecretAccount
                        ? 'ملاحظات إضافية (اختياري)...'
                        : 'اكتب تفاصيل ملاحظتك هنا...',
                    filled: true,
                    fillColor: Theme.of(context).cardColor,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 12),

                // خيار التدمير الذاتي المؤقت
                Row(
                  children: [
                    Icon(Icons.timer_off_rounded, size: 18, color: primary),
                    const SizedBox(width: 6),
                    const Text('حذف تلقائي بعد:',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    DropdownButton<int?>(
                      value: expiresHours,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('دائمة')),
                        DropdownMenuItem(value: 1, child: Text('ساعة واحدة')),
                        DropdownMenuItem(value: 24, child: Text('24 ساعة')),
                        DropdownMenuItem(value: 168, child: Text('7 أيام')),
                      ],
                      onChanged: (v) =>
                          setSheetState(() => expiresHours = v),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () async {
                      if (titleCtrl.text.trim().isEmpty &&
                          bodyCtrl.text.trim().isEmpty &&
                          passCtrl.text.trim().isEmpty) {
                        return;
                      }
                      await _hub.addNote(
                        titleCtrl.text,
                        bodyCtrl.text,
                        tag: isSecretAccount ? 'حسابات' : noteTag,
                        pinned: pinned,
                        isSecretAccount: isSecretAccount,
                        secretUser: userCtrl.text.trim(),
                        secretPass: passCtrl.text.trim(),
                        expiresInHours: expiresHours,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.lock_rounded),
                    label: const Text('حفظ وتشفير في الخزنة',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openCreateCapsuleSheet() {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    DateTime unlockDate = DateTime.now().add(const Duration(days: 30));
    final primary = Theme.of(context).colorScheme.primary;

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
              const Text('⏳ إنشاء كبسولة زمنية للمستقبل',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(
                'اكتب رسالة أو هدفاً لنفسك المستقبلية، وستظل مغلقة حتى يحين موعد فتحها.',
                style: TextStyle(fontSize: 12, color: thalabMuted(context)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  hintText: 'عنوان الكبسولة (مثال: رسالتي بعد التخرج)...',
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: msgCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'اكتب رسالتك الصادقة هنا...',
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: primary),
                ),
                title: const Text('تاريخ فتح الكبسولة',
                    style: TextStyle(fontSize: 12)),
                subtitle: Text(
                  '${unlockDate.year}/${unlockDate.month}/${unlockDate.day}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 15),
                ),
                trailing: Icon(Icons.event_available_rounded, color: primary),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: unlockDate,
                    firstDate: DateTime.now().add(const Duration(days: 1)),
                    lastDate: DateTime(2040),
                  );
                  if (picked != null) {
                    setSheetState(() => unlockDate = picked);
                  }
                },
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () async {
                    if (msgCtrl.text.trim().isEmpty) return;
                    await _hub.addTimeCapsule(
                      title: titleCtrl.text,
                      message: msgCtrl.text,
                      unlockDate: unlockDate,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.hourglass_bottom_rounded),
                  label: const Text('إغلاق الكبسولة وحفظها',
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
    final primary = Theme.of(context).colorScheme.primary;

    if (!_isUnlocked) {
      return Scaffold(backgroundColor: Colors.transparent, 
        appBar: AppBar(title: const Text('خزنة الثعلب السرية')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_rounded, size: 54, color: primary),
              const SizedBox(height: 14),
              Text(
                _savedPin == null
                    ? 'أنشئ رقماً سرياً (4 أرقام) لحماية ملاحظاتك وحساباتك'
                    : 'أدخل الرقم السري أو استخدم البصمة لفتح الخزنة',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                      color: filled ? primary : Colors.transparent,
                      border: Border.all(color: primary, width: 2),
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
                        foregroundColor:
                            Theme.of(context).colorScheme.onSurface,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: () => _onDigitTap(d),
                      child: Text(d,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                    );
                  }),
                  if (_savedPin != null)
                    IconButton(
                      tooltip: 'الفتح بالبصمة',
                      icon: Icon(Icons.fingerprint_rounded,
                          size: 34, color: primary),
                      onPressed: _authenticateBiometric,
                    )
                  else
                    const SizedBox.shrink(),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).cardColor,
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () => _onDigitTap('0'),
                    child: const Text('0',
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.backspace_outlined,
                        color: ThalabTheme.mutedSlate),
                    onPressed: () {
                      if (_enteredPin.isNotEmpty) {
                        setState(() => _enteredPin =
                            _enteredPin.substring(0, _enteredPin.length - 1));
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
        // فلترة الملاحظات وترتيب المثبتة في الأعلى
        final filtered = _hub.notes.where((n) {
          final tagOk =
              _selectedTag == 'الكل' || (n['tag'] ?? 'شخصي') == _selectedTag;
          final q = _searchQuery.trim().toLowerCase();
          final queryOk = q.isEmpty ||
              (n['title'] ?? '').toString().toLowerCase().contains(q) ||
              (n['body'] ?? '').toString().toLowerCase().contains(q);
          return tagOk && queryOk;
        }).toList()
          ..sort((a, b) {
            final ap = a['pinned'] == true ? 1 : 0;
            final bp = b['pinned'] == true ? 1 : 0;
            return bp.compareTo(ap);
          });

        return Scaffold(backgroundColor: Colors.transparent, 
          appBar: AppBar(
            title: const Text('خزنة الثعلب الذكية'),
            actions: [
              IconButton(
                tooltip: _biometricEnabled
                    ? 'تعطيل الفتح التلقائي بالبصمة'
                    : 'تفعيل البصمة',
                icon: Icon(
                  Icons.fingerprint_rounded,
                  color:
                      _biometricEnabled ? primary : ThalabTheme.mutedSlate,
                ),
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  setState(() => _biometricEnabled = !_biometricEnabled);
                  await prefs.setBool(
                      'vault_biometric_enabled', _biometricEnabled);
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
                  // شريط التبديل بين الخزنة وكبسولة الزمن
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: Center(
                                child: Text(
                                    '🔐 الملاحظات والحسابات (${_hub.notes.length})')),
                            selected: _vaultTab == 0,
                            selectedColor: primary,
                            labelStyle: TextStyle(
                              color: _vaultTab == 0
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (_) => setState(() => _vaultTab = 0),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: Center(
                                child: Text(
                                    '⏳ كبسولة الزمن (${_hub.timeCapsules.length})')),
                            selected: _vaultTab == 1,
                            selectedColor: primary,
                            labelStyle: TextStyle(
                              color: _vaultTab == 1
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (_) => setState(() => _vaultTab = 1),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (_vaultTab == 0) ...[
                    // شريط البحث الفوري
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'ابحث في ملاحظاتك وحساباتك السرية...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          isDense: true,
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
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          'الكل',
                          'حسابات',
                          'شخصي',
                          'دراسة',
                          'إيمانيات',
                          'أفكار'
                        ].map((tag) {
                          final active = _selectedTag == tag;
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: ChoiceChip(
                              label: Text(tag),
                              selected: active,
                              selectedColor: primary,
                              labelStyle: TextStyle(
                                color: active
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedTag = tag),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const FoxEmptyState(
                              mood: FoxMood.sleepy,
                              title: 'الخزنة فارغة حالياً 🔒',
                              subtitle:
                                  'احفظ ملاحظاتك المشفرة أو كلمات مرورك المهمة بأمان تام.',
                            )
                          : ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 10, 16, 96),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (ctx, i) {
                                final n = filtered[i];
                                final realIndex = _hub.notes.indexOf(n);
                                final isPinned = n['pinned'] == true;
                                final isAccount = n['isSecretAccount'] == true;
                                final noteId = n['id']?.toString() ?? '$i';
                                final revealed =
                                    _revealedPasswords.contains(noteId);

                                return Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).cardColor,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isPinned
                                          ? primary
                                          : Theme.of(context).dividerColor,
                                      width: isPinned ? 1.6 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: primary.withOpacity(0.14),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              isAccount
                                                  ? '🔑 حساب'
                                                  : (n['tag'] ?? 'شخصي'),
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                                color: primary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(n['title'] ?? '',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15)),
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              isPinned
                                                  ? Icons.push_pin_rounded
                                                  : Icons.push_pin_outlined,
                                              color: isPinned
                                                  ? primary
                                                  : ThalabTheme.mutedSlate,
                                              size: 19,
                                            ),
                                            onPressed: () =>
                                                _hub.toggleNotePin(realIndex),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                color: Colors.redAccent,
                                                size: 20),
                                            onPressed: () =>
                                                _hub.removeNote(realIndex),
                                          ),
                                        ],
                                      ),
                                      if (isAccount) ...[
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .scaffoldBackgroundColor,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Column(
                                            children: [
                                              if ((n['secretUser'] ?? '')
                                                  .toString()
                                                  .isNotEmpty)
                                                Row(
                                                  children: [
                                                    const Icon(
                                                        Icons.person_outline,
                                                        size: 16),
                                                    const SizedBox(width: 6),
                                                    Expanded(
                                                      child: Text(
                                                        n['secretUser'],
                                                        style: const TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.bold),
                                                      ),
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(
                                                          Icons.copy_rounded,
                                                          size: 16),
                                                      onPressed: () {
                                                        Clipboard.setData(
                                                            ClipboardData(
                                                                text: n[
                                                                    'secretUser']));
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(
                                                          const SnackBar(
                                                              content: Text(
                                                                  'تم نسخ اسم المستخدم ✓')),
                                                        );
                                                      },
                                                    ),
                                                  ],
                                                ),
                                              Row(
                                                children: [
                                                  const Icon(Icons.key_rounded,
                                                      size: 16),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      revealed
                                                          ? (n['secretPass'] ??
                                                              '')
                                                          : '••••••••••••',
                                                      style: const TextStyle(
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.bold),
                                                    ),
                                                  ),
                                                  IconButton(
                                                    icon: Icon(
                                                      revealed
                                                          ? Icons
                                                              .visibility_off_rounded
                                                          : Icons
                                                              .visibility_rounded,
                                                      size: 17,
                                                    ),
                                                    onPressed: () {
                                                      setState(() {
                                                        if (revealed) {
                                                          _revealedPasswords
                                                              .remove(noteId);
                                                        } else {
                                                          _revealedPasswords
                                                              .add(noteId);
                                                        }
                                                      });
                                                    },
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(
                                                        Icons.copy_rounded,
                                                        size: 16),
                                                    onPressed: () {
                                                      Clipboard.setData(
                                                          ClipboardData(
                                                              text: n[
                                                                  'secretPass']));
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(
                                                        const SnackBar(
                                                            content: Text(
                                                                'تم نسخ كلمة المرور ✓')),
                                                      );
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      if ((n['body'] ?? '')
                                          .toString()
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(n['body'],
                                            style: TextStyle(
                                                color: thalabMuted(context),
                                                height: 1.4)),
                                      ],
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(n['date'] ?? '',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  color: primary)),
                                          if (n['expiresAtMs'] != null)
                                            const Text('⏳ تدمير ذاتي نشط',
                                                style: TextStyle(
                                                    fontSize: 10.5,
                                                    color: Colors.amber,
                                                    fontWeight:
                                                        FontWeight.bold)),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ] else ...[
                    // تبويب كبسولة الزمن
                    Expanded(
                      child: _hub.timeCapsules.isEmpty
                          ? const FoxEmptyState(
                              mood: FoxMood.idle,
                              title: 'لا توجد كبسولات زمنية بعد ⏳',
                              subtitle:
                                  'أرسل رسالة إلى نفسك في المستقبل تُفتح في تاريخ محدد.',
                            )
                          : ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 10, 16, 96),
                              itemCount: _hub.timeCapsules.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (ctx, i) {
                                final cap = _hub.timeCapsules[i];
                                final unlockMs =
                                    (cap['unlockAtMs'] as int?) ?? 0;
                                final isReady =
                                    DateTime.now().millisecondsSinceEpoch >=
                                        unlockMs;

                                return Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).cardColor,
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: isReady
                                          ? const Color(0xFF059669)
                                          : primary.withOpacity(0.4),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(isReady ? '🔓' : '⏳',
                                              style: const TextStyle(
                                                  fontSize: 22)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(cap['title'] ?? '',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 15)),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                color: Colors.redAccent,
                                                size: 20),
                                            onPressed: () =>
                                                _hub.removeTimeCapsule(i),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      if (isReady)
                                        Text(
                                          cap['message'] ?? '',
                                          style: const TextStyle(
                                              height: 1.5, fontSize: 14),
                                        )
                                      else
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: primary.withOpacity(0.08),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: Text(
                                            'هذه الكبسولة مغلقة زمنياً حتى تاريخ ${cap['unlockDateStr']}',
                                            style: TextStyle(
                                              color: primary,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ],
              ),
              Positioned(
                left: 20,
                bottom: 24,
                child: FloatingActionButton.extended(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  onPressed: _vaultTab == 0
                      ? _openWriteNoteSheet
                      : _openCreateCapsuleSheet,
                  icon: Icon(_vaultTab == 0
                      ? Icons.add_rounded
                      : Icons.hourglass_top_rounded),
                  label: Text(_vaultTab == 0 ? 'إضافة للخزنة' : 'كبسولة جديدة',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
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
