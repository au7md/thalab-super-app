import 'dart:async';

// material_ui migration is blocked: google_fonts and flutter_localizations
// still return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/arabic_text.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../music/music_controller.dart';
import '../music/music_models.dart' hide normalizeArabic;
import 'gallery_organize.dart';
import 'gallery_private_album.dart';
import 'media_thumb_cache.dart';
import 'photo_stories.dart';
import '../../core/design/thalab_design.dart';

/// شاشة «قصصي» (G3): وصفات عرض شرائح محفوظة تُحلّ بالاسم على
/// مكتبة الجهاز الحالي، وعرض داخل التطبيق بموسيقى من المكتبة.
/// لا تصدير فيديو (مرحلة لاحقة) — مشاركة الإطار الحالي كصورة
/// حقيقية هي التصدير الصادق المتاح اليوم.
class PhotoStoriesScreen extends StatefulWidget {
  const PhotoStoriesScreen({super.key});

  @override
  State<PhotoStoriesScreen> createState() => _PhotoStoriesScreenState();
}

class _AlbumChoice {
  final AssetPathEntity path;
  final int count;
  const _AlbumChoice(this.path, this.count);
}

class _PhotoStoriesScreenState extends State<PhotoStoriesScreen> {
  bool _loading = true;
  bool _hasPermission = false;
  List<PhotoStoryRecipe> _stories = const <PhotoStoryRecipe>[];
  List<_AlbumChoice> _albums = const <_AlbumChoice>[];
  GalleryTags _tags = GalleryTags.empty;
  Set<String> _favoriteIds = const <String>{};
  List<AssetEntity> _recentImages = const <AssetEntity>[];

  // «ألبومي الخاص» (G5): المخفي لا يدخل أي قصة — لا مصدر ألبوم
  // مخفي، ولا عنصر مخفي عبر وسم/مفضلة/ذكريات.
  Set<String> _hiddenIds = const <String>{};

