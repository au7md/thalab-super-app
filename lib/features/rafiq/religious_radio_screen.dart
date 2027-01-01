import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import '../../core/transitions.dart';
import 'religious_radio_data.dart';
import 'religious_radio_library.dart';
import 'religious_radio_player.dart';

/// Quran radio section, rebuilt from scratch on Ahmed's approved
/// simulation: no tabs, a Cairo hero card, organized station groups,
/// and a mini player that opens the full player screen. Every station
/// shown has a verified working broadcast (see curatedRadioStations).
class ReligiousRadioScreen extends StatefulWidget {
  const ReligiousRadioScreen({this.initialStations, super.key});

  final List<RadioStation>? initialStations;

  @override
  State<ReligiousRadioScreen> createState() => _ReligiousRadioScreenState();
}

String religiousRadioHomeTitle(BuildContext context) =>
    RadioCopy.of(context).title;

String religiousRadioHomeSubtitle(BuildContext context) =>
    RadioCopy.of(context).homeSubtitle;

class _ReligiousRadioScreenState extends State<ReligiousRadioScreen> {
  final _library = ReligiousRadioLibrary.instance;
  final _search = TextEditingController();
  String _query = '';

  List<RadioStation> get _stations =>
      widget.initialStations ?? curatedRadioStations;

  @override
  void initState() {
    super.initState();
    if (widget.initialStations == null) unawaited(_library.load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openPlayer(RadioStation station) {
    unawaited(ReligiousRadioPlayer.playStation(station));
    Navigator.of(context).push(
      ThalabPageRoute<void>(
        builder: (_) =>
            ReligiousRadioPlayer(station: station, stations: _stations),
      ),
    );
  }

  Widget _card(
    RadioStation station,
    RadioCopy copy,
    bool dark,
    Color ink,
    Color muted,
    RadioStation? current,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _StationCard(
        station: station,
        copy: copy,
        dark: dark,
        ink: ink,
        muted: muted,
        active: current?.id == station.id,
        playing: ReligiousRadioPlayer.isPlayingStation(station),
        favorite: _library.isFavorite(station),
        onTap: () => _openPlayer(station),
        onFavorite: () => unawaited(_library.toggleFavorite(station)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = RadioCopy.of(context);
    final dark = ThalabPalette.isDark(context);
    final bg = dark ? const Color(0xFF101613) : const Color(0xFFF7F9F7);
    final ink = dark ? const Color(0xFFF2F5F2) : const Color(0xFF1E2A2A);
    final muted = dark ? const Color(0xFFB9C4BC) : const Color(0xFF647474);
    final searching = _query.trim().isNotEmpty;
    final results = searchRadioStations(_stations, _query);
    RadioStation? cairo;
    for (final station in _stations) {
      if (station.id == 'cairo') cairo = station;
    }

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _library,
            ReligiousRadioPlayer.playbackRevision,
          ]),
          builder: (context, _) {
            final current = ReligiousRadioPlayer.currentStation;
            final saved = _library.favorites
                .where((station) => _stations.contains(station))
                .toList(growable: false);
            return Stack(
              children: [
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    16,
                    20,
                    current == null ? 28 : 128,
                  ),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      copy.title,
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFC5A059),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                copy.subtitle,
                                style: TextStyle(fontSize: 12.5, color: muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Semantics(
                          button: true,
                          label: copy.sleepTimer,
                          child: GestureDetector(
                            onTap: () => showRadioSleepSheet(context),
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: dark
                                    ? const Color(0xFF1B2420)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFE6F0EF),
                                ),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  const Icon(
                                    Icons.bedtime_rounded,
                                    size: 19,
                                    color: Color(0xFF1F5E5B),
                                  ),
                                  ValueListenableBuilder<int>(
                                    valueListenable:
                                        ReligiousRadioPlayer.sleepRemaining,
                                    builder: (context, seconds, _) =>
                                        seconds > 0
                                        ? const Positioned(
                                            top: 8,
                                            right: 8,
                                            child: SizedBox(
                                              width: 8,
                                              height: 8,
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: Color(0xFFC5A059),
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _search,
                      onChanged: (value) => setState(() => _query = value),
                      style: TextStyle(fontSize: 14, color: ink),
                      decoration: InputDecoration(
                        hintText: copy.searchHint,
                        hintStyle: TextStyle(fontSize: 14, color: muted),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: muted,
                        ),
                        filled: true,
                        fillColor: dark
                            ? const Color(0xFF1B2420)
                            : Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.black.withValues(alpha: 0.05),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.black.withValues(alpha: 0.05),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: const Color(0xFF1F5E5B)
                                .withValues(alpha: 0.4),
                          ),
                        ),
                      ),
                    ),
                    if (!searching && cairo != null) ...[
                      const SizedBox(height: 16),
                      _CairoHero(
                        station: cairo,
                        copy: copy,
                        playing: ReligiousRadioPlayer.isPlayingStation(cairo),
                        onTap: () => _openPlayer(cairo!),
                      ),
                    ],
                    if (searching) ...[
                      _SectionHead(
                        title: copy.searchHint.replaceAll('…', ''),
                        hint: copy.stationCount(results.length),
                        ink: ink,
                        muted: muted,
                      ),
                      if (results.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 36),
                          child: Text(
                            copy.noResults,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13.5, color: muted),
                          ),
                        )
                      else
                        for (final station in results)
                          _card(station, copy, dark, ink, muted, current),
                    ] else ...[
                      if (saved.isNotEmpty) ...[
                        _SectionHead(
                          title: copy.saved,
                          hint: copy.stationCount(saved.length),
                          ink: ink,
                          muted: muted,
                        ),
                        for (final station in saved)
                          _card(station, copy, dark, ink, muted, current),
                      ],
                      for (final group in RadioStationGroup.values) ...[
                        _SectionHead(
                          title: radioGroupLabel(group, arabic: copy.arabic),
                          hint: radioGroupHint(group, arabic: copy.arabic),
                          ink: ink,
                          muted: muted,
                        ),
                        for (final station in _stations.where(
                          (station) => station.group == group,
                        ))
                          _card(station, copy, dark, ink, muted, current),
                      ],
                    ],
                    const SizedBox(height: 12),
                    Text(
                      copy.verifiedNote,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.9,
                        color: muted,
                      ),
                    ),
                  ],
                ),
                if (current != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: _MiniPlayer(
                      station: current,
                      copy: copy,
                      dark: dark,
                      ink: ink,
                      muted: muted,
                      playing: ReligiousRadioPlayer.isPlaying,
                      loading: ReligiousRadioPlayer.isLoading,
                      onTap: () => _openPlayer(current),
                      onToggle: () => unawaited(
                        ReligiousRadioPlayer.toggleStation(current),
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
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({
    required this.title,
    required this.hint,
    required this.ink,
    required this.muted,
  });

  final String title;
  final String hint;
  final Color ink;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ),
          Text(hint, style: TextStyle(fontSize: 11.5, color: muted)),
        ],
      ),
    );
  }
}

