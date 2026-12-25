// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/transitions.dart';

import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_expression.dart';
import '../../core/locale_format.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/theme.dart';
import '../../core/update_checker.dart';
import '../../core/vault_visibility.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'alarm/alarm_models.dart';
import 'alarm/alarm_service.dart';
import 'more_corner_design.dart';
import 'more_hub_widgets.dart';
import 'more_registry.dart';
import 'system/profile_and_settings.dart';
import 'system/update_banner.dart';
import '../../core/error_log.dart';

/// رئيسية «المزيد» (تصور 2026-12-25 المعتمد): بلا ركن طلاب
/// ولا واحة تركيز ولا منشئ QR. العنوان وجنبه وضع فاتح/ليلي،
/// ثم مشاركة في الوسط، وترس الإعدادات أقصى الطرف. الملف
/// التعريفي فوق، ثم بطاقات مشهد مرسومة بلون هوية كل قسم:
/// منبّه الثعلب كحلي عريض بشروق وحالته الحقيقية، ملاحظات
/// سريعة صفراء عريضة بمعاينة حقيقية، خزنة الثعلب السرية
/// بنفسجية عريضة بالثعلب بالمفتاح وكبسولة مقفول (تحترم
/// إخفاء الخزنة)، حاسبة العمر ذهبية وكلمات المرور فيروزية
/// صفًا واحدًا، والنسخ الاحتياطي سماوي وعن المطوّر أخضر
/// صفًا أسفل. لا عنوان فاصل ولا تكرار ملف/إعدادات أسفل.
class MoreHubScreen extends StatefulWidget {
  const MoreHubScreen({super.key});

  @override
  State<MoreHubScreen> createState() => _MoreHubScreenState();
}

