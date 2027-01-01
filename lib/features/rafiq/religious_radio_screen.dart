import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/design/thalab_design.dart';
import '../../core/transitions.dart';
import 'religious_radio_data.dart';
import 'religious_radio_library.dart';
import 'religious_radio_player.dart';

class ReligiousRadioScreen extends StatefulWidget {
  const ReligiousRadioScreen({this.initialStations, super.key});

  final List<RadioStation>? initialStations;

  @override
  State<ReligiousRadioScreen> createState() => _ReligiousRadioScreenState();
}

String religiousRadioHomeTitle(BuildContext context) =>
    _RadioCopy(Localizations.localeOf(context).languageCode).title;

String religiousRadioHomeSubtitle(BuildContext context) =>
    _RadioCopy(Localizations.localeOf(context).languageCode).homeSubtitle;

class _ReligiousRadioScreenState extends State<ReligiousRadioScreen>
    with SingleTickerProviderStateMixin {
  final _library = ReligiousRadioLibrary.instance;
  final _search = TextEditingController();
  late final TabController _tabs = TabController(length: 4, vsync: this);
  List<RadioStation> _stations = const [];
  RadioCategory? _category;
  String _query = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialStations case final stations?) {
      _stations = stations;
    } else {
      _stations = _library.stations;
      _library.addListener(_onLibraryChanged);
      unawaited(_library.load());
    }
  }

  @override
  void dispose() {
    _library.removeListener(_onLibraryChanged);
    _search.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _onLibraryChanged() {
    if (!mounted || widget.initialStations != null) return;
    setState(() => _stations = _library.stations);
  }

  @override
  Widget build(BuildContext context) {
    final copy = _RadioCopy(Localizations.localeOf(context).languageCode);
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.title),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: [
            Tab(text: copy.stations),
            Tab(text: copy.schedule),
            Tab(text: copy.bundles),
            Tab(text: copy.saved),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _stationsTab(context, copy),
          _scheduleTab(context, copy),
          _bundlesTab(context, copy),
          _savedTab(context, copy),
        ],
      ),
    );
  }

  Widget _stationsTab(BuildContext context, _RadioCopy copy) {
    final results = searchRadioStations(_stations, _query, category: _category);
    return ListView(
      key: const ValueKey('radio_tab_stations'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        if (_library.loadError != null && _stations.isNotEmpty)
          _emptyMessage(copy.catalogCached),
        if (_stations.isNotEmpty)
          ValueListenableBuilder<int>(
            valueListenable: ReligiousRadioPlayer.playbackRevision,
            builder: (context, _, _) {
              final current = ReligiousRadioPlayer.currentStation;
              final featured =
                  _stations
                      .where((station) => station.id == current?.id)
                      .firstOrNull ??
                  _stations.first;
              return _liveCard(context, copy, featured);
            },
          )
        else
          _catalogState(context, copy),
        const SizedBox(height: 18),
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: copy.search,
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: copy.clearSearch,
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(copy.all),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
              ),
              for (final category in RadioCategory.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(
                      radioCategoryLabel(category, arabic: copy.arabic),
                    ),
                    selected: _category == category,
                    onSelected: (_) => setState(
                      () => _category = _category == category ? null : category,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        if (results.isEmpty && _stations.isNotEmpty)
          _emptyMessage(copy.noResults)
        else
          for (final station in results)
            _StationCard(
              station: station,
              favorite: _library.favoriteIds.contains(station.id),
              copy: copy,
              onOpen: () => _openPlayer(context, station),
              onFavorite: () => unawaited(_library.toggleFavorite(station)),
            ),
        const SizedBox(height: 14),
        _sourceSection(context, copy),
      ],
    );
  }

  Widget _catalogState(BuildContext context, _RadioCopy copy) {
    final error = widget.initialStations == null && _library.loadError != null;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(context),
      child: Column(
        children: [
          Icon(
            error ? Icons.wifi_off_rounded : Icons.radio_rounded,
            size: 36,
            color: ThalabPalette.accentReadable(context),
          ),
          const SizedBox(height: 8),
          Text(
            error ? copy.catalogUnavailable : copy.noStations,
            textAlign: TextAlign.center,
          ),
          if (error)
            TextButton.icon(
              onPressed: () => unawaited(_library.retry()),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(copy.retry),
            )
          else if (_library.loading)
            const Padding(
              padding: EdgeInsets.all(10),
              child: CircularProgressIndicator(),
            ),
        ],
      ),
    );
  }

  Widget _liveCard(
    BuildContext context,
    _RadioCopy copy,
    RadioStation station,
  ) {
    final isPlaying = ReligiousRadioPlayer.isPlayingStation(station);
    return Semantics(
      button: true,
      label: '${copy.live} · ${station.name}',
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => _openPlayer(context, station),
        child: Container(
          decoration: _cardDecoration(
            context,
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [
                ThalabPalette.card(context),
                ThalabPalette.accent(context).withValues(alpha: .12),
              ],
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              RadioArtwork(station: station, size: 76),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const _LiveDot(),
                        const SizedBox(width: 7),
                        Text(
                          copy.live,
                          style: TextStyle(
                            color: ThalabPalette.accentReadable(context),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      station.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    Text(
                      '${copy.country(station.country)} · ${radioCategoryLabel(station.category, arabic: copy.arabic)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ThalabPalette.muted(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                tooltip: isPlaying ? copy.pause : copy.play,
                onPressed: () =>
                    unawaited(ReligiousRadioPlayer.toggleStation(station)),
                icon: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scheduleTab(BuildContext context, _RadioCopy copy) {
    final schedules = _stations
        .map(
          (station) => (
            station,
            (publishedRadioSchedules[station.id] ?? const <RadioProgram>[])
                .toList()
              ..sort(
                (a, b) => a.weekday != b.weekday
                    ? a.weekday.compareTo(b.weekday)
                    : a.startMinute.compareTo(b.startMinute),
              ),
          ),
        )
        .toList(growable: false);
    return ListView(
      key: const ValueKey('radio_tab_schedule'),
      padding: const EdgeInsets.all(16),
      children: [
        for (final (station, programs) in schedules)
          Card(
            color: ThalabPalette.card(context),
            child: ExpansionTile(
              leading: RadioArtwork(station: station, size: 48),
              title: Text(
                station.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                programs.isEmpty
                    ? copy.continuousBroadcast
                    : copy.weeklyPrograms(programs.length),
              ),
              children: [
                if (programs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(copy.noPublishedSchedule),
                  )
                else ...[
                  ..._programTiles(context, station, programs, copy),
                ],
              ],
            ),
          ),
        if (_stations.isEmpty) _catalogState(context, copy),
        const SizedBox(height: 12),
        _sourceSection(context, copy),
      ],
    );
  }

  Widget _bundlesTab(BuildContext context, _RadioCopy copy) {
    final bundles = radioBundles(_stations);
    return ListView(
      key: const ValueKey('radio_tab_bundles'),
      padding: const EdgeInsets.all(16),
      children: [
        for (final bundle in bundles)
          _BundleCard(
            bundle: bundle,
            stations: _stations,
            copy: copy,
            onOpen: () => _openBundle(context, bundle, copy),
            onPlay: bundle.featuredStationId == null
                ? null
                : () {
                    final station =
                        _library.stationById(bundle.featuredStationId!) ??
                        _stations
                            .where(
                              (item) => item.id == bundle.featuredStationId,
                            )
                            .firstOrNull;
                    if (station != null) {
                      _openPlayer(context, station, startPlayback: true);
                    }
                  },
          ),
        if (_stations.isEmpty) _catalogState(context, copy),
        _sourceSection(context, copy),
      ],
    );
  }

  Widget _savedTab(BuildContext context, _RadioCopy copy) {
    return AnimatedBuilder(
      animation: _library,
      builder: (context, _) => ListView(
        key: const ValueKey('radio_tab_saved'),
        padding: const EdgeInsets.all(16),
        children: [
          _sectionTitle(context, copy.favorites),
          if (_library.favorites.isEmpty)
            _emptyMessage(copy.noFavorites)
          else
            for (final station in _library.favorites)
              _StationCard(
                station: station,
                favorite: true,
                copy: copy,
                onOpen: () => _openPlayer(context, station),
                onFavorite: () => unawaited(_library.removeFavorite(station)),
                onRemove: () => unawaited(_library.removeFavorite(station)),
              ),
          _sectionTitle(context, copy.recent),
          if (_library.recentlyPlayed.isEmpty)
            _emptyMessage(copy.noRecent)
          else
            for (final station in _library.recentlyPlayed)
              _StationCard(
                station: station,
                favorite: _library.favoriteIds.contains(station.id),
                copy: copy,
                onOpen: () => _openPlayer(context, station),
                onFavorite: () => unawaited(_library.toggleFavorite(station)),
                onRemove: () => unawaited(_library.removeRecent(station)),
              ),
          _sectionTitle(context, copy.reminders),
          if (_library.savedProgramReminders.isEmpty)
            _emptyMessage(copy.noReminders)
          else
            for (final key in _library.savedProgramReminders)
              ListTile(
                title: Text(key.split('|').last),
                trailing: IconButton(
                  tooltip: copy.remove,
                  onPressed: () =>
                      unawaited(_library.removeProgramReminder(key)),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ),
          _sourceSection(context, copy),
        ],
      ),
    );
  }

  Widget _sourceSection(BuildContext context, _RadioCopy copy) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(copy.sourcesRights),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(radioCatalogSource),
          subtitle: Text(radioCatalogEndpoint),
          onTap: () => _openUrl(context, 'https://www.mp3quran.net/'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(copy.rights),
          subtitle: Text(radioCatalogRightsUrl),
          onTap: () => _openUrl(context, radioCatalogRightsUrl),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(copy.excludedSources),
          subtitle: Text(copy.exclusionNote),
        ),
        for (final (nameAr, nameEn, url) in [
          (
            'إذاعة القرآن الكريم من القاهرة',
            'Egyptian Quran Radio (Cairo)',
            'https://misrquran.gov.eg/',
          ),
          (
            'إذاعة القرآن الكريم (السعودية)',
            'Saudi Quran Radio',
            'https://sbctv.sba.sa/Channel-%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9-%D8%A7%D9%84%D9%82%D8%B1%D8%A7%D9%86-%D8%A7%D9%84%D9%83%D8%B1%D9%8A%D9%85-6',
          ),
          (
            'إذاعة نداء الإسلام',
            'Nidaa Al Islam',
            'https://aloula.sba.sa/live/nidaalislamadio',
          ),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(copy.arabic ? nameAr : nameEn),
            subtitle: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => _openUrl(context, url),
          ),
      ],
    );
  }

  Future<void> _openBundle(
    BuildContext context,
    RadioBundle bundle,
    _RadioCopy copy,
  ) async {
    final members = _stations
        .where((station) => bundle.stationIds.contains(station.id))
        .toList(growable: false);
    await Navigator.of(context).push(
      ThalabPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text(copy.arabic ? bundle.nameAr : bundle.nameEn),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                copy.arabic ? bundle.descriptionAr : bundle.descriptionEn,
                style: TextStyle(color: ThalabPalette.muted(context)),
              ),
              const SizedBox(height: 14),
              if (members.isEmpty)
                _emptyMessage(copy.bundleEmpty)
              else
                for (final station in members)
                  _StationCard(
                    station: station,
                    favorite: _library.favoriteIds.contains(station.id),
                    copy: copy,
                    onOpen: () => _openPlayer(context, station),
                    onFavorite: () =>
                        unawaited(_library.toggleFavorite(station)),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _programTile(
    BuildContext context,
    RadioStation station,
    RadioProgram program,
    _RadioCopy copy, {
    required bool isNow,
    required bool isNext,
  }) {
    final key =
        '${program.stationId}|${program.weekday}|${program.startMinute}|${program.title}';
    final saved = _library.savedProgramReminders.contains(key);
    return ListTile(
      selected: isNow,
      selectedTileColor: ThalabPalette.accent(context).withValues(alpha: .08),
      leading: isNow
          ? Icon(
              Icons.play_circle_fill_rounded,
              color: ThalabPalette.accent(context),
            )
          : isNext
          ? Icon(
              Icons.upcoming_rounded,
              color: ThalabPalette.accentReadable(context),
            )
          : null,
      title: Text(program.title),
      subtitle: Text(
        '${isNow
            ? '${copy.now} · '
            : isNext
            ? '${copy.next} · '
            : ''}${copy.weekday(program.weekday)} · ${_formatMinute(program.startMinute)}–${_formatMinute(program.endMinute)}',
      ),
      onTap: () => _openUrl(context, program.sourceUrl),
      trailing: IconButton(
        tooltip: copy.remind,
        onPressed: () => unawaited(
          _library.toggleProgramReminder(
            key: key,
            program: program,
            notificationTitle: copy.reminderNotificationTitle,
            notificationBody: copy.reminderNotificationBody(
              station.name,
              program.title,
            ),
            notificationChannel: copy.reminderNotificationChannel,
          ),
        ),
        icon: Icon(
          saved
              ? Icons.notifications_active_outlined
              : Icons.notifications_none_rounded,
        ),
      ),
    );
  }

  List<Widget> _programTiles(
    BuildContext context,
    RadioStation station,
    List<RadioProgram> programs,
    _RadioCopy copy,
  ) {
    final nowNext = radioNowNext(programs, DateTime.now());
    return [
      for (final program in programs)
        _programTile(
          context,
          station,
          program,
          copy,
          isNow: identical(nowNext.now, program),
          isNext: identical(nowNext.next, program),
        ),
    ];
  }

  Future<void> _openPlayer(
    BuildContext context,
    RadioStation station, {
    bool startPlayback = false,
  }) async {
    if (!context.mounted) return;
    await Navigator.of(context).push(
      ThalabPageRoute<void>(
        builder: (_) => ReligiousRadioPlayer(
          station: station,
          stations: _stations,
          autoplay: startPlayback,
        ),
      ),
    );
  }

  Future<void> _openUrl(BuildContext context, String url) async {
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
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    final copy = _RadioCopy(Localizations.localeOf(context).languageCode);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(copy.linkCopied)));
  }

  Widget _emptyMessage(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Text(text, textAlign: TextAlign.center),
  );

  Widget _sectionTitle(BuildContext context, String text) => Padding(
    padding: const EdgeInsetsDirectional.only(top: 18, bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w900),
    ),
  );

  BoxDecoration _cardDecoration(BuildContext context, {Gradient? gradient}) =>
      BoxDecoration(
        color: gradient == null ? ThalabPalette.card(context) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ThalabPalette.border(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      );
}

class _StationCard extends StatelessWidget {
  const _StationCard({
    required this.station,
    required this.favorite,
    required this.copy,
    required this.onOpen,
    required this.onFavorite,
    this.onRemove,
  });

  final RadioStation station;
  final bool favorite;
  final _RadioCopy copy;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Dismissible(
    key: ValueKey('${station.id}-${onRemove != null}'),
    direction: onRemove == null
        ? DismissDirection.none
        : DismissDirection.endToStart,
    onDismissed: onRemove == null ? null : (_) => onRemove!(),
    background: Container(
      alignment: AlignmentDirectional.centerEnd,
      padding: const EdgeInsetsDirectional.only(end: 20),
      color: ThalabPalette.ember,
      child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
    ),
    child: Card(
      color: ThalabPalette.card(context),
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: ListTile(
        minVerticalPadding: 10,
        leading: RadioArtwork(station: station, size: 56),
        title: Text(
          station.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          '${radioCategoryLabel(station.category, arabic: copy.arabic)} · ${copy.country(station.country)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          tooltip: copy.favorite,
          onPressed: onFavorite,
          icon: Icon(
            favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: favorite ? ThalabPalette.ember : null,
          ),
        ),
        onTap: onOpen,
      ),
    ),
  );
}

class _BundleCard extends StatelessWidget {
  const _BundleCard({
    required this.bundle,
    required this.stations,
    required this.copy,
    required this.onOpen,
    required this.onPlay,
  });

  final RadioBundle bundle;
  final List<RadioStation> stations;
  final _RadioCopy copy;
  final VoidCallback onOpen;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final members = stations
        .where((station) => bundle.stationIds.contains(station.id))
        .length;
    return Card(
      color: ThalabPalette.card(context),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        minVerticalPadding: 12,
        leading: RadioArtwork(artworkKey: bundle.artworkKey, size: 58),
        title: Text(copy.arabic ? bundle.nameAr : bundle.nameEn),
        subtitle: Text(
          '${copy.arabic ? bundle.descriptionAr : bundle.descriptionEn}\n${copy.stationCount(members)}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: IconButton(
          tooltip: copy.play,
          onPressed: onPlay,
          icon: const Icon(Icons.play_circle_fill_rounded),
        ),
        onTap: onOpen,
      ),
    );
  }
}

String _formatMinute(int minute) {
  final hour = minute ~/ 60;
  final minutes = minute % 60;
  return '${hour.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}';
}

class _RadioCopy {
  _RadioCopy(String language) : arabic = language == 'ar';
  final bool arabic;
  String get title => arabic ? 'الإذاعة الدينية' : 'Religious radio';
  String get homeSubtitle => arabic
      ? 'محطات قرآنية وأذكار مباشرة'
      : 'Live Quran and remembrance stations';
  String get stations => arabic ? 'المحطات' : 'Stations';
  String get schedule => arabic ? 'الجدول' : 'Schedule';
  String get bundles => arabic ? 'الباقات' : 'Bundles';
  String get saved => arabic ? 'المحفوظة' : 'Saved';
  String get live => arabic ? 'مباشر' : 'LIVE';
  String get play => arabic ? 'تشغيل' : 'Play';
  String get pause => arabic ? 'إيقاف مؤقت' : 'Pause';
  String get now => arabic ? 'الآن' : 'Now';
  String get next => arabic ? 'التالي' : 'Next';
  String get favorite => arabic ? 'المفضلة' : 'Favorite';
  String get search => arabic
      ? 'ابحث عن محطة أو تصنيف أو بلد'
      : 'Search stations, categories, or countries';
  String get clearSearch => arabic ? 'مسح البحث' : 'Clear search';
  String get all => arabic ? 'الكل' : 'All';
  String get noResults =>
      arabic ? 'لا توجد محطات مطابقة للبحث.' : 'No stations match your search.';
  String get noStations => arabic
      ? 'لا توجد محطات منشورة حاليًا.'
      : 'No stations are currently published.';
  String get catalogUnavailable => arabic
      ? 'تعذر تحميل كتالوج المحطات. تحقق من الاتصال بالإنترنت.'
      : 'The station catalog could not be loaded. Check your internet connection.';
  String get catalogCached => arabic
      ? 'تعذر تحديث الكتالوج؛ تعرض المحطات المحفوظة محليًا.'
      : 'Catalog refresh failed; showing stations cached on this device.';
  String get retry => arabic ? 'إعادة المحاولة' : 'Retry';
  String get continuousBroadcast =>
      arabic ? 'بث متواصل' : 'Continuous broadcast';
  String get noPublishedSchedule => arabic
      ? 'لا يتوفر جدول منشور لهذه المحطة.'
      : 'No published schedule is available for this station.';
  String get remind => arabic ? 'تذكير بالبرنامج' : 'Remind me';
  String get reminderNotificationTitle =>
      arabic ? 'تذكير ببرنامج إذاعي' : 'Radio program reminder';
  String get reminderNotificationChannel =>
      arabic ? 'تذكيرات برامج الإذاعة' : 'Radio program reminders';
  String reminderNotificationBody(String station, String program) =>
      arabic ? '$program · $station' : '$program · $station';
  String get favorites => arabic ? 'المفضلة' : 'Favorites';
  String get recent => arabic ? 'استُمعت مؤخرًا' : 'Recently played';
  String get reminders => arabic ? 'تذكيرات البرامج' : 'Program reminders';
  String get noFavorites =>
      arabic ? 'لم تحفظ محطات في المفضلة بعد.' : 'No favorite stations yet.';
  String get noRecent => arabic
      ? 'ستظهر هنا المحطات التي تستمع إليها.'
      : 'Stations you play will appear here.';
  String get noReminders =>
      arabic ? 'لا توجد تذكيرات محفوظة.' : 'No saved program reminders.';
  String get remove => arabic ? 'إزالة' : 'Remove';
  String get sourcesRights => arabic ? 'المصادر والحقوق' : 'Sources & rights';
  String get rights => arabic ? 'بيان الحقوق' : 'Rights statement';
  String get excludedSources => arabic
      ? 'محطات مستبعدة حتى التحقق'
      : 'Stations excluded pending verification';
  String get exclusionNote => arabic
      ? 'إذاعة القرآن الكريم من القاهرة، إذاعة القرآن الكريم (السعودية)، وإذاعة نداء الإسلام: لم يُتح التحقق المباشر من روابط البث في هذه البيئة؛ لم تُضف روابط غير مؤكدة.'
      : 'Cairo Quran Radio, Saudi Quran Radio, and Nidaa Al Islam: their stream URLs could not be live-verified in this environment, so unverified URLs were not added.';
  String get bundleEmpty => arabic
      ? 'لا توجد محطات من هذه الفئة في الكتالوج.'
      : 'No stations in this category are in the catalog.';
  String get linkCopied => arabic
      ? 'تعذر فتح الرابط؛ نُسخ إلى الحافظة.'
      : 'Could not open the link; it was copied to the clipboard.';
  String stationCount(int count) => arabic ? '$count محطة' : '$count stations';
  String country(String value) =>
      value == 'غير محدد' && !arabic ? 'Unspecified' : value;
  String language(String value) =>
      value == 'العربية' && !arabic ? 'Arabic' : value;
  String stationDescription(RadioStation station) =>
      station.description == 'بث مباشر من كتالوج mp3quran الرسمي.' && !arabic
      ? 'Live stream from the official MP3Quran catalog.'
      : station.description;
  String weeklyPrograms(int count) => arabic
      ? '$count برنامج أسبوعي منشور'
      : '$count published weekly programs';
  String weekday(int value) => (arabic
      ? const [
          'الاثنين',
          'الثلاثاء',
          'الأربعاء',
          'الخميس',
          'الجمعة',
          'السبت',
          'الأحد',
        ]
      : const [
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
          'Sunday',
        ])[value - 1];
}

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
