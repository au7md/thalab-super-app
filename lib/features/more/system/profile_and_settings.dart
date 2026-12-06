import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/screen_secure.dart';
import '../../../core/ui_kit.dart';
import '../../rafiq/notifications_hub_screen.dart';
import '../backup/backup_screen.dart';

/// قائمة شخصيات الثعلب القابلة للاختيار في الملف الشخصي
class FoxAvatarOption {
  final String id;
  final String label;
  final String emoji;
  final Color color;
  final FoxMood mood;

  const FoxAvatarOption({
    required this.id,
    required this.label,
    required this.emoji,
    required this.color,
    required this.mood,
  });
}

List<FoxAvatarOption> kFoxAvatars = [
  FoxAvatarOption(
    id: 'fox_classic',
    label: 'الثعلب القيادي',
    emoji: '🦊',
    color: ThalabTheme.foxOrange,
    mood: FoxMood.happy,
  ),
  FoxAvatarOption(
    id: 'fox_scholar',
    label: 'ثعلب الدراسة',
    emoji: '🎓',
    color: Color(0xFF2563EB),
    mood: FoxMood.studying,
  ),
  FoxAvatarOption(
    id: 'fox_spiritual',
    label: 'رفيق الطاعة',
    emoji: '🌙',
    color: Color(0xFF059669),
    mood: FoxMood.praying,
  ),
  FoxAvatarOption(
    id: 'fox_creative',
    label: 'المبدع الرقمي',
    emoji: '🎧',
    color: Color(0xFF7C3AED),
    mood: FoxMood.listening,
  ),
  FoxAvatarOption(
    id: 'fox_explorer',
    label: 'المستكشف',
    emoji: '🧭',
    color: Color(0xFFD97706),
    mood: FoxMood.idle,
  ),
];

FoxAvatarOption getAvatarOption(String id) {
  return kFoxAvatars.firstWhere(
    (a) => a.id == id,
    orElse: () => kFoxAvatars.first,
  );
}

