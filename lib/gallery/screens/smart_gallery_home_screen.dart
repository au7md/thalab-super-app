import 'package:flutter/material.dart';
import '../models/media_item_model.dart';
import '../widgets/gallery_theme.dart';
import '../services/thumbnail_and_bridge_service.dart';
import 'media_viewer_screen.dart';
import 'private_vault_screen.dart';

class SmartGalleryHomeScreen extends StatefulWidget {
  const SmartGalleryHomeScreen({super.key});

  @override
  State<SmartGalleryHomeScreen> createState() => _SmartGalleryHomeScreenState();
}

class _SmartGalleryHomeScreenState extends State<SmartGalleryHomeScreen> {
  String _selectedFilter = 'الكل';
  String _searchQuery = '';
  int _gridColumns = 3;
  final Set<String> _selectedIds = {};

  final List<MediaItem> _allMedia = [
    MediaItem(
      id: '1',
      name: 'تلاوة_خاشعة_سورة_الإسراء.mp4',
      path: 'assets/sample_video_1.mp4',
      type: MediaType.video,
      createdAt: DateTime(2026, 12, 1),
      duration: const Duration(minutes: 1, seconds: 43),
      sizeBytes: 34 * 1024 * 1024,
      isFavorite: true,
    ),
    MediaItem(
      id: '2',
      name: 'تأمل_الطبيعة_01.jpg',
      path: 'assets/sample_tree.jpg',
      type: MediaType.image,
      createdAt: DateTime(2026, 12, 1),
      sizeBytes: 3 * 1024 * 1024,
      duplicateGroupId: 'tree_dup',
    ),
    MediaItem(
      id: '3',
      name: 'تأمل_الطبيعة_نسخة.jpg',
      path: 'assets/sample_tree.jpg',
      type: MediaType.image,
      createdAt: DateTime(2026, 12, 1),
      sizeBytes: 3 * 1024 * 1024,
      duplicateGroupId: 'tree_dup',
    ),
    MediaItem(
      id: '4',
      name: 'جولة_المسجد_النبوي.mp4',
      path: 'assets/sample_mosque.mp4',
      type: MediaType.video,
      createdAt: DateTime(2026, 11, 18),
      duration: const Duration(seconds: 28),
      sizeBytes: 18 * 1024 * 1024,
    ),
    MediaItem(
      id: '5',
      name: 'ملاحظات_التحديث.jpg',
      path: 'assets/sample_note.jpg',
      type: MediaType.image,
      createdAt: DateTime(2026, 11, 18),
      sizeBytes: 1 * 1024 * 1024,
      isScreenshot: true,
    ),
  ];

  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  List<MediaItem> get _filteredMedia {
    return _allMedia.where((item) {
      if (item.isPrivate) return false;
      if (_searchQuery.isNotEmpty && !item.name.contains(_searchQuery)) return false;
      if (_selectedFilter == 'الصور') return item.type == MediaType.image;
      if (_selectedFilter == 'الفيديوهات') return item.type == MediaType.video;
      if (_selectedFilter == 'المفضلة') return item.isFavorite;
      return true;
    }).toList();
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _openSmartCleanerSheet() {
    final duplicates = SmartCleanerService.findDuplicates(_allMedia);
    final largeVideos = SmartCleanerService.findLargeVideos(_allMedia);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.auto_fix_high, color: GalleryTheme.brandOrange),
                    SizedBox(width: 8),
                    Text('منظف المساحة الذكي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.copy_all)),
                  title: Text('صور مكررة مكتشفة (${duplicates.length})'),
                  subtitle: const Text('احذف النسخ المتطابقة ووفّر مساحة هاتفك'),
                  trailing: FilledButton.tonal(
                    onPressed: () {
                      setState(() {
                        _allMedia.removeWhere((m) => duplicates.any((d) => d.id == m.id));
                      });
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم تنظيف الصور المكررة بنجاح')),
                      );
                    },
                    child: const Text('تنظيف'),
                  ),
                ),
                ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.video_file_outlined)),
                  title: Text('فيديوهات كبيرة الحجم (${largeVideos.length})'),
                  subtitle: const Text('ملفات تتجاوز 25 ميجابايت'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleList = _filteredMedia;
    final imagesCount = _allMedia.where((e) => e.type == MediaType.image && !e.isPrivate).length;
    final videosCount = _allMedia.where((e) => e.type == MediaType.video && !e.isPrivate).length;
    final favCount = _allMedia.where((e) => e.isFavorite && !e.isPrivate).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: GalleryTheme.softWarmBg,
        appBar: _isSelectionMode
            ? AppBar(
                backgroundColor: GalleryTheme.brandOrange,
                foregroundColor: Colors.white,
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _selectedIds.clear()),
                ),
                title: Text('محدد (${_selectedIds.length})'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.picture_as_pdf),
                    tooltip: 'تصدير كملف PDF',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('جاري تجميع ${_selectedIds.length} ملف في مستند PDF واحد...')),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.grid_view_rounded),
                    tooltip: 'صنع كولاج سريع',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم فتح صانع الكولاج السريع للصور المحددة')),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'حذف المحدد',
                    onPressed: () {
                      setState(() {
                        _allMedia.removeWhere((item) => _selectedIds.contains(item.id));
                        _selectedIds.clear();
                      });
                    },
                  ),
                ],
              )
            : AppBar(
                backgroundColor: GalleryTheme.softWarmBg,
                elevation: 0,
                title: const Text(
                  'المعرض الذكي',
                  style: TextStyle(color: GalleryTheme.textPrimary, fontWeight: FontWeight.bold),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.lock_outline, color: GalleryTheme.textPrimary),
                    tooltip: 'الخزنة الخاصة',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PrivateVaultScreen()),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.cleaning_services_outlined, color: GalleryTheme.brandOrange),
                    tooltip: 'منظف المساحة الذكي',
                    onPressed: _openSmartCleanerSheet,
                  ),
                  IconButton(
                    icon: Icon(
                      _gridColumns == 3 ? Icons.grid_on : Icons.view_agenda_outlined,
                      color: GalleryTheme.textPrimary,
                    ),
                    tooltip: 'تغيير عرض الشبكة',
                    onPressed: () => setState(() => _gridColumns = _gridColumns == 3 ? 2 : 3),
                  ),
                ],
              ),
        body: Column(
          children: [
            // 1. شريط الإحصائيات المدمج والبحث الفوري
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: GalleryTheme.cardBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.search, size: 18, color: GalleryTheme.textSecondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              onChanged: (v) => setState(() => _searchQuery = v),
                              decoration: const InputDecoration(
                                hintText: 'ابحث في الصور أو الفيديوهات...',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: GalleryTheme.brandOrange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '$imagesCount صورة • $videosCount فيديو',
                      style: const TextStyle(
                        color: GalleryTheme.brandOrange,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. شريط الفلاتر الانسيابي
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                children: ['الكل', 'الصور', 'الفيديوهات', 'المفضلة ($favCount)'].map((filter) {
                  final rawKey = filter.startsWith('المفضلة') ? 'المفضلة' : filter;
                  final isSelected = _selectedFilter == rawKey;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(filter),
                      selected: isSelected,
                      selectedColor: GalleryTheme.brandOrange,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : GalleryTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _selectedFilter = rawKey),
                    ),
                  );
                }).toList(),
              ),
            ),

            // 3. شبكة العرض النظيفة (مع حل مشكلة المربع الأسود للفيديوهات)
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _gridColumns,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: visibleList.length,
                itemBuilder: (context, index) {
                  final item = visibleList[index];
                  final isSelected = _selectedIds.contains(item.id);

                  return GestureDetector(
                    onLongPress: () => _toggleSelection(item.id),
                    onTap: () {
                      if (_isSelectionMode) {
                        _toggleSelection(item.id);
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MediaViewerScreen(
                              item: item,
                              onToggleFavorite: () {
                                setState(() {
                                  final idx = _allMedia.indexWhere((e) => e.id == item.id);
                                  if (idx != -1) {
                                    _allMedia[idx] = _allMedia[idx].copyWith(isFavorite: !_allMedia[idx].isFavorite);
                                  }
                                });
                              },
                            ),
                          ),
                        );
                      }
                    },
                    child: Hero(
                      tag: 'media_${item.id}',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? GalleryTheme.brandOrange : GalleryTheme.cardBorder,
                            width: isSelected ? 3 : 1,
                          ),
                          gradient: LinearGradient(
                            colors: item.type == MediaType.video
                                ? [const Color(0xFF1E293B), const Color(0xFF334155)]
                                : [const Color(0xFFE7DFD5), const Color(0xFFD6CCC2)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // معاينة بصرية ذكية تمنع المربع الأسود الفارغ
                            Center(
                              child: Icon(
                                item.type == MediaType.video
                                    ? Icons.play_circle_fill_rounded
                                    : Icons.image_outlined,
                                size: 38,
                                color: item.type == MediaType.video
                                    ? GalleryTheme.brandOrange
                                    : Colors.black38,
                              ),
                            ),
                            if (item.isFavorite)
                              const Positioned(
                                top: 8,
                                right: 8,
                                child: Icon(Icons.favorite, color: Colors.redAccent, size: 18),
                              ),
                            if (item.type == MediaType.video)
                              Positioned(
                                bottom: 6,
                                left: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.7),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    item.formattedDuration,
                                    style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            if (_isSelectionMode)
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Icon(
                                  isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                                  color: isSelected ? GalleryTheme.brandOrange : Colors.white,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
