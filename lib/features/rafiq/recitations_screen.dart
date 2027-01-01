// ركن التلاوات القرآنية كما اعتُمد في التصوّر: بطاقة تحت
// رمضان بنفس حجمها تفتح الركن، وداخله رئيسية هادئة وقرّاء
// وقارئ وسور ومشغّل مدمج صغير «الثعلب رفيق» ومفضلة وقوائم
// واستكمال وتنزيلات وبحث — كلها فوق RecitationsController.
import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:quran/quran.dart' as quran;

import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';
import 'quran_screen.dart';
import 'recitations_catalog.dart';
import 'recitations_controller.dart';
import 'recitations_tabs.dart';
import '../../core/transitions.dart';
import '../../core/verse_text_style.dart';

const _green = ThalabPalette.emberDeep;
const _greenDeep = ThalabPalette.recitationsNavy;
const _reciterColors = [
  ThalabPalette.recitationsNavy,
  ThalabPalette.orange,
  ThalabPalette.ember,
  ThalabPalette.goldDeep,
  ThalabPalette.recitationsNavyDark,
  ThalabPalette.clay,
  ThalabPalette.emberDeep,
  ThalabPalette.warmBrown,
  ThalabPalette.recitationsNavy,
];

String _surahName(BuildContext context, int surah) =>
    Localizations.localeOf(context).languageCode == 'ar'
    ? quran.getSurahNameArabic(surah)
    : quran.getSurahName(surah);

String _reciterName(BuildContext context, QuranReciter r) =>
    Localizations.localeOf(context).languageCode == 'ar' ? r.nameAr : r.nameEn;

