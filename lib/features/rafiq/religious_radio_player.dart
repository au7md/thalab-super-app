import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/foundation.dart';
// material_ui migration is blocked; see the note in lib/main.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/audio_playback_coordinator.dart';
import '../../core/design/thalab_design.dart';
import '../music/audio_channel_hub.dart';
import 'religious_radio_data.dart';
import 'religious_radio_library.dart';

class ReligiousRadioPlayer extends StatefulWidget {
  const ReligiousRadioPlayer({
    required this.station,
    required this.stations,
    this.autoplay = false,
    super.key,
  });

  final RadioStation station;
  final List<RadioStation> stations;
  final bool autoplay;

  static ValueListenable<int> get playbackRevision =>
      _ReligiousRadioPlayerState.playbackRevision;
  static RadioStation? get currentStation =>
      _ReligiousRadioPlayerState.currentStation;

  @visibleForTesting
  static void resetForTest() => _ReligiousRadioPlayerState.resetForTest();
  static bool isPlayingStation(RadioStation station) =>
      _ReligiousRadioPlayerState.isPlayingStation(station);
  static Future<void> toggleStation(RadioStation station) =>
      _ReligiousRadioPlayerState.toggleStation(station);
  static Future<void> playStation(RadioStation station) =>
      _ReligiousRadioPlayerState.playStation(station);
  static Future<void> pause() => _ReligiousRadioPlayerState.pausePlayback();
  static Future<void> step(int delta) =>
      _ReligiousRadioPlayerState.stepStation(delta);
  static bool get isLoading => _ReligiousRadioPlayerState.isLoading;
  static bool get isPlaying => _ReligiousRadioPlayerState.isPlaying;
  static String? get error => _ReligiousRadioPlayerState.error;
  static ValueListenable<int> get sleepRemaining =>
      _ReligiousRadioPlayerState.sleepRemaining;
  static void setSleepMinutes(int minutes) =>
      _ReligiousRadioPlayerState.setSleepMinutes(minutes);

  @override
  State<ReligiousRadioPlayer> createState() => _ReligiousRadioPlayerState();
}

class _ReligiousRadioPlayerState extends State<ReligiousRadioPlayer> {
  static final _player = AudioPlayer(handleInterruptions: false);
  static final _hub = AudioChannelHub.instance;
  static final ValueNotifier<int> playbackRevision = ValueNotifier<int>(0);
  static RadioStation? _current;
  static List<RadioStation> _stations = const [];
  static Timer? _sleepTimer;
  static final ValueNotifier<int> _remainingSleep = ValueNotifier<int>(0);
  static String? _error;
  static bool _loading = false;
  static bool _registered = false;
  static String? _recordedStationId;
  static String? _sourceStationId;
  static int _playIntent = 0;
  static Future<void> _sourceQueue = Future<void>.value();

  final _library = ReligiousRadioLibrary.instance;

  static RadioStation? get currentStation => _current;

  @visibleForTesting
  static void resetForTest() {
    _current = null;
    _stations = const [];
    _error = null;
    _loading = false;
  }

  static bool isPlayingStation(RadioStation station) =>
      _current?.id == station.id && _player.playing;

  static Future<void> toggleStation(RadioStation station) => _play(station);

  static bool get isLoading => _loading;
  static bool get isPlaying => _player.playing;
  static String? get error => _error;
  static ValueListenable<int> get sleepRemaining => _remainingSleep;

  static Future<void> playStation(RadioStation station) async {
    if (_current?.id == station.id && _player.playing) return;
    await _play(station);
  }

  static Future<void> pausePlayback() => _pause();

  static Future<void> stepStation(int delta) async {
    if (_stations.isEmpty) _stations = curatedRadioStations;
    if (_current == null) {
      await _play(_stations.first);
      return;
    }
    await _next(delta);
  }

