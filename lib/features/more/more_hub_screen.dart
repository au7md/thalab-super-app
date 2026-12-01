import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../gallery/screens/private_vault_screen.dart';
import '../../audio/screens/audio_studio_screen.dart';
import 'academic/academic_hub.dart';
import 'productivity/productivity_suite.dart';
import 'system/profile_and_settings.dart';
import 'utilities/quick_utilities.dart';

class MoreHubScreen extends StatefulWidget {
  const MoreHubScreen({super.key});

  @override
  State<MoreHubScreen> createState() => _MoreHubScreenState();
}

class _MoreHubScreenState extends State<MoreHubScreen> {
  static const MethodChannel _channel =
      MethodChannel('com.au7md.thalab_app/audio_studio');

  final _hub = ThalabHubService.instance;

  @override
  void initState() {
    super.initState();
    _hub.init();
  }

  Future<void> _openUrl(String url) async {
    try {
      await _channel.invokeMethod('openExternalUrl', {'url': url});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح الرابط على هذا الجهاز')),
        );
      }
    }
  }

  void _openDeveloperSheet() {
    final primary = Theme.of(context).colorScheme.primary;
    final secondary = Theme.of(context).colorScheme.secondary;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: _hub,
        builder: (context, _) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [primary, secondary],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withOpacity(0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(Icons.code_rounded, color: Colors.white, size: 36),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'أحمد محمد أحمد',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                Text(
                  'أحمد تعلب  •  @au7md',
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.volunteer_activism_rounded,
                              color: primary, size: 20),
                          const SizedBox(width: 8),
                          const Text(
                            'صدقة جارية ودعوة بظهر الغيب',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'اللهم اغفر لي ولوالديّ وللمسلمين أجمعين، واجعل هذا العمل خالصاً لوجهك الكريم ونافعاً لكل من يستخدمه.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: thalabMuted(context), fontSize: 12.5, height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () {
                          Haptics.lightImpact();
                          _hub.incrementDua();
                        },
                        icon: const Icon(Icons.favorite_rounded, size: 18),
                        label: Text('آمين • دعوة صادقة (${_hub.sadaqahDuaCount})'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'التواصل المباشر مع المطور:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _SocialActionChip(
                      label: 'واتساب',
                      icon: Icons.chat_rounded,
                      color: const Color(0xFF25D366),
                      onTap: () => _openUrl('https://wa.me/201124539443'),
                    ),
                    _SocialActionChip(
                      label: 'فيسبوك',
                      icon: Icons.facebook_rounded,
                      color: const Color(0xFF1877F2),
                      onTap: () => _openUrl('https://www.facebook.com/au7md'),
                    ),
                    _SocialActionChip(
                      label: 'انستقرام',
                      icon: Icons.camera_alt_rounded,
                      color: const Color(0xFFE4405F),
                      onTap: () => _openUrl('https://www.instagram.com/au7md'),
                    ),
                    _SocialActionChip(
                      label: 'تليجرام',
                      icon: Icons.send_rounded,
                      color: const Color(0xFF0088CC),
                      onTap: () => _openUrl('https://t.me/au7md'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final secondary = Theme.of(context).colorScheme.secondary;

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final avatar = getAvatarOption(_hub.userAvatarId);
        final khatmahPct = ((_hub.khatmahRead / 604) * 100).clamp(0, 100).round();
        final habitsDone = _hub.completedHabitsCount;
        final habitsTotal = _hub.habits.length;
        final studyPct = (_hub.studyProgress * 100).round();

        return Scaffold(
          appBar: AppBar(
            title: const Text('مركز القيادة والمزيد'),
            actions: [
              IconButton(
                tooltip: 'الإعدادات والتخصيص والنسخ الاحتياطي',
                icon: Icon(Icons.settings_rounded, color: primary),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AppSettingsScreen()),
                  );
                  _hub.init(force: true);
                },
              ),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.instance.mode,
                builder: (_, mode, __) {
                  final isDark = mode == ThemeMode.dark;
                  return IconButton(
                    tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الليلي',
                    icon: Icon(
                      isDark ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                      color: primary,
                    ),
                    onPressed: () {
                      Haptics.selectionClick();
                      ThemeController.instance.toggle();
                    },
                  );
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 115),
            children: [
              // 1. بطاقة لوحة القيادة الحية
              FadeSlideIn(
                child: PressableScale(
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const UserProfileScreen()),
                    );
                    _hub.init(force: true);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [primary, secondary],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withOpacity(0.28),
                          blurRadius: 18,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                FoxMascot(size: 58, mood: avatar.mood, showBadge: false),
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(avatar.emoji,
                                      style: const TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'مرحباً، ${_hub.userName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 17.5,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withOpacity(0.22),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          '🔥 ${_hub.streakDays}ي • Lv.${_hub.userLevel}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${_hub.userRankTitle} • اضغط لتخصيص ملفك',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 11.5),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: Colors.white),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _heroMetric('العادات', '$habitsDone/$habitsTotal'),
                              _heroDivider(),
                              _heroMetric('التركيز', '${_hub.pomodoroCount} جلسة'),
                              _heroDivider(),
                              _heroMetric('الدراسة', '$studyPct%'),
                              _heroDivider(),
                              _heroMetric('الختمة', '$khatmahPct%'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. شريط الوصول السريع للأدوات الذكية (مع ربط الخزنة الخاصة واستوديو الصوت)
              const _SectionHeader(
                title: 'أدوات سريعة (بلمسة واحدة)',
                icon: Icons.flash_on_rounded,
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 92,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _QuickActionPill(
                      icon: Icons.lock_outline_rounded,
                      label: 'خزنة المعرض',
                      color: const Color(0xFFEA580C),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PrivateVaultScreen()),
                      ),
                    ),
                    _QuickActionPill(
                      icon: Icons.mic_rounded,
                      label: 'استوديو الصوت',
                      color: const Color(0xFF0D9488),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AudioStudioScreen()),
                      ),
                    ),
                    _QuickActionPill(
                      icon: Icons.square_foot_rounded,
                      label: 'المساحة والوحدات',
                      color: const Color(0xFF16A34A),
                      onTap: () => QuickUtilitiesSheet.showUnitConverter(context),
                    ),
                    _QuickActionPill(
                      icon: Icons.explore_rounded,
                      label: 'إحداثيات GIS',
                      color: const Color(0xFF0284C7),
                      onTap: () => QuickUtilitiesSheet.showCoordConverter(context),
                    ),
                    _QuickActionPill(
                      icon: Icons.volunteer_activism_rounded,
                      label: 'حاسبة الزكاة',
                      color: const Color(0xFF0F766E),
                      onTap: () => QuickUtilitiesSheet.showZakatCalculator(context),
                    ),
                    _QuickActionPill(
                      icon: Icons.password_rounded,
                      label: 'كلمات المرور',
                      color: const Color(0xFF7C3AED),
                      onTap: () => QuickUtilitiesSheet.showPasswordGenerator(context),
                    ),
                    _QuickActionPill(
                      icon: Icons.text_fields_rounded,
                      label: 'محلل النصوص',
                      color: const Color(0xFFDB2777),
                      onTap: () => QuickUtilitiesSheet.showTextAnalyzer(context),
                    ),
                    _QuickActionPill(
                      icon: Icons.cake_rounded,
                      label: 'حاسبة العمر',
                      color: const Color(0xFFD97706),
                      onTap: () => QuickUtilitiesSheet.showAgeCalculator(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. شبكة المنظومة المتكاملة
              const _SectionHeader(
                title: 'منظومة الإنتاجية والدراسة',
                icon: Icons.grid_view_rounded,
              ),
              const SizedBox(height: 10),
              GridView.count(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.25,
                children: [
                  _BentoModuleCard(
                    title: 'ركن الطلاب',
                    statusBadge: '${_hub.subjects.length} مواد • $studyPct%',
                    subtitle: 'أهداف، جدول، وحاسبة GPA',
                    icon: Icons.school_rounded,
                    accent: const Color(0xFFE86A17),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const StudentHubScreen()),
                    ),
                  ),
                  _BentoModuleCard(
                    title: 'واحة التركيز',
                    statusBadge: '${_hub.totalFocusMinutes} دقيقة',
                    subtitle: 'بومودورو وأصوات محيطية',
                    icon: Icons.timer_rounded,
                    accent: const Color(0xFF0D9488),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PomodoroProScreen()),
                    ),
                  ),
                  _BentoModuleCard(
                    title: 'متتبع العادات',
                    statusBadge: 'أنجزت $habitsDone من $habitsTotal',
                    subtitle: 'مربوط بالقرآن والأذكار والتركيز',
                    icon: Icons.checklist_rounded,
                    accent: const Color(0xFF2563EB),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const IntegratedHabitScreen()),
                    ),
                  ),
                  _BentoModuleCard(
                    title: 'خزنة الثعلب',
                    statusBadge: '${_hub.notes.length} ملاحظة • ${_hub.timeCapsules.length} كبسولة',
                    subtitle: 'حسابات مشفرة وكبسولة الزمن',
                    icon: Icons.lock_person_rounded,
                    accent: const Color(0xFF7C3AED),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SecureNotesVaultScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 4. بطاقات النظام والمطور
              Row(
                children: [
                  Expanded(
                    child: PressableScale(
                      onTap: () => Share.share(
                        'تطبيق الثعلب المتكامل — أوقات الصلاة، القرآن، الاستوديو، والأدوات الذكية.
تطوير: أحمد تعلب (@au7md)',
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.share_rounded, color: primary, size: 20),
                            const SizedBox(width: 8),
                            const Text('مشاركة التطبيق',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PressableScale(
                      onTap: _openDeveloperSheet,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.volunteer_activism_rounded,
                                color: primary, size: 20),
                            const SizedBox(width: 8),
                            const Text('عن المطور',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _heroMetric(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 10.5),
        ),
      ],
    );
  }

  Widget _heroDivider() {
    return Container(width: 1, height: 24, color: Colors.white24);
  }
}

class _QuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: PressableScale(
        onTap: onTap,
        child: Container(
          width: 96,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.28)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BentoModuleCard extends StatelessWidget {
  final String title;
  final String statusBadge;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  const _BentoModuleCard({
    required this.title,
    required this.statusBadge,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return PressableScale(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [accent.withOpacity(isDark ? 0.22 : 0.11), theme.cardColor],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: accent.withOpacity(isDark ? 0.35 : 0.26)),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -10,
              bottom: -14,
              child: Icon(icon, size: 74, color: accent.withOpacity(0.09)),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(icon, color: accent, size: 21),
                      ),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            statusBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: thalabMuted(context), fontSize: 10.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Icon(icon, color: primary, size: 20),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 1.4,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primary.withOpacity(0.35),
                  primary.withOpacity(0.0),
                ],
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SocialActionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _SocialActionChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