  final MusicController _music = MusicController.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final stories = decodePhotoStories(prefs.getString(photoStoriesPrefsKey));
    final tags = GalleryTags.decode(prefs.getString(galleryTagsPrefsKey));
    final favorites =
        (prefs.getStringList('gallery_favorite_ids') ?? const <String>[])
            .toSet();
    final private = PrivateAlbumStore.decode(
      prefs.getStringList(PrivateAlbumStore.assetIdsKey),
      prefs.getStringList(PrivateAlbumStore.albumIdsKey),
    );
    // مكتبة الموسيقى لاختيار المقطع وحلّ وصفات مستعادة بالاسم.
    await _music.init();

    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.isAuth && !ps.hasAccess) {
      if (!mounted) return;
      setState(() {
        _stories = stories;
        _tags = tags;
        _favoriteIds = favorites;
        _hasPermission = false;
        _loading = false;
      });
      return;
    }
    try {
      final filter = FilterOptionGroup(
        orders: <OrderOption>[
          const OrderOption(type: OrderOptionType.createDate, asc: false),
        ],
      );
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        filterOption: filter,
      );
      final albums = <_AlbumChoice>[];
      final hiddenIds = {...private.assetIds};
      AssetPathEntity? allPath;
      for (final p in paths) {
        if (p.isAll) {
          allPath = p;
          continue;
        }
        if (private.albumIds.contains(p.id)) {
          final count = await p.assetCountAsync;
          if (count > 0) {
            final members = await p.getAssetListRange(start: 0, end: count);
            hiddenIds.addAll(members.map((a) => a.id));
          }
          continue;
        }
        if (albums.length >= 60) continue;
        albums.add(_AlbumChoice(p, await p.assetCountAsync));
      }
      albums.sort((a, b) => b.count.compareTo(a.count));
      var recent = const <AssetEntity>[];
      if (allPath != null) {
        final total = await allPath.assetCountAsync;
        final end = total > 1000 ? 1000 : total;
        if (end > 0) {
          recent = (await allPath.getAssetListRange(start: 0, end: end))
              .where((a) => !hiddenIds.contains(a.id))
              .toList();
        }
      }
      if (!mounted) return;
      setState(() {
        _stories = stories;
        _tags = tags;
        _favoriteIds = favorites;
        _albums = albums;
        _hiddenIds = hiddenIds;
        _recentImages = recent;
        _hasPermission = true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stories = stories;
        _tags = tags;
        _favoriteIds = favorites;
        _hasPermission = true;
        _loading = false;
      });
    }
  }

  Future<void> _saveStories(List<PhotoStoryRecipe> stories) async {
    final prefs = await SharedPreferences.getInstance();
    if (stories.isEmpty) {
      await prefs.remove(photoStoriesPrefsKey);
    } else {
      await prefs.setString(photoStoriesPrefsKey, encodePhotoStories(stories));
    }
    if (mounted) setState(() => _stories = stories);
  }

  PhotoStoryResolution _resolve(PhotoStoryRecipe recipe) => resolvePhotoStory(
        recipe,
        albumNames: _albums.map((a) => a.path.name),
        tagNames: _tags.allTags.map((t) => t.tag),
        trackKeys: _music.tracks.map(
          (t) => storyTrackKeyOf(_music.titleOf(t), t.durationSeconds),
        ),
      );

  ThalabAudioTrack? _trackFor(PhotoStoryRecipe recipe) {
    if (!recipe.hasTrack) return null;
    for (final t in _music.tracks) {
      if (storyTrackKeyOf(_music.titleOf(t), t.durationSeconds) ==
          recipe.trackKey) {
        return t;
      }
    }
    return null;
  }

  /// صور مصدر الوصفة من مكتبة هذا الجهاز فعلًا، بسقف العرض.
  Future<List<AssetEntity>> _assetsFor(PhotoStoryRecipe recipe) async {
    switch (recipe.sourceKind) {
      case StorySourceKind.album:
        final wanted = normalizeArabic(recipe.sourceName.trim());
        for (final album in _albums) {
          if (normalizeArabic(album.path.name.trim()) == wanted) {
            final total = await album.path.assetCountAsync;
            final end = total > photoStorySlidesCap + 1
                ? photoStorySlidesCap + 1
                : total;
            if (end <= 0) return const <AssetEntity>[];
            return (await album.path.getAssetListRange(start: 0, end: end))
                .where((a) => !_hiddenIds.contains(a.id))
                .toList();
          }
        }
        return const <AssetEntity>[];
      case StorySourceKind.tag:
        return _assetsByIds(_tags.assetIdsForTag(recipe.sourceName));
      case StorySourceKind.favorites:
        return _assetsByIds(_favoriteIds);
      case StorySourceKind.memory:
        final metas = _recentImages
            .map(
              (a) => GalleryAssetMeta(
                id: a.id,
                title: a.title ?? '',
                isVideo: false,
                created: a.createDateTime,
                width: a.width,
                height: a.height,
              ),
            )
            .toList();
        final ids = galleryMemoriesOnThisDay(
          metas,
          today: DateTime.now(),
        ).map((m) => m.id).toSet();
        return _recentImages.where((a) => ids.contains(a.id)).toList();
    }
  }

  Future<List<AssetEntity>> _assetsByIds(Set<String> ids) async {
    final byId = <String, AssetEntity>{for (final a in _recentImages) a.id: a};
    final out = <AssetEntity>[];
    for (final id in ids) {
      if (_hiddenIds.contains(id)) continue;
      if (out.length > photoStorySlidesCap) break;
      final known = byId[id];
      if (known != null) {
        out.add(known);
        continue;
      }
      // وسم/مفضلة أقدم من نافذة التحميل: تُجلب بمعرّفها مباشرة.
      final fetched = await AssetEntity.fromId(id);
      if (fetched != null && fetched.type == AssetType.image) {
        out.add(fetched);
      }
    }
    out.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    return out;
  }

  Future<void> _play(PhotoStoryRecipe recipe) async {
    final l10n = AppLocalizations.of(context);
    final resolution = _resolve(recipe);
    if (!resolution.sourceFound) {
      thalabToast(context, l10n.storiesSourceMissing(recipe.sourceName));
      return;
    }
    final assets = await _assetsFor(recipe);
    if (!mounted) return;
    if (assets.isEmpty) {
      thalabToast(context, l10n.storiesNoPhotos);
      return;
    }
    final track = _trackFor(recipe);
    if (recipe.hasTrack && track == null) {
      // تقرير صريح قبل العرض: القصة تعمل، والموسيقى مفقودة هنا.
      thalabToast(context, l10n.storiesTrackMissing(recipe.trackTitle));
    }
    final ordered = orderStorySlides<AssetEntity>(
      assets,
      shuffle: recipe.shuffle,
      seed: recipe.id.hashCode,
    );
    if (ordered.truncated) {
      thalabToast(context, l10n.storiesTruncated(photoStorySlidesCap));
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _StoryPlayerScreen(
          recipe: recipe,
          slides: ordered.slides,
          track: track,
        ),
      ),
    );
  }

  Future<void> _delete(PhotoStoryRecipe recipe) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.storiesDeleteTitle),
        content: Text(l10n.storiesDeleteBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _saveStories(removePhotoStory(_stories, recipe.id));
    if (mounted) thalabToast(context, l10n.storiesDeleted);
  }

  Future<void> _create() async {
    final recipe = await Navigator.of(context).push<PhotoStoryRecipe>(
      MaterialPageRoute<PhotoStoryRecipe>(
        builder: (_) =>
            _StoryCreateScreen(albums: _albums, tags: _tags, music: _music),
      ),
    );
    if (recipe == null || !mounted) return;
    final next = upsertPhotoStory(_stories, recipe);
    if (next == null) {
      thalabToast(context, AppLocalizations.of(context).storiesCapReached);
      return;
    }
    await _saveStories(next);
    if (mounted) {
      thalabToast(context, AppLocalizations.of(context).storiesSaved);
    }
  }

  String _sourceLabel(AppLocalizations l10n, PhotoStoryRecipe recipe) =>
      switch (recipe.sourceKind) {
        StorySourceKind.album =>
          '${l10n.storiesSourceAlbum}: ${recipe.sourceName}',
        StorySourceKind.tag => '${l10n.storiesSourceTag}: ${recipe.sourceName}',
        StorySourceKind.memory => l10n.storiesSourceMemory,
        StorySourceKind.favorites => l10n.storiesSourceFavorites,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: GallerySunny.background(context),
      appBar: AppBar(title: Text(l10n.storiesTitle)),
      floatingActionButton: _hasPermission
          ? FloatingActionButton.extended(
              backgroundColor: GallerySunny.orange,
              foregroundColor: GallerySunny.ink,
              onPressed: _create,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.storiesNew),
            )
          : null,
      body: _loading
          ? const ThalabLoading()
          : !_hasPermission
              ? FoxEmptyState(
                  mood: FoxMood.camera,
                  title: l10n.storiesPermissionTitle,
                  subtitle: l10n.storiesPermissionSub,
                  action: FilledButton.icon(
                    onPressed: () {
                      setState(() => _loading = true);
                      _load();
                    },
                    icon: const Icon(Icons.lock_open_rounded),
                    label: Text(l10n.storiesGrantPermission),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  children: <Widget>[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(
                              Icons.slideshow_rounded,
                              color: GallerySunny.readable(context, GallerySunny.orange),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(l10n.storiesIntro)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_stories.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 48),
                        child: FoxEmptyState(
                          mood: FoxMood.camera,
                          title: l10n.storiesEmptyTitle,
                          subtitle: l10n.storiesEmptySub,
                        ),
                      )
                    else
                      for (final recipe in _stories) ...<Widget>[
                        _storyCard(l10n, recipe),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
    );
  }

  Widget _storyCard(AppLocalizations l10n, PhotoStoryRecipe recipe) {
    final resolution = _resolve(recipe);
    final warnings = <String>[
      if (!resolution.sourceFound) l10n.storiesSourceMissing(recipe.sourceName),
      if (resolution.trackWanted && !resolution.trackFound)
        l10n.storiesTrackMissing(recipe.trackTitle),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.auto_stories_rounded,
              color: GallerySunny.readable(context, GallerySunny.orange),
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    recipe.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    <String>[
                      _sourceLabel(l10n, recipe),
                      if (recipe.hasTrack) recipe.trackTitle,
                      l10n.storiesInterval(recipe.intervalSeconds),
                    ].join(' • '),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: thalabMuted(context),
                    ),
                  ),
                  for (final w in warnings)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        w,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.storiesPlay,
              icon: Icon(
                Icons.play_circle_fill_rounded,
                color: GallerySunny.readable(context, GallerySunny.orange),
                size: 34,
              ),
              onPressed: resolution.sourceFound ? () => _play(recipe) : null,
            ),
            IconButton(
              tooltip: l10n.commonDelete,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _delete(recipe),
            ),
          ],
        ),
      ),
    );
  }
}

