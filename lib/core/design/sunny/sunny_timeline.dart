// شريط المواقيت الزمني «نهاري مشمس»: خمسة أعمدة (الفجر..العشاء)،
// العمود الحالي ذهبي وفيه شرطة صغيرة تحته. الاتجاه بيتقلب مع RTL
// تلقائيًا لأن الترتيب Row عادي.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'sunny_tokens.dart';

/// صف واحد في شريط المواقيت.
@immutable
class SunnyTimelineEntry {
  const SunnyTimelineEntry({
    required this.label,
    required this.time,
    this.active = false,
  });

  final String label;
  final String time;
  final bool active;
}

class SunnyTimeline extends StatelessWidget {
  const SunnyTimeline({
    super.key,
    required this.entries,
    this.showDividers = true,
  });

  final List<SunnyTimelineEntry> entries;

  /// خط علوي وسفلي رفيعين. اقفلهم لو الشريط جوّه بطاقة.
  final bool showDividers;

  @override
  Widget build(BuildContext context) {
    final p = SunnyPalette.of(context);
    final row = Row(
      children: [
        for (final entry in entries)
          Expanded(
            child: _SunnyTimelineCell(entry: entry, palette: p),
          ),
      ],
    );
    if (!showDividers) return row;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: SunnySpace.lg),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: p.edgeSoft),
          bottom: BorderSide(color: p.edgeSoft),
        ),
      ),
      child: row,
    );
  }
}

class _SunnyTimelineCell extends StatelessWidget {
  const _SunnyTimelineCell({required this.entry, required this.palette});

  final SunnyTimelineEntry entry;
  final SunnyPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final labelColor = entry.active ? p.goldText : p.ink3;
    final timeColor = entry.active ? p.ink : p.ink2;
    return Semantics(
      selected: entry.active,
      label: '${entry.label} ${entry.time}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            entry.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: SunnyType.label,
              fontWeight: entry.active ? SunnyType.semibold : SunnyType.regular,
              color: labelColor,
            ),
          ),
          const SizedBox(height: SunnySpace.xxs),
          Text(
            entry.time,
            maxLines: 1,
            style: TextStyle(
              fontSize: SunnyType.caption,
              fontWeight: entry.active ? SunnyType.semibold : SunnyType.regular,
              color: timeColor,
            ),
          ),
          const SizedBox(height: SunnySpace.xs),
          Container(
            width: 16,
            height: 1.5,
            color: entry.active ? p.gold : Colors.transparent,
          ),
        ],
      ),
    );
  }
}
