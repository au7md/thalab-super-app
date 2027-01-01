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

enum RadioPlayerMode { live, guide }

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
  static bool isPlayingStation(RadioStation station) =>
      _ReligiousRadioPlayerState.isPlayingStation(station);
  static Future<void> toggleStation(RadioStation station) =>
      _ReligiousRadioPlayerState.toggleStation(station);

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

  RadioPlayerMode _mode = RadioPlayerMode.live;
  double _volume = _player.volume;
  final _library = ReligiousRadioLibrary.instance;

  static bool get _playing => _player.playing;
  static RadioStation? get currentStation => _current;

  static bool isPlayingStation(RadioStation station) =>
      _current?.id == station.id && _player.playing;

  static Future<void> toggleStation(RadioStation station) => _play(station);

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
        'subtitle': station.country,
        'artist': station.name,
        'album': radioCategoryLabel(station.category, arabic: true),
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
    final copy = _RadioCopy(Localizations.localeOf(context).languageCode);
    final current = _current ?? widget.station;
    final dark = ThalabPalette.isDark(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.playerTitle),
        actions: [
          IconButton(
            tooltip: _mode == RadioPlayerMode.live
                ? copy.guideMode
                : copy.liveMode,
            onPressed: () => setState(
              () => _mode = _mode == RadioPlayerMode.live
                  ? RadioPlayerMode.guide
                  : RadioPlayerMode.live,
            ),
            icon: Icon(
              _mode == RadioPlayerMode.live
                  ? Icons.menu_book_rounded
                  : Icons.graphic_eq_rounded,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<PlayerState>(
          stream: _player.playerStateStream,
          initialData: _player.playerState,
          builder: (context, _) => AnimatedBuilder(
            animation: Listenable.merge([_library, _remainingSleep]),
            builder: (context, _) => _mode == RadioPlayerMode.live
                ? _liveView(context, copy, current, dark)
                : _guideView(context, copy, current),
          ),
        ),
      ),
    );
  }

  Widget _liveView(
    BuildContext context,
    _RadioCopy copy,
    RadioStation station,
    bool dark,
  ) {
    final isFavorite = _library.favoriteIds.contains(station.id);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(child: RadioArtwork(station: station, size: 248)),
        const SizedBox(height: 22),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: ThalabPalette.ember.withValues(alpha: dark ? .22 : .12),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _LiveDot(),
                const SizedBox(width: 8),
                Text(
                  _playing
                      ? copy.liveNow
                      : _loading
                      ? copy.buffering
                      : copy.liveStream,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          station.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          copy.stationMeta(station),
          textAlign: TextAlign.center,
          style: TextStyle(color: ThalabPalette.muted(context)),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Text(copy.streamError, textAlign: TextAlign.center),
          Center(
            child: TextButton.icon(
              onPressed: () => unawaited(_play(station)),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(copy.retry),
            ),
          ),
        ],
        if (_loading) ...[
          const SizedBox(height: 12),
          const Center(child: CircularProgressIndicator()),
          Center(child: Text(copy.buffering)),
        ],
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: copy.previous,
              onPressed: () => unawaited(_next(-1)),
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            const SizedBox(width: 18),
            SizedBox(
              width: 72,
              height: 72,
              child: IconButton.filled(
                tooltip: _playing ? copy.pause : copy.play,
                onPressed: () =>
                    unawaited(_playing ? _pause() : _play(station)),
                icon: _loading
                    ? const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 36,
                      ),
              ),
            ),
            const SizedBox(width: 18),
            IconButton.filledTonal(
              tooltip: copy.next,
              onPressed: () => unawaited(_next(1)),
              icon: const Icon(Icons.skip_next_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(Icons.volume_down_rounded),
            Expanded(
              child: Slider(
                value: _volume,
                onChanged: (value) {
                  setState(() => _volume = value);
                  unawaited(_player.setVolume(value));
                },
              ),
            ),
            const Icon(Icons.volume_up_rounded),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              tooltip: copy.favorite,
              onPressed: () => unawaited(_library.toggleFavorite(station)),
              icon: Icon(
                isFavorite ? Icons.favorite_rounded : Icons.favorite_border,
                color: isFavorite ? ThalabPalette.ember : null,
              ),
            ),
            IconButton(
              tooltip: copy.sleepTimer,
              onPressed: () => _showSleepTimer(context, copy),
              icon: const Icon(Icons.bedtime_outlined),
            ),
            IconButton(
              tooltip: copy.share,
              onPressed: () =>
                  Share.share('${station.name}\n${station.streamUrl}'),
              icon: const Icon(Icons.share_outlined),
            ),
          ],
        ),
        ValueListenableBuilder<int>(
          valueListenable: _remainingSleep,
          builder: (context, seconds, _) => seconds == 0
              ? const SizedBox.shrink()
              : Center(child: Text(copy.sleepRemaining(seconds))),
        ),
      ],
    );
  }

  Widget _guideView(
    BuildContext context,
    _RadioCopy copy,
    RadioStation station,
  ) {
    final similar = widget.stations
        .where(
          (other) =>
              other.id != station.id && other.category == station.category,
        )
        .take(5);
    final programs =
        publishedRadioSchedules[station.id] ?? const <RadioProgram>[];
    final schedule = radioNowNext(programs, DateTime.now());
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          children: [
            RadioArtwork(station: station, size: 92),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                station.name,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _GuideTile(
          icon: Icons.info_outline_rounded,
          title: copy.about,
          body: copy.stationDescription(station),
        ),
        _GuideTile(
          icon: Icons.category_outlined,
          title: copy.details,
          body: copy.stationMeta(station),
        ),
        _GuideTile(
          icon: Icons.schedule_rounded,
          title: copy.today,
          body: schedule.now == null && schedule.next == null
              ? copy.continuousBroadcast
              : _programSummary(schedule, copy),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.link_rounded),
          title: Text(copy.source),
          subtitle: Text(station.sourceName),
          trailing: const Icon(Icons.open_in_new_rounded),
          onTap: () => _openSource(context, station.sourceUrl),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.policy_outlined),
          title: Text(copy.rights),
          subtitle: Text(radioCatalogRightsUrl),
          trailing: const Icon(Icons.open_in_new_rounded),
          onTap: () => _openSource(context, radioCatalogRightsUrl),
        ),
        if (similar.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            copy.similarStations,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          for (final other in similar)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: RadioArtwork(station: other, size: 48),
              title: Text(
                other.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.play_arrow_rounded),
              onTap: () {
                setState(() {
                  _current = other;
                  _mode = RadioPlayerMode.live;
                });
                unawaited(_play(other));
              },
            ),
        ],
      ],
    );
  }

  String _programSummary(RadioNowNext schedule, _RadioCopy copy) {
    if (schedule.now != null) {
      return '${copy.now}: ${schedule.now!.title}'
          '${schedule.next == null ? '' : '\n${copy.next}: ${schedule.next!.title}'}';
    }
    return '${copy.next}: ${schedule.next!.title}';
  }

  Future<void> _showSleepTimer(BuildContext context, _RadioCopy copy) async {
    final minutes = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final value in [15, 30, 45, 60, 90])
              ListTile(
                title: Text(copy.sleepMinutes(value)),
                onTap: () => Navigator.pop(context, value),
              ),
            ListTile(
              title: Text(copy.cancelTimer),
              onTap: () => Navigator.pop(context, 0),
            ),
          ],
        ),
      ),
    );
    if (minutes == null) return;
    _sleepTimer?.cancel();
    if (minutes == 0) {
      _remainingSleep.value = 0;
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
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          arabic
              ? 'تعذر فتح الرابط؛ نُسخ إلى الحافظة.'
              : 'Could not open the link; it was copied to the clipboard.',
        ),
      ),
    );
  }
}