  static void setSleepMinutes(int minutes) {
    _sleepTimer?.cancel();
    if (minutes <= 0) {
      _remainingSleep.value = 0;
      playbackRevision.value++;
      return;
    }
    var left = minutes * 60;
    _remainingSleep.value = left;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      left--;
      _remainingSleep.value = left;
      if (left <= 0) {
        timer.cancel();
        unawaited(_pause());
      }
    });
    playbackRevision.value++;
  }

  static Future<void> _ensureBound() async {
    if (_registered) return;
    _registered = true;
    _hub.init();
    AudioPlaybackCoordinator.instance.register(
      AudioPlaybackOwner.radio,
      () async {
        _playIntent++;
        _loading = false;
        await _player.pause();
        await _hub.hideMediaNotification('radio');
        playbackRevision.value++;
      },
    );
    _hub.mediaActions.listen(_onMediaAction);
    _player.playerStateStream.listen((state) {
      playbackRevision.value++;
      _loading =
          state.processingState == ProcessingState.loading ||
          state.processingState == ProcessingState.buffering;
      if (state.playing &&
          _current != null &&
          _recordedStationId != _current!.id) {
        _recordedStationId = _current!.id;
        unawaited(ReligiousRadioLibrary.instance.recordPlayed(_current!));
      }
      if (state.processingState == ProcessingState.completed) {
        unawaited(_player.pause());
      }
      _pushNotification();
    });
    _player.playbackEventStream.listen(
      (_) {
        _error = null;
        _loading = false;
      },
      onError: (Object error, StackTrace stackTrace) {
        _error = error.toString();
        _loading = false;
      },
    );
  }

  static Future<void> _play(RadioStation station) async {
    await _ensureBound();
    final intent = ++_playIntent;
    if (_current?.id == station.id && _player.playing) {
      await _player.pause();
      playbackRevision.value++;
      _pushNotification();
      return;
    }
    final changedStation = _current?.id != station.id;
    _current = station;
    playbackRevision.value++;
    if (changedStation) _recordedStationId = null;
    final retrying = _error != null;
    _error = null;
    _loading = true;
    AudioChannelHub.instance.announcePlayback('radio');
    final claimed = await AudioPlaybackCoordinator.instance.claim(
      AudioPlaybackOwner.radio,
    );
    if (!claimed ||
        intent != _playIntent ||
        AudioPlaybackCoordinator.instance.activeOwner !=
            AudioPlaybackOwner.radio) {
      if (intent == _playIntent) _loading = false;
      return;
    }
    try {
      if (changedStation || _sourceStationId != station.id || retrying) {
        await _setSource(station, intent);
      }
      if (intent != _playIntent ||
          AudioPlaybackCoordinator.instance.activeOwner !=
              AudioPlaybackOwner.radio) {
        if (intent == _playIntent) _loading = false;
        return;
      }
      AudioChannelHub.instance.claimMedia('radio');
      unawaited(_player.play());
    } catch (error) {
      _error = error.toString();
      _loading = false;
    }
    _pushNotification();
  }

  static Future<void> _setSource(RadioStation station, int intent) async {
    final previous = _sourceQueue;
    final completed = Completer<void>();
    _sourceQueue = completed.future;
    try {
      await previous;
      if (intent != _playIntent ||
          AudioPlaybackCoordinator.instance.activeOwner !=
              AudioPlaybackOwner.radio) {
        return;
      }
      await _player.setUrl(station.streamUrl);
      _sourceStationId = station.id;
    } finally {
      completed.complete();
    }
  }

  static Future<void> _pause() async {
    _playIntent++;
    _loading = false;
    await _player.pause();
    playbackRevision.value++;
    _pushNotification();
  }

  static Future<void> _next(int delta) async {
    if (_stations.isEmpty || _current == null) return;
    final index = _stations.indexWhere((station) => station.id == _current!.id);
    final nextIndex = (index + delta + _stations.length) % _stations.length;
    await _play(_stations[nextIndex]);
  }

  static void _pushNotification() {
    final station = _current;
    if (station == null) return;
    if (_player.playing) {
      _hub.claimMedia('radio');
    } else if (_hub.mediaOwner != 'radio') {
      return;
    }
    unawaited(
      _hub.invoke<bool>('updateMediaNotification', <String, dynamic>{
        'title': station.name,
        'subtitle': station.metaAr,
        'artist': station.name,
        'album': radioGroupLabel(station.group, arabic: true),
        'path': '',
        'uri': '',
        'isPlaying': _player.playing,
        'durationMs': 0,
        'positionMs': 0,
        'speed': 1.0,
      }),
    );
  }

  static void _onMediaAction(Map<String, dynamic> event) {
    if (AudioChannelHub.instance.mediaOwner != 'radio') return;
    switch (event['action']?.toString()) {
      case 'play_pause':
        if (_player.playing) {
          unawaited(_pause());
        } else if (_current != null) {
          unawaited(_play(_current!));
        }
        break;
      case 'play':
        if (!_player.playing && _current != null) unawaited(_play(_current!));
        break;
      case 'pause':
        unawaited(_pause());
        break;
      case 'next':
        unawaited(_next(1));
        break;
      case 'prev':
        unawaited(_next(-1));
        break;
      case 'stop':
        unawaited(_pause());
        break;
    }
  }

  @override
  void initState() {
    super.initState();
    _stations = widget.stations;
    if (!_player.playing) _current = widget.station;
    unawaited(_ensurePlayer());
  }

  Future<void> _ensurePlayer() async {
    await _ensureBound();
    if (widget.autoplay) await _play(widget.station);
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = RadioCopy.of(context);
    final dark = ThalabPalette.isDark(context);
    final bg = dark ? const Color(0xFF101613) : const Color(0xFFF7F9F7);
    final ink = dark ? const Color(0xFFF2F5F2) : const Color(0xFF1E2A2A);
    final muted = dark ? const Color(0xFFB9C4BC) : const Color(0xFF647474);
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([playbackRevision, _library]),
          builder: (context, _) {
            final station = _current ?? widget.station;
            final playing = _player.playing;
            final favorite = _library.isFavorite(station);
            return ListView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
              children: [
                Row(
                  children: [
                    _RoundButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: copy.back,
                      dark: dark,
                      onTap: () => Navigator.maybePop(context),
                    ),
                    Expanded(
                      child: Text(
                        copy.playerTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                    ),
                    _RoundButton(
                      icon: Icons.bedtime_rounded,
                      tooltip: copy.sleepTimer,
                      dark: dark,
                      onTap: () => showRadioSleepSheet(context),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Center(child: RadioArtwork(station: station, size: 210)),
                const SizedBox(height: 22),
                Text(
                  station.title(arabic: copy.arabic),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    height: 1.5,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  station.meta(arabic: copy.arabic),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.7, color: muted),
                ),
                const SizedBox(height: 12),
                Center(child: RadioLiveBadge(label: copy.liveNow)),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    copy.streamError,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Center(child: RadioWave(playing: playing, bars: 24)),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _StepButton(
                      icon: Icons.skip_previous_rounded,
                      tooltip: copy.previous,
                      dark: dark,
                      onTap: () => unawaited(_next(-1)),
                    ),
                    const SizedBox(width: 20),
                    Semantics(
                      button: true,
                      label: playing ? copy.pause : copy.play,
                      child: GestureDetector(
                        onTap: () => unawaited(_play(station)),
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F5E5B),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF1F5E5B)
                                    .withValues(alpha: 0.4),
                                blurRadius: 28,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: _loading
                              ? const Padding(
                                  padding: EdgeInsets.all(22),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 34,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    _StepButton(
                      icon: Icons.skip_next_rounded,
                      tooltip: copy.next,
                      dark: dark,
                      onTap: () => unawaited(_next(1)),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _ActionChip(
                      icon: favorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      label: copy.favorite,
                      active: favorite,
                      dark: dark,
                      onTap: () => unawaited(_library.toggleFavorite(station)),
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: _remainingSleep,
                      builder: (context, seconds, _) => _ActionChip(
                        icon: Icons.timer_rounded,
                        label: seconds > 0
                            ? copy.sleepRemaining(seconds)
                            : copy.sleepTimer,
                        active: seconds > 0,
                        dark: dark,
                        onTap: () => showRadioSleepSheet(context),
                      ),
                    ),
                    _ActionChip(
                      icon: Icons.share_rounded,
                      label: copy.share,
                      active: false,
                      dark: dark,
                      onTap: () => unawaited(
                        Share.share(
                          '${station.title(arabic: copy.arabic)}\n'
                          '${station.streamUrl}',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Text(
                  '${copy.source}: ${station.sourceName}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, height: 1.8, color: muted),
                ),
                TextButton(
                  onPressed: () => _openSource(context, station.sourceUrl),
                  child: Text(
                    copy.openSource,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1F5E5B),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openSource(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    var opened = false;
    try {
      opened =
          await const MethodChannel('com.au7md.thalab_app/audio_studio')
              .invokeMethod<bool>('openUserConfirmedUrl', {'url': url}) ??
          false;
    } on PlatformException {
      opened = false;
    } on MissingPluginException {
      opened = false;
    }
    if (opened || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (!context.mounted) return;
    final copy = RadioCopy.of(context);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(copy.linkCopied)));
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.dark,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF1B2420) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1F5E5B).withValues(alpha: 0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, size: 20, color: const Color(0xFF1F5E5B)),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.dark,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF1B2420) : Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1F5E5B).withValues(alpha: 0.12),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: 24,
            color: dark ? const Color(0xFFF2F5F2) : const Color(0xFF1E2A2A),
          ),
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.dark,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active
        ? const Color(0xFFE11D48)
        : (dark ? const Color(0xFFB9C4BC) : const Color(0xFF647474));
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFFFFF1F2)
                : (dark ? const Color(0xFF1B2420) : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cylindrical arch artwork with the station letter, as in the approved
/// simulation.
class RadioArtwork extends StatelessWidget {
  const RadioArtwork({required this.station, required this.size, super.key});

  final RadioStation station;
  final double size;

  @override
  Widget build(BuildContext context) {
    final height = size * 1.25;
    return Container(
      width: size,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(station.colorA), Color(station.colorB)],
        ),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(size / 2),
          bottom: Radius.circular(size * 0.13),
        ),
        border: Border.all(color: Colors.white, width: size > 100 ? 4 : 2),
        boxShadow: [
          BoxShadow(
            color: Color(station.colorB).withValues(alpha: 0.35),
            blurRadius: size * 0.18,
            offset: Offset(0, size * 0.07),
          ),
        ],
      ),
      alignment: Alignment.bottomCenter,
      padding: EdgeInsets.only(bottom: height * 0.16),
      child: Text(
        station.letter,
        style: TextStyle(
          fontSize: size * 0.46,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          height: 1,
        ),
      ),
    );
  }
}

class RadioLiveBadge extends StatefulWidget {
  const RadioLiveBadge({required this.label, super.key});

  final String label;

  @override
  State<RadioLiveBadge> createState() => _RadioLiveBadgeState();
}

class _RadioLiveBadgeState extends State<RadioLiveBadge>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween<double>(begin: 1, end: 0.35).animate(_controller),
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFFDC2626),
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            widget.label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFFB91C1C),
            ),
          ),
        ],
      ),
    );
  }
}

