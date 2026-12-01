import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/haptics.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../rafiq/notifications_hub_screen.dart';

// =========================================================================
// 1. شاشة الملف الشخصي للمستخدم (مربوطة بـ ThalabHubService)
// =========================================================================
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final _hub = ThalabHubService.instance;
  final TextEditingController _nameCtrl = TextEditingController();
  String _gender = 'ذكر';

  @override
  void initState() {
    super.initState();
    _hub.init().then((_) {
      if (mounted) {
        setState(() {
          _nameCtrl.text = _hub.userName;
          _gender = _hub.userGender;
        });
      }
    });
  }

  Future<void> _save() async {
    await _hub.updateProfile(_nameCtrl.text, _gender);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ بيانات الملف الشخصي ✓')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('الملف الشخصي')),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 44,
                  backgroundColor: ThalabTheme.foxOrange.withOpacity(0.15),
                  child: Icon(
                    _gender == 'أنثى' ? Icons.face_3_rounded : Icons.face_rounded,
                    size: 48,
                    color: ThalabTheme.foxOrange,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'الاسم الشخصي',
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('الجنس', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('ذكر')),
                      selected: _gender == 'ذكر',
                      selectedColor: ThalabTheme.foxOrange,
                      labelStyle: TextStyle(
                        color: _gender == 'ذكر'
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                      onSelected: (_) => setState(() => _gender = 'ذكر'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('أنثى')),
                      selected: _gender == 'أنثى',
                      selectedColor: ThalabTheme.foxOrange,
                      labelStyle: TextStyle(
                        color: _gender == 'أنثى'
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                      onSelected: (_) => setState(() => _gender = 'أنثى'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ملخص إنجازك في الثعلب',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const Divider(height: 20),
                    _statRow('جلسات التركيز المكتملة:', '${_hub.pomodoroCount} جلسة'),
                    const SizedBox(height: 8),
                    _statRow('إجمالي دقائق التركيز:', '${_hub.totalFocusMinutes} دقيقة'),
                    const SizedBox(height: 8),
                    _statRow('صفحات الختمة المقروءة:', '${_hub.khatmahRead} / 604'),
                    const SizedBox(height: 8),
                    _statRow('عادات اليوم المنجزة:',
                        '${_hub.completedHabitsCount} / ${_hub.habits.length}'),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThalabTheme.foxOrange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _save,
                child: const Text('حفظ التغييرات',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _statRow(String label, String val) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Text(val,
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: ThalabTheme.foxOrange)),
      ],
    );
  }
}

// =========================================================================
// 2. شاشة الإعدادات والنسخ الاحتياطي (Backup & Restore)
// =========================================================================
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  final _hub = ThalabHubService.instance;
  bool _notifMaster = true;
  bool _followRinger = true;
  bool _haptic = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notifMaster = prefs.getBool('notif_master_enabled') ?? true;
      _followRinger = prefs.getBool('adhan_follow_ringer') ?? true;
      _haptic = prefs.getBool('settings_haptic') ?? true;
    });
  }

  Future<void> _setMaster(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_master_enabled', v);
    setState(() => _notifMaster = v);
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _setFollowRinger(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adhan_follow_ringer', v);
    setState(() => _followRinger = v);
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _setHaptic(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_haptic', v);
    Haptics.setEnabled(v);
    setState(() => _haptic = v);
  }

  Future<void> _exportBackup() async {
    final jsonStr = await _hub.exportBackupJson();
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('تم نسخ النسخة الاحتياطية للحافظة ✓',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 8),
            Text(
              'يمكنك حفظها في ملف نصي أو إرسالها لنفسك عبر تليجرام لاستعادتها في أي وقت.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThalabTheme.foxOrange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Share.share(jsonStr, subject: 'نسخة احتياطية - تطبيق الثعلب');
                },
                icon: const Icon(Icons.share_rounded),
                label: const Text('مشاركة / حفظ النسخة الاحتياطية'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _importBackupDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة نسخة احتياطية'),
        content: TextField(
          controller: ctrl,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: 'الصق كود النسخة الاحتياطية (JSON) هنا...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ThalabTheme.foxOrange,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final ok = await _hub.importBackupJson(ctrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok
                        ? 'تمت استعادة بياناتك بنجاح ✓'
                        : 'صيغة النسخة الاحتياطية غير صالحة'),
                  ),
                );
              }
            },
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
  }

  Widget _group(String emoji, String title, List<Widget> kids, int index) {
    final theme = Theme.of(context);
    return FadeSlideIn(
      delay: Duration(milliseconds: 60 + index * 90),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: ThalabTheme.foxOrange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...kids,
          ],
        ),
      ),
    );
  }

  Widget _navTile(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return PressableScale(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: ThalabTheme.foxOrange.withOpacity(0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: ThalabTheme.foxOrange, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: thalabMuted(context))),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded,
                color: thalabMuted(context), textDirection: TextDirection.ltr),
          ],
        ),
      ),
    );
  }

  Widget _switchTile(String title, String subtitle, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeColor: ThalabTheme.foxOrange,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _themeCard(String label, bool dark, bool selected, VoidCallback onTap) {
    final bg = dark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground;
    final card = dark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;
    final line = dark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? ThalabTheme.foxOrange : line,
            width: selected ? 2.2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: ThalabTheme.foxOrange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 36,
                    height: 6,
                    decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(3)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: dark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          _group('🎨', 'المظهر', [
            const SizedBox(height: 6),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeController.instance.mode,
              builder: (_, mode, __) => Row(
                children: [
                  Expanded(
                    child: _themeCard('☀️ فاتح', false, mode != ThemeMode.dark,
                        () => ThemeController.instance.setTheme(ThemeMode.light)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _themeCard('🌙 ليلي', true, mode == ThemeMode.dark,
                        () => ThemeController.instance.setTheme(ThemeMode.dark)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ], 0),
          _group('🔔', 'الأذان والتنبيهات', [
            _switchTile('تفعيل كل التنبيهات', 'الأذان والأذكار والورد والمناسبات', _notifMaster,
                _setMaster),
            const Divider(height: 1),
            _switchTile('الأذان يحترم وضع الصامت', 'عند الصامت أو الاهتزاز: إشعار بدون صوت أذان',
                _followRinger, _setFollowRinger),
            const Divider(height: 1),
            _navTile(Icons.notifications_active_rounded, 'مركز الإشعارات',
                'الأذان، المؤذن، الصوت، الأذكار والمناسبات', () {
              Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const NotificationsHubScreen()));
            }),
          ], 1),
          _group('💾', 'النسخ الاحتياطي والبيانات', [
            _navTile(Icons.cloud_upload_rounded, 'تصدير نسخة احتياطية',
                'حفظ مهامك وموادك وملاحظاتك بصيغة JSON', _exportBackup),
            const Divider(height: 1),
            _navTile(Icons.cloud_download_rounded, 'استعادة نسخة احتياطية',
                'استرجاع بياناتك من نسخة محفوظة', _importBackupDialog),
          ], 2),
          _group('🎯', 'التجربة', [
            _switchTile('الاهتزاز التفاعلي', 'اهتزاز خفيف عند التسبيح والضغط والتنقل', _haptic,
                _setHaptic),
          ], 3),
        ],
      ),
    );
  }
}
