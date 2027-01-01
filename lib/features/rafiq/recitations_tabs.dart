// أركان قسم التلاوات كما اعتمدها أحمد في محاكاته:
// ركن النوادر (تسجيلات تاريخية ومجالس مجوّدة وبثوث هادئة
// موثقة فقط) وركن المزيد (المفضلة والتنزيلات).
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:quran/quran.dart' as quran;

import 'recitations_catalog.dart';
import 'recitations_controller.dart';

typedef CatalogPlayCallback = void Function(AudioCatalogItem item);
typedef RecitationPlayCallback = void Function(RecitationItem item);

/// لوحة قسم التلاوات المعتمدة: زمردي عميق وذهبي خافت
/// فوق خلفية sage فاتحة، ونسخ ليلية هادئة منهما.
abstract final class RecitationsPalette {
  static const emerald = Color(0xFF1F5E5B);
  static const emeraldSoft = Color(0xFFE6F0EF);
  static const gold = Color(0xFFC5A059);
  static const goldSoft = Color(0xFFF8F3E8);
  static const sageBg = Color(0xFFF7F9F7);
  static const ink = Color(0xFF1E2A2A);
  static const inkMuted = Color(0xFF647474);

  static Color bg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF101816)
      : sageBg;

  static Color card(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF1B2422)
      : Colors.white;

  static Color soft(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF22302D)
      : emeraldSoft;

  static Color goldSoftOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF2E2A1E)
      : goldSoft;

  static Color text(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFEAF1EF)
      : ink;

  static Color muted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF9FB3AE)
      : inkMuted;

  static Color border(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.05);
}

bool recitationsIsArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

String catalogTitle(BuildContext context, AudioCatalogItem item) {
  if (item.surah != null) {
    return recitationsIsArabic(context)
        ? quran.getSurahNameArabic(item.surah!)
        : quran.getSurahName(item.surah!);
  }
  return recitationsIsArabic(context) ? item.title : item.titleEn ?? item.title;
}

String? sessionArtwork(String name) => switch (name) {
  'محمود خليل الحصري' => 'assets/images/reciters/husary.jpg',
  'عبد الباسط عبد الصمد' => 'assets/images/reciters/abdulbasit.jpg',
  _ => null,
};

/// صورة/حرف داخل قوس أسطواني (محراب) كما في المحاكاة.
class ArchArtwork extends StatelessWidget {
  final String title;
  final String? asset;
  final double width;
  final double height;
  final Color? color;

  const ArchArtwork({
    super.key,
    required this.title,
    this.asset,
    this.width = 46,
    this.height = 56,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.vertical(
      top: Radius.circular(width / 2),
      bottom: const Radius.circular(14),
    );
    Widget letter() => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color ?? RecitationsPalette.emerald,
            Color.lerp(
              color ?? RecitationsPalette.emerald,
              Colors.black,
              0.35,
            )!,
          ],
        ),
        borderRadius: radius,
        border: Border.all(color: RecitationsPalette.soft(context), width: 2),
      ),
      alignment: Alignment.bottomCenter,
      padding: EdgeInsets.only(bottom: height * 0.16),
      child: Text(
        title.characters.first,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: width * 0.42,
        ),
      ),
    );
    if (asset == null) return letter();
    return ClipRRect(
      borderRadius: radius,
      child: Image.asset(
        asset!,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => letter(),
      ),
    );
  }
}

/// توافق خلفي لمواقع الاستعمال القديمة داخل القسم.
class CatalogArtwork extends StatelessWidget {
  final String title;
  final String? asset;
  final double size;

  const CatalogArtwork({
    super.key,
    required this.title,
    this.asset,
    this.size = 46,
  });

  @override
  Widget build(BuildContext context) =>
      ArchArtwork(title: title, asset: asset, width: size, height: size * 1.2);
}

Widget recitationsSectionHead(
  BuildContext context,
  String title, {
  String? trailing,
}) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
  child: Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
            color: RecitationsPalette.text(context),
          ),
        ),
      ),
      if (trailing != null)
        Text(
          trailing,
          style: TextStyle(
            fontSize: 11.5,
            color: RecitationsPalette.muted(context),
          ),
        ),
    ],
  ),
);