String _clock(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

Future<void> _openPlayer(BuildContext context) {
  return Navigator.of(context)
      .push(ThalabPageRoute(builder: (_) => const RecitationsPlayerScreen()));
}

Future<void> _playAndOpen(
  BuildContext context,
  RecitationItem item, {
  List<RecitationItem>? queue,
  bool fullSurah = true,
}) async {
  unawaited(Haptics.selectionClick());
  // الضغط على سورة يعني تشغيلها كاملة متصلة افتراضيًا؛
  // آية بآية اختيار صريح من المشغّل فقط.
  unawaited(
    RecitationsController.instance.playItem(
      item,
      inQueue: queue,
      fullSurah: fullSurah,
    ),
  );
  await _openPlayer(context);
}

Future<void> _playCatalogAndOpen(
  BuildContext context,
  AudioCatalogItem item, {
  List<AudioCatalogItem>? queue,
}) async {
  final c = RecitationsController.instance;
  if (item.edition != null && item.surah != null) {
    final session = kMajlisSessions.where(
      (candidate) => candidate.edition == item.edition,
    );
    final queueItems = session.isEmpty
        ? null
        : session.first.surahs
              .map((surah) => RecitationItem(item.edition!, surah))
              .toList();
    unawaited(
      c.playItem(
        RecitationItem(item.edition!, item.surah!),
        inQueue: queueItems,
        fullSurah: true,
      ),
    );
  } else {
    unawaited(c.playRadio(item, inQueue: queue));
  }
  await _openPlayer(context);
}

class RecitationsScreen extends StatefulWidget {
  const RecitationsScreen({super.key});

  @override
  State<RecitationsScreen> createState() => _RecitationsScreenState();
}

class _RecitationsScreenState extends State<RecitationsScreen> {
  final _search = TextEditingController();
  String _query = '';
  bool _searchOpen = false;
  int _filter = 0; // الكل/المكية/المدنية/المنزّلة/المفضلة
  Set<String> _downloadedKeys = {};
  final _downloading = <String, double>{};

  @override
  void initState() {
    super.initState();
    unawaited(RecitationsController.instance.ensureLoaded());
    unawaited(_refreshDownloaded());
  }

  Future<void> _refreshDownloaded() async {
    try {
      final items = await RecitationsController.instance.downloadedItems();
      if (!mounted) return;
      setState(() => _downloadedKeys = items.map((i) => i.key).toSet());
    } catch (e) {
      // تعذّر قراءة المنزّلات لا يعطّل الركن؛ الفلتر يظهر فارغًا.
      ErrorLog.instance.record(
        'recitations: downloaded list failed',
        StackTrace.current,
        kind: 'recitations',
        where: 'recitations:downloaded-list',
        errorType: '${e.runtimeType}',
      );
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.recitationsTitle),
              Text(
                '${l10n.recitationsBrand} · ${l10n.recitationsRecitersCount}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              key: const Key('recitations_search_toggle'),
              tooltip: l10n.recitationsSearchHint,
              icon: Icon(
                _searchOpen ? Icons.close_rounded : Icons.search_rounded,
              ),
              onPressed: () => setState(() {
                _searchOpen = !_searchOpen;
                if (!_searchOpen) {
                  _query = '';
                  _search.clear();
                }
              }),
            ),
          ],
        ),
        body: AnimatedBuilder(
          animation: c,
          builder: (context, _) => Column(
            children: [
              if (c.resume != null)
                _resumeStrip(context, l10n, c)
              else if (c.catalogHistory.isNotEmpty &&
                  catalogItemById(c.catalogHistory.first) != null)
                _catalogResumeStrip(
                  context,
                  catalogItemById(c.catalogHistory.first)!,
                ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeInOut,
                child: _searchOpen
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: TextField(
                          key: const Key('recitations_unified_search'),
                          controller: _search,
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: l10n.recitationsSearchHint,
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: IconButton(
                              tooltip: arabic ? 'مسح البحث' : 'Clear search',
                              onPressed: () => setState(() {
                                _search.clear();
                                _query = '';
                                _searchOpen = false;
                              }),
                              icon: const Icon(Icons.close_rounded),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onChanged: (value) => setState(() {
                            _query = value;
                            if (value.trim().isEmpty) _searchOpen = false;
                          }),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              if (_query.trim().isEmpty)
                TabBar(
                  isScrollable: true,
                  tabs: [
                    Tab(text: arabic ? 'المرتل' : 'Murattal'),
                    Tab(text: arabic ? 'المجالس' : 'Majlis'),
                    Tab(text: arabic ? 'تواشيح' : 'Tawashih'),
                    Tab(text: arabic ? 'مكتبتي' : 'My Library'),
                  ],
                ),
              Expanded(
                child: _query.trim().isNotEmpty
                    ? ListView(
                        key: const Key('recitations_search_results'),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        children: _searchResults(context, l10n),
                      )
                    : TabBarView(
                        children: [
                          _murattalTab(context, l10n, c),
                          MajlisTab(
                            onPlay: (item) {
                              _playCatalogAndOpen(context, item);
                            },
                          ),
                          TawashihTab(
                            onPlay: (item) => _playCatalogAndOpen(
                              context,
                              item,
                              queue: kTawashihRadios,
                            ),
                          ),
                          RecitationsLibraryTab(
                            onPlayRecitation: (item) =>
                                _playAndOpen(context, item),
                            onPlayCatalog: (item) =>
                                _playCatalogAndOpen(context, item),
                          ),
                        ],
                      ),
              ),
              if (c.hasCurrent) _miniPlayer(context, l10n, c),
            ],
          ),
        ),
      ),
    );
  }

  Widget _murattalTab(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    children: [
      if (c.resume != null) const SizedBox(height: 3),
      _wirdRow(context, l10n, c),
      _section(
        context,
        l10n.recitationsReciters,
        action: l10n.recitationsAllReciters,
        onAction: () =>
            Navigator.of(context)
                .push(ThalabPageRoute(builder: (_) => const _RecitersScreen())),
      ),
      _reciterRail(context, c),
      const SizedBox(height: 10),
      _filters(context, l10n),
      const SizedBox(height: 10),
      _surahRows(context, l10n, c),
      const SizedBox(height: 14),
      Text(
        l10n.recitationsSourceNote,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 12,
          height: 1.6,
        ),
      ),
    ],
  );

  List<Widget> _searchResults(BuildContext context, AppLocalizations l10n) {
    final reciters = searchReciters(_query);
    final surahs = searchSurahs(_query);
    final catalog = groupedAudioSearch(_query);
    final majlis = catalog['majlis'] ?? const <AudioCatalogItem>[];
    final tawashih = catalog['tawashih'] ?? const <AudioCatalogItem>[];
    final performers = searchTawashihPerformers(_query);
    if (reciters.isEmpty &&
        surahs.isEmpty &&
        majlis.isEmpty &&
        tawashih.isEmpty &&
        performers.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.recitationsNoResults, textAlign: TextAlign.center),
        ),
      ];
    }
    return [
      if (reciters.isNotEmpty) _section(context, l10n.recitationsReciters),
      for (final r in reciters)
        _reciterRow(context, r, kQuranReciters.indexOf(r)),
      if (surahs.isNotEmpty) _section(context, l10n.recitationsSurahs),
      for (final s in surahs.take(20)) _surahRow(context, s),
      if (majlis.isNotEmpty)
        _section(
          context,
          Localizations.localeOf(context).languageCode == 'ar'
              ? 'المجالس'
              : 'Majlis',
        ),
      for (final item in majlis.take(30))
        Card(
          margin: const EdgeInsets.symmetric(vertical: 3),
          child: ListTile(
            leading: CatalogArtwork(
              title: item.performer,
              asset: item.artworkAsset,
            ),
            title: Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? item.title
                  : item.titleEn ?? item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? item.performer
                  : item.reciter,
            ),
            trailing: const Icon(Icons.play_arrow_rounded),
            onTap: () => _playCatalogAndOpen(context, item),
          ),
        ),
      if (tawashih.isNotEmpty)
        _section(
          context,
          Localizations.localeOf(context).languageCode == 'ar'
              ? 'تواشيح'
              : 'Tawashih',
        ),
      for (final item in tawashih)
        Card(
          margin: const EdgeInsets.symmetric(vertical: 3),
          child: ListTile(
            leading: CatalogArtwork(
              title: Localizations.localeOf(context).languageCode == 'ar'
                  ? item.title
                  : item.titleEn ?? item.title,
            ),
            title: Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? item.title
                  : item.titleEn ?? item.title,
            ),
            subtitle: Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? '${item.performer} · بث مباشر'
                  : 'Live radio · ${item.source}',
            ),
            trailing: const Icon(Icons.play_arrow_rounded),
            onTap: () =>
                _playCatalogAndOpen(context, item, queue: kTawashihRadios),
          ),
        ),
      if (performers.isNotEmpty)
        _section(
          context,
          Localizations.localeOf(context).languageCode == 'ar'
              ? 'المنشدون'
              : 'Performers',
        ),
      for (final performer in performers)
        ListTile(
          leading: CatalogArtwork(
            title: Localizations.localeOf(context).languageCode == 'ar'
                ? performer.$1
                : performer.$2,
          ),
          title: Text(
            Localizations.localeOf(context).languageCode == 'ar'
                ? performer.$1
                : performer.$2,
          ),
          subtitle: Text(
            Localizations.localeOf(context).languageCode == 'ar'
                ? 'لم يُعثر على تسجيل منفرد موثق'
                : 'No verified individual recording found',
          ),
        ),
    ];
  }

  /// شريط استكمال نحيف بضغطة واحدة كما في التصوّر المدمج.
  Widget _resumeStrip(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) {
    final resume = c.resume!;
    final total = quran.getVerseCount(resume.item.surah);
    final fraction = total == 0 ? 0.0 : (resume.verse / total).clamp(0.0, 1.0);
    final position = c.current == resume.item
        ? c.player.position
        : Duration(seconds: resume.positionSeconds);
    final duration = c.current == resume.item
        ? (c.player.duration ?? Duration.zero)
        : Duration.zero;
    final remaining = duration > position ? duration - position : Duration.zero;
    return Container(
      key: const Key('recitations_continue_resume'),
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: ThalabPalette.recitationsNavy,
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          unawaited(c.playResume());
          await _openPlayer(context);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              _reciterAvatar(context, resume.item.reciter, size: 46),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${l10n.recitationsContinue}: ${_surahName(context, resume.item.surah)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${_reciterName(context, resume.item.reciter)} · ${l10n.recitationsVerseOf('${resume.verse}', '$total')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${_clock(position)} · −${duration > Duration.zero ? _clock(remaining) : '--:--'}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 4,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation(
                          ThalabPalette.orange,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                tooltip: l10n.recitationsContinue,
                style: IconButton.styleFrom(
                  backgroundColor: ThalabPalette.orange,
                  foregroundColor: ThalabPalette.ink,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () async {
                  unawaited(c.playResume());
                  await _openPlayer(context);
                },
                icon: const Icon(Icons.play_arrow_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _catalogResumeStrip(BuildContext context, AudioCatalogItem item) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Container(
      key: const Key('recitations_continue_catalog'),
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: ThalabPalette.recitationsNavy,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CatalogArtwork(
            title: item.performer,
            asset: item.artworkAsset,
            size: 46,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  arabic ? 'أكمل الاستماع' : 'Continue listening',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${arabic ? item.title : item.titleEn ?? item.title} · '
                  '${arabic ? 'بث حي · لا يتوفر موضع محفوظ' : 'Live stream · no saved position'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton.filled(
            tooltip: arabic ? 'استئناف' : 'Resume',
            style: IconButton.styleFrom(
              backgroundColor: ThalabPalette.orange,
              foregroundColor: ThalabPalette.ink,
              minimumSize: const Size(48, 48),
            ),
            onPressed: () async {
              await _playCatalogAndOpen(context, item);
            },
            icon: const Icon(Icons.play_arrow_rounded),
          ),
        ],
      ),
    );
  }

  Widget _wirdRow(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) {
    final surah = wirdSurahForWeekday(DateTime.now().weekday);
    final reciter = quranReciterByEdition(c.settings.reciterEdition);
    final item = RecitationItem(reciter.edition, surah);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 9),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.eco_rounded, size: 19, color: _green),
          const SizedBox(width: 9),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: l10n.recitationsWirdToday,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  TextSpan(
                    text:
                        ' · ${_surahName(context, surah)} · ${_reciterName(context, reciter)}',
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _greenDeep,
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            onPressed: () => _playAndOpen(context, item, queue: [item]),
            child: Text(l10n.recitationsListen),
          ),
        ],
      ),
    );
  }

  String _shortName(BuildContext context, QuranReciter r) {
    final words = _reciterName(context, r).split(' ');
    return words.length > 2
        ? words.sublist(words.length - 2).join(' ')
        : words.last;
  }

  Widget _reciterRail(BuildContext context, RecitationsController c) {
    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: kQuranReciters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final r = kQuranReciters[i];
          final selected = c.settings.reciterEdition == r.edition;
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => c.selectReciter(r.edition),
            onLongPress: () => Navigator.of(
              context,
            ).push(ThalabPageRoute(builder: (_) => _ReciterScreen(reciter: r))),
            child: SizedBox(
              width: 68,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color: selected ? _greenDeep : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: _avatar(context, r, i, size: 46),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _shortName(context, r),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                      color: selected
                          ? _green
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filters(BuildContext context, AppLocalizations l10n) {
    final labels = [
      l10n.recitationsFilterAll,
      l10n.recitationsMakki,
      l10n.recitationsMadani,
      '${l10n.recitationsDownloaded} ✓',
      '${l10n.recitationsFavorites} ♡',
    ];
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, i) => ChoiceChip(
          label: Text(labels[i]),
          selected: _filter == i,
          showCheckmark: false,
          onSelected: (_) => setState(() => _filter = i),
        ),
      ),
    );
  }

  List<int> _filteredSurahs(RecitationsController c) {
    final edition = c.settings.reciterEdition;
    return [
      for (var s = 1; s <= 114; s++)
        if (switch (_filter) {
          1 => quran.getPlaceOfRevelation(s) == 'Makkah',
          2 => quran.getPlaceOfRevelation(s) != 'Makkah',
          3 => _downloadedKeys.contains('$edition|$s'),
          4 => c.favItems.contains('$edition|$s'),
          _ => true,
        })
          s,
    ];
  }

  Widget _surahRows(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) {
    final surahs = _filteredSurahs(c);
    if (surahs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(l10n.recitationsNoResults, textAlign: TextAlign.center),
      );
    }
    final reciter = quranReciterByEdition(c.settings.reciterEdition);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < surahs.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 58),
            _compactSurahRow(context, l10n, c, reciter, surahs[i]),
          ],
        ],
      ),
    );
  }

  Widget _compactSurahRow(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
    QuranReciter reciter,
    int surah,
  ) {
    final item = RecitationItem(reciter.edition, surah);
    final makki = quran.getPlaceOfRevelation(surah) == 'Makkah';
    final playing = c.current == item && c.isPlaying;
    final downloaded = _downloadedKeys.contains(item.key);
    final progress = _downloading[item.key];
    return InkWell(
      onTap: () => _playAndOpen(
        context,
        item,
        queue: [
          for (var s = surah; s <= 114; s++) RecitationItem(reciter.edition, s),
        ],
      ),
      onLongPress: () => _chooseReciterForSurah(context, surah),
      child: Container(
        color: playing ? _green.withValues(alpha: 0.10) : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          children: [
            _numBadge(context, surah),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _surahName(context, surah),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${makki ? l10n.recitationsMakki : l10n.recitationsMadani} · ${l10n.recitationsVersesCount('${quran.getVerseCount(surah)}')} · ${_shortName(context, reciter)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (playing)
              const Icon(Icons.graphic_eq_rounded, color: _green, size: 20)
            else if (progress != null)
              SizedBox(
                width: 40,
                child: LinearProgressIndicator(value: progress),
              )
            else if (downloaded)
              Tooltip(
                message: l10n.recitationsDownloadedMark,
                child: const Icon(
                  Icons.download_done_rounded,
                  color: _green,
                  size: 20,
                ),
              )
            else
              IconButton(
                tooltip: l10n.recitationsDownload,
                icon: const Icon(Icons.download_rounded, size: 20),
                onPressed: () async {
                  setState(() => _downloading[item.key] = 0);
                  try {
                    await c.download(
                      item,
                      onProgress: (f) {
                        if (mounted) {
                          setState(() => _downloading[item.key] = f);
                        }
                      },
                    );
                  } catch (e) {
                    ErrorLog.instance.record(
                      'recitations: surah download failed',
                      StackTrace.current,
                      kind: 'recitations',
                      where: 'recitations:download-surah',
                      errorType: '${e.runtimeType}',
                    );
                    if (mounted && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.quranAudioPlayFailed)),
                      );
                    }
                  } finally {
                    if (mounted) {
                      setState(() => _downloading.remove(item.key));
                    }
                    await _refreshDownloaded();
                  }
                },
              ),
            IconButton(
              tooltip: l10n.recitationsFavorites,
              icon: Icon(
                c.favItems.contains(item.key)
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 20,
                color: c.favItems.contains(item.key)
                    ? const Color(0xFFC2410C)
                    : null,
              ),
              onPressed: () => c.toggleFavItem(item),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(
    BuildContext context,
    String title, {
    String? action,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    );
  }

  Widget _avatar(
    BuildContext context,
    QuranReciter r,
    int index, {
    double size = 44,
  }) => _reciterAvatar(context, r, size: size);

  Widget _reciterRow(BuildContext context, QuranReciter r, int index) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: _avatar(context, r, index),
        title: Text(
          _reciterName(context, r),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          '${l10n.recitationsMurattalHafs} · ${!r.hasFullSurahFile ? l10n.recitationsAyahOnly : l10n.recitationsAyahAndSurah}',
        ),
        trailing: IconButton(
          tooltip: l10n.recitationsFavorites,
          onPressed: () => c.toggleFavReciter(r.edition),
          icon: Icon(
            c.favReciters.contains(r.edition)
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: c.favReciters.contains(r.edition)
                ? const Color(0xFFC2410C)
                : null,
          ),
        ),
        onTap: () => Navigator.of(context)
            .push(ThalabPageRoute(builder: (_) => _ReciterScreen(reciter: r))),
      ),
    );
  }

  Widget _surahRow(BuildContext context, int surah) {
    final l10n = AppLocalizations.of(context);
    final makki = quran.getPlaceOfRevelation(surah) == 'Makkah';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: _numBadge(context, surah),
        title: Text(
          _surahName(context, surah),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          '${l10n.recitationsVersesCount('${quran.getVerseCount(surah)}')} · ${makki ? l10n.recitationsMakki : l10n.recitationsMadani} · ${l10n.recitationsRecitersCount}',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _chooseReciterForSurah(context, surah),
      ),
    );
  }

  Widget _itemTile(BuildContext context, RecitationItem item) {
    final c = RecitationsController.instance;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: _avatar(
          context,
          item.reciter,
          kQuranReciters.indexOf(item.reciter),
        ),
        title: Text(
          _surahName(context, item.surah),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          '${_reciterName(context, item.reciter)} · ${AppLocalizations.of(context).quranAudioModeSurah}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: AppLocalizations.of(context).recitationsFavorites,
              onPressed: () => c.toggleFavItem(item),
              icon: Icon(
                c.favItems.contains(item.key)
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: c.favItems.contains(item.key)
                    ? const Color(0xFFC2410C)
                    : null,
              ),
            ),
            IconButton(
              tooltip: AppLocalizations.of(context).quranAudioPlay,
              onPressed: () => _playAndOpen(context, item),
              icon: const Icon(Icons.play_arrow_rounded),
            ),
          ],
        ),
        onTap: () => _playAndOpen(context, item),
      ),
    );
  }
}

