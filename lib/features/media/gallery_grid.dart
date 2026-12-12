// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'media_thumb_cache.dart';

/// قطع شبكة المعرض (البند 7: تقسيم الملفات الكبيرة): مجموعات الأيام،
/// بيانات الألبوم، الدوال النصية المساعدة، ومربّع الوسيط ورأس اليوم.

class DayGroup {
  final String label;
  final List<int> indices;
  DayGroup(this.label, this.indices);
}

class AlbumMeta {
  final AssetPathEntity path;
  final int count;
  final AssetEntity? cover;
  const AlbumMeta(this.path, this.count, this.cover);
}

String galleryDayLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = (today.difference(day).inHours / 24).round();
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'أمس';
  if (diff == 2) return 'أول أمس';
  if (diff < 7) return 'منذ $diff أيام';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

String galleryFormatDuration(int seconds) {
  final h = seconds ~/ 3600;
  final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
  final s = (seconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

String galleryCountAr(int n) {
  if (n == 0) return 'فارغ';
  if (n == 1) return 'عنصر واحد';
  if (n == 2) return 'عنصران';
  if (n >= 3 && n <= 10) return '$n عناصر';
  return '$n عنصراً';
}

String galleryAlbumTitle(AlbumMeta m) =>
    m.path.isAll ? 'كل الوسائط' : m.path.name;

/// رأس اليوم في شبكة المعرض (البند 7: تقسيم الملفات الكبيرة).
class GalleryDayHeader extends StatelessWidget {
  final DayGroup group;
  final bool allSelected;
  final bool selectionMode;
  final VoidCallback onToggleDay;

  const GalleryDayHeader({
    super.key,
    required this.group,
    required this.allSelected,
    required this.selectionMode,
    required this.onToggleDay,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => onToggleDay(),
      onTap: selectionMode ? () => onToggleDay() : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
        child: Row(
          children: [
            Text(group.label,
                style: const TextStyle(
                    fontSize: 14.5, fontWeight: FontWeight.w900)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('${group.indices.length}',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: ThalabTheme.foxOrange)),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Container(
                    height: 1.2,
                    color: ThalabTheme.foxOrange.withValues(alpha: 0.2))),
            if (selectionMode) ...[
              const SizedBox(width: 8),
              Icon(
                allSelected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color:
                    allSelected ? ThalabTheme.foxOrange : thalabMuted(context),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// مربّع وسيط واحد في شبكة المعرض.
class GalleryMediaTile extends StatelessWidget {
  final AssetEntity asset;
  final bool isFav;
  final bool isSelected;
  final bool selectionMode;
  final int columns;
  final void Function(AssetEntity asset) onToggle;
  final VoidCallback onOpen;

  const GalleryMediaTile({
    super.key,
    required this.asset,
    required this.isFav,
    required this.isSelected,
    required this.selectionMode,
    required this.columns,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final isVideo = asset.type == AssetType.video;
    // مصغّرة أكبر لما الأعمدة قليلة
    final thumbSize = columns <= 2 ? 480 : (columns == 3 ? 340 : 240);

    return PressableScale(
      pressedScale: 0.94,
      haptic: false,
      onLongPress: () => onToggle(asset),
      onTap: () {
        if (selectionMode) {
          onToggle(asset);
        } else {
          onOpen();
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedScale(
              scale: isSelected ? 0.86 : 1.0,
              duration: const Duration(milliseconds: 150),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(isSelected ? 10 : 0),
                child: AssetThumb(asset: asset, size: thumbSize),
              ),
            ),
            if (isVideo)
              PositionedDirectional(
                bottom: 5,
                end: 5,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.play_arrow_rounded,
                          color: Colors.white, size: 13),
                      const SizedBox(width: 2),
                      Text(
                        galleryFormatDuration(asset.duration),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            if (isFav && !isSelected)
              const PositionedDirectional(
                top: 5,
                start: 5,
                child: Icon(Icons.favorite_rounded,
                    color: Colors.redAccent,
                    size: 16,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 4)]),
              ),
            if (selectionMode)
              PositionedDirectional(
                top: 5,
                end: 5,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? ThalabTheme.foxOrange : Colors.black26,
                    border: Border.all(color: Colors.white, width: 1.6),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.check_rounded,
                      size: 14,
                      color: isSelected ? Colors.white : Colors.transparent),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
