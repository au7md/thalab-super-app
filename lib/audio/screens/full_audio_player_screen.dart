import 'package:flutter/material.dart';
import '../models/audio_track_model.dart';
import '../widgets/audio_theme.dart';

class FullAudioPlayerScreen extends StatefulWidget {
  final AudioTrack track;
  final ValueChanged<AudioTrack> onTrackUpdated;

  const FullAudioPlayerScreen({
    super.key,
    required this.track,
    required this.onTrackUpdated,
  });

  @override
  State<FullAudioPlayerScreen> createState() => _FullAudioPlayerScreenState();
}

class _FullAudioPlayerScreenState extends State<FullAudioPlayerScreen> {
  late AudioTrack _track;
  bool _isPlaying = true;
  double _speed = 1.0;
  double _currentSeconds = 45.0;

  @override
  void initState() {
    super.initState();
    _track = widget.track;
    _currentSeconds = _track.lastPosition.inSeconds.toDouble().clamp(0, _track.duration.inSeconds.toDouble());
  }

  void _addBookmark() {
    final pos = Duration(seconds: _currentSeconds.toInt());
    final newBookmark = AudioBookmark(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      label: 'علامة مرجعية #${_track.bookmarks.length + 1}',
      position: pos,
    );
    final updated = _track.copyWith(bookmarks: [..._track.bookmarks, newBookmark]);
    setState(() => _track = updated);
    widget.onTrackUpdated(updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم حفظ علامة مرجعية عند ${newBookmark.formattedPosition}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxSeconds = _track.duration.inSeconds.toDouble().clamp(1.0, double.infinity);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AudioTheme.darkPlayerBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: const Text('المشغل الصوتي'),
          actions: [
            IconButton(
              icon: const Icon(Icons.bookmark_add_outlined, color: AudioTheme.brandOrange),
              tooltip: 'إضافة علامة مرجعية عند هذه الثانية',
              onPressed: _addBookmark,
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [AudioTheme.brandOrange, Color(0xFF9A3412)],
                  ),
                  boxShadow: [
                    BoxShadow(color: AudioTheme.brandOrange.withOpacity(0.35), blurRadius: 30),
                  ],
                ),
                child: const Icon(Icons.graphic_eq, size: 84, color: Colors.white),
              ),
              const SizedBox(height: 28),
              Text(
                _track.title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(_track.folder, style: const TextStyle(color: Colors.white60, fontSize: 14)),
              const SizedBox(height: 24),
              Slider(
                value: _currentSeconds.clamp(0, maxSeconds),
                min: 0,
                max: maxSeconds,
                activeColor: AudioTheme.brandOrange,
                inactiveColor: Colors.white24,
                onChanged: (v) => setState(() => _currentSeconds = v),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${(_currentSeconds ~/ 60).toString().padLeft(2, '0')}:${(_currentSeconds.toInt() % 60).toString().padLeft(2, '0')}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  Text(_track.formattedDuration, style: const TextStyle(color: Colors.white70)),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: const Icon(Icons.replay_10, color: Colors.white, size: 32),
                    onPressed: () => setState(() => _currentSeconds = (_currentSeconds - 10).clamp(0, maxSeconds)),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _isPlaying = !_isPlaying),
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: AudioTheme.brandOrange,
                      child: Icon(
                        _isPlaying ? Icons.pause : Icons.play_arrow,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.forward_10, color: Colors.white, size: 32),
                    onPressed: () => setState(() => _currentSeconds = (_currentSeconds + 10).clamp(0, maxSeconds)),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // أزرار السرعة المريحة والواضحة
              Wrap(
                spacing: 8,
                children: [0.75, 1.0, 1.25, 1.5, 2.0].map((spd) {
                  final active = _speed == spd;
                  return ChoiceChip(
                    label: Text('${spd}x'),
                    selected: active,
                    selectedColor: AudioTheme.brandOrange,
                    labelStyle: TextStyle(color: active ? Colors.white : Colors.white70),
                    onSelected: (_) => setState(() => _speed = spd),
                  );
                }).toList(),
              ),
              if (_track.bookmarks.isNotEmpty) ...[
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'العلامات المرجعية (${_track.bookmarks.length}):',
                    style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _track.bookmarks.map((b) {
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ActionChip(
                          avatar: const Icon(Icons.bookmark, size: 15, color: AudioTheme.brandOrange),
                          label: Text('${b.label} (${b.formattedPosition})'),
                          onPressed: () {
                            setState(() => _currentSeconds = b.position.inSeconds.toDouble().clamp(0, maxSeconds));
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
