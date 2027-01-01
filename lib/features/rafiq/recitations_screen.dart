// قسم التلاوات كما اعتمده أحمد في محاكاته v4: تبويبان فقط
// (القرآن / المزيد) بلا كلمة ركن، صورة الشيخ دائرة مظبوطة
// داخلها في البطاقات والفهرس والمشغلين، خلفية التطبيق في
// الفاتح والليلي، ولا تبويب نوادر: تلاوات الشيخ الواحد
// المكررة (مرتل/مجوّد/1387هـ وغيرها) باختيار تلاوة فوق
// فهرس سوره، وكل بياناتها من الكتالوج الموثق نفسه.
import 'dart:async';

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
    final session = majlisSessionForEdition(item.edition!);
    final queueItems = session?.surahs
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

/// تلاوة واحدة لشيخ: إصدارها واسمها وسورها المتاحة فعلًا.
class _Recitation {
  final String edition;
  final String labelAr;
  final String labelEn;
  final List<int> surahs;

  const _Recitation(this.edition, this.labelAr, this.labelEn, this.surahs);
}

/// شيخ واحد بكل تلاواته: المرتل والمجوّد والنوادر معًا،
/// فلا يتكرر الشيخ ولا تضيع تلاوة.
class _Sheikh {
  final String nameAr;
  final String nameEn;
  final String? photoAsset;
  final Color color;
  final List<_Recitation> recitations;

  const _Sheikh({
    required this.nameAr,
    required this.nameEn,
    required this.photoAsset,
    required this.color,
    required this.recitations,
  });

  String name(BuildContext context) => _arabic(context) ? nameAr : nameEn;

  String displayName(BuildContext context) =>
      _arabic(context) ? 'الشيخ $nameAr' : 'Sheikh $nameEn';
}

const _sheikhColors = [
  Color(0xFF2A8A7D),
  Color(0xFFA8842F),
  Color(0xFF1F5E5B),
  Color(0xFF4A5A94),
  Color(0xFFC99A4A),
  Color(0xFF7D639E),
  Color(0xFFB4552D),
  Color(0xFF3D7A63),
  Color(0xFF5A6AB0),
];

_Recitation _sessionRecitation(MajlisSession session) {
  final labelAr = session.year != null
      ? 'تسجيل ${session.year}هـ'
      : session.surahs.length < 114
      ? '${session.style} · ${session.surahs.length} سورة'
      : session.style;
  return _Recitation(
    session.edition,
    labelAr,
    recitationLabelEn(session.edition),
    session.surahs,
  );
}

/// كل الشيوخ: مرتل التسعة أولًا بتلاواتهم المكررة من
/// الكتالوج، ثم شيوخ المجالس وحدهم (المنشاوي بمرتله
/// ومجوّده وتسجيل 1387هـ، ومصطفى إسماعيل والبنا
/// والطبلاوي ورفعت والصياد).
List<_Sheikh> get _allSheikhs {
  final out = <_Sheikh>[];
  var colorIndex = 0;
  Color nextColor() => _sheikhColors[colorIndex++ % _sheikhColors.length];
  for (final r in kQuranReciters) {
    out.add(
      _Sheikh(
        nameAr: r.nameAr,
        nameEn: r.nameEn,
        photoAsset: r.photoAsset,
        color: nextColor(),
        recitations: [
          _Recitation(
            r.edition,
            'المصحف المرتل كاملًا',
            'Complete murattal mushaf',
            List<int>.generate(114, (i) => i + 1),
          ),
          for (final session in kMajlisSessions.where(
            (s) => s.reciterAr == r.nameAr,
          ))
            _sessionRecitation(session),
        ],
      ),
    );
  }
  final seen = out.map((s) => s.nameAr).toSet();
  for (final session in kMajlisSessions) {
    if (!seen.add(session.reciterAr)) continue;
    final sessions = kMajlisSessions
        .where((s) => s.reciterAr == session.reciterAr)
        .toList();
    out.add(
      _Sheikh(
        nameAr: session.reciterAr,
        nameEn: session.reciterEn,
        photoAsset: recitationReciterForEdition(session.edition).photoAsset,
        color: nextColor(),
        recitations: [for (final s in sessions) _sessionRecitation(s)],
      ),
    );
  }
  return out;
}

