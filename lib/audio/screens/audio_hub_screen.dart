import 'package:flutter/material.dart';
import '../models/audio_track_model.dart';
import '../services/audio_engine_service.dart';
import '../widgets/audio_theme.dart';
import 'full_audio_player_screen.dart';
import 'audio_studio_screen.dart';

class AudioHubScreen extends StatefulWidget {
  const AudioHubScreen({super.key});

  @override
  State<AudioHubScreen> createState() => _AudioHubScreenState();
}

class _AudioHubScreenState extends State<AudioHubScreen> {
  String _selectedTab = 'الكل';
  String _searchQuery = '';
  String _sortBy = 'الأحدث إضافة';
  EqualizerPreset _eqPreset = EqualizerPreset.voiceBoost;
  final SleepTimerController _sleepController = SleepTimerController();
  Duration _sleepRemaining = Duration.zero;

  final List<AudioTrack> _tracks = [
    AudioTrack(
      id: '1',
      title: 'سورة النمل كاملة • تلاوة خاشعة',
      folder: 'قرآن كريم',
      duration: const Duration(minutes: 18, seconds: 25),
      addedAt: DateTime(2026, 12, 2),
      playCount: 14,
      isFavorite: true,
      lastPosition: const Duration(minutes: 4, seconds: 12),
      bookmarks: const [
        AudioBookmark(id: 'b1', label: 'قصة سليمان عليه السلام', position: Duration(minutes: 3, seconds: 40)),
      ],
    ),
    AudioTrack(
      id: '2',
      title: 'مقطع مستخرج • تلاوة سورة الإسراء',
      folder: 'مستخرج من الفيديو',
      duration: const Duration(minutes: 1, seconds: 43),
      addedAt: DateTime(2026, 12, 1),
      playCount: 9,
      isExtractedFromVideo: true,
    ),
    AudioTrack(
      id: '3',
      title: 'خاطرة صباحية • تسجيل صوتي',
      folder: 'Thalab Recordings',
      duration: const Duration(minutes: 2, seconds: 15),
      addedAt: DateTime(2026, 12, 2),
      playCount: 3,
    ),
    AudioTrack(
      id: '4',
      title: 'نغمة رنين هادئة',
      folder: 'نغمات',
      duration: const Duration(seconds: 19),
      addedAt: DateTime(2026, 11, 20),
      playCount: 22,
    ),
  ];

  late AudioTrack _currentTrack = _tracks.first;
  bool _isPlaying = false;

  List<AudioTrack> get _visibleTracks {
    final filtered = _tracks.where((t) {
      if (_searchQuery.isNotEmpty &&
          !t.title.contains(_searchQuery) &&
          !t.folder.contains(_searchQuery)) {
        return false;
      }
      if (_selectedTab == 'التلاوات') return t.folder == 'قرآن كريم';
      if (_selectedTab == 'التسجيلات') return t.folder == 'Thalab Recordings';
      if (_selectedTab == 'مستخرج من الفيديو') return t.isExtractedFromVideo;
      if (_selectedTab == 'المفضلة') return t.isFavorite;
      return true;
    }).toList();

    if (_sortBy == 'أبجدياً (أ - ي)') {
      filtered.sort((a, b) => a.title.compareTo(b.title));
    } else if (_sortBy == 'الأطول مدة') {
      filtered.sort((a, b) => b.duration.compareTo(a.duration));
    } else if (_sortBy == 'الأكثر استماعاً') {
      filtered.sort((a, b) => b.playCount.compareTo(a.playCount));
    } else {
      filtered.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    }
    return filtered;
  }

