// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'library_radio.dart';
import 'listening_stats.dart';
import 'music_models.dart';
import 'music_stats_view.dart' show formatLastPlayed;

/// عرض «محطة مكتبتي»: أوضاع صريحة بقواعدها مكتوبة، طابور مولّد
/// يراه المستخدم قبل التشغيل، خلط صادق (نفس المقاطع بترتيب آخر)،
/// بحث داخل الطابور، قلب مفضلة لكل مقطع، وحفظ المحطة كقاعدة.
/// البيانات والفعل تأتي من المتحكم حتى يُختبر العرض وحده بلغتين.
class LibraryRadioView extends StatefulWidget {
  final List<ThalabAudioTrack> tracks;
  final Set<String> favorites;
  final Map<String, int> playCounts;
  final Map<String, TrackListeningStat> stats;
  final List<String> recentIds;
  final List<LibraryRadioStation> stations;
  final String Function(ThalabAudioTrack) titleOf;

  /// بحث الشاشة الأم؛ يُصفّي الطابور المعروض (والتشغيل يتبع المعروض).
  final String query;
  final double bottomPadding;

  /// تشغيل قائمة معروضة من صف بعينه، بالترتيب المعروض نفسه.
  final void Function(List<ThalabAudioTrack> queue, int index) onPlay;
  final void Function(String trackId) onToggleFavorite;

  /// حفظ قاعدة المحطة الحالية؛ false إن كان الاسم مستخدمًا.
  final Future<bool> Function(LibraryRadioStation station) onSaveStation;
  final Future<void> Function(String name) onDeleteStation;

  const LibraryRadioView({
    super.key,
    required this.tracks,
    required this.favorites,
    required this.playCounts,
    required this.stats,
    required this.recentIds,
    required this.stations,
    required this.titleOf,
    required this.onPlay,
    required this.onToggleFavorite,
    required this.onSaveStation,
    required this.onDeleteStation,
    this.query = '',
    this.bottomPadding = 24,
  });

  @override
  State<LibraryRadioView> createState() => _LibraryRadioViewState();
}

class _LibraryRadioViewState extends State<LibraryRadioView> {
  LibraryRadioMode _mode = LibraryRadioMode.rediscover;
  bool _shuffle = false;
  String _artist = '';
  late LibraryRadioQueue _queue;
  late String _librarySignature;

  String _signatureOf(List<ThalabAudioTrack> tracks) =>
      tracks.map((t) => t.id).join('');

  @override
  void initState() {
    super.initState();
    _librarySignature = _signatureOf(widget.tracks);
    _queue = _generate();
  }

  @override
  void didUpdateWidget(LibraryRadioView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // المكتبة نفسها تغيّرت (فحص جديد/حذف): أعد التوليد بنفس القاعدة.
    // تبديل قلب مفضلة وحده لا يعيد التوليد حتى لا يقفز الطابور
    // المخلوط تحت إصبع المستخدم؛ «إعادة التوليد» صريحة لذلك.
    final signature = _signatureOf(widget.tracks);
    if (signature != _librarySignature) {
      _librarySignature = signature;
      _queue = _generate();
    }
  }

  LibraryRadioQueue _generate() => generateLibraryRadioQueue(
    tracks: widget.tracks,
    mode: _mode,
    favorites: widget.favorites,
    playCounts: widget.playCounts,
    stats: widget.stats,
    recentIds: widget.recentIds,
    titleOf: widget.titleOf,
    nowMs: DateTime.now().millisecondsSinceEpoch,
    shuffle: _shuffle,
    artist: _artist,
  );

  void _regenerate() => setState(() => _queue = _generate());

  String _modeLabel(AppLocalizations l, LibraryRadioMode mode) =>
      switch (mode) {
        LibraryRadioMode.rediscover => l.musicRadioModeRediscover,
        LibraryRadioMode.favorites => l.musicRadioModeFavorites,
        LibraryRadioMode.recentlyAdded => l.musicRadioModeRecentlyAdded,
        LibraryRadioMode.unplayed => l.musicRadioModeUnplayed,
        LibraryRadioMode.mostPlayed => l.musicRadioModeMostPlayed,
        LibraryRadioMode.artist => l.musicRadioModeArtist,
      };