Widget _surahBadge(BuildContext context, int number) => Container(
  width: 44,
  height: 44,
  decoration: BoxDecoration(
    color: RecitationsPalette.soft(context),
    borderRadius: BorderRadius.circular(16),
  ),
  alignment: Alignment.center,
  child: Text(
    '$number',
    style: const TextStyle(
      fontWeight: FontWeight.w900,
      color: RecitationsPalette.emerald,
      fontSize: 15,
    ),
  ),
);

/// صف سورة/عنصر موحد في النوادر والمزيد والفهرس.
class RecitationRow extends StatelessWidget {
  final int? surah;
  final String title;
  final String subtitle;
  final String? badge;
  final bool active;
  final bool favorite;
  final bool downloaded;
  final bool showDownload;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;
  final VoidCallback? onDownload;

  const RecitationRow({
    super.key,
    this.surah,
    required this.title,
    required this.subtitle,
    this.badge,
    this.active = false,
    this.favorite = false,
    this.downloaded = false,
    this.showDownload = true,
    required this.onTap,
    this.onFavorite,
    this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: active
            ? RecitationsPalette.soft(context).withValues(alpha: 0.65)
            : RecitationsPalette.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: active
              ? RecitationsPalette.emerald.withValues(alpha: 0.4)
              : RecitationsPalette.border(context),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              if (surah != null)
                _surahBadge(context, surah!)
              else
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: RecitationsPalette.goldSoftOf(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.album_rounded,
                    color: RecitationsPalette.gold,
                  ),
                ),
              const SizedBox(width: 12),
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
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: RecitationsPalette.text(context),
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: RecitationsPalette.goldSoftOf(context),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '★ $badge',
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
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: RecitationsPalette.muted(context),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (onFavorite != null)
                IconButton(
                  tooltip: arabic ? 'المفضلة' : 'Favorite',
                  onPressed: onFavorite,
                  icon: Icon(
                    favorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 20,
                    color: favorite
                        ? const Color(0xFFE11D48)
                        : RecitationsPalette.muted(context),
                  ),
                ),
              if (showDownload && onDownload != null)
                IconButton(
                  tooltip: arabic ? 'تحميل' : 'Download',
                  onPressed: onDownload,
                  icon: Icon(
                    downloaded
                        ? Icons.download_done_rounded
                        : Icons.cloud_download_outlined,
                    size: 20,
                    color: downloaded
                        ? RecitationsPalette.emerald
                        : RecitationsPalette.muted(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ركن النوادر: كل مجموعات المجالس/المجوّد الموثقة في
/// الكتالوج الحالي، مصنفة: تسجيلات تاريخية، مجالس مجوّدة
/// كاملة، وبثوث هادئة موثقة. لا أسماء فارغة بلا تسجيل.
class RareTab extends StatelessWidget {
  final CatalogPlayCallback onPlay;

  const RareTab({super.key, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    final historical = kMajlisSessions
        .where((s) => s.year != null || s.surahs.length < 114)
        .toList();
    final full = kMajlisSessions
        .where((s) => s.year == null && s.surahs.length == 114)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                RecitationsPalette.goldSoftOf(context),
                RecitationsPalette.card(context),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: RecitationsPalette.gold.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: RecitationsPalette.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.diamond_rounded,
                  color: RecitationsPalette.gold,
                  size: 23,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      arabic ? 'عبق النوادر' : 'Rare recordings',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: RecitationsPalette.text(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      arabic
                          ? 'تسجيلات تاريخية ومجالس مجوّدة من الجيل الذهبي، من كتالوج MP3Quran الموثق'
                          : 'Historical and mujawwad sessions from the verified MP3Quran catalog',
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
        recitationsSectionHead(
          context,
          arabic ? 'تسجيلات تاريخية' : 'Historical recordings',
          trailing: arabic
              ? '${historical.length} مجموعات'
              : '${historical.length} collections',
        ),
        for (final session in historical)
          _SessionCard(session: session, onPlay: onPlay, historical: true),
        recitationsSectionHead(
          context,
          arabic ? 'مجالس مجوّدة كاملة' : 'Complete mujawwad sessions',
          trailing: arabic
              ? '${full.length} مجالس · 114 سورة'
              : '${full.length} sessions · 114 surahs',
        ),
        for (final session in full)
          _SessionCard(session: session, onPlay: onPlay, historical: false),
        recitationsSectionHead(
          context,
          arabic ? 'بثوث هادئة' : 'Calm live streams',
          trailing: arabic ? 'بث مباشر موثق' : 'Verified live',
        ),
        for (final item in kTawashihRadios)
          AnimatedBuilder(
            animation: RecitationsController.instance,
            builder: (context, _) {
              final c = RecitationsController.instance;
              return RecitationRow(
                title: catalogTitle(context, item),
                subtitle: arabic
                    ? '${item.performer} · ${item.source}'
                    : 'Live radio · ${item.source}',
                badge: arabic ? 'بث حي' : 'Live',
                active: c.radioCurrent?.id == item.id,
                favorite: c.catalogFavorites.contains(item.id),
                showDownload: false,
                onTap: () => onPlay(item),
                onFavorite: () => c.toggleCatalogFavorite(item.id),
              );
            },
          ),
        const SizedBox(height: 8),
        Text(
          arabic
              ? 'لا تُعرض تسجيلات تواشيح منفردة بأسماء منشدين قبل توثيق مصدرها وحقوقها؛ البثوث أعلاه أذكار وإذاعات موضوعية مباشرة من QuranGo وليست منسوبة لمنشد بعينه.'
              : 'No individual tawashih tracks are shown under performer names before source and rights verification; the streams above are live QuranGo athkar/thematic radio.',
          style: TextStyle(
            fontSize: 11.5,
            height: 1.8,
            color: RecitationsPalette.muted(context),
          ),
        ),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  final MajlisSession session;
  final CatalogPlayCallback onPlay;
  final bool historical;

  const _SessionCard({
    required this.session,
    required this.onPlay,
    required this.historical,
  });

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    final name = arabic ? session.reciterAr : session.reciterEn;
    final meta = [
      arabic ? session.style : 'Mujawwad',
      if (session.year != null) '${session.year}هـ · ${session.occasion}',
      arabic
          ? '${session.surahs.length} سورة'
          : '${session.surahs.length} surahs',
      session.source,
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: RecitationsPalette.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: RecitationsPalette.border(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: ArchArtwork(
          title: name,
          asset: sessionArtwork(session.reciterAr),
          width: 46,
          height: 56,
          color: historical
              ? RecitationsPalette.gold
              : RecitationsPalette.emerald,
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15.5,
                  color: RecitationsPalette.text(context),
                ),
              ),
            ),
            if (historical) ...[
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: RecitationsPalette.goldSoftOf(context),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  arabic ? '★ نادر' : '★ Rare',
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
        subtitle: Text(
          meta,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.6,
            color: RecitationsPalette.muted(context),
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          for (final surah in session.surahs)
            Builder(
              builder: (context) {
                final item = majlisItemFor(session.edition, surah)!;
                final recitation = RecitationItem(session.edition, surah);
                final makkah = quran.getPlaceOfRevelation(surah) == 'Makkah';
                return AnimatedBuilder(
                  animation: RecitationsController.instance,
                  builder: (context, _) {
                    final c = RecitationsController.instance;
                    return RecitationRow(
                      surah: surah,
                      title: arabic
                          ? quran.getSurahNameArabic(surah)
                          : quran.getSurahName(surah),
                      subtitle: arabic
                          ? '${makkah ? 'مكية' : 'مدنية'} · ${quran.getVerseCount(surah)} آية · $name'
                          : '${makkah ? 'Makkah' : 'Madinah'} · ${quran.getVerseCount(surah)} verses · $name',
                      active: c.current == recitation,
                      favorite: c.catalogFavorites.contains(item.id),
                      onTap: () => onPlay(item),
                      onFavorite: () => c.toggleCatalogFavorite(item.id),
                      onDownload: () => c.download(recitation),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

/// ركن المزيد: المفضلة والتنزيلات، مع سجل الاستماع
/// وإدارة الكاش والمصادر بهدوء أسفلها.
class RecitationsLibraryTab extends StatefulWidget {
  final RecitationPlayCallback onPlayRecitation;
  final CatalogPlayCallback onPlayCatalog;

  const RecitationsLibraryTab({
    super.key,
    required this.onPlayRecitation,
    required this.onPlayCatalog,
  });

  @override
  State<RecitationsLibraryTab> createState() => _RecitationsLibraryTabState();
}

class _RecitationsLibraryTabState extends State<RecitationsLibraryTab> {
  final RecitationsController _controller = RecitationsController.instance;
  late Future<List<RecitationItem>> _downloadedItems;
  late Future<int> _totalDownloadBytes;
  late int _downloadRevision;
  bool _showDownloads = false;

  @override
  void initState() {
    super.initState();
    _downloadedItems = _controller.downloadedItems();
    _totalDownloadBytes = _controller.totalDownloadBytes();
    _downloadRevision = _controller.downloadRevision;
    _controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (_downloadRevision == _controller.downloadRevision) return;
    _downloadRevision = _controller.downloadRevision;
    setState(() {
      _downloadedItems = _controller.downloadedItems();
      _totalDownloadBytes = _controller.totalDownloadBytes();
    });
  }

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    final c = _controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final favorites = c.favItems
            .map(RecitationItem.fromKey)
            .whereType<RecitationItem>()
            .toList();
        final savedCatalog = c.catalogFavorites
            .map(catalogItemById)
            .whereType<AudioCatalogItem>()
            .toList();
        final favCount = favorites.length + savedCatalog.length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: RecitationsPalette.card(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RecitationsPalette.border(context)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _moreSegment(
                      context,
                      label: arabic
                          ? '♥ المفضلة ($favCount)'
                          : '♥ Favorites ($favCount)',
                      selected: !_showDownloads,
                      onTap: () => setState(() => _showDownloads = false),
                    ),
                  ),
                  Expanded(
                    child: _moreSegment(
                      context,
                      label: arabic ? '⬇ التنزيلات' : '⬇ Downloads',
                      selected: _showDownloads,
                      onTap: () => setState(() => _showDownloads = true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!_showDownloads) ...[
              if (favCount == 0)
                _LibraryEmpty(
                  text: arabic
                      ? 'لا مفضلة بعد — اضغط قلب أي تلاوة لتظهر هنا.'
                      : 'No favorites yet — tap the heart on any recitation.',
                )
              else ...[
                for (final item in favorites)
                  _recitationTile(context, item, widget.onPlayRecitation),
                for (final item in savedCatalog)
                  _catalogTile(context, item, widget.onPlayCatalog),
              ],
            ] else
              FutureBuilder<List<RecitationItem>>(
                future: _downloadedItems,
                builder: (context, snapshot) {
                  final items = snapshot.data ?? const <RecitationItem>[];
                  if (items.isEmpty) {
                    return _LibraryEmpty(
                      text: arabic
                          ? 'لا تنزيلات بعد — حمّل تلاوة لتسمعها دون إنترنت.'
                          : 'No downloads yet — download a recitation to listen offline.',
                    );
                  }
                  return Column(
                    children: [
                      for (final item in items)
                        _recitationTile(
                          context,
                          item,
                          widget.onPlayRecitation,
                          downloaded: true,
                        ),
                    ],
                  );
                },
              ),
            recitationsSectionHead(
              context,
              arabic ? 'إدارة الكاش' : 'Cache management',
            ),
            FutureBuilder<int>(
              future: _totalDownloadBytes,
              builder: (context, snapshot) {
                final bytes = snapshot.data ?? 0;
                final mb = bytes / (1024 * 1024);
                return Container(
                  decoration: BoxDecoration(
                    color: RecitationsPalette.card(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: RecitationsPalette.border(context),
                    ),
                  ),
                  child: ListTile(
                    leading: const Icon(
                      Icons.storage_rounded,
                      color: RecitationsPalette.emerald,
                    ),
                    title: Text('${mb.toStringAsFixed(1)} / 200 MB'),
                    subtitle: Text(
                      arabic
                          ? 'حد كاش الصوتيات الحالي'
                          : 'Current audio cache limit',
                    ),
                    trailing: IconButton(
                      tooltip: arabic
                          ? 'حذف التنزيلات والكاش'
                          : 'Delete downloads and cache',
                      onPressed: bytes == 0
                          ? null
                          : () async {
                              final delete = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text(
                                    arabic
                                        ? 'حذف التنزيلات والكاش؟'
                                        : 'Delete downloads and cache?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: Text(arabic ? 'إلغاء' : 'Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: Text(arabic ? 'حذف' : 'Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (delete == true) {
                                await c.deleteAllDownloads();
                              }
                            },
                      icon: const Icon(Icons.delete_sweep_rounded),
                    ),
                  ),
                );
              },
            ),
            recitationsSectionHead(
              context,
              arabic ? 'المصادر والحقوق' : 'Sources and rights',
            ),
            Container(
              decoration: BoxDecoration(
                color: RecitationsPalette.card(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RecitationsPalette.border(context)),
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.info_outline_rounded,
                  color: RecitationsPalette.emerald,
                ),
                title: Text(
                  arabic
                      ? 'MP3Quran · كتالوج التلاوات v3'
                      : 'MP3Quran · recitations catalog v3',
                ),
                subtitle: Text(
                  arabic
                      ? 'التلاوات تُبث من روابط الكتالوج الموثقة، والبثوث الحية من QuranGo؛ لا صوت محزّم في التطبيق، والتسجيلات ملك قرّائها.'
                      : 'Recitations stream from verified catalog URLs and live radio from QuranGo; no audio is bundled, and recordings belong to their reciters.',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _moreSegment(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: selected ? RecitationsPalette.emerald : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: selected ? Colors.white : RecitationsPalette.muted(context),
        ),
      ),
    ),
  );

  Widget _recitationTile(
    BuildContext context,
    RecitationItem item,
    RecitationPlayCallback onPlay, {
    bool downloaded = false,
  }) {
    final arabic = recitationsIsArabic(context);
    final c = _controller;
    return RecitationRow(
      surah: item.surah,
      title: arabic
          ? quran.getSurahNameArabic(item.surah)
          : quran.getSurahName(item.surah),
      subtitle: arabic ? item.reciter.nameAr : item.reciter.nameEn,
      active: c.current == item,
      favorite: c.favItems.contains(item.key),
      downloaded: downloaded,
      onTap: () => onPlay(item),
      onFavorite: () => c.toggleFavItem(item),
      onDownload: downloaded
          ? () => c.deleteDownload(item)
          : () => c.download(item),
    );
  }

  Widget _catalogTile(
    BuildContext context,
    AudioCatalogItem item,
    CatalogPlayCallback onPlay,
  ) {
    final arabic = recitationsIsArabic(context);
    final c = _controller;
    return RecitationRow(
      surah: item.surah,
      title: catalogTitle(context, item),
      subtitle: arabic ? item.performer : item.titleEn ?? item.performer,
      badge: item.live ? (arabic ? 'بث حي' : 'Live') : null,
      active: c.radioCurrent?.id == item.id,
      favorite: c.catalogFavorites.contains(item.id),
      showDownload: item.surah != null,
      onTap: () => onPlay(item),
      onFavorite: () => c.toggleCatalogFavorite(item.id),
      onDownload: item.surah == null
          ? null
          : () => c.download(RecitationItem(item.edition!, item.surah!)),
    );
  }
}

class _LibraryEmpty extends StatelessWidget {
  final String text;

  const _LibraryEmpty({required this.text});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: RecitationsPalette.card(context),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: RecitationsPalette.border(context)),
    ),
    child: Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: RecitationsPalette.soft(context),
            borderRadius: BorderRadius.circular(24),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.favorite_border_rounded,
            color: RecitationsPalette.emerald,
            size: 27,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.8,
            color: RecitationsPalette.muted(context),
          ),
        ),
      ],
    ),
  );
}