/// إنشاء وصفة قصة: مصدر صور + مقطع من قوائم/مكتبة الموسيقى +
/// إيقاع وخلط. الحفظ وصفة بالاسم فقط (انظر photo_stories.dart).
class _StoryCreateScreen extends StatefulWidget {
  final List<_AlbumChoice> albums;
  final GalleryTags tags;
  final MusicController music;

  const _StoryCreateScreen({
    required this.albums,
    required this.tags,
    required this.music,
  });

  @override
  State<_StoryCreateScreen> createState() => _StoryCreateScreenState();
}

class _StoryCreateScreenState extends State<_StoryCreateScreen> {
  StorySourceKind _kind = StorySourceKind.album;
  String _sourceName = '';
  ThalabAudioTrack? _track;
  int _interval = photoStoryIntervalDefaultSec;
  bool _shuffle = false;
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _sourceReady => switch (_kind) {
        StorySourceKind.album ||
        StorySourceKind.tag =>
          _sourceName.trim().isNotEmpty,
        StorySourceKind.memory || StorySourceKind.favorites => true,
      };

  String _defaultName(AppLocalizations l10n) => switch (_kind) {
        StorySourceKind.album || StorySourceKind.tag => _sourceName,
        StorySourceKind.memory => l10n.storiesSourceMemory,
        StorySourceKind.favorites => l10n.storiesSourceFavorites,
      };

