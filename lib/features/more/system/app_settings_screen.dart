// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../../core/app_routes.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/haptics.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/theme.dart';
import '../../../core/screen_secure.dart';
import '../../../core/ui_kit.dart';
import '../../../core/prayer_settings.dart';
import '../../../core/update_checker.dart';

/// شاشة الإعدادات والتخصيص البصري والنسخ الاحتياطي (انتقلت من
/// profile_and_settings.dart — نقل ميكانيكي بدون أي تغيير في السلوك).
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  bool _notifMaster = true;
  bool _followRinger = true;
  bool _haptic = true;
  bool _vaultSecure = true;
  bool _updateCheck = true;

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
      _vaultSecure = prefs.getBool(ScreenSecure.prefKey) ?? true;
    });
    final updateCheck = await UpdateChecker.isEnabled();
    if (mounted) setState(() => _updateCheck = updateCheck);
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

  Future<void> _setVaultSecure(bool v) async {
    await ScreenSecure.setEnabled(v);
    setState(() => _vaultSecure = v);
  }

  Future<void> _setUpdateCheck(bool v) async {
    await UpdateChecker.setEnabled(v);
    if (mounted) setState(() => _updateCheck = v);
  }

  Future<void> _setHaptic(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_haptic', v);
    Haptics.setEnabled(v);
    setState(() => _haptic = v);
  }

  /// صف تعديل بالدقايق لصلاة واحدة.
  Widget _offsetRow(String key) {
    final minutes = PrayerSettings.offsetFor(key);
    final muted = thalabMuted(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              PrayerSettings.labelFor(key),
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            minutes == 0 ? 'بدون تعديل' : '${minutes > 0 ? '+' : ''}$minutes د',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          IconButton(
            tooltip: 'دقيقة أقل',
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeOffset(key, -1),
            icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'دقيقة أكثر',
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeOffset(key, 1),
            icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Future<void> _changeOffset(String key, int delta) async {
    Haptics.selectionClick();
    await PrayerSettings.setOffset(key, PrayerSettings.offsetFor(key) + delta);
    if (!mounted) return;
    setState(() {});
    // المواقيت المجدولة لازم تتحدّث فورًا بعد أي تعديل.
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  Future<void> _changeMethod(String method) async {
    await PrayerSettings.setMethod(method);
    if (!mounted) return;
    setState(() {});
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  List<Widget> _prayerSettingsTiles() {
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: DropdownButtonFormField<String>(
          initialValue: PrayerSettings.methodOverride,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'طريقة حساب المواقيت',
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
          items: [
            for (final m in PrayerSettings.methods)
              DropdownMenuItem(value: m.$1, child: Text(m.$2, style: const TextStyle(fontSize: 13))),
          ],
          onChanged: (v) {
            if (v != null) _changeMethod(v);
          },
        ),
      ),
      const Divider(height: 18),
      Text(
        'تعديل يدوي ±30 دقيقة',
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: thalabMuted(context)),
      ),
      const SizedBox(height: 4),
      for (final k in PrayerSettings.offsetKeys) _offsetRow(k),
      const SizedBox(height: 4),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: PrayerSettings.hasCustomisation
              ? () async {
                  await PrayerSettings.resetAll();
                  if (!mounted) return;
                  setState(() {});
                  await RafiqNotificationsService.instance.resyncFromSavedLocation();
                }
              : null,
          icon: const Icon(Icons.restart_alt_rounded, size: 18),
          label: const Text('رجّع الإعدادات الافتراضية'),
        ),
      ),
    ];
  }

  Widget _group(String emoji, String title, List<Widget> kids, int index) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return FadeSlideIn(
      delay: Duration(milliseconds: 60 + index * 90),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Material(
          color: theme.cardColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: theme.dividerColor),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...kids,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navTile(
      IconData icon, String title, String subtitle, VoidCallback onTap) {
    final primary = Theme.of(context).colorScheme.primary;
    return PressableScale(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(subtitle,
                      style:
                          TextStyle(fontSize: 12, color: thalabMuted(context))),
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

  Widget _switchTile(
      String title, String subtitle, bool value, ValueChanged<bool> onChanged) {
    final primary = Theme.of(context).colorScheme.primary;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeThumbColor: primary,
      title: Text(title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _themeCard(
      String label, bool dark, bool selected, VoidCallback onTap) {
    final primary = Theme.of(context).colorScheme.primary;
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
            color: selected ? primary : line,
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
                    decoration: BoxDecoration(
                      color: primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 36,
                    height: 6,
                    decoration: BoxDecoration(
                        color: line, borderRadius: BorderRadius.circular(3)),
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
                color:
                    dark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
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
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('الإعدادات والتخصيص')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          _group(
              '🎨',
              'المظهر والهوية اللونية',
              [
                ValueListenableBuilder<ThemeMode>(
                  valueListenable: ThemeController.instance.mode,
                  builder: (_, mode, __) => Row(
                    children: [
                      Expanded(
                        child: _themeCard(
                            '☀️ فاتح',
                            false,
                            mode != ThemeMode.dark,
                            () => ThemeController.instance
                                .setTheme(ThemeMode.light)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _themeCard(
                            '🌙 ليلي',
                            true,
                            mode == ThemeMode.dark,
                            () => ThemeController.instance
                                .setTheme(ThemeMode.dark)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text('لون الثيم المفضل للتطبيق:',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 10),
                ValueListenableBuilder<ThalabAccentPreset>(
                  valueListenable: ThemeController.instance.accent,
                  builder: (_, currentAccent, __) => Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: ThalabAccentPreset.values.map((preset) {
                      final active = currentAccent == preset;
                      return GestureDetector(
                        onTap: () {
                          Haptics.selectionClick();
                          ThemeController.instance.setAccent(preset);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: active
                                ? preset.primary.withValues(alpha: 0.16)
                                : Theme.of(context).scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: active
                                  ? preset.primary
                                  : Theme.of(context).dividerColor,
                              width: active ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: preset.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                preset.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: active
                                      ? preset.primary
                                      : Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
              0),
          _group(
              '🔔',
              'الأذان والتنبيهات',
              [
                _switchTile(
                    'تفعيل كل التنبيهات',
                    'الأذان والأذكار والورد والمناسبات',
                    _notifMaster,
                    _setMaster),
                const Divider(height: 1),
                _switchTile(
                    'الأذان يحترم وضع الصامت',
                    'عند الصامت أو الاهتزاز: إشعار بدون صوت أذان',
                    _followRinger,
                    _setFollowRinger),
                const Divider(height: 1),
                _navTile(Icons.notifications_active_rounded, 'مركز الإشعارات',
                    'الأذان، المؤذن، الصوت، الأذكار والمناسبات', () {
                  AppRoutes.push(context, AppRoute.notificationsHub);
                }),
              ],
              1),
          _group(
              '🕌',
              'مواقيت الصلاة',
              _prayerSettingsTiles(),
              2),
          _group(
              '💾',
              'النسخ الاحتياطي والبيانات',
              [
                _navTile(
                    Icons.cloud_sync_rounded,
                    'النسخ الاحتياطي والاستعادة',
                    'تصدير بياناتك أو استرجاعها من شاشة النسخ الاحتياطي',
                    () => AppRoutes.push(context, AppRoute.backup)),
              ],
              2),
          _group(
              '🎯',
              'التجربة',
              [
                _switchTile(
                    'الاهتزاز التفاعلي',
                    'اهتزاز خفيف عند التسبيح والضغط والتنقل',
                    _haptic,
                    _setHaptic),
                const Divider(height: 1),
                _switchTile(
                    'فحص التحديثات تلقائيًا',
                    'فحص هادئ لأحدث إصدار مرة كل 24 ساعة كحد أقصى عند فتح «المزيد»',
                    _updateCheck,
                    _setUpdateCheck),
                const Divider(height: 1),
                _switchTile(
                    'حماية شاشة الخزنة',
                    'منع لقطات الشاشة وإخفاء الخزنة في قائمة التطبيقات الأخيرة',
                    _vaultSecure,
                    _setVaultSecure),
              ],
              3),
        ],
      ),
    );
  }
}
