import 'package:flutter/material.dart';
import '../models/media_item_model.dart';
import '../widgets/gallery_theme.dart';

class MediaStudioScreen extends StatefulWidget {
  final MediaItem item;

  const MediaStudioScreen({super.key, required this.item});

  @override
  State<MediaStudioScreen> createState() => _MediaStudioScreenState();
}

class _MediaStudioScreenState extends State<MediaStudioScreen> {
  double _brightness = 0.0;
  double _contrast = 1.0;
  String _selectedFilter = 'أصلي';
  bool _isComparingOriginal = false;

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.item.type == MediaType.video;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: GalleryTheme.studioDarkBg,
        appBar: AppBar(
          backgroundColor: GalleryTheme.studioDarkBg,
          foregroundColor: Colors.white,
          title: Text(
            isVideo ? 'استوديو الفيديو' : 'استوديو الصور',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          actions: [
            // زر المقارنة الفورية بالضغط المطول
            GestureDetector(
              onTapDown: (_) => setState(() => _isComparingOriginal = true),
              onTapUp: (_) => setState(() => _isComparingOriginal = false),
              onTapCancel: () => setState(() => _isComparingOriginal = false),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.compare, color: Colors.white70),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: GalleryTheme.brandOrange),
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم حفظ التعديلات كنسخة جديدة عالية الجودة')),
                );
              },
              child: const Text('حفظ كنسخة'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Center(
                child: Container(
                  margin: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: GalleryTheme.studioSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: GalleryTheme.brandOrange.withOpacity(0.5)),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isVideo ? Icons.movie_edit : Icons.auto_awesome,
                          size: 64,
                          color: GalleryTheme.brandOrange,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _isComparingOriginal
                              ? 'عرض الصورة الأصلية قبل التعديل'
                              : 'الفلتر النشط: $_selectedFilter • السطوع: ${_brightness.toStringAsFixed(1)}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: GalleryTheme.studioSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: ['أصلي', 'دافئ', 'سينمائي', 'أبيض وأسود', 'نقي'].map((filter) {
                        final active = _selectedFilter == filter;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text(filter),
                            selected: active,
                            selectedColor: GalleryTheme.brandOrange,
                            labelStyle: TextStyle(color: active ? Colors.white : Colors.white70),
                            onSelected: (_) => setState(() => _selectedFilter = filter),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('السطوع', style: TextStyle(color: Colors.white70)),
                      Expanded(
                        child: Slider(
                          value: _brightness,
                          min: -1.0,
                          max: 1.0,
                          activeColor: GalleryTheme.brandOrange,
                          onChanged: (v) => setState(() => _brightness = v),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Text('التباين', style: TextStyle(color: Colors.white70)),
                      Expanded(
                        child: Slider(
                          value: _contrast,
                          min: 0.5,
                          max: 1.5,
                          activeColor: GalleryTheme.brandOrange,
                          onChanged: (v) => setState(() => _contrast = v),
                        ),
                      ),
                    ],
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
