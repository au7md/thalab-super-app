import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/corrupt_json_quarantine.dart';
import '../../../core/error_log.dart';
import '../../../core/locale_controller.dart';
import '../../../l10n/app_localizations.dart';
import 'alarm_models.dart';
import 'alarm_sounds.dart';

class AlarmBundle {
  const AlarmBundle({
    required this.alarms,
    required this.settings,
    required this.history,
  });
  final List<FoxAlarm> alarms;
  final AlarmSettings settings;
  final List<AlarmHistoryEvent> history;
}

class AlarmService {
  AlarmService._();
  static const alarmsKey = 'alarm_alarms_v1';
  static const settingsKey = 'alarm_settings_v1';
  static const historyKey = 'alarm_history_v1';
  static const _channel = MethodChannel('com.au7md.thalab_app/alarm');

  static Future<AlarmBundle> load() async {
    final prefs = await SharedPreferences.getInstance();
    final freshEvents = await _consumeNativeEvents(prefs);
    var alarms = _decodeAlarms(prefs.getString(alarmsKey));
    // منبّه «مرة واحدة»/بتاريخ انتهى يُطفأ فعليًا ولا يتجدّد
    // لليوم التالي عند المزامنة: حدث رنين فعلي (إيقاف/غفوة/
    // سقف أمان يُسجَّل إيقافًا/فوات بعد قتل العملية) أو موعد
    // مرّ بأكثر من مهلة الرنين المتأخر. الغفوة أو التأكيد
    // الجاريان في النظام الأصلي لا يلغيهما إطفاء الأصل.
    // و«مرة واحدة» بلا مرساة (بيانات قديمة/نسخة مستعادة)
    // تُثبَّت الآن، وإلا زحف موعدها يومًا بعد يوم عند كل
    // مزامنة بلا حفظ.
    final now = DateTime.now();
    final finishedIds = {
      for (final e in freshEvents)
        if (e.action == 'stopped' ||
            e.action == 'snoozed' ||
            e.action == 'missed' ||
            e.action == 'confirmed')
          e.alarmId,
    };
    var changed = false;
    alarms = [
      for (final alarm in alarms)
        if (alarm.enabled &&
            isOneShotAlarmFinished(alarm, now: now, finishedIds: finishedIds))
          () {
            changed = true;
            return alarm.copyWith(enabled: false, clearSkipNext: true);
          }()
        else if (alarm.enabled &&
            alarm.repeat == AlarmRepeat.once &&
            alarm.anchorDate == null)
          () {
            changed = true;
            return anchorOnceAlarm(alarm, now: now);
          }()
        else
          alarm,
    ];
    if (changed) {
      await prefs.setString(
        alarmsKey,
        jsonEncode(alarms.map((a) => a.toJson()).toList()),
      );
    }
    return AlarmBundle(
      alarms: alarms,
      settings: AlarmSettings.fromJson(
        _decodeJson(prefs.getString(settingsKey), 'alarm:settings'),
      ),
      history: _decodeHistory(prefs.getString(historyKey)),
    );
  }

  static Object? _decodeJson(String? raw, String where) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (e) {
      CorruptJsonQuarantine.preserve(where: where, raw: raw);
      ErrorLog.instance.record(
        'alarm: JSON unreadable',
        StackTrace.current,
        kind: 'alarm',
        where: where,
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }

  static List<FoxAlarm> _decodeAlarms(String? raw) {
    final decoded = _decodeJson(raw, 'alarm:alarms');
    if (decoded is! List) return const [];
    final seen = <String>{};
    return [
      for (final alarm in decoded.map(FoxAlarm.fromJson))
        if (alarm != null && seen.add(alarm.id)) alarm,
    ];
  }

  static List<AlarmHistoryEvent> _decodeHistory(String? raw) {
    final decoded = _decodeJson(raw, 'alarm:history');
    if (decoded is! List) return const [];
    return decoded
        .map(AlarmHistoryEvent.fromJson)
        .whereType<AlarmHistoryEvent>()
        .toList()
      ..sort((a, b) => b.atMs.compareTo(a.atMs));
  }

  /// يحفظ ويعيد القائمة بعد تثبيت مواعيد «مرة واحدة» حتى تعرض
  /// الواجهة اليوم المثبّت نفسه لا حسابًا يزحف.
  static Future<List<FoxAlarm>> save({
    required List<FoxAlarm> alarms,
    required AlarmSettings settings,
    Set<String> cancelTransientIds = const {},
  }) async {
    final normalized = [for (final a in alarms) anchorOnceAlarm(a)];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      alarmsKey,
      jsonEncode(normalized.map((a) => a.toJson()).toList()),
    );
    await prefs.setString(settingsKey, jsonEncode(settings.toJson()));
    await syncNative(
      alarms: normalized,
      settings: settings,
      cancelTransientIds: cancelTransientIds,
    );
    return normalized;
  }

