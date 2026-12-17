// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/fox_expression.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/user_gender.dart';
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
  final side = decoded.width < decoded.height ? decoded.width : decoded.height;
  if (side <= 0) return null;
  final square = img.copyCrop(
    decoded,
    x: (decoded.width - side) ~/ 2,
    y: (decoded.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final small =
      side > 256 ? img.copyResize(square, width: 256, height: 256) : square;
  return Uint8List.fromList(img.encodeJpg(small, quality: 82));
}

// =========================================================================
// الملف الشخصي «أ · بطاقة هوية حية» المعتمد: هوية عريضة بتدرج
// دافئ فوق، تعبيرات ثعلب اللوجو نفسه تحتها، اسم ونبذة وصورة
// اختيارية، تفاصيل (ذكر/أنثى فقط، يوم ميلاد اختياري)، هدف
// تركيز، وكارت تعريف قابل للمشاركة. بلا دوائر ألوان وبلا
// خيار ثالث نهائيًا.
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
  final GlobalKey _idCardKey = GlobalKey();

  String _photoB64 = '';
  int _colorValue = kProfileColors.first;
  int _focusGoalMin = 60;
  UserGender _gender = UserGender.male;
  FoxExpression _expression = FoxExpression.laughing;
  DateTime? _birthdate;
  bool _hasChanges = false;
  bool _picking = false;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _hub.init().then((_) {
      if (!mounted) return;
      setState(() {
        _nameCtrl.text = _hub.userName;
        _bioCtrl.text = _hub.profileBio;
        _photoB64 = _hub.profilePhotoB64;
        _colorValue = _hub.profileColorValue == 0
            ? kProfileColors.first
            : _hub.profileColorValue;
        _focusGoalMin = _hub.dailyFocusGoalMinutes.clamp(15, 240);
        _gender = _hub.userGender;
        _expression = FoxExpression.fromId(_hub.profileMoodId);
        _birthdate = DateTime.tryParse(_hub.profileBirthdate);
        _hasChanges = false;
      });
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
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

  String get _displayName {
    final name = _nameCtrl.text.trim();
    return name.isEmpty ? l10n.profileAddName : name;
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.vaultPhotoDecryptFailed)));
        return;
      }
      setState(() => _photoB64 = base64Encode(thumb));
      _markDirty();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      await Vault2Picker.cleanup(picked);
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickBirthdate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthdate ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() => _birthdate = picked);
    _markDirty();
  }

  Future<void> _save() async {
    Haptics.mediumImpact();
    await _hub.updateProfileBasic(
      name: _nameCtrl.text,
      bio: _bioCtrl.text,
      photoB64: _photoB64,
      colorValue: _colorValue,
      focusGoalMin: _focusGoalMin,
      gender: _gender,
      moodId: _expression.id,
      birthdate: _birthdate == null ? '' : ThalabHubService.dayKey(_birthdate!),
    );
    if (!mounted) return;
    setState(() => _hasChanges = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Theme.of(context).colorScheme.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.profileSaved,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// مشاركة كارت التعريف صورة PNG ملتقطة من بطاقته المعروضة.
  Future<void> _shareIdCard() async {
    if (_sharing) return;
    Haptics.lightImpact();
    setState(() => _sharing = true);
    try {
      final boundary = _idCardKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('id card not laid out');
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('id card encode failed');
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/thalab_id_card_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/png'),
      ], text: l10n.profileIdCardBrand);
    } catch (e) {
      debugPrint('id card share failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.profileIdCardShareFailed)));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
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

  Widget _card({required Widget child, EdgeInsets? padding}) {
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String text) => Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
      );

  /// صورة المستخدم إن وُجدت، وإلا ثعلب اللوجو بتعبيره المختار.
  Widget _avatar(double size) {
    final photo = _photoBytes;
    if (photo != null) {
      return Stack(
        alignment: AlignmentDirectional.bottomEnd,
        children: [
          CircleAvatar(
            radius: size / 2,
            backgroundColor: Color(_colorValue),
            backgroundImage: MemoryImage(photo),
          ),
          Container(
            width: size * 0.34,
            height: size * 0.34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: _expression.badgeColor.withValues(alpha: 0.45),
              ),
            ),
            child: Icon(
              _expression.badgeIcon,
              size: size * 0.20,
              color: _expression.badgeColor,
            ),
          ),
        ],
      );
    }
    return FoxExpressionAvatar(expression: _expression, size: size);
  }

  Widget _identityCard() {
    final primary = Theme.of(context).colorScheme.primary;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: dark
              ? [const Color(0xFF3A2418), const Color(0xFF241A14)]
              : [const Color(0xFFFFE3C7), const Color(0xFFFFF3E4)],
        ),
        border: Border.all(color: primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          _avatar(104),
          const SizedBox(height: 10),
          Text(
            _displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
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
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _expression.badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _expression.badgeIcon,
                  size: 16,
                  color: _expression.badgeColor,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.profileMoodToday(_expression.labelFor(l10n)),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _expression.badgeColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _expressionsCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(l10n.profileMoodTitle),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: FoxExpression.values.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.82,
            ),
            itemBuilder: (context, i) {
              final e = FoxExpression.values[i];
              final selected = e == _expression;
              return PressableScale(
                onTap: () {
                  Haptics.selectionClick();
                  setState(() => _expression = e);
                  _markDirty();
                },
                semanticLabel: e.labelFor(l10n),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? e.badgeColor.withValues(alpha: 0.13)
                        : Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected
                          ? e.badgeColor
                          : Theme.of(context).dividerColor,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FoxExpressionAvatar(
                        expression: e,
                        size: 46,
                        showBadge: false,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        e.labelFor(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w900 : FontWeight.w600,
                          color: selected ? e.badgeColor : null,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _fieldsCard() {
    final inputFill = Theme.of(context).scaffoldBackgroundColor;
    OutlineInputBorder border() =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(16));
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameCtrl,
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
              fillColor: inputFill,
              border: border(),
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
              labelText: l10n.profileBio,
              prefixIcon: const Icon(Icons.short_text_rounded),
              filled: true,
              fillColor: inputFill,
              border: border(),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _picking ? null : _pickPhoto,
                  icon: _picking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_camera_rounded, size: 18),
                  label: Text(l10n.profileAddPhotoOptional),
                ),
              ),
              if (_photoBytes != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: l10n.commonDelete,
                  onPressed: () {
                    setState(() => _photoB64 = '');
                    _markDirty();
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.profileKeepFox,
            style: TextStyle(color: thalabMuted(context), fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _detailsCard() {
    final primary = Theme.of(context).colorScheme.primary;
    Widget genderChip(UserGender g, String label, IconData icon) {
      final selected = _gender == g;
      return Expanded(
        child: PressableScale(
          onTap: () {
            Haptics.selectionClick();
            setState(() => _gender = g);
            _markDirty();
          },
          semanticLabel: label,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected
                  ? primary.withValues(alpha: 0.14)
                  : Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? primary : Theme.of(context).dividerColor,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: selected ? primary : null),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                    color: selected ? primary : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final birth = _birthdate;
    return _card(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(l10n.profileDetailsTitle),
          const SizedBox(height: 14),
          Text(
            l10n.profileGender,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          // ذكر/أنثى فقط بأمر أحمد — بلا خيار ثالث نهائيًا.
          Row(
            children: [
              genderChip(UserGender.male, l10n.profileMale, Icons.man_rounded),
              const SizedBox(width: 10),
              genderChip(
                UserGender.female,
                l10n.profileFemale,
                Icons.woman_rounded,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.profileBirthdate,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      birth == null
                          ? l10n.profileBirthdateAdd
                          : ThalabHubService.dayKey(birth),
                      style: TextStyle(color: thalabMuted(context)),
                    ),
                  ],
                ),
              ),
              if (birth != null)
                IconButton(
                  tooltip: l10n.profileBirthdateClear,
                  onPressed: () {
                    setState(() => _birthdate = null);
                    _markDirty();
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              IconButton.filledTonal(
                tooltip: l10n.profileBirthdate,
                onPressed: _pickBirthdate,
                icon: const Icon(Icons.cake_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  l10n.profileFocusGoal,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                l10n.profileFocusGoalMinutes(_focusGoalMin),
                style: TextStyle(color: primary, fontWeight: FontWeight.w900),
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
          Wrap(
            spacing: 8,
            children: [
              for (final m in const [15, 30, 60, 90, 120])
                ChoiceChip(
                  label: Text(l10n.profileFocusGoalMinutes(m)),
                  selected: _focusGoalMin == m,
                  onSelected: (_) {
                    Haptics.selectionClick();
                    setState(() => _focusGoalMin = m);
                    _markDirty();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _idCard() {
    final primary = Theme.of(context).colorScheme.primary;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _sectionTitle(l10n.profileIdCard)),
            IconButton.filledTonal(
              tooltip: l10n.profileIdCardShare,
              onPressed: _sharing ? null : _shareIdCard,
              icon: _sharing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.share_rounded, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 10),
        RepaintBoundary(
          key: _idCardKey,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: dark
                    ? [const Color(0xFF3A2418), const Color(0xFF1E150F)]
                    : [const Color(0xFFFFE3C7), const Color(0xFFFFF8EF)],
              ),
              border: Border.all(color: primary.withValues(alpha: 0.30)),
            ),
            child: Row(
              children: [
                _avatar(72),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                        ),
                      ),
                      if (_bioCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          _bioCtrl.text.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: thalabMuted(context)),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        l10n.profileMoodToday(_expression.labelFor(l10n)),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: _expression.badgeColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(
            l10n.profileIdCardBrand,
            style: TextStyle(color: thalabMuted(context), fontSize: 12),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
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
                _identityCard(),
                const SizedBox(height: 14),
                _expressionsCard(),
                const SizedBox(height: 14),
                _fieldsCard(),
                const SizedBox(height: 14),
                _detailsCard(),
                const SizedBox(height: 14),
                _card(child: _idCard()),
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
