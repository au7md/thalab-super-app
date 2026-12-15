import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/design_tokens.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'audio_channel_hub.dart';
import 'music_controller.dart';
import 'music_models.dart';
import 'practice_transcript.dart';
import 'music_sunny.dart';

/// شاشتا Mu1 «استوديو التدريب» وMu5 «مكتب التفريغ اليدوي».
///
/// تطبيق أساسيات التصميم (مرحلة 4 دفعة 3): بطاقات محتوى معتمة
/// بهدوء زمردي/رملي، والزجاج لشريط النقل العائم فقط، أهداف لمس
/// ≥48، نص تمييز مضبوط التباين، حالات تحميل/فراغ/إذن صريحة،
/// RTL/LTR (الأزمنة والمنزلق LTR دائمًا)، فاتح/داكن، وتسميات
/// قارئ شاشة لكل زر أيقوني. لا بيانات دينية ولا حزم جديدة.

bool _isCurrent(MusicController c, ThalabAudioTrack? track) =>
    track != null && c.current?.id == track.id;

Future<void> _ensurePlaying(MusicController c, ThalabAudioTrack track) async {
  if (_isCurrent(c, track)) {
    if (!c.playing.value) await c.togglePlay();
    return;
  }
  await c.playList(<ThalabAudioTrack>[track], 0, exactOrder: true);
}

/// منتقي مقطع من مكتبة المستخدم: بحث متسامح عربيًا، وحالات
/// تحميل/إذن/فراغ صريحة بدل قائمة صامتة.
class _TrackPicker extends StatefulWidget {
  final String title;
  final ValueChanged<ThalabAudioTrack> onPick;

  const _TrackPicker({required this.title, required this.onPick});

  @override
  State<_TrackPicker> createState() => _TrackPickerState();
}

class _TrackPickerState extends State<_TrackPicker> {
  final MusicController c = MusicController.instance;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        if (c.isLoading && c.tracks.isEmpty) {
          return ThalabLoading(label: l10n.musicLoadingLibrary);
        }
        if (c.permissionDenied && c.tracks.isEmpty) {
          return FoxEmptyState(
            mood: FoxMood.listening,
            title: l10n.musicPermissionTitle,
            subtitle: l10n.musicPermissionSub,
            action: FilledButton.icon(
              onPressed: () => c.loadLibrary(),
              icon: const Icon(Icons.lock_open_rounded),
              label: Text(l10n.musicGrantPermission),
            ),
          );
        }
        final q = normalizeArabic(_query.trim());
        final tracks = q.isEmpty
            ? c.tracks
            : c.tracks
                .where((t) => trackMatchesQuery(t, c.titleOf(t), q))
                .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                fontSize: ThalabType.title,
                fontWeight: ThalabType.heavy,
              ),
            ),
            const SizedBox(height: ThalabSpacing.xl),
            TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: l10n.musicSearchHint,
                prefixIcon: Icon(Icons.search_rounded,
                    color: MusicSunny.readable(context, MusicSunny.orange)),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.musicClearSearch,
                        constraints: const BoxConstraints(
                          minWidth: ThalabTouch.min,
                          minHeight: ThalabTouch.min,
                        ),
                        icon: const Icon(Icons.clear_rounded, size: 20),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
            const SizedBox(height: ThalabSpacing.xl),
            if (tracks.isEmpty)
              FoxEmptyState(
                mood: FoxMood.listening,
                title: l10n.musicEmptySectionTitle,
                subtitle: l10n.musicEmptySectionSub,
                action: OutlinedButton.icon(
                  onPressed: () => c.loadLibrary(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l10n.musicRescanDevice),
                ),
              )
            else
              for (final t in tracks.take(100))
                Padding(
                  padding: const EdgeInsets.only(bottom: ThalabSpacing.md),
                  child: PressableScale(
                    onTap: () => widget.onPick(t),
                    child: Container(
                      constraints:
                          const BoxConstraints(minHeight: ThalabTouch.min),
                      padding: const EdgeInsets.symmetric(
                        horizontal: ThalabSpacing.xxxl,
                        vertical: ThalabSpacing.xl,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: ThalabRadius.lgAll,
                        border: Border.all(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? MusicSunny.borderDark
                              : MusicSunny.borderLight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.music_note_rounded,
                              color: MusicSunny.readable(
                                  context, MusicSunny.orange)),
                          const SizedBox(width: ThalabSpacing.xl),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.titleOf(t),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: ThalabType.bold,
                                    fontSize: ThalabType.bodyLg,
                                  ),
                                ),
                                Text(
                                  '${t.metadataLine}${t.durationSeconds > 0 ? ' • ${fmtClockSeconds(t.durationSeconds)}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: ThalabType.captionLg,
                                    height: ThalabType.captionLineHeight,
                                    color: MusicSunny.muted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: MusicSunny.muted(context)),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// بطاقة محتوى معتمة موحدة للركنين (لا زجاج على المحتوى).
class _ContentCard extends StatelessWidget {
  final Widget child;
  const _ContentCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(ThalabSpacing.xxxl),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: ThalabRadius.cardAll,
        border: Border.all(
          color: dark ? MusicSunny.borderDark : MusicSunny.borderLight,
        ),
      ),
      child: child,
    );
  }
}