  static int _occurrenceId(String alarmId, DateTime when, String kind) {
    var hash = 2166136261;
    for (final unit
        in '$kind|$alarmId|${when.millisecondsSinceEpoch}'.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7fffffff;
    }
    // نطاق بعيد عن معرّفات الأذان والإشعارات الحالية.
    return 700000000 + (hash % 1000000000);
  }

  static Future<void> _syncQueue = Future<void>.value();

  /// المزامنات متسلسلة: حفظان متزامنان (تبديل سريع/حذف وتراجع)
  /// كانا يتسابقان فيكتب الأقدم فوق الأحدث في النظام الأصلي.
  static Future<void> syncNative({
    required List<FoxAlarm> alarms,
    required AlarmSettings settings,
    Set<String> cancelTransientIds = const {},
  }) {
    final run = _syncQueue.then(
      (_) => _syncNativeNow(
        alarms: alarms,
        settings: settings,
        cancelTransientIds: cancelTransientIds,
      ),
    );
    _syncQueue = run.catchError((Object e) {
      ErrorLog.recordSwallowed(e, where: 'alarm:sync-queue');
    });
    return run;
  }

  static Future<void> _syncNativeNow({
    required List<FoxAlarm> alarms,
    required AlarmSettings settings,
    required Set<String> cancelTransientIds,
  }) async {
    final l10n = lookupAppLocalizations(LocaleController.instance.locale.value);
    final now = DateTime.now();
    final entries = <Map<String, Object?>>[];
    final bedtimeSeen = <int>{};
    for (final alarm in alarms) {
      final occurrences = alarmOccurrences(alarm, settings, now: now);
      if (occurrences.isEmpty) continue;
      final source = await AlarmSounds.nativeSource(alarm.soundId);
      var bedtimeCount = 0;
      for (final when in occurrences) {
        entries.add({
          'occurrenceId': _occurrenceId(alarm.id, when, 'alarm'),
          'alarmId': alarm.id,
          'kind': 'alarm',
          'whenMs': when.millisecondsSinceEpoch,
          // وقت الحائط المحلي: عند تغيير المنطقة الزمنية يعيد
          // النظام الأصلي حساب اللحظة بنفس ساعة الحائط.
          'wall': when.toIso8601String(),
          'title': alarm.label.isEmpty ? l10n.alarmTitle : alarm.label,
          'body': l10n.alarmRinging,
          'soundKind': source['kind'],
          'soundValue': source['value'],
          'gradualVolume': alarm.gradualVolume,
          'volumePct': alarm.volumePct,
          'sunrise': alarm.sunrise,
          'vibration': alarm.vibration.name,
          'snoozeMinutes': alarm.snoozeMinutes,
          'snoozeMax': alarm.snoozeMax,
          'snoozeCount': 0,
          'challenge': alarm.challenge.name,
          'wakeConfirmation': alarm.wakeConfirmation,
          'stopLabel': l10n.alarmStop,
          'snoozeLabel': l10n.alarmSnooze(alarm.snoozeMinutes.toString()),
          'confirmTitle': l10n.alarmConfirmTitle,
          'confirmBody': l10n.alarmConfirmBody,
          'confirmLabel': l10n.alarmConfirmAwake,
        });
        // سقف تذكيرات النوم لكل منبّه لا عالميًا: كان أول منبّه
        // يستهلك الأربعة عشر كلها فلا يصل الباقي أي تذكير.
        if (settings.bedtimeEnabled && bedtimeCount < 14) {
          final bedtime = when.subtract(
            Duration(minutes: (settings.bedtimeHours * 60).round()),
          );
          if (bedtime.isAfter(now) &&
              bedtimeSeen.add(bedtime.millisecondsSinceEpoch)) {
            bedtimeCount++;
            entries.add({
              'occurrenceId': _occurrenceId(alarm.id, bedtime, 'bedtime'),
              'alarmId': alarm.id,
              'kind': 'bedtime',
              'whenMs': bedtime.millisecondsSinceEpoch,
              'wall': bedtime.toIso8601String(),
              'title': l10n.alarmBedtimeTitle,
              'body': l10n.alarmBedtimeBody(_timeLabel(when)),
              'soundKind': 'none',
              'soundValue': '',
              'gradualVolume': false,
              'volumePct': 100,
              'sunrise': false,
              'vibration': 'off',
              'snoozeMinutes': 0,
              'snoozeMax': 0,
              'snoozeCount': 0,
              'challenge': 'none',
              'wakeConfirmation': false,
              'stopLabel': l10n.commonClose,
              'snoozeLabel': '',
              'confirmTitle': '',
              'confirmBody': '',
              'confirmLabel': '',
            });
          }
        }
      }
    }
    entries.sort((a, b) => (a['whenMs'] as int).compareTo(b['whenMs'] as int));
    try {
      await _channel.invokeMethod<void>('sync', {
        'entries': entries,
        // الغفوة/التأكيد الجاريان يبقيان لمنبّه ما زال موجودًا،
        // ويُلغيان صراحة عند حذف المنبّه أو إطفائه.
        'alarmIds': [for (final a in alarms) a.id],
        'cancelTransientIds': cancelTransientIds.toList(),
      });
    } catch (e) {
      ErrorLog.instance.record(
        'alarm: native sync failed',
        StackTrace.current,
        kind: 'alarm',
        where: 'alarm:native-sync',
        errorType: '${e.runtimeType}',
      );
    }
  }