  String _ruleText(AppLocalizations l) => switch (_mode) {
    LibraryRadioMode.rediscover => l.musicRadioRuleRediscover,
    LibraryRadioMode.favorites => l.musicRadioRuleFavorites,
    LibraryRadioMode.recentlyAdded => l.musicRadioRuleRecentlyAdded,
    LibraryRadioMode.unplayed => l.musicRadioRuleUnplayed,
    LibraryRadioMode.mostPlayed => l.musicRadioRuleMostPlayed,
    LibraryRadioMode.artist =>
      _artist.isEmpty
          ? l.musicRadioPickArtist
          : l.musicRadioRuleArtist(_artist),
  };

  static const Map<LibraryRadioMode, IconData> _modeIcons = {
    LibraryRadioMode.rediscover: Icons.history_rounded,
    LibraryRadioMode.favorites: Icons.favorite_rounded,
    LibraryRadioMode.recentlyAdded: Icons.new_releases_rounded,
    LibraryRadioMode.unplayed: Icons.radio_button_unchecked_rounded,
    LibraryRadioMode.mostPlayed: Icons.trending_up_rounded,
    LibraryRadioMode.artist: Icons.person_rounded,
  };

  /// سبب وجود المقطع في الطابور، من نفس بيانات القاعدة.
  String _reasonOf(AppLocalizations l, ThalabAudioTrack t) {
    switch (_mode) {
      case LibraryRadioMode.rediscover:
        final last = widget.stats[t.id]?.lastPlayedMs ?? 0;
        return last > 0
            ? l.musicRadioReasonLastPlayed(formatLastPlayed(l, last))
            : l.musicRadioReasonNoTime;
      case LibraryRadioMode.favorites:
      case LibraryRadioMode.mostPlayed:
      case LibraryRadioMode.artist:
        return l.musicStatsPlayCount(widget.playCounts[t.id] ?? 0);
      case LibraryRadioMode.recentlyAdded:
        return l.musicRadioReasonAdded(formatLastPlayed(l, t.dateAdded));
      case LibraryRadioMode.unplayed:
        return l.musicRadioReasonUnplayed;
    }
  }