class RadioArtwork extends StatelessWidget {
  const RadioArtwork({
    this.station,
    this.artworkKey,
    required this.size,
    super.key,
  }) : assert(station != null || artworkKey != null);

  final RadioStation? station;
  final String? artworkKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    final slug = station == null ? null : radioStationSlug(station!);
    final asset = slug == null ? null : _radioArtworkAssets[slug];
    if (asset != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * .24),
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              _ornament(context, size),
        ),
      );
    }
    return _ornament(context, size);
  }

  Widget _ornament(BuildContext context, double dimension) {
    final seed = (station?.id ?? artworkKey!).hashCode;
    final accent = ThalabPalette.accent(context);
    return Container(
      width: dimension,
      height: dimension,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(dimension * .24),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            ThalabPalette.navy,
            accent.withValues(alpha: .88),
            ThalabPalette.cream,
          ],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var index = 0; index < 3; index++)
            Container(
              width: dimension * (.44 + index * .2),
              height: dimension * (.44 + index * .2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ThalabPalette.cream.withValues(alpha: .35),
                  width: 1.2,
                ),
              ),
            ),
          Icon(
            switch (seed.abs() % 3) {
              0 => Icons.radio_rounded,
              1 => Icons.menu_book_rounded,
              _ => Icons.graphic_eq_rounded,
            },
            size: dimension * .36,
            color: ThalabPalette.cream,
          ),
        ],
      ),
    );
  }
}