  static String _timeLabel(DateTime when) =>
      '${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}';

  static Future<List<AlarmHistoryEvent>> _consumeNativeEvents(
    SharedPreferences prefs,
  ) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('consumeEvents');
      if (raw == null || raw.isEmpty) return const [];
      final fresh = <AlarmHistoryEvent>[];
      for (final item in raw) {
        if (item is Map) {
          final event = AlarmHistoryEvent.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (event != null) fresh.add(event);
        }
      }
      final history = [..._decodeHistory(prefs.getString(historyKey)), ...fresh]
        ..sort((a, b) => b.atMs.compareTo(a.atMs));
      await prefs.setString(
        historyKey,
        jsonEncode(history.take(365).map((e) => e.toJson()).toList()),
      );
      return fresh;
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'alarm:consume-events');
      return const [];
    }
  }

  static Future<Map<String, dynamic>?> ringingState() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'ringingState',
      );
      return raw;
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'alarm:ringing-state');
      return null;
    }
  }

  static Future<void> stopRinging() => _invoke('stop');
  static Future<void> snoozeRinging() => _invoke('snooze');
  static Future<void> confirmAwake() => _invoke('confirmAwake');
  static Future<void> stopPreview() => _invoke('stopPreview');

  /// معاينة منفصلة عن الرنين: أثناء رنين فعلي يرفضها النظام
  /// الأصلي ويرجع false فتُظهر الواجهة ذلك، بدل أيقونة
  /// «إيقاف» لمعاينة لم تبدأ أو إيقافٍ يقتل المنبّه نفسه.
  static Future<bool> preview(String soundId) async {
    final source = await AlarmSounds.nativeSource(soundId);
    try {
      return await _channel.invokeMethod<bool>('preview', source) ?? false;
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'alarm:preview');
      return false;
    }
  }

  static Future<void> _invoke(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'alarm:$method');
    }
  }
}