Widget _numBadge(BuildContext context, int n) {
  return Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: ThalabPalette.accent(context).withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(13),
    ),
    alignment: Alignment.center,
    child: Text(
      '$n',
      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
    ),
  );
}

/// صورة القارئ الحقيقية الموثقة، أو بديل حرفي آمن عند
/// تعذّر حقّ الصورة (الشاطري) أو فشل تحميل الأصل.
Widget _reciterAvatar(
  BuildContext context,
  QuranReciter r, {
  double size = 44,
}) {
  final index = kQuranReciters.indexOf(r);
  final letter = Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: _reciterColors[index % _reciterColors.length],
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    alignment: Alignment.center,
    child: Text(
      _reciterName(context, r).characters.first,
      style: TextStyle(
        color: Colors.white,
        fontSize: size * 0.42,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
  final asset = r.photoAsset;
  if (asset == null) return letter;
  return ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.32),
    child: Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => letter,
    ),
  );
}

Widget _numBadgeIcon(BuildContext context, IconData icon) {
  return Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: _green.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(13),
    ),
    alignment: Alignment.center,
    child: Icon(icon, color: _green, size: 20),
  );
}

Widget _miniPlayer(
  BuildContext context,
  AppLocalizations l10n,
  RecitationsController c,
) {
  final item = c.current;
  final radio = c.radioCurrent;
  return SafeArea(
    top: false,
    child: Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      decoration: BoxDecoration(
        color: _greenDeep,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StreamBuilder<Duration>(
            stream: c.player.positionStream,
            builder: (context, snap) {
              final duration = c.player.duration ?? Duration.zero;
              final fraction = duration.inMilliseconds == 0
                  ? 0.0
                  : ((snap.data ?? c.player.position).inMilliseconds /
                            duration.inMilliseconds)
                        .clamp(0.0, 1.0);
              return LinearProgressIndicator(
                value: fraction,
                minHeight: 3,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(ThalabPalette.orange),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                if (item != null)
                  _reciterAvatar(context, item.reciter, size: 40)
                else
                  CatalogArtwork(
                    title: radio?.performer ?? '',
                    asset: radio?.artworkAsset,
                    size: 40,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () => _openPlayer(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item == null
                              ? radio?.title ?? ''
                              : '${_surahName(context, item.surah)} · ${_reciterName(context, item.reciter)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          item == null
                              ? '${radio?.performer ?? ''} · ${radio?.source ?? ''}'
                              : '${l10n.recitationsVerseOf('${c.currentVerse}', '${quran.getVerseCount(item.surah)}')} · ${l10n.recitationsPlayingBackground}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton.filled(
                  tooltip: c.isPlaying
                      ? l10n.quranAudioPause
                      : l10n.quranAudioPlay,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _greenDeep,
                  ),
                  onPressed: c.togglePlay,
                  icon: Icon(
                    c.loadingSource
                        ? Icons.hourglass_top_rounded
                        : c.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                ),
                IconButton(
                  tooltip: l10n.recitationsUpNext,
                  color: Colors.white,
                  onPressed: () => _openPlayer(context),
                  icon: const Icon(Icons.keyboard_arrow_up_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _chooseReciterForSurah(BuildContext context, int surah) async {
  final l10n = AppLocalizations.of(context);
  final c = RecitationsController.instance;
  // فحص تنزيل كل قارئ يُنشأ مرة قبل الورقة: إنشاؤه داخل build
  // كان يعيد فحص القرص (وقناة نظام بلا كاش في dir()) لكل قارئ
  // مع أي إعادة بناء للورقة (GEN-18).
  final downloadedFutures = <String, Future<bool>>{
    for (final r in kQuranReciters)
      r.edition: c.isDownloaded(RecitationItem(r.edition, surah)),
  };
  final chosen = await showModalBottomSheet<QuranReciter>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                '${_surahName(context, surah)} · ${l10n.recitationsReciters}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            for (final r in kQuranReciters)
              ListTile(
                leading: _reciterAvatar(context, r),
                title: Text(
                  _reciterName(context, r),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${l10n.recitationsMurattalHafs} · ${r.hasFullSurahFile ? l10n.quranAudioModeSurah : l10n.quranAudioModeAyah}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FutureBuilder<bool>(
                      future: downloadedFutures[r.edition],
                      builder: (context, snap) => snap.data == true
                          ? const Icon(
                              Icons.download_done_rounded,
                              color: _green,
                              size: 19,
                            )
                          : const SizedBox(width: 19),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      c.settings.reciterEdition == r.edition
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: c.settings.reciterEdition == r.edition
                          ? _green
                          : null,
                    ),
                  ],
                ),
                onTap: () => Navigator.pop(context, r),
              ),
          ],
        ),
      ),
    ),
  );
  if (chosen != null && context.mounted) {
    await c.selectReciter(chosen.edition);
    if (context.mounted) {
      await _playAndOpen(context, RecitationItem(chosen.edition, surah));
    }
  }
}

class _RecitersScreen extends StatelessWidget {
  const _RecitersScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    final sorted = [...kQuranReciters]
      ..sort((a, b) => a.nameAr.compareTo(b.nameAr));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.recitationsLibrary)),
      body: AnimatedBuilder(
        animation: c,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              l10n.recitationsSortedNote,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            for (final r in sorted)
              _RecitationsScreenState()._reciterRow(
                context,
                r,
                kQuranReciters.indexOf(r),
              ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  l10n.recitationsPendingNote,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.6,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
            if (c.hasCurrent) _miniPlayer(context, l10n, c),
          ],
        ),
      ),
    );
  }
}