  // بديل نظيف وغير متداخل للقائمة المنسدلة للترتيب
  void _openSortSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ترتيب الصوتيات حسب', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...['الأحدث إضافة', 'أبجدياً (أ - ي)', 'الأطول مدة', 'الأكثر استماعاً'].map((option) {
                return RadioListTile<String>(
                  title: Text(option),
                  value: option,
                  groupValue: _sortBy,
                  activeColor: AudioTheme.brandOrange,
                  onChanged: (val) {
                    setState(() => _sortBy = val!);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  // مركز الاسترخاء ومؤقت النوم الموحد مع التلاشي التدريجي
  void _openZenSleepSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(Icons.spa, color: AudioTheme.zenTeal),
                  SizedBox(width: 8),
                  Text('مركز الاسترخاء ومؤقت النوم الذكي', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'يخفض الصوت تدريجياً خلال آخر 30 ثانية لإيقاف التشغيل بنعومة دون إزعاج.',
                style: TextStyle(color: AudioTheme.textMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [15, 25, 30, 45, 60].map((mins) {
                  return ActionChip(
                    avatar: const Icon(Icons.timer_outlined, size: 16),
                    label: Text('$mins دقيقة'),
                    onPressed: () {
                      _sleepController.start(
                        duration: Duration(minutes: mins),
                        onTick: (rem, vol) {
                          if (mounted) setState(() => _sleepRemaining = rem);
                        },
                        onComplete: () {
                          if (mounted) {
                            setState(() {
                              _isPlaying = false;
                              _sleepRemaining = Duration.zero;
                            });
                          }
                        },
                      );
                      setState(() => _isPlaying = true);
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تم تفعيل مؤقت النوم ($mins دقيقة) مع التلاشي التدريجي')),
                      );
                    },
                  );
                }).toList(),
              ),
              if (_sleepController.isActive) ...[
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () {
                    _sleepController.cancel();
                    setState(() => _sleepRemaining = Duration.zero);
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.stop_circle_outlined, color: Colors.red),
                  label: const Text('إلغاء المؤقت النشط', style: TextStyle(color: Colors.red)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // معادل الصوت الذكي (Equalizer)
  void _openEqualizerSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('معادل الصوت الذكي (Equalizer)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...EqualizerPreset.values.map((preset) {
                return RadioListTile<EqualizerPreset>(
                  title: Text(preset.label),
                  value: preset,
                  groupValue: _eqPreset,
                  activeColor: AudioTheme.brandOrange,
                  onChanged: (val) {
                    setState(() => _eqPreset = val!);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _visibleTracks;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AudioTheme.warmCream,
        appBar: AppBar(
          backgroundColor: AudioTheme.warmCream,
          elevation: 0,
          title: const Text(
            'الصوتيات',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AudioTheme.textDark, fontWeight: FontWeight.bold, fontSize: 20),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.graphic_eq, color: AudioTheme.brandOrange),
              tooltip: 'معادل الصوت',
              onPressed: _openEqualizerSheet,
            ),
            IconButton(
              icon: const Icon(Icons.sort, color: AudioTheme.textDark),
              tooltip: 'ترتيب القائمة',
              onPressed: _openSortSheet,
            ),
          ],
        ),
        body: Column(
          children: [
            // 1. بطاقتا الاستوديو الصوتي ومركز الاسترخاء الموحد
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: _TopActionTile(
                      title: 'استوديو التسجيل',
                      subtitle: 'تسجيل وقص ونغمات',
                      icon: Icons.mic,
                      color: AudioTheme.brandOrange,
                      onTap: () async {
                        final newTrack = await Navigator.push<AudioTrack>(
                          context,
                          MaterialPageRoute(builder: (_) => const AudioStudioScreen()),
                        );
                        if (newTrack != null) {
                          setState(() => _tracks.insert(0, newTrack));
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TopActionTile(
                      title: 'الاسترخاء والنوم',
                      subtitle: _sleepController.isActive
                          ? 'متبقي ${_sleepRemaining.inMinutes}:${(_sleepRemaining.inSeconds % 60).toString().padLeft(2, '0')}'
                          : 'مؤقت وتلاشي ذكي',
                      icon: Icons.spa,
                      color: AudioTheme.zenTeal,
                      onTap: _openZenSleepSheet,
                    ),
                  ),
                ],
              ),
            ),

            // 2. شريط البحث
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextField(
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'ابحث بالتلاوة أو التسجيل أو المجلد...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
            ),

            // 3. تبويبات التصنيف الكاملة (بدون أي بتر في النصوص)
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                children: ['الكل', 'التلاوات', 'التسجيلات', 'مستخرج من الفيديو', 'المفضلة'].map((tab) {
                  final active = _selectedTab == tab;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(tab),
                      selected: active,
                      selectedColor: AudioTheme.brandOrange,
                      labelStyle: TextStyle(
                        color: active ? Colors.white : AudioTheme.textDark,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _selectedTab = tab),
                    ),
                  );
                }).toList(),
              ),
            ),

            // 4. قائمة المقاطع الصوتية
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
                itemCount: tracks.length,
                itemBuilder: (context, index) {
                  final track = tracks[index];
                  final isCurrent = track.id == _currentTrack.id;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    elevation: isCurrent ? 2 : 0.5,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isCurrent ? AudioTheme.brandOrange : Colors.grey.shade200,
                      ),
                    ),
                    child: ListTile(
                      onTap: () {
                        setState(() {
                          _currentTrack = track;
                          _isPlaying = true;
                        });
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FullAudioPlayerScreen(
                              track: track,
                              onTrackUpdated: (updated) {
                                setState(() {
                                  final idx = _tracks.indexWhere((e) => e.id == updated.id);
                                  if (idx != -1) _tracks[idx] = updated;
                                  _currentTrack = updated;
                                });
                              },
                            ),
                          ),
                        );
                      },
                      leading: CircleAvatar(
                        backgroundColor: isCurrent
                            ? AudioTheme.brandOrange
                            : AudioTheme.brandOrange.withOpacity(0.12),
                        child: Icon(
                          track.isExtractedFromVideo
                              ? Icons.video_library_outlined
                              : (track.folder == 'Thalab Recordings' ? Icons.mic : Icons.music_note),
                          color: isCurrent ? Colors.white : AudioTheme.brandOrange,
                        ),
                      ),
                      title: Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                      ),
                      subtitle: Text(
                        '${track.folder} • ${track.formattedDuration}',
                        style: const TextStyle(fontSize: 12, color: AudioTheme.textMuted),
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          track.isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: track.isFavorite ? Colors.redAccent : Colors.grey,
                        ),
                        onPressed: () {
                          setState(() {
                            final idx = _tracks.indexWhere((e) => e.id == track.id);
                            if (idx != -1) {
                              _tracks[idx] = _tracks[idx].copyWith(isFavorite: !_tracks[idx].isFavorite);
                            }
                          });
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),

        // 5. المشغل المصغر العائم (Floating Mini-Player)
        bottomSheet: GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => FullAudioPlayerScreen(
                  track: _currentTrack,
                  onTrackUpdated: (updated) {
                    setState(() {
                      final idx = _tracks.indexWhere((e) => e.id == updated.id);
                      if (idx != -1) _tracks[idx] = updated;
                      _currentTrack = updated;
                    });
                  },
                ),
              ),
            );
          },
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AudioTheme.darkPlayerBg,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 12),
              ],
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AudioTheme.brandOrange,
                  child: Icon(Icons.graphic_eq, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _currentTrack.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                      Text(
                        '${_currentTrack.folder} • اضغط لفتح المشغل الكامل',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white60, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    _isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
                    color: AudioTheme.brandOrange,
                    size: 38,
                  ),
                  onPressed: () => setState(() => _isPlaying = !_isPlaying),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _TopActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color,
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AudioTheme.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