class RecitationsScreen extends StatefulWidget {
  const RecitationsScreen({super.key});

  @override
  State<RecitationsScreen> createState() => _RecitationsScreenState();
}

class _RecitationsScreenState extends State<RecitationsScreen> {
  int _tab = 0; // القرآن / المزيد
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
    final tabs = arabic ? ['القرآن', 'المزيد'] : ['Quran', 'More'];
    return Scaffold(
      backgroundColor: RecitationsPalette.bg(context),
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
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
                      arabic ? 'سكينة التلاوة وعبق النوادر في مكان واحد' : 'Serene recitation and rare recordings in one place',
                      style: TextStyle(
                        fontSize: 12,
                        color: RecitationsPalette.muted(context),
                      ),
                    ),
                    const SizedBox(height: 14),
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
                          for (var i = 0; i < tabs.length; i++)
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => setState(() => _tab = i),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _tab == i
                                        ? RecitationsPalette.emerald
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    tabs[i],
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: _tab == i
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
                child: _tab == 0
                    ? _quranTab(context)
                    : RecitationsLibraryTab(
                        onPlayRecitation: (item) => _playAndOpen(context, item),
                        onPlayCatalog: (item) => _playCatalogAndOpen(
                          context,
                          item,
                          queue: item.live ? kTawashihRadios : null,
                        ),
                      ),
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

  Widget _quranTab(BuildContext context) {
    final arabic = _arabic(context);
    final query = normalizeCatalogArabic(_sheikhQuery);
    final sheikhs = _allSheikhs
        .where(
          (s) =>
              query.isEmpty ||
              normalizeCatalogArabic(s.nameAr).contains(query) ||
              normalizeCatalogArabic(s.nameEn).contains(query),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        TextField(
          key: const Key('recitations_sheikh_search'),
          onChanged: (value) => setState(() => _sheikhQuery = value),
          decoration: _searchDecoration(
            context,
            arabic ? 'ابحث عن شيخ…' : 'Search a sheikh…',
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
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              // خط أكبر = بطاقة أطول حتى لا يفيض الاسم والتلاوات.
              childAspectRatio: MediaQuery.textScalerOf(context).scale(1) > 1.3
                  ? 0.50
                  : 0.60,
            ),
            itemCount: sheikhs.length,
            itemBuilder: (context, i) => _SheikhCard(sheikh: sheikhs[i]),
          ),
      ],
    );
  }
}

