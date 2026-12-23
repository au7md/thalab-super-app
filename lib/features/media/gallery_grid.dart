// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/ui_kit.dart';
import '../../core/motion.dart';
import '../../l10n/app_localizations.dart';
import 'media_thumb_cache.dart';
import '../../core/design/thalab_design.dart';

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

String galleryFormatDuration(int seconds) {
  final h = seconds ~/ 3600;
  final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
  final s = (seconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// عدد عناصر بصيغة جمع لغة الواجهة (العربي كما كان حرفيًا:
/// فارغ/عنصر واحد/عنصران/عناصر/عنصراً عبر plural في ARB).
String galleryCountLabel(AppLocalizations l10n, int n) =>
    l10n.galleryItemCount(n);

String galleryAlbumTitle(AppLocalizations l10n, AlbumMeta m) =>
    m.path.isAll ? l10n.galleryAllMedia : m.path.name;

/// رأس اليوم في شبكة المعرض (البند 7: تقسيم الملفات الكبيرة).
class GalleryDayHeader extends StatelessWidget {
  final DayGroup group;

  /// تسمية قارئ الشاشة الكاملة (العنوان + العدد)؛ عند غيابها العنوان وحده.
  final String? semanticLabel;
  final bool allSelected;
  final bool selectionMode;
  final VoidCallback onToggleDay;

  const GalleryDayHeader({
    super.key,
    required this.group,
    this.semanticLabel,
    required this.allSelected,
    required this.selectionMode,
    required this.onToggleDay,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      button: selectionMode,
      label: semanticLabel ?? group.label,
      onTap: selectionMode ? onToggleDay : null,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () => onToggleDay(),
          onTap: selectionMode ? () => onToggleDay() : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Row(
              children: [
                Text(
                  group.label,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: ThalabPalette.accent(context)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${group.indices.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      // نص صغير: اللون الخام يهبط تحت 4.5:1
                      color: thalabReadableOnSurface(
                        ThalabPalette.accent(context),
                        isDark: Theme.of(context).brightness == Brightness.dark,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 1.2,
                    color: ThalabPalette.accent(context).withValues(alpha: 0.2),
                  ),
                ),
                if (selectionMode) ...[
                  const SizedBox(width: 8),
                  Icon(
                    allSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 22,
                    color: allSelected
                        ? ThalabPalette.accent(context)
                        : thalabMuted(context),
                  ),
                ],
              ],
            ),
          ),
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

    final l10n = AppLocalizations.of(context);
    return PressableScale(
      pressedScale: 0.94,
      haptic: false,
      // المربّع مصوّر بلا نص: تسمية صريحة بالنوع (+المدة للفيديو)
      // وحالة التحديد، وإلا أعلنه قارئ الشاشة زرًا بلا اسم.
      semanticLabel: isVideo
          ? '${l10n.galleryViewerInfoTypeVideo} ${galleryFormatDuration(asset.duration)}'
          : l10n.galleryViewerInfoTypeImage,
      selected: selectionMode ? isSelected : null,
      onLongPress: () => onToggle(asset),
      onTap: () {
        if (selectionMode) {
          onToggle(asset);
        } else {
          onOpen();
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedScale(
              scale: isSelected ? 0.86 : 1.0,
              duration: ThalabMotion.effective(
                context,
                const Duration(milliseconds: 150),
              ),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: GallerySunny.night.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.play_arrow_rounded,
                        color: ThalabPalette.accentSecondary(context),
                        size: 13,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        galleryFormatDuration(asset.duration),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (isFav && !isSelected)
              PositionedDirectional(
                top: 5,
                start: 5,
                child: Icon(
                  Icons.favorite_rounded,
                  color: ThalabPalette.accent(context),
                  size: 16,
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 4)],
                ),
              ),
            if (selectionMode)
              PositionedDirectional(
                top: 5,
                end: 5,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? ThalabPalette.accent(context)
                        : Colors.black26,
                    border: Border.all(color: Colors.white, width: 1.6),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: isSelected
                        ? ThalabPalette.onAccent(context)
                        : Colors.transparent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