  Future<void> _askSaveStation() async {
    final l = AppLocalizations.of(context);
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.musicRadioSaveStation),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: l.musicRadioStationNameHint),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    // رسالة صادقة لكل سبب رفض: التكرار غير بلوغ السقف.
    if (widget.stations.length >= libraryRadioStationsCap &&
        !widget.stations.any((s) => s.name == name)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.musicRadioStationCapReached)));
      return;
    }
    final ok = await widget.onSaveStation(
      LibraryRadioStation(
        name: name,
        mode: _mode,
        shuffle: _shuffle,
        param: _mode == LibraryRadioMode.artist ? _artist : '',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? l.musicRadioStationSaved(name) : l.musicRadioStationNameTaken,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final q = normalizeArabic(widget.query.trim());
    final shown = q.isEmpty
        ? _queue.tracks
        : _queue.tracks
              .where((t) => trackMatchesQuery(t, widget.titleOf(t), q))
              .toList();
    var stagger = 0;
    Duration nextDelay() =>
        Duration(milliseconds: 30 + (stagger++).clamp(0, 8) * 40);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        ThalabSpacing.xxxl,
        ThalabSpacing.sm,
        ThalabSpacing.xxxl,
        widget.bottomPadding,
      ),
      children: [
        FadeSlideIn(delay: nextDelay(), child: _introCard(context, l)),
        const SizedBox(height: ThalabSpacing.xl),
        FadeSlideIn(delay: nextDelay(), child: _modeChips(context, l)),
        if (_mode == LibraryRadioMode.artist) ...[
          const SizedBox(height: ThalabSpacing.md),
          FadeSlideIn(delay: nextDelay(), child: _artistPicker(context, l)),
        ],
        const SizedBox(height: ThalabSpacing.md),
        FadeSlideIn(delay: nextDelay(), child: _ruleCard(context, l)),
        const SizedBox(height: ThalabSpacing.md),
        FadeSlideIn(delay: nextDelay(), child: _controls(context, l, shown)),
        if (widget.stations.isNotEmpty) ...[
          const SizedBox(height: ThalabSpacing.huge),
          FadeSlideIn(delay: nextDelay(), child: _stations(context, l)),
        ],
        const SizedBox(height: ThalabSpacing.huge),
        if (_queue.tracks.isEmpty)
          FoxEmptyState(
            mood: FoxMood.listening,
            title: l.musicRadioEmptyTitle,
            subtitle: l.musicRadioEmptySub,
          )
        else if (shown.isEmpty)
          FoxEmptyState(
            mood: FoxMood.listening,
            title: l.musicRadioSearchEmpty,
            subtitle: l.musicRadioEmptySub,
          )
        else ...[
          if (q.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: ThalabSpacing.md),
              child: Text(
                l.musicRadioSearchResults(shown.length),
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          for (var i = 0; i < shown.length; i++) ...[
            FadeSlideIn(
              delay: nextDelay(),
              child: _trackRow(context, l, shown, i),
            ),
            const SizedBox(height: ThalabSpacing.md),
          ],
        ],
      ],
    );
  }

  Widget _introCard(BuildContext context, AppLocalizations l) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(ThalabSpacing.xxl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            ThalabPalette.accent(context).withValues(alpha: dark ? 0.22 : 0.11),
            Theme.of(context).cardColor,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(ThalabRadius.xl),
        border: Border.all(
          color: ThalabPalette.accent(context).withValues(alpha: 0.30),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.radio_rounded,
            color: ThalabPalette.accentIcon(context),
            size: 28,
          ),
          const SizedBox(width: ThalabSpacing.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.musicRadioTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: ThalabSpacing.xs),
                Text(
                  l.musicRadioIntro,
                  style: TextStyle(
                    fontSize: 12,
                    color: ThalabPalette.muted(context),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeChips(BuildContext context, AppLocalizations l) {
    return Wrap(
      spacing: ThalabSpacing.md,
      runSpacing: ThalabSpacing.md,
      children: [
        for (final mode in LibraryRadioMode.values)
          ChoiceChip(
            avatar: Icon(
              _modeIcons[mode],
              size: 16,
              color: _mode == mode
                  ? ThalabPalette.onAccent(context)
                  : ThalabPalette.accent(context),
            ),
            label: Text(
              _modeLabel(l, mode),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: _mode == mode ? ThalabPalette.onAccent(context) : null,
              ),
            ),
            showCheckmark: false,
            selected: _mode == mode,
            selectedColor: ThalabPalette.accent(context),
            backgroundColor: Theme.of(context).cardColor,
            // هدف لمس لا يقل عن ٤٨dp لقارئ الشاشة والإصبع معًا.
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) => setState(() {
              _mode = mode;
              if (mode == LibraryRadioMode.artist && _artist.isEmpty) {
                final artists = libraryRadioArtists(widget.tracks);
                if (artists.isNotEmpty) {
                  _artist =
                      (artists..sort((a, b) => b.count.compareTo(a.count)))
                          .first
                          .name;
                }
              }
              _queue = _generate();
            }),
          ),
      ],
    );
  }

  /// منتقي الفنان: شرائح أفقية بأسماء فناني المكتبة وعدد مقاطع
  /// كلٍّ، هدف لمس ٤٨dp ودلالة اختيار معلنة.
  Widget _artistPicker(BuildContext context, AppLocalizations l) {
    final artists = libraryRadioArtists(widget.tracks);
    if (artists.isEmpty) {
      return Text(
        l.musicRadioPickArtist,
        style: TextStyle(fontSize: 12.5, color: ThalabPalette.muted(context)),
      );
    }
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: artists.length,
        separatorBuilder: (_, __) => const SizedBox(width: ThalabSpacing.md),
        itemBuilder: (context, i) {
          final a = artists[i];
          final selected = normalizeArabic(a.name) == normalizeArabic(_artist);
          return ChoiceChip(
            label: Text(
              l.musicRadioArtistCount(a.name, a.count),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: selected ? ThalabPalette.onAccent(context) : null,
              ),
            ),
            showCheckmark: false,
            selected: selected,
            selectedColor: ThalabPalette.accent(context),
            backgroundColor: Theme.of(context).cardColor,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) => setState(() {
              _artist = a.name;
              _queue = _generate();
            }),
          );
        },
      ),
    );
  }

  Widget _ruleCard(BuildContext context, AppLocalizations l) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(ThalabSpacing.xl),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(ThalabRadius.lg),
        border: Border.all(
          color: dark ? ThalabPalette.borderDark : ThalabPalette.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _ruleText(l),
            style: const TextStyle(fontSize: 12.5, height: 1.55),
          ),
          const SizedBox(height: ThalabSpacing.sm),
          Text(
            l.musicRadioQueueCount(_queue.tracks.length, _queue.eligibleCount),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: ThalabPalette.accent(context),
            ),
          ),
          const SizedBox(height: ThalabSpacing.sm),
          Text(
            l.musicRadioShuffleHonesty,
            style: TextStyle(
              fontSize: 11.5,
              color: ThalabPalette.muted(context),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls(
    BuildContext context,
    AppLocalizations l,
    List<ThalabAudioTrack> shown,
  ) {
    return Wrap(
      spacing: ThalabSpacing.md,
      runSpacing: ThalabSpacing.md,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: ThalabPalette.accent(context),
            foregroundColor: ThalabPalette.onAccent(context),
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ThalabRadius.md),
            ),
          ),
          onPressed: shown.isEmpty ? null : () => widget.onPlay(shown, 0),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(
            l.musicRadioPlayQueue,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
        Semantics(
          toggled: _shuffle,
          label: l.musicRadioShuffle,
          child: FilterChip(
            avatar: Icon(
              Icons.shuffle_rounded,
              size: 16,
              color: _shuffle
                  ? ThalabPalette.onAccent(context)
                  : ThalabPalette.accent(context),
            ),
            label: Text(
              l.musicRadioShuffle,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: _shuffle ? ThalabPalette.onAccent(context) : null,
              ),
            ),
            showCheckmark: false,
            selected: _shuffle,
            selectedColor: ThalabPalette.accent(context),
            backgroundColor: Theme.of(context).cardColor,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (v) => setState(() {
              _shuffle = v;
              _queue = _generate();
            }),
          ),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            side: BorderSide(color: ThalabPalette.accent(context)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ThalabRadius.md),
            ),
          ),
          onPressed: _regenerate,
          icon: Icon(
            Icons.refresh_rounded,
            color: ThalabPalette.accentIcon(context),
          ),
          label: Text(
            l.musicRadioRegenerate,
            style: TextStyle(
              color: ThalabPalette.accent(context),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            side: BorderSide(color: ThalabPalette.accent(context)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ThalabRadius.md),
            ),
          ),
          // محطة فنان بلا فنان مختار قاعدة فارغة للأبد؛ بطاقة
          // القاعدة تقول «اختر فنانًا» فالحفظ معطّل حتى يختار.
          onPressed: (_mode == LibraryRadioMode.artist && _artist.isEmpty)
              ? null
              : _askSaveStation,
          icon: Icon(
            Icons.bookmark_add_rounded,
            color: ThalabPalette.accent(context),
          ),
          label: Text(
            l.musicRadioSaveStation,
            style: TextStyle(
              color: ThalabPalette.accent(context),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _stations(BuildContext context, AppLocalizations l) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.musicRadioSavedStations,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
        ),
        const SizedBox(height: ThalabSpacing.md),
        for (final station in widget.stations)
          Container(
            margin: const EdgeInsets.only(bottom: ThalabSpacing.md),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
              border: Border.all(
                color: dark
                    ? ThalabPalette.borderDark
                    : ThalabPalette.borderLight,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                minTileHeight: 56,
                leading: Icon(
                  Icons.radio_rounded,
                  color: ThalabPalette.accent(context),
                ),
                title: Text(
                  station.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  l.musicRadioStationRule(
                    station.param.isEmpty
                        ? _modeLabel(l, station.mode)
                        : '${_modeLabel(l, station.mode)}: ${station.param}',
                    station.shuffle
                        ? l.musicRadioOrderShuffled
                        : l.musicRadioOrderRule,
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: ThalabPalette.muted(context),
                  ),
                ),
                trailing: IconButton(
                  tooltip: l.musicRadioDeleteStation(station.name),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accentReadable(context),
                    ),
                  ),
                  onPressed: () async {
                    // محطة أنشأها المستخدم: حذفها بضغطة واحدة
                    // بلا تأكيد ولا تراجع كان يفقدها فورًا.
                    final messenger = ScaffoldMessenger.of(context);
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (dCtx) => AlertDialog(
                        title: Text(l.musicRadioDeleteStation(station.name)),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dCtx, false),
                            child: Text(l.commonCancel),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dCtx, true),
                            child: Text(l.commonDelete),
                          ),
                        ],
                      ),
                    );
                    if (ok != true || !mounted) return;
                    await widget.onDeleteStation(station.name);
                    if (!mounted) return;
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(l.musicRadioStationDeleted(station.name)),
                      ),
                    );
                  },
                ),
                onTap: () => setState(() {
                  _mode = station.mode;
                  _shuffle = station.shuffle;
                  _artist = station.param;
                  _queue = _generate();
                }),
              ),
            ),
          ),
      ],
    );
  }

  Widget _trackRow(
    BuildContext context,
    AppLocalizations l,
    List<ThalabAudioTrack> shown,
    int index,
  ) {
    final t = shown[index];
    final title = widget.titleOf(t);
    final reason = _reasonOf(l, t);
    final isFav = widget.favorites.contains(t.id);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = t.sourceType == 'recording'
        ? <Color>[
            ThalabPalette.accent(context),
            ThalabPalette.accentSecondary(context),
          ]
        : audioCoverColors(t.coverSeed);
    final dur = t.durationSeconds > 0 ? fmtClockSeconds(t.durationSeconds) : '';
    return Semantics(
      button: true,
      label: l.musicRadioTrackSemantics(title, reason),
      child: InkWell(
        borderRadius: BorderRadius.circular(ThalabRadius.lg),
        onTap: () => widget.onPlay(shown, index),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(ThalabRadius.lg),
            border: Border.all(
              color: dark
                  ? ThalabPalette.borderDark
                  : ThalabPalette.borderLight,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ExcludeSemantics(
                  child: Center(
                    child: t.sourceType == 'recording'
                        ? const Icon(
                            Icons.mic_rounded,
                            color: ThalabPalette.ivory,
                          )
                        : Text(
                            t.coverInitial,
                            style: const TextStyle(
                              color: ThalabPalette.ivory,
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: ThalabSpacing.xl),
              Expanded(
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${t.metadataLine}${dur.isEmpty ? '' : ' • $dur'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reason,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: ThalabPalette.accent(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: isFav
                    ? l.musicRadioFavRemove(title)
                    : l.musicRadioFavAdd(title),
                icon: Icon(
                  isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 22,
                  color: isFav
                      ? ThalabPalette.readable(
                          context,
                          ThalabPalette.accentReadable(context),
                        )
                      : ThalabPalette.muted(context),
                ),
                onPressed: () => widget.onToggleFavorite(t.id),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