class _CairoHero extends StatelessWidget {
  const _CairoHero({
    required this.station,
    required this.copy,
    required this.playing,
    required this.onTap,
  });

  final RadioStation station;
  final RadioCopy copy;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: station.title(arabic: copy.arabic),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1F5E5B), Color(0xFF123F3C)],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1F5E5B).withValues(alpha: 0.45),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RadioLiveBadge(label: copy.liveNow),
              const SizedBox(height: 10),
              Text(
                station.title(arabic: copy.arabic),
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                station.meta(arabic: copy.arabic),
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.8,
                  color: Color(0xFFCFE3E0),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      copy.liveNow,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFE8D9B8),
                      ),
                    ),
                  ),
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 26,
                      color: const Color(0xFF1F5E5B),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StationCard extends StatelessWidget {
  const _StationCard({
    required this.station,
    required this.copy,
    required this.dark,
    required this.ink,
    required this.muted,
    required this.active,
    required this.playing,
    required this.favorite,
    required this.onTap,
    required this.onFavorite,
  });

  final RadioStation station;
  final RadioCopy copy;
  final bool dark;
  final Color ink;
  final Color muted;
  final bool active;
  final bool playing;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: station.title(arabic: copy.arabic),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: active
                ? (dark
                      ? const Color(0xFF1E2E2A)
                      : const Color(0xFFE6F0EF).withValues(alpha: 0.55))
                : (dark ? const Color(0xFF1B2420) : Colors.white),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: active
                  ? const Color(0xFF1F5E5B).withValues(alpha: 0.45)
                  : Colors.black.withValues(alpha: 0.05),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              RadioArtwork(station: station, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          station.title(arabic: copy.arabic),
                          style: TextStyle(
                            fontSize: 15.5,
                            height: 1.45,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        if (active) RadioLiveBadge(label: copy.live),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      station.meta(arabic: copy.arabic),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.6,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: copy.favorite,
                child: GestureDetector(
                  onTap: onFavorite,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: favorite
                          ? const Color(0xFFFFF1F2)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      favorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 19,
                      color: favorite ? const Color(0xFFE11D48) : muted,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: active
                      ? const Color(0xFF1F5E5B)
                      : const Color(0xFFE6F0EF),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 21,
                  color: active ? Colors.white : const Color(0xFF1F5E5B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({
    required this.station,
    required this.copy,
    required this.dark,
    required this.ink,
    required this.muted,
    required this.playing,
    required this.loading,
    required this.onTap,
    required this.onToggle,
  });

  final RadioStation station;
  final RadioCopy copy;
  final bool dark;
  final Color ink;
  final Color muted;
  final bool playing;
  final bool loading;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${station.title(arabic: copy.arabic)} · ${copy.tapToOpenPlayer}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF1B2420) : Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFFE6F0EF)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1F5E5B).withValues(alpha: 0.18),
                blurRadius: 35,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F0EF),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: RadioWave(playing: playing),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station.title(arabic: copy.arabic),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        RadioLiveBadge(label: copy.live),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            copy.tapToOpenPlayer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: playing ? copy.pause : copy.play,
                child: GestureDetector(
                  onTap: onToggle,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(
                      color: Color(0xFF1F5E5B),
                      shape: BoxShape.circle,
                    ),
                    child: loading
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 24,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
