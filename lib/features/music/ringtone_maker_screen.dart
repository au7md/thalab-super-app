import 'dart:async';
import 'dart:io';

// material_ui migration is blocked: google_fonts and flutter_localizations
// still return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/haptics.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'audio_channel_hub.dart';
import 'audio_trim_logic.dart';
import 'music_controller.dart';
import 'music_models.dart';
import 'ringtone_maker.dart';
import '../../core/design/thalab_design.dart';

/// شاشة «صانع النغمات» (Mu3): اختيار مقطع، تحديد جزء (1–40
/// ثانية) بسماع معاينة، قصّ حقيقي بقناة القاصّ القائمة، ثم
/// حفظ/تعيين عبر قناة Kotlin (MediaStore + RingtoneManager).
/// غياب إذن تعديل إعدادات النظام لا يُخفى: حوار شرح، وحفظ في
/// مجلد النوع كبديل صريح، ومشاركة ملف كخيار إضافي.
class RingtoneMakerScreen extends StatefulWidget {
  /// مدخل القاصّ/المشغّل: مقطع محدد سلفًا ونطاقه إن وُجد.
  final String? initialTrackPath;
  final String? initialTrackTitle;
  final double? initialStartSeconds;
  final double? initialEndSeconds;

  const RingtoneMakerScreen({
    super.key,
    this.initialTrackPath,
    this.initialTrackTitle,
    this.initialStartSeconds,
    this.initialEndSeconds,
  });

  @override
  State<RingtoneMakerScreen> createState() => _RingtoneMakerScreenState();
}

class _RingtoneMakerScreenState extends State<RingtoneMakerScreen> {
  final MusicController _music = MusicController.instance;
  final AudioPlayer _preview = AudioPlayer();
  final TextEditingController _search = TextEditingController();
  final TextEditingController _name = TextEditingController();
  StreamSubscription<Duration>? _posSub;

  bool _loading = true;
  bool _busy = false;
  bool _previewing = false;
  String _query = '';
  ThalabAudioTrack? _track;
  double? _total;
  double _start = 0;
  double _end = 0;
  RingtoneKind _kind = RingtoneKind.ringtone;
  List<RingtoneRecord> _history = const <RingtoneRecord>[];
  String? _lastMadePath;
  String? _lastMadeName;

  @override
  void initState() {
    super.initState();
    _posSub = _preview.positionStream.listen((pos) {
      if (_previewing && pos.inMilliseconds / 1000.0 >= _end) {
        _stopPreview();
      }
    });
    MusicController.instance.pause();
    _load();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _preview.dispose();
    _search.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final history = decodeRingtoneHistory(
      prefs.getString(ringtoneHistoryPrefsKey),
    );
    await _music.init();
    ThalabAudioTrack? initial;
    final path = widget.initialTrackPath;
    if (path != null) {
      for (final t in _music.tracks) {
        if (t.path == path) {
          initial = t;
          break;
        }
      }
      // ملف القاصّ العامل قد لا يكون في المكتبة بعد (قصّة مؤقتة):
      // يُبنى مقطع صريح منه بدل تجاهل طلب المستخدم.
      initial ??= ThalabAudioTrack(
        id: path,
        title: widget.initialTrackTitle ?? AudioStudioUtils.bookmarkKey(path),
        subtitle: '',
        folder: '',
        path: path,
        durationSeconds: 0,
        dateAdded: 0,
        sourceType: 'device',
      );
    }
    if (!mounted) return;
    setState(() {
      _history = history;
      _loading = false;
    });
    if (initial != null) {
      await _selectTrack(
        initial,
        start: widget.initialStartSeconds,
        end: widget.initialEndSeconds,
      );
    }
  }

  Future<void> _selectTrack(
    ThalabAudioTrack track, {
    double? start,
    double? end,
  }) async {
    await _stopPreview();
    double? total =
        track.durationSeconds > 0 ? track.durationSeconds.toDouble() : null;
    if (total == null) {
      // تسجيلات بلا مدة MediaStore: المدة من المشغّل نفسه، وإن
      // تعذّرت تبقى مجهولة وتقول الواجهة ذلك بدل خط زمني مخترع.
      try {
        final dur = await _preview.setFilePath(track.path);
        total = trimTotalFromMs((dur ?? _preview.duration)?.inMilliseconds);
      } catch (_) {
        total = null;
      }
    }
    if (!mounted) return;
    setState(() {
      _track = track;
      _total = total;
      if (_name.text.trim().isEmpty) {
        _name.text = _music.titleOf(track);
      }
      if (total != null) {
        final wantedEnd = end ?? (total < 30 ? total : 30.0);
        _end = clampRingtoneEnd(wantedEnd, total: total, start: start ?? 0);
        _start = clampRingtoneStart(start ?? 0, total: total, end: _end);
        // تحديد وارد من القاصّ أطول من الحد: يُقصّ لآخره بصدق عبر
        // clampRingtoneStart نفسه (البداية تتقدم) ويظهر الطول.
      } else {
        _start = 0;
        _end = 0;
      }
    });
  }