class _ReciterScreen extends StatefulWidget {
  final QuranReciter reciter;
  const _ReciterScreen({required this.reciter});

  @override
  State<_ReciterScreen> createState() => _ReciterScreenState();
}

class _ReciterScreenState extends State<_ReciterScreen> {
  Set<int> _downloaded = {};
  final _downloading = <int, double>{};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final items = await RecitationsController.instance.downloadedItems();
    if (!mounted) return;
    setState(
      () => _downloaded = items
          .where((i) => i.edition == widget.reciter.edition)
          .map((i) => i.surah)
          .toSet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    final r = widget.reciter;
    return Scaffold(
      appBar: AppBar(title: Text(_reciterName(context, r))),
      body: AnimatedBuilder(
        animation: c,
        builder: (context, _) => Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: ListTile(
                      leading: _reciterAvatar(context, r, size: 52),
                      title: Text(
                        _reciterName(context, r),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      subtitle: Text(
                        '${l10n.recitationsMurattalHafs} · ${l10n.recitationsSurahsAvailable}',
                      ),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          IconButton(
                            tooltip: l10n.recitationsFavorites,
                            onPressed: () => c.toggleFavReciter(r.edition),
                            icon: Icon(
                              c.favReciters.contains(r.edition)
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                            ),
                          ),
                          FilledButton(
                            onPressed: () => _playAndOpen(
                              context,
                              RecitationItem(r.edition, 1),
                              queue: [
                                for (var s = 1; s <= 114; s++)
                                  RecitationItem(r.edition, s),
                              ],
                            ),
                            child: Text(l10n.recitationsPlayAll),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var s = 1; s <= 114; s++)
                    _surahForReciter(context, l10n, c, s),
                ],
              ),
            ),
            if (c.hasCurrent) _miniPlayer(context, l10n, c),
          ],
        ),
      ),
    );
  }

  Widget _surahForReciter(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
    int surah,
  ) {
    final item = RecitationItem(widget.reciter.edition, surah);
    final makki = quran.getPlaceOfRevelation(surah) == 'Makkah';
    final progress = _downloading[surah];
    return Card(
      child: ListTile(
        leading: _numBadge(context, surah),
        title: Text(
          _surahName(context, surah),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          '${l10n.recitationsVersesCount('${quran.getVerseCount(surah)}')} · ${makki ? l10n.recitationsMakki : l10n.recitationsMadani} · ${widget.reciter.hasFullSurahFile ? l10n.quranAudioModeSurah : l10n.quranAudioModeAyah}',
        ),
        trailing: progress != null
            ? SizedBox(
                width: 48,
                child: LinearProgressIndicator(value: progress),
              )
            : _downloaded.contains(surah)
            ? TextButton(
                onPressed: () async {
                  await c.deleteDownload(item);
                  await _refresh();
                },
                child: Text(l10n.recitationsDownloadedMark),
              )
            : TextButton(
                onPressed: () async {
                  setState(() => _downloading[surah] = 0);
                  try {
                    await c.download(
                      item,
                      onProgress: (f) {
                        if (mounted) setState(() => _downloading[surah] = f);
                      },
                    );
                  } catch (e) {
                    ErrorLog.instance.record(
                      'recitations: surah download failed',
                      StackTrace.current,
                      kind: 'recitations',
                      where: 'recitations:download-surah',
                      errorType: '${e.runtimeType}',
                    );
                    if (mounted && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.quranAudioPlayFailed)),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _downloading.remove(surah));
                    await _refresh();
                  }
                },
                child: Text(l10n.recitationsDownload),
              ),
        onTap: () => _playAndOpen(
          context,
          item,
          queue: [
            for (var s = surah; s <= 114; s++)
              RecitationItem(widget.reciter.edition, s),
          ],
        ),
      ),
    );
  }
}

