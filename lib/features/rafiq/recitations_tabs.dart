// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:quran/quran.dart' as quran;

import '../../core/design/thalab_design.dart';
import 'recitations_catalog.dart';
import 'recitations_controller.dart';

typedef CatalogPlayCallback = void Function(AudioCatalogItem item);
typedef RecitationPlayCallback = void Function(RecitationItem item);

bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

String _catalogTitle(BuildContext context, AudioCatalogItem item) {
  if (item.surah != null) {
    return _isArabic(context)
        ? quran.getSurahNameArabic(item.surah!)
        : quran.getSurahName(item.surah!);
  }
  return _isArabic(context) ? item.title : item.titleEn ?? item.title;
}

class MajlisTab extends StatelessWidget {
  final CatalogPlayCallback onPlay;

  const MajlisTab({super.key, required this.onPlay});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
    children: [
      Text(
        _isArabic(context)
            ? 'مجلس القرّاء · جلسات مجوّدة من كتالوج MP3Quran'
            : 'Majlis of reciters · mujawwad sessions from MP3Quran',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 8),
      for (final session in kMajlisSessions)
        Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ExpansionTile(
            leading: CatalogArtwork(
              title: _isArabic(context) ? session.reciterAr : session.reciterEn,
              asset: _sessionArtwork(session.reciterAr),
              size: 46,
            ),
            title: Text(
              _isArabic(context) ? session.reciterAr : session.reciterEn,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                _isArabic(context) ? session.style : 'Mujawwad',
                if (session.year != null)
                  '${session.year}هـ · ${session.occasion}',
                _isArabic(context)
                    ? '${session.surahs.length} سورة · ${session.source}'
                    : '${session.surahs.length} surahs · ${session.source}',
              ].join(' · '),
            ),
            children: [
              for (final surah in session.surahs)
                Builder(
                  builder: (context) {
                    final item = majlisItemFor(session.edition, surah)!;
                    final recitation = RecitationItem(session.edition, surah);
                    final makkah =
                        quran.getPlaceOfRevelation(surah) == 'Makkah';
                    return ListTile(
                      minLeadingWidth: 40,
                      leading: _surahBadge(context, surah),
                      title: Text(
                        _isArabic(context)
                            ? quran.getSurahNameArabic(surah)
                            : quran.getSurahName(surah),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        _isArabic(context)
                            ? 'سورة $surah · ${quran.getVerseCount(surah)} آية · '
                                  '${makkah ? 'مكية' : 'مدنية'} · ${item.source}'
                            : 'Surah $surah · ${quran.getVerseCount(surah)} verses · '
                                  '${makkah ? 'Makkah' : 'Madinah'} · ${item.source}',
                      ),
                      trailing: Wrap(
                        spacing: 0,
                        children: [
                          IconButton(
                            tooltip: _isArabic(context) ? 'تشغيل' : 'Play',
                            onPressed: () => onPlay(item),
                            icon: const Icon(Icons.play_arrow_rounded),
                          ),
                          IconButton(
                            tooltip: _isArabic(context) ? 'تنزيل' : 'Download',
                            onPressed: () => RecitationsController.instance
                                .download(recitation),
                            icon: const Icon(Icons.download_rounded),
                          ),
                          AnimatedBuilder(
                            animation: RecitationsController.instance,
                            builder: (context, _) {
                              final c = RecitationsController.instance;
                              return IconButton(
                                tooltip: _isArabic(context)
                                    ? 'مفضلة'
                                    : 'Favorite',
                                onPressed: () =>
                                    c.toggleCatalogFavorite(item.id),
                                icon: Icon(
                                  c.catalogFavorites.contains(item.id)
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: c.catalogFavorites.contains(item.id)
                                      ? ThalabPalette.orange
                                      : null,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      onTap: () => onPlay(item),
                    );
                  },
                ),
            ],
          ),
        ),
      const SizedBox(height: 10),
      Text(
        _isArabic(context)
            ? 'مرشّحون غير مضافين: أبو العينين شعيشع، كامل يوسف البهتيمي، '
                  'والشحات أنور — لا توجد لهم تسجيلات مطابقة في كتالوج MP3Quran v3 '
                  'المتحقق منه.'
            : 'Excluded candidates: Abu Al-Ainain Shusha, Kamel Youssef Al-Bahtimi, '
                  'and El-Shahat Anwar; no matching recording was present in the '
                  'verified MP3Quran v3 catalog.',
      ),
    ],
  );
}

class TawashihTab extends StatefulWidget {
  final CatalogPlayCallback onPlay;

  const TawashihTab({super.key, required this.onPlay});

  @override
  State<TawashihTab> createState() => _TawashihTabState();
}

class _TawashihTabState extends State<TawashihTab> {
  TawashihCategory _category = TawashihCategory.all;

  @override
  Widget build(BuildContext context) {
    final visible = kTawashihRadios.where(
      (item) => _category == TawashihCategory.all || item.category == _category,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      children: [
        Text(
          _isArabic(context)
              ? 'التواشيح والابتهالات · بثوث حيّة موثّقة'
              : 'Tawashih and ibtihalat · verified live streams',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final category in TawashihCategory.values)
              ChoiceChip(
                label: Text(switch (category) {
                  TawashihCategory.all => _isArabic(context) ? 'الكل' : 'All',
                  TawashihCategory.fajr => _isArabic(context) ? 'فجر' : 'Fajr',
                  TawashihCategory.ramadan =>
                    _isArabic(context) ? 'رمضان' : 'Ramadan',
                  TawashihCategory.madih =>
                    _isArabic(context) ? 'مديح' : 'Madih',
                }),
                selected: _category == category,
                onSelected: (_) => setState(() => _category = category),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _isArabic(context)
                    ? 'لا توجد بثوث موثقة ضمن هذا التصنيف حاليًا.'
                    : 'No verified live stream is currently available in this category.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        for (final item in visible)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: CatalogArtwork(
                title: _catalogTitle(context, item),
                size: 48,
              ),
              title: Text(_catalogTitle(context, item)),
              subtitle: Text(
                '${_isArabic(context) ? item.performer : 'Live radio'} · ${item.source}',
              ),
              trailing: Wrap(
                spacing: 0,
                children: [
                  IconButton(
                    tooltip: _isArabic(context)
                        ? 'تشغيل البث الحي'
                        : 'Play live stream',
                    onPressed: () => widget.onPlay(item),
                    icon: const Icon(Icons.play_arrow_rounded),
                  ),
                  Tooltip(
                    message: _isArabic(context)
                        ? 'بث حي؛ لا يتوفر له تنزيل ثابت'
                        : 'Live stream; no fixed download is available',
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.sensors_rounded, size: 20),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: RecitationsController.instance,
                    builder: (context, _) {
                      final c = RecitationsController.instance;
                      return IconButton(
                        tooltip: _isArabic(context) ? 'مفضلة' : 'Favorite',
                        onPressed: () => c.toggleCatalogFavorite(item.id),
                        icon: Icon(
                          c.catalogFavorites.contains(item.id)
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: c.catalogFavorites.contains(item.id)
                              ? ThalabPalette.orange
                              : null,
                        ),
                      );
                    },
                  ),
                ],
              ),
              onTap: () => widget.onPlay(item),
            ),
          ),
        const SizedBox(height: 14),
        Text(
          _isArabic(context)
              ? 'أسماء مطلوب التحقق من تسجيلاتها'
              : 'Performers awaiting verified recordings',
        ),
        const SizedBox(height: 6),
        for (final performer in kTawashihPerformers)
          ListTile(
            dense: true,
            leading: CatalogArtwork(
              title: _isArabic(context) ? performer.$1 : performer.$2,
              size: 40,
            ),
            title: Text(_isArabic(context) ? performer.$1 : performer.$2),
            subtitle: Text(
              _isArabic(context)
                  ? '${performer.$2} · لم تُضف تسجيلات منفردة قبل توثيق مصدرها وحقوقها'
                  : 'No individual track added before source and rights verification.',
            ),
          ),
        const Divider(),
        Text(
          _isArabic(context)
              ? 'المواد أعلاه بثوث أذكار وإذاعات موضوعية مباشرة من QuranGo، '
                    'وليست تسجيلات منسوبة إلى المنشدين المذكورين. لا تُعرض كلمات '
                    'غير موثقة ولا تُتاح تنزيلات وهمية.'
              : 'These are live QuranGo athkar/thematic radio streams, not recordings '
                    'attributed to the listed performers. No unverified lyrics or fake '
                    'download actions are shown.',
        ),
      ],
    );
  }
}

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
        final history = c.catalogHistory
            .map(catalogItemById)
            .whereType<AudioCatalogItem>()
            .toList();
        final recitationHistory = c.recitationHistory
            .map(RecitationItem.fromKey)
            .whereType<RecitationItem>()
            .toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _libraryHeading(
              context,
              _isArabic(context) ? 'المفضلة' : 'Favorites',
            ),
            if (favorites.isEmpty && savedCatalog.isEmpty)
              _LibraryEmpty(
                text: _isArabic(context)
                    ? 'لم تضف عناصر إلى المفضلة بعد.'
                    : 'No favorites yet.',
              )
            else ...[
              for (final item in favorites)
                _recitationTile(context, item, widget.onPlayRecitation),
              for (final item in savedCatalog)
                _catalogTile(context, item, widget.onPlayCatalog),
            ],
            _libraryHeading(
              context,
              _isArabic(context) ? 'التنزيلات' : 'Downloads',
            ),
            FutureBuilder<List<RecitationItem>>(
              future: _downloadedItems,
              builder: (context, snapshot) {
                final items = snapshot.data ?? const <RecitationItem>[];
                if (items.isEmpty) {
                  return _LibraryEmpty(
                    text: _isArabic(context)
                        ? 'لا توجد تلاوات منزّلة على الجهاز.'
                        : 'No recitations are downloaded.',
                  );
                }
                return Column(
                  children: [
                    for (final item in items)
                      _recitationTile(context, item, widget.onPlayRecitation),
                  ],
                );
              },
            ),
            _libraryHeading(
              context,
              _isArabic(context) ? 'أكمل الاستماع' : 'Listening history',
            ),
            if (c.resume == null &&
                history.isEmpty &&
                recitationHistory.isEmpty)
              _LibraryEmpty(
                text: _isArabic(context)
                    ? 'سيظهر سجل الاستماع هنا.'
                    : 'Your listening history will appear here.',
              )
            else ...[
              if (c.resume != null)
                _recitationTile(
                  context,
                  c.resume!.item,
                  widget.onPlayRecitation,
                ),
              for (final item in recitationHistory.take(12))
                _recitationTile(context, item, widget.onPlayRecitation),
              for (final item in history.take(12))
                _catalogTile(context, item, widget.onPlayCatalog),
            ],
            _libraryHeading(
              context,
              _isArabic(context) ? 'إدارة الكاش' : 'Cache management',
            ),
            FutureBuilder<int>(
              future: _totalDownloadBytes,
              builder: (context, snapshot) {
                final bytes = snapshot.data ?? 0;
                final mb = bytes / (1024 * 1024);
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.storage_rounded),
                    title: Text('${mb.toStringAsFixed(1)} / 200 MB'),
                    subtitle: Text(
                      _isArabic(context)
                          ? 'حدّ كاش الصوتيات الحالي'
                          : 'Current audio cache limit',
                    ),
                    trailing: IconButton(
                      tooltip: _isArabic(context)
                          ? 'حذف التنزيلات والكاش'
                          : 'Delete downloads and cache',
                      onPressed: bytes == 0
                          ? null
                          : () async {
                              final delete = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text(
                                    _isArabic(context)
                                        ? 'حذف التنزيلات والكاش؟'
                                        : 'Delete downloads and cache?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: Text(
                                        _isArabic(context) ? 'إلغاء' : 'Cancel',
                                      ),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: Text(
                                        _isArabic(context) ? 'حذف' : 'Delete',
                                      ),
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
            _libraryHeading(
              context,
              _isArabic(context) ? 'المصادر والحقوق' : 'Sources and rights',
            ),
            Card(
              child: ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text(
                  _isArabic(context)
                      ? 'MP3Quran · كتالوج التلاوات v3'
                      : 'MP3Quran · recitations catalog v3',
                ),
                subtitle: Text(
                  _isArabic(context)
                      ? 'تلاوات المجالس تُبث من الروابط المدرجة في الكتالوج. '
                            'البثوث الحية من QuranGo؛ لا صوت محزّم في التطبيق.'
                      : 'Majlis streams use the catalog URLs. Live radio is from '
                            'QuranGo; no audio is bundled in the app.',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _libraryHeading(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w800),
    ),
  );

  Widget _recitationTile(
    BuildContext context,
    RecitationItem item,
    RecitationPlayCallback onPlay,
  ) => Card(
    margin: const EdgeInsets.symmetric(vertical: 3),
    child: ListTile(
      leading: _surahBadge(null, item.surah),
      title: Text(
        _isArabic(context)
            ? quran.getSurahNameArabic(item.surah)
            : quran.getSurahName(item.surah),
      ),
      subtitle: Text(
        _isArabic(context) ? item.reciter.nameAr : item.reciter.nameEn,
      ),
      trailing: const Icon(Icons.play_arrow_rounded),
      onTap: () => onPlay(item),
    ),
  );

  Widget _catalogTile(
    BuildContext context,
    AudioCatalogItem item,
    CatalogPlayCallback onPlay,
  ) => Card(
    margin: const EdgeInsets.symmetric(vertical: 3),
    child: ListTile(
      leading: CatalogArtwork(
        title: item.performer,
        asset: item.artworkAsset,
        size: 44,
      ),
      title: Text(
        _catalogTitle(context, item),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        _isArabic(context) ? item.performer : item.titleEn ?? item.performer,
      ),
      trailing: const Icon(Icons.play_arrow_rounded),
      onTap: () => onPlay(item),
    ),
  );
}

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
  Widget build(BuildContext context) {
    Widget ornament() => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: ThalabPalette.recitationsNavy,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(
          color: ThalabPalette.orange.withValues(alpha: 0.75),
          width: 1.4,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        title.characters.first,
        style: TextStyle(
          color: ThalabPalette.ivory,
          fontWeight: FontWeight.w900,
          fontSize: size * 0.42,
        ),
      ),
    );
    if (asset == null) return ornament();
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: Image.asset(
        asset!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => ornament(),
      ),
    );
  }
}

Widget _surahBadge(BuildContext? context, int number) => Container(
  width: 40,
  height: 40,
  decoration: BoxDecoration(
    color: ThalabPalette.orange.withValues(alpha: 0.18),
    borderRadius: BorderRadius.circular(12),
  ),
  alignment: Alignment.center,
  child: Text('$number', style: const TextStyle(fontWeight: FontWeight.w800)),
);

String? _sessionArtwork(String name) => switch (name) {
  'محمود خليل الحصري' => 'assets/images/reciters/husary.jpg',
  'عبد الباسط عبد الصمد' => 'assets/images/reciters/abdulbasit.jpg',
  _ => null,
};

class _LibraryEmpty extends StatelessWidget {
  final String text;

  const _LibraryEmpty({required this.text});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}
