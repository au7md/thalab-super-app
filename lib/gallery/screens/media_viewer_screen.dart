import 'package:flutter/material.dart';
import '../models/media_item_model.dart';
import '../widgets/gallery_theme.dart';
import '../services/thumbnail_and_bridge_service.dart';
import 'media_studio_screen.dart';

class MediaViewerScreen extends StatefulWidget {
  final MediaItem item;
  final VoidCallback onToggleFavorite;

  const MediaViewerScreen({
    super.key,
    required this.item,
    required this.onToggleFavorite,
  });

  @override
  State<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends State<MediaViewerScreen> {
  bool _chromeVisible = true;
  late bool _isFav;
  double _playbackSpeed = 1.0;

  @override
  void initState() {
    super.initState();
    _isFav = widget.item.isFavorite;
  }

  void _showDetailsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: GalleryTheme.studioSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('تفاصيل الملف', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text('الاسم: ${widget.item.name}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 6),
              Text('الحجم: ${widget.item.formattedSize}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 6),
              Text('المسار: ${widget.item.path}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.item.type == MediaType.video;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: _chromeVisible
            ? AppBar(
                backgroundColor: Colors.black.withOpacity(0.6),
                foregroundColor: Colors.white,
                title: Text(
                  widget.item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15),
                ),
                actions: [
                  if (isVideo)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _playbackSpeed = _playbackSpeed == 1.0 ? 1.5 : (_playbackSpeed == 1.5 ? 2.0 : 1.0);
                        });
                      },
                      child: Text(
                        '${_playbackSpeed}x',
                        style: const TextStyle(color: GalleryTheme.brandOrange, fontWeight: FontWeight.bold),
                      ),
                    ),
                  // قائمة واحدة نظيفة تضم الخيارات الثانوية فقط بدون تكرار الشريط السفلي
                  PopupMenuButton<String>(
                    color: GalleryTheme.studioSurface,
                    onSelected: (val) async {
                      if (val == 'details') _showDetailsSheet();
                      if (val == 'extract_audio') {
                        final res = await AudioBridgeService.extractAndSendToAudioLibrary(widget.item);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تم استخراج الصوت وإرساله إلى: ${res['destination']}')),
                          );
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      if (isVideo)
                        const PopupMenuItem(
                          value: 'extract_audio',
                          child: Text('استخراج الصوت لمكتبة الصوتيات', style: TextStyle(color: Colors.white)),
                        ),
                      const PopupMenuItem(
                        value: 'details',
                        child: Text('تفاصيل الملف والمسار', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ],
              )
            : null,
        body: GestureDetector(
          onTap: () => setState(() => _chromeVisible = !_chromeVisible),
          child: Center(
            child: Hero(
              tag: 'media_${widget.item.id}',
              child: Container(
                width: double.infinity,
                height: 360,
                color: const Color(0xFF111827),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isVideo ? Icons.play_circle_outline : Icons.photo_size_select_actual_outlined,
                      size: 84,
                      color: GalleryTheme.brandOrange,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isVideo ? 'مشغل الفيديو السينمائي (${widget.item.formattedDuration})' : 'معاينة الصورة بملء الشاشة',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // شريط سفلي وحيد، متوازن، وغير مكرر
        bottomNavigationBar: _chromeVisible
            ? SafeArea(
                child: Container(
                  margin: const EdgeInsets.all(14),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: GalleryTheme.studioSurface,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      IconButton(
                        icon: Icon(
                          _isFav ? Icons.favorite : Icons.favorite_border,
                          color: _isFav ? Colors.redAccent : Colors.white,
                        ),
                        tooltip: 'المفضلة',
                        onPressed: () {
                          setState(() => _isFav = !_isFav);
                          widget.onToggleFavorite();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.tune, color: GalleryTheme.brandOrange),
                        tooltip: 'استوديو التحرير',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => MediaStudioScreen(item: widget.item)),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.share_outlined, color: Colors.white),
                        tooltip: 'مشاركة',
                        onPressed: () {},
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        tooltip: 'حذف',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