/// Animated sound wave shown while a station is playing.
class RadioWave extends StatefulWidget {
  const RadioWave({required this.playing, this.bars = 4, super.key});

  final bool playing;
  final int bars;

  @override
  State<RadioWave> createState() => _RadioWaveState();
}

class _RadioWaveState extends State<RadioWave>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.playing) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(RadioWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.playing) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final big = widget.bars > 8;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return SizedBox(
          height: big ? 34 : 16,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < widget.bars; i++) ...[
                if (i > 0) SizedBox(width: big ? 4 : 2.5),
                Container(
                  width: big ? 4 : 3,
                  height: widget.playing
                      ? (big ? 7 : 4) +
                            (big ? 24 : 10) *
                                (0.5 +
                                    0.5 *
                                        ((_controller.value + i * 0.17) % 1)
                                            .abs())
                      : (big ? 7 : 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F5E5B),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

Future<void> showRadioSleepSheet(BuildContext context) async {
  final copy = RadioCopy.of(context);
  final dark = ThalabPalette.isDark(context);
  final minutes = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: dark ? const Color(0xFF1B2420) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (context) {
      Widget option(int value, String label, {bool off = false}) {
        return Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            onTap: () => Navigator.pop(context, value),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                color: off
                    ? const Color(0xFFF8F3E8)
                    : (dark
                          ? const Color(0xFF232E29)
                          : const Color(0xFFF7F9F7)),
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: off
                      ? const Color(0xFFC5A059)
                      : (dark
                            ? const Color(0xFFF2F5F2)
                            : const Color(0xFF1E2A2A)),
                ),
              ),
            ),
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                copy.sleepTimer,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: dark
                      ? const Color(0xFFF2F5F2)
                      : const Color(0xFF1E2A2A),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                copy.sleepHint,
                style: TextStyle(
                  fontSize: 12.5,
                  color: dark
                      ? const Color(0xFFB9C4BC)
                      : const Color(0xFF647474),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: option(15, copy.sleepMinutes(15))),
                  const SizedBox(width: 10),
                  Expanded(child: option(30, copy.sleepMinutes(30))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: option(60, copy.sleepMinutes(60))),
                  const SizedBox(width: 10),
                  Expanded(child: option(0, copy.cancelTimer, off: true)),
                ],
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  copy.close,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF647474),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (minutes == null) return;
  ReligiousRadioPlayer.setSleepMinutes(minutes);
}