InputDecoration _searchDecoration(BuildContext context, String hint) =>
    InputDecoration(
      hintText: hint,
      prefixIcon: Icon(
        Icons.search_rounded,
        color: RecitationsPalette.muted(context),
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
    );

/// بطاقة شيخ كما في المحاكاة: صورته دائرة، واسمه، وتلاواته،
/// والضغط يفتح فهرس سوره باختيار التلاوة.
class _SheikhCard extends StatelessWidget {
  final _Sheikh sheikh;

  const _SheikhCard({required this.sheikh});

  @override
  Widget build(BuildContext context) {
    final arabic = _arabic(context);
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => Navigator.of(context).push(
        ThalabPageRoute(builder: (_) => _SheikhIndexScreen(sheikh: sheikh)),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 15),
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
            LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.maxWidth.clamp(72.0, 104.0);
                return CircleArtwork(
                  title: sheikh.name(context),
                  asset: sheikh.photoAsset,
                  size: size,
                  color: sheikh.color,
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              sheikh.displayName(context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.55,
                fontWeight: FontWeight.w900,
                color: RecitationsPalette.text(context),
              ),
            ),
            const SizedBox(height: 3),
            Expanded(
              child: Text(
                sheikh.recitations
                    .map((r) => arabic ? r.labelAr : r.labelEn)
                    .join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.7,
                  color: RecitationsPalette.muted(context),
                ),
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

/// فهرس سور شيخ: صورته دائرة، اختيار التلاوة فوق الفهرس
/// (مرتل/مجوّد/نوادر)، بحث، وسور بمفضلة وتنزيل لكل سورة.
class _SheikhIndexScreen extends StatefulWidget {
  final _Sheikh sheikh;

  const _SheikhIndexScreen({required this.sheikh});

  @override
  State<_SheikhIndexScreen> createState() => _SheikhIndexScreenState();
}

class _SheikhIndexScreenState extends State<_SheikhIndexScreen> {
  String _query = '';
  int _recitationIndex = 0;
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
    final sheikh = widget.sheikh;
    final recitation = sheikh.recitations[_recitationIndex];
    final c = RecitationsController.instance;
    bool matches(int surah) {
      final q = normalizeCatalogArabic(_query);
      if (q.isEmpty) return true;
      return normalizeCatalogArabic(quran.getSurahNameArabic(surah))
              .contains(q) ||
          normalizeCatalogArabic(quran.getSurahName(surah)).contains(q) ||
          '$surah' == q;
    }

    Widget surahRow(int surah) {
      final item = RecitationItem(recitation.edition, surah);
      final catalogItem = majlisItemFor(recitation.edition, surah);
      final makkah = quran.getPlaceOfRevelation(surah) == 'Makkah';
      final label = arabic ? recitation.labelAr : recitation.labelEn;
      return RecitationRow(
        surah: surah,
        title: arabic
            ? 'سورة ${_surahName(context, surah)}'
            : _surahName(context, surah),
        subtitle: arabic
            ? '$label · ${makkah ? 'مكية' : 'مدنية'} · ${quran.getVerseCount(surah)} آية'
            : '$label · ${makkah ? 'Makkah' : 'Madinah'} · ${quran.getVerseCount(surah)} verses',
        badge: _recitationIndex > 0 ? (arabic ? 'نادر' : 'Rare') : null,
        active: c.current == item,
        favorite: catalogItem == null
            ? c.favItems.contains(item.key)
            : c.catalogFavorites.contains(catalogItem.id),
        downloaded: _downloadedKeys.contains(item.key),
        onTap: () => _playAndOpen(
          context,
          item,
          queue: [
            for (final q in recitation.surahs)
              RecitationItem(recitation.edition, q),
          ],
        ),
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

    final visibleSurahs = recitation.surahs.where(matches).toList();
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
                    _RoundButton(
                      tooltip: arabic ? 'رجوع' : 'Back',
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.of(context).pop(),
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
                              ? 'اختر تلاوة ثم سورة'
                              : 'Choose a recitation, then a surah',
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
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: RecitationsPalette.card(context),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: RecitationsPalette.border(context),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleArtwork(
                            title: sheikh.name(context),
                            asset: sheikh.photoAsset,
                            size: 76,
                            color: sheikh.color,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sheikh.displayName(context),
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    height: 1.5,
                                    fontWeight: FontWeight.w900,
                                    color: RecitationsPalette.text(context),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  arabic
                                      ? '${sheikh.recitations.length > 1 ? '${sheikh.recitations.length} تلاوات متاحة' : 'تلاوة واحدة متاحة'}\nاستماع وتنزيل، سورة كاملة أو آية بآية'
                                      : '${sheikh.recitations.length > 1 ? '${sheikh.recitations.length} recitations available' : 'One recitation available'}\nListen and download, full surah or verse by verse',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.8,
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
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (
                            var i = 0;
                            i < sheikh.recitations.length;
                            i++
                          ) ...[
                            if (i > 0) const SizedBox(width: 8),
                            InkWell(
                              key: Key(
                                'recitations_recitation_chip_${sheikh.recitations[i].edition}',
                              ),
                              borderRadius: BorderRadius.circular(99),
                              onTap: () => setState(() => _recitationIndex = i),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _recitationIndex == i
                                      ? RecitationsPalette.emerald
                                      : RecitationsPalette.card(context),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: _recitationIndex == i
                                        ? RecitationsPalette.emerald
                                        : RecitationsPalette.border(context),
                                  ),
                                ),
                                child: Text(
                                  arabic
                                      ? sheikh.recitations[i].labelAr
                                      : sheikh.recitations[i].labelEn,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: _recitationIndex == i
                                        ? Colors.white
                                        : RecitationsPalette.muted(context),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('recitations_surah_search'),
                      onChanged: (value) => setState(() => _query = value),
                      decoration: _searchDecoration(
                        context,
                        arabic ? 'ابحث في السور…' : 'Search surahs…',
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (visibleSurahs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          arabic
                              ? 'لا توجد سورة بهذا الاسم'
                              : 'No surah with this name',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: RecitationsPalette.muted(context),
                          ),
                        ),
                      )
                    else
                      for (final surah in visibleSurahs) surahRow(surah),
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

/// زر دائري أبيض موحد (رجوع/إغلاق) كما في المحاكاة.
class _RoundButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  static const double size = 40;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    style: IconButton.styleFrom(
      backgroundColor: RecitationsPalette.card(context),
      foregroundColor: RecitationsPalette.emerald,
      minimumSize: Size(size, size),
      shape: const CircleBorder(),
      shadowColor: Colors.black.withValues(alpha: 0.12),
      elevation: 2,
    ),
    onPressed: onTap,
    icon: Icon(icon, size: size * 0.5),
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
                    foregroundColor: const Color(0xFFA8842F),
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

/// المشغل المصغر كما في المحاكاة: صورة الشيخ دائرة،
/// اسم السورة والشيخ، وزر تشغيل دائري؛ الضغط يفتح الكامل.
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
    final title = radio != null
        ? catalogTitle(context, radio)
        : item == null
        ? ''
        : (arabic
              ? 'سورة ${_surahName(context, item.surah)}'
              : _surahName(context, item.surah));
    final subtitle = radio != null
        ? (arabic ? '${radio.performer} · بث مباشر' : 'Live radio')
        : item == null
        ? ''
        : arabic
        ? 'الشيخ ${item.reciter.nameAr} · اضغط لفتح المشغل'
        : 'Sheikh ${item.reciter.nameEn} · Tap to open player';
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
          border: Border.all(color: RecitationsPalette.border(context)),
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
            child: Row(
              children: [
                CircleArtwork(
                  title: radio != null
                      ? catalogTitle(context, radio)
                      : (item == null
                            ? ''
                            : arabic
                            ? item.reciter.nameAr
                            : item.reciter.nameEn),
                  asset: radio?.artworkAsset ?? item?.reciter.photoAsset,
                  size: 46,
                  color: radio != null
                      ? RecitationsPalette.gold
                      : RecitationsPalette.emerald,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          color: RecitationsPalette.text(context),
                        ),
                      ),
                      const SizedBox(height: 2),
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
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: c.isPlaying
                      ? (arabic ? 'إيقاف' : 'Pause')
                      : (arabic ? 'تشغيل' : 'Play'),
                  style: IconButton.styleFrom(
                    backgroundColor: RecitationsPalette.emerald,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(44, 44),
                    shape: const CircleBorder(),
                  ),
                  onPressed: () {
                    if (c.current == null && historyItem != null) {
                      _playCatalogAndOpen(context, historyItem);
                    } else if (c.current == null && c.resume != null) {
                      unawaited(c.playResume());
                    } else {
                      c.togglePlay();
                    }
                  },
                  icon: Icon(
                    c.loadingSource
                        ? Icons.hourglass_top_rounded
                        : c.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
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
  final bool circleStyle;

  const _DownloadIconButton({required this.item, this.circleStyle = false});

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
    builder: (context, snapshot) {
      final downloaded = snapshot.data == true;
      final icon = Icon(
        downloaded ? Icons.download_done_rounded : Icons.download_rounded,
        size: widget.circleStyle ? 19 : 20,
        color: downloaded
            ? RecitationsPalette.emerald
            : widget.circleStyle
            ? RecitationsPalette.emerald
            : RecitationsPalette.muted(context),
      );
      if (!widget.circleStyle) {
        return IconButton(
          tooltip: _arabic(context) ? 'تحميل' : 'Download',
          onPressed: _pending || !snapshot.hasData
              ? null
              : () => _toggle(downloaded),
          icon: icon,
        );
      }
      return InkWell(
        customBorder: const CircleBorder(),
        onTap: _pending || !snapshot.hasData ? null : () => _toggle(downloaded),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: RecitationsPalette.card(context),
            shape: BoxShape.circle,
            border: Border.all(color: RecitationsPalette.border(context)),
          ),
          alignment: Alignment.center,
          child: _pending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : icon,
        ),
      );
    },
  );
}

/// هالة نور هادئة خلف دائرة الشيخ في المشغل الكامل،
/// تنبض بهدوء أثناء التشغيل وتسكن مع تقليل الحركة.
class _PlayerHalo extends StatefulWidget {
  final bool playing;
  final double size;

  const _PlayerHalo({required this.playing, required this.size});

  @override
  State<_PlayerHalo> createState() => _PlayerHaloState();
}

class _PlayerHaloState extends State<_PlayerHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  void _sync() {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.playing && !reduceMotion) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _controller.value = 0.5;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _PlayerHalo oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            RecitationsPalette.gold.withValues(
              alpha: 0.22 + 0.20 * _controller.value,
            ),
            RecitationsPalette.gold.withValues(alpha: 0),
          ],
          stops: const [0.55, 1],
        ),
      ),
    ),
  );
}

/// شاشة مشغل التلاوة كما في المحاكاة: صورة الشيخ دائرة
/// كبيرة بهالة نور هادئة، كارت الآية الحالية، شريط تقدم،
/// تحكم، ومفضلة/تنزيل/تكرار/سرعة/مؤقت نوم.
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
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
              children: [
                Row(
                  children: [
                    _RoundButton(
                      tooltip: arabic ? 'إغلاق' : 'Close',
                      icon: Icons.keyboard_arrow_down_rounded,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Text(
                        arabic ? 'مشغل التلاوة' : 'Now playing',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: RecitationsPalette.muted(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
                const SizedBox(height: 24),
                Center(
                  child: SizedBox(
                    width: 228,
                    height: 228,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        _PlayerHalo(playing: c.isPlaying, size: 228),
                        CircleArtwork(
                          title: radio != null
                              ? catalogTitle(context, radio)
                              : arabic
                              ? item!.reciter.nameAr
                              : item!.reciter.nameEn,
                          asset:
                              radio?.artworkAsset ?? item?.reciter.photoAsset,
                          size: 196,
                          color: radio != null
                              ? RecitationsPalette.gold
                              : RecitationsPalette.emerald,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  radio != null
                      ? catalogTitle(context, radio)
                      : arabic
                      ? 'سورة ${_surahName(context, item!.surah)}'
                      : _surahName(context, item!.surah),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: RecitationsPalette.text(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  radio != null
                      ? (arabic
                            ? '${radio.performer} · بث مباشر · ${radio.source}'
                            : 'Live radio · ${radio.source}')
                      : arabic
                      ? 'الشيخ ${item!.reciter.nameAr} · ${recitationLabelAr(item.edition)}'
                      : 'Sheikh ${item!.reciter.nameEn} · ${recitationLabelEn(item.edition)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: RecitationsPalette.muted(context),
                  ),
                ),
                if (item != null) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: RecitationsPalette.card(context),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: RecitationsPalette.border(context),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: RecitationsPalette.emerald.withValues(
                            alpha: 0.06,
                          ),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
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
                            color: Color(0xFFA8842F),
                          ),
                        ),
                        const SizedBox(height: 9),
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
                              fontSize: 21,
                              height: 2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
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
                              enabledThumbRadius: 7.5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 16,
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
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: RecitationsPalette.muted(context),
                                ),
                              ),
                              Text(
                                duration == Duration.zero
                                    ? (arabic ? 'بث حي' : 'Live')
                                    : _clock(duration),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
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
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _StepButton(
                      tooltip: arabic ? 'السورة السابقة' : 'Previous surah',
                      icon: Icons.skip_previous_rounded,
                      onTap: () => c.step(-1),
                    ),
                    const SizedBox(width: 16),
                    _StepButton(
                      tooltip: arabic ? 'ترجيع 10 ثوانٍ' : 'Back 10 seconds',
                      icon: Icons.replay_10_rounded,
                      onTap: () => c.seekBy(-10),
                    ),
                    const SizedBox(width: 16),
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: c.togglePlay,
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF2A8A7D), Color(0xFF123F3C)],
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: RecitationsPalette.emerald.withValues(
                                alpha: 0.4,
                              ),
                              blurRadius: 30,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          c.loadingSource
                              ? Icons.hourglass_top_rounded
                              : c.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 32,
                          color: Colors.white,
                          semanticLabel: c.isPlaying
                              ? (arabic ? 'إيقاف' : 'Pause')
                              : (arabic ? 'تشغيل' : 'Play'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    _StepButton(
                      tooltip: arabic ? 'تقديم 10 ثوانٍ' : 'Forward 10 seconds',
                      icon: Icons.forward_10_rounded,
                      onTap: () => c.seekBy(10),
                    ),
                    const SizedBox(width: 16),
                    _StepButton(
                      tooltip: arabic ? 'السورة التالية' : 'Next surah',
                      icon: Icons.skip_next_rounded,
                      onTap: () => c.step(1),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _PlayerAction(
                        actionKey: const Key(
                          'recitations_player_favorite_toggle',
                        ),
                        icon: isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        label: arabic ? 'المفضلة' : 'Favorite',
                        active: isFavorite,
                        activeColor: const Color(0xFFE11D48),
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
                    ),
                    Expanded(
                      child: item != null
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _DownloadIconButton(
                                  item: item,
                                  circleStyle: true,
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  arabic ? 'تنزيل' : 'Download',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: RecitationsPalette.muted(context),
                                  ),
                                ),
                              ],
                            )
                          : _PlayerAction(
                              icon: Icons.sensors_rounded,
                              label: arabic ? 'بث حي' : 'Live',
                              active: false,
                              onTap: () {},
                            ),
                    ),
                    Expanded(
                      child: _PlayerAction(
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
                    ),
                    Expanded(
                      child: _PlayerAction(
                        iconText: _speedLabel(c.settings.speed),
                        label: arabic ? 'السرعة' : 'Speed',
                        active: c.settings.speed != 1.0,
                        onTap: () => _cycleSpeed(c),
                      ),
                    ),
                    Expanded(
                      child: _PlayerAction(
                        icon: Icons.bedtime_outlined,
                        label: c.sleepMinutesLeft > 0
                            ? (arabic
                                  ? '${c.sleepMinutesLeft} دقيقة'
                                  : '${c.sleepMinutesLeft} min')
                            : (arabic ? 'مؤقت النوم' : 'Sleep timer'),
                        active: c.sleepMinutesLeft > 0,
                        onTap: () => _sleepSheet(context, c),
                      ),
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

/// زر خطوة دائري أبيض في تحكم المشغل كما في المحاكاة.
class _StepButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _StepButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    style: IconButton.styleFrom(
      backgroundColor: RecitationsPalette.card(context),
      foregroundColor: RecitationsPalette.text(context),
      minimumSize: const Size(50, 50),
      shape: const CircleBorder(),
      shadowColor: Colors.black.withValues(alpha: 0.12),
      elevation: 2,
    ),
    onPressed: onTap,
    icon: Icon(icon, size: 24),
  );
}

/// فعل مشغل: دائرة أيقونة واسم تحتها كما في المحاكاة.
class _PlayerAction extends StatelessWidget {
  final IconData? icon;
  final String? iconText;
  final Key? actionKey;
  final String label;
  final bool active;
  final Color? activeColor;
  final VoidCallback onTap;

  const _PlayerAction({
    this.icon,
    this.iconText,
    this.actionKey,
    required this.label,
    required this.active,
    this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active
        ? (activeColor ?? RecitationsPalette.emerald)
        : RecitationsPalette.emerald;
    return InkWell(
      key: actionKey,
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: active && activeColor != null
                    ? activeColor!.withValues(alpha: 0.08)
                    : RecitationsPalette.card(context),
                shape: BoxShape.circle,
                border: Border.all(color: RecitationsPalette.border(context)),
              ),
              alignment: Alignment.center,
              child: iconText != null
                  ? Text(
                      iconText!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    )
                  : Icon(icon, size: 19, color: color),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: RecitationsPalette.muted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