const _radioArtworkAssets = <String, String>{
  'mishary_alafasi': 'assets/images/reciters/alafasy.jpg',
  'maher_almuaiqly': 'assets/images/reciters/muaiqly.jpg',
  'mahmoud_khalil_alhussary': 'assets/images/reciters/husary.jpg',
  'abdulbasit_abdulsamad': 'assets/images/reciters/abdulbasit.jpg',
  'abdulrahman_alsudaes': 'assets/images/reciters/sudais.jpg',
  'yasser_aldosari': 'assets/images/reciters/dosari.jpg',
  'nasser_alqatami': 'assets/images/reciters/qatami.jpg',
  'saad_alghamdi': 'assets/images/reciters/ghamdi.jpg',
};

class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween<double>(begin: .35, end: 1).animate(_pulse),
    child: const Icon(Icons.circle, size: 10, color: ThalabPalette.ember),
  );
}

class _GuideTile extends StatelessWidget {
  const _GuideTile({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: ThalabPalette.accentReadable(context)),
    title: Text(title),
    subtitle: Text(body),
  );
}

class _RadioCopy {
  _RadioCopy(String language) : arabic = language == 'ar';

  final bool arabic;
  String get playerTitle => arabic ? 'مشغل الإذاعة' : 'Radio player';
  String country(String value) =>
      value == 'غير محدد' && !arabic ? 'Unspecified' : value;
  String language(String value) =>
      value == 'العربية' && !arabic ? 'Arabic' : value;
  String stationDescription(RadioStation station) =>
      radioStationDescription(station, arabic: arabic);
  String stationMeta(RadioStation station) => [
    radioCategoryLabel(station.category, arabic: arabic),
    if (station.country != 'غير محدد') country(station.country),
    language(station.language),
    station.sourceName,
  ].join(' · ');
  String get guideMode => arabic ? 'دليل المحطة' : 'Station guide';
  String get liveMode => arabic ? 'البث الحي' : 'Live stream';
  String get live => arabic ? 'مباشر' : 'LIVE';
  String get liveNow => arabic ? 'مباشر الآن' : 'Live now';
  String get liveStream => arabic ? 'بث مباشر' : 'Live stream';
  String get streamError => arabic
      ? 'تعذر الاتصال بالبث. تحقق من الشبكة وحاول مجددًا.'
      : 'The stream could not be reached. Check your connection and retry.';
  String get retry => arabic ? 'إعادة المحاولة' : 'Retry';
  String get buffering =>
      arabic ? 'جارٍ الاتصال بالبث…' : 'Connecting to the stream…';
  String get previous => arabic ? 'المحطة السابقة' : 'Previous station';
  String get next => arabic ? 'المحطة التالية' : 'Next station';
  String get pause => arabic ? 'إيقاف مؤقت' : 'Pause';
  String get play => arabic ? 'تشغيل' : 'Play';
  String get favorite => arabic ? 'المفضلة' : 'Favorite';
  String get sleepTimer => arabic ? 'مؤقت النوم' : 'Sleep timer';
  String get share => arabic ? 'مشاركة' : 'Share';
  String get about => arabic ? 'عن المحطة' : 'About';
  String get details =>
      arabic ? 'التصنيف والبلد واللغة' : 'Category, country & language';
  String get today => arabic ? 'جدول اليوم' : "Today's schedule";
  String get continuousBroadcast => arabic
      ? 'بث متواصل — لا يتوفر جدول منشور.'
      : 'Continuous broadcast — no published schedule is available.';
  String get sourceRights => arabic ? 'المصدر والحقوق' : 'Source & rights';
  String get source => arabic ? 'المصدر' : 'Source';
  String get rights => arabic ? 'بيان الحقوق' : 'Rights statement';
  String get similarStations => arabic ? 'محطات مشابهة' : 'Similar stations';
  String get now => arabic ? 'الآن' : 'Now';
  String get cancelTimer => arabic ? 'إلغاء المؤقت' : 'Cancel timer';
  String sleepMinutes(int value) => arabic ? '$value دقيقة' : '$value minutes';
  String sleepRemaining(int seconds) => arabic
      ? 'يتوقف التشغيل بعد ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}'
      : 'Playback stops in ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}