/// شريط نقل عائم زجاجي (طبقة وظيفية): تشغيل/إيقاف وموضع ومنزلق
/// LTR. يظهر فقط عند اختيار مقطع.
class _GlassTransport extends StatelessWidget {
  final MusicController c;
  final ThalabAudioTrack track;

  const _GlassTransport({required this.c, required this.track});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? MusicSunny.ivory : MusicSunny.ink;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ThalabSpacing.xxxl,
          ThalabSpacing.md,
          ThalabSpacing.xxxl,
          ThalabSpacing.xl,
        ),
        child: ThalabGlassBar(
          child: ValueListenableBuilder<Duration>(
            valueListenable: c.position,
            builder: (context, pos, _) => ValueListenableBuilder<Duration>(
              valueListenable: c.duration,
              builder: (context, dur, _) {
                final totalSec =
                    dur.inSeconds > 0 ? dur.inSeconds : track.durationSeconds;
                final curSec = _isCurrent(c, track)
                    ? pos.inSeconds.clamp(0, totalSec <= 0 ? 0 : totalSec)
                    : 0;
                return Row(
                  children: [
                    ValueListenableBuilder<bool>(
                      valueListenable: c.playing,
                      builder: (context, playing, _) => IconButton(
                        tooltip: l10n.musicPlayPauseTooltip,
                        constraints: const BoxConstraints(
                          minWidth: ThalabTouch.min,
                          minHeight: ThalabTouch.min,
                        ),
                        iconSize: 32,
                        color: MusicSunny.readable(context, MusicSunny.orange),
                        icon: Icon(
                          playing && _isCurrent(c, track)
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_circle_filled_rounded,
                        ),
                        onPressed: () async {
                          if (_isCurrent(c, track)) {
                            await c.togglePlay();
                          } else {
                            await _ensurePlaying(c, track);
                          }
                        },
                      ),
                    ),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              label: l10n.practicePosition(
                                fmtClockSeconds(curSec),
                                fmtClockSeconds(totalSec),
                              ),
                              child: Text(
                                '${fmtClockSeconds(curSec)} / ${fmtClockSeconds(totalSec)}',
                                style: TextStyle(
                                  fontSize: ThalabType.captionLg,
                                  fontWeight: ThalabType.bold,
                                  color: fg,
                                ),
                              ),
                            ),
                            Slider(
                              value: totalSec <= 0 ? 0 : curSec.toDouble(),
                              min: 0,
                              max: totalSec <= 0 ? 1 : totalSec.toDouble(),
                              onChanged: totalSec <= 0
                                  ? null
                                  : (v) async {
                                      if (!_isCurrent(c, track)) {
                                        await _ensurePlaying(c, track);
                                      }
                                      await c
                                          .seek(Duration(seconds: v.round()));
                                    },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// رقائق سرعة موحدة: هدف لمس 48 ونص محدد بلون مقدمة التمييز.
class _SpeedChips extends StatelessWidget {
  final double speed;
  final ValueChanged<double> onChanged;

  const _SpeedChips({required this.speed, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preset = ThemeController.instance.accent.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.practiceSpeed,
          style: const TextStyle(
            fontWeight: ThalabType.heavy,
            fontSize: ThalabType.bodyLg,
          ),
        ),
        const SizedBox(height: ThalabSpacing.md),
        Wrap(
          spacing: ThalabSpacing.md,
          runSpacing: ThalabSpacing.md,
          children: [
            for (final s in practiceSpeeds)
              ChoiceChip(
                label: Text(
                  '${s}x',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontWeight: ThalabType.bold,
                    color: speed == s ? preset.onAccent : null,
                  ),
                ),
                selected: speed == s,
                selectedColor: preset.primary,
                showCheckmark: false,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => onChanged(s),
              ),
          ],
        ),
      ],
    );
  }
}

// =====================================================================
// Mu1 استوديو التدريب
// =====================================================================
class PracticeStudioScreen extends StatefulWidget {
  final ThalabAudioTrack? initialTrack;

  const PracticeStudioScreen({super.key, this.initialTrack});

  @override
  State<PracticeStudioScreen> createState() => _PracticeStudioScreenState();
}

class _PracticeStudioScreenState extends State<PracticeStudioScreen> {
  final MusicController c = MusicController.instance;
  ThalabAudioTrack? _track;
  int? _aSec;
  int? _bSec;
  double _speed = 0.75;
  int _bpm = 80;
  bool _metronomeOn = false;
  int _beat = 0;
  Timer? _metronomeTimer;
  List<int> _chapters = const <int>[];

  AppLocalizations get l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _track = widget.initialTrack;
    c.init();
    if (_track != null) _loadChapters(_track!);
  }

  @override
  void dispose() {
    _metronomeTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadChapters(ThalabAudioTrack track) async {
    final chapters = await AudioStudioUtils.loadBookmarks(track.path);
    if (mounted && _track?.id == track.id) {
      setState(() => _chapters = chapters);
    }
  }

  void _pick(ThalabAudioTrack track) {
    setState(() {
      _track = track;
      _aSec = null;
      _bSec = null;
      _chapters = const <int>[];
    });
    _loadChapters(track);
    _ensurePlaying(c, track);
  }

  int get _posSec => _isCurrent(c, _track) ? c.position.value.inSeconds : 0;

  PracticeSegment? get _draft {
    final track = _track;
    if (track == null || _aSec == null || _bSec == null) return null;
    return buildPracticeSegment(
      track: track,
      displayTitle: c.titleOf(track),
      name: 'draft',
      startSeconds: _aSec!,
      endSeconds: _bSec!,
      speed: _speed,
      bpm: _metronomeOn ? _bpm : 0,
      nowMs: 1,
    );
  }

  void _toggleMetronome(bool on) {
    _metronomeTimer?.cancel();
    setState(() {
      _metronomeOn = on;
      _beat = 0;
    });
    if (!on) return;
    void tick() {
      if (!mounted) return;
      // نبضة مولّدة محليًا: صوت نظام + اهتزاز + وميض مرئي.
      // النبضة الأولى أبرز (ميزان 4/4).
      SystemSound.play(SystemSoundType.click);
      if (metronomeIsAccent(_beat)) {
        Haptics.mediumImpact();
      } else {
        Haptics.selectionClick();
      }
      setState(() => _beat++);
    }

    tick();
    _metronomeTimer = Timer.periodic(
      Duration(milliseconds: metronomeIntervalMs(_bpm)),
      (_) => tick(),
    );
  }

  void _restartMetronomeIfOn() {
    if (_metronomeOn) _toggleMetronome(true);
  }

  Future<void> _saveSegment() async {
    final track = _track;
    final draft = _draft;
    if (track == null || draft == null) {
      thalabToast(context, l10n.practiceInvalidRange);
      return;
    }
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.practiceSaveSegment),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: practiceNameMaxChars,
          decoration: InputDecoration(
            labelText: l10n.practiceSegmentName,
            hintText: l10n.practiceSegmentNameHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    final segment = buildPracticeSegment(
      track: track,
      displayTitle: c.titleOf(track),
      name: name,
      startSeconds: _aSec!,
      endSeconds: _bSec!,
      speed: _speed,
      bpm: _metronomeOn ? _bpm : 0,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
    if (segment == null) {
      thalabToast(context, l10n.practiceInvalidRange);
      return;
    }
    await c.savePracticeSegment(segment);
    if (mounted) thalabToast(context, l10n.practiceSaved);
  }

  @override
  Widget build(BuildContext context) {
    final track = _track;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.practiceTitle)),
      bottomNavigationBar:
          track == null ? null : _GlassTransport(c: c, track: track),
      body: AnimatedBuilder(
        animation: c,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(
            ThalabSpacing.xxxl,
            ThalabSpacing.md,
            ThalabSpacing.xxxl,
            ThalabSpacing.hero,
          ),
          children: [
            Text(
              l10n.practiceHonest,
              style: TextStyle(
                fontSize: ThalabType.body,
                height: ThalabType.bodyLineHeight,
                color: MusicSunny.muted(context),
              ),
            ),
            const SizedBox(height: ThalabSpacing.xxxl),
            if (track == null)
              _TrackPicker(title: l10n.practicePickTrack, onPick: _pick)
            else ...[
              _ContentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.titleOf(track),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: ThalabType.title,
                              fontWeight: ThalabType.heavy,
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, ThalabTouch.min),
                            foregroundColor:
                                MusicSunny.readable(context, MusicSunny.orange),
                          ),
                          onPressed: () => setState(() => _track = null),
                          child: Text(l10n.practiceChangeTrack),
                        ),
                      ],
                    ),
                    const SizedBox(height: ThalabSpacing.xl),
                    Wrap(
                      spacing: ThalabSpacing.md,
                      runSpacing: ThalabSpacing.md,
                      children: [
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, ThalabTouch.min),
                          ),
                          onPressed: () => setState(() => _aSec = _posSec),
                          icon: const Icon(Icons.flag_rounded),
                          label: Text(
                            _aSec == null
                                ? l10n.practiceSetA
                                : 'A ${fmtClockSeconds(_aSec!)}',
                          ),
                        ),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, ThalabTouch.min),
                          ),
                          onPressed: () => setState(() => _bSec = _posSec),
                          icon: const Icon(Icons.flag_outlined),
                          label: Text(
                            _bSec == null
                                ? l10n.practiceSetB
                                : 'B ${fmtClockSeconds(_bSec!)}',
                          ),
                        ),
                        ValueListenableBuilder<PracticeSegment?>(
                          valueListenable: c.activePracticeLoop,
                          builder: (context, loop, _) {
                            final on = loop != null &&
                                _draft != null &&
                                loop.trackKey == _draft!.trackKey &&
                                loop.startSeconds == _aSec &&
                                loop.endSeconds == _bSec;
                            return FilterChip(
                              avatar:
                                  const Icon(Icons.repeat_rounded, size: 18),
                              label: Text(l10n.practiceLoop),
                              selected: on,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              onSelected: (v) async {
                                final draft = _draft;
                                if (draft == null) {
                                  thalabToast(
                                      context, l10n.practiceInvalidRange);
                                  return;
                                }
                                if (v) {
                                  await c.setSpeed(_speed);
                                  await _ensurePlaying(c, track);
                                  await c.seek(Duration(seconds: _aSec!));
                                  c.setPracticeLoop(draft);
                                } else {
                                  c.setPracticeLoop(null);
                                }
                              },
                            );
                          },
                        ),
                      ],
                    ),
                    if (_chapters.isNotEmpty) ...[
                      const SizedBox(height: ThalabSpacing.xxxl),
                      Text(
                        l10n.practiceChaptersTitle,
                        style: const TextStyle(
                          fontWeight: ThalabType.heavy,
                          fontSize: ThalabType.bodyLg,
                        ),
                      ),
                      Text(
                        l10n.practiceChapterHint,
                        style: TextStyle(
                          fontSize: ThalabType.captionLg,
                          color: MusicSunny.muted(context),
                        ),
                      ),
                      const SizedBox(height: ThalabSpacing.md),
                      Wrap(
                        spacing: ThalabSpacing.md,
                        runSpacing: ThalabSpacing.md,
                        children: [
                          for (var i = 0; i < _chapters.length; i++)
                            ActionChip(
                              avatar: const Icon(Icons.flag_rounded, size: 16),
                              label: Text(
                                fmtClockSeconds(_chapters[i]),
                                textDirection: TextDirection.ltr,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              onPressed: () {
                                setState(() {
                                  _aSec = _chapters[i];
                                  _bSec = i + 1 < _chapters.length
                                      ? _chapters[i + 1]
                                      : (track.durationSeconds > 0
                                          ? track.durationSeconds
                                          : _chapters[i] + 30);
                                });
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: ThalabSpacing.xxxl),
                    _SpeedChips(
                      speed: _speed,
                      onChanged: (s) {
                        setState(() => _speed = s);
                        c.setSpeed(s);
                      },
                    ),
                    const SizedBox(height: ThalabSpacing.xxxl),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.practiceMetronome,
                            style: const TextStyle(
                              fontWeight: ThalabType.heavy,
                              fontSize: ThalabType.bodyLg,
                            ),
                          ),
                        ),
                        // وميض النبضة: مرئي حتى مع كتم الصوت،
                        // ويحترم تقليل الحركة بقصر المدة.
                        AnimatedContainer(
                          duration: ThalabMotion.effective(
                              context, ThalabMotion.press),
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _metronomeOn && _beat > 0
                                ? MusicSunny.readable(
                                    context, MusicSunny.orange)
                                : MusicSunny.muted(context)
                                    .withValues(alpha: 0.35),
                          ),
                        ),
                        const SizedBox(width: ThalabSpacing.md),
                        Switch(
                          value: _metronomeOn,
                          onChanged: _toggleMetronome,
                        ),
                      ],
                    ),
                    Semantics(
                      label: l10n.practiceBpm(_bpm),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: l10n.practiceBpm(_bpm - 5),
                            constraints: const BoxConstraints(
                              minWidth: ThalabTouch.min,
                              minHeight: ThalabTouch.min,
                            ),
                            icon: const Icon(Icons.remove_rounded),
                            onPressed: () {
                              setState(() => _bpm = clampBpm(_bpm - 5));
                              _restartMetronomeIfOn();
                            },
                          ),
                          Expanded(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Slider(
                                value: _bpm.toDouble(),
                                min: metronomeMinBpm.toDouble(),
                                max: metronomeMaxBpm.toDouble(),
                                divisions: metronomeMaxBpm - metronomeMinBpm,
                                label: l10n.practiceBpm(_bpm),
                                onChanged: (v) =>
                                    setState(() => _bpm = v.round()),
                                onChangeEnd: (_) => _restartMetronomeIfOn(),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.practiceBpm(_bpm + 5),
                            constraints: const BoxConstraints(
                              minWidth: ThalabTouch.min,
                              minHeight: ThalabTouch.min,
                            ),
                            icon: const Icon(Icons.add_rounded),
                            onPressed: () {
                              setState(() => _bpm = clampBpm(_bpm + 5));
                              _restartMetronomeIfOn();
                            },
                          ),
                          SizedBox(
                            width: 64,
                            child: Text(
                              l10n.practiceBpm(_bpm),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: ThalabType.bold,
                                fontSize: ThalabType.captionLg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: ThalabSpacing.xl),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize:
                            const Size(double.infinity, ThalabTouch.min),
                      ),
                      onPressed: _saveSegment,
                      icon: const Icon(Icons.bookmark_add_rounded),
                      label: Text(l10n.practiceSaveSegment),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: ThalabSpacing.xxxl),
            Text(
              l10n.practiceSegmentsTitle,
              style: const TextStyle(
                fontSize: ThalabType.title,
                fontWeight: ThalabType.heavy,
              ),
            ),
            const SizedBox(height: ThalabSpacing.xl),
            if (c.practiceSegments.isEmpty)
              _ContentCard(
                child: Text(
                  l10n.practiceSegmentsEmpty,
                  style: TextStyle(
                    height: ThalabType.bodyLineHeight,
                    color: MusicSunny.muted(context),
                  ),
                ),
              )
            else
              for (final seg in c.practiceSegments)
                Padding(
                  padding: const EdgeInsets.only(bottom: ThalabSpacing.md),
                  child: _ContentCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                seg.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: ThalabType.bold,
                                  fontSize: ThalabType.bodyLg,
                                ),
                              ),
                              Text(
                                '${seg.trackTitle} • ${l10n.practiceRange(fmtClockSeconds(seg.startSeconds), fmtClockSeconds(seg.endSeconds))} • ${seg.speed}x${seg.bpm > 0 ? ' • ${l10n.practiceBpm(seg.bpm)}' : ''}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: ThalabType.captionLg,
                                  height: ThalabType.captionLineHeight,
                                  color: MusicSunny.muted(context),
                                ),
                              ),
                              if (resolvePracticeTrack(
                                      seg, c.tracks, c.titleOf) ==
                                  null)
                                Text(
                                  l10n.practiceTrackMissing,
                                  style: TextStyle(
                                    fontSize: ThalabType.captionLg,
                                    fontWeight: ThalabType.bold,
                                    color: MusicSunny.readable(
                                        context, MusicSunny.orange),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.practicePlaySegment(seg.name),
                          constraints: const BoxConstraints(
                            minWidth: ThalabTouch.min,
                            minHeight: ThalabTouch.min,
                          ),
                          icon: const Icon(Icons.play_circle_fill_rounded),
                          color:
                              MusicSunny.readable(context, MusicSunny.orange),
                          onPressed: () async {
                            final ok = await c.playPracticeSegment(seg);
                            if (!ok && context.mounted) {
                              thalabToast(context, l10n.practiceTrackMissing);
                              return;
                            }
                            final resolved =
                                resolvePracticeTrack(seg, c.tracks, c.titleOf);
                            if (resolved != null && mounted) {
                              setState(() {
                                _track = resolved;
                                _aSec = seg.startSeconds;
                                _bSec = seg.endSeconds;
                                _speed = seg.speed;
                                if (seg.bpm > 0) _bpm = seg.bpm;
                              });
                              _loadChapters(resolved);
                            }
                          },
                        ),
                        IconButton(
                          tooltip: l10n.practiceDeleteSegment(seg.name),
                          constraints: const BoxConstraints(
                            minWidth: ThalabTouch.min,
                            minHeight: ThalabTouch.min,
                          ),
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => c.deletePracticeSegment(seg.id),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// Mu5 مكتب التفريغ اليدوي
// =====================================================================
class TranscriptDeskScreen extends StatefulWidget {
  final ThalabAudioTrack? initialTrack;

  const TranscriptDeskScreen({super.key, this.initialTrack});

  @override
  State<TranscriptDeskScreen> createState() => _TranscriptDeskScreenState();
}

class _TranscriptDeskScreenState extends State<TranscriptDeskScreen> {
  final MusicController c = MusicController.instance;
  final TextEditingController _lineText = TextEditingController();
  ThalabAudioTrack? _track;
  double _speed = 0.75;

  AppLocalizations get l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _track = widget.initialTrack;
    c.init();
  }

  @override
  void dispose() {
    _lineText.dispose();
    super.dispose();
  }

  void _pick(ThalabAudioTrack track) {
    setState(() => _track = track);
    _ensurePlaying(c, track);
  }

  Future<void> _addLineHere(TranscriptDoc doc) async {
    final track = _track;
    final text = _lineText.text.trim();
    if (track == null || text.isEmpty) return;
    if (!_isCurrent(c, track)) await _ensurePlaying(c, track);
    final sec = c.position.value.inSeconds;
    final updated = doc.withLine(
      TranscriptLine(startSeconds: sec, text: text),
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
    await c.saveTranscript(updated);
    _lineText.clear();
    if (mounted) thalabToast(context, l10n.transcriptSaved);
  }

  Future<void> _editLine(TranscriptDoc doc, TranscriptLine line) async {
    final controller = TextEditingController(text: line.text);
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:
            Text(l10n.transcriptEditLine(fmtClockSeconds(line.startSeconds))),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          maxLength: transcriptLineMaxChars,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || !mounted) return;
    final updated = text.isEmpty
        ? doc.withoutLine(line.startSeconds,
            nowMs: DateTime.now().millisecondsSinceEpoch)
        : doc.withLine(
            TranscriptLine(startSeconds: line.startSeconds, text: text),
            nowMs: DateTime.now().millisecondsSinceEpoch,
          );
    await c.saveTranscript(updated);
  }

  @override
  Widget build(BuildContext context) {
    final track = _track;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.transcriptTitle)),
      bottomNavigationBar:
          track == null ? null : _GlassTransport(c: c, track: track),
      body: AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final doc = track == null ? null : c.transcriptFor(track);
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              ThalabSpacing.xxxl,
              ThalabSpacing.md,
              ThalabSpacing.xxxl,
              ThalabSpacing.hero,
            ),
            children: [
              Text(
                l10n.transcriptHonest,
                style: TextStyle(
                  fontSize: ThalabType.body,
                  height: ThalabType.bodyLineHeight,
                  color: MusicSunny.muted(context),
                ),
              ),
              const SizedBox(height: ThalabSpacing.xxxl),
              if (track == null || doc == null)
                _TrackPicker(title: l10n.transcriptPickTrack, onPick: _pick)
              else ...[
                _ContentCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.titleOf(track),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: ThalabType.title,
                                fontWeight: ThalabType.heavy,
                              ),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, ThalabTouch.min),
                              foregroundColor: MusicSunny.readable(
                                  context, MusicSunny.orange),
                            ),
                            onPressed: () => setState(() => _track = null),
                            child: Text(l10n.transcriptChangeTrack),
                          ),
                        ],
                      ),
                      const SizedBox(height: ThalabSpacing.xl),
                      _SpeedChips(
                        speed: _speed,
                        onChanged: (s) {
                          setState(() => _speed = s);
                          c.setSpeed(s);
                        },
                      ),
                      const SizedBox(height: ThalabSpacing.xxxl),
                      TextField(
                        controller: _lineText,
                        maxLines: 3,
                        maxLength: transcriptLineMaxChars,
                        decoration: InputDecoration(
                          hintText: l10n.transcriptLineHint,
                        ),
                      ),
                      const SizedBox(height: ThalabSpacing.md),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize:
                              const Size(double.infinity, ThalabTouch.min),
                        ),
                        onPressed: () => _addLineHere(doc),
                        icon: const Icon(Icons.more_time_rounded),
                        label: Text(l10n.transcriptAddLine),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: ThalabSpacing.xxxl),
                if (doc.isEmpty)
                  _ContentCard(
                    child: Text(
                      l10n.transcriptLinesEmpty,
                      style: TextStyle(
                        height: ThalabType.bodyLineHeight,
                        color: MusicSunny.muted(context),
                      ),
                    ),
                  )
                else ...[
                  ValueListenableBuilder<Duration>(
                    valueListenable: c.position,
                    builder: (context, pos, _) {
                      final active = _isCurrent(c, track)
                          ? doc.lineIndexAt(pos.inSeconds)
                          : -1;
                      return Column(
                        children: [
                          for (var i = 0; i < doc.lines.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(
                                  bottom: ThalabSpacing.md),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: i == active
                                      ? MusicSunny.readable(
                                              context, MusicSunny.orange)
                                          .withValues(alpha: 0.12)
                                      : Theme.of(context).cardColor,
                                  borderRadius: ThalabRadius.lgAll,
                                  border: Border.all(
                                    color: i == active
                                        ? MusicSunny.readable(
                                            context, MusicSunny.orange)
                                        : (Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? MusicSunny.borderDark
                                            : MusicSunny.borderLight),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(
                                            ThalabTouch.min, ThalabTouch.min),
                                        foregroundColor: MusicSunny.readable(
                                            context, MusicSunny.orange),
                                      ),
                                      onPressed: () async {
                                        await _ensurePlaying(c, track);
                                        await c.seek(Duration(
                                            seconds:
                                                doc.lines[i].startSeconds));
                                      },
                                      child: Semantics(
                                        label: l10n.transcriptSeekLine(
                                            fmtClockSeconds(
                                                doc.lines[i].startSeconds)),
                                        child: Text(
                                          fmtClockSeconds(
                                              doc.lines[i].startSeconds),
                                          textDirection: TextDirection.ltr,
                                          style: const TextStyle(
                                            fontWeight: ThalabType.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: ThalabSpacing.xl,
                                        ),
                                        child: Text(
                                          doc.lines[i].text,
                                          style: const TextStyle(
                                            fontSize: ThalabType.bodyLg,
                                            height: ThalabType.bodyLineHeight,
                                          ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n.transcriptEditLine(
                                          fmtClockSeconds(
                                              doc.lines[i].startSeconds)),
                                      constraints: const BoxConstraints(
                                        minWidth: ThalabTouch.min,
                                        minHeight: ThalabTouch.min,
                                      ),
                                      icon: const Icon(Icons.edit_rounded),
                                      onPressed: () =>
                                          _editLine(doc, doc.lines[i]),
                                    ),
                                    IconButton(
                                      tooltip: l10n.transcriptDeleteLine(
                                          fmtClockSeconds(
                                              doc.lines[i].startSeconds)),
                                      constraints: const BoxConstraints(
                                        minWidth: ThalabTouch.min,
                                        minHeight: ThalabTouch.min,
                                      ),
                                      icon: const Icon(
                                          Icons.delete_outline_rounded),
                                      onPressed: () => c.saveTranscript(
                                        doc.withoutLine(
                                          doc.lines[i].startSeconds,
                                          nowMs: DateTime.now()
                                              .millisecondsSinceEpoch,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: ThalabSpacing.xl),
                  Wrap(
                    spacing: ThalabSpacing.md,
                    runSpacing: ThalabSpacing.md,
                    children: [
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, ThalabTouch.min)),
                        onPressed: () => Share.share(transcriptToSrt(doc)),
                        icon: const Icon(Icons.subtitles_rounded),
                        label: Text(l10n.transcriptExportSrt),
                      ),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, ThalabTouch.min)),
                        onPressed: () =>
                            Share.share(transcriptToPlainText(doc)),
                        icon: const Icon(Icons.description_rounded),
                        label: Text(l10n.transcriptExportText),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, ThalabTouch.min)),
                        onPressed: () async {
                          await Clipboard.setData(
                              ClipboardData(text: transcriptToPlainText(doc)));
                          if (context.mounted) {
                            thalabToast(context, l10n.transcriptCopied);
                          }
                        },
                        icon: const Icon(Icons.copy_rounded),
                        label: Text(l10n.transcriptCopy),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, ThalabTouch.min)),
                        onPressed: () async {
                          final added = await c.transcriptToFlashcards(
                            doc,
                            frontOf: (line) => l10n.transcriptCardFront(
                              doc.trackTitle,
                              fmtClockSeconds(line.startSeconds),
                            ),
                          );
                          if (context.mounted) {
                            thalabToast(
                                context, l10n.transcriptFlashcardsAdded(added));
                          }
                        },
                        icon: const Icon(Icons.style_rounded),
                        label: Text(l10n.transcriptToFlashcards),
                      ),
                    ],
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}