  void _save() {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().millisecondsSinceEpoch;
    final name =
        _name.text.trim().isEmpty ? _defaultName(l10n) : _name.text.trim();
    Navigator.of(context).pop(
      PhotoStoryRecipe(
        id: 'story_$now',
        name: name,
        sourceKind: _kind,
        sourceName: switch (_kind) {
          StorySourceKind.album || StorySourceKind.tag => _sourceName.trim(),
          StorySourceKind.memory || StorySourceKind.favorites => '',
        },
        trackTitle: _track == null ? '' : widget.music.titleOf(_track!),
        trackDurationSeconds: _track?.durationSeconds ?? 0,
        intervalSeconds: _interval,
        shuffle: _shuffle,
        createdAtMs: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final music = widget.music;
    // مقاطع القوائم أولًا موسومة بقائمتها (اختيار المقطع من قوائم
    // الموسيقى كما في التصميم)، ثم بقية المكتبة بلا تكرار.
    final playlistTracks = <(ThalabAudioTrack, String)>[];
    final inPlaylist = <String>{};
    for (final name in music.playlists.keys) {
      for (final t in music.playlistTracks(name)) {
        if (inPlaylist.add(t.id)) playlistTracks.add((t, name));
      }
    }
    final libraryTracks =
        music.tracks.where((t) => !inPlaylist.contains(t.id)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.storiesNew)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          TextField(
            controller: _name,
            maxLength: photoStoryNameMaxLength,
            decoration: InputDecoration(labelText: l10n.storiesNameLabel),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.storiesPickSource,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final kind in StorySourceKind.values)
                ChoiceChip(
                  label: Text(switch (kind) {
                    StorySourceKind.album => l10n.storiesSourceAlbum,
                    StorySourceKind.tag => l10n.storiesSourceTag,
                    StorySourceKind.memory => l10n.storiesSourceMemory,
                    StorySourceKind.favorites => l10n.storiesSourceFavorites,
                  }),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() {
                    _kind = kind;
                    _sourceName = '';
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ..._sourceChoices(l10n),
          const SizedBox(height: 16),
          Text(
            l10n.storiesPickTrack,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          RadioListTile<ThalabAudioTrack?>(
            value: null,
            // ignore: deprecated_member_use
            groupValue: _track,
            // ignore: deprecated_member_use
            onChanged: (v) => setState(() => _track = v),
            title: Text(l10n.storiesNoTrack),
            contentPadding: EdgeInsets.zero,
          ),
          if (music.tracks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.storiesNoTracks,
                style: TextStyle(color: thalabMuted(context)),
              ),
            ),
          for (final (track, playlist) in playlistTracks.take(50))
            _trackTile(track, l10n.storiesFromPlaylist(playlist)),
          for (final track in libraryTracks.take(50)) _trackTile(track, null),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(child: Text(l10n.storiesInterval(_interval))),
              Expanded(
                flex: 2,
                child: Slider(
                  value: _interval.toDouble(),
                  min: photoStoryIntervalMinSec.toDouble(),
                  max: photoStoryIntervalMaxSec.toDouble(),
                  divisions:
                      photoStoryIntervalMaxSec - photoStoryIntervalMinSec,
                  label: '$_interval',
                  onChanged: (v) => setState(() => _interval = v.round()),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.storiesShuffle),
            value: _shuffle,
            onChanged: (v) => setState(() => _shuffle = v),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: GallerySunny.orange,
            ),
            onPressed: _sourceReady ? _save : null,
            icon: const Icon(Icons.save_rounded),
            label: Text(l10n.storiesSave),
          ),
        ],
      ),
    );
  }

