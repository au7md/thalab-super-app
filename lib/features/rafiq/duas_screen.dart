// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/adhkar_data.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/haptics.dart';

/// أدعية المواقف: بتدوّر على الدعاء بالموقف اللي إنت فيه، مش بترتب الأذكار
/// بالساعة. كل النصوص من adhkar_data الموجود في التطبيق — مفيش نص ديني
/// مكتوب هنا، التجميع بس (بيت، مسجد، سفر...) هو اللي من عندنا.
class DuasScreen extends StatefulWidget {
  const DuasScreen({super.key});

  @override
  State<DuasScreen> createState() => _DuasScreenState();
}

/// موقف واحد: الاسم اللي المستخدم بيدوّر بيه، والنص.
class DuaEntry {
  const DuaEntry(this.group, this.item);
  final String group;
  final DhikrItem item;
}

class _DuasScreenState extends State<DuasScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// تجميع المواقف حسب الحياة اليومية، مش حسب ترتيب المصدر.
  static const Map<String, List<String>> _groupMap = {
    'البيت': [
      'لبس الثوب',
      'لبس الثوب الجديد',
      'وضع الثوب (خلعه)',
      'دخول الخلاء',
      'الخروج من الخلاء',
      'الوضوء',
      'بعد الوضوء',
      'الخروج من المنزل',
      'دخول المنزل',
    ],
    'المسجد': ['الذهاب إلى المسجد', 'دخول المسجد', 'الخروج من المسجد'],
    'السفر': ['دعاء الركوب', 'دعاء السفر'],
    'الطعام': ['قبل الطعام', 'بعد الطعام'],
    'الكرب والهم': ['دعاء الكرب', 'الهم والحزن', 'تفريج الكرب'],
    'الطبيعة': ['عند نزول المطر', 'عند هبوب الريح'],
    'المرض': ['عيادة المريض'],
    'المجلس': ['كفارة المجلس'],
  };

  static const Map<String, IconData> _groupIcon = {
    'البيت': Icons.home_rounded,
    'المسجد': Icons.mosque_rounded,
    'السفر': Icons.flight_takeoff_rounded,
    'الطعام': Icons.restaurant_rounded,
    'الكرب والهم': Icons.favorite_rounded,
    'الطبيعة': Icons.cloud_rounded,
    'المرض': Icons.healing_rounded,
    'المجلس': Icons.groups_rounded,
  };

  List<DuaEntry> get _entries {
    final bySituation = <String, DhikrItem>{};
    for (final item in AdhkarRepository.hisnAlMuslimAdhkar) {
      if (item.subChapter.isEmpty) continue;
      bySituation.putIfAbsent(item.subChapter, () => item);
    }
    final out = <DuaEntry>[];
    for (final group in _groupMap.keys) {
      for (final situation in _groupMap[group]!) {
        final item = bySituation[situation];
        if (item != null) out.add(DuaEntry(group, item));
      }
    }
    // أي موقف جديد يضيفه المصدر ومش في التجميع بيظهر في الآخر بدل ما يختفي.
    for (final entry in bySituation.entries) {
      if (_groupMap.values.any((l) => l.contains(entry.key))) continue;
      out.add(DuaEntry('مواقف أخرى', entry.value));
    }
    return out;
  }

  List<DuaEntry> get _filtered {
    final q = _query.trim();
    if (q.isEmpty) return _entries;
    return _entries.where((e) {
      final hay = '${e.item.subChapter} ${e.item.text} ${e.item.reference}';
      return hay.contains(q);
    }).toList();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = ThalabPalette.ink(context);
    final hue = DomainHue.duas.of(context);
    final filtered = _filtered;
    final groups = <String, List<DuaEntry>>{};
    for (final e in filtered) {
      groups.putIfAbsent(e.group, () => []).add(e);
    }

    return Scaffold(
      backgroundColor: ThalabPalette.bgBottom(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text('أدعية المواقف', style: ThalabType.h2.copyWith(color: ink)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
        children: [
          ThalabEntrance(
            index: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: hue.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(ThalabRadius.card),
                border: Border.all(color: hue.withValues(alpha: 0.30)),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 18, color: hue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      style: ThalabType.bodySm.copyWith(color: ink),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'اكتب الموقف: سفر، طعام، كرب…',
                        hintStyle: ThalabType.bodySm.copyWith(
                            color: ThalabPalette.inkTertiary(context)),
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    ThalabPressable(
                      onTap: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                      child: Icon(Icons.close_rounded,
                          size: 18, color: ThalabPalette.inkTertiary(context)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: ThalabSpace.x4),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(
                children: [
                  Icon(Icons.search_off_rounded,
                      size: 34, color: ThalabPalette.inkTertiary(context)),
                  const SizedBox(height: 10),
                  Text(
                    'مفيش موقف بالكلمة دي',
                    style: ThalabType.bodySm
                        .copyWith(color: ThalabPalette.inkSecondary(context)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'جرّب: سفر، بيت، طعام، كرب، مسجد',
                    style: ThalabType.caption
                        .copyWith(color: ThalabPalette.inkTertiary(context)),
                  ),
                ],
              ),
            )
          else
            ...groups.entries.toList().asMap().entries.map((entry) {
              final i = entry.key;
              final group = entry.value.key;
              final rows = entry.value.value;
              return ThalabEntrance(
                index: i + 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ThalabSectionHeader(
                      group,
                      padding: const EdgeInsets.only(bottom: ThalabSpace.x2),
                      trailing: ThalabPill(
                        text: '${rows.length}',
                        color: hue,
                      ),
                    ),
                    ...rows.map((e) => Padding(
                          padding:
                              const EdgeInsets.only(bottom: ThalabSpace.x2),
                          child: _duaRow(e, hue),
                        )),
                    const SizedBox(height: ThalabSpace.x2),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _duaRow(DuaEntry entry, Color hue) {
    final ink = ThalabPalette.ink(context);
    final firstLine = entry.item.text.split('\n').first;
    return ThalabCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: () => _openDua(entry, hue),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ThalabIconChip(
            icon: _groupIcon[entry.group] ?? Icons.bookmark_rounded,
            color: hue,
            size: 30,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.item.subChapter,
                  style: ThalabType.body.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  firstLine,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ThalabType.caption.copyWith(
                    color: ThalabPalette.inkSecondary(context),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.arrow_back_rounded,
              size: 16, color: ThalabPalette.inkTertiary(context)),
        ],
      ),
    );
  }

  void _openDua(DuaEntry entry, Color hue) {
    Haptics.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final ink = ThalabPalette.ink(ctx);
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.4,
          maxChildSize: 0.94,
          expand: false,
          builder: (ctx, controller) => Container(
            decoration: BoxDecoration(
              color: ThalabPalette.surface(ctx),
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(ThalabRadius.hero)),
            ),
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ThalabPalette.lineStrong(ctx),
                      borderRadius: BorderRadius.circular(ThalabRadius.pill),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    ThalabIconChip(
                      icon: _groupIcon[entry.group] ?? Icons.bookmark_rounded,
                      color: hue,
                      size: 30,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry.item.subChapter,
                              style: ThalabType.h2
                                  .copyWith(fontSize: 17, color: ink)),
                          Text(entry.group,
                              style: ThalabType.caption.copyWith(
                                  color: ThalabPalette.inkTertiary(ctx))),
                        ],
                      ),
                    ),
                    ThalabPressable(
                      onTap: () => Share.share(
                          '${entry.item.subChapter}\n\n${entry.item.text}\n\n(${entry.item.reference})'),
                      child: Icon(Icons.ios_share_rounded,
                          size: 20, color: ThalabPalette.inkSecondary(ctx)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  decoration: BoxDecoration(
                    color: hue.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(ThalabRadius.card),
                    border: Border.all(color: hue.withValues(alpha: 0.22)),
                  ),
                  child: Text(
                    entry.item.text,
                    style: ThalabType.body.copyWith(
                      color: ink,
                      height: 2.0,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  entry.item.reference,
                  style: ThalabType.caption.copyWith(
                    color: ThalabPalette.inkSecondary(ctx),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