class _SurahsScreen extends StatefulWidget {
  const _SurahsScreen();

  @override
  State<_SurahsScreen> createState() => _SurahsScreenState();
}

class _SurahsScreenState extends State<_SurahsScreen> {
  String _query = '';
  int _totalBytes = 0;

  @override
  void initState() {
    super.initState();
    RecitationsController.instance.totalDownloadBytes().then((v) {
      if (mounted) setState(() => _totalBytes = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    final surahs = searchSurahs(_query);
    final size = _totalBytes >= 1024 * 1024
        ? '${(_totalBytes / (1024 * 1024)).toStringAsFixed(1)} ${l10n.quranAudioMegabyte}'
        : '${(_totalBytes / 1024).round()} ${l10n.quranAudioKilobyte}';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.recitationsSurahs)),
      body: AnimatedBuilder(
        animation: c,
        builder: (context, _) => Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    l10n.recitationsSurahsNote,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: InputDecoration(
                      hintText: l10n.recitationsSearchSurah,
                      prefixIcon: const Icon(Icons.search_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 12),
                  if (surahs.isEmpty) Text(l10n.recitationsNoResults),
                  for (final s in surahs)
                    _RecitationsScreenState()._surahRow(context, s),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        '${l10n.quranAudioCachedTotal(size)}\n${l10n.recitationsStorageNote}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.6,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (c.hasCurrent) _miniPlayer(context, l10n, c),
          ],
        ),
      ),
    );
  }
}