  Widget _trackTile(ThalabAudioTrack track, String? subtitle) {
    return RadioListTile<ThalabAudioTrack?>(
      value: track,
      // ignore: deprecated_member_use
      groupValue: _track,
      // ignore: deprecated_member_use
      onChanged: (v) => setState(() => _track = v),
      title: Text(
        widget.music.titleOf(track),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: subtitle == null ? null : Text(subtitle),
      secondary: Text(
        fmtDurationShort(Duration(seconds: track.durationSeconds)),
      ),
      contentPadding: EdgeInsets.zero,
    );
  }

  List<Widget> _sourceChoices(AppLocalizations l10n) {
    switch (_kind) {
      case StorySourceKind.album:
        if (widget.albums.isEmpty) {
          return <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.storiesNoAlbums,
                style: TextStyle(color: thalabMuted(context)),
              ),
            ),
          ];
        }
        return <Widget>[
          for (final album in widget.albums)
            RadioListTile<String>(
              value: album.path.name,
              // ignore: deprecated_member_use
              groupValue: _sourceName,
              // ignore: deprecated_member_use
              onChanged: (v) => setState(() => _sourceName = v ?? ''),
              title: Text(
                album.path.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              secondary: Text(l10n.storiesPhotosCount(album.count)),
              contentPadding: EdgeInsets.zero,
            ),
        ];
      case StorySourceKind.tag:
        final tags = widget.tags.allTags;
        if (tags.isEmpty) {
          return <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.storiesNoTags,
                style: TextStyle(color: thalabMuted(context)),
              ),
            ),
          ];
        }
        return <Widget>[
          for (final t in tags)
            RadioListTile<String>(
              value: t.tag,
              // ignore: deprecated_member_use
              groupValue: _sourceName,
              // ignore: deprecated_member_use
              onChanged: (v) => setState(() => _sourceName = v ?? ''),
              title: Text(t.tag, maxLines: 1, overflow: TextOverflow.ellipsis),
              secondary: Text(l10n.storiesPhotosCount(t.count)),
              contentPadding: EdgeInsets.zero,
            ),
        ];
      case StorySourceKind.memory:
      case StorySourceKind.favorites:
        return const <Widget>[];
    }
  }
}

/// مشغّل العرض: شرائح بمؤقّت الإيقاع، انتقالات لغة الحركة
/// الموحدة (تختفي مع تقليل الحركة)، وموسيقى القصة عبر مشغّل
/// التطبيق الواحد — تتوقف عند إغلاق العرض إن كانت هي الجارية.
class _StoryPlayerScreen extends StatefulWidget {
  final PhotoStoryRecipe recipe;
  final List<AssetEntity> slides;
  final ThalabAudioTrack? track;

