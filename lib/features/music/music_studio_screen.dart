import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/tab_back_guard.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'music_controller.dart';
import 'music_models.dart';
import 'music_sheets.dart';
import 'voice_recorder_screen.dart';

// نصدّر هذه الأنواع لأن ملفات أخرى (المزيد/المعرض) كانت تستوردها من هنا.
export 'audio_trimmer_screen.dart' show AudioTrimmerStudioScreen;
export 'music_models.dart' show ThalabAudioTrack, cleanAudioTitle;

class MusicStudioScreen extends StatefulWidget {
  /// 0 كل الصوتيات • 1 المجلدات • 2 المفضلة • 3 القوائم • 4 التسجيلات والمستخرج
  final int initialTabIndex;
  const MusicStudioScreen({super.key, this.initialTabIndex = 0});

  @override
  State<MusicStudioScreen> createState() => _MusicStudioScreenState();
}

class _MusicStudioScreenState extends State<MusicStudioScreen> with WidgetsBindingObserver {
  final MusicController c = MusicController.instance;
  final TextEditingController _search = TextEditingController();
  StreamSubscription<String>? _msgSub;

  static const List<String> _tabs = <String>[
    'كل الصوتيات',
    'المجلدات',
    'المفضلة',
    'قوائم التشغيل',
    'التسجيلات والمستخرج',
  ];
  static const List<IconData> _tabIcons = <IconData>[
    Icons.library_music_rounded,
    Icons.folder_rounded,
    Icons.favorite_rounded,
    Icons.queue_music_rounded,
    Icons.mic_rounded,
  ];

  int _tab = 0;
  String _query = '';
  String _sort = 'newest';
  String? _folder;
  String? _playlist;
  String? _smart; // recent | top
  final Set<String> _selected = <String>{};

