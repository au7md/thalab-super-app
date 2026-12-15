// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../core/motion.dart';
import '../../../core/user_gender.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/design/thalab_design.dart';

export 'app_settings_screen.dart';

/// قائمة شخصيات الثعلب القابلة للاختيار في الملف الشخصي
class FoxAvatarOption {
  final String id;
  final String emoji;
  final Color color;
  final FoxMood mood;

  const FoxAvatarOption({
    required this.id,
    required this.emoji,
    required this.color,
    required this.mood,
  });
}

List<FoxAvatarOption> kFoxAvatars = [
  FoxAvatarOption(
    id: 'fox_classic',
    emoji: '🦊',
    color: ThalabTheme.foxOrange,
    mood: FoxMood.happy,
  ),
  FoxAvatarOption(
    id: 'fox_scholar',
    emoji: '🎓',
    color: MoreSunny.clay,
    mood: FoxMood.studying,
  ),
  FoxAvatarOption(
    id: 'fox_spiritual',
    emoji: '🌙',
    color: MoreSunny.sageDeep,
    mood: FoxMood.praying,
  ),
  FoxAvatarOption(
    id: 'fox_creative',
    emoji: '🎧',
    color: MoreSunny.ember,
    mood: FoxMood.listening,
  ),
  FoxAvatarOption(
    id: 'fox_explorer',
    emoji: '🧭',
    color: MoreSunny.goldDeep,
    mood: FoxMood.idle,
  ),
];

extension FoxAvatarLabel on FoxAvatarOption {
  String labelFor(AppLocalizations l10n) => switch (id) {
        'fox_scholar' => l10n.profileAvatarScholar,
        'fox_spiritual' => l10n.profileAvatarSpiritual,
        'fox_creative' => l10n.profileAvatarCreative,
        'fox_explorer' => l10n.profileAvatarExplorer,
        _ => l10n.profileAvatarClassic,
      };
}

FoxAvatarOption getAvatarOption(String id) {
  return kFoxAvatars.firstWhere(
    (a) => a.id == id,
    orElse: () => kFoxAvatars.first,
  );
}

// =========================================================================
// 1. شاشة الملف الشخصي (الهوية والتخصيص فقط)
// =========================================================================
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  AppLocalizations get l10n => AppLocalizations.of(context);
  final _hub = ThalabHubService.instance;
  final TextEditingController _nameCtrl = TextEditingController();
  final FocusNode _nameFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _sectionName = GlobalKey();
  final GlobalKey _sectionCustomize = GlobalKey();

  UserGender _gender = UserGender.male;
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
    _nameFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// يوصّل المستخدم لقسم معيّن في الصفحة بحركة ناعمة.
  void _goTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx,
        duration:
            ThalabMotion.effective(context, const Duration(milliseconds: 380)),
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
          content: Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white),
              SizedBox(width: 10),
              Text(l10n.profileSaved,
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final secondary = Theme.of(context).colorScheme.secondary;

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final avatar = getAvatarOption(_avatarId);

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(l10n.profileTitle),
            actions: [
              IconButton(
                tooltip: l10n.profileEditTooltip,
                icon: Icon(Icons.edit_rounded, color: primary),
                onPressed: _focusName,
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
                          color: primary.withValues(alpha: 0.28),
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
                                        color: Colors.black
                                            .withValues(alpha: 0.15),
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
                                              ? l10n.profileAddName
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
                                    ],
                                  ),
                                ],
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
                        Text(l10n.profileYourName,
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 15)),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _nameCtrl,
                          focusNode: _nameFocus,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => _markDirty(),
                          decoration: InputDecoration(
                            labelText: l10n.profilePersonalName,
                            hintText: l10n.profileNameHint,
                            prefixIcon: const Icon(Icons.person_rounded),
                            filled: true,
                            fillColor:
                                Theme.of(context).scaffoldBackgroundColor,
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
                        _shortcutChip(
                            Icons.tune_rounded,
                            l10n.profileShortcutCustomize,
                            () => _goTo(_sectionCustomize)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  const SizedBox(height: 20),
                  Container(
                    key: _sectionCustomize,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(24),
                        border:
                            Border.all(color: Theme.of(context).dividerColor)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // (تعديل) اختيار شخصية الأفاتار التفاعلية
                          Text(l10n.profileChooseAvatar,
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
                                    duration: ThalabMotion.effective(context,
                                        const Duration(milliseconds: 220)),
                                    width: 92,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? opt.color.withValues(alpha: 0.16)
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
                                          opt.labelFor(l10n),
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
                                Text(l10n.profileGoalTitle,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15)),
                                const SizedBox(height: 14),
                                const SizedBox(height: 16),
                                Text(l10n.profileGender,
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ChoiceChip(
                                        label: Center(
                                            child: Text(l10n.profileMale)),
                                        selected: _gender == UserGender.male,
                                        selectedColor: primary,
                                        labelStyle: TextStyle(
                                          color: _gender == UserGender.male
                                              ? Colors.white
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        onSelected: (_) {
                                          setState(
                                              () => _gender = UserGender.male);
                                          _markDirty();
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: ChoiceChip(
                                        label: Center(
                                            child: Text(l10n.profileFemale)),
                                        selected: _gender == UserGender.female,
                                        selectedColor: primary,
                                        labelStyle: TextStyle(
                                          color: _gender == UserGender.female
                                              ? Colors.white
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        onSelected: (_) {
                                          setState(() =>
                                              _gender = UserGender.female);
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
                                    Text(l10n.profileFocusGoal,
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    Text(
                                        l10n.profileFocusGoalMinutes(
                                            _focusGoalMin),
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
                duration: ThalabMotion.effective(
                    context, const Duration(milliseconds: 300)),
                curve: Curves.easeOutCubic,
                left: 18,
                right: 18,
                bottom: _hasChanges ? 20 : -85,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: ThalabTheme.onAccent,
                    elevation: 8,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: _save,
                  icon: const Icon(Icons.check_circle_rounded),
                  label: Text(l10n.profileSaveChanges,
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
}

// =========================================================================
// 2. شاشة الإعدادات والتخصيص البصري والنسخ الاحتياطي
// =========================================================================