  const _StoryPlayerScreen({
    required this.recipe,
    required this.slides,
    required this.track,
  });

  @override
  State<_StoryPlayerScreen> createState() => _StoryPlayerScreenState();
}

class _StoryPlayerScreenState extends State<_StoryPlayerScreen>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _playing = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
    final track = widget.track;
    if (track != null) {
      MusicController.instance.playList(
        <ThalabAudioTrack>[track],
        0,
        exactOrder: true,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    // موسيقى بدأها العرض تتوقف معه؛ موسيقى أخرى للمستخدم لا تُمسّ
    // لأن المقارنة بمعرّف مقطع القصة نفسه.
    final music = MusicController.instance;
    if (widget.track != null &&
        music.current?.id == widget.track!.id &&
        music.playing.value) {
      music.togglePlay();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _timer?.cancel();
    } else if (_playing) {
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (widget.slides.length < 2) return;
    _timer = Timer.periodic(
      Duration(seconds: widget.recipe.intervalSeconds),
      (_) => _step(forward: true),
    );
  }

  void _step({required bool forward}) {
    if (!mounted) return;
    setState(() {
      _index = nextStoryIndex(_index, widget.slides.length, forward: forward);
    });
  }

  void _toggle() {
    setState(() => _playing = !_playing);
    if (_playing) {
      _startTimer();
    } else {
      _timer?.cancel();
    }
    Haptics.selectionClick();
  }

  Future<void> _shareFrame() async {
    final l10n = AppLocalizations.of(context);
    try {
      final asset = widget.slides[_index];
      final file = await asset.originFile ?? await asset.file;
      if (file == null) throw StateError('no file');
      await Share.shareXFiles(<XFile>[XFile(file.path)]);
    } catch (_) {
      if (mounted) thalabToast(context, l10n.storiesShareFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final slide = widget.slides[_index];
    final duration = ThalabMotion.effective(context, ThalabMotion.entrance);
    return Scaffold(
      backgroundColor: GallerySunny.night,
      appBar: AppBar(
        backgroundColor: GallerySunny.night,
        foregroundColor: Colors.white,
        title: Text(widget.recipe.name),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.storiesShareFrame,
            icon: const Icon(Icons.share_rounded),
            onPressed: _shareFrame,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: GestureDetector(
              onHorizontalDragEnd: (details) {
                final v = details.primaryVelocity ?? 0;
                if (v.abs() < 200) return;
                // اتجاه السحب يُقرأ بجهة الشاشة لا بلغة الواجهة:
                // سحب لليسار = التالية في العرضين.
                _step(forward: v < 0);
              },
              onTap: _toggle,
              child: Semantics(
                label: l10n.storiesSlideSemantic(
                  _index + 1,
                  widget.slides.length,
                ),
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: ThalabMotion.enter,
                  switchOutCurve: ThalabMotion.exit,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 1.04,
                        end: 1.0,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: SizedBox.expand(
                    key: ValueKey<String>(slide.id),
                    child: AssetThumb(
                      asset: slide,
                      size: 900,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.track != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                '${l10n.storiesNowPlaying(MusicController.instance.titleOf(widget.track!))}'
                ' • ${l10n.storiesMusicPausedOnExit}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          SafeArea(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                IconButton(
                  tooltip: l10n.storiesPrevious,
                  iconSize: 36,
                  color: Colors.white,
                  icon: const Icon(Icons.skip_previous_rounded),
                  onPressed: () => _step(forward: false),
                ),
                IconButton(
                  tooltip: _playing ? l10n.storiesPause : l10n.storiesResume,
                  iconSize: 48,
                  color: Colors.white,
                  icon: Icon(
                    _playing
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_fill_rounded,
                  ),
                  onPressed: _toggle,
                ),
                IconButton(
                  tooltip: l10n.storiesNext,
                  iconSize: 36,
                  color: Colors.white,
                  icon: const Icon(Icons.skip_next_rounded),
                  onPressed: () => _step(forward: true),
                ),
                const SizedBox(width: 16),
                Text(
                  '${_index + 1} / ${widget.slides.length}',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
