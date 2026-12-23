import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import 'alarm_editor.dart';
import 'alarm_models.dart';
import 'alarm_service.dart';

({String alarmId, int whenMs, String kind})? parseAlarmPayload(String payload) {
  final parts = payload.split(':');
  if (parts.length != 4 || parts[0] != 'alarm') return null;
  final when = int.tryParse(parts[2]) ?? 0;
  if (!RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(parts[1]) || when <= 0) {
    return null;
  }
  if (!{'alarm', 'snooze', 'confirm'}.contains(parts[3])) return null;
  return (alarmId: parts[1], whenMs: when, kind: parts[3]);
}

class AlarmRingingScreen extends StatefulWidget {
  const AlarmRingingScreen({super.key, required this.payload, this.onClose});
  final String payload;
  final VoidCallback? onClose;
  @override
  State<AlarmRingingScreen> createState() => _AlarmRingingScreenState();
}

class _AlarmRingingScreenState extends State<AlarmRingingScreen>
    with SingleTickerProviderStateMixin {
  final _answer = TextEditingController();
  Map<String, dynamic>? _state;
  FoxAlarm? _alarm;
  String? _error;
  bool _showMemoryDigits = true;
  late final AnimationController _sunrise;
  Timer? _memoryTimer;

  ({String alarmId, int whenMs, String kind}) get _parsed =>
      parseAlarmPayload(widget.payload) ??
      (
        alarmId: '',
        whenMs: DateTime.now().millisecondsSinceEpoch,
        kind: 'alarm',
      );

  @override
  void initState() {
    super.initState();
    _sunrise = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 45),
    )..forward();
    _load();
  }

  @override
  void dispose() {
    _answer.dispose();
    _sunrise.dispose();
    _memoryTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final bundle = await AlarmService.load();
    final state = await AlarmService.ringingState();
    if (!mounted) return;
    setState(() {
      _state = state;
      _alarm = bundle.alarms.where((a) => a.id == _parsed.alarmId).firstOrNull;
    });
    if (_effectiveChallenge == AlarmChallenge.memory) {
      _memoryTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _showMemoryDigits = false);
      });
    }
  }

  /// التحدي المجدوَل في النظام الأصلي هو المرجع: حذف المنبّه أو
  /// تعديله أثناء الرنين كان يلغي التحدي ويفتح الإيقاف مباشرة.
  AlarmChallenge get _effectiveChallenge {
    final native = _state?['challenge'];
    if (native is String) {
      return AlarmChallenge.values.where((c) => c.name == native).firstOrNull ??
          AlarmChallenge.none;
    }
    return _alarm?.challenge ?? AlarmChallenge.none;
  }

  int get _seed => _parsed.whenMs ~/ 60000;
  int get _a => 12 + (_seed % 38);
  int get _b => 9 + ((_seed ~/ 7) % 41);
  String get _digits => '${1000 + (_seed % 9000)}';

  /// أرقام عربية مشرقية/فارسية إلى غربية: لوحة الأرقام العربية
  /// كانت تجعل الإجابة الصحيحة مرفوضة دائمًا.
  static String _westernDigits(String value) =>
      value.replaceAllMapped(RegExp(r'[٠-٩۰-۹]'), (m) {
        final code = m[0]!.codeUnitAt(0);
        return '${code >= 0x06F0 ? code - 0x06F0 : code - 0x0660}';
      });

  /// تطبيع كتابة العربية: الهمزات والتشكيل والتطويل لا تُفشل
  /// من كتب الجملة صحيحة المعنى («انا مستيقظ الان»).
  static String _normalizeTyping(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[ً-ٰٟـ]'), '')
      .replaceAll(RegExp(r'[إأآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  bool _challengeSolved(AppLocalizations l10n) {
    final challenge = _effectiveChallenge;
    if (_parsed.kind == 'confirm' || challenge == AlarmChallenge.none) {
      return true;
    }
    final answer = _westernDigits(_answer.text.trim());
    return switch (challenge) {
      AlarmChallenge.math => int.tryParse(answer) == _a + _b,
      AlarmChallenge.typing =>
        _normalizeTyping(answer) == _normalizeTyping(l10n.alarmTypingPhrase),
      AlarmChallenge.memory => answer.replaceAll(' ', '') == _digits,
      AlarmChallenge.none => true,
    };
  }

  Future<void> _stop() async {
    final l10n = AppLocalizations.of(context);
    if (!_challengeSolved(l10n)) {
      setState(() => _error = l10n.alarmWrongAnswer);
      return;
    }
    if (_parsed.kind == 'confirm') {
      await AlarmService.confirmAwake();
    } else {
      await AlarmService.stopRinging();
    }
    if (!mounted) return;
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.maybePop(context);
    }
  }

  Future<void> _snooze() async {
    await AlarmService.snoozeRinging();
    if (!mounted) return;
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final confirm = _parsed.kind == 'confirm';
    final alarm = _alarm;
    final challenge = confirm ? AlarmChallenge.none : _effectiveChallenge;
    final snoozeMinutes =
        (_state?['snoozeMinutes'] as num?)?.toInt() ??
        alarm?.snoozeMinutes ??
        5;
    final snoozeMax =
        (_state?['snoozeMax'] as num?)?.toInt() ?? alarm?.snoozeMax ?? 0;
    final snoozeCount = (_state?['snoozeCount'] as num?)?.toInt() ?? 0;
    final canSnooze = snoozeMinutes > 0 && snoozeCount < snoozeMax;
    final sunrise = alarm?.sunrise ?? (_state?['sunrise'] == true);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Scaffold(
      backgroundColor: const Color(0xFF101A30),
      body: AnimatedBuilder(
        animation: _sunrise,
        builder: (context, child) {
          final t = sunrise && !reduceMotion ? _sunrise.value : 1.0;
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(
                    const Color(0xFF101A30),
                    const Color(0xFF2C4470),
                    t,
                  )!,
                  Color.lerp(
                    const Color(0xFF1D2C4D),
                    const Color(0xFF6B4A2F),
                    t * 0.65,
                  )!,
                ],
              ),
            ),
            child: child,
          );
        },
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 34, 22, 28),
            children: [
              const Center(
                child: Icon(
                  Icons.alarm_rounded,
                  size: 64,
                  color: Color(0xFFF2A65A),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                confirm
                    ? l10n.alarmConfirmTitle
                    : (alarm?.label.isNotEmpty == true
                          ? alarm!.label
                          : l10n.alarmRinging),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                alarmTimeLabel(
                  context,
                  DateTime.now().hour,
                  DateTime.now().minute,
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 72,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                ),
              ),
              if (confirm)
                Text(
                  l10n.alarmConfirmBody,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFDCE6F5)),
                ),
              const SizedBox(height: 26),
              Container(
                width: 190,
                height: 190,
                margin: const EdgeInsets.symmetric(horizontal: 60),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color(0xFFFFE9B8),
                      Color(0xFFF2A65A),
                      Color(0x00F2A65A),
                    ],
                    stops: [0, 0.55, 0.78],
                  ),
                ),
              ),
              if (challenge != AlarmChallenge.none) ...[
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        switch (challenge) {
                          AlarmChallenge.math => l10n.alarmMathPrompt(
                            '$_a',
                            '$_b',
                          ),
                          AlarmChallenge.typing => l10n.alarmTypingPrompt(
                            l10n.alarmTypingPhrase,
                          ),
                          AlarmChallenge.memory => l10n.alarmMemoryPrompt(
                            _showMemoryDigits ? _digits : '••••',
                          ),
                          AlarmChallenge.none => '',
                        },
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _answer,
                        keyboardType: challenge == AlarmChallenge.typing
                            ? TextInputType.text
                            : TextInputType.number,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.alarmAnswerHint,
                          hintStyle: const TextStyle(color: Color(0xFFB9C7DE)),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          style: const TextStyle(color: Color(0xFFFFB4A2)),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              if (canSnooze)
                OutlinedButton(
                  onPressed: _snooze,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(58),
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  child: Text(
                    '${l10n.alarmSnooze(snoozeMinutes.toString())} · ${l10n.alarmSnoozeLeft((snoozeMax - snoozeCount).toString())}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('alarm-stop'),
                onPressed: _stop,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(62),
                  backgroundColor: const Color(0xFFF2A65A),
                  foregroundColor: const Color(0xFF3A2408),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                child: Text(
                  confirm
                      ? l10n.alarmConfirmAwake
                      : challenge == AlarmChallenge.none
                      ? l10n.alarmStop
                      : l10n.alarmStopAfterChallenge,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.alarmPermissionNote,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFB9C7DE), height: 1.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