/// Bilingual copy for the radio section, kept beside the section like the
/// rest of Rafiq's calm corners.
class RadioCopy {
  const RadioCopy(this.arabic);

  factory RadioCopy.of(BuildContext context) =>
      RadioCopy(Localizations.localeOf(context).languageCode == 'ar');

  final bool arabic;

  String get title => arabic ? 'إذاعة القرآن الكريم' : 'Quran Radio';
  String get subtitle => arabic
      ? 'بث مباشر هادئ، محطات شغالة ومنظمة'
      : 'Calm live broadcasts, working and organized';
  String get homeSubtitle => arabic
      ? 'بث مباشر · القاهرة ومحطات منظمة'
      : 'Live · Cairo and organized stations';
  String get searchHint =>
      arabic ? 'ابحث عن محطة أو شيخ…' : 'Search a station or sheikh…';
  String get saved => arabic ? 'محفوظة عندك' : 'Saved for you';
  String stationCount(int count) => arabic ? '$count محطة' : '$count stations';
  String get live => arabic ? 'مباشر' : 'Live';
  String get liveNow => arabic ? 'بث مباشر الآن' : 'Live now';
  String get tapToOpenPlayer =>
      arabic ? 'اضغط لفتح المشغل' : 'Tap to open the player';
  String get playerTitle => arabic ? 'مشغل الإذاعة' : 'Radio player';
  String get back => arabic ? 'رجوع' : 'Back';
  String get play => arabic ? 'تشغيل' : 'Play';
  String get pause => arabic ? 'إيقاف' : 'Pause';
  String get previous => arabic ? 'المحطة السابقة' : 'Previous station';
  String get next => arabic ? 'المحطة التالية' : 'Next station';
  String get favorite => arabic ? 'المفضلة' : 'Favorite';
  String get share => arabic ? 'مشاركة' : 'Share';
  String get sleepTimer => arabic ? 'مؤقت النوم' : 'Sleep timer';
  String get sleepHint => arabic
      ? 'يتوقف البث تلقائياً بعد المدة المختارة'
      : 'The broadcast stops automatically after the chosen time';
  String sleepMinutes(int minutes) =>
      arabic ? '$minutes دقيقة' : '$minutes minutes';
  String sleepRemaining(int seconds) {
    final minutes = (seconds / 60).ceil();
    return arabic ? 'يتوقف بعد $minutes د' : 'Stops in $minutes min';
  }

  String get cancelTimer => arabic ? 'إيقاف المؤقت' : 'Turn timer off';
  String get close => arabic ? 'إغلاق' : 'Close';
  String get source => arabic ? 'المصدر' : 'Source';
  String get openSource => arabic ? 'فتح المصدر' : 'Open source';
  String get linkCopied => arabic
      ? 'تعذر فتح الرابط؛ نُسخ إلى الحافظة.'
      : 'Could not open the link; it was copied to the clipboard.';
  String get streamError => arabic
      ? 'تعذر تشغيل البث الآن، جرّب مرة أخرى.'
      : 'Could not play this broadcast now, try again.';
  String get noResults =>
      arabic ? 'لا توجد محطة بهذا الاسم' : 'No station with that name';
  String get verifiedNote => arabic
      ? 'كل محطة هنا بثها شغال ومتحقق منه،\nومفيش محطات وهمية أو واقفة.'
      : 'Every station here has a verified working broadcast,\n'
            'with no fake or dead stations.';
}
