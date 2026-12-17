// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/design/thalab_design.dart';
import '../vault2/vault2_picker.dart';

export 'app_settings_screen.dart';

/// شخصيات الثعلب القديمة: لم تعد خيارًا في الملف الشخصي الجديد
/// (صورة/لون فقط)، وتبقى هذه الواجهة مؤقتًا لأن بطاقة «المزيد»
/// الرئيسية ما زالت تقرأها — شريحة المزيد تستبدلها بالصورة/اللون.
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

/// ألوان بديل الصورة في الملف الجديد (قيم ARGB ثابتة تُحفظ في
/// profile_color).
const List<int> kProfileColors = [
  0xFFF36B21,
  0xFFB83A18,
  0xFF2E7D5B,
  0xFF2563EB,
  0xFF7C3AED,
  0xFF0F766E,
  0xFFB45309,
  0xFF334155,
];

/// تصغير صورة الملف إلى مصغّرة مربعة صغيرة (256px JPEG) تُحفظ
/// base64 في prefs: تسافر في النسخة الاحتياطية وتُستعاد على جهاز
/// جديد، بلا مسار ملف محلي وبلا صلاحية معرض (الاختيار بمنتقي
/// نظام SAF القائم). يعيد null لو الصورة غير قابلة للفك.
Uint8List? profileThumbJob(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final side = decoded.width < decoded.height
      ? decoded.width
      : decoded.height;
  if (side <= 0) return null;
  final square = img.copyCrop(
    decoded,
    x: (decoded.width - side) ~/ 2,
    y: (decoded.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final small = side > 256
      ? img.copyResize(square, width: 256, height: 256)
      : square;
  return Uint8List.fromList(img.encodeJpg(small, quality: 82));
}

// =========================================================================
// الملف الشخصي الجديد: صورة/لون واسم ونبذة وهدف تركيز فقط.
// بلا جنس ولا شخصية ولا كلية مخفية. الاسم بمفتاحه القائم user_name
// فينعكس على تحية الرئيسية، وهدف التركيز daily_focus_goal_min،
// والجديد موثق في hub: profile_bio وprofile_photo_b64 وprofile_color.
// تسميات الصورة/النبذة/اللون تحتاج مفاتيح ARB جديدة (profilePhoto,
// profileBio, profileColor) — مؤقتًا أقرب مفاتيح قائمة بلا نص صلب.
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
  final TextEditingController _bioCtrl = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  String _photoB64 = '';
  int _colorValue = kProfileColors.first;
  int _focusGoalMin = 60;
  bool _hasChanges = false;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _hub.init().then((_) {
      if (mounted) {
        setState(() {
          _nameCtrl.text = _hub.userName;
          _bioCtrl.text = _hub.profileBio;
          _photoB64 = _hub.profilePhotoB64;
          _colorValue = _hub.profileColorValue == 0
              ? kProfileColors.first
              : _hub.profileColorValue;
          _focusGoalMin = _hub.dailyFocusGoalMinutes.clamp(15, 240);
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
    super.dispose();
  }

  void _markDirty() {
    if (!_hasChanges) setState(() => _hasChanges = true);
  }

  Uint8List? get _photoBytes {
    if (_photoB64.isEmpty) return null;
    try {
      return base64Decode(_photoB64);
    } catch (_) {
      return null;
    }
  }

  String get _initial {
    final name = _nameCtrl.text.trim();
    return name.isEmpty ? '🦊' : String.fromCharCode(name.runes.first);
  }

  Future<void> _pickPhoto() async {
    if (_picking) return;
    setState(() => _picking = true);
    var picked = const <Vault2PickedFile>[];
    try {
      picked = await Vault2Picker.pick(imagesOnly: true, multiple: false);
      if (picked.isEmpty || !mounted) return;
      final bytes = await File(picked.first.path).readAsBytes();
      final thumb = await compute(profileThumbJob, bytes);
      if (!mounted) return;
      if (thumb == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.vaultPhotoDecryptFailed)),
        );
        return;
      }
      setState(() => _photoB64 = base64Encode(thumb));
      _markDirty();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      await Vault2Picker.cleanup(picked);
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    Haptics.mediumImpact();
    await _hub.updateProfileBasic(
      name: _nameCtrl.text,
      bio: _bioCtrl.text,
      photoB64: _photoB64,
      colorValue: _colorValue,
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
              const Icon(Icons.check_circle_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Text(
                l10n.profileSaved,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_hasChanges) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.editorDiscardTitle),
        content: Text(l10n.editorDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.editorKeepEditing),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.editorDiscard),
          ),
        ],
      ),
    );
    return discard == true;
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final photo = _photoBytes;

    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard() && mounted) navigator.pop();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(l10n.profileTitle)),
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
              children: [
                // بطاقة الهوية: صورة أو لون/حرف، اسم، نبذة.
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Column(
                    children: [
                      Stack(
                        alignment: AlignmentDirectional.bottomEnd,
                        children: [
                          CircleAvatar(
                            radius: 44,
                            backgroundColor: Color(_colorValue),
                            backgroundImage:
                                photo == null ? null : MemoryImage(photo),
                            child: photo == null
                                ? Text(
                                    _initial,
                                    style: const TextStyle(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  )
                                : null,
                          ),
                          IconButton.filled(
                            tooltip: l10n.vaultAddPhoto,
                            onPressed: _picking ? null : _pickPhoto,
                            icon: _picking
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.photo_camera_rounded,
                                    size: 18,
                                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _nameCtrl.text.trim().isEmpty
                            ? l10n.profileAddName
                            : _nameCtrl.text.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18.5,
                        ),
                      ),
                      if (_bioCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          _bioCtrl.text.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: thalabMuted(context)),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final c in kProfileColors)
                            PressableScale(
                              onTap: () {
                                Haptics.selectionClick();
                                setState(() => _colorValue = c);
                                _markDirty();
                              },
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Color(c),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _colorValue == c
                                        ? Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: _colorValue == c
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      )
                                    : null,
                              ),
                            ),
                        ],
                      ),
                      if (photo != null)
                        TextButton.icon(
                          onPressed: () {
                            setState(() => _photoB64 = '');
                            _markDirty();
                          },
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: Text(l10n.commonDelete),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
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
                      TextField(
                        controller: _nameCtrl,
                        focusNode: _nameFocus,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) {
                          _markDirty();
                          setState(() {});
                        },
                        decoration: InputDecoration(
                          labelText: l10n.profilePersonalName,
                          hintText: l10n.profileNameHint,
                          prefixIcon: const Icon(Icons.person_rounded),
                          filled: true,
                          fillColor: Theme.of(context).scaffoldBackgroundColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _bioCtrl,
                        maxLines: 2,
                        maxLength: 120,
                        onChanged: (_) {
                          _markDirty();
                          setState(() {});
                        },
                        decoration: InputDecoration(
                          // نبذة: مفتاح ARB جديد مطلوب (profileBio).
                          labelText: l10n.vaultContentLabel,
                          prefixIcon: const Icon(Icons.short_text_rounded),
                          filled: true,
                          fillColor: Theme.of(context).scaffoldBackgroundColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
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
                      Text(
                        l10n.profileGoalTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.profileFocusGoal,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            l10n.profileFocusGoalMinutes(_focusGoalMin),
                            style: TextStyle(
                              color: primary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _focusGoalMin.toDouble(),
                        min: 15,
                        max: 240,
                        divisions: 15,
                        activeColor: primary,
                        onChanged: (v) {
                          setState(() => _focusGoalMin = v.round());
                          _markDirty();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AnimatedPositioned(
              duration: ThalabMotion.effective(
                context,
                const Duration(milliseconds: 300),
              ),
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
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: _save,
                icon: const Icon(Icons.check_circle_rounded),
                label: Text(
                  l10n.profileSaveChanges,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