class _LibraryScreen extends StatefulWidget {
  @override
  State<_LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<_LibraryScreen> {
  List<RecitationItem> _downloaded = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final items = await RecitationsController.instance.downloadedItems();
    if (mounted) setState(() => _downloaded = items);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    return DefaultTabController(
      length: 3,
      initialIndex: 0,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.recitationsExplore),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.recitationsFavorites),
              Tab(text: l10n.recitationsPlaylists),
              Tab(text: l10n.recitationsDownloaded),
            ],
          ),
        ),
        body: AnimatedBuilder(
          animation: c,
          builder: (context, _) => Column(
            children: [
              Expanded(
                child: TabBarView(
                  children: [
                    _favorites(context, l10n, c),
                    _playlists(context, l10n, c),
                    _downloads(context, l10n, c),
                  ],
                ),
              ),
              if (c.hasCurrent) _miniPlayer(context, l10n, c),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(String text) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: Text(text)),
  );

  Widget _favorites(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) {
    final items = c.favItems
        .map(RecitationItem.fromKey)
        .whereType<RecitationItem>()
        .toList();
    if (c.favReciters.isEmpty && items.isEmpty) {
      return _empty(l10n.recitationsEmptyFavorites);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final edition in c.favReciters)
          _RecitationsScreenState()._reciterRow(
            context,
            quranReciterByEdition(edition),
            kQuranReciters.indexWhere((r) => r.edition == edition),
          ),
        for (final item in items)
          _RecitationsScreenState()._itemTile(context, item),
      ],
    );
  }

  Widget _playlists(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          onPressed: () => _createPlaylist(context, l10n, c),
          icon: const Icon(Icons.playlist_add_rounded),
          label: Text(l10n.recitationsNewPlaylist),
        ),
        const SizedBox(height: 12),
        if (c.playlists.isEmpty) _empty(l10n.recitationsEmptyPlaylists),
        for (final entry in c.playlists.entries)
          Card(
            child: ExpansionTile(
              title: Text(
                entry.key,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              subtitle: Text('${entry.value.length}'),
              trailing: Wrap(
                children: [
                  IconButton(
                    tooltip: l10n.recitationsPlayAll,
                    onPressed: entry.value.isEmpty
                        ? null
                        : () {
                            final items = c.playlistItems(entry.key);
                            _playAndOpen(context, items.first, queue: items);
                          },
                    icon: const Icon(Icons.play_arrow_rounded),
                  ),
                  IconButton(
                    tooltip: l10n.commonDelete,
                    onPressed: () => c.deletePlaylist(entry.key),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
              children: [
                for (var i = 0; i < entry.value.length; i++)
                  Builder(
                    builder: (context) {
                      final item = RecitationItem.fromKey(entry.value[i])!;
                      return ListTile(
                        title: Text(_surahName(context, item.surah)),
                        subtitle: Text(_reciterName(context, item.reciter)),
                        trailing: Wrap(
                          children: [
                            IconButton(
                              tooltip: l10n.commonMoveUp,
                              onPressed: i == 0
                                  ? null
                                  : () => c.moveInPlaylist(entry.key, i, -1),
                              icon: const Icon(Icons.arrow_upward_rounded),
                            ),
                            IconButton(
                              tooltip: l10n.commonMoveDown,
                              onPressed: i == entry.value.length - 1
                                  ? null
                                  : () => c.moveInPlaylist(entry.key, i, 1),
                              icon: const Icon(Icons.arrow_downward_rounded),
                            ),
                            IconButton(
                              tooltip: l10n.commonDelete,
                              onPressed: () =>
                                  c.toggleInPlaylist(entry.key, item),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        onTap: () => _playAndOpen(
                          context,
                          item,
                          queue: c.playlistItems(entry.key),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _createPlaylist(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.recitationsNewPlaylist),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.recitationsPlaylistName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    if (name != null) await c.createPlaylist(name);
  }

  Widget _downloads(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) {
    if (_downloaded.isEmpty) return _empty(l10n.recitationsEmptyDownloaded);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final item in _downloaded)
          Card(
            child: ListTile(
              leading: _numBadge(context, item.surah),
              title: Text(_surahName(context, item.surah)),
              subtitle: Text(_reciterName(context, item.reciter)),
              trailing: IconButton(
                tooltip: l10n.recitationsDeleteDownload,
                onPressed: () async {
                  await c.deleteDownload(item);
                  await _refresh();
                },
                icon: const Icon(Icons.delete_outline_rounded),
              ),
              onTap: () => _playAndOpen(context, item, queue: _downloaded),
            ),
          ),
      ],
    );
  }
}

class RecitationsPlayerScreen extends StatefulWidget {
  const RecitationsPlayerScreen({super.key});

  @override
  State<RecitationsPlayerScreen> createState() =>
      _RecitationsPlayerScreenState();
}

class _RecitationsPlayerScreenState extends State<RecitationsPlayerScreen> {
  bool _textMode = false;
  bool _autoScroll = false;
  double _fontSize = 27;
  final _verseKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recitationsTitle),
        actions: [
          IconButton(
            key: const Key('recitations_player_mode_toggle'),
            tooltip: _textMode
                ? l10n.recitationsImageMode
                : l10n.recitationsTextMode,
            onPressed: () => setState(() => _textMode = !_textMode),
            icon: Icon(
              _textMode ? Icons.image_outlined : Icons.text_fields_rounded,
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final radio = c.radioCurrent;
          if (radio != null) return _radioPlayer(context, l10n, c, radio);
          final item = c.current ?? c.resume?.item;
          if (item == null) {
            return Center(child: Text(l10n.recitationsEmptyFavorites));
          }
          final verse = c.current == null
              ? (c.resume?.verse ?? 1)
              : c.currentVerse;
          final total = quran.getVerseCount(item.surah);
          final ayahMode =
              c.settings.ayahMode || !item.reciter.hasFullSurahFile;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _playerCard(
                context,
                l10n,
                c,
                item,
                verse,
                total,
                textMode: _textMode,
                fontSize: _fontSize,
                autoScroll: _autoScroll,
                verseKey: _verseKey,
              ),
              if (_textMode) ...[
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(l10n.recitationsFontSize),
                        subtitle: Slider(
                          min: 20,
                          max: 42,
                          divisions: 11,
                          value: _fontSize,
                          onChanged: (value) =>
                              setState(() => _fontSize = value),
                        ),
                        trailing: Text('${_fontSize.round()}'),
                      ),
                      SwitchListTile(
                        title: Text(l10n.recitationsAutoScroll),
                        value: _autoScroll,
                        onChanged: (value) =>
                            setState(() => _autoScroll = value),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              // إعدادات التشغيل في بطاقة واحدة هادئة بصفوف
              // مسماة، بدل شرائح مبعثرة بلا عناوين تزحم الشاشة.
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        key: const Key('recitations_playback_mode'),
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: true,
                            enabled: item.reciter.hasFullSurahFile,
                            icon: const Icon(Icons.play_circle_fill_rounded),
                            label: Text(l10n.quranAudioModeSurah),
                          ),
                          ButtonSegment(
                            value: false,
                            enabled: item.reciter.mp3QuranCode != null,
                            icon: const Icon(
                              Icons.format_list_numbered_rounded,
                            ),
                            label: Text(l10n.quranAudioModeAyah),
                          ),
                        ],
                        selected: {!ayahMode},
                        onSelectionChanged: (selection) {
                          final fullSurah = selection.single;
                          if (c.current == null) {
                            unawaited(
                              c.saveSettings(
                                c.settings.copyWith(ayahMode: !fullSurah),
                              ),
                            );
                          } else {
                            unawaited(
                              c.playItem(
                                item,
                                inQueue: c.queue,
                                verse: fullSurah ? 1 : verse,
                                fullSurah: fullSurah,
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      _playerOptionRow(context, l10n.recitationsRangeComfort, [
                        for (final range in QuranAudioRange.values)
                          ChoiceChip(
                            label: Text(switch (range) {
                              QuranAudioRange.verse =>
                                l10n.quranAudioRangeVerse,
                              QuranAudioRange.page => l10n.quranAudioRangePage,
                              QuranAudioRange.surah =>
                                l10n.quranAudioRangeSurah,
                              QuranAudioRange.juz => l10n.quranAudioRangeJuz,
                            }),
                            selected: ayahMode && c.settings.range == range,
                            onSelected: (_) async {
                              await c.saveSettings(
                                c.settings.copyWith(
                                  range: range,
                                  ayahMode: true,
                                ),
                              );
                              if (c.current != null) {
                                await c.playItem(
                                  item,
                                  inQueue: c.queue,
                                  verse: verse,
                                  fullSurah: false,
                                );
                              }
                            },
                          ),
                      ]),
                      const SizedBox(height: 12),
                      _playerOptionRow(context, l10n.quranAudioSpeed, [
                        for (final speed in QuranAudioSettings.speeds)
                          ChoiceChip(
                            label: Text('$speed×'),
                            selected: c.settings.speed == speed,
                            onSelected: (_) => c.saveSettings(
                              c.settings.copyWith(speed: speed),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 12),
                      _playerOptionRow(context, l10n.quranAudioRepeat, [
                        for (final repeat in QuranAudioRepeat.values)
                          ChoiceChip(
                            label: Text(switch (repeat) {
                              QuranAudioRepeat.none =>
                                l10n.quranAudioRepeatNone,
                              QuranAudioRepeat.ayah =>
                                l10n.quranAudioRepeatAyah,
                              QuranAudioRepeat.surah =>
                                l10n.quranAudioRepeatSurah,
                            }),
                            selected: c.settings.repeat == repeat,
                            onSelected: (_) => c.saveSettings(
                              c.settings.copyWith(repeat: repeat),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 12),
                      Text(
                        Localizations.localeOf(context).languageCode == 'ar'
                            ? 'تكرار التشغيل'
                            : 'Playback repeat',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      SegmentedButton<CatalogRepeatMode>(
                        key: const Key('recitations_repeat_mode'),
                        segments: [
                          ButtonSegment(
                            value: CatalogRepeatMode.off,
                            label: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'ar'
                                  ? 'إيقاف'
                                  : 'Off',
                            ),
                          ),
                          ButtonSegment(
                            value: CatalogRepeatMode.one,
                            label: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'ar'
                                  ? 'واحد'
                                  : 'One',
                            ),
                          ),
                          ButtonSegment(
                            value: CatalogRepeatMode.all,
                            label: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'ar'
                                  ? 'الكل'
                                  : 'All',
                            ),
                          ),
                        ],
                        selected: {c.catalogRepeat},
                        onSelectionChanged: (value) =>
                            c.setCatalogRepeat(value.single),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _playerAction(
                              context,
                              icon: Icons.shuffle_rounded,
                              label: l10n.recitationsShuffle,
                              selected: c.shuffle,
                              onTap: () => c.setShuffle(!c.shuffle),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _playerAction(
                              context,
                              icon: Icons.bedtime_rounded,
                              label: c.sleepMinutesLeft > 0
                                  ? l10n.recitationsMinutes(
                                      '${c.sleepMinutesLeft}',
                                    )
                                  : l10n.recitationsSleepTimer,
                              selected: c.sleepMinutesLeft > 0,
                              onTap: () => _sleepSheet(context, l10n, c),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _playerAction(
                              context,
                              icon: Icons.playlist_add_rounded,
                              label: l10n.recitationsAddToPlaylist,
                              selected: false,
                              onTap: () =>
                                  _playlistSheet(context, l10n, c, item),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '${l10n.recitationsUpNext} · ${l10n.recitationsQueue}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    if (ayahMode)
                      for (var v = verse + 1; v <= total && v <= verse + 3; v++)
                        ListTile(
                          leading: _numBadge(context, v),
                          title: Text(
                            '${_surahName(context, item.surah)} · ${l10n.recitationsVerseOf('$v', '$total')}',
                          ),
                          subtitle: Text(_reciterName(context, item.reciter)),
                          onTap: () =>
                              c.playItem(item, verse: v, fullSurah: false),
                        )
                    else
                      for (
                        var i = c.queueIndex + 1;
                        i < c.queue.length && i <= c.queueIndex + 3;
                        i++
                      )
                        ListTile(
                          leading: _numBadge(context, c.queue[i].surah),
                          title: Text(_surahName(context, c.queue[i].surah)),
                          subtitle: Text(
                            _reciterName(context, c.queue[i].reciter),
                          ),
                          onTap: () => c.playItem(
                            c.queue[i],
                            inQueue: c.queue,
                            fullSurah: true,
                          ),
                        ),
                    ListTile(
                      leading: _numBadgeIcon(
                        context,
                        Icons.notifications_paused_rounded,
                      ),
                      title: Text(
                        l10n.recitationsAdhanNote,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(l10n.recitationsPlayingBackground),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _playerOptionRow(
    BuildContext context,
    String label,
    List<Widget> chips,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 7),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ],
    );
  }

  Widget _playerAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        backgroundColor: selected
            ? scheme.primaryContainer
            : Colors.transparent,
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _radioPlayer(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
    AudioCatalogItem item,
  ) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final duration = c.player.duration ?? Duration.zero;
    final position = c.player.position;
    final fraction = duration.inMilliseconds == 0
        ? 0.0
        : (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
    final favorites = c.catalogFavorites.contains(item.id);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: ThalabPalette.recitationsNavy,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                if (!_textMode)
                  CatalogArtwork(
                    title: item.performer,
                    asset: item.artworkAsset,
                    size: 168,
                  )
                else ...[
                  Text(
                    arabic ? item.title : item.titleEn ?? item.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ThalabPalette.ivory,
                      fontSize: _fontSize,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${arabic ? item.performer : 'Live radio'} · ${item.source}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  arabic ? item.title : item.titleEn ?? item.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${arabic ? item.performer : 'Live radio'} · '
                  '${arabic ? 'بث مباشر' : 'Live stream'}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                Slider(
                  value: fraction,
                  onChanged: duration == Duration.zero
                      ? null
                      : (value) => c.seekTo(
                          Duration(
                            milliseconds: (duration.inMilliseconds * value)
                                .round(),
                          ),
                        ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _clock(position),
                      style: const TextStyle(color: Colors.white70),
                    ),
                    Text(
                      duration == Duration.zero
                          ? (arabic ? 'بث حي' : 'Live stream')
                          : _clock(duration - position),
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: l10n.quranAudioBack,
                      color: Colors.white,
                      onPressed: c.radioQueueIndex > 0
                          ? () => c.step(-1)
                          : null,
                      icon: const Icon(Icons.skip_previous_rounded, size: 30),
                    ),
                    IconButton.filled(
                      tooltip: c.isPlaying
                          ? l10n.quranAudioPause
                          : l10n.quranAudioPlay,
                      style: IconButton.styleFrom(
                        backgroundColor: ThalabPalette.orange,
                        foregroundColor: ThalabPalette.ink,
                        minimumSize: const Size(60, 60),
                      ),
                      onPressed: c.togglePlay,
                      icon: Icon(
                        c.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 30,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.quranAudioForward,
                      color: Colors.white,
                      onPressed: c.radioQueueIndex + 1 < c.radioQueue.length
                          ? () => c.step(1)
                          : null,
                      icon: const Icon(Icons.skip_next_rounded, size: 30),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: arabic ? 'مفضلة' : 'Favorite',
                      color: favorites ? ThalabPalette.orange : Colors.white,
                      onPressed: () => c.toggleCatalogFavorite(item.id),
                      icon: Icon(
                        favorites
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                      ),
                    ),
                    IconButton(
                      tooltip: arabic ? 'مؤقت النوم' : 'Sleep timer',
                      color: Colors.white,
                      onPressed: () => _sleepSheet(context, l10n, c),
                      icon: const Icon(Icons.bedtime_rounded),
                    ),
                    Tooltip(
                      message: arabic
                          ? 'بث حي؛ لا يتوفر له تنزيل ثابت'
                          : 'Live stream; no fixed download is available',
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(
                          Icons.sensors_rounded,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${item.source} · ${arabic ? 'لا كلمات مسجلة موثوقة لهذا البث' : 'No verified lyrics are available'}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              ListTile(
                title: Text(arabic ? 'تكرار' : 'Repeat'),
                subtitle: SegmentedButton<CatalogRepeatMode>(
                  segments: [
                    ButtonSegment(
                      value: CatalogRepeatMode.off,
                      label: Text(arabic ? 'إيقاف' : 'Off'),
                    ),
                    ButtonSegment(
                      value: CatalogRepeatMode.one,
                      label: Text(arabic ? 'واحد' : 'One'),
                    ),
                    ButtonSegment(
                      value: CatalogRepeatMode.all,
                      label: Text(arabic ? 'الكل' : 'All'),
                    ),
                  ],
                  selected: {c.catalogRepeat},
                  onSelectionChanged: (value) =>
                      c.setCatalogRepeat(value.single),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (final speed in QuranAudioSettings.speeds)
                    ChoiceChip(
                      label: Text('$speed×'),
                      selected: c.settings.speed == speed,
                      onSelected: (_) =>
                          c.saveSettings(c.settings.copyWith(speed: speed)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
        if (_textMode)
          Card(
            child: ListTile(
              title: Text(arabic ? 'حجم الخط' : 'Font size'),
              subtitle: Slider(
                min: 20,
                max: 42,
                divisions: 11,
                value: _fontSize,
                onChanged: (value) => setState(() => _fontSize = value),
              ),
            ),
          ),
      ],
    );
  }

  Widget _playerCard(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
    RecitationItem item,
    int verse,
    int total, {
    required bool textMode,
    required double fontSize,
    required bool autoScroll,
    required GlobalKey verseKey,
  }) {
    final verseText = quran.getVerse(item.surah, verse, verseEndSymbol: false);
    final catalogItem = majlisItemFor(item.edition, item.surah);
    final isFavorite = catalogItem == null
        ? c.favItems.contains(item.key)
        : c.catalogFavorites.contains(catalogItem.id);
    if (textMode && autoScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = verseKey.currentContext;
        if (target != null) {
          Scrollable.ensureVisible(
            target,
            duration: const Duration(milliseconds: 250),
            alignment: 0.25,
          );
        }
      });
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            ThalabPalette.recitationsNavyDark,
            ThalabPalette.recitationsNavy,
            ThalabPalette.recitationsNavyDark,
          ],
          stops: [0, 0.55, 1],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _reciterAvatar(context, item.reciter, size: 46),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_surahName(context, item.surah)} · ${l10n.recitationsVerseOf('$verse', '$total')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${l10n.recitationsBrand} · ${_reciterName(context, item.reciter)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!textMode)
            CatalogArtwork(
              title: item.reciter.nameAr,
              asset: item.reciter.photoAsset,
              size: 176,
            )
          else
            KeyedSubtree(
              key: verseKey,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: Text(
                  verseText,
                  key: ValueKey('${item.surah}:$verse'),
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: thalabVerseTextStyle(
                    color: ThalabPalette.ivory,
                    fontSize: fontSize,
                    height: 2.05,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          StreamBuilder<Duration>(
            stream: c.player.positionStream,
            builder: (context, snapshot) {
              final position = snapshot.data ?? c.player.position;
              final duration = c.player.duration ?? Duration.zero;
              final fraction = duration.inMilliseconds == 0
                  ? 0.0
                  : (position.inMilliseconds / duration.inMilliseconds).clamp(
                      0.0,
                      1.0,
                    );
              return Column(
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: Colors.white30,
                      thumbColor: Colors.white,
                    ),
                    child: Slider(
                      value: fraction,
                      onChanged: duration == Duration.zero
                          ? null
                          : (v) => c.seekTo(
                              Duration(
                                milliseconds: (duration.inMilliseconds * v)
                                    .round(),
                              ),
                            ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _clock(position),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        l10n.recitationsPageJuz(
                          '${quran.getPageNumber(item.surah, verse)}',
                          '${quran.getJuzNumber(item.surah, verse)}',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        _clock(duration),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: l10n.quranAudioBack,
                color: Colors.white,
                onPressed: () => c.step(-1),
                icon: const Icon(Icons.skip_previous_rounded, size: 28),
              ),
              IconButton(
                tooltip: l10n.quranAudioBack,
                color: Colors.white,
                onPressed: () => c.seekBy(-10),
                icon: const Icon(Icons.replay_10_rounded, size: 27),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: c.isPlaying
                    ? l10n.quranAudioPause
                    : l10n.quranAudioPlay,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _greenDeep,
                  minimumSize: const Size(60, 60),
                ),
                onPressed: c.togglePlay,
                icon: Icon(
                  c.loadingSource
                      ? Icons.hourglass_top_rounded
                      : c.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 30,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: l10n.quranAudioForward,
                color: Colors.white,
                onPressed: () => c.seekBy(10),
                icon: const Icon(Icons.forward_10_rounded, size: 27),
              ),
              IconButton(
                tooltip: l10n.quranAudioForward,
                color: Colors.white,
                onPressed: () => c.step(1),
                icon: const Icon(Icons.skip_next_rounded, size: 28),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const Key('recitations_player_favorite_toggle'),
                tooltip: l10n.recitationsFavorites,
                color: isFavorite ? ThalabPalette.orange : Colors.white,
                onPressed: () => catalogItem == null
                    ? c.toggleFavItem(item)
                    : c.toggleCatalogFavorite(catalogItem.id),
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                ),
              ),
              _RecitationDownloadButton(controller: c, item: item, l10n: l10n),
              IconButton(
                tooltip: l10n.recitationsSleepTimer,
                color: Colors.white,
                onPressed: () => _sleepSheet(context, l10n, c),
                icon: const Icon(Icons.bedtime_rounded),
              ),
            ],
          ),
          if (c.lastErrorCode != null) ...[
            const SizedBox(height: 10),
            Text(
              l10n.quranAudioPlayFailed,
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _sleepSheet(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) async {
    final minutes = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(l10n.recitationsSleepTimer)),
            for (final m in [0, 15, 30, 45, 60])
              ListTile(
                title: Text(
                  m == 0 ? l10n.recitationsOff : l10n.recitationsMinutes('$m'),
                ),
                onTap: () => Navigator.pop(context, m),
              ),
          ],
        ),
      ),
    );
    if (minutes != null) c.setSleepTimer(minutes);
  }

  Future<void> _playlistSheet(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
    RecitationItem item,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) => ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text(l10n.recitationsAddToPlaylist)),
              if (c.playlists.isEmpty)
                ListTile(title: Text(l10n.recitationsEmptyPlaylists)),
              for (final name in c.playlists.keys)
                CheckboxListTile(
                  title: Text(name),
                  value: c.playlists[name]!.contains(item.key),
                  onChanged: (_) => c.toggleInPlaylist(name, item),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecitationDownloadButton extends StatefulWidget {
  final RecitationsController controller;
  final RecitationItem item;
  final AppLocalizations l10n;

  const _RecitationDownloadButton({
    required this.controller,
    required this.item,
    required this.l10n,
  });

  @override
  State<_RecitationDownloadButton> createState() =>
      _RecitationDownloadButtonState();
}

class _RecitationDownloadButtonState extends State<_RecitationDownloadButton> {
  late Future<bool> _downloadFuture;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    _downloadFuture = widget.controller.isDownloaded(widget.item);
  }

  @override
  void didUpdateWidget(covariant _RecitationDownloadButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item != widget.item) {
      _downloadFuture = widget.controller.isDownloaded(widget.item);
    }
  }

  Future<void> _toggleDownload(bool downloaded) async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      if (downloaded) {
        await widget.controller.deleteDownload(widget.item);
      } else {
        await widget.controller.download(widget.item);
      }
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'recitations:download-action');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.l10n.recitationsDownloadFailed)),
        );
      }
    } finally {
      if (mounted) {
        final refreshed = widget.controller.isDownloaded(widget.item);
        setState(() {
          _downloadFuture = refreshed;
        });
        try {
          await refreshed;
        } catch (e) {
          ErrorLog.recordSwallowed(e, where: 'recitations:download-state');
        }
        if (mounted) setState(() => _pending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _downloadFuture,
    builder: (context, snapshot) => IconButton(
      tooltip: snapshot.data == true
          ? widget.l10n.recitationsDeleteDownload
          : widget.l10n.recitationsDownload,
      color: Colors.white,
      onPressed: _pending || !snapshot.hasData
          ? null
          : () => _toggleDownload(snapshot.data == true),
      icon: Icon(
        snapshot.data == true
            ? Icons.download_done_rounded
            : Icons.download_rounded,
      ),
    ),
  );
}
