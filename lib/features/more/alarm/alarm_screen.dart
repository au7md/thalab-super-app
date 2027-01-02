// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/labelled_switch.dart';

import '../../../core/rafiq_notifications_service.dart';
import '../../../core/transitions.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'alarm_design.dart';
import 'alarm_editor.dart';
import 'alarm_models.dart';
import 'alarm_service.dart';
import 'alarm_sounds.dart';

/// رئيسية المنبّه كما التصور المعتمد: كارت القادم بشمسه واسمه،
/// ثم كارت لكل منبّه باسمه مكتوبًا عليه من بره ونقط خياراته،
/// وزر ＋. بلا تبويبات وبلا نوم وإجازة.
class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key});
  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  static const _accent = MoreCornerColors.alarm;
  List<FoxAlarm> _alarms = const [];

  /// أصوات مختارة غير موجودة على الجهاز (تنزيل لم يتم/ملف
  /// هاتف لم يسافر مع النسخة الاحتياطية): يرنّ المدمج
  /// ويُقال ذلك في كارت المنبّه بدل الرنين به صامتًا عن السبب.
  Set<String> _unavailableSoundIds = const {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bundle = await AlarmService.load();
    if (!mounted) return;
    setState(() {
      _alarms = bundle.alarms;
      _loaded = true;
    });
    await AlarmService.syncNative(alarms: _alarms);
    // فحص توفّر الأصوات (قراءة ملفات وبصمات) لا يحجب الشاشة:
    // يصل بعده ويُظهر غياب الصوت في الكارت.
    final unavailable = await _unavailableSounds(_alarms);
    if (mounted) setState(() => _unavailableSoundIds = unavailable);
  }

  Future<Set<String>> _unavailableSounds(List<FoxAlarm> alarms) async {
    final unavailable = <String>{};
    for (final soundId in alarms.map((a) => a.soundId).toSet()) {
      if (await AlarmSounds.availability(soundId) !=
          AlarmSoundAvailability.available) {
        unavailable.add(soundId);
      }
    }
    return unavailable;
  }

  Future<void> _save({Set<String> cancelTransientIds = const {}}) async {
    _alarms = await AlarmService.save(
      alarms: _alarms,
      cancelTransientIds: cancelTransientIds,
    );
    if (mounted) setState(() {});
  }

  /// بلا إذن إشعارات يرنّ الصوت ولا تظهر شاشة الرنين فوق
  /// القفل؛ لحظة حفظ منبّه مفعّل هي لحظة الطلب الصحيحة.
  Future<void> _ensureNotificationPermission() async {
    final service = RafiqNotificationsService.instance;
    if (!await service.notificationsEnabled()) {
      await service.requestPermissionsFromUi();
    }
  }

  Future<void> _edit([FoxAlarm? alarm]) async {
    final result = await Navigator.push<FoxAlarm>(
      context,
      ThalabPageRoute(builder: (_) => AlarmEditorScreen(initial: alarm)),
    );
    if (result == null || !mounted) return;
    final index = _alarms.indexWhere((a) => a.id == result.id);
    _alarms = index >= 0
        ? [for (final a in _alarms) a.id == result.id ? result : a]
        : [..._alarms, result];
    _unavailableSoundIds = await _unavailableSounds(_alarms);
    await _save();
    if (result.enabled) await _ensureNotificationPermission();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).alarmSaved)),
      );
    }
  }

  Future<void> _delete(FoxAlarm alarm) async {
    final index = _alarms.indexWhere((a) => a.id == alarm.id);
    _alarms = _alarms.where((a) => a.id != alarm.id).toList();
    // حذف منبّه له غفوة/تأكيد جارٍ يلغيهما أيضًا.
    await _save(cancelTransientIds: {alarm.id});
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.alarmDeleted),
        action: SnackBarAction(
          label: l10n.alarmUndo,
          onPressed: () async {
            _alarms = [..._alarms]
              ..insert(index.clamp(0, _alarms.length), alarm);
            await _save();
          },
        ),
      ),
    );
  }

  /// ورقة نقط الكارت: تعديل ونسخ وحذف، وتخطّي المرة القادمة
  /// للمخصص وحده (تخطّي مرة واحدة إلغاء مقنّع).
  Future<void> _options(FoxAlarm alarm) async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 2, bottom: 10),
                child: Text(
                  '${alarmTimeLabel(context, alarm.hour, alarm.minute)}'
                  '${alarm.label.isEmpty ? '' : ' · ${alarm.label}'}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              AlarmCard(
                children: [
                  AlarmRow(
                    icon: Icons.edit_rounded,
                    title: l10n.alarmEditShort,
                    trailing: const SizedBox.shrink(),
                    onTap: () => Navigator.pop(context, 'edit'),
                  ),
                  if (alarm.enabled && alarm.repeat == AlarmRepeat.custom)
                    AlarmRow(
                      icon: Icons.skip_next_rounded,
                      title: l10n.alarmSkipNext,
                      trailing: const SizedBox.shrink(),
                      onTap: () => Navigator.pop(context, 'skip'),
                    ),
                  AlarmRow(
                    icon: Icons.copy_rounded,
                    title: l10n.alarmDuplicateLong,
                    trailing: const SizedBox.shrink(),
                    onTap: () => Navigator.pop(context, 'copy'),
                  ),
                  AlarmRow(
                    icon: Icons.delete_outline_rounded,
                    title: l10n.commonDelete,
                    titleColor: const Color(0xFFD64545),
                    trailing: const SizedBox.shrink(),
                    onTap: () => Navigator.pop(context, 'delete'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'edit':
        await _edit(alarm);
      case 'skip':
        final next = nextAlarmOccurrence(alarm);
        if (next != null) {
          _alarms = [
            for (final a in _alarms)
              a.id == alarm.id ? a.copyWith(skipNextDate: next) : a,
          ];
          await _save();
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(l10n.alarmSkippedNext)));
          }
        }
      case 'copy':
        _alarms = [
          ..._alarms,
          alarm.copyWith(
            id: 'alarm_${DateTime.now().millisecondsSinceEpoch}',
            clearSkipNext: true,
          ),
        ];
        await _save();
      case 'delete':
        await _delete(alarm);
    }
  }

  (FoxAlarm, DateTime)? get _next {
    (FoxAlarm, DateTime)? best;
    for (final alarm in _alarms) {
      final when = nextAlarmOccurrence(alarm);
      if (when != null && (best == null || when.isBefore(best.$2))) {
        best = (alarm, when);
      }
    }
    return best;
  }

  String _relativeDay(AppLocalizations l10n, DateTime when) {
    final today = alarmDateOnly(DateTime.now());
    final day = alarmDateOnly(when);
    if (day == today) return l10n.alarmToday;
    if (day == DateTime(today.year, today.month, today.day + 1)) {
      return l10n.alarmTomorrow;
    }
    return alarmWeekdayName(l10n, when.weekday);
  }

  String _inLabel(AppLocalizations l10n, DateTime when) {
    final diff = when.difference(DateTime.now());
    if (diff.inHours <= 0) {
      return l10n.alarmInMinutes(diff.inMinutes.clamp(1, 59).toString());
    }
    return l10n.alarmIn(
      diff.inHours.toString(),
      (diff.inMinutes % 60).toString(),
    );
  }

  /// كارت الشروق: القادم بطل الشاشة بشمس طالعة واسمه وباقيه.
  Widget _hero(AppLocalizations l10n, (FoxAlarm, DateTime)? next) {
    final dark = ThalabPalette.isDark(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: dark
                ? const [Color(0xFF1C2C52), Color(0xFF131F3C)]
                : const [Color(0xFFFDF3DF), Color(0xFFF6DFBA)],
          ),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -64,
              bottom: -92,
              child: Container(
                width: 160,
                height: 160,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0xFFF6A355), Color(0xFFE8762C)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: next == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.alarmNoNext,
                          style: TextStyle(
                            color: ThalabPalette.text(context),
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.alarmNoNextSub,
                          style: TextStyle(color: ThalabPalette.muted(context)),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (dark ? Colors.white : alarmAccent)
                                .withValues(alpha: dark ? 0.14 : 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${l10n.alarmNextShort} · ${_relativeDay(l10n, next.$2)}',
                            style: TextStyle(
                              color: ThalabPalette.text(context),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          alarmTimeLabel(context, next.$2.hour, next.$2.minute),
                          style: TextStyle(
                            color: ThalabPalette.text(context),
                            fontSize: 52,
                            fontWeight: FontWeight.w900,
                            height: 1.25,
                          ),
                        ),
                        Text(
                          next.$1.label.isEmpty
                              ? _inLabel(l10n, next.$2)
                              : '${next.$1.label} · ${_inLabel(l10n, next.$2)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ThalabPalette.muted(context),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// كارت منبّه: المعاد، واسمه برتقاليًا تحته، وتكراره صغيرًا،
  /// ونقط خياراته ومفتاحه في الطرف.
  Widget _alarmCard(AppLocalizations l10n, FoxAlarm alarm) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      decoration: moreCornerCardDecoration(context, accent: _accent),
      child: InkWell(
        onTap: () => _edit(alarm),
        onLongPress: () => _options(alarm),
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 10, 10),
          child: Row(
            children: [
              Expanded(
                child: Opacity(
                  opacity: alarm.enabled ? 1 : 0.45,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alarmTimeLabel(context, alarm.hour, alarm.minute),
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                          color: ThalabPalette.text(context),
                        ),
                      ),
                      if (alarm.label.isNotEmpty)
                        Text(
                          alarm.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: dark
                                ? const Color(0xFFF59A4E)
                                : const Color(0xFFC95F1A),
                          ),
                        ),
                      Text(
                        alarmRepeatSummary(l10n, alarm),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ThalabPalette.muted(context),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_unavailableSoundIds.contains(alarm.soundId))
                        Text(
                          l10n.alarmSoundUnavailableFallback,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ThalabPalette.readable(
                              context,
                              const Color(0xFFB45309),
                            ),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.alarmOptions,
                    onPressed: () => _options(alarm),
                    icon: const AlarmDots(),
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 40,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  LabelledSwitch(
                    label: alarm.label.isEmpty
                        ? '${l10n.alarmTitle} ${alarmTimeLabel(context, alarm.hour, alarm.minute)}'
                        : '${alarm.label} ${alarmTimeLabel(context, alarm.hour, alarm.minute)}',
                    value: alarm.enabled,
                    onChanged: (value) async {
                      _alarms = [
                        for (final a in _alarms)
                          a.id == alarm.id
                              ? a.copyWith(
                                  enabled: value,
                                  // إعادة تفعيل «مرة واحدة» منتهية صراحة:
                                  // مرساة جديدة من الآن، لا موعد ماضٍ
                                  // لا يرنّ أبدًا.
                                  clearAnchor:
                                      value &&
                                      a.repeat == AlarmRepeat.once &&
                                      isOneShotAlarmFinished(
                                        a,
                                        now: DateTime.now(),
                                      ),
                                )
                              : a,
                      ];
                      await _save(
                        cancelTransientIds: value ? const {} : {alarm.id},
                      );
                      if (value) await _ensureNotificationPermission();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// أول مرة: الثعلب ومنبّهات جاهزة للبدء وزائد كبير.
  Widget _empty(AppLocalizations l10n) {
    final presets = <(int, int, String)>[
      (5, 30, l10n.alarmPresetFajr),
      (7, 0, l10n.alarmPresetStudy),
      (9, 0, l10n.alarmPresetWork),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        const SizedBox(height: 90),
        Center(
          child: Image.asset(
            'assets/images/onboarding/fox_wave.webp',
            width: 120,
            height: 120,
            cacheWidth: (120 * MediaQuery.devicePixelRatioOf(context))
                .ceil()
                .clamp(1, 294),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.alarmNoAlarmsYet,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            for (final preset in presets) ...[
              if (preset != presets.first) const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => _edit(
                    FoxAlarm(
                      id: 'alarm_${DateTime.now().millisecondsSinceEpoch}',
                      hour: preset.$1,
                      minute: preset.$2,
                      label: preset.$3,
                      repeat: AlarmRepeat.custom,
                      weekdays: const {1, 2, 3, 4, 5, 6, 7},
                    ),
                  ),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: moreCornerCardDecoration(
                      context,
                      accent: _accent,
                    ),
                    child: Column(
                      children: [
                        Text(
                          alarmTimeLabel(context, preset.$1, preset.$2),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          preset.$3,
                          style: TextStyle(
                            color: ThalabPalette.muted(context),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 26),
        Center(
          child: AlarmPlusButton(
            key: const ValueKey('alarm-add'),
            size: 72,
            onPressed: () => _edit(),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent, // خلفية التطبيق الموحّدة
      floatingActionButton: _loaded && _alarms.isNotEmpty
          ? AlarmPlusButton(
              key: const ValueKey('alarm-add'),
              onPressed: () => _edit(),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            MoreCornerHeader(
              title: l10n.alarmTitle,
              accent: _accent,
              foxAsset: 'assets/images/onboarding/fox_wave.webp',
            ),
            Expanded(
              child: !_loaded
                  ? const ThalabLoading()
                  : _alarms.isEmpty
                  ? _empty(l10n)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                      children: [
                        _hero(l10n, _next),
                        const SizedBox(height: 12),
                        for (final alarm in _alarms) ...[
                          _alarmCard(l10n, alarm),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