  Future<void> _stopPreview() async {
    if (_previewing) {
      await _preview.pause();
      if (mounted) setState(() => _previewing = false);
    }
  }

  Future<void> _togglePreview() async {
    final track = _track;
    if (track == null || _total == null) return;
    if (_previewing) {
      await _stopPreview();
      return;
    }
    try {
      await _preview.setFilePath(track.path);
      await _preview.seek(Duration(milliseconds: (_start * 1000).round()));
      setState(() => _previewing = true);
      await _preview.play();
    } catch (_) {
      if (mounted) setState(() => _previewing = false);
    }
  }

  String _problemText(AppLocalizations l10n, RingtoneProblem problem) =>
      switch (problem) {
        RingtoneProblem.selectionTooShort => l10n.ringtoneTooShort,
        RingtoneProblem.selectionTooLong => l10n.ringtoneTooLong,
        RingtoneProblem.invalidTotal => l10n.ringtoneUnknownDuration,
        _ => l10n.ringtoneInvalidRange,
      };

  /// ينتج ملف النغمة الفعلي: الأصل كما هو إن التحديد كله، وإلا
  /// قصّ keep بقناة النظام القائمة مع التحقق من ملف ناتج حقيقي.
  Future<String?> _produceFile(ThalabAudioTrack track, double total) async {
    if (isWholeFileSelection(total: total, start: _start, end: _end)) {
      return File(track.path).existsSync() ? track.path : null;
    }
    final dir = await getTemporaryDirectory();
    final dst =
        '${dir.path}/thalab_ringtone_${DateTime.now().millisecondsSinceEpoch}.m4a';
    try {
      final ok = await AudioChannelHub.channel.invokeMethod<bool>(
            'processAudioEdit',
            <String, dynamic>{
              'srcPath': track.path,
              'dstPath': dst,
              'mode': 'keep',
              'startMs': (_start * 1000).round(),
              'endMs': (_end * 1000).round(),
            },
          ) ??
          false;
      final out = File(dst);
      if (!ok || !out.existsSync() || out.lengthSync() == 0) {
        if (out.existsSync()) out.deleteSync();
        return null;
      }
      return dst;
    } on PlatformException {
      return null;
    }
  }

