// قسم التلاوات كما اعتمده أحمد في محاكاته: ثلاثة أركان
// فقط (ركن القرآن / ركن النوادر / المزيد)، بطاقات أسطوانية
// بصور الشيوخ تفتح فهرس السور، كارت مشغل ثابت أسفل القسم
// يفتح شاشة تشغيل كاملة بالآية الحالية — كلها فوق
// RecitationsController والكتالوج الموثق الحالي.
import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:quran/quran.dart' as quran;

import '../../core/error_log.dart';
import '../../core/haptics.dart';
import '../../core/transitions.dart';
import '../../core/verse_text_style.dart';
import '../../l10n/app_localizations.dart';
import 'quran_screen.dart';
import 'recitations_catalog.dart';
import 'recitations_controller.dart';
import 'recitations_tabs.dart';

bool _arabic(BuildContext context) => recitationsIsArabic(context);

String _surahName(BuildContext context, int surah) => _arabic(context)
    ? quran.getSurahNameArabic(surah)
    : quran.getSurahName(surah);

String _reciterName(BuildContext context, QuranReciter r) =>
    _arabic(context) ? r.nameAr : r.nameEn;

String _clock(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

Future<void> _openPlayer(BuildContext context) {
  return Navigator.of(context)
      .push(ThalabPageRoute(builder: (_) => const RecitationsPlayerScreen()));
}

Future<void> _playAndOpen(
  BuildContext context,
  RecitationItem item, {
  List<RecitationItem>? queue,
}) async {
  unawaited(Haptics.selectionClick());
  unawaited(
    RecitationsController.instance.playItem(
      item,
      inQueue: queue,
      fullSurah: true,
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

/// كل الشيوخ الموجودين فعليًا: مرتل التسعة ثم شيوخ
/// المجالس غير المكررين، منظمين في ركن القرآن.
List<QuranReciter> get _allSheikhs {
  final seen = <String>{};
  final out = <QuranReciter>[];
  for (final r in [...kQuranReciters, ...kQuranMajlisReciters]) {
    if (seen.add(r.nameAr)) out.add(r);
  }
  return out;
}

bool _isMurattal(QuranReciter r) =>
    kQuranReciters.any((m) => m.edition == r.edition);

List<MajlisSession> _sessionsOf(QuranReciter r) =>
    kMajlisSessions.where((s) => s.reciterAr == r.nameAr).toList();

const _sheikhColors = [
  Color(0xFF1F5E5B),
  Color(0xFFC5A059),
  Color(0xFF33406E),
  Color(0xFF7D639E),
  Color(0xFF2A8A7D),
  Color(0xFFA8842F),
  Color(0xFF5A6AB0),
  Color(0xFFB4552D),
  Color(0xFF3D7A63),
];

class RecitationsScreen extends StatefulWidget {
  const RecitationsScreen({super.key});

  @override
  State<RecitationsScreen> createState() => _RecitationsScreenState();
}

class _RecitationsScreenState extends State<RecitationsScreen> {
  int _corner = 0; // ركن القرآن / ركن النوادر / المزيد
  String _sheikhQuery = '';

  @override
  void initState() {
    super.initState();
    unawaited(RecitationsController.instance.ensureLoaded());
  }

  @override
  Widget build(BuildContext context) {
    final arabic = _arabic(context);
    final c = RecitationsController.instance;
    final corners = arabic
        ? ['ركن القرآن', 'ركن النوادر', 'المزيد']
        : ['Quran', 'Rare', 'More'];
    return Scaffold(
      backgroundColor: RecitationsPalette.bg(context),
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    arabic ? 'قسم تلاوات' : 'Recitations',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                      color: RecitationsPalette.text(context),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: RecitationsPalette.gold,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                arabic
                                    ? 'سكينة التلاوة وعبق النوادر في مكان واحد'
                                    : 'Serene recitation and rare recordings in one place',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: RecitationsPalette.muted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Stack(
                          children: [
                            IconButton(
                              tooltip: arabic ? 'مؤقت النوم' : 'Sleep timer',
                              style: IconButton.styleFrom(
                                backgroundColor: RecitationsPalette.card(
                                  context,
                                ),
                                foregroundColor: RecitationsPalette.emerald,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: RecitationsPalette.soft(context),
                                  ),
                                ),
                              ),
                              onPressed: () => _sleepSheet(context, c),
                              icon: const Icon(Icons.bedtime_outlined),
                            ),
                            if (c.sleepMinutesLeft > 0)
                              PositionedDirectional(
                                top: 8,
                                end: 8,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: RecitationsPalette.gold,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: RecitationsPalette.card(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: RecitationsPalette.border(context),
                        ),
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < corners.length; i++)
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => setState(() => _corner = i),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _corner == i
                                        ? RecitationsPalette.emerald
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    corners[i],
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: _corner == i
                                          ? FontWeight.w900
                                          : FontWeight.w600,
                                      color: _corner == i
                                          ? Colors.white
                                          : RecitationsPalette.muted(context),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: switch (_corner) {
                  0 => _quranCorner(context),
                  1 => RareTab(
                    onPlay: (item) => _playCatalogAndOpen(
                      context,
                      item,
                      queue: item.live ? kTawashihRadios : null,
                    ),
                  ),
                  _ => RecitationsLibraryTab(
                    onPlayRecitation: (item) => _playAndOpen(context, item),
                    onPlayCatalog: (item) => _playCatalogAndOpen(context, item),
                  ),
                },
              ),
              if (c.hasCurrent ||
                  c.resume != null ||
                  c.catalogHistory.isNotEmpty)
                _PlayerCard(onOpen: () => _openPlayer(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quranCorner(BuildContext context) {
    final arabic = _arabic(context);
    final query = normalizeCatalogArabic(_sheikhQuery);
    final sheikhs = _allSheikhs
        .where(
          (r) =>
              query.isEmpty ||
              normalizeCatalogArabic(r.nameAr).contains(query) ||
              normalizeCatalogArabic(r.nameEn).contains(query),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      children: [
        TextField(
          key: const Key('recitations_sheikh_search'),
          onChanged: (value) => setState(() => _sheikhQuery = value),
          decoration: InputDecoration(
            hintText: arabic ? 'ابحث عن شيخ…' : 'Search a sheikh…',
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: RecitationsPalette.inkMuted,
            ),
            filled: true,
            fillColor: RecitationsPalette.card(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: RecitationsPalette.border(context)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: RecitationsPalette.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: RecitationsPalette.emerald,
                width: 1.4,
              ),
            ),
          ),
        ),
        recitationsSectionHead(
          context,
          arabic ? 'شيوخ المرتل والمجالس' : 'Murattal and majlis sheikhs',
          trailing: arabic
              ? '${sheikhs.length} شيخًا'
              : '${sheikhs.length} sheikhs',
        ),
        if (sheikhs.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              arabic ? 'لا يوجد شيخ بهذا الاسم' : 'No sheikh with this name',
              textAlign: TextAlign.center,
              style: TextStyle(color: RecitationsPalette.muted(context)),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.62,
            ),
            itemCount: sheikhs.length,
            itemBuilder: (context, i) => _SheikhCard(
              reciter: sheikhs[i],
              color: _sheikhColors[i % _sheikhColors.length],
            ),
          ),
      ],
    );
  }
}

/// بطاقة أسطوانية لشيخ: صورته الحقيقية في قوس، واسمه،
/// والضغط يفتح فهرس سوره.
class _SheikhCard extends StatelessWidget {
  final QuranReciter reciter;
  final Color color;

  const _SheikhCard({required this.reciter, required this.color});

  @override
  Widget build(BuildContext context) {
    final arabic = _arabic(context);
    final murattal = _isMurattal(reciter);
    final sessions = _sessionsOf(reciter);
    final surahCount = murattal
        ? 114
        : sessions.fold<int>(0, (sum, s) => sum + s.surahs.length);
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => Navigator.of(context).push(
        ThalabPageRoute(builder: (_) => _SheikhIndexScreen(reciter: reciter)),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 15),
        decoration: BoxDecoration(
          color: RecitationsPalette.card(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: RecitationsPalette.border(context)),
          boxShadow: [
            BoxShadow(
              color: RecitationsPalette.emerald.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => ArchArtwork(
                  title: _reciterName(context, reciter),
                  asset: reciter.photoAsset,
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _reciterName(context, reciter),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.5,
                fontWeight: FontWeight.w900,
                color: RecitationsPalette.text(context),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              murattal
                  ? (arabic
                        ? 'المصحف المرتل كاملًا'
                        : 'Complete murattal mushaf')
                  : (arabic
                        ? 'مجالس مجوّدة · $surahCount سورة'
                        : 'Mujawwad sessions · $surahCount surahs'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: RecitationsPalette.muted(context),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: RecitationsPalette.soft(context),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                arabic ? 'افتح الفهرس ‹' : 'Open index ›',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: RecitationsPalette.emerald,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// فهرس سور شيخ: بحث وسور بمكية/مدنية وعدد الآيات،
/// مفضلة وتنزيل لكل سورة، والضغط يشغّل ويفتح المشغل.
class _SheikhIndexScreen extends StatefulWidget {
  final QuranReciter reciter;

  const _SheikhIndexScreen({required this.reciter});

  @override
  State<_SheikhIndexScreen> createState() => _SheikhIndexScreenState();
}

class _SheikhIndexScreenState extends State<_SheikhIndexScreen> {
  String _query = '';
  Set<String> _downloadedKeys = {};

  @override
  void initState() {
    super.initState();
    unawaited(_refreshDownloaded());
  }

  Future<void> _refreshDownloaded() async {
    try {
      final items = await RecitationsController.instance.downloadedItems();
      if (!mounted) return;
      setState(() => _downloadedKeys = items.map((i) => i.key).toSet());
    } catch (e) {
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
  Widget build(BuildContext context) {
    final arabic = _arabic(context);
    final r = widget.reciter;
    final murattal = _isMurattal(r);
    final sessions = _sessionsOf(r);
    final c = RecitationsController.instance;
    bool matches(int surah) {
      final q = normalizeCatalogArabic(_query);
      if (q.isEmpty) return true;
      return normalizeCatalogArabic(quran.getSurahNameArabic(surah))
              .contains(q) ||
          normalizeCatalogArabic(quran.getSurahName(surah)).contains(q) ||
          '$surah' == q;
    }

    Widget surahRow(String edition, int surah, List<RecitationItem> queue) {
      final item = RecitationItem(edition, surah);
      final catalogItem = majlisItemFor(edition, surah);
      final makkah = quran.getPlaceOfRevelation(surah) == 'Makkah';
      return RecitationRow(
        surah: surah,
        title: _surahName(context, surah),
        subtitle: arabic
            ? '${makkah ? 'مكية' : 'مدنية'} · ${quran.getVerseCount(surah)} آية · ${_reciterName(context, r)}'
            : '${makkah ? 'Makkah' : 'Madinah'} · ${quran.getVerseCount(surah)} verses · ${_reciterName(context, r)}',
        active: c.current == item,
        favorite: catalogItem == null
            ? c.favItems.contains(item.key)
            : c.catalogFavorites.contains(catalogItem.id),
        downloaded: _downloadedKeys.contains(item.key),
        onTap: () => _playAndOpen(context, item, queue: queue),
        onFavorite: () => catalogItem == null
            ? c.toggleFavItem(item)
            : c.toggleCatalogFavorite(catalogItem.id),
        onDownload: () async {
          try {
            if (_downloadedKeys.contains(item.key)) {
              await c.deleteDownload(item);
            } else {
              await c.download(item);
            }
          } catch (e) {
            ErrorLog.recordSwallowed(e, where: 'recitations:download-action');
            if (mounted && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context).recitationsDownloadFailed,
                  ),
                ),
              );
            }
          }
          await _refreshDownloaded();
        },
      );
    }

    return Scaffold(
      backgroundColor: RecitationsPalette.bg(context),
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: arabic ? 'رجوع' : 'Back',
                      style: IconButton.styleFrom(
                        backgroundColor: RecitationsPalette.card(context),
                        foregroundColor: RecitationsPalette.emerald,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 11),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          arabic ? 'فهرس السور' : 'Surah index',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: RecitationsPalette.text(context),
                          ),
                        ),
                        Text(
                          arabic
                              ? 'اختر سورة للاستماع'
                              : 'Choose a surah to listen',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: RecitationsPalette.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: RecitationsPalette.card(context),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: RecitationsPalette.border(context),
                        ),
                      ),
                      child: Row(
                        children: [
                          ArchArtwork(
                            title: _reciterName(context, r),
                            asset: r.photoAsset,
                            width: 66,
                            height: 84,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _reciterName(context, r),
                                  style: TextStyle(
                                    fontSize: 17,
                                    height: 1.45,
                                    fontWeight: FontWeight.w900,
                                    color: RecitationsPalette.text(context),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  murattal
                                      ? (arabic
                                            ? 'المصحف المرتل كاملًا · 114 سورة\nاستماع وتنزيل، سورة كاملة أو آية بآية'
                                            : 'Complete murattal mushaf · 114 surahs\nListen and download, full surah or verse by verse')
                                      : (arabic
                                            ? 'مجالس مجوّدة من كتالوج MP3Quran الموثق'
                                            : 'Mujawwad sessions from the verified MP3Quran catalog'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.7,
                                    color: RecitationsPalette.muted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('recitations_surah_search'),
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: arabic ? 'ابحث في السور…' : 'Search surahs…',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: RecitationsPalette.inkMuted,
                        ),
                        filled: true,
                        fillColor: RecitationsPalette.card(context),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: RecitationsPalette.border(context),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: RecitationsPalette.border(context),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: RecitationsPalette.emerald,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (murattal)
                      for (var s = 1; s <= 114; s++)
                        if (matches(s))
                          surahRow(r.edition, s, [
                            for (var q = s; q <= 114; q++)
                              RecitationItem(r.edition, q),
                          ])
                        else
                          for (final session in sessions) ...[
                            recitationsSectionHead(
                              context,
                              arabic ? session.style : 'Mujawwad session',
                              trailing: session.year == null
                                  ? (arabic
                                        ? '${session.surahs.length} سورة'
                                        : '${session.surahs.length} surahs')
                                  : '${session.year}هـ · ${session.occasion}',
                            ),
                            for (final s in session.surahs)
                              if (matches(s))
                                surahRow(session.edition, s, [
                                  for (final q in session.surahs)
                                    RecitationItem(session.edition, q),
                                ]),
                          ],
                  ],
                ),
              ),
              if (c.hasCurrent || c.resume != null)
                _PlayerCard(onOpen: () => _openPlayer(context)),
            ],
          ),
        ),
      ),
    );
  }
}

/// موجة صوت متحركة صغيرة كما في كارت مشغل المحاكاة.
class _AudioWave extends StatefulWidget {
  final bool playing;

  const _AudioWave({required this.playing});

  @override
  State<_AudioWave> createState() => _AudioWaveState();
}

class _AudioWaveState extends State<_AudioWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.playing) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _AudioWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.playing && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 2.5),
          Container(
            width: 3,
            height: widget.playing
                ? 4 +
                      10 *
                          (0.5 +
                              0.5 *
                                  math.sin(
                                    (_controller.value + i * 0.22) *
                                        2 *
                                        math.pi,
                                  ))
                : 4,
            decoration: BoxDecoration(
              color: RecitationsPalette.emerald,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      ],
    ),
  );
}