class _MoreHubScreenState extends State<MoreHubScreen>
    with WidgetsBindingObserver {
  final _hub = ThalabHubService.instance;
  int _hijriOffset = 0;
  bool _wasActive = true;

  /// نسخة أحدث وجدها فحص الـ١٠ أيام التلقائي ولم تُخفَ بعد.
  String? _updateVersion;

  /// حالة البطاقات الحقيقية: المنبّه القادم، معاينة أحدث
  /// الملاحظات، ووقت آخر نسخة احتياطية. تُقرأ من التفضيلات
  /// مباشرة بلا آثار جانبية (لا استهلاك أحداث منبّه ولا
  /// تثبيت مواعيد من مجرد فتح «المزيد»).
  (FoxAlarm, DateTime)? _nextAlarm;
  List<MoreNotePreview> _notesPreview = const [];
  DateTime? _lastBackupAt;

  /// بايتات صورة الملف مفكوكة مرة واحدة لكل قيمة محفوظة:
  /// فكّ base64 من جديد في كل بناء كان يعطي MemoryImage بهوية
  /// جديدة فتُعاد إعادة فكّ الصورة نفسها مع كل تحديث للوحة.
  String _photoB64Seen = '';
  Uint8List? _photoBytesSeen;

  Uint8List? get _profilePhotoBytes {
    final b64 = _hub.profilePhotoB64;
    if (b64 != _photoB64Seen) {
      _photoB64Seen = b64;
      try {
        _photoBytesSeen = b64.isEmpty ? null : base64Decode(b64);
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hub.init();
    VaultVisibility.load();
    // ثعلب الخزنة جاهز من أول إطار بلا ظهور متأخر.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        precacheImage(
          const AssetImage('assets/images/onboarding/fox_key.webp'),
          context,
        );
      }
    });
    _loadHijriOffset();
    _loadCardStates();
    _checkForUpdate();
  }

  /// فحص التحديث التلقائي عند فتح «المزيد»: يحترم إيقاف
  /// المستخدم واستحقاق الـ١٠ أيام داخل UpdateChecker نفسه،
  /// فلا شبكة إلا عند الاستحقاق، والتنبيه شريط هادئ هنا فقط.
  Future<void> _checkForUpdate() async {
    final version = await UpdateChecker.newerVersion();
    if (mounted && version != null) {
      setState(() => _updateVersion = version);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadHijriOffset() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _hijriOffset = prefs.getInt('hijri_day_offset') ?? 0);
  }

  /// قراءة حالات البطاقات من مفاتيح التفضيلات القائمة نفسها
  /// (منبّه/ملاحظات/نسخ) بفكّ متسامح: أي بيانات تالفة تعني
  /// حالة فارغة صادقة لا تعطلًا ولا أرقامًا مخترعة.
  Future<void> _loadCardStates() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    (FoxAlarm, DateTime)? next;
    try {
      final rawAlarms = prefs.getString(AlarmService.alarmsKey);
      final rawSettings = prefs.getString(AlarmService.settingsKey);
      final settings = AlarmSettings.fromJson(
        rawSettings == null ? null : jsonDecode(rawSettings),
      );
      final decoded = rawAlarms == null ? null : jsonDecode(rawAlarms);
      if (decoded is List) {
        for (final alarm
            in decoded.map(FoxAlarm.fromJson).whereType<FoxAlarm>()) {
          final when = nextAlarmOccurrence(alarm, settings);
          if (when != null && (next == null || when.isBefore(next.$2))) {
            next = (alarm, when);
          }
        }
      }
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'more-hub:alarm-state');
    }

    var notes = const <MoreNotePreview>[];
    try {
      final decoded = jsonDecode(
        prefs.getString('more_quick_notes_v1') ?? '[]',
      );
      if (decoded is List) {
        final parsed = <(MoreNotePreview, int)>[];
        for (final item in decoded) {
          if (item is! Map) continue;
          final text = '${item['text'] ?? item['title'] ?? item['body'] ?? ''}'
              .trim();
          if (text.isEmpty) continue;
          parsed.add((
            (text: text, pinned: item['pinned'] == true),
            item['updatedAtMs'] is num
                ? (item['updatedAtMs'] as num).toInt()
                : 0,
          ));
        }
        parsed.sort((a, b) {
          if (a.$1.pinned != b.$1.pinned) return a.$1.pinned ? -1 : 1;
          return b.$2.compareTo(a.$2);
        });
        notes = [for (final p in parsed.take(3)) p.$1];
      }
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'more-hub:notes-preview');
    }

    final backupMs = prefs.getInt('last_backup_at_ms');
    if (!mounted) return;
    setState(() {
      _nextAlarm = next;
      _notesPreview = notes;
      _lastBackupAt = backupMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(backupMs);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // عند الرجوع لتبويب «المزيد» نحدّث الهوية وحالات البطاقات
    // (المنبّه/الملاحظات قد تغيّرا في قسميهما).
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_wasActive) {
      _hub.refresh();
      _loadHijriOffset();
      _loadCardStates();
      _checkForUpdate();
    }
    _wasActive = active;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _hub.refresh();
      _loadHijriOffset();
      _loadCardStates();
    }
  }

  String _dateLine(AppLocalizations l10n) {
    final now = DateTime.now();
    final h = HijriCalendar.fromDate(now.add(Duration(days: _hijriOffset)));
    return LocaleFormat.dateLine(
      l10n,
      date: now,
      hijriDay: h.hDay,
      hijriMonth: h.hMonth.clamp(1, 12),
      hijriYear: h.hYear,
    );
  }

  Future<void> _openTool(MoreTool tool) async {
    await tool.open(context);
    if (mounted) {
      _hub.refresh();
      _loadCardStates();
    }
  }

  Future<void> _pushAndRefresh(Widget page) async {
    await Navigator.push(context, ThalabPageRoute(builder: (_) => page));
    if (mounted) {
      _hub.refresh();
      _loadCardStates();
    }
  }

  String _repeatLabel(AppLocalizations l10n, FoxAlarm alarm) =>
      switch (alarm.repeat) {
        AlarmRepeat.once => l10n.alarmRepeatOnce,
        AlarmRepeat.daily => l10n.alarmRepeatDaily,
        AlarmRepeat.weekdays => l10n.alarmRepeatWeekdays,
        AlarmRepeat.custom => l10n.alarmRepeatCustom,
        AlarmRepeat.interval => l10n.alarmRepeatInterval(
          '${alarm.intervalDays}',
        ),
        AlarmRepeat.date => l10n.alarmRepeatDate,
      };

  String _relativeDay(AppLocalizations l10n, DateTime when) {
    final today = alarmDateOnly(DateTime.now());
    final day = alarmDateOnly(when);
    if (day == today) return l10n.alarmToday;
    if (day == today.add(const Duration(days: 1))) return l10n.alarmTomorrow;
    return '${when.day}/${when.month}/${when.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final alarm = MoreRegistry.byId('alarm')!;
    final notes = MoreRegistry.byId('notes')!;
    final vault = MoreRegistry.byId('vault')!;
    final age = MoreRegistry.byId('age')!;
    final password = MoreRegistry.byId('password')!;
    final backup = MoreRegistry.byId('backup')!;
    final developer = MoreRegistry.byId('developer')!;

    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        var entrance = 0;
        Widget enter(Widget child) =>
            MoreEntrance(index: entrance++, child: child);
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
              children: [
                enter(_buildHeader(context)),
                if (_updateVersion != null) ...[
                  const SizedBox(height: 12),
                  enter(
                    UpdateBanner(
                      version: _updateVersion!,
                      onDismiss: () async {
                        await UpdateChecker.dismiss(_updateVersion!);
                        if (mounted) {
                          setState(() => _updateVersion = null);
                        }
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                enter(_buildIdentity(context)),
                const SizedBox(height: 11),
                enter(_alarmCard(context, alarm)),
                const SizedBox(height: 11),
                enter(
                  MoreSceneCard(
                    key: const ValueKey('more-tool-notes'),
                    kind: MoreSceneKind.notes,
                    accent: notes.color,
                    title: notes.titleFor(l10n),
                    subtitle: notes.subtitleFor(l10n),
                    minHeight: 148,
                    onTap: () => _openTool(notes),
                    child: MoreNotesPreview(
                      notes: _notesPreview,
                      emptyLabel: l10n.moreNotesEmpty,
                      emptyHint: l10n.moreNotesEmptyHint,
                    ),
                  ),
                ),
                // إخفاء الخزنة من «المزيد» بطلب المستخدم: البطاقة
                // ومسافتها تختفيان، والوصول بالضغط المطوّل على
                // تبويب «المزيد» في الشريط السفلي.
                ValueListenableBuilder<bool>(
                  valueListenable: VaultVisibility.hidden,
                  builder: (context, vaultHidden, _) => vaultHidden
                      ? const SizedBox.shrink()
                      : Column(
                          children: [
                            const SizedBox(height: 11),
                            enter(
                              MoreSceneCard(
                                key: const ValueKey('more-tool-vault'),
                                kind: MoreSceneKind.vault,
                                accent: vault.color,
                                title: vault.titleFor(l10n),
                                subtitle: vault.subtitleFor(l10n),
                                minHeight: 100,
                                onTap: () => _openTool(vault),
                                leading: ExcludeSemantics(
                                  child: MoreCalmFloat(
                                    pulse: true,
                                    child: Image.asset(
                                      'assets/images/onboarding/fox_key.webp',
                                      width: 62,
                                      height: 62,
                                      fit: BoxFit.contain,
                                      cacheWidth:
                                          (62 *
                                                  MediaQuery.devicePixelRatioOf(
                                                    context,
                                                  ))
                                              .ceil()
                                              .clamp(1, 256),
                                    ),
                                  ),
                                ),
                                trailing: MoreScenePill(
                                  label: l10n.vaultFilterLocked,
                                  deep: true,
                                  icon: Icons.lock_rounded,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 11),
                enter(
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: MoreSceneCard(
                            key: const ValueKey('more-tool-age'),
                            kind: MoreSceneKind.age,
                            accent: age.color,
                            title: age.titleFor(l10n),
                            subtitle: age.subtitleFor(l10n),
                            minHeight: 124,
                            onTap: () => _openTool(age),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: MoreSceneCard(
                            key: const ValueKey('more-tool-password'),
                            kind: MoreSceneKind.password,
                            accent: password.color,
                            title: password.titleFor(l10n),
                            subtitle: password.subtitleFor(l10n),
                            minHeight: 124,
                            onTap: () => _openTool(password),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: MoreScenePill(
                                label: l10n.passwordStrengthStrong,
                                dots: 6,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 11),
                enter(
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: MoreSceneCard(
                            key: const ValueKey('more-tool-backup'),
                            kind: MoreSceneKind.backup,
                            accent: backup.color,
                            title: backup.titleFor(l10n),
                            subtitle: backup.subtitleFor(l10n),
                            minHeight: 124,
                            onTap: () => _openTool(backup),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: MoreScenePill(
                                label: _lastBackupAt == null
                                    ? l10n.backupDataSafe
                                    : '${_lastBackupAt!.day}/${_lastBackupAt!.month}/${_lastBackupAt!.year}',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: MoreSceneCard(
                            key: const ValueKey('more-tool-developer'),
                            kind: MoreSceneKind.developer,
                            accent: developer.color,
                            title: developer.titleFor(l10n),
                            subtitle: l10n.developerName,
                            minHeight: 124,
                            onTap: () => _openTool(developer),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// بطاقة المنبّه الكحلية العريضة: مشهد شروق عقاربه على
  /// المنبّه القادم الحقيقي، وقته كبيرًا ويومه وتكراره
  /// كبسولة؛ وبلا منبّه قادم حالة فارغة صادقة.
  Widget _alarmCard(BuildContext context, MoreTool alarm) {
    final l10n = AppLocalizations.of(context);
    final next = _nextAlarm;
    return MoreSceneCard(
      key: const ValueKey('more-tool-alarm'),
      kind: MoreSceneKind.alarm,
      accent: alarm.color,
      title: alarm.titleFor(l10n),
      subtitle: next == null ? alarm.subtitleFor(l10n) : null,
      minHeight: 138,
      clockTime: next == null
          ? null
          : TimeOfDay(hour: next.$2.hour, minute: next.$2.minute),
      onTap: () => _openTool(alarm),
      child: next == null
          ? Text(
              l10n.alarmNoNext,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900,
                height: 1.3,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    TimeOfDay(
                      hour: next.$2.hour,
                      minute: next.$2.minute,
                    ).format(context),
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 31,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    '${l10n.alarmNext} · ${_relativeDay(l10n, next.$2)}',
                    if (next.$1.label.isNotEmpty) next.$1.label,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFD9E1F2),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 7),
                MoreScenePill(label: _repeatLabel(l10n, next.$1), deep: true),
              ],
            ),
    );
  }

  /// العنوان وثلاثة اختصارات متناسقة: وضع فاتح/ليلي جنب
  /// العنوان، مشاركة التطبيق في الوسط، وترس الإعدادات
  /// أقصى الطرف (أعلى اليسار في RTL).
  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.navMore,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
        ),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.instance.mode,
          builder: (context, mode, _) {
            final dark = ThemeController.instance.isDark;
            return _shortcut(
              context,
              key: const ValueKey('more-shortcut-theme'),
              icon: dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: MoreSunny.goldDeep,
              tooltip: dark
                  ? l10n.moreHubThemeLightTooltip
                  : l10n.moreHubThemeDarkTooltip,
              onTap: () => ThemeController.instance.toggle(),
            );
          },
        ),
        const SizedBox(width: 8),
        _shortcut(
          context,
          key: const ValueKey('more-shortcut-share'),
          icon: Icons.ios_share_rounded,
          color: MoreCornerColors.developer,
          tooltip: l10n.moreHubShareApp,
          onTap: () => showShareAppSheet(context),
        ),
        const SizedBox(width: 8),
        _shortcut(
          context,
          key: const ValueKey('more-shortcut-settings'),
          icon: Icons.settings_rounded,
          color: ThalabPalette.accentReadable(context),
          tooltip: l10n.commonSettings,
          onTap: () => _pushAndRefresh(const AppSettingsScreen()),
        ),
      ],
    );
  }

  Widget _shortcut(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: PressableScale(
        key: key,
        onTap: onTap,
        semanticLabel: tooltip,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Icon(
            icon,
            size: 21,
            color: thalabColorOnSurface(
              color,
              theme.brightness == Brightness.dark,
              3.2,
            ),
          ),
        ),
      ),
    );
  }

  /// الملف التعريفي فوق: صورة المستخدم من جهازه أو تعبير
  /// الثعلب وشارة مزاجه، الاسم أو التحية، النبذة إن وجدت
  /// وإلا التاريخ الهجري/الميلادي، وكبسولة الملف في الطرف.
  /// نقره يفتح الملف التعريفي.
  Widget _buildIdentity(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expression = FoxExpression.fromId(_hub.profileMoodId);
    final photoBytes = _profilePhotoBytes;
    final greeting = LocaleFormat.greeting(l10n, DateTime.now().hour);
    final bio = _hub.profileBio.trim();
    final dark = ThalabPalette.isDark(context);
    return PressableScale(
      key: const ValueKey('more-identity'),
      onTap: () async {
        await Navigator.push(
          context,
          ThalabPageRoute(builder: (_) => const UserProfileScreen()),
        );
        if (mounted) _hub.refresh();
      },
      semanticLabel: l10n.profileTitle,
      child: ThalabCardSurface(
        color: ThalabPalette.accent(context),
        seed: 'identity',
        pattern: 0,
        vivid: true,
        minHeight: 84,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            // صورة المستخدم من جهازه إن اختارها، وإلا تعبير الثعلب؛
            // حذفها من الملف يرجع بالتعبير هنا تلقائيًا.
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: dark ? 0.10 : 0.55),
                border: Border.all(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.7),
                  width: 2,
                ),
              ),
              child: photoBytes != null
                  ? Stack(
                      alignment: AlignmentDirectional.bottomEnd,
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundImage: MemoryImage(photoBytes),
                        ),
                        Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: expression.badgeColor.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                          child: Icon(
                            expression.badgeIcon,
                            size: 11,
                            color: expression.badgeColor,
                          ),
                        ),
                      ],
                    )
                  : Center(
                      child: FoxExpressionAvatar(
                        expression: expression,
                        size: 44,
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _hub.userName.isEmpty
                        ? greeting
                        : l10n.moreHubGreetingWithName(greeting, _hub.userName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ThalabPalette.text(context),
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    bio.isNotEmpty ? bio : _dateLine(l10n),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ThalabPalette.muted(context),
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 118),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37)
                      .withValues(alpha: dark ? 0.22 : 0.28),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.profileTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ThalabPalette.text(context),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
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