  bool get _selecting => _selected.isNotEmpty;
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _border => _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tab = widget.initialTabIndex.clamp(0, _tabs.length - 1);
    c.init();
    _msgSub = c.messages.listen((m) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));
    });
    SharedPreferences.getInstance().then((p) {
      final s = p.getString('audio_sort');
      if (s != null && mounted) setState(() => _sort = s);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _msgSub?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) c.loadLibrary(silent: true);
  }

  // ------------------------------------------------------------------
  // القوائم المشتقة
  // ------------------------------------------------------------------
  bool get _inSubView =>
      (_tab == 1 && _folder != null) || (_tab == 3 && (_playlist != null || _smart != null));

  bool get _showsTrackList =>
      !((_tab == 1 && _folder == null) || (_tab == 3 && _playlist == null && _smart == null));

  List<ThalabAudioTrack> _visibleTracks() {
    List<ThalabAudioTrack> base;
    var keepOrder = false;
    if (_tab == 1 && _folder != null) {
      base = c.tracks.where((t) => t.folder == _folder).toList();
    } else if (_tab == 2) {
      base = c.favoriteTracks;
    } else if (_tab == 3 && _playlist != null) {
      base = c.playlistTracks(_playlist!);
      keepOrder = true;
    } else if (_tab == 3 && _smart == 'recent') {
      base = c.recentTracks;
      keepOrder = true;
    } else if (_tab == 3 && _smart == 'top') {
      base = c.topTracks;
      keepOrder = true;
    } else if (_tab == 4) {
      base = c.tracks.where((t) => t.sourceType == 'recording' || t.sourceType == 'extracted').toList();
    } else {
      base = List<ThalabAudioTrack>.from(c.tracks);
    }

    final q = normalizeArabic(_query.trim());
    if (q.isNotEmpty) {
      base = base.where((t) {
        return normalizeArabic(c.titleOf(t)).contains(q) ||
            normalizeArabic(t.subtitle).contains(q) ||
            normalizeArabic(t.folder).contains(q);
      }).toList();
    }

    if (!keepOrder) {
      switch (_sort) {
        case 'oldest':
          base.sort((a, b) => a.dateAdded.compareTo(b.dateAdded));
          break;
        case 'name':
          base.sort((a, b) => normalizeArabic(c.titleOf(a)).compareTo(normalizeArabic(c.titleOf(b))));
          break;
        case 'duration':
          base.sort((a, b) => b.durationSeconds.compareTo(a.durationSeconds));
          break;
        case 'shortest':
          base.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
          break;
        case 'artist':
          base.sort((a, b) {
            final r = normalizeArabic(a.subtitle).compareTo(normalizeArabic(b.subtitle));
            return r != 0 ? r : normalizeArabic(c.titleOf(a)).compareTo(normalizeArabic(c.titleOf(b)));
          });
          break;
        case 'plays':
          base.sort((a, b) => (c.playCounts[b.id] ?? 0).compareTo(c.playCounts[a.id] ?? 0));
          break;
        default:
          base.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
      }
    }
    return base;
  }

  Map<String, List<ThalabAudioTrack>> _folderGroups() {
    final groups = <String, List<ThalabAudioTrack>>{};
    for (final t in c.tracks) {
      groups.putIfAbsent(t.folder, () => <ThalabAudioTrack>[]).add(t);
    }
    return groups;
  }

  String get _title {
    if (_tab == 1 && _folder != null) return _folder!;
    if (_tab == 3 && _playlist != null) return _playlist!;
    if (_tab == 3 && _smart == 'recent') return 'آخر ما استمعت إليه';
    if (_tab == 3 && _smart == 'top') return 'الأكثر استماعاً';
    return 'الصوتيات (${c.tracks.length})';
  }

  void _backOut() {
    setState(() {
      _folder = null;
      _playlist = null;
      _smart = null;
    });
  }

  // ------------------------------------------------------------------
  // الاختيار المتعدد
  // ------------------------------------------------------------------
  void _toggleSelect(String id) {
    Haptics.mediumImpact();
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  List<ThalabAudioTrack> _selectedTracks() => c.tracks.where((t) => _selected.contains(t.id)).toList();

  Future<void> _openRecorder() async {
    await c.pause();
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const VoiceRecorderScreen()),
    );
    if (mounted) await c.loadLibrary(silent: true);
  }

  Future<void> _setSort(String s) async {
    setState(() => _sort = s);
    final p = await SharedPreferences.getInstance();
    await p.setString('audio_sort', s);
  }

  // ------------------------------------------------------------------
  // البناء
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final tracks = _showsTrackList ? _visibleTracks() : <ThalabAudioTrack>[];
        final hasMini = c.current != null;
        TabBackGuard.mark(
          2,
          _selecting || (_inSubView && Navigator.canPop(context) == false),
        );
        return PopScope(
          canPop: !_selecting && !(_inSubView && Navigator.canPop(context) == false),
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            if (_selecting) {
              setState(_selected.clear);
            } else if (_inSubView) {
              _backOut();
            }
          },
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: _selecting ? _buildSelectionBar() : _buildAppBar(),
            body: c.isLoading && c.tracks.isEmpty
                ? const Center(child: CircularProgressIndicator(color: ThalabTheme.foxOrange))
                : Column(
                    children: [
                      if (!_inSubView) _buildQuickCards(),
                      _buildSearchField(),
                      _buildTabsRow(),
                      const SizedBox(height: 6),
                      if (_showsTrackList && tracks.isNotEmpty) _buildSummaryStrip(tracks),
                      Expanded(child: _buildBody(tracks, hasMini)),
                    ],
                  ),
            bottomSheet: hasMini ? _buildMiniPlayer() : null,
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      leading: _inSubView
          ? IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: _backOut)
          : null,
      title: Text(_title),
      actions: [
        if (_tab == 3 && _playlist != null)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: ThalabTheme.foxOrange),
            onSelected: (v) async {
              final name = _playlist!;
              if (v == 'rename') {
                final n = await askPlaylistName(context, initial: name);
                if (n == null || n.isEmpty) return;
                final ok = await c.renamePlaylist(name, n);
                if (ok && mounted) setState(() => _playlist = n);
              } else if (v == 'delete') {
                await _confirmDeletePlaylist(name);
                if (mounted && !c.playlists.containsKey(name)) _backOut();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('إعادة تسمية القائمة')),
              PopupMenuItem(value: 'delete', child: Text('حذف القائمة')),
            ],
          ),
        PopupMenuButton<String>(
          tooltip: 'ترتيب',
          icon: const Icon(Icons.sort_rounded, color: ThalabTheme.foxOrange),
          color: _cardBg,
          initialValue: _sort,
          onSelected: _setSort,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'newest', child: Text('الأحدث إضافة')),
            PopupMenuItem(value: 'oldest', child: Text('الأقدم إضافة')),
            PopupMenuItem(value: 'name', child: Text('أبجدياً (أ - ي)')),
            PopupMenuItem(value: 'duration', child: Text('الأطول مدة')),
            PopupMenuItem(value: 'shortest', child: Text('الأقصر مدة')),
            PopupMenuItem(value: 'artist', child: Text('حسب المؤدي')),
            PopupMenuItem(value: 'plays', child: Text('الأكثر استماعاً')),
          ],
        ),
        IconButton(
          tooltip: 'تحديث المكتبة',
          icon: const Icon(Icons.refresh_rounded, color: ThalabTheme.foxOrange),
          onPressed: () => c.loadLibrary(),
        ),
        AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[c.sleepLeft, c.sleepLabel]),
          builder: (context, _) => IconButton(
            tooltip: 'مؤقّت النوم',
            icon: Icon(Icons.bedtime_rounded,
                color: c.sleepActive ? ThalabTheme.foxOrange : thalabMuted(context)),
            onPressed: () => showSleepSheet(context),
          ),
        ),
      ],
    );
  }

  PreferredSizeWidget _buildSelectionBar() {
    final sel = _selectedTracks();
    return AppBar(
      leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(_selected.clear)),
      title: Text('تم تحديد ${_selected.length}'),
      actions: [
        IconButton(
          tooltip: 'تحديد الكل',
          icon: const Icon(Icons.select_all_rounded, color: ThalabTheme.foxOrange),
          onPressed: () => setState(() => _selected.addAll(_visibleTracks().map((t) => t.id))),
        ),
        IconButton(
          tooltip: 'تشغيل المحدد',
          icon: const Icon(Icons.play_arrow_rounded, color: ThalabTheme.foxOrange),
          onPressed: () {
            c.playList(sel, 0);
            setState(_selected.clear);
          },
        ),
        IconButton(
          tooltip: 'إضافة لقائمة تشغيل',
          icon: const Icon(Icons.playlist_add_rounded, color: ThalabTheme.foxOrange),
          onPressed: () async {
            await showAddToPlaylistSheet(context, sel);
            if (mounted) setState(_selected.clear);
          },
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: ThalabTheme.foxOrange),
          onSelected: (v) async {
            if (v == 'queue') {
              for (final t in sel) {
                c.addToQueue(t);
              }
            } else if (v == 'fav') {
              await c.setFavorites(sel.map((t) => t.id), true);
            } else if (v == 'unfav') {
              await c.setFavorites(sel.map((t) => t.id), false);
            } else if (v == 'share') {
              await Share.shareXFiles(sel.map((t) => XFile(t.path)).toList());
            } else if (v == 'export') {
              final n = await c.exportToMusicFolder(sel);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('تم حفظ $n ملف في Music/Thalab Recordings ✓')),
                );
              }
            } else if (v == 'delete') {
              final done = await confirmDeleteTracks(context, sel);
              if (!done) return;
            }
            if (mounted) setState(_selected.clear);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'queue', child: Text('إضافة للطابور')),
            PopupMenuItem(value: 'fav', child: Text('إضافة للمفضلة')),
            PopupMenuItem(value: 'unfav', child: Text('إزالة من المفضلة')),
            PopupMenuItem(value: 'share', child: Text('مشاركة')),
            PopupMenuItem(value: 'export', child: Text('حفظ نسخة في Music')),
            PopupMenuItem(value: 'delete', child: Text('حذف', style: TextStyle(color: Colors.redAccent))),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickCards() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: _TopActionCard(
              title: 'مسجل الصوت',
              subtitle: 'تسجيل وقص وتحرير',
              icon: Icons.mic_rounded,
              accent: const Color(0xFFEF4444),
              emoji: '🎙️',
              onTap: _openRecorder,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[c.sleepLeft, c.sleepLabel]),
              builder: (context, _) => _TopActionCard(
                title: 'وضع الاسترخاء',
                subtitle: c.sleepActive
                    ? (c.sleepAtTrackEnd
                        ? 'حتى نهاية المقطع'
                        : '${c.sleepLabel.value} • ${fmtClockSeconds(c.sleepLeft.value)}')
                    : 'مؤقّت النوم والتركيز',
                icon: Icons.spa_rounded,
                accent: const Color(0xFF14B8A6),
                emoji: '🌿',
                onTap: () => showRelaxSheet(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: TextField(
        controller: _search,
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: _folder != null ? 'ابحث داخل $_folder...' : 'ابحث بالاسم أو المجلد أو المؤدي...',
          hintStyle: TextStyle(fontSize: 12.5, color: thalabMuted(context)),
          prefixIcon: const Icon(Icons.search_rounded, color: ThalabTheme.foxOrange),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _search.clear();
                    setState(() => _query = '');
                  },
                )
              : null,
          filled: true,
          fillColor: _cardBg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: _border)),
          enabledBorder:
              OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: _border)),
        ),
      ),
    );
  }

  Widget _buildTabsRow() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
          final active = _tab == idx;
          return ChoiceChip(
            avatar: Icon(_tabIcons[idx], size: 16, color: active ? Colors.white : ThalabTheme.foxOrange),
            label: Text(
              _tabs[idx],
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : null,
              ),
            ),
            showCheckmark: false,
            selected: active,
            selectedColor: ThalabTheme.foxOrange,
            backgroundColor: _cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: active ? ThalabTheme.foxOrange : _border),
            ),
            onSelected: (_) => setState(() {
              _tab = idx;
              _folder = null;
              _playlist = null;
              _smart = null;
              _selected.clear();
            }),
          );
        },
      ),
    );
  }

  Widget _buildSummaryStrip(List<ThalabAudioTrack> tracks) {
    final secs = tracks.fold<int>(0, (a, t) => a + t.durationSeconds);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${tracks.length} مقطع${secs > 0 ? ' • ${fmtTotalArabic(secs)}' : ''}',
              style: TextStyle(color: thalabMuted(context), fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          _PillButton(
            icon: Icons.play_arrow_rounded,
            label: 'تشغيل',
            onTap: () => c.playList(tracks, 0),
          ),
          const SizedBox(width: 8),
          _PillButton(
            icon: Icons.shuffle_rounded,
            label: 'عشوائي',
            onTap: () => c.playShuffled(tracks),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(List<ThalabAudioTrack> tracks, bool hasMini) {
    final bottomPad = (Navigator.canPop(context) ? 24.0 : 110.0) + (hasMini ? 76.0 : 0.0);
    if (_tab == 1 && _folder == null) return _buildFolders(bottomPad);
    if (_tab == 3 && _playlist == null && _smart == null) return _buildPlaylists(bottomPad);
    if (tracks.isEmpty) return _buildEmpty();
    return RefreshIndicator(
      color: ThalabTheme.foxOrange,
      onRefresh: () => c.loadLibrary(silent: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
        itemCount: tracks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, idx) {
          final t = tracks[idx];
          final isCur = c.current?.id == t.id;
          return FadeSlideIn(
            delay: Duration(milliseconds: 20 + (idx < 8 ? idx : 8) * 30),
            child: _TrackTile(
              track: t,
              title: c.titleOf(t),
              isCurrent: isCur,
              isPlaying: isCur && c.playing.value,
              isFav: c.favorites.contains(t.id),
              selected: _selected.contains(t.id),
              selectionMode: _selecting,
              onTap: () {
                if (_selecting) {
                  _toggleSelect(t.id);
                } else if (isCur) {
                  c.togglePlay();
                } else {
                  c.playList(tracks, idx);
                }
              },
              onLongPress: () => _toggleSelect(t.id),
              onFav: () => c.toggleFavorite(t.id),
              onMenu: () => showTrackMenu(context, t, inPlaylist: (_tab == 3) ? _playlist : null),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmpty() {
    if (c.permissionDenied && c.tracks.isEmpty) {
      return FoxEmptyState(
        mood: FoxMood.listening,
        title: 'نحتاج إذن الوصول للصوتيات',
        subtitle: 'اسمح للثعلب بقراءة ملفاتك الصوتية ليعرضها لك هنا.',
        action: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: ThalabTheme.foxOrange),
          onPressed: () => c.loadLibrary(),
          icon: const Icon(Icons.lock_open_rounded),
          label: const Text('منح الإذن'),
        ),
      );
    }
    String title = 'لا توجد ملفات صوتية في هذا القسم';
    String sub = 'جرّب تغيير البحث أو إعادة فحص صوتيات الجهاز.';
    if (_tab == 2) {
      title = 'لا توجد مقاطع مفضلة بعد';
      sub = 'اضغط على القلب بجانب أي مقطع ليظهر هنا.';
    } else if (_tab == 3) {
      title = 'القائمة فارغة';
      sub = 'أضف مقاطع من قائمة الخيارات ⋮ بجانب أي مقطع.';
    } else if (_tab == 4) {
      title = 'لا توجد تسجيلات أو مقاطع مستخرجة';
      sub = 'سجّل صوتك من "مسجل الصوت" أو استخرج الصوت من فيديو في المعرض.';
    }
    return FoxEmptyState(
      mood: FoxMood.listening,
      title: title,
      subtitle: sub,
      action: OutlinedButton.icon(
        onPressed: () => c.loadLibrary(),
        icon: const Icon(Icons.refresh_rounded, color: ThalabTheme.foxOrange),
        label: const Text('إعادة فحص صوتيات الجهاز', style: TextStyle(color: ThalabTheme.foxOrange)),
      ),
    );
  }

  // ------------------------------------------------------------------
  // المجلدات
  // ------------------------------------------------------------------
  Widget _buildFolders(double bottomPad) {
    final groups = _folderGroups();
    final q = normalizeArabic(_query.trim());
    final names = groups.keys.where((n) => q.isEmpty || normalizeArabic(n).contains(q)).toList()
      ..sort((a, b) => groups[b]!.length.compareTo(groups[a]!.length));
    if (names.isEmpty) {
      return const FoxEmptyState(
        mood: FoxMood.listening,
        title: 'لا توجد مجلدات صوتية',
        subtitle: 'المجلدات بتتكوّن تلقائياً من أماكن ملفاتك على الجهاز.',
      );
    }
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
      itemCount: names.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.05,
      ),
      itemBuilder: (context, idx) {
        final name = names[idx];
        final list = groups[name]!;
        final colors = audioCoverColors(name);
        final secs = list.fold<int>(0, (a, t) => a + t.durationSeconds);
        return FadeSlideIn(
          delay: Duration(milliseconds: 30 + (idx < 8 ? idx : 8) * 40),
          child: PressableScale(
            onTap: () => setState(() => _folder = name),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [BoxShadow(color: colors[0].withOpacity(0.3), blurRadius: 14, offset: const Offset(0, 6))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _FolderMosaic(tracks: list),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => c.playList(list, 0),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: Colors.white.withOpacity(0.25), shape: BoxShape.circle),
                          child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14.5, height: 1.3)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      '${tracksCountAr(list.length)}${secs > 0 ? ' • ${fmtTotalArabic(secs)}' : ''}',
                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------
  // قوائم التشغيل
  // ------------------------------------------------------------------
  Future<void> _confirmDeletePlaylist(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف قائمة التشغيل؟'),
        content: Text('ستُحذف "$name" نهائياً، والمقاطع نفسها ستبقى في مكتبتك.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    Haptics.mediumImpact();
    await c.deletePlaylist(name);
  }

  Widget _buildPlaylists(double bottomPad) {
    final names = c.playlists.keys.toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad),
      children: [
        Row(
          children: [
            Expanded(
              child: _SmartCard(
                icon: Icons.history_rounded,
                title: 'آخر ما استمعت إليه',
                count: c.recentTracks.length,
                color: const Color(0xFF2563EB),
                onTap: () => setState(() => _smart = 'recent'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SmartCard(
                icon: Icons.trending_up_rounded,
                title: 'الأكثر استماعاً',
                count: c.topTracks.length,
                color: const Color(0xFF7C3AED),
                onTap: () => setState(() => _smart = 'top'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            side: const BorderSide(color: ThalabTheme.foxOrange),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () async {
            final n = await askPlaylistName(context);
            if (n == null || n.isEmpty) return;
            final ok = await c.createPlaylist(n);
            if (!ok && mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الاسم مستخدم بالفعل')));
            }
          },
          icon: const Icon(Icons.add_rounded, color: ThalabTheme.foxOrange),
          label: const Text('إنشاء قائمة تشغيل جديدة',
              style: TextStyle(color: ThalabTheme.foxOrange, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 12),
        if (names.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: FoxEmptyState(
              mood: FoxMood.listening,
              title: 'لا توجد قوائم تشغيل بعد 🎵',
              subtitle: 'أنشئ قائمة لمقاطعك المفضلة، وسأحفظها لك هنا.',
            ),
          )
        else
          ...names.map((name) {
            final list = c.playlistTracks(name);
            final secs = list.fold<int>(0, (a, t) => a + t.durationSeconds);
            return PressableScale(
              onTap: () => setState(() => _playlist = name),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [ThalabTheme.foxOrange.withOpacity(_isDark ? 0.18 : 0.09), _cardBg],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: ThalabTheme.foxOrange.withOpacity(0.25)),
                ),
                child: Row(
                  children: [
                    _FolderMosaic(tracks: list, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                          const SizedBox(height: 2),
                          Text('${tracksCountAr(list.length)}${secs > 0 ? ' • ${fmtTotalArabic(secs)}' : ''}',
                              style: TextStyle(fontSize: 12, color: thalabMuted(context))),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'تشغيل',
                      icon: const Icon(Icons.play_circle_fill_rounded, color: ThalabTheme.foxOrange, size: 32),
                      onPressed: () {
                        if (list.isEmpty) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(const SnackBar(content: Text('هذه القائمة لا تحتوي على مقاطع متاحة الآن')));
                        } else {
                          c.playList(list, 0);
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'حذف القائمة',
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                      onPressed: () => _confirmDeletePlaylist(name),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // ------------------------------------------------------------------
  // المشغّل المصغّر
  // ------------------------------------------------------------------
  Widget _buildMiniPlayer() {
    final t = c.current;
    if (t == null) return const SizedBox.shrink();
    final bottom = Navigator.canPop(context) ? 12.0 : 92.0;
    return GestureDetector(
      onTap: () => showFullPlayer(context),
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) < -200) showFullPlayer(context);
      },
      child: Container(
        margin: EdgeInsets.fromLTRB(14, 0, 14, bottom),
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
        decoration: BoxDecoration(
          color: _isDark ? ThalabTheme.darkCardSurface : ThalabTheme.darkSlate,
          borderRadius: BorderRadius.circular(22),
          border: _isDark ? Border.all(color: ThalabTheme.darkBorder) : null,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.22), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: c.playing,
                  builder: (context, p, _) =>
                      FoxMascot(size: 40, mood: p ? FoxMood.happy : FoxMood.listening, showBadge: false),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.titleOf(t),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                      ValueListenableBuilder<Duration>(
                        valueListenable: c.position,
                        builder: (context, pos, _) => ValueListenableBuilder<Duration>(
                          valueListenable: c.duration,
                          builder: (context, dur, _) => Text(
                            '\u200E${fmtDurationShort(pos)} / ${fmtDurationShort(dur)}',
                            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 24),
                  onPressed: c.previous,
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: c.playing,
                  builder: (context, p, _) => IconButton(
                    icon: Icon(p ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 30),
                    onPressed: c.togglePlay,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 24),
                  onPressed: () => c.next(),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'إغلاق المشغّل',
                  icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
                  onPressed: c.stopAndClear,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: ValueListenableBuilder<Duration>(
                  valueListenable: c.position,
                  builder: (context, pos, _) => ValueListenableBuilder<Duration>(
                    valueListenable: c.duration,
                    builder: (context, dur, _) => LinearProgressIndicator(
                      value: dur.inMilliseconds == 0
                          ? 0.0
                          : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0).toDouble(),
                      minHeight: 3,
                      backgroundColor: Colors.white.withOpacity(0.18),
                      valueColor: const AlwaysStoppedAnimation<Color>(ThalabTheme.foxOrange),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// عناصر مساعدة
// =====================================================================
class _TrackTile extends StatelessWidget {
  final ThalabAudioTrack track;
  final String title;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFav;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onFav;
  final VoidCallback onMenu;

  const _TrackTile({
    required this.track,
    required this.title,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFav,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onFav,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final border = dark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    final colors = track.sourceType == 'recording'
        ? <Color>[ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight]
        : audioCoverColors(track.title);
    final dur = track.durationSeconds > 0 ? fmtClockSeconds(track.durationSeconds) : '';
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withOpacity(0.18)
              : isCurrent
                  ? ThalabTheme.foxOrange.withOpacity(0.1)
                  : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: (selected || isCurrent) ? ThalabTheme.foxOrange : border),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [BoxShadow(color: colors[0].withOpacity(0.28), blurRadius: 8, offset: const Offset(0, 3))],
              ),
              child: Center(
                child: (!selected && isCurrent && isPlaying)
                    ? const _EqualizerBars()
                    : Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : (track.sourceType == 'recording' ? Icons.mic_rounded : Icons.music_note_rounded),
                        color: Colors.white,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: isCurrent ? ThalabTheme.foxOrange : null,
                      )),
                  const SizedBox(height: 2),
                  Text('${track.folder}${dur.isEmpty ? '' : ' • $dur'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: thalabMuted(context))),
                ],
              ),
            ),
            if (!selectionMode) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: 20, color: isFav ? Colors.redAccent : thalabMuted(context)),
                onPressed: onFav,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.more_vert_rounded, size: 20, color: thalabMuted(context)),
                onPressed: onMenu,
              ),
            ] else
              const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}

class _TopActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String emoji;
  final VoidCallback onTap;

  const _TopActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.emoji,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return PressableScale(
      onTap: onTap,
      child: Container(
        height: 92,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [accent.withOpacity(isDark ? 0.24 : 0.14), theme.cardColor],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: accent.withOpacity(isDark ? 0.34 : 0.28)),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -6,
              bottom: -12,
              child: Opacity(opacity: 0.16, child: Text(emoji, style: const TextStyle(fontSize: 58))),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: accent.withOpacity(0.18), shape: BoxShape.circle),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                  const Spacer(),
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: thalabMuted(context), fontSize: 10.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _PillButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: ThalabTheme.foxOrange.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ThalabTheme.foxOrange.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: ThalabTheme.foxOrange),
            const SizedBox(width: 4),
            Text(label,
                style: const TextStyle(color: ThalabTheme.foxOrange, fontWeight: FontWeight.w800, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _SmartCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final int count;
  final Color color;
  final VoidCallback onTap;
  const _SmartCard({
    required this.icon,
    required this.title,
    required this.count,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color, color.withOpacity(0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(height: 10),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
            const SizedBox(height: 2),
            Text(tracksCountAr(count), style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

/// غلاف المجلد/القائمة: موزايك من أول 4 مقاطع
class _FolderMosaic extends StatelessWidget {
  final List<ThalabAudioTrack> tracks;
  final double size;
  const _FolderMosaic({required this.tracks, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final picks = tracks.take(4).map((t) => audioCoverColors(t.title)).toList();
    Widget tile(List<Color> c) => Expanded(
          child: Container(
            margin: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: c, begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        );
    List<Color> at(int i) => picks.length > i ? picks[i] : picks.first;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(12)),
      child: picks.isEmpty
          ? const Icon(Icons.folder_rounded, color: ThalabTheme.foxOrange, size: 22)
          : picks.length == 1
              ? Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: picks.first),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 20),
                )
              : Column(
                  children: [
                    Expanded(child: Row(children: [tile(at(0)), tile(at(1))])),
                    Expanded(child: Row(children: [tile(at(2)), tile(at(3))])),
                  ],
                ),
    );
  }
}

/// موجات صوت متحركة تظهر على المقطع الذي يعمل الآن.
class _EqualizerBars extends StatefulWidget {
  const _EqualizerBars();

  @override
  State<_EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<_EqualizerBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List<Widget>.generate(4, (i) {
            final h = 6 + 16 * (0.5 + 0.5 * math.sin(2 * math.pi * (_c.value + i * 0.23)));
            return Container(
              width: 4,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
            );
          }),
        );
      },
    );
  }
}