Future<void> _sleepSheet(BuildContext context, RecitationsController c) async {
  final arabic = _arabic(context);
  final minutes = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    backgroundColor: RecitationsPalette.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              arabic ? 'مؤقت النوم' : 'Sleep timer',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: RecitationsPalette.text(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              arabic
                  ? 'يتوقف الصوت تلقائياً بعد المدة المختارة'
                  : 'Playback stops automatically after the chosen time',
              style: TextStyle(
                fontSize: 12,
                color: RecitationsPalette.muted(context),
              ),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 3.4,
              children: [
                for (final m in [15, 30, 60])
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: RecitationsPalette.soft(context),
                      foregroundColor: RecitationsPalette.text(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context, m),
                    child: Text(arabic ? '$m دقيقة' : '$m min'),
                  ),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: RecitationsPalette.goldSoftOf(context),
                    foregroundColor: RecitationsPalette.gold,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context, 0),
                  child: Text(arabic ? 'إيقاف المؤقت' : 'Turn off timer'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (minutes != null) c.setSleepTimer(minutes);
}

void _cycleSpeed(RecitationsController c) {
  const speeds = [1.0, 1.25, 1.5];
  final index = speeds.indexOf(c.settings.speed);
  final next = speeds[(index + 1) % speeds.length];
  unawaited(c.saveSettings(c.settings.copyWith(speed: next)));
}

String _speedLabel(double speed) =>
    speed == speed.roundToDouble() ? '${speed.round()}x' : '${speed}x';

/// كارت المشغل الثابت أسفل القسم كما في المحاكاة؛
/// الضغط عليه يفتح شاشة التشغيل الكاملة.
class _PlayerCard extends StatelessWidget {
  final VoidCallback onOpen;

  const _PlayerCard({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final arabic = _arabic(context);
    final c = RecitationsController.instance;
    final item = c.current ?? c.resume?.item;
    final historyItem =
        c.current == null && c.resume == null && c.catalogHistory.isNotEmpty
        ? catalogItemById(c.catalogHistory.first)
        : null;
    final radio = c.radioCurrent ?? historyItem;
    final catalogItem = item == null
        ? null
        : majlisItemFor(item.edition, item.surah);
    final title = radio != null
        ? catalogTitle(context, radio)
        : item == null
        ? ''
        : _surahName(context, item.surah);
    final subtitle = radio != null
        ? (arabic ? radio.performer : 'Live radio')
        : item == null
        ? ''
        : _reciterName(context, item.reciter);
    final isFavorite = radio != null
        ? c.catalogFavorites.contains(radio.id)
        : catalogItem == null
        ? (item != null && c.favItems.contains(item.key))
        : c.catalogFavorites.contains(catalogItem.id);
    return SafeArea(
      top: false,
      child: Container(
        key: Key(
          c.current == null && c.resume != null
              ? 'recitations_continue_resume'
              : c.current == null && c.catalogHistory.isNotEmpty
              ? 'recitations_continue_catalog'
              : 'recitations_player_card',
        ),
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        decoration: BoxDecoration(
          color: RecitationsPalette.card(context),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: RecitationsPalette.soft(context)),
          boxShadow: [
            BoxShadow(
              color: RecitationsPalette.emerald.withValues(alpha: 0.14),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () {
            if (c.current == null && historyItem != null) {
              _playCatalogAndOpen(context, historyItem);
            } else {
              onOpen();
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: RecitationsPalette.soft(context),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: _AudioWave(playing: c.isPlaying),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: RecitationsPalette.text(context),
                                  ),
                                ),
                              ),
                              if (radio != null || catalogItem != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: RecitationsPalette.goldSoftOf(
                                      context,
                                    ),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    arabic ? 'نادر' : 'Rare',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: RecitationsPalette.gold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: RecitationsPalette.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: arabic ? 'المفضلة' : 'Favorite',
                      onPressed: () {
                        if (radio != null) {
                          c.toggleCatalogFavorite(radio.id);
                        } else if (catalogItem != null) {
                          c.toggleCatalogFavorite(catalogItem.id);
                        } else if (item != null) {
                          c.toggleFavItem(item);
                        }
                      },
                      icon: Icon(
                        isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 20,
                        color: isFavorite
                            ? const Color(0xFFE11D48)
                            : RecitationsPalette.muted(context),
                      ),
                    ),
                    if (item != null)
                      _DownloadIconButton(item: item)
                    else
                      Tooltip(
                        message: arabic
                            ? 'بث حي؛ لا يتوفر له تنزيل ثابت'
                            : 'Live stream; no fixed download',
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Icon(
                            Icons.sensors_rounded,
                            size: 20,
                            color: RecitationsPalette.muted(context),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                StreamBuilder<Duration>(
                  stream: c.player.positionStream,
                  builder: (context, snapshot) {
                    final position = snapshot.data ?? c.player.position;
                    final duration = c.player.duration ?? Duration.zero;
                    final fraction = duration.inMilliseconds == 0
                        ? 0.0
                        : (position.inMilliseconds / duration.inMilliseconds)
                              .clamp(0.0, 1.0);
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            activeTrackColor: RecitationsPalette.emerald,
                            inactiveTrackColor: RecitationsPalette.soft(
                              context,
                            ),
                            thumbColor: RecitationsPalette.emerald,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 14,
                            ),
                          ),
                          child: Slider(
                            value: fraction,
                            onChanged: duration == Duration.zero
                                ? null
                                : (v) => c.seekTo(
                                    Duration(
                                      milliseconds:
                                          (duration.inMilliseconds * v).round(),
                                    ),
                                  ),
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _clock(position),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: RecitationsPalette.muted(context),
                                ),
                              ),
                              Text(
                                _clock(duration),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: RecitationsPalette.muted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: arabic ? 'تكرار' : 'Repeat',
                            onPressed: () {
                              final next = switch (c.catalogRepeat) {
                                CatalogRepeatMode.off => CatalogRepeatMode.one,
                                CatalogRepeatMode.one => CatalogRepeatMode.all,
                                CatalogRepeatMode.all => CatalogRepeatMode.off,
                              };
                              c.setCatalogRepeat(next);
                            },
                            icon: Icon(
                              c.catalogRepeat == CatalogRepeatMode.one
                                  ? Icons.repeat_one_rounded
                                  : Icons.repeat_rounded,
                              size: 19,
                              color: c.catalogRepeat == CatalogRepeatMode.off
                                  ? RecitationsPalette.muted(context)
                                  : RecitationsPalette.emerald,
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              backgroundColor: RecitationsPalette.bg(context),
                              foregroundColor: RecitationsPalette.muted(
                                context,
                              ),
                              minimumSize: const Size(48, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => _cycleSpeed(c),
                            child: Text(
                              _speedLabel(c.settings.speed),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: arabic ? 'السابق' : 'Previous',
                            onPressed: () => c.step(-1),
                            icon: const Icon(Icons.skip_previous_rounded),
                            color: RecitationsPalette.text(context),
                          ),
                          IconButton.filled(
                            tooltip: c.isPlaying
                                ? (arabic ? 'إيقاف' : 'Pause')
                                : (arabic ? 'تشغيل' : 'Play'),
                            style: IconButton.styleFrom(
                              backgroundColor: RecitationsPalette.emerald,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(48, 48),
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
                            tooltip: arabic ? 'التالي' : 'Next',
                            onPressed: () => c.step(1),
                            icon: const Icon(Icons.skip_next_rounded),
                            color: RecitationsPalette.text(context),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: RecitationsPalette.bg(context),
                          foregroundColor: RecitationsPalette.muted(context),
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => _sleepSheet(context, c),
                        icon: const Icon(Icons.schedule_rounded, size: 15),
                        label: Text(
                          c.sleepMinutesLeft > 0
                              ? (arabic
                                    ? '${c.sleepMinutesLeft} د'
                                    : '${c.sleepMinutesLeft} min')
                              : (arabic ? 'المؤقت' : 'Timer'),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DownloadIconButton extends StatefulWidget {
  final RecitationItem item;

  const _DownloadIconButton({required this.item});

  @override
  State<_DownloadIconButton> createState() => _DownloadIconButtonState();
}

class _DownloadIconButtonState extends State<_DownloadIconButton> {
  late Future<bool> _future;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    _future = RecitationsController.instance.isDownloaded(widget.item);
  }

  @override
  void didUpdateWidget(covariant _DownloadIconButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item != widget.item) {
      _future = RecitationsController.instance.isDownloaded(widget.item);
    }
  }

  Future<void> _toggle(bool downloaded) async {
    if (_pending) return;
    setState(() => _pending = true);
    final c = RecitationsController.instance;
    try {
      if (downloaded) {
        await c.deleteDownload(widget.item);
      } else {
        await c.download(widget.item);
      }
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'recitations:download-action');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).recitationsDownloadFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        final refreshed = c.isDownloaded(widget.item);
        setState(() => _future = refreshed);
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
    future: _future,
    builder: (context, snapshot) => IconButton(
      tooltip: _arabic(context) ? 'تحميل' : 'Download',
      onPressed: _pending || !snapshot.hasData
          ? null
          : () => _toggle(snapshot.data == true),
      icon: Icon(
        snapshot.data == true
            ? Icons.download_done_rounded
            : Icons.cloud_download_outlined,
        size: 20,
        color: snapshot.data == true
            ? RecitationsPalette.emerald
            : RecitationsPalette.muted(context),
      ),
    ),
  );
}

/// شاشة التشغيل الكاملة: صورة الشيخ كبيرة في قوس أسطواني،
/// الآية اللي شغالة مكتوبة ومتزامنة، وتحكم كامل منظم.
class RecitationsPlayerScreen extends StatelessWidget {
  const RecitationsPlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final arabic = _arabic(context);
    final c = RecitationsController.instance;
    return Scaffold(
      backgroundColor: RecitationsPalette.bg(context),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) {
            final radio = c.radioCurrent;
            final item = c.current ?? c.resume?.item;
            if (radio == null && item == null) {
              return Center(
                child: Text(
                  arabic ? 'اختر تلاوة للاستماع' : 'Choose a recitation',
                  style: TextStyle(color: RecitationsPalette.muted(context)),
                ),
              );
            }
            final verse = c.current == null
                ? (c.resume?.verse ?? 1)
                : c.currentVerse;
            final catalogItem = item == null
                ? null
                : majlisItemFor(item.edition, item.surah);
            final isFavorite = radio != null
                ? c.catalogFavorites.contains(radio.id)
                : catalogItem == null
                ? c.favItems.contains(item!.key)
                : c.catalogFavorites.contains(catalogItem.id);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: arabic ? 'إغلاق' : 'Close',
                      style: IconButton.styleFrom(
                        backgroundColor: RecitationsPalette.card(context),
                        foregroundColor: RecitationsPalette.emerald,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    ),
                    const Spacer(),
                    Text(
                      arabic ? 'الآن يُشغَّل' : 'Now playing',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: RecitationsPalette.muted(context),
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 22),
                Center(
                  child: ArchArtwork(
                    title: radio != null
                        ? catalogTitle(context, radio)
                        : _reciterName(context, item!.reciter),
                    asset: radio?.artworkAsset ?? item?.reciter.photoAsset,
                    width: 196,
                    height: 246,
                    color: radio != null
                        ? RecitationsPalette.gold
                        : RecitationsPalette.emerald,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  radio != null
                      ? catalogTitle(context, radio)
                      : _surahName(context, item!.surah),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    color: RecitationsPalette.text(context),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  radio != null
                      ? (arabic
                            ? '${radio.performer} · بث مباشر · ${radio.source}'
                            : 'Live radio · ${radio.source}')
                      : _reciterName(context, item!.reciter),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.5,
                    color: RecitationsPalette.muted(context),
                  ),
                ),
                if (item != null) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                    decoration: BoxDecoration(
                      color: RecitationsPalette.card(context),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: RecitationsPalette.border(context),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          arabic
                              ? 'الآية $verse من ${quran.getVerseCount(item.surah)}'
                              : 'Verse $verse of ${quran.getVerseCount(item.surah)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: RecitationsPalette.gold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          child: Text(
                            quran.getVerse(
                              item.surah,
                              verse,
                              verseEndSymbol: false,
                            ),
                            key: ValueKey('${item.surah}:$verse'),
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: thalabVerseTextStyle(
                              color: RecitationsPalette.text(context),
                              fontSize: 24,
                              height: 2.05,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                StreamBuilder<Duration>(
                  stream: c.player.positionStream,
                  builder: (context, snapshot) {
                    final position = snapshot.data ?? c.player.position;
                    final duration = c.player.duration ?? Duration.zero;
                    final fraction = duration.inMilliseconds == 0
                        ? 0.0
                        : (position.inMilliseconds / duration.inMilliseconds)
                              .clamp(0.0, 1.0);
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 5,
                            activeTrackColor: RecitationsPalette.emerald,
                            inactiveTrackColor: RecitationsPalette.soft(
                              context,
                            ),
                            thumbColor: RecitationsPalette.emerald,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                            ),
                          ),
                          child: Slider(
                            value: fraction,
                            onChanged: duration == Duration.zero
                                ? null
                                : (v) => c.seekTo(
                                    Duration(
                                      milliseconds:
                                          (duration.inMilliseconds * v).round(),
                                    ),
                                  ),
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _clock(position),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: RecitationsPalette.muted(context),
                                ),
                              ),
                              Text(
                                duration == Duration.zero
                                    ? (arabic ? 'بث حي' : 'Live')
                                    : _clock(duration),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: RecitationsPalette.muted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: arabic ? 'السابق' : 'Previous',
                      onPressed: () => c.step(-1),
                      icon: const Icon(Icons.skip_previous_rounded, size: 30),
                      color: RecitationsPalette.text(context),
                    ),
                    IconButton(
                      tooltip: arabic ? 'ترجيع 10 ثوانٍ' : 'Back 10 seconds',
                      onPressed: () => c.seekBy(-10),
                      icon: const Icon(Icons.replay_10_rounded, size: 28),
                      color: RecitationsPalette.text(context),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filled(
                      tooltip: c.isPlaying
                          ? (arabic ? 'إيقاف' : 'Pause')
                          : (arabic ? 'تشغيل' : 'Play'),
                      style: IconButton.styleFrom(
                        backgroundColor: RecitationsPalette.emerald,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(68, 68),
                      ),
                      onPressed: c.togglePlay,
                      icon: Icon(
                        c.loadingSource
                            ? Icons.hourglass_top_rounded
                            : c.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      tooltip: arabic ? 'تقديم 10 ثوانٍ' : 'Forward 10 seconds',
                      onPressed: () => c.seekBy(10),
                      icon: const Icon(Icons.forward_10_rounded, size: 28),
                      color: RecitationsPalette.text(context),
                    ),
                    IconButton(
                      tooltip: arabic ? 'التالي' : 'Next',
                      onPressed: () => c.step(1),
                      icon: const Icon(Icons.skip_next_rounded, size: 30),
                      color: RecitationsPalette.text(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _PlayerAction(
                      actionKey: const Key(
                        'recitations_player_favorite_toggle',
                      ),
                      icon: isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      label: arabic ? 'المفضلة' : 'Favorite',
                      active: isFavorite,
                      onTap: () {
                        if (radio != null) {
                          c.toggleCatalogFavorite(radio.id);
                        } else if (catalogItem != null) {
                          c.toggleCatalogFavorite(catalogItem.id);
                        } else if (item != null) {
                          c.toggleFavItem(item);
                        }
                      },
                    ),
                    if (item != null)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _DownloadIconButton(item: item),
                          Text(
                            arabic ? 'تنزيل' : 'Download',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: RecitationsPalette.muted(context),
                            ),
                          ),
                        ],
                      )
                    else
                      _PlayerAction(
                        icon: Icons.sensors_rounded,
                        label: arabic ? 'بث حي' : 'Live',
                        active: false,
                        onTap: () {},
                      ),
                    _PlayerAction(
                      icon: c.catalogRepeat == CatalogRepeatMode.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      label: arabic ? 'تكرار' : 'Repeat',
                      active: c.catalogRepeat != CatalogRepeatMode.off,
                      onTap: () {
                        final next = switch (c.catalogRepeat) {
                          CatalogRepeatMode.off => CatalogRepeatMode.one,
                          CatalogRepeatMode.one => CatalogRepeatMode.all,
                          CatalogRepeatMode.all => CatalogRepeatMode.off,
                        };
                        c.setCatalogRepeat(next);
                      },
                    ),
                    _PlayerAction(
                      icon: Icons.speed_rounded,
                      label: _speedLabel(c.settings.speed),
                      active: c.settings.speed != 1.0,
                      onTap: () => _cycleSpeed(c),
                    ),
                    _PlayerAction(
                      icon: Icons.bedtime_outlined,
                      label: c.sleepMinutesLeft > 0
                          ? (arabic
                                ? '${c.sleepMinutesLeft} د'
                                : '${c.sleepMinutesLeft} min')
                          : (arabic ? 'مؤقت النوم' : 'Sleep'),
                      active: c.sleepMinutesLeft > 0,
                      onTap: () => _sleepSheet(context, c),
                    ),
                  ],
                ),
                if (c.lastErrorCode != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).quranAudioPlayFailed,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFC2410C),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PlayerAction extends StatelessWidget {
  final IconData icon;
  final Key? actionKey;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PlayerAction({
    this.actionKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    key: actionKey,
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 22,
            color: active
                ? RecitationsPalette.emerald
                : RecitationsPalette.muted(context),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: active
                  ? RecitationsPalette.emerald
                  : RecitationsPalette.muted(context),
            ),
          ),
        ],
      ),
    ),
  );
}
