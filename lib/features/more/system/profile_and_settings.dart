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
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/birthday_reminder.dart';
import '../../../core/fox_expression.dart';
import '../../../core/locale_format.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/image_guard.dart';
import '../../../core/user_gender.dart';
import '../../../core/haptics.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../utilities/quick_tools_math.dart';
import '../vault2/vault2_picker.dart';
import '../../../core/error_log.dart';

export 'app_settings_screen.dart';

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
  if (!imageWithinPixelBudget(bytes, maxPixels: 60000000)) return null;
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
  final small = side > 256
      ? img.copyResize(square, width: 256, height: 256)
      : square;
  return Uint8List.fromList(img.encodeJpg(small, quality: 82));
}

// =========================================================================
// الملف الشخصي «دفترك الأنيق» المعتمد من أحمد 2026-12-26:
// كارت غلاف دفتر فوق (حافة برتقالية وخط متقطع) فيه الاسم وتاريخ
// الميلاد والمتبقي على عيد الميلاد وزر مشاركة، وباقي الشاشة
// منظمة في صفحات مسطرة: صورتك أو ثعلبك (أول بلاطة صورة من
// الجهاز، بعدها تعبيرات الثعلب الثمانية)، اسمك ونبذتك بعدّادها،
// تفاصيلك (ذكر/أنثى فقط بلا خيار ثالث، تاريخ ميلاد ولوحة عمر
// وتذكير سنوي)، وزر الحفظ ثابت تحت. كل تعديل ينعكس على الكارت
// فورًا قبل الحفظ.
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
  UserGender _gender = UserGender.male;
  FoxExpression _expression = FoxExpression.laughing;
  DateTime? _birthdate;
  bool _birthdayReminder = false;
  TimeOfDay _birthdayReminderTime = const TimeOfDay(
    hour: BirthdayReminder.defaultHour,
    minute: 0,
  );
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
        _gender = _hub.userGender;
        _expression = FoxExpression.fromId(_hub.profileMoodId);
        _birthdate = DateTime.tryParse(_hub.profileBirthdate);
        _hasChanges = false;
      });
    });
    _loadBirthdayReminder();
  }

  Future<void> _loadBirthdayReminder() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _birthdayReminder = BirthdayReminder.enabled(prefs);
      _birthdayReminderTime = TimeOfDay(
        hour: BirthdayReminder.hour(prefs),
        minute: BirthdayReminder.minute(prefs),
      );
    });
  }

  Future<void> _toggleBirthdayReminder(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(BirthdayReminder.enabledKey, value);
    if (mounted) setState(() => _birthdayReminder = value);
    if (value) {
      await RafiqNotificationsService.instance.requestPermissionsFromUi();
    }
    await RafiqNotificationsService.instance.syncBirthdayReminder();
  }

  Future<void> _pickBirthdayReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _birthdayReminderTime,
    );
    if (picked == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(BirthdayReminder.hourKey, picked.hour);
    await prefs.setInt(BirthdayReminder.minuteKey, picked.minute);
    if (mounted) setState(() => _birthdayReminderTime = picked);
    await RafiqNotificationsService.instance.syncBirthdayReminder();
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

  /// مفكوكة مرة واحدة لكل قيمة: البناء يستدعيها أكثر من مرة،
  /// وبايتات جديدة كل مرة كانت تعني MemoryImage بهوية جديدة
  /// وإعادة فكّ الصورة مع كل إعادة بناء.
  String _photoB64Seen = '';
  Uint8List? _photoBytesSeen;

  Uint8List? get _photoBytes {
    if (_photoB64 != _photoB64Seen) {
      _photoB64Seen = _photoB64;
      try {
        _photoBytesSeen = _photoB64.isEmpty ? null : base64Decode(_photoB64);
      } catch (e) {
        ErrorLog.instance.record(
          'profile: avatar base64 decode failed',
          StackTrace.current,
          kind: 'profile',
          where: 'profile:photo-decode',
          errorType: '${e.runtimeType}',
        );
        _photoBytesSeen = null;
      }
    }
    return _photoBytesSeen;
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
      picked = await Vault2Picker.pick(
        imagesOnly: true,
        multiple: false,
        maxBytes: 25 * 1024 * 1024,
      );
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
      ErrorLog.instance.record(
        'profile photo pick failed: $e',
        StackTrace.current,
        kind: 'profile',
        where: 'profile:photo-pick',
        errorType: '${e.runtimeType}',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is Vault2PickerException
                  ? e.message
                  : l10n.vaultPhotoDecryptFailed,
            ),
          ),
        );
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
      // بلا محفوظ يفتح على اليوم، والمحفوظ يُقترح كما هو
      // محصورًا في النطاق (مستقبلي/قبل 1920 من استعادة لا
      // يُسقط المنتقي بتأكيد).
      initialDate: switch (_birthdate) {
        null => now,
        final saved when saved.isAfter(now) => now,
        final saved when saved.isBefore(DateTime(1920)) => DateTime(1920),
        final saved => saved,
      },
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
      gender: _gender,
      moodId: _expression.id,
      birthdate: _birthdate == null ? '' : ThalabHubService.dayKey(_birthdate!),
    );
    await RafiqNotificationsService.instance.syncBirthdayReminder();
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
    // PNG الكارت مؤقت: يُحذف في finally بعد المشاركة —
    // نجاحًا أو إلغاءً أو فشلًا — فلا تتراكم نسخ منه.
    File? tempFile;
    try {
      final boundary =
          _idCardKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('id card not laid out');
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('id card encode failed');
      final dir = await getTemporaryDirectory();
      tempFile = File(
        '${dir.path}/thalab_id_card_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await tempFile.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([
        XFile(tempFile.path, mimeType: 'image/png'),
      ], text: l10n.profileIdCardBrand);
    } catch (e) {
      debugPrint('id card share failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.profileIdCardShareFailed)));
      }
    } finally {
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) await tempFile.delete();
        } catch (e) {
          // فشل الحذف لا يخفي نتيجة المشاركة ولا يحوّلها لفشل.
          ErrorLog.instance.record(
            'profile: deleting temp id card file failed',
            StackTrace.current,
            kind: 'profile',
            where: 'profile:id-card-temp-delete',
            errorType: '${e.runtimeType}',
          );
        }
      }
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

  /// قسم «صفحة مسطرة» من الدفتر: عنوان بنقطة برتقالية وسطور
  /// أفقية خفيفة خلف المحتوى، فاتحًا وليليًا.
  Widget _notebookSection({required String title, required Widget child}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(18),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: CustomPaint(
          painter: _RuledLinesPainter(
            color: dark
                ? Colors.white.withValues(alpha: 0.04)
                : const Color(0xFFE8842C).withValues(alpha: 0.08),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 14, 13, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE8842C),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// صورة المستخدم إن وُجدت، وإلا ثعلب اللوجو بتعبيره المختار.
  Widget _avatar(double size) {
    final photo = _photoBytes;
    if (photo != null) {
      return CircleAvatar(
        radius: size / 2,
        backgroundColor: Color(_colorValue),
        backgroundImage: MemoryImage(photo),
      );
    }
    return FoxExpressionAvatar(
      expression: _expression,
      size: size,
      showBadge: false,
    );
  }

  /// ترتيب التعبيرات كما في التصور المعتمد.
  static const _expressionOrder = [
    FoxExpression.laughing,
    FoxExpression.tender,
    FoxExpression.confident,
    FoxExpression.shy,
    FoxExpression.surprised,
    FoxExpression.sleepy,
    FoxExpression.sad,
    FoxExpression.angry,
  ];

  Widget _photoTile() {
    final primary = Theme.of(context).colorScheme.primary;
    final photo = _photoBytes;
    final selected = photo != null;
    return PressableScale(
      onTap: _picking ? null : _pickPhoto,
      semanticLabel: l10n.profileAddPhotoOptional,
      selected: selected,
      child: Container(
        width: 62,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: primary.withValues(alpha: selected ? 1 : 0.5),
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: _picking
                  ? const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : photo != null
                  ? ClipOval(
                      child: Image.memory(
                        photo,
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                        cacheWidth:
                            (40 * MediaQuery.devicePixelRatioOf(context))
                                .ceil()
                                .clamp(1, 256),
                      ),
                    )
                  : Icon(Icons.photo_camera_rounded, size: 26, color: primary),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.profileYourPhoto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                color: primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _expressionTile(FoxExpression e) {
    final selected = _photoBytes == null && e == _expression;
    return PressableScale(
      onTap: () {
        Haptics.selectionClick();
        setState(() {
          _expression = e;
          // «صورتك أو ثعلبك»: اختيار تعبير يرجع بالثعلب ويشيل الصورة.
          _photoB64 = '';
        });
        _markDirty();
      },
      semanticLabel: e.labelFor(l10n),
      selected: selected,
      child: Container(
        width: 62,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(
          color: selected
              ? e.badgeColor.withValues(alpha: 0.13)
              : Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? e.badgeColor : Theme.of(context).dividerColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FoxExpressionAvatar(expression: e, size: 40, showBadge: false),
            const SizedBox(height: 2),
            Text(
              e.labelFor(l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                color: selected ? e.badgeColor : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepPhoto() {
    return _notebookSection(
      title: l10n.profileStepPhotoTitle,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _photoTile(),
            for (final e in _expressionOrder) ...[
              const SizedBox(width: 8),
              _expressionTile(e),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stepData() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final inputFill = dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.7);
    OutlineInputBorder border() => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: const Color(0xFFE8842C).withValues(alpha: dark ? 0.25 : 0.27),
      ),
    );
    InputDecoration deco(String hint) => InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: inputFill,
      isDense: true,
      contentPadding: const EdgeInsets.all(12),
      border: border(),
      enabledBorder: border(),
      focusedBorder: border().copyWith(
        borderSide: const BorderSide(color: Color(0xFFE8842C), width: 1.6),
      ),
    );
    return _notebookSection(
      title: l10n.profileNameBioTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameCtrl,
            minLines: 1,
            maxLines: 2,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              _markDirty();
              setState(() {});
            },
            decoration: deco(l10n.profileNameHint),
          ),
          const SizedBox(height: 9),
          TextField(
            controller: _bioCtrl,
            maxLines: 2,
            minLines: 1,
            maxLength: 120,
            onChanged: (_) {
              _markDirty();
              setState(() {});
            },
            decoration: deco(l10n.profileBio),
          ),
        ],
      ),
    );
  }

  Widget _stepDetails() {
    Widget genderSeg(UserGender g, String label) {
      final selected = _gender == g;
      return Expanded(
        child: PressableScale(
          onTap: () {
            Haptics.selectionClick();
            setState(() => _gender = g);
            _markDirty();
          },
          semanticLabel: label,
          selected: selected,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFE8842C) : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(
                color: selected
                    ? const Color(0xFFE8842C)
                    : const Color(0xFFE8842C).withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                color: selected ? Colors.white : null,
              ),
            ),
          ),
        ),
      );
    }

    final birth = _birthdate;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _notebookSection(
      title: l10n.profileDetailsTitle,
      child: Column(
        children: [
          // ذكر/أنثى فقط بأمر أحمد — بلا خيار ثالث نهائيًا.
          Row(
            children: [
              genderSeg(UserGender.male, l10n.profileMale),
              const SizedBox(width: 7),
              genderSeg(UserGender.female, l10n.profileFemale),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                l10n.profileBirthdateLabel,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PressableScale(
                  onTap: _pickBirthdate,
                  semanticLabel: l10n.profileBirthdate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: dark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.white.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFE8842C)
                            .withValues(alpha: dark ? 0.25 : 0.27),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            birth == null
                                ? l10n.profileBirthdateOptionalHint
                                : ThalabHubService.dayKey(birth),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              color: birth == null
                                  ? thalabMuted(context)
                                  : null,
                            ),
                          ),
                        ),
                        if (birth != null)
                          GestureDetector(
                            onTap: () {
                              setState(() => _birthdate = null);
                              _markDirty();
                            },
                            child: Tooltip(
                              message: l10n.profileBirthdateClear,
                              child: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: thalabMuted(context),
                              ),
                            ),
                          )
                        else
                          Icon(
                            Icons.calendar_month_rounded,
                            size: 19,
                            color: thalabMuted(context),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (birth != null) ...[const SizedBox(height: 12), _agePanel(birth)],
        ],
      ),
    );
  }

  /// حاسبة العمر مربوطة بالمستخدم نفسه (أمر أحمد 2026-12-26):
  /// عمره الدقيق من يوم ميلاده في ملفه، وعيد ميلاده القادم،
  /// وتذكيره — بلا أداة منفصلة في «المزيد».
  Widget _agePanel(DateTime birth) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final birthDay = DateTime(birth.year, birth.month, birth.day);
    final age = ageParts(birthDay, today);
    final totalDays = calendarDaysBetween(birthDay, today);
    final left = calendarDaysBetween(today, nextBirthday(birthDay, today));
    const gold = Color(0xFFC77F14);
    Widget mini(IconData icon, String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.white.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFFE8842C).withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 19, color: gold),
            const SizedBox(height: 5),
            Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
          ],
        ),
      ),
    );
    return Container(
      key: const ValueKey('profile-age-panel'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE8842C).withValues(alpha: 0.25),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.ageNowTitle,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: thalabMuted(context),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              l10n.ageValue(age.years, age.months, age.days),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.ageSub(totalDays, totalDays ~/ 7, totalDays * 24),
              style: TextStyle(fontSize: 12, color: thalabMuted(context)),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                mini(
                  Icons.celebration_rounded,
                  l10n.ageNextBirthday,
                  left == 0
                      ? l10n.ageBirthdayToday
                      : l10n.ageBirthdayInDays(left),
                ),
                const SizedBox(width: 9),
                mini(
                  Icons.calendar_month_rounded,
                  l10n.ageBornOn,
                  LocaleFormat.weekdayName(l10n, birthDay.weekday),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.cake_rounded, color: gold),
              title: Text(
                l10n.ageBirthdayReminder,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(l10n.ageBirthdayReminderSub),
              value: _birthdayReminder,
              onChanged: _toggleBirthdayReminder,
            ),
            if (_birthdayReminder)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule_rounded, color: gold),
                title: Text(l10n.ageBirthdayReminderTime),
                trailing: Text(_birthdayReminderTime.format(context)),
                onTap: _pickBirthdayReminderTime,
              ),
          ],
        ),
      ),
    );
  }

  /// كارت غلاف الدفتر فوق الشاشة: حافة برتقالية كحافة كتاب،
  /// الاسم و«بطاقتك في الثعلب» وزر مشاركة، وخط متقطع يفصل
  /// تاريخ الميلاد والمتبقي على عيد الميلاد. هو نفسه كارت
  /// المشاركة الملتقط صورة، وينعكس عليه كل تعديل فورًا.
  Widget _notebookCover() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    const spine = Color(0xFFC96A1E);
    final accent = dark ? const Color(0xFFF0A35E) : spine;
    final birth = _birthdate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final left = birth == null
        ? null
        : calendarDaysBetween(
            today,
            nextBirthday(DateTime(birth.year, birth.month, birth.day), today),
          );
    return RepaintBoundary(
      key: _idCardKey,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.35 : 0.12),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.topStart,
                      end: AlignmentDirectional.bottomEnd,
                      colors: dark
                          ? [const Color(0xFF2A2118), const Color(0xFF1D1712)]
                          : [const Color(0xFFFFF8EC), const Color(0xFFFDEED3)],
                    ),
                  ),
                ),
              ),
              const PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: 10,
                child: ColoredBox(color: spine),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(26, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _avatar(62),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.profileNotebookCardSub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: thalabMuted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _sharing ? null : _shareIdCard,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: accent,
                            side: BorderSide(color: accent, width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: _sharing
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  l10n.commonShare,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    CustomPaint(
                      size: const Size(double.infinity, 1.5),
                      painter: _DashedLinePainter(
                        color: spine.withValues(alpha: 0.4),
                      ),
                    ),
                    const SizedBox(height: 10),
                    PressableScale(
                      onTap: birth == null ? _pickBirthdate : null,
                      semanticLabel: l10n.profileBirthdate,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              birth == null
                                  ? '🎂 ${l10n.profileBirthdateOptionalHint}'
                                  : '🎂 ${birth.day} ${LocaleFormat.monthName(l10n, birth.month)} ${birth.year}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          if (left != null)
                            Text(
                              left == 0
                                  ? l10n.ageBirthdayToday
                                  : l10n.profileBirthdayRemaining(left),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: accent,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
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
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
          children: [
            _notebookCover(),
            const SizedBox(height: 13),
            _stepPhoto(),
            const SizedBox(height: 13),
            _stepData(),
            const SizedBox(height: 13),
            _stepDetails(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF09A44), Color(0xFFE07B1F)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE8842C).withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _save,
                child: Text(
                  l10n.profileSaveChanges,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// سطور صفحة الدفتر الأفقية الخفيفة كل ٣١ بكسل.
class _RuledLinesPainter extends CustomPainter {
  const _RuledLinesPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var y = 31.0; y < size.height; y += 31) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_RuledLinesPainter old) => old.color != color;
}

/// خط متقطع يفصل غلاف الدفتر عن سطر الميلاد.
class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    const dash = 6.0;
    const gap = 4.0;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(x + dash, size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter old) => old.color != color;
}