  Future<void> _make() async {
    final l10n = AppLocalizations.of(context);
    final track = _track;
    final total = _total;
    if (_busy || track == null) return;
    if (total == null) {
      thalabToast(context, l10n.ringtoneUnknownDuration);
      return;
    }
    final problem = validateRingtoneSelection(
      total: total,
      start: _start,
      end: _end,
    );
    if (problem != RingtoneProblem.none) {
      thalabToast(context, _problemText(l10n, problem));
      return;
    }
    await _stopPreview();

    // إذن تعديل إعدادات النظام: يُشرح قبل فتح شاشة النظام،
    // والحفظ في المجلد بديل صريح يختاره المستخدم بنفسه.
    var setDefault = true;
    final canWrite =
        await AudioChannelHub.instance.invoke<bool>('canWriteSettings') ??
            false;
    if (!mounted) return;
    if (!canWrite) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.ringtonePermissionTitle),
          content: Text(l10n.ringtonePermissionBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'save'),
              child: Text(l10n.ringtoneSaveOnlyInstead),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: MusicSunny.orange,
                foregroundColor: MusicSunny.ink,
              ),
              onPressed: () => Navigator.pop(ctx, 'settings'),
              child: Text(l10n.ringtoneOpenSettings),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return;
      if (choice == 'settings') {
        await AudioChannelHub.instance.invoke<bool>('openWriteSettings');
        return;
      }
      setDefault = false;
    }

    setState(() => _busy = true);
    try {
      final produced = await _produceFile(track, total);
      if (produced == null) throw StateError('produce failed');
      final edited = !isWholeFileSelection(
        total: total,
        start: _start,
        end: _end,
      );
      final baseName = AudioStudioUtils.safeFileName(
        _name.text.trim().isEmpty ? _music.titleOf(track) : _name.text.trim(),
      );
      final title =
          '$baseName.${exportExtension(sourcePath: produced, edited: edited)}';
      final raw =
          await AudioChannelHub.channel.invokeMethod<Map<dynamic, dynamic>>(
        'saveRingtone',
        <String, dynamic>{
          'srcPath': produced,
          'title': title,
          'kind': _kind.code,
          'setDefault': setDefault,
        },
      );
      final outcome = RingtoneOutcome.fromCode(raw?['status']);
      final savedPath = raw?['path']?.toString() ?? '';
      if (outcome == null) throw StateError('save failed');
      final record = RingtoneRecord(
        name: baseName,
        sourceTitle: _music.titleOf(track),
        kind: _kind,
        startSeconds: _start,
        endSeconds: _end,
        outcome: outcome,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      final history = addRingtoneRecord(_history, record);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        ringtoneHistoryPrefsKey,
        encodeRingtoneHistory(history),
      );
      if (!mounted) return;
      setState(() {
        _history = history;
        _lastMadePath = savedPath.isNotEmpty ? savedPath : produced;
        _lastMadeName = title;
      });
      Haptics.mediumImpact();
      thalabToast(
        context,
        outcome == RingtoneOutcome.setAsDefault
            ? l10n.ringtoneSetDone(baseName)
            : l10n.ringtoneSavedOnly(baseName),
      );
    } catch (_) {
      if (mounted) thalabToast(context, l10n.ringtoneFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _kindLabel(AppLocalizations l10n, RingtoneKind kind) => switch (kind) {
        RingtoneKind.ringtone => l10n.ringtoneKindRingtone,
        RingtoneKind.alarm => l10n.ringtoneKindAlarm,
        RingtoneKind.notification => l10n.ringtoneKindNotification,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.ringtoneTitle)),
        body: const ThalabLoading(),
      );
    }
    final q = normalizeArabic(_query.trim());
    final tracks = _music.tracks
        .where(
          (t) =>
              q.isEmpty ||
              normalizeArabic(_music.titleOf(t)).contains(q) ||
              normalizeArabic(t.artist).contains(q),
        )
        .toList();
    final total = _total;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ringtoneTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.ring_volume_rounded,
                    color: MusicSunny.orange,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l10n.ringtoneIntro)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.ringtonePickTrack,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: l10n.ringtoneSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 4),
          if (tracks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                l10n.ringtoneNoTracks,
                style: TextStyle(color: MusicSunny.muted(context)),
              ),
            )
          else
            for (final track in tracks.take(60))
              RadioListTile<ThalabAudioTrack>(
                value: track,
                // ignore: deprecated_member_use
                groupValue: _track,
                // ignore: deprecated_member_use
                onChanged: (v) {
                  if (v != null) _selectTrack(v);
                },
                title: Text(
                  _music.titleOf(track),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                secondary: Text(
                  fmtDurationShort(Duration(seconds: track.durationSeconds)),
                ),
                contentPadding: EdgeInsets.zero,
              ),
          if (_track != null) ...<Widget>[
            const SizedBox(height: 16),
            if (total == null)
              Text(
                l10n.ringtoneUnknownDuration,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else ...<Widget>[
              _rangeRow(
                l10n,
                label: l10n.ringtoneStart,
                value: _start,
                total: total,
                onChanged: (v) => setState(
                  () => _start = clampRingtoneStart(v, total: total, end: _end),
                ),
              ),
              _rangeRow(
                l10n,
                label: l10n.ringtoneEnd,
                value: _end,
                total: total,
                onChanged: (v) => setState(
                  () => _end = clampRingtoneEnd(v, total: total, start: _start),
                ),
              ),
              Text(
                l10n.ringtoneSelectionLength(
                  (_end - _start).toStringAsFixed(1),
                ),
                style: TextStyle(color: MusicSunny.muted(context)),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _togglePreview,
                icon: Icon(
                  _previewing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                ),
                label: Text(
                  _previewing ? l10n.ringtonePreviewStop : l10n.ringtonePreview,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final kind in RingtoneKind.values)
                  ChoiceChip(
                    label: Text(_kindLabel(l10n, kind)),
                    selected: _kind == kind,
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              maxLength: ringtoneNameMaxLength,
              decoration: InputDecoration(labelText: l10n.ringtoneNameLabel),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: MusicSunny.orange,
                foregroundColor: MusicSunny.ink,
              ),
              onPressed: _busy || total == null ? null : _make,
              icon: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: MusicSunny.ivory,
                      ),
                    )
                  : const Icon(Icons.ring_volume_rounded),
              label: Text(_busy ? l10n.ringtoneBusy : l10n.ringtoneMake),
            ),
            if (_lastMadePath != null) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => Share.shareXFiles(<XFile>[
                  XFile(_lastMadePath!, name: _lastMadeName),
                ]),
                icon: const Icon(Icons.share_rounded),
                label: Text(l10n.ringtoneShareFile),
              ),
            ],
          ],
          const SizedBox(height: 24),
          Text(
            l10n.ringtoneHistoryTitle,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          if (_history.isEmpty)
            Text(
              l10n.ringtoneHistoryEmpty,
              style: TextStyle(color: MusicSunny.muted(context)),
            )
          else
            for (final record in _history)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  record.outcome == RingtoneOutcome.setAsDefault
                      ? Icons.check_circle_rounded
                      : Icons.folder_rounded,
                  color: MusicSunny.orange,
                ),
                title: Text(
                  record.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  <String>[
                    _kindLabel(l10n, record.kind),
                    if (record.sourceTitle.isNotEmpty)
                      l10n.ringtoneFromSource(record.sourceTitle),
                    record.outcome == RingtoneOutcome.setAsDefault
                        ? l10n.ringtoneHistorySet
                        : l10n.ringtoneHistorySaved,
                  ].join(' • '),
                ),
                trailing: Text('${record.lengthSeconds.toStringAsFixed(0)}s'),
              ),
        ],
      ),
    );
  }

  Widget _rangeRow(
    AppLocalizations l10n, {
    required String label,
    required double value,
    required double total,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: <Widget>[
        SizedBox(width: 64, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(0, total).toDouble(),
            min: 0,
            max: total,
            label: AudioStudioUtils.clock(value, hundredths: false),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(
            AudioStudioUtils.clock(value, hundredths: false),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