// =========================================================================
// 1. شاشة الملف الشخصي المتكاملة (الهوية، المستوى، الأوسمة، الحفظ الذكي)
// =========================================================================
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final _hub = ThalabHubService.instance;
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _bioCtrl = TextEditingController();
  final FocusNode _nameFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _sectionName = GlobalKey();
  final GlobalKey _sectionIndicators = GlobalKey();
  final GlobalKey _sectionBadges = GlobalKey();
  final GlobalKey _sectionCustomize = GlobalKey();

  String _gender = 'ذكر';
  String _avatarId = 'fox_classic';
  int _focusGoalMin = 60;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _hub.init().then((_) {
      if (mounted) {
        setState(() {
          _nameCtrl.text = _hub.userName;
          _bioCtrl.text = _hub.userBio;
          _gender = _hub.userGender;
          _avatarId = _hub.userAvatarId;
          _focusGoalMin = _hub.dailyFocusGoalMinutes;
          _hasChanges = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _nameFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// يوصّل المستخدم لقسم معيّن في الصفحة بحركة ناعمة.
  void _goTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        alignment: 0.02);
  }

  /// القلم: يوصّل لحقل الاسم (أعلى الصفحة تحت البطاقة) ويفتح الكتابة.
  void _focusName() {
    Haptics.selectionClick();
    _goTo(_sectionName);
    _nameFocus.requestFocus();
    _nameCtrl.selection =
        TextSelection(baseOffset: 0, extentOffset: _nameCtrl.text.length);
  }

  void _markDirty() {
    if (!_hasChanges) {
      setState(() => _hasChanges = true);
    }
  }

  Future<void> _save() async {
    Haptics.mediumImpact();
    await _hub.updateProfileExtended(
      name: _nameCtrl.text,
      gender: _gender,
      avatarId: _avatarId,
      bio: _bioCtrl.text,
      faculty: _hub.userFaculty,
      focusGoalMin: _focusGoalMin,
    );
    if (mounted) {
      setState(() => _hasChanges = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Theme.of(context).colorScheme.primary,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white),
              SizedBox(width: 10),
              Text('تم حفظ ملفك الشخصي وتحديث الهوية ✓',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );
    }
  }

  void _shareAchievementCard() {
    Haptics.lightImpact();
    final khatmahPct = ((_hub.khatmahRead / 604) * 100).clamp(0, 100).round();
    final summary = '''
🦊 بطاقة إنجازي في تطبيق الثعلب
👤 الاسم: ${_hub.userName} (${_hub.userRankTitle})
⭐ المستوى: ${_hub.userLevel} (${_hub.totalXp} XP)
🔥 سلسلة الالتزام: ${_hub.streakDays} يوم متتالي
⏱️ إجمالي التركيز: ${_hub.totalFocusMinutes} دقيقة (${_hub.pomodoroCount} جلسة)
📖 الختمة المباركة: ${_hub.khatmahRead} / 604 صفحة ($khatmahPct%)
🏆 الأوسمة المفتوحة: ${_hub.unlockedBadgesCount} من ${_hub.badgesList.length}
''';
    Share.share(summary, subject: 'إنجازي في تطبيق الثعلب');
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final secondary = Theme.of(context).colorScheme.secondary;

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final avatar = getAvatarOption(_avatarId);
        final khatmahPct = (_hub.khatmahRead / 604).clamp(0.0, 1.0);
        final habitsPct = _hub.habitsProgress;
        final focusTodayPct =
            (_hub.focusTodayMinutes / _focusGoalMin).clamp(0.0, 1.0);

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('الملف الشخصي والهوية'),
            actions: [
              IconButton(
                tooltip: 'تعديل الملف',
                icon: Icon(Icons.edit_rounded, color: primary),
                onPressed: _focusName,
              ),
              IconButton(
                tooltip: 'مشاركة بطاقة الإنجاز',
                icon: Icon(Icons.ios_share_rounded, color: primary),
                onPressed: _shareAchievementCard,
              ),
            ],
          ),
          body: Stack(
            children: [
              ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
                children: [
                  // 1. بطاقة الهوية والمستوى والالتزام
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [primary, secondary],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withOpacity(0.28),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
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
                                FoxMascot(
                                    size: 74,
                                    mood: avatar.mood,
                                    showBadge: false),
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.15),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                  child: Text(avatar.emoji,
                                      style: const TextStyle(fontSize: 15)),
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
                                          _nameCtrl.text.trim().isEmpty
                                              ? 'أضف اسمك'
                                              : _nameCtrl.text.trim(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 18.5,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withOpacity(0.22),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text('🔥',
                                                style: TextStyle(fontSize: 12)),
                                            const SizedBox(width: 3),
                                            Text(
                                              '${_hub.streakDays} يوم',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'المستوى ${_hub.userLevel} • ${_hub.userRankTitle}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _bioCtrl.text.trim().isEmpty
                                        ? 'بدون شعار بعد'
                                        : _bioCtrl.text.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 11.5),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // شريط الخبرة XP
                        Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(child: Text(
                                  'نقاط الخبرة: ${_hub.totalXp} XP',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold),
                                )),
                                const SizedBox(width: 8),
                                Flexible(child: Text(
                                  'متبقي ${_hub.xpToNextLevel} XP للمستوى ${_hub.userLevel + 1}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 11),
                                )),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: _hub.levelProgress,
                                minHeight: 7,
                                backgroundColor: Colors.black.withOpacity(0.2),
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // اسمك: أول حقل تحت البطاقة (القلم في الأعلى يوصّل له)
                  Container(
                    key: _sectionName,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('اسمك',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 15)),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _nameCtrl,
                          focusNode: _nameFocus,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => _markDirty(),
                          decoration: InputDecoration(
                            labelText: 'الاسم الشخصي',
                            hintText: 'اتركه فارغًا لو لا تريد اسمًا',
                            prefixIcon: const Icon(Icons.person_rounded),
                            filled: true,
                            fillColor: Theme.of(context).scaffoldBackgroundColor,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // اختصارات للأقسام
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _shortcutChip(Icons.insights_rounded, 'المؤشرات',
                            () => _goTo(_sectionIndicators)),
                        _shortcutChip(Icons.emoji_events_rounded, 'الأوسمة',
                            () => _goTo(_sectionBadges)),
                        _shortcutChip(Icons.tune_rounded, 'التخصيص',
                            () => _goTo(_sectionCustomize)),
                        _shortcutChip(Icons.ios_share_rounded, 'مشاركة البطاقة',
                            _shareAchievementCard),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  KeyedSubtree(key: _sectionIndicators, child: Column(children: [
                  // 3. لوحة الإنجازات التفاعلية بحلقات التقدم (Circular Rings)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(child: Text('مؤشرات الإنجاز الحية',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontWeight: FontWeight.w900, fontSize: 15))),
                            TextButton.icon(
                              onPressed: _shareAchievementCard,
                              icon: Icon(Icons.share_rounded,
                                  size: 16, color: primary),
                              label: Text('مشاركة البطاقة',
                                  style: TextStyle(
                                      color: primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _circularMetric(
                              label: 'الختمة',
                              valueText: '${_hub.khatmahRead}/604',
                              progress: khatmahPct,
                              color: const Color(0xFF059669),
                            ),
                            _circularMetric(
                              label: 'العادات',
                              valueText:
                                  '${_hub.completedHabitsCount}/${_hub.habits.length}',
                              progress: habitsPct,
                              color: primary,
                            ),
                            _circularMetric(
                              label: 'تركيز اليوم',
                              valueText: '${_hub.focusTodayMinutes}/$_focusGoalMin د',
                              progress: focusTodayPct,
                              color: const Color(0xFF2563EB),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(child: Text('جلسات التركيز المكتملة:',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: thalabMuted(context)))),
                            Text('${_hub.pomodoroCount} جلسة',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: primary)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(child: Text('الأوسمة والشارات المفتوحة:',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: thalabMuted(context)))),
                            Text(
                                '${_hub.unlockedBadgesCount} / ${_hub.badgesList.length} وسام',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: primary)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  ])),
                  KeyedSubtree(key: _sectionBadges, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // 4. خزانة الأوسمة والشارات (Trophy Showcase)
                  Text(
                      '🏆 أوسمتك (${_hub.unlockedBadgesCount}/${_hub.badgesList.length})',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14.5)),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      mainAxisExtent: 104 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.6),
                    ),
                    itemCount: _hub.badgesList.length,
                    itemBuilder: (ctx, i) {
                      final b = _hub.badgesList[i];
                      final unlocked = b['unlocked'] == true;
                      return GestureDetector(
                        onTap: () {
                          Haptics.selectionClick();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${b['icon']} ${b['title']}: ${b['desc']} ${unlocked ? "(مفتوح ✓)" : "(مقفل 🔒)"}',
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: unlocked
                                ? primary.withOpacity(0.1)
                                : Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: unlocked
                                  ? primary.withOpacity(0.5)
                                  : Theme.of(context).dividerColor,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Opacity(
                                opacity: unlocked ? 1.0 : 0.35,
                                child: Text(b['icon'],
                                    style: const TextStyle(fontSize: 28)),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                b['title'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: unlocked
                                      ? Theme.of(context).colorScheme.onSurface
                                      : thalabMuted(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                unlocked ? 'مفتوح' : 'مقفل',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color:
                                      unlocked ? primary : thalabMuted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  ])),
                  const SizedBox(height: 20),
                  Container(
                    key: _sectionCustomize,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(24), border: Border.all(color: Theme.of(context).dividerColor)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          // (تعديل) اختيار شخصية الأفاتار التفاعلية
                          const Text('اختر شخصية الثعلب المعبرة عنك',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 14)),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 86,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: kFoxAvatars.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (ctx, i) {
                                final opt = kFoxAvatars[i];
                                final selected = opt.id == _avatarId;
                                return PressableScale(
                                  onTap: () {
                                    Haptics.selectionClick();
                                    setState(() => _avatarId = opt.id);
                                    _markDirty();
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    width: 92,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? opt.color.withOpacity(0.16)
                                          : Theme.of(context).cardColor,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: selected
                                            ? opt.color
                                            : Theme.of(context).dividerColor,
                                        width: selected ? 2 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(opt.emoji,
                                            style:
                                                const TextStyle(fontSize: 24)),
                                        const SizedBox(height: 4),
                                        Text(
                                          opt.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: selected
                                                ? opt.color
                                                : Theme.of(context)
                                                    .colorScheme
                                                    .onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      const SizedBox(height: 14),
                          // (تعديل) تخصيص البيانات الشخصية والأهداف
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                  color: Theme.of(context).dividerColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('الشعار والهدف اليومي',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15)),
                                const SizedBox(height: 14),
                                TextField(
                                  controller: _bioCtrl,
                                  onChanged: (_) => _markDirty(),
                                  decoration: InputDecoration(
                                    labelText: 'شعارك التحفيزي',
                                    prefixIcon:
                                        const Icon(Icons.format_quote_rounded),
                                    filled: true,
                                    fillColor: Theme.of(context)
                                        .scaffoldBackgroundColor,
                                    border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text('الجنس',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ChoiceChip(
                                        label: const Center(child: Text('ذكر')),
                                        selected: _gender == 'ذكر',
                                        selectedColor: primary,
                                        labelStyle: TextStyle(
                                          color: _gender == 'ذكر'
                                              ? Colors.white
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        onSelected: (_) {
                                          setState(() => _gender = 'ذكر');
                                          _markDirty();
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: ChoiceChip(
                                        label:
                                            const Center(child: Text('أنثى')),
                                        selected: _gender == 'أنثى',
                                        selectedColor: primary,
                                        labelStyle: TextStyle(
                                          color: _gender == 'أنثى'
                                              ? Colors.white
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        onSelected: (_) {
                                          setState(() => _gender = 'أنثى');
                                          _markDirty();
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('هدف التركيز المستهدف:',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    Text('$_focusGoalMin دقيقة',
                                        style: TextStyle(
                                            color: primary,
                                            fontWeight: FontWeight.w900)),
                                  ],
                                ),
                                Slider(
                                  value: _focusGoalMin.toDouble(),
                                  min: 30,
                                  max: 240,
                                  divisions: 14,
                                  activeColor: primary,
                                  onChanged: (v) {
                                    setState(() => _focusGoalMin = v.round());
                                    _markDirty();
                                  },
                                ),
                              ],
                            ),
                          ),
                    ]),
                  ),
                ],
              ),

              // زر حفظ عائم يظهر بانسيابية عند تعديل أي بيان
              AnimatedPositioned(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                left: 18,
                right: 18,
                bottom: _hasChanges ? 20 : -85,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 8,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: _save,
                  icon: const Icon(Icons.check_circle_rounded),
                  label: const Text('حفظ التغييرات الجديدة',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _shortcutChip(IconData icon, String label, VoidCallback onTap) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 16, color: primary),
        label: Text(label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        onPressed: () {
          Haptics.selectionClick();
          onTap();
        },
      ),
    );
  }

  Widget _circularMetric({
    required String label,
    required String valueText,
    required double progress,
    required Color color,
  }) {
    return Column(
      children: [
        SizedBox(
          width: 72,
          height: 72,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 66,
                height: 66,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 7,
                  backgroundColor: color.withOpacity(0.14),
                  color: color,
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  color: color,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(label,
            style:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
        Text(valueText,
            style: TextStyle(fontSize: 11, color: thalabMuted(context))),
      ],
    );
  }
}

// =========================================================================
// 2. شاشة الإعدادات والتخصيص البصري والنسخ الاحتياطي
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
  bool _vaultSecure = true;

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

  Future<void> _setHaptic(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_haptic', v);
    Haptics.setEnabled(v);
    setState(() => _haptic = v);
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
                color: primary.withOpacity(0.14),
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
      activeColor: primary,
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
                                ? preset.primary.withOpacity(0.16)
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
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const NotificationsHubScreen()));
                }),
              ],
              1),
          _group(
              '💾',
              'النسخ الاحتياطي والبيانات',
              [
                _navTile(
                    Icons.cloud_sync_rounded,
                    'النسخ الاحتياطي والاستعادة',
                    'تصدير بياناتك أو استرجاعها من شاشة النسخ الاحتياطي',
                    () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const BackupScreen()),
                        )),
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
