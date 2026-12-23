// ركن التلاوات القرآنية كما اعتُمد في التصوّر: بطاقة تحت
// رمضان بنفس حجمها تفتح الركن، وداخله رئيسية هادئة وقرّاء
// وقارئ وسور ومشغّل مدمج صغير «الثعلب رفيق» ومفضلة وقوائم
// واستكمال وتنزيلات وبحث — كلها فوق RecitationsController.
import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran/quran.dart' as quran;

import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';
import 'quran_screen.dart';
import 'recitations_controller.dart';

const _green = Color(0xFF1D7A4F);
const _greenDeep = Color(0xFF14532D);
const _reciterColors = [
  Color(0xFF1D7A4F),
  Color(0xFFB45309),
  Color(0xFF31579E),
  Color(0xFF7C4A12),
  Color(0xFF0F766E),
  Color(0xFF6D28D9),
  Color(0xFF9A3412),
  Color(0xFF166534),
  Color(0xFF854D0E),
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
      .push(MaterialPageRoute(builder: (_) => const _RecitationPlayerScreen()));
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

class RecitationsScreen extends StatefulWidget {
  const RecitationsScreen({super.key});

  @override
  State<RecitationsScreen> createState() => _RecitationsScreenState();
}

class _RecitationsScreenState extends State<RecitationsScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    unawaited(RecitationsController.instance.ensureLoaded());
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
    return Scaffold(
      appBar: AppBar(title: Text(l10n.recitationsTitle)),
      body: AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final searching = _query.trim().isNotEmpty;
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    Text(
                      '${l10n.recitationsBrand} · ${l10n.recitationsTagline}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _search,
                      decoration: InputDecoration(
                        hintText: l10n.recitationsSearchHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                    if (searching) ..._searchResults(context, l10n),
                    if (!searching) ...[
                      if (c.resume != null) _continueCard(context, l10n, c),
                      _section(
                        context,
                        l10n.recitationsReciters,
                        action: l10n.recitationsAllReciters,
                        onAction: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const _RecitersScreen(),
                          ),
                        ),
                      ),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 1.72,
                            ),
                        itemCount: 6,
                        itemBuilder: (context, i) =>
                            _reciterTile(context, kQuranReciters[i], i),
                      ),
                      _section(context, l10n.recitationsExplore),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: 54,
                        children: [
                          _chip(
                            context,
                            l10n.recitationsBySurah,
                            Icons.menu_book_rounded,
                            () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const _SurahsScreen(),
                              ),
                            ),
                          ),
                          _chip(
                            context,
                            l10n.recitationsFavorites,
                            Icons.favorite_rounded,
                            () => _openLibrary(context, 0),
                          ),
                          _chip(
                            context,
                            l10n.recitationsPlaylists,
                            Icons.queue_music_rounded,
                            () => _openLibrary(context, 1),
                          ),
                          _chip(
                            context,
                            l10n.recitationsDownloaded,
                            Icons.download_done_rounded,
                            () => _openLibrary(context, 2),
                          ),
                        ],
                      ),
                      _section(context, l10n.recitationsFeatured),
                      _itemTile(
                        context,
                        RecitationItem(kQuranReciters.first.edition, 55),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.recitationsSourceNote,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (c.hasCurrent) _miniPlayer(context, l10n, c),
            ],
          );
        },
      ),
    );
  }

  void _openLibrary(BuildContext context, int tab) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => _LibraryScreen(initialTab: tab)));
  }

  List<Widget> _searchResults(BuildContext context, AppLocalizations l10n) {
    final reciters = searchReciters(_query);
    final surahs = searchSurahs(_query);
    if (reciters.isEmpty && surahs.isEmpty) {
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
    ];
  }

  Widget _continueCard(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
  ) {
    final resume = c.resume!;
    final total = quran.getVerseCount(resume.item.surah);
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_greenDeep, _green, Color(0xFFD98A2B)],
          stops: [0, 0.72, 1.35],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.recitationsContinue,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _surahName(context, resume.item.surah),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            '${_reciterName(context, resume.item.reciter)} · ${l10n.recitationsMurattalHafs} · ${l10n.recitationsVerseOf('${resume.verse}', '$total')}',
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton.filled(
                tooltip: l10n.quranAudioPlay,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _greenDeep,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () async {
                  unawaited(c.playResume());
                  await _openPlayer(context);
                },
                icon: const Icon(Icons.play_arrow_rounded),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: Colors.white30,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: total == 0
                        ? 0
                        : (resume.verse / total).clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                l10n.recitationsStoppedHere,
                style: const TextStyle(color: Colors.white, fontSize: 11.5),
              ),
            ],
          ),
        ],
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
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    String label,
    IconData icon,
    VoidCallback onTap,
  ) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: Icon(icon, size: 19),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      onPressed: onTap,
    );
  }

  Widget _avatar(BuildContext context, QuranReciter r, int index) {
    final name = _reciterName(context, r);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: _reciterColors[index % _reciterColors.length],
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: Text(
        name.characters.first,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _reciterTile(BuildContext context, QuranReciter r, int index) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => _ReciterScreen(reciter: r))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _avatar(context, r, index),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _reciterName(context, r),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        height: 1.35,
                      ),
                    ),
                    Text(
                      l10n.recitationsMurattalHafs,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reciterRow(BuildContext context, QuranReciter r, int index) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    return Card(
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
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => _ReciterScreen(reciter: r))),
      ),
    );
  }

  Widget _surahRow(BuildContext context, int surah) {
    final l10n = AppLocalizations.of(context);
    final makki = quran.getPlaceOfRevelation(surah) == 'Makkah';
    return Card(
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
      child: ListTile(
        leading: _numBadge(context, item.surah),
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

Widget _miniPlayer(
  BuildContext context,
  AppLocalizations l10n,
  RecitationsController c,
) {
  final item = c.current!;
  return SafeArea(
    top: false,
    child: Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _greenDeep,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          IconButton.filled(
            tooltip: c.isPlaying ? l10n.quranAudioPause : l10n.quranAudioPlay,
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
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () => _openPlayer(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${_surahName(context, item.surah)} · ${_reciterName(context, item.reciter)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    '${l10n.recitationsVerseOf('${c.currentVerse}', '${quran.getVerseCount(item.surah)}')} · ${l10n.recitationsPlayingBackground}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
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
  );
}

Future<void> _chooseReciterForSurah(BuildContext context, int surah) async {
  final l10n = AppLocalizations.of(context);
  final chosen = await showModalBottomSheet<QuranReciter>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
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
              title: Text(_reciterName(context, r)),
              subtitle: Text(
                '${l10n.recitationsMurattalHafs} · ${r.hasFullSurahFile ? l10n.quranAudioModeSurah : l10n.quranAudioModeAyah}',
              ),
              onTap: () => Navigator.pop(context, r),
            ),
        ],
      ),
    ),
  );
  if (chosen != null && context.mounted) {
    await _playAndOpen(context, RecitationItem(chosen.edition, surah));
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
  final int initialTab;
  const _LibraryScreen({required this.initialTab});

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
      initialIndex: widget.initialTab,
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
                              onPressed: i == 0
                                  ? null
                                  : () => c.moveInPlaylist(entry.key, i, -1),
                              icon: const Icon(Icons.arrow_upward_rounded),
                            ),
                            IconButton(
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

class _RecitationPlayerScreen extends StatelessWidget {
  const _RecitationPlayerScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = RecitationsController.instance;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.recitationsTitle)),
      body: AnimatedBuilder(
        animation: c,
        builder: (context, _) {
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
              _playerCard(context, l10n, c, item, verse, total, ayahMode),
              const SizedBox(height: 16),
              Text(
                l10n.recitationsRangeComfort,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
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
                    icon: const Icon(Icons.format_list_numbered_rounded),
                    label: Text(l10n.quranAudioModeAyah),
                  ),
                ],
                selected: {!ayahMode},
                onSelectionChanged: (selection) {
                  final fullSurah = selection.single;
                  if (c.current == null) {
                    unawaited(
                      c.saveSettings(c.settings.copyWith(ayahMode: !fullSurah)),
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
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final range in QuranAudioRange.values)
                    ChoiceChip(
                      label: Text(switch (range) {
                        QuranAudioRange.verse => l10n.quranAudioRangeVerse,
                        QuranAudioRange.page => l10n.quranAudioRangePage,
                        QuranAudioRange.surah => l10n.quranAudioRangeSurah,
                        QuranAudioRange.juz => l10n.quranAudioRangeJuz,
                      }),
                      selected: ayahMode && c.settings.range == range,
                      onSelected: (_) async {
                        await c.saveSettings(
                          c.settings.copyWith(range: range, ayahMode: true),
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
                  FilterChip(
                    label: Text(l10n.recitationsShuffle),
                    selected: c.shuffle,
                    onSelected: c.setShuffle,
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.bedtime_rounded, size: 18),
                    label: Text(
                      c.sleepMinutesLeft > 0
                          ? l10n.recitationsMinutes('${c.sleepMinutesLeft}')
                          : l10n.recitationsSleepTimer,
                    ),
                    onPressed: () => _sleepSheet(context, l10n, c),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.playlist_add_rounded, size: 18),
                    label: Text(l10n.recitationsAddToPlaylist),
                    onPressed: () => _playlistSheet(context, l10n, c, item),
                  ),
                ],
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
              if (ayahMode)
                for (var v = verse + 1; v <= total && v <= verse + 3; v++)
                  Card(
                    child: ListTile(
                      leading: _numBadge(context, v),
                      title: Text(
                        '${_surahName(context, item.surah)} · ${l10n.recitationsVerseOf('$v', '$total')}',
                      ),
                      subtitle: Text(_reciterName(context, item.reciter)),
                      onTap: () => c.playItem(item, verse: v, fullSurah: false),
                    ),
                  )
              else
                for (
                  var i = c.queueIndex + 1;
                  i < c.queue.length && i <= c.queueIndex + 3;
                  i++
                )
                  Card(
                    child: ListTile(
                      leading: _numBadge(context, c.queue[i].surah),
                      title: Text(_surahName(context, c.queue[i].surah)),
                      subtitle: Text(_reciterName(context, c.queue[i].reciter)),
                      onTap: () => c.playItem(
                        c.queue[i],
                        inQueue: c.queue,
                        fullSurah: true,
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  Widget _playerCard(
    BuildContext context,
    AppLocalizations l10n,
    RecitationsController c,
    RecitationItem item,
    int verse,
    int total,
    bool ayahMode,
  ) {
    final verseText = quran.getVerse(item.surah, verse, verseEndSymbol: false);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color(0xFF123C26), _green, Color(0xFFB45309)],
          stops: [0, 0.62, 1.4],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              '${l10n.recitationsBrand} · ${_surahName(context, item.surah)} · ${l10n.recitationsVerseOf('$verse', '$total')}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (c.settings.showVerseText) ...[
            const SizedBox(height: 10),
            Text(
              verseText,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: GoogleFonts.amiriQuran(
                color: Colors.white,
                fontSize: 21,
                height: 1.95,
              ),
            ),
          ],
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
                onPressed: ayahMode ? () => c.step(-1) : () => c.seekBy(-10),
                icon: Icon(
                  ayahMode
                      ? Icons.skip_previous_rounded
                      : Icons.replay_10_rounded,
                  size: 30,
                ),
              ),
              const SizedBox(width: 18),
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
              const SizedBox(width: 18),
              IconButton(
                tooltip: l10n.quranAudioForward,
                color: Colors.white,
                onPressed: ayahMode ? () => c.step(1) : () => c.seekBy(10),
                icon: Icon(
                  ayahMode ? Icons.skip_next_rounded : Icons.forward_10_rounded,
                  size: 30,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            alignment: WrapAlignment.center,
            children: [
              _pill(_reciterName(context, item.reciter)),
              _pill(l10n.recitationsMurattalHafs),
              _pill('${c.settings.speed}×'),
              _pill(switch (c.settings.repeat) {
                QuranAudioRepeat.none => l10n.quranAudioRepeatNone,
                QuranAudioRepeat.ayah => l10n.quranAudioRepeatAyah,
                QuranAudioRepeat.surah => l10n.quranAudioRepeatSurah,
              }),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final speed in QuranAudioSettings.speeds)
                ChoiceChip(
                  label: Text('$speed×'),
                  selected: c.settings.speed == speed,
                  onSelected: (_) =>
                      c.saveSettings(c.settings.copyWith(speed: speed)),
                ),
              for (final repeat in QuranAudioRepeat.values)
                ChoiceChip(
                  label: Text(switch (repeat) {
                    QuranAudioRepeat.none => l10n.quranAudioRepeatNone,
                    QuranAudioRepeat.ayah => l10n.quranAudioRepeatAyah,
                    QuranAudioRepeat.surah => l10n.quranAudioRepeatSurah,
                  }),
                  selected: c.settings.repeat == repeat,
                  onSelected: (_) =>
                      c.saveSettings(c.settings.copyWith(repeat: repeat)),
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

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white24,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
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
